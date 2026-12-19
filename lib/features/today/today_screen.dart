import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/sunaa_ui.dart';
import '../app_update/presentation/update_available_banner.dart';
import '../app_update/presentation/whats_new_sheet.dart';
import '../attendance/domain/attendance_record.dart';
import '../attendance/presentation/attendance_action.dart';
import '../attendance/presentation/attendance_nav_state.dart';
import '../attendance/presentation/providers/attendance_controller.dart';
import '../attendance/presentation/providers/attendance_queue_controller.dart';
import '../attendance/presentation/providers/leave_providers.dart';
import '../attendance/presentation/providers/open_attempts_provider.dart';
import '../attendance/presentation/widgets/attendance_nav_button.dart'
    show formatElapsed;
import '../auth/domain/user.dart';
import '../auth/presentation/providers/auth_controller.dart';
import '../auth/presentation/widgets/session_staleness_notice.dart';
import '../notifications/presentation/providers/notifications_controller.dart';
import '../notifications/presentation/widgets/notification_bell_icon.dart';
import '../requests/presentation/decision_rows.dart';
import '../requests/presentation/pending_decisions_provider.dart';
import '../team/data/team_repository.dart';
import 'team_today_strip.dart';
import 'today_situations.dart';

/// A quick action tile on the Today screen.
enum TodayAction {
  newDocument('مستند جديد', Icons.note_add_outlined, SunaaTint.sage),
  requestLeave('طلب إجازة', Icons.event_outlined, SunaaTint.wheat),
  myTeam('فريقي', Icons.account_tree_outlined, SunaaTint.sky),
  justifications('تبريراتي', Icons.fact_check_outlined, SunaaTint.rose),
  leaveBalance('رصيد الإجازات', Icons.beach_access_outlined, SunaaTint.lav),
  history('سجل الحضور', Icons.history_rounded, SunaaTint.sky);

  const TodayAction(this.label, this.icon, this.tint);
  final String label;
  final IconData icon;
  final SunaaTint tint;

  String get route => switch (this) {
        TodayAction.newDocument => '/documents/new',
        TodayAction.requestLeave => '/attendance/leave/new',
        TodayAction.myTeam => '/my-team',
        TodayAction.justifications => '/attendance/justifications',
        TodayAction.leaveBalance => '/attendance/leave',
        TodayAction.history => '/attendance/history',
      };
}

/// The four quick actions [user] may take, in priority order. Each is gated
/// on the same capability as the screen it opens, so an unknown role never
/// sees a document action.
///
/// For anyone who records attendance «سجل الحضور» leads: the day's records,
/// and from there any refused attempt and its justification. A refusal that
/// can still be explained is raised by its own card above, not here.
List<TodayAction> todayQuickActions(User? user) {
  final attends = user?.attendanceCheck == true;
  final actions = <TodayAction>[
    if (attends) TodayAction.history,
    if (user?.canUseDocumentWorkflow == true) TodayAction.newDocument,
    TodayAction.requestLeave,
    if (user?.isDesignatedUnitManager == true) TodayAction.myTeam,
    if (attends) TodayAction.justifications,
    TodayAction.leaveBalance,
    if (!attends) TodayAction.history,
  ];
  return actions.take(4).toList();
}

