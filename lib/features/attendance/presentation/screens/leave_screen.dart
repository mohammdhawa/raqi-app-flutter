import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/api_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../domain/leave.dart';
import '../providers/leave_providers.dart';
import '../widgets/leave_balance_card.dart';
import '../widgets/leave_request_tile.dart';

/// Leave hub: the authenticated user's own requests plus, for managers, the
/// requests assigned to them for approval. Reached from the attendance
/// screen and from leave notifications.
class LeaveScreen extends ConsumerStatefulWidget {
  const LeaveScreen({super.key, this.initialTab = 0});

  /// 0 = my requests, 1 = approvals.
  final int initialTab;

  @override
  ConsumerState<LeaveScreen> createState() => _LeaveScreenState();
}

class _LeaveScreenState extends ConsumerState<LeaveScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    final user = ref.read(currentUserProvider);
    final isManager = user?.isManager ?? false;
    if (isManager && widget.initialTab == 1) {
      _tabController.index = 1;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final isManager = user?.isManager ?? false;
    final approvals = isManager ? ref.watch(leaveApprovalsProvider) : null;
    final pendingCount = approvals == null
        ? 0
        : approvals.requests.where((r) => r.isPending).length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        // Anyone may submit a leave request; the backend authorizes by role.
        // (The approvals tab stays manager-only.)
        bottomNavigationBar: SunaaActionBar(
          children: [
            SunaaButton(
              key: const Key('leave-new'),
              label: 'طلب إجازة',
              icon: Icons.add_rounded,
              onPressed: () => context.push('/attendance/leave/new'),
            ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SunaaSubnav(context: 'الحساب'),
              const Padding(
                padding: EdgeInsets.fromLTRB(19, 6, 19, 0),
                child: SunaaPageIntro(
                  title: 'الإجازات',
                  subtitle: 'رصيدك وطلبات الإجازة',
                ),
              ),
              if (isManager)
                Padding(
                  padding: const EdgeInsets.fromLTRB(19, 14, 19, 0),
                  child: AnimatedBuilder(
                    animation: _tabController,
                    builder: (context, _) => SunaaSegmented<int>(
                      selected: _tabController.index,
                      onChanged: (i) => _tabController.animateTo(i),
                      segments: [
                        const SunaaSegment<int>(
                          value: 0,
                          label: 'طلباتي',
                          key: Key('leave-tab-mine'),
                        ),
                        SunaaSegment<int>(
                          value: 1,
                          label: 'بانتظار موافقتي',
                          count: pendingCount > 0 ? pendingCount : null,
                          key: const Key('leave-tab-approvals'),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: isManager
                    ? TabBarView(
                        controller: _tabController,
                        children: const [
                          _MyRequestsTab(),
                          _ApprovalsTab(),
                        ],
                      )
                    : const _MyRequestsTab(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  MY REQUESTS TAB
// ═══════════════════════════════════════════════════════════════════════

class _MyRequestsTab extends ConsumerWidget {
  const _MyRequestsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(myLeaveRequestsProvider);
    final notifier = ref.read(myLeaveRequestsProvider.notifier);

    return Column(
      children: [
        Expanded(
          child: _LeaveListBody(
            state: state,
            header: [
              const SizedBox(height: 14),
              const LeaveBalanceCard(hero: true),
              _FilterChips(
                selected: state.statusFilter,
                onChanged: notifier.setStatusFilter,
              ),
            ],
            listTitle: 'طلباتي الأخيرة',
            showRequester: false,
            emptyText: 'لا توجد طلبات إجازة.',
            // Pull-to-refresh is also the app's refresh point for the leave
            // vocabulary and the balance: an admin can add a type at any
            // time, and the balance is derived server-side from approved
            // requests, so neither is safe to hold across a refresh.
            onRefresh: () async {
              ref.invalidate(leaveTypesProvider);
              ref.invalidate(leaveBalanceProvider);
              await notifier.refresh();
            },
            onRetry: notifier.load,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  APPROVALS TAB
// ═══════════════════════════════════════════════════════════════════════

class _ApprovalsTab extends ConsumerWidget {
  const _ApprovalsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(leaveApprovalsProvider);
    final notifier = ref.read(leaveApprovalsProvider.notifier);

    return Column(
      children: [
        Expanded(
          child: _LeaveListBody(
            state: state,
            header: [
              const SizedBox(height: 6),
              _FilterChips(
                selected: state.statusFilter,
                onChanged: notifier.setStatusFilter,
              ),
            ],
            listTitle: 'بانتظار قرارك',
            showRequester: true,
            emptyText: 'لا توجد طلبات بانتظار موافقتك.',
            onRefresh: notifier.refresh,
            onRetry: notifier.load,
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  SHARED — filter chips + list body
// ═══════════════════════════════════════════════════════════════════════

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.selected, required this.onChanged});

  final LeaveStatusFilter selected;
  final ValueChanged<LeaveStatusFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SunaaChipWrap(
        children: [
          for (final filter in LeaveStatusFilter.values)
            SunaaChip(
              key: Key('leave-filter-${filter.name}'),
              label: filter.arabicLabel,
              selected: filter == selected,
              onTap: () => onChanged(filter),
            ),
        ],
      ),
    );
  }
}

class _LeaveListBody extends StatelessWidget {
  const _LeaveListBody({
    required this.state,
    required this.header,
    required this.listTitle,
    required this.showRequester,
    required this.emptyText,
    required this.onRefresh,
    required this.onRetry,
  });

  final LeaveListState state;
  final List<Widget> header;
  final String listTitle;
  final bool showRequester;
  final String emptyText;
  final Future<void> Function() onRefresh;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (state.isLoading && state.requests.isEmpty) {
      content = Padding(
        padding: const EdgeInsets.only(top: 48),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    } else if (state.error != null && state.requests.isEmpty) {
      content = Padding(
        padding: const EdgeInsets.only(top: 36),
        child: SunaaCentreState(
          icon: Icons.cloud_off_outlined,
          title: 'تعذّر التحميل',
          message: arabicMessageFor(state.error!.code,
              fallback: state.error!.message),
          tint: SunaaTint.rose,
          compact: true,
          action: SunaaButton.outline(
            label: 'إعادة المحاولة',
            icon: Icons.refresh_rounded,
            onPressed: onRetry,
          ),
        ),
      );
    } else if (state.isEmpty) {
      content = Padding(
        padding: const EdgeInsets.only(top: 36),
        child: SunaaCentreState(
          icon: Icons.beach_access_outlined,
          title: emptyText,
          tint: SunaaTint.sage,
          compact: true,
        ),
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SunaaSubhead(listTitle, top: 20),
          SunaaCardList(
            children: [
              for (final r in state.requests)
                LeaveRequestTile(
                  request: r,
                  showRequester: showRequester,
                  onTap: () =>
                      context.push('/attendance/leave/requests/${r.id}'),
                ),
            ],
          ),
        ],
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(19, 0, 19, 28),
        children: [...header, content],
      ),
    );
  }
}
