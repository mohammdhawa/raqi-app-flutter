import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/widgets/sunaa_ui.dart';
import '../attendance/domain/attendance_record.dart';
import '../attendance/domain/open_attempt.dart';
import '../attendance/domain/leave.dart';
import '../attendance/domain/today_attendance_item.dart';
import '../attendance/presentation/attendance_nav_state.dart';
import '../attendance/presentation/providers/attendance_controller.dart';
import '../attendance/presentation/providers/leave_providers.dart';
import '../attendance/presentation/providers/open_attempts_provider.dart';
import '../auth/domain/user.dart';
import '../auth/presentation/providers/auth_controller.dart';
import '../requests/presentation/decision_rows.dart' show arabicShortDate;

/// A card on «اليوم» that appears only when something needs the user now.
class TodaySituation {
  const TodaySituation({
    required this.id,
    required this.icon,
    required this.tint,
    required this.title,
    required this.body,
    this.actionLabel,
    this.route,
    this.dismissible = false,
  });

  /// Stable per situation, so a dismissed card stays dismissed.
  final String id;
  final IconData icon;
  final SunaaTint tint;
  final String title;
  final String body;
  final String? actionLabel;
  final String? route;

  /// Informational cards can be put away; ones that still need doing cannot.
  final bool dismissible;
}

/// The ids of cards the user put away, kept on the device.
final dismissedSituationsProvider =
    StateNotifierProvider<DismissedSituations, Set<String>>(
  (_) => DismissedSituations(),
);

class DismissedSituations extends StateNotifier<Set<String>> {
  DismissedSituations() : super(const {}) {
    _load();
  }

  static const key = 'today_dismissed_situations';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(key) ?? const [];
      if (mounted) state = {...state, ...saved};
    } catch (_) {}
  }

  Future<void> dismiss(String id) async {
    state = {...state, id};
    try {
      final prefs = await SharedPreferences.getInstance();
      // Only the most recent ids matter; keep the list from growing forever.
      final list = state.toList();
      await prefs.setStringList(
          key, list.length > 50 ? list.sublist(list.length - 50) : list);
    } catch (_) {}
  }
}

/// A decided leave stays on «اليوم» this long after the decision.
const leaveDecisionShownFor = Duration(days: 3);