/// اليوم — the landing tab for every role: today's attendance, quick
/// actions, what waits on the user's decision and the latest update.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  Future<void> _refresh(WidgetRef ref, User? user) async {
    ref.invalidate(pendingDecisionsProvider);
    ref.invalidate(openAttemptsProvider);
    if (user?.canViewTeam == true) ref.invalidate(teamDayProvider(teamToday()));
    if (ref.exists(myLeaveRequestsProvider)) {
      unawaited(ref.read(myLeaveRequestsProvider.notifier).refresh());
    }
    if (user?.attendanceCheck == true) {
      ref.invalidate(approvedLeaveTodayProvider);
      await Future.wait([
        ref.read(attendanceQueueProvider.notifier).refresh(),
        ref.read(attendanceControllerProvider.notifier).reload(),
      ]);
    }
    await ref.read(notificationsListProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    showAttendanceCaptureNotice(context, ref);
    final user = ref.watch(currentUserProvider);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final wantsDecisions =
        readsDocumentDecisions(user) || readsLeaveDecisions(user);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const SessionStalenessNotice(),
              const UpdateAvailableBanner(),
              const WhatsNewLauncher(),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => _refresh(ref, user),
                  child: ListView(
                    key: const PageStorageKey('today-list'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(19, 0, 19, bottom + 16),
                    children: [
                      SunaaBrandBar(
                        actions: [
                          const NotificationBellIcon(onLight: true),
                          InkWell(
                            key: const Key('today-avatar'),
                            customBorder: const CircleBorder(),
                            onTap: () => context.go('/me'),
                            child: SunaaAvatar(name: user?.name ?? ''),
                          ),
                        ],
                      ),
                      _Greeting(user: user),
                      if (user?.attendanceCheck == true) ...[
                        const SizedBox(height: 14),
                        const _AttendanceHero(),
                        const _LocationLine(),
                      ],
                      const _SituationCards(),
                      const SunaaSectionHeader(title: 'إجراءات سريعة'),
                      _QuickActions(actions: todayQuickActions(user)),
                      if (user?.canViewTeam == true) const TeamTodayStrip(),
                      if (wantsDecisions) const _PendingSection(),
                      const _LatestUpdate(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Greeting extends ConsumerWidget {
  const _Greeting({required this.user});

  final User? user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final first = (user?.name ?? '').trim().split(RegExp(r'\s+')).first;
    final hello = now.hour < 12 ? 'صباح الخير' : 'مساء الخير';
    final site = user?.attendanceCheck == true
        ? ref.watch(attendancePolicyProvider).workLocationName
        : null;
    final unit =
        site ?? user?.officeName ?? user?.sectionName ?? user?.departmentName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          arabicDayLine(now),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.text2,
          ),
        ),
        Text(
          first.isEmpty ? hello : '$hello، $first',
          style: AppTheme.display().copyWith(fontSize: 27, height: 1.4),
        ),
        if (unit != null && unit.isNotEmpty)
          Row(
            children: [
              Icon(Icons.apartment_rounded, size: 15, color: AppColors.text2),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  unit,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: AppColors.text2),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

String _hm(DateTime d) {
  final l = d.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

/// Today's attendance in the forest hero, ticking while it is on screen.
class _AttendanceHero extends ConsumerStatefulWidget {
  const _AttendanceHero();

  @override
  ConsumerState<_AttendanceHero> createState() => _AttendanceHeroState();
}

class _AttendanceHeroState extends ConsumerState<_AttendanceHero> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 15),
      (_) => mounted ? setState(() {}) : null,
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nav = ref.watch(attendanceNavStateProvider);
    final records = ref.watch(todayAttendanceProvider);
    final blockReason = ref.watch(attendanceBlockReasonProvider);
    final capturing = ref.watch(attendanceCapturingProvider);
    final now = DateTime.now();

    DateTime? firstIn;
    DateTime? lastOut;
    for (final r in records.reversed) {
      if (r.isRejected || r.isMissingCheckout) continue;
      if (r.type == AttendanceType.checkIn) firstIn ??= r.recordedAt;
      if (r.type == AttendanceType.checkOut) lastOut = r.recordedAt;
    }

    late final String eyebrow;
    late final String big;
    late final String info;
    String? buttonLabel;
    IconData buttonIcon = Icons.arrow_back_rounded;
    VoidCallback? onButton;

    switch (nav.phase) {
      case AttendanceNavPhase.loading:
        eyebrow = 'جارٍ تحميل حالة الحضور…';
        big = _hm(now);
        info = 'الوقت الآن';
      case AttendanceNavPhase.beforeCheckIn:
      case AttendanceNavPhase.unavailable:
        eyebrow = 'لم تسجّل حضورك بعد';
        big = _hm(now);
        info = 'الوقت الآن';
        buttonLabel = 'تسجيل الحضور';
        buttonIcon = Icons.fingerprint_rounded;
        onButton = () => runAttendanceAction(context, ref);
      case AttendanceNavPhase.atWork:
        eyebrow = 'في العمل منذ ${ltr(_hm(nav.checkedInAt!))}';
        big = formatElapsed(nav.elapsedAt(now));
        info = 'مدة الحضور اليوم';
        buttonLabel = 'تسجيل الانصراف';
        buttonIcon = Icons.logout_rounded;
        onButton = () => runAttendanceAction(context, ref);
      case AttendanceNavPhase.dayComplete:
        eyebrow = 'أكملت دوام اليوم';
        big = firstIn != null && lastOut != null
            ? formatElapsed(lastOut.difference(firstIn))
            : '—';
        info = [
          if (firstIn != null) 'الحضور ${ltr(_hm(firstIn))}',
          if (lastOut != null) 'الانصراف ${ltr(_hm(lastOut))}',
        ].join(' · ');
        buttonLabel = 'سجل اليوم';
        buttonIcon = Icons.receipt_long_outlined;
        onButton = () => context.push('/attendance');
      case AttendanceNavPhase.savedOffline:
        eyebrow = 'تسجيل محفوظ على الجهاز';
        big = _hm(now);
        info = 'يُرسل تلقائياً عند توفر الاتصال';
        buttonLabel = 'عرض التفاصيل';
        buttonIcon = Icons.sync_rounded;
        onButton = () => context.push('/attendance');
      case AttendanceNavPhase.onLeave:
        final leave = ref.watch(approvedLeaveTodayProvider).valueOrNull;
        eyebrow = 'إجازة معتمدة اليوم';
        big = 'إجازة';
        info = leave == null
            ? ''
            : '${leave.leaveType ?? 'إجازة'} · حتى ${arabicShortDate(leave.endDate)}';
        buttonLabel = 'تفاصيل الإجازة';
        buttonIcon = Icons.event_available_outlined;
        onButton = leave == null
            ? null
            : () => context.push('/attendance/leave/requests/${leave.id}');
    }

    final isTime = !(nav.phase == AttendanceNavPhase.onLeave);
    return SunaaHero(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HeroEyebrow(eyebrow),
          const SizedBox(height: 6),
          Text(
            big,
            key: const Key('today-hero-big'),
            textDirection: isTime ? TextDirection.ltr : null,
            style: isTime
                ? AppTheme.latin(
                    size: 36,
                    weight: FontWeight.w600,
                    color: Colors.white,
                    height: 1.15,
                  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()])
                : AppTheme.display(color: Colors.white)
                    .copyWith(fontSize: 30, height: 1.2),
          ),
          if (info.isNotEmpty)
            Text(
              info,
              style: TextStyle(fontSize: 12, color: AppColors.heroText2),
            ),
          if (buttonLabel != null) ...[
            const SizedBox(height: 11),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _HeroButton(
                  key: const Key('today-hero-action'),
                  label: buttonLabel,
                  icon: buttonIcon,
                  busy: capturing && nav.tapCaptures,
                  onTap: onButton,
                ),
                // Why the action is held back (the minimum check-in→checkout
                // gap's countdown, approved leave) — visible before tapping.
                if (nav.tapCaptures && blockReason != null)
                  Text(
                    blockReason,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.heroText2,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroButton extends StatelessWidget {
  const _HeroButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.busy = false,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFE6D4A5),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy)
                  const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF302D20),
                    ),
                  )
                else
                  Icon(icon, size: 16, color: const Color(0xFF302D20)),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF302D20),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The work-location line under the hero. The app learns the geographic
/// result only when an attempt is judged, so it shows the configured site
/// and policy rather than a live distance.
class _LocationLine extends ConsumerWidget {
  const _LocationLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctx = ref.watch(attendancePolicyProvider);
    final parts = <String>[
      if (ctx.workLocationName != null) 'موقع العمل: ${ctx.workLocationName}',
      if (ctx.isEnforced)
        'يُتحقق من موقعك عند التسجيل'
      else if (ctx.modeLabel != null)
        ctx.modeLabel!,
      if (ctx.onlineOnly) 'يتطلب اتصالاً بالإنترنت',
    ];
    if (parts.isEmpty) return const SizedBox(height: 4);
    return Padding(
      padding: const EdgeInsets.fromLTRB(3, 8, 3, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.place_outlined,
                size: 15,
                color: AppColors.pick(
                    const Color(0xFF4B6755), const Color(0xFFA9C6AF))),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              parts.join(' · '),
              style: TextStyle(
                  fontSize: 11,
                  color: AppColors.pick(
                      const Color(0xFF4B6755), const Color(0xFFA9C6AF))),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.actions});

  final List<TodayAction> actions;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) const SizedBox(width: 7),
          Expanded(
            child: InkWell(
              key: Key('quick-${actions[i].name}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.push(actions[i].route),
              child: Column(
                children: [
                  Container(
                    height: 46,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: actions[i].tint.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      actions[i].icon,
                      size: 22,
                      color: actions[i].tint.foreground,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    actions[i].label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Cards that appear only when something needs the user now: a refused
/// attempt to justify, a record HR refused, a shift past its length with no
/// check-out, a leave just decided. At most two, most urgent first.
class _SituationCards extends ConsumerWidget {
  const _SituationCards();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(todaySituationsProvider).take(2).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          for (final s in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SituationCard(situation: s),
            ),
        ],
      ),
    );
  }
}

class _SituationCard extends ConsumerWidget {
  const _SituationCard({required this.situation});

  final TodaySituation situation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = situation;
    final route = s.route;
    return SunaaCard(
      key: Key('situation-${s.id}'),
      onTap: route == null ? null : () => context.push(route),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 6, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SunaaIconBox(icon: s.icon, tint: s.tint, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s.body,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: AppColors.text2,
                  ),
                ),
                if (s.actionLabel != null && route != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      s.actionLabel!,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: s.tint.foreground,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (s.dismissible)
            IconButton(
              key: Key('situation-dismiss-${s.id}'),
              tooltip: 'إخفاء',
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close_rounded, size: 18, color: AppColors.text3),
              onPressed: () =>
                  ref.read(dismissedSituationsProvider.notifier).dismiss(s.id),
            ),
        ],
      ),
    );
  }
}

