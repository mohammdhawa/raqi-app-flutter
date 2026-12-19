import 'package:doc_approval/features/attendance/domain/attendance_record.dart';
import 'package:doc_approval/features/attendance/presentation/attendance_nav_state.dart';
import 'package:doc_approval/features/attendance/presentation/widgets/attendance_nav_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final checkIn = DateTime(2026, 12, 18, 7, 58);
  final checkedIn = (type: AttendanceType.checkIn, recordedAt: checkIn);
  final checkedOut = (
    type: AttendanceType.checkOut,
    recordedAt: DateTime(2026, 12, 18, 16, 3),
  );

  AttendanceNavState resolve({
    bool enabled = true,
    bool booting = false,
    int pending = 0,
    bool leave = false,
    ({AttendanceType type, DateTime recordedAt})? latest,
    Duration? shift,
  }) =>
      resolveAttendanceNavState(
        attendanceEnabled: enabled,
        isBootstrapping: booting,
        pendingSyncCount: pending,
        onApprovedLeave: leave,
        latestToday: latest,
        shiftDuration: shift,
      );

  group('resolveAttendanceNavState', () {
    test('before check-in offers حضور', () {
      final s = resolve();
      expect(s.phase, AttendanceNavPhase.beforeCheckIn);
      expect(s.label, 'حضور');
      expect(s.tapCaptures, isTrue);
    });

    test('a check-in today is at work, counting from the check-in', () {
      final s = resolve(latest: checkedIn);
      expect(s.phase, AttendanceNavPhase.atWork);
      expect(s.label, 'انصراف');
      expect(s.checkedInAt, checkIn);
      expect(s.tapCaptures, isTrue);
      expect(
        s.elapsedAt(DateTime(2026, 12, 18, 11, 40)),
        const Duration(hours: 3, minutes: 42),
      );
    });

    test('a checkout completes the day and no longer captures', () {
      final s = resolve(latest: checkedOut);
      expect(s.phase, AttendanceNavPhase.dayComplete);
      expect(s.label, 'أكملت');
      expect(s.tapCaptures, isFalse);
    });

    test('an unsynced record outranks every other state', () {
      expect(resolve(pending: 1).phase, AttendanceNavPhase.savedOffline);
      expect(
        resolve(pending: 2, latest: checkedIn).phase,
        AttendanceNavPhase.savedOffline,
      );
      expect(
        resolve(pending: 1, leave: true).phase,
        AttendanceNavPhase.savedOffline,
      );
      expect(resolve(pending: 1).label, 'محفوظ');
    });

    test('approved leave applies only while nothing was recorded today', () {
      expect(resolve(leave: true).phase, AttendanceNavPhase.onLeave);
      expect(resolve(leave: true).label, 'إجازة');
      expect(
        resolve(leave: true, latest: checkedIn).phase,
        AttendanceNavPhase.atWork,
      );
    });

    test('while bootstrapping with no record it is loading, not idle', () {
      final s = resolve(booting: true);
      expect(s.phase, AttendanceNavPhase.loading);
      expect(s.tapCaptures, isFalse, reason: 'status unknown: no capture');
    });

    test('an account outside the attendance flow is unavailable', () {
      final s = resolve(enabled: false, latest: checkedIn, pending: 3);
      expect(s.phase, AttendanceNavPhase.unavailable);
      expect(s.tapCaptures, isFalse);
    });
  });

  group('progress', () {
    test('is null without a shift length — no invented share', () {
      final s = resolve(latest: checkedIn);
      expect(s.progressAt(DateTime(2026, 12, 18, 12)), isNull);
    });

    test('is the share of the shift, clamped to 0–1', () {
      final s = resolve(latest: checkedIn, shift: const Duration(hours: 8));
      expect(s.progressAt(checkIn.add(const Duration(hours: 2))), 0.25);
      expect(s.progressAt(checkIn.add(const Duration(hours: 12))), 1.0);
      expect(s.progressAt(checkIn.subtract(const Duration(hours: 1))), 0.0);
    });
  });

  test('formatElapsed renders H:MM', () {
    expect(formatElapsed(const Duration(hours: 3, minutes: 42)), '3:42');
    expect(formatElapsed(const Duration(minutes: 5)), '0:05');
    expect(formatElapsed(const Duration(hours: 10, minutes: 1)), '10:01');
  });

  group('AttendanceNavFace', () {
    Future<void> pumpFace(
      WidgetTester tester,
      AttendanceNavState state, {
      VoidCallback? onTap,
      VoidCallback? onLongPress,
      DateTime? now,
    }) =>
        tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Center(
                  child: AttendanceNavFace(
                    state: state,
                    now: now ?? DateTime(2026, 12, 18, 11, 40),
                    onTap: onTap,
                    onLongPress: onLongPress,
                  ),
                ),
              ),
            ),
          ),
        );

    testWidgets('before check-in shows the fingerprint and حضور',
        (tester) async {
      var taps = 0;
      await pumpFace(tester, resolve(), onTap: () => taps++);
      expect(find.byIcon(Icons.fingerprint_rounded), findsOneWidget);
      expect(find.text('حضور'), findsOneWidget);
      await tester.tap(find.byKey(const Key('attendance-nav-button')));
      expect(taps, 1);
    });

    testWidgets('at work shows elapsed H:MM and انصراف', (tester) async {
      await pumpFace(tester, resolve(latest: checkedIn));
      expect(find.byKey(const Key('nav-elapsed')), findsOneWidget);
      expect(find.text('3:42'), findsOneWidget);
      expect(find.text('انصراف'), findsOneWidget);
    });

    testWidgets('day complete, saved offline and on leave faces',
        (tester) async {
      await pumpFace(tester, resolve(latest: checkedOut));
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.text('أكملت'), findsOneWidget);

      await pumpFace(tester, resolve(pending: 1));
      expect(find.byIcon(Icons.sync_rounded), findsOneWidget);
      expect(find.text('محفوظ'), findsOneWidget);

      await pumpFace(tester, resolve(leave: true));
      expect(find.byIcon(Icons.event_available_outlined), findsOneWidget);
      expect(find.text('إجازة'), findsOneWidget);
    });

    testWidgets('a long press reaches the attendance screen in any state',
        (tester) async {
      var long = 0;
      await pumpFace(
        tester,
        resolve(latest: checkedIn),
        onLongPress: () => long++,
      );
      await tester.longPress(find.byKey(const Key('attendance-nav-button')));
      expect(long, 1);
    });
  });
}
