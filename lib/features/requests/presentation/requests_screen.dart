import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/sunaa_page.dart' show SunaaInk;
import '../../../shared/widgets/sunaa_tab_brand_bar.dart';
import '../../../shared/widgets/sunaa_ui.dart';
import '../../attendance/presentation/providers/leave_providers.dart';
import '../../attendance/presentation/widgets/leave_balance_card.dart';
import '../../attendance/presentation/widgets/leave_request_tile.dart';
import '../../auth/domain/user.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../../documents/data/documents_repository.dart';
import '../../documents/presentation/providers/documents_list_controller.dart';
import '../../documents/presentation/widgets/document_list_item.dart';
import 'decision_rows.dart';
import 'pending_decisions_provider.dart';
import 'quick_leave_review.dart';

/// الطلبات — what waits on the user's decision (documents and leave
/// requests), and the user's own requests, with the ways into the full
/// documents inbox/outbox, document creation, leave balances and requests.
class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key});

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  /// 0 = بانتظار موافقتي, 1 = طلباتي.
  int _segment = 0;

  Future<void> _refresh(User? user) async {
    ref.invalidate(pendingDecisionsProvider);
    await Future.wait([
      ref.read(pendingDecisionsProvider.future).catchError(
            (_) => const PendingDecisions(),
          ),
      if (user?.canUseDocumentWorkflow == true)
        ref
            .read(documentsListProvider(DocumentListType.sent).notifier)
            .refresh(),
      ref.read(myLeaveRequestsProvider.notifier).refresh(),
    ]);
    ref.invalidate(leaveBalanceProvider);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final approves = readsDocumentDecisions(user) || readsLeaveDecisions(user);
    final segment = approves ? _segment : 1;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => _refresh(user),
            child: ListView(
              key: const PageStorageKey('requests-list'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(19, 0, 19, bottom + 16),
              children: [
                const SunaaTabBrandBar(),
                SunaaPageTitle(
                  title: 'الطلبات',
                  subtitle: user?.canUseDocumentWorkflow == true
                      ? 'المستندات وطلبات الإجازة'
                      : 'طلبات الإجازة والاستئذان',
                ),
                if (approves) ...[
                  const SizedBox(height: 14),
                  const _SummaryHero(),
                  const SizedBox(height: 12),
                  _Segmented(
                    value: segment,
                    onChanged: (v) => setState(() => _segment = v),
                  ),
                ],
                if (segment == 0)
                  _AwaitingMe(user: user)
                else
                  _Mine(user: user),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryHero extends ConsumerWidget {
  const _SummaryHero();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(pendingDecisionsProvider);
    final data = async.valueOrNull;
    final total = data?.total;
    final parts = <String>[
      if (data != null && data.documents.isNotEmpty)
        '${data.documents.length} مستند',
      if (data != null && data.leaves.isNotEmpty) '${data.leaves.length} إجازة',
    ];
    return SunaaHero(
      key: const Key('requests-hero'),
      watermark: false,
      padding: const EdgeInsets.fromLTRB(17, 17, 17, 18),
      child: Row(
        children: [
          Text(
            total == null ? '—' : total.toString().padLeft(2, '0'),
            key: const Key('requests-total'),
            textDirection: TextDirection.ltr,
            style: AppTheme.latin(
              size: 43,
              weight: FontWeight.w500,
              letterSpacing: -2,
              color: const Color(0xFFE6D6A9),
              height: 1,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  total == null
                      ? (async.isLoading ? 'جارٍ التحميل…' : 'تعذّر التحميل')
                      : total == 0
                          ? 'لا شيء بانتظار قرارك'
                          : 'بانتظار قرارك',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                if (parts.isNotEmpty)
                  Text(
                    parts.join(' · '),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFD2E1D3),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget seg(int i, String label) {
      final selected = value == i;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: InkWell(
            key: Key('requests-segment-$i'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              constraints: const BoxConstraints(minHeight: 38),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? (AppColors.isDark ? AppColors.sage : AppColors.surface)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: selected
                    ? Border.all(
                        color: AppColors.isDark
                            ? SunaaInk.chipOnBorder
                            : AppColors.border,
                      )
                    : null,
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected
                      ? (AppColors.isDark
                          ? AppColors.sageStrong
                          : AppColors.primary)
                      : AppColors.text2,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.isDark ? AppColors.surface : AppColors.surface2,
        borderRadius: BorderRadius.circular(13),
        border: AppColors.isDark ? Border.all(color: AppColors.border) : null,
      ),
      child: Row(
        children: [seg(0, 'بانتظار موافقتي'), seg(1, 'طلباتي')],
      ),
    );
  }
}

class _AwaitingMe extends ConsumerWidget {
  const _AwaitingMe({required this.user});

  final User? user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(pendingDecisionsProvider);
    final data = async.valueOrNull;
    final loading = data == null && async.isLoading;
    final failed = data == null && !async.isLoading;
    // Rows being approved from this list show a spinner instead of «اعتماد».
    final approving = readsLeaveDecisions(user)
        ? ref.watch(leaveApprovalsProvider.select((s) => s.reviewingIds))
        : const <int>{};

    Widget body({
      required bool sourceFailed,
      required int count,
      required Widget list,
      required String empty,
    }) {
      if (loading) {
        return const SunaaNote(
          icon: Icons.hourglass_empty_rounded,
          text: 'جارٍ التحميل…',
        );
      }
      if (failed || sourceFailed) {
        return SunaaNote(
          icon: Icons.cloud_off_outlined,
          text: 'تعذّر التحميل. تحقق من الاتصال.',
          actionLabel: 'إعادة المحاولة',
          onAction: () => ref.invalidate(pendingDecisionsProvider),
        );
      }
      if (count == 0) {
        return SunaaNote(icon: Icons.task_alt_rounded, text: empty);
      }
      return list;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (readsDocumentDecisions(user)) ...[
          SunaaSectionHeader(
            title: 'المستندات',
            linkLabel: 'صندوق المستندات',
            linkKey: const Key('requests-open-documents'),
            onLink: () => context.push('/documents'),
          ),
          body(
            sourceFailed: data?.documentsFailed ?? false,
            count: data?.documents.length ?? 0,
            empty: 'لا مستندات بانتظار اعتمادك.',
            list: PendingDecisionsList(
              documents: data?.documents ?? const [],
              leaves: const [],
              userId: user?.id,
            ),
          ),
          if (data?.documentsTruncated == true)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'تُعرض أحدث المستندات فقط — افتح صندوق المستندات للقائمة الكاملة.',
                style: TextStyle(fontSize: 11, color: AppColors.text2),
              ),
            ),
        ],
        if (readsLeaveDecisions(user)) ...[
          SunaaSectionHeader(
            title: 'الإجازات',
            linkLabel: 'كل طلبات الموافقة',
            linkKey: const Key('requests-open-leave-approvals'),
            onLink: () => context.push('/attendance/leave', extra: {'tab': 1}),
          ),
          body(
            sourceFailed: data?.leavesFailed ?? false,
            count: data?.leaves.length ?? 0,
            empty: 'لا طلبات إجازة بانتظار موافقتك.',
            list: PendingDecisionsList(
              documents: const [],
              leaves: data?.leaves ?? const [],
              userId: user?.id,
              onApproveLeave: (r) => quickApproveLeave(context, ref, r),
              approvingLeaveIds: approving,
            ),
          ),
        ],
      ],
    );
  }
}

class _Mine extends ConsumerWidget {
  const _Mine({required this.user});

  final User? user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docsAllowed = user?.canUseDocumentWorkflow == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        Row(
          children: [
            if (docsAllowed) ...[
              Expanded(
                child: _EntryButton(
                  key: const Key('requests-new-document'),
                  icon: Icons.note_add_outlined,
                  label: 'مستند جديد',
                  onTap: () => context.push('/documents/new'),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: _EntryButton(
                key: const Key('requests-new-leave'),
                icon: Icons.event_outlined,
                label: 'طلب إجازة',
                onTap: () => context.push('/attendance/leave/new'),
                filled: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LeaveBalanceCard(onTap: () => context.push('/attendance/leave')),
        SunaaSectionHeader(
          title: 'طلبات الإجازة',
          linkLabel: 'الكل',
          onLink: () => context.push('/attendance/leave'),
        ),
        const _MyLeaves(),
        if (docsAllowed) ...[
          SunaaSectionHeader(
            title: 'مستنداتي',
            linkLabel: 'الصادر والوارد',
            onLink: () => context.push('/documents'),
          ),
          _MyDocuments(user: user),
        ],
      ],
    );
  }
}

class _MyLeaves extends ConsumerWidget {
  const _MyLeaves();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(myLeaveRequestsProvider);
    if (!state.hasLoadedOnce && state.isLoading) {
      return const SunaaNote(
        icon: Icons.hourglass_empty_rounded,
        text: 'جارٍ التحميل…',
      );
    }
    if (state.error != null && state.requests.isEmpty) {
      return SunaaNote(
        icon: Icons.cloud_off_outlined,
        text: 'تعذّر تحميل طلباتك.',
        actionLabel: 'إعادة المحاولة',
        onAction: () => ref.read(myLeaveRequestsProvider.notifier).refresh(),
      );
    }
    if (state.requests.isEmpty) {
      return const SunaaNote(
        icon: Icons.event_note_outlined,
        text: 'لم تقدّم طلبات إجازة بعد.',
      );
    }
    return SunaaCardList(
      children: [
        for (final r in state.requests.take(4))
          LeaveRequestTile(
            request: r,
            onTap: () => context.push('/attendance/leave/requests/${r.id}'),
          ),
      ],
    );
  }
}

class _MyDocuments extends ConsumerStatefulWidget {
  const _MyDocuments({required this.user});

  final User? user;

  @override
  ConsumerState<_MyDocuments> createState() => _MyDocumentsState();
}

class _MyDocumentsState extends ConsumerState<_MyDocuments> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(documentsListProvider(DocumentListType.sent).notifier)
          .loadFirstPageIfEmpty();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(documentsListProvider(DocumentListType.sent));
    if (state.documents.isEmpty) {
      if (state.isLoadingFirstPage || state.currentPage == 0) {
        return const SunaaNote(
          icon: Icons.hourglass_empty_rounded,
          text: 'جارٍ التحميل…',
        );
      }
      if (state.error != null) {
        return SunaaNote(
          icon: Icons.cloud_off_outlined,
          text: 'تعذّر تحميل مستنداتك.',
          actionLabel: 'إعادة المحاولة',
          onAction: () => ref
              .read(documentsListProvider(DocumentListType.sent).notifier)
              .refresh(),
        );
      }
      return const SunaaNote(
        icon: Icons.description_outlined,
        text: 'لم ترسل مستندات بعد.',
      );
    }
    return Column(
      children: [
        for (final d in state.documents.take(4))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AlraqiDocCard(
              document: d,
              currentUser: widget.user,
              onTap: () => context.push('/documents/${d.id}'),
            ),
          ),
      ],
    );
  }
}

class _EntryButton extends StatelessWidget {
  const _EntryButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? AppColors.onPrimary : AppColors.primary;
    return Material(
      color: filled ? AppColors.primary : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: filled ? BorderSide.none : BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: SizedBox(
          height: 47,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
