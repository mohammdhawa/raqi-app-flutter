import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/domain/user.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../auth/presentation/widgets/session_staleness_notice.dart';
import '../../../app_update/presentation/update_available_banner.dart';
import '../../../app_update/presentation/whats_new_sheet.dart';
import '../../domain/attendance_record.dart';
import '../../domain/pending_attendance_record.dart' show AttendanceSyncStatus;
import '../../domain/today_attendance_item.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';
import '../../../requests/presentation/decision_rows.dart' show arabicDayLine;
import '../attendance_action.dart';
import '../attendance_nav_state.dart';
import '../providers/attendance_controller.dart';
import '../providers/attendance_queue_controller.dart';
import '../providers/leave_providers.dart';
import '../widgets/leave_balance_card.dart';
import '../widgets/sync_status_badge.dart';

/// Check-in/out home: status card, the big context-aware action button,
/// a pending-sync banner, and today's locally-captured records.
///
/// Doubles as the employee home screen (`/`, no back button — gated by
/// `User.isEmployee`/`attendanceCheck` in app_router.dart) and as a pushed
/// screen (`/attendance`) for other roles that have attendance enabled.
class AttendanceScreen extends ConsumerWidget {
  const AttendanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    showAttendanceCaptureNotice(context, ref);
    // A queued record the server rejects is surfaced inline on its own row in
    // "today's records" below (a red, dismissible tile carrying the server's
    // Arabic message). We deliberately don't also raise a global SnackBar for
    // it: the app has a single app-level ScaffoldMessenger, so such a SnackBar
    // lingers across navigation and reappears on unrelated screens (documents,
    // etc.). The inline tile keeps the rejection where it belongs.
    final user = ref.watch(currentUserProvider);
    final status = ref.watch(attendanceStatusProvider);
    final controllerState = ref.watch(attendanceControllerProvider);
    final todayRecords = ref.watch(todayAttendanceProvider);
    final pendingCount = ref.watch(pendingAttendanceCountProvider);
    final nextType = ref.watch(attendanceNextTypeProvider);
    // Shared with the navbar's raised button: the same pre-flight blocks.
    final disabledReason = ref.watch(attendanceBlockReasonProvider);
    final attendanceContext = controllerState.attendanceContext;
    final isCheckIn = nextType == AttendanceType.checkIn;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        bottomNavigationBar: SunaaActionBar(
          top: disabledReason == null
              ? null
              : Text(
                  disabledReason,
                  key: const Key('attendance-block-reason'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.pendingText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
          children: [
            SunaaButton(
              key: const Key('attendance-capture'),
              label: controllerState.isCapturing
                  ? 'جارٍ تحديد الموقع والتقاط الصورة…'
                  : (isCheckIn ? 'تسجيل الحضور' : 'تسجيل الانصراف'),
              icon: isCheckIn
                  ? Icons.fingerprint_rounded
                  : Icons.logout_rounded,
              loading: controllerState.isCapturing,
              onPressed: (controllerState.isCapturing || disabledReason != null)
                  ? null
                  : () => performAttendanceCapture(context, ref, nextType),
            ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const SunaaSubnav(context: 'دوامي'),
              const SessionStalenessNotice(),
              const UpdateAvailableBanner(),
              const WhatsNewLauncher(),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  // Both halves of the status: the local queue AND today's
                  // server records. Refreshing only the queue left a refusal
                  // filed by HR invisible — the one change the employee cannot
                  // cause themselves, and the one that decides which button
                  // they get.
                  onRefresh: () async {
                    await Future.wait([
                      ref.read(attendanceQueueProvider.notifier).refresh(),
                      ref.read(attendanceControllerProvider.notifier).reload(),
                    ]);
                    ref.invalidate(approvedLeaveTodayProvider);
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(19, 6, 19, 28),
                    children: [
                      SunaaPageIntro(
                        title: 'الحضور والانصراف',
                        subtitle: '${arabicDayLine(DateTime.now())} '
                            '${DateTime.now().year}',
                      ),
                      const SizedBox(height: 16),
                      _AttendanceHero(
                        status: status,
                        isLoading: controllerState.isBootstrapping,
                      ),
                      if (pendingCount > 0) ...[
                        const SizedBox(height: 12),
                        _PendingBanner(count: pendingCount),
                      ],
                      const _ApprovedLeaveBanner(),
                      if (attendanceContext.onlineOnly ||
                          attendanceContext.workLocationName != null) ...[
                        const SunaaSubhead('موقع العمل', top: 20),
                        _LiveAttendanceNote(
                          workLocationName: attendanceContext.workLocationName,
                          onlineOnly: attendanceContext.onlineOnly,
                        ),
                      ],

                      const SunaaSubhead('دوامي', top: 20),
                      SunaaCardList(
                        children: [
                          // Open to everyone: `/attendance/my-records` is
                          // auth-only and returns just the caller's own rows.
                          // The screen keeps its 403 empty state as the
                          // backstop.
                          SunaaRow(
                            key: const Key('attendance-history-link'),
                            title: 'سجل الدوام',
                            subtitle: 'التسجيلات ووقت العمل لكل يوم',
                            leading: const SunaaRowIcon(
                              Icons.schedule_rounded,
                              tint: SunaaTint.sky,
                            ),
                            trailing: const SunaaChevron(),
                            onTap: () => context.push('/attendance/history'),
                          ),
                          SunaaRow(
                            key: const Key('my-justifications-link'),
                            title: 'تبريراتي',
                            subtitle: 'متابعة التبريرات المرسلة',
                            leading: const SunaaRowIcon(
                              Icons.chat_outlined,
                              tint: SunaaTint.wheat,
                            ),
                            trailing: const SunaaChevron(),
                            onTap: () =>
                                context.push('/attendance/justifications'),
                          ),
                          if (user?.isDesignatedUnitManager == true)
                            SunaaRow(
                              key: const Key('open-my-team'),
                              title: 'فريقي',
                              subtitle: 'الموظفون الذين يتبعونك',
                              leading: const SunaaRowIcon(
                                Icons.account_tree_outlined,
                                tint: SunaaTint.lav,
                              ),
                              trailing: const SunaaChevron(),
                              onTap: () => context.push('/my-team'),
                            ),
                        ],
                      ),

                      // ── Leave management ──
                      const SizedBox(height: 14),
                      LeaveBalanceCard(
                        onTap: () => context.push('/attendance/leave'),
                      ),
                      AttendanceManagerActions(
                        user: user,
                        onRequest: () => context.push('/attendance/leave/new'),
                        onApprovals: () => context
                            .push('/attendance/leave', extra: {'tab': 1}),
                      ),

                      SunaaSubhead(
                        'سجلات اليوم',
                        meta: 'السجل الكامل',
                        onMeta: () => context.push('/attendance/history'),
                        top: 22,
                      ),
                      if (todayRecords.isEmpty)
                        const _TodayEmptyState()
                      else
                        ...todayRecords.map(
                          (r) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _TodayRecordTile(record: r),
                          ),
                        ),
                      const SizedBox(height: 12),
                      const SunaaNote(
                        'يتطلب التسجيل موقعك وصورة شخصية. تُزامن التسجيلات '
                        'المحفوظة عند عودة الاتصال.',
                      ),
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

// ═══════════════════════════════════════════════════════════════════════
//  STATUS HERO
// ═══════════════════════════════════════════════════════════════════════

/// «على رأس العمل · 3 ساعات و42 دقيقة». Reads the same state as the
/// navbar's raised button, so the two never disagree.
class _AttendanceHero extends ConsumerStatefulWidget {
  const _AttendanceHero({required this.status, required this.isLoading});

  final AttendanceType? status;
  final bool isLoading;

  @override
  ConsumerState<_AttendanceHero> createState() => _AttendanceHeroState();
}

class _AttendanceHeroState extends ConsumerState<_AttendanceHero> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  static String _duration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    String hours() => switch (h) {
          1 => 'ساعة',
          2 => 'ساعتان',
          <= 10 => '$h ساعات',
          _ => '$h ساعة',
        };
    String minutes() => switch (m) {
          1 => 'دقيقة',
          2 => 'دقيقتان',
          <= 10 => '$m دقائق',
          _ => '$m دقيقة',
        };
    if (h == 0) return m == 0 ? 'بدأت للتو' : minutes();
    if (m == 0) return hours();
    return '${hours()} و${minutes()}';
  }

  @override
  Widget build(BuildContext context) {
    final nav = ref.watch(attendanceNavStateProvider);
    final now = DateTime.now();
    final hm = DateFormat('HH:mm', 'en');
    final checkedIn = nav.checkedInAt?.toLocal();
    final shift = nav.shiftDuration;

    final (String eyebrow, String title, String? subtitle) = switch (nav.phase) {
      AttendanceNavPhase.atWork => (
          'على رأس العمل',
          _duration(nav.elapsedAt(now)),
          [
            if (checkedIn != null) 'حضور ${hm.format(checkedIn)}',
            if (checkedIn != null && shift != null)
              'الانصراف المتوقع ${hm.format(checkedIn.add(shift))}',
          ].join(' · '),
        ),
      AttendanceNavPhase.dayComplete => (
          'أكملت يومك',
          'سُجّل الحضور والانصراف',
          'يمكنك مراجعة اليوم في سجل الدوام',
        ),
      AttendanceNavPhase.savedOffline => (
          'محفوظ على الجهاز',
          'بانتظار المزامنة',
          'سيُرفع التسجيل تلقائياً عند عودة الاتصال',
        ),
      AttendanceNavPhase.onLeave => (
          'إجازة معتمدة',
          'أنت في إجازة اليوم',
          null,
        ),
      AttendanceNavPhase.beforeCheckIn => (
          'لم تسجّل حضورك بعد',
          'ابدأ يومك',
          'سجّل حضورك عند وصولك إلى موقع العمل',
        ),
      _ => switch (widget.status) {
          AttendanceType.checkIn => ('على رأس العمل', 'أنت الآن في العمل', null),
          AttendanceType.checkOut => ('خارج العمل', 'آخر تسجيل: انصراف', null),
          null => (
              widget.isLoading ? 'جارٍ التحميل' : 'لم تسجّل حضورك بعد',
              'ابدأ يومك',
              null,
            ),
        },
    };

    return SunaaHeroMini(
      key: const Key('attendance-hero'),
      eyebrow: eyebrow,
      title: title,
      subtitle: (subtitle == null || subtitle.isEmpty) ? null : subtitle,
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  PENDING-SYNC BANNER
// ═══════════════════════════════════════════════════════════════════════

/// Shown while geographic attendance is on: where the employee is expected,
/// and that a check-in is now live (server time, needs a connection) rather
/// than queued.
class _LiveAttendanceNote extends StatelessWidget {
  const _LiveAttendanceNote({
    required this.workLocationName,
    required this.onlineOnly,
  });
  final String? workLocationName;
  final bool onlineOnly;

  @override
  Widget build(BuildContext context) {
    return SunaaCard(
      key: const Key('live-attendance-note'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 92, child: CustomPaint(painter: _MapPainter())),
          SunaaRow(
            title: workLocationName ?? 'موقع العمل المعتمد',
            subtitle: onlineOnly
                ? 'يُسجَّل الحضور بوقت الخادم مع موقعك لحظة التسجيل فقط، '
                    'ويتطلب اتصالاً بالإنترنت.'
                : 'يُتحقّق من موقعك لحظة التسجيل.',
            leading: const SunaaRowIcon(Icons.apartment_rounded),
          ),
        ],
      ),
    );
  }
}

/// A quiet site-plan backdrop: grid, a road and the work-site radius. It
/// shows no live position — the app only reads the location at capture.
class _MapPainter extends CustomPainter {
  const _MapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.pick(const Color(0xFFE9EFE6), const Color(0xFF1F2926)));
    final grid = Paint()
      ..color = AppColors.pick(const Color(0xFFD5DFD2), const Color(0xFF2C3833))
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final road = Paint()
      ..color = AppColors.pick(const Color(0xBFFFFFFF), const Color(0xFF33403A))
      ..strokeWidth = 14;
    canvas.drawLine(Offset(size.width * 0.38, size.height),
        Offset(size.width * 0.52, 0), road);
    canvas.drawLine(Offset(size.width * 0.2, 0),
        Offset(size.width * 0.8, size.height), road..strokeWidth = 9);
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(c, 38, Paint()..color = AppColors.pick(const Color(0x22154836), const Color(0x33AFD6B4)));
    final dash = Paint()
      ..color = AppColors.pick(const Color(0xFF5E7B66), const Color(0xFF8FB39A))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    const n = 28;
    for (var i = 0; i < n; i += 2) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: 38),
          i * 2 * math.pi / n, 2 * math.pi / n, false, dash);
    }
    _paintPin(canvas, c);
  }

  /// The design's map pin: an outlined `location_on` glyph centred on the
  /// work-site circle. Decorative — not the employee's position.
  static void _paintPin(Canvas canvas, Offset centre) {
    const icon = Icons.location_on_outlined;
    const size = 22.0;
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          inherit: false,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          height: 1,
          color: AppColors.primary,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(centre.dx - tp.width / 2, centre.dy - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PendingBanner extends ConsumerWidget {
  const _PendingBanner({required this.count});
  final int count;

  /// Escape hatch for a queue the server never accepts: confirm, then drop
  /// every pending record. Guarded by a dialog because it's irreversible —
  /// these records can't reach the server anymore either way.
  Future<void> _confirmDiscard(BuildContext context, WidgetRef ref) async {
    final shouldDiscard = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('حذف السجلات المعلّقة'),
          content: Text(
            'سيتم حذف $count سجلًا لم يتمكن التطبيق من مزامنتها مع الخادم. '
            'لا يمكن التراجع عن هذا الإجراء. هل تريد المتابعة؟',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                'حذف',
                style: TextStyle(color: AppColors.rejected),
              ),
            ),
          ],
        ),
      ),
    );
    if (shouldDiscard == true) {
      await ref.read(attendanceQueueProvider.notifier).discardPending();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.pendingBg,
        borderRadius: BorderRadius.circular(AppColors.rLg),
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_upload_outlined,
            color: AppColors.pendingText,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              count == 1
                  ? 'يوجد سجل واحد بانتظار المزامنة — سيُرفع تلقائيًا عند توفر الاتصال.'
                  : 'يوجد $count سجلات بانتظار المزامنة — ستُرفع تلقائيًا عند توفر الاتصال.',
              style: AppTheme.bodyS(color: AppColors.pendingText),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _confirmDiscard(context, ref),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                'حذف',
                style: AppTheme.bodyS(color: AppColors.pendingText).copyWith(
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  TODAY'S RECORDS
// ═══════════════════════════════════════════════════════════════════════

class _TodayRecordTile extends ConsumerWidget {
  const _TodayRecordTile({required this.record});
  final TodayAttendanceItem record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCheckIn = record.type == AttendanceType.checkIn;
    final isFailed = record.status == AttendanceSyncStatus.failed;
    // A refused record outranks every other tint: it is the one state where the
    // employee has to act, and it must never wear the green of a record that
    // counts.
    final tint = record.isRejected
        ? AppColors.rejected
        : record.isMissingCheckout
            ? AppColors.pending
            : isCheckIn
                ? AppColors.approved
                : AppColors.text2;
    final workHours = record.workHours;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.rLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isCheckIn ? Icons.login_rounded : Icons.logout_rounded,
                  color: tint,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.type.arabicLabel,
                      style: AppTheme.label().copyWith(
                        decoration: record.isRejected
                            ? TextDecoration.lineThrough
                            : null,
                        color: record.isRejected ? AppColors.text2 : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormat('HH:mm').format(record.recordedAt),
                      style: AppTheme.captionS(color: AppColors.text2),
                    ),
                    // Worked hours live on the checkout row — and a refused one
                    // contributed none, so they would be a lie here.
                    if (!isCheckIn &&
                        workHours != null &&
                        !record.isRejected) ...[
                      const SizedBox(height: 2),
                      Text(
                        'ساعات العمل: ${formatWorkHours(workHours)}',
                        style: AppTheme.captionS(color: AppColors.text2),
                      ),
                    ],
                  ],
                ),
              ),
              if (record.isRejected)
                const _RejectedChip()
              else if (record.isMissingCheckout)
                const _IncompleteDayChip()
              else
                SyncStatusBadge(status: record.status),
            ],
          ),

          // Why HR refused the record. Spelled out on the row itself: the push
          // notification is long gone by the time they open the app, and
          // without the reason they cannot know what to do differently.
          if (record.isRejected && record.rejectionMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.rejectedBg,
                borderRadius: BorderRadius.circular(AppColors.rMd),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.gpp_bad_outlined,
                    color: AppColors.rejected,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.rejectionMessage!,
                          style: AppTheme.captionS(color: AppColors.rejected),
                        ),
                        // The refusal frees the day's check-in slot again, and
                        // saying so is the whole point of showing this row: the
                        // employee was told to record the day again and needs
                        // to know they still can.
                        if (record.type == AttendanceType.checkIn) ...[
                          const SizedBox(height: 4),
                          Text(
                            'يمكنك إعادة تسجيل الحضور لهذا اليوم.',
                            style: AppTheme.captionS(color: AppColors.text2)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // A server-rejected queued entry: show why, with a dismiss action.
          if (isFailed && record.errorMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.rejectedBg,
                borderRadius: BorderRadius.circular(AppColors.rMd),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.rejected,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      record.errorMessage!,
                      style: AppTheme.captionS(color: AppColors.rejectedText),
                    ),
                  ),
                  if (record.localId != null)
                    GestureDetector(
                      onTap: () => ref
                          .read(attendanceQueueProvider.notifier)
                          .dismiss(record.localId!),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 4, left: 2),
                        child: Icon(
                          Icons.close_rounded,
                          color: AppColors.rejectedText,
                          size: 18,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Marks a check-in the employee never closed (server `missing_checkout`),
/// so the day reads as incomplete rather than a full day worked.
/// Badge on a record HR refused. Deliberately the same shape as the
/// incomplete-day chip — it replaces the sync badge, because "synced" is true
/// but beside the point once the server has thrown the record out.
class _RejectedChip extends StatelessWidget {
  const _RejectedChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.rejectedBg,
        borderRadius: BorderRadius.circular(AppColors.rSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.gpp_bad_outlined,
            color: AppColors.rejected,
            size: 14,
          ),
          const SizedBox(width: 4),
          Text(
            'غير مقبول',
            style: AppTheme.captionS(color: AppColors.rejected).copyWith(
              fontWeight: FontWeight.w600,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _IncompleteDayChip extends StatelessWidget {
  const _IncompleteDayChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.pendingBg,
        borderRadius: BorderRadius.circular(AppColors.rSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.report_gmailerrorred_outlined,
            color: AppColors.pendingText,
            size: 14,
          ),
          const SizedBox(width: 4),
          Text(
            'بدون انصراف',
            style: AppTheme.captionS(color: AppColors.pendingText).copyWith(
              fontWeight: FontWeight.w600,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayEmptyState extends StatelessWidget {
  const _TodayEmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.surface2,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Icon(
              Icons.event_note_outlined,
              color: AppColors.text3,
              size: 26,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'لا توجد تسجيلات اليوم بعد',
            style: AppTheme.label(color: AppColors.text2),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  LEAVE — approved-leave-today banner & manager actions
// ═══════════════════════════════════════════════════════════════════════

/// Surfaces "إجازة معتمدة" when the user has an approved leave covering
/// today. Renders nothing otherwise (or while loading / on error).
class _ApprovedLeaveBanner extends ConsumerWidget {
  const _ApprovedLeaveBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leave = ref.watch(approvedLeaveTodayProvider).valueOrNull;
    if (leave == null) return const SizedBox.shrink();

    final df = DateFormat('yyyy/MM/dd');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.approvedBg,
          borderRadius: BorderRadius.circular(AppColors.r2xl),
          border: Border.all(color: AppColors.approved.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.approved,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.beach_access_rounded,
                  color: AppColors.onSolid, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('إجازة معتمدة', style: AppTheme.title()),
                  const SizedBox(height: 2),
                  Text(
                    'أنت في إجازة معتمدة اليوم '
                    '(${df.format(leave.startDate)} — ${df.format(leave.endDate)}).',
                    style: AppTheme.bodyS(color: AppColors.approvedText),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The real role gate around the manager-only leave affordances.
///
/// Kept as a widget so its deny-by-default behaviour can be rendered directly
/// in an authorization widget test without bootstrapping attendance services.
class AttendanceManagerActions extends StatelessWidget {
  const AttendanceManagerActions({
    required this.user,
    required this.onRequest,
    required this.onApprovals,
    super.key,
  });

  final User? user;
  final VoidCallback onRequest;
  final VoidCallback onApprovals;

  @override
  Widget build(BuildContext context) {
    if (user?.isManager != true) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: _LeaveActions(onRequest: onRequest, onApprovals: onApprovals),
    );
  }
}

/// Manager-only quick actions: submit a request and open the approvals tab.
class _LeaveActions extends StatelessWidget {
  const _LeaveActions({required this.onRequest, required this.onApprovals});

  final VoidCallback onRequest;
  final VoidCallback onApprovals;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: onRequest,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              minimumSize: const Size.fromHeight(46),
            ),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('طلب إجازة'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onApprovals,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(color: AppColors.primary, width: 1.5),
              minimumSize: const Size.fromHeight(46),
            ),
            icon: const Icon(Icons.fact_check_outlined, size: 18),
            label: const Text('طلبات للموافقة'),
          ),
        ),
      ],
    );
  }
}