/// «بانتظار اعتمادك»: the first few items awaiting the user, with a link to
/// the full Requests tab.
class _PendingSection extends ConsumerWidget {
  const _PendingSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(pendingDecisionsProvider);
    final data = async.valueOrNull;
    final total = data?.total ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SunaaSectionHeader(
          title: 'بانتظار اعتمادك',
          linkLabel: total > 0 ? 'الكل ($total)' : 'الطلبات',
          linkKey: const Key('today-pending-all'),
          onLink: () => context.go('/requests'),
        ),
        if (data == null && async.isLoading)
          const SunaaNote(
            icon: Icons.hourglass_empty_rounded,
            text: 'جارٍ التحميل…',
          )
        else if (data == null)
          SunaaNote(
            icon: Icons.cloud_off_outlined,
            text: 'تعذّر تحميل ما ينتظر قرارك.',
            actionLabel: 'إعادة المحاولة',
            onAction: () => ref.invalidate(pendingDecisionsProvider),
          )
        else if (total == 0)
          SunaaNote(
            icon: data.anyFailed
                ? Icons.cloud_off_outlined
                : Icons.task_alt_rounded,
            text: data.anyFailed
                ? 'تعذّر تحميل بعض الطلبات.'
                : 'لا شيء بانتظار قرارك الآن.',
            actionLabel: data.anyFailed ? 'إعادة المحاولة' : null,
            onAction: () => ref.invalidate(pendingDecisionsProvider),
          )
        else
          PendingDecisionsList(
            documents: data.documents,
            leaves: data.leaves,
            userId: ref.watch(currentUserProvider)?.id,
            limit: 3,
          ),
      ],
    );
  }
}

/// «آخر تحديث»: the newest notification, opening the notifications list.
class _LatestUpdate extends ConsumerWidget {
  const _LatestUpdate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationsListProvider);
    final latest =
        state.notifications.isEmpty ? null : state.notifications.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SunaaSectionHeader(
          title: 'آخر تحديث',
          linkLabel: 'الإشعارات',
          onLink: () => context.push('/notifications'),
        ),
        if (latest == null)
          SunaaNote(
            icon: Icons.notifications_none_rounded,
            text: state.isLoadingFirstPage
                ? 'جارٍ التحميل…'
                : state.error != null
                    ? 'تعذّر تحميل الإشعارات.'
                    : 'لا توجد إشعارات بعد.',
          )
        else
          SunaaCard(
            key: const Key('today-latest'),
            onTap: () => context.push('/notifications'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                SunaaIconBox(
                  icon: latest.readAt == null
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_none_rounded,
                  size: 34,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        latest.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      Text(
                        latest.body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.text2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  relativeWhen(latest.createdAt, DateTime.now()),
                  style: TextStyle(fontSize: 10, color: AppColors.text2),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
