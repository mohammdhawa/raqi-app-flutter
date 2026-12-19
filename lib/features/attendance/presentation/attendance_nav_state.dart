import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/providers/auth_controller.dart';
import '../domain/attendance_geo.dart';
import '../domain/attendance_record.dart';
import 'attendance_action.dart';
import 'providers/attendance_controller.dart';
import 'providers/attendance_queue_controller.dart';
import 'providers/leave_providers.dart';

/// What the navbar's raised attendance button shows.
enum AttendanceNavPhase {
  /// The account is not in the attendance flow (`attendance_check` off).
  unavailable,

  /// Today's status is still being read from the server.
  loading,

  /// Before check-in: fingerprint, «حضور».
  beforeCheckIn,

  /// Checked in: elapsed time and a progress ring, «انصراف».
  atWork,

  /// Checked in and out: full ring and a check mark, «أكملت».
  dayComplete,

  /// A check-in/out waits in the offline queue: dashed ring, «محفوظ».
  savedOffline,

  /// Approved leave covers today: quiet sand calendar, «إجازة».
  onLeave,
}

class AttendanceNavState {
  const AttendanceNavState(
    this.phase, {
    this.checkedInAt,
    this.shiftDuration,
  });

  final AttendanceNavPhase phase;

  /// When today's check-in was recorded — set for [AttendanceNavPhase.atWork].
  final DateTime? checkedInAt;

  /// The planned shift length, when the server publishes one. Null today:
  /// the backend has no shift schedule, so the ring then shows elapsed time
  /// only, without claiming a share of a shift nobody configured.
  final Duration? shiftDuration;

  /// Time since check-in at [now], never negative.
  Duration elapsedAt(DateTime now) {
    final from = checkedInAt;
    if (from == null) return Duration.zero;
    final d = now.difference(from);
    return d.isNegative ? Duration.zero : d;
  }

  /// Share of the shift completed at [now], 0–1, or null when no shift length
  /// is known.
  double? progressAt(DateTime now) {
    final shift = shiftDuration;
    if (shift == null || shift.inSeconds <= 0) return null;
    final p = elapsedAt(now).inSeconds / shift.inSeconds;
    return p.clamp(0.0, 1.0);
  }

  String get label => switch (phase) {
        AttendanceNavPhase.unavailable => 'حضور',
        AttendanceNavPhase.loading => 'حضور',
        AttendanceNavPhase.beforeCheckIn => 'حضور',
        AttendanceNavPhase.atWork => 'انصراف',
        AttendanceNavPhase.dayComplete => 'أكملت',
        AttendanceNavPhase.savedOffline => 'محفوظ',
        AttendanceNavPhase.onLeave => 'إجازة',
      };

  /// Whether a tap runs the check-in/out flow, rather than opening a screen.
  bool get tapCaptures =>
      phase == AttendanceNavPhase.beforeCheckIn ||
      phase == AttendanceNavPhase.atWork;

  @override
  bool operator ==(Object other) =>
      other is AttendanceNavState &&
      other.phase == phase &&
      other.checkedInAt == checkedInAt &&
      other.shiftDuration == shiftDuration;

  @override
  int get hashCode => Object.hash(phase, checkedInAt, shiftDuration);

  @override
  String toString() => 'AttendanceNavState($phase, $checkedInAt)';
}

/// Pure resolution, exposed for tests.
///
/// Order matters: an unsynced record outranks everything (the employee must
/// see it is not on the server yet); approved leave only applies while
/// nothing was recorded today — a recorded day speaks for itself.
AttendanceNavState resolveAttendanceNavState({
  required bool attendanceEnabled,
  required bool isBootstrapping,
  required int pendingSyncCount,
  required bool onApprovedLeave,
  required ({AttendanceType type, DateTime recordedAt})? latestToday,
  Duration? shiftDuration,
}) {
  if (!attendanceEnabled) {
    return const AttendanceNavState(AttendanceNavPhase.unavailable);
  }
  if (pendingSyncCount > 0) {
    return const AttendanceNavState(AttendanceNavPhase.savedOffline);
  }
  if (latestToday == null) {
    if (onApprovedLeave) {
      return const AttendanceNavState(AttendanceNavPhase.onLeave);
    }
    if (isBootstrapping) {
      return const AttendanceNavState(AttendanceNavPhase.loading);
    }
    return const AttendanceNavState(AttendanceNavPhase.beforeCheckIn);
  }
  if (latestToday.type == AttendanceType.checkOut) {
    return const AttendanceNavState(AttendanceNavPhase.dayComplete);
  }
  return AttendanceNavState(
    AttendanceNavPhase.atWork,
    checkedInAt: latestToday.recordedAt,
    shiftDuration: shiftDuration,
  );
}

final attendanceNavStateProvider =
    Provider.autoDispose<AttendanceNavState>((ref) {
  final user = ref.watch(currentUserProvider);
  // Nothing below is read for an account outside the attendance flow:
  // watching the controller starts its server bootstrap, and the leave lookup
  // is a network call too.
  if (user?.attendanceCheck != true) {
    return const AttendanceNavState(AttendanceNavPhase.unavailable);
  }
  return resolveAttendanceNavState(
    attendanceEnabled: true,
    isBootstrapping: ref.watch(
      attendanceControllerProvider.select((s) => s.isBootstrapping),
    ),
    pendingSyncCount: ref.watch(pendingAttendanceCountProvider),
    onApprovedLeave: ref.watch(approvedLeaveTodayProvider).valueOrNull != null,
    latestToday: ref.watch(latestAttendanceTodayProvider),
  );
});

/// Whether a check-in/out capture is running — false for an account outside
/// the attendance flow, without starting the controller.
final attendanceCapturingProvider = Provider.autoDispose<bool>((ref) {
  if (ref.watch(currentUserProvider)?.attendanceCheck != true) return false;
  return ref.watch(attendanceControllerProvider.select((s) => s.isCapturing));
});

/// The geographic attendance policy for the signed-in attendance user, or
/// the legacy policy for anyone else (without starting the controller).
final attendancePolicyProvider = Provider.autoDispose<AttendanceContext>((ref) {
  if (ref.watch(currentUserProvider)?.attendanceCheck != true) {
    return AttendanceContext.legacy;
  }
  return ref.watch(
    attendanceControllerProvider.select((s) => s.attendanceContext),
  );
});