/// What «اليوم» should raise, most urgent first. Pure, for tests.
List<TodaySituation> selectTodaySituations({
  required User? user,
  required DateTime now,
  List<OpenAttempt> open = const [],
  List<TodayAttendanceItem> today = const [],
  AttendanceNavState? nav,
  List<LeaveRequest> myLeaves = const [],
  Set<String> dismissed = const {},
}) {
  final out = <TodaySituation>[];
  final ymd = '${now.year}-${now.month}-${now.day}';

  // 1. A refused attempt that can still be explained. Its day and time are
  // named: it may be from an earlier day than the one on screen.
  final justifiable = open.where((a) => a.canJustify).toList();
  if (justifiable.isNotEmpty) {
    final a = justifiable.first;
    final what = a.type == AttendanceType.checkOut ? 'انصرافك' : 'حضورك';
    final deadline = a.deadline == null
        ? ''
        : ' قبل ${arabicShortDate(a.deadline!)} ${ltr(_hm(a.deadline!))}';
    final when = '${attemptDayLabel(a.attemptedAt, now)} '
        '${ltr(_hm(a.attemptedAt))}';
    out.add(TodaySituation(
      id: 'justify-${a.id}',
      icon: Icons.fact_check_outlined,
      tint: SunaaTint.rose,
      title: justifiable.length == 1
          ? 'لم يُقبل تسجيل $what'
          : 'لديك ${justifiable.length} تسجيلات يمكن تبريرها',
      body: [
        'محاولة $when',
        if (a.reasonLabel != null) a.reasonLabel!,
        'يمكنك إرسال تبرير$deadline.',
      ].join(' · '),
      actionLabel: 'إرسال تبرير',
      route: '/attendance/justify/${a.id}',
    ));
  }

  // 2. HR refused a record today: the day counts as absent until recorded
  // again, and the hero has already gone back to «حضور».
  final refused = today.where((t) => t.isRejected).toList();
  if (refused.isNotEmpty) {
    final r = refused.last;
    out.add(TodaySituation(
      id: 'refused-$ymd-${r.type.name}-${r.recordedAt.millisecondsSinceEpoch}',
      icon: Icons.gpp_maybe_outlined,
      tint: SunaaTint.rose,
      title: r.type == AttendanceType.checkOut
          ? 'رُفض تسجيل انصرافك'
          : 'رُفض تسجيل حضورك',
      body: r.rejectionMessage ?? 'سجّل مجدداً من شاشة الحضور.',
      actionLabel: 'فتح الحضور',
      route: '/attendance',
      dismissible: true,
    ));
  }

  // 3. The shift has run its length and there is still no check-out.
  final shift = nav?.shiftDuration;
  final inAt = nav?.checkedInAt;
  if (nav?.phase == AttendanceNavPhase.atWork &&
      shift != null &&
      inAt != null &&
      now.difference(inAt) >= shift) {
    out.add(TodaySituation(
      id: 'checkout-$ymd',
      icon: Icons.logout_rounded,
      tint: SunaaTint.wheat,
      title: 'انتهت مدة دوامك',
      body: 'لا تنسَ تسجيل الانصراف قبل مغادرة موقع العمل.',
      actionLabel: 'فتح الحضور',
      route: '/attendance',
      dismissible: true,
    ));
  }

  // 4. A leave decided in the last few days.
  final decided = myLeaves
      .where((l) =>
          (l.status == LeaveStatus.approved ||
              l.status == LeaveStatus.rejected) &&
          l.reviewedAt != null &&
          now.difference(l.reviewedAt!) <= leaveDecisionShownFor &&
          (l.requesterId == null || l.requesterId == user?.id))
      .toList()
    ..sort((a, b) => b.reviewedAt!.compareTo(a.reviewedAt!));
  if (decided.isNotEmpty) {
    final l = decided.first;
    final approved = l.status == LeaveStatus.approved;
    final kind = l.isExcuse ? 'الاستئذان' : (l.leaveType ?? 'الإجازة');
    out.add(TodaySituation(
      id: 'leave-${l.id}-${l.status.name}',
      icon:
          approved ? Icons.event_available_outlined : Icons.event_busy_outlined,
      tint: approved ? SunaaTint.sage : SunaaTint.rose,
      title: approved ? 'اعتُمد طلب إجازتك' : 'رُفض طلب إجازتك',
      body: '$kind · من ${arabicShortDate(l.startDate)}'
          '${l.endDate == l.startDate ? '' : ' إلى ${arabicShortDate(l.endDate)}'}',
      actionLabel: 'عرض الطلب',
      route: '/attendance/leave/requests/${l.id}',
      dismissible: true,
    ));
  }

  return out.where((s) => !dismissed.contains(s.id)).toList();
}

/// «اليوم» / «أمس» / the short date of [at], seen from [now].
String attemptDayLabel(DateTime at, DateTime now) {
  final day = DateTime(at.year, at.month, at.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'اليوم';
  if (diff == 1) return 'أمس';
  return arabicShortDate(at);
}

String _hm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// The live list for the signed-in user.
final todaySituationsProvider =
    Provider.autoDispose<List<TodaySituation>>((ref) {
  final user = ref.watch(currentUserProvider);
  final records = user?.attendanceCheck == true;
  return selectTodaySituations(
    user: user,
    now: DateTime.now(),
    open: ref.watch(openAttemptsProvider).valueOrNull ?? const [],
    today: records ? ref.watch(todayAttendanceProvider) : const [],
    nav: records ? ref.watch(attendanceNavStateProvider) : null,
    myLeaves: ref.watch(myLeaveRequestsProvider).requests,
    dismissed: ref.watch(dismissedSituationsProvider),
  );
});
