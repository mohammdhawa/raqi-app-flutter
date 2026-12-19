import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/sunaa_page.dart' show showSunaaSheet;
import '../data/attendance_repository.dart';
import '../domain/attendance_record.dart';
import '../domain/attendance_window.dart';
import '../domain/open_attempt.dart';
import 'providers/attendance_capture_recovery.dart';
import 'providers/attendance_controller.dart';
import 'providers/attendance_queue_controller.dart';
import 'providers/leave_providers.dart';
import 'providers/open_attempts_provider.dart';
import 'widgets/open_attempt_sheet.dart';

/// The one check-in/out flow, shared by the attendance screen's big button
/// and the navbar's raised button so every entry point runs the same
/// validations: the pre-flight block reasons below, then
/// [AttendanceController.checkInOrOut] (location, selfie, attendance window,
/// live attempt or offline queue, retry and sync), then the same refusal
/// dialog and «إرسال تبرير» path.

/// The action the employee would take next today.
final attendanceNextTypeProvider = Provider<AttendanceType>((ref) {
  final status = ref.watch(attendanceStatusProvider);
  return status?.opposite ?? AttendanceType.checkIn;
});

/// Today's latest valid record — its type and when it was recorded — or null
/// before the first check-in. The navbar's elapsed timer counts from it.
final latestAttendanceTodayProvider =
    Provider<({AttendanceType type, DateTime recordedAt})?>((ref) {
  return resolveLatestAttendance(
    remoteRecords: ref.watch(attendanceControllerProvider).remoteTodayRecords,
    localRecords: ref.watch(attendanceQueueProvider),
    now: ref.watch(currentLocalDayProvider),
  );
});

/// Why the next action is pre-disabled, or null when it may be attempted.
///
/// We pre-disable whenever we can already predict the server will reject the
/// attempt; the server still has the final say either way.
final attendanceBlockReasonProvider = Provider.autoDispose<String?>((ref) {
  final status = ref.watch(attendanceStatusProvider);
  final nextType = ref.watch(attendanceNextTypeProvider);
  if (nextType == AttendanceType.checkIn) {
    // A checkout for today (missing-checkout records are excluded upstream)
    // means the single daily shift is already done — no second check-in.
    // checkInBlockedReason stays in the chain even though the calendar no
    // longer blocks anything: it is the one hook a future day-off rule would
    // come back through.
    if (status == AttendanceType.checkOut) {
      return 'لقد أكملت دوام اليوم — تم تسجيل الحضور والانصراف.';
    }
    final windowReason = checkInBlockedReason(DateTime.now());
    if (windowReason != null) return windowReason;
    if (ref.watch(approvedLeaveTodayProvider).valueOrNull != null) {
      return 'لديك إجازة معتمدة اليوم — لا حاجة لتسجيل الحضور.';
    }
    return null;
  }
  // Checking out: blocked until the backend's minimum check-in→checkout gap
  // has elapsed, with a live countdown while it hasn't.
  return ref.watch(checkOutBlockedReasonProvider);
});

/// Runs the next check-in/out from any screen. A pre-flight block is shown as
/// a SnackBar instead of attempting the capture.
Future<void> runAttendanceAction(BuildContext context, WidgetRef ref) async {
  final controller = ref.read(attendanceControllerProvider);
  if (controller.isCapturing) return;
  final reason = ref.read(attendanceBlockReasonProvider);
  if (reason != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(reason)),
    );
    return;
  }
  await performAttendanceCapture(
    context,
    ref,
    ref.read(attendanceNextTypeProvider),
  );
}

