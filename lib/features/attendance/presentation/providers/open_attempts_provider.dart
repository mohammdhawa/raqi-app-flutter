import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_controller.dart';
import '../../data/attendance_repository.dart';
import '../../domain/open_attempt.dart';
import 'attendance_controller.dart';

/// How far back to look for attempts: the server's justification window is
/// at most 30 days.
const _attemptLookback = Duration(days: 30);

/// The signed-in employee's open attempts — still justifiable, or still
/// withdrawable — newest first. Empty for users who do not record
/// attendance, and on any failure: «الرئيسية»'s card and the pre-capture
/// check are shortcuts, and the server still refuses a blocked attempt
/// itself.
final openAttemptsProvider =
    FutureProvider.autoDispose<List<OpenAttempt>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user?.attendanceCheck != true) return const [];
  // Re-read after each capture: a new refusal may be open.
  ref.watch(todayAttendanceProvider);
  try {
    final from = DateTime.now().subtract(_attemptLookback);
    return await ref
        .watch(attendanceRepositoryProvider)
        .myOpenAttempts(from: DateTime(from.year, from.month, from.day));
  } catch (_) {
    return const [];
  }
});