/// Captures [nextType] and reports the outcome: a success SnackBar, the
/// server's refusal in a dialog (with «إرسال تبرير» when the attempt can
/// still be justified), or the capture error.
///
/// While today already has an open attempt of [nextType] — refused and not
/// explained, or explained and under review — the server would refuse a new
/// one, so nothing is captured: the employee is offered to justify it or to
/// withdraw it and record again ([resolveOpenAttempt]). [checkOpen] is off
/// for the capture right after a withdrawal: the list is still reloading and
/// would show the withdrawn attempt; the server has the final say anyway.
Future<void> performAttendanceCapture(
  BuildContext context,
  WidgetRef ref,
  AttendanceType nextType, {
  bool checkOpen = true,
}) async {
  final open = !checkOpen
      ? null
      : openAttemptToday(
          ref.read(openAttemptsProvider).valueOrNull ?? const [],
          nextType,
          DateTime.now(),
        );
  if (open != null) {
    await resolveOpenAttempt(context, ref, open, nextType);
    return;
  }

  final messenger = ScaffoldMessenger.of(context);
  final notifier = ref.read(attendanceControllerProvider.notifier);
  final ok = await notifier.checkInOrOut(nextType);
  // Whatever happened, the day's open attempts may have changed.
  ref.invalidate(openAttemptsProvider);
  if (!context.mounted) return;

  final result = ref.read(attendanceControllerProvider);
  if (ok) {
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: AppColors.approved,
        content: Text(
          result.captureSuccess ??
              (nextType == AttendanceType.checkIn
                  ? 'تم تسجيل الحضور — جارٍ المزامنة في الخلفية.'
                  : 'تم تسجيل الانصراف — جارٍ المزامنة في الخلفية.'),
        ),
      ),
    );
    notifier.clearCaptureError();
    return;
  }

  final refusal = result.attemptRefusal;
  final justifiableId = result.justifiableAttemptId;
  final blockedBy = result.openAttempt;
  final error = result.captureError;
  notifier.clearCaptureError();
  if (blockedBy != null) {
    // Nothing was attempted: the day's open attempt (which this device had
    // not heard of yet) stands in the way.
    await resolveOpenAttempt(context, ref, blockedBy, nextType);
  } else if (refusal != null) {
    // The server looked at the attempt and did not record it. A dialog, not
    // a SnackBar: the reason (outside the work location, location
    // unverified, an attendance rule) needs reading, and must not vanish.
    await showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          icon: Icon(Icons.location_off_outlined,
              color: AppColors.rejected),
          title: Text(nextType == AttendanceType.checkIn
              ? 'لم يُسجَّل الحضور'
              : 'لم يُسجَّل الانصراف'),
          content: Text(justifiableId == null
              ? refusal
              : '$refusal\n\nإن كان لديك سبب مقبول (مهمة رسمية، زيارة '
                  'ميدانية، مشكلة في تحديد الموقع…) يمكنك إرسال تبرير '
                  'تراجعه الموارد البشرية.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('حسناً'),
            ),
            if (justifiableId != null)
              FilledButton(
                key: const Key('refusal-justify-button'),
                onPressed: () {
                  Navigator.pop(ctx);
                  context.push('/attendance/justify/$justifiableId');
                },
                child: const Text('إرسال تبرير'),
              ),
          ],
        ),
      ),
    );
  } else if (error != null) {
    messenger.showSnackBar(
      SnackBar(backgroundColor: AppColors.rejected, content: Text(error)),
    );
  }
}

/// Offers what can be done about [open], the day's open attempt of
/// [nextType]: justify it, or withdraw it and capture again straight away.
Future<void> resolveOpenAttempt(
  BuildContext context,
  WidgetRef ref,
  OpenAttempt open,
  AttendanceType nextType,
) async {
  final choice = await showSunaaSheet<OpenAttemptChoice>(
    context,
    builder: (_) => OpenAttemptSheet(open: open, now: DateTime.now()),
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case OpenAttemptChoice.justify:
      await context.push('/attendance/justify/${open.id}');
      ref.invalidate(openAttemptsProvider);
    case OpenAttemptChoice.withdraw:
      final withdrawn = await withdrawAttempt(context, ref, open.id);
      if (withdrawn && context.mounted) {
        await performAttendanceCapture(context, ref, nextType,
            checkOpen: false);
      }
  }
}

/// Withdraws the employee's open attempt [attemptId] (and its pending
/// justification). True when the server took it back; on failure the
/// reason is shown and the open attempts are re-read either way.
Future<bool> withdrawAttempt(
  BuildContext context,
  WidgetRef ref,
  int attemptId, {
  bool announce = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final message =
        await ref.read(attendanceRepositoryProvider).withdrawAttempt(attemptId);
    ref.invalidate(openAttemptsProvider);
    if (announce) {
      messenger.showSnackBar(SnackBar(
        backgroundColor: AppColors.approved,
        content: Text(message),
      ));
    }
    return true;
  } on ApiFailure catch (failure) {
    ref.invalidate(openAttemptsProvider);
    messenger.showSnackBar(SnackBar(
      backgroundColor: AppColors.rejected,
      content: Text(failure.message.isNotEmpty
          ? failure.message
          : 'تعذّر سحب المحاولة. حاول مجدداً.'),
    ));
    return false;
  }
}

/// Shows startup capture recovery's one-shot result — a check-in/out
/// finished after the OS killed the app mid-camera, or one that could not
/// be. Call from a build method of whichever screen is the landing page.
/// Post-frame rather than ref.listen: recovery usually finishes before the
/// screen first builds, and a listener never sees a value that was already
/// set when it subscribed.
void showAttendanceCaptureNotice(BuildContext context, WidgetRef ref) {
  final notice = ref.watch(attendanceCaptureNoticeProvider);
  if (notice == null) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // Identity check: several builds can queue a callback for one notice.
    if (!context.mounted ||
        !identical(ref.read(attendanceCaptureNoticeProvider), notice)) {
      return;
    }
    ref.read(attendanceCaptureNoticeProvider.notifier).state = null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor:
            notice.isError ? AppColors.rejected : AppColors.approved,
        content: Text(notice.message),
      ),
    );
  });
}
