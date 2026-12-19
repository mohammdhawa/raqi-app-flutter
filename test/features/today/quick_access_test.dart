import 'package:doc_approval/core/services/app_shortcuts.dart';
import 'package:doc_approval/features/attendance/domain/attendance_geo.dart';
import 'package:doc_approval/features/attendance/domain/attendance_record.dart';
import 'package:doc_approval/features/attendance/domain/open_attempt.dart';
import 'package:doc_approval/features/attendance/domain/leave.dart';
import 'package:doc_approval/features/attendance/presentation/attendance_nav_state.dart';
import 'package:doc_approval/features/auth/domain/user.dart';
import 'package:doc_approval/features/documents/domain/document.dart';
import 'package:doc_approval/features/requests/presentation/decision_rows.dart';
import 'package:doc_approval/features/today/today_screen.dart';
import 'package:doc_approval/features/today/today_situations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/redesign_fakes.dart';

final _now = DateTime(2026, 12, 18, 15, 0);

OpenAttempt _attempt(int id, {DateTime? at}) => OpenAttempt(
      id: id,
      type: AttendanceType.checkIn,
      attemptedAt: at ?? _now.subtract(const Duration(hours: 6)),
      deadline: _now.add(const Duration(days: 2)),
      reasonLabel: 'خارج نطاق موقع العمل',
      canJustify: true,
      canWithdraw: true,
    );

LeaveRequest _leave(
  int id,
  LeaveStatus status, {
  DateTime? reviewedAt,
  int? requesterId,
  int? managerId,
  bool? canReview,
  List<LeaveApprovalStep> approvals = const [],
  DateTime? createdAt,
}) =>
    LeaveRequest(
      id: id,
      startDate: DateTime(2026, 12, 20),
      endDate: DateTime(2026, 12, 22),
      status: status,
      leaveType: 'إجازة سنوية',
      reviewedAt: reviewedAt,
      requesterId: requesterId,
      managerId: managerId,
      canReview: canReview,
      approvals: approvals,
      createdAt: createdAt,
      days: 3,
    );

void main() {
  group('Today situations', () {
    test('nothing to raise → no cards', () {
      expect(selectTodaySituations(user: employee, now: _now), isEmpty);
    });

    test('a justifiable attempt leads, with its deadline and route', () {
      final s = selectTodaySituations(
        user: employee,
        now: _now,
        open: [_attempt(7)],
        myLeaves: [
          _leave(1, LeaveStatus.approved,
              reviewedAt: _now.subtract(const Duration(hours: 1))),
        ],
      );
      expect(s.first.id, 'justify-7');
      expect(s.first.route, '/attendance/justify/7');
      expect(s.first.title, 'لم يُقبل تسجيل حضورك');
      expect(s.first.body, contains('خارج نطاق موقع العمل'));
      expect(s.first.body, startsWith('محاولة اليوم'));
      expect(s.first.dismissible, isFalse,
          reason: 'it expires; it must not be put away');
      expect(s.last.id, 'leave-1-approved');
    });

    test('several justifiable attempts are counted', () {
      final s = selectTodaySituations(
        user: employee,
        now: _now,
        open: [_attempt(9), _attempt(8)],
      );
      expect(s.single.title, 'لديك 2 تسجيلات يمكن تبريرها');
      expect(s.single.route, '/attendance/justify/9');
    });

    test('the card names an earlier day, so it is not read as today', () {
      final yesterday = DateTime(2026, 12, 17, 14, 23);
      final s = selectTodaySituations(
        user: employee,
        now: _now,
        open: [_attempt(5, at: yesterday)],
      );
      expect(s.single.body, startsWith('محاولة أمس'));
      expect(attemptDayLabel(DateTime(2026, 12, 10, 9), _now),
          isNot(anyOf('اليوم', 'أمس')));
    });

    test('an attempt under review raises no justify card', () {
      final s = selectTodaySituations(
        user: employee,
        now: _now,
        open: [
          OpenAttempt(
            id: 6,
            type: AttendanceType.checkIn,
            attemptedAt: _now.subtract(const Duration(hours: 2)),
            canWithdraw: true,
            underReview: true,
          ),
        ],
      );
      expect(s, isEmpty);
    });

    test('a shift past its length with no check-out reminds once a day', () {
      final nav = AttendanceNavState(
        AttendanceNavPhase.atWork,
        checkedInAt: _now.subtract(const Duration(hours: 9)),
        shiftDuration: const Duration(hours: 8),
      );
      final s = selectTodaySituations(user: employee, now: _now, nav: nav);
      expect(s.single.id, 'checkout-2026-12-18');
      expect(s.single.route, '/attendance');

      final early = AttendanceNavState(
        AttendanceNavPhase.atWork,
        checkedInAt: _now.subtract(const Duration(hours: 3)),
        shiftDuration: const Duration(hours: 8),
      );
      expect(selectTodaySituations(user: employee, now: _now, nav: early),
          isEmpty);
    });

    test('a leave decision shows for three days, then goes', () {
      List<TodaySituation> at(Duration ago) => selectTodaySituations(
            user: employee,
            now: _now,
            myLeaves: [
              _leave(4, LeaveStatus.rejected, reviewedAt: _now.subtract(ago)),
            ],
          );
      expect(at(const Duration(days: 2)).single.title, 'رُفض طلب إجازتك');
      expect(at(const Duration(days: 4)), isEmpty);
    });

    test('pending leaves and other people\'s leaves are not decisions', () {
      final s = selectTodaySituations(
        user: employee,
        now: _now,
        myLeaves: [
          _leave(5, LeaveStatus.pending),
          _leave(6, LeaveStatus.approved,
              reviewedAt: _now, requesterId: employee.id + 100),
        ],
      );
      expect(s, isEmpty);
    });

    test('a dismissed card stays dismissed', () {
      final s = selectTodaySituations(
        user: employee,
        now: _now,
        myLeaves: [_leave(1, LeaveStatus.approved, reviewedAt: _now)],
        dismissed: {'leave-1-approved'},
      );
      expect(s, isEmpty);
    });
  });

  group('quick actions', () {
    test('«سجل الحضور» leads for anyone who records attendance', () {
      const attendee = User(
          id: 50, name: 'م', email: '', role: 'employee', attendanceCheck: true);
      final actions = todayQuickActions(attendee);
      expect(actions.first, TodayAction.history);
      expect(actions.length, 4);
      expect(TodayAction.history.route, '/attendance/history');
      expect(TodayAction.values.map((a) => a.label),
          isNot(contains('إرسال تبرير')));
    });

    test('someone who does not record attendance keeps it last', () {
      const noAttendance = User(id: 51, name: 'م', email: '', role: 'employee');
      final actions = todayQuickActions(noAttendance);
      expect(actions.first, isNot(TodayAction.history));
      expect(actions, isNot(contains(TodayAction.justifications)));
    });
  });

  group('Requests ordering', () {
    test('waiting labels', () {
      expect(waitingLabel(_now, _now), 'وصل اليوم');
      expect(waitingLabel(_now.subtract(const Duration(days: 1)), _now),
          'منذ أمس');
      expect(waitingLabel(_now.subtract(const Duration(days: 2)), _now),
          'منذ يومين');
      expect(waitingLabel(_now.subtract(const Duration(days: 4)), _now),
          'منذ 4 أيام');
      expect(waitingLabel(_now.subtract(const Duration(days: 12)), _now),
          'منذ 12 يوماً');
    });

    test('a sequential document waits from the previous signature', () {
      final signed = _now.subtract(const Duration(days: 1));
      final d = Document(
        id: 1,
        title: 't',
        status: DocumentStatus.pending,
        workflowMode: WorkflowMode.sequential,
        createdAt: _now.subtract(const Duration(days: 5)),
        creator: const User(id: 2, name: 'x', email: ''),
        workflows: [
          WorkflowStep(
            id: 1,
            userId: 3,
            order: 1,
            status: WorkflowStepStatus.approved,
            role: 'manager',
            user: const User(id: 3, name: 'a', email: ''),
            signedAt: signed,
          ),
          const WorkflowStep(
            id: 2,
            userId: 4,
            order: 2,
            status: WorkflowStepStatus.pending,
            role: 'manager',
            user: User(id: 4, name: 'b', email: ''),
          ),
        ],
        logs: const [],
      );
      expect(documentWaitingSince(d, 4), signed);
      expect(documentWaitingSince(d, 3), d.createdAt,
          reason: 'the first step waits from creation');
    });

    test('quick approve only on the viewer\'s turn, never self-assigned', () {
      expect(canQuickApprove(_leave(1, LeaveStatus.pending, canReview: true), 9),
          isTrue);
      expect(
          canQuickApprove(_leave(2, LeaveStatus.pending, canReview: false), 9),
          isFalse);
      expect(
          canQuickApprove(
              _leave(3, LeaveStatus.pending,
                  canReview: true, requesterId: 9, managerId: 9),
              9),
          isFalse);
      expect(
          canQuickApprove(_leave(4, LeaveStatus.approved, canReview: true), 9),
          isFalse);
    });
  });

  group('app-icon shortcuts', () {
    test('by capability; none while signed out', () {
      expect(shortcutsFor(null), isEmpty);
      const attendee = User(
          id: 50, name: 'م', email: '', role: 'employee', attendanceCheck: true);
      expect(shortcutsFor(attendee).map((s) => s.type),
          ['attendance', 'leave_new']);
      expect(shortcutsFor(manager).map((s) => s.type), contains('requests'));
    });

    test('a shortcut opens a screen, never an action', () {
      expect(attendanceShortcut.route, '/attendance');
      expect(leaveShortcut.route, '/attendance/leave/new');
      expect(decisionsShortcut.isTab, isTrue);
      expect(shortcutOfType('nope'), isNull);
    });
  });

  group('open attempts', () {
    test('my-attempts rows: only justifiable or withdrawable ones are kept',
        () {
      expect(
        OpenAttempt.fromJson({
          'id': 3,
          'type': 'check_in',
          'attempted_at': '2026-12-18T08:00:00+03:00',
          'can_justify': false,
          'can_withdraw': false,
        }),
        isNull,
      );
      final a = OpenAttempt.fromJson({
        'id': 4,
        'type': 'check_out',
        'status': 'geo_rejected',
        'attempted_at': '2026-12-18T16:00:00+03:00',
        'can_justify': true,
        'can_withdraw': true,
        'justify_deadline': '2026-12-21T16:00:00+03:00',
        'geo_reason_label': 'خارج النطاق',
      })!;
      expect(a.id, 4);
      expect(a.type, AttendanceType.checkOut);
      expect(a.deadline, isNotNull);
      expect(a.reasonLabel, 'خارج النطاق');
      expect(a.canWithdraw, isTrue);
      expect(a.underReview, isFalse);

      final review = OpenAttempt.fromJson({
        'id': 5,
        'type': 'check_in',
        'status': 'pending_review',
        'attempted_at': '2026-12-18T08:00:00+03:00',
        'can_justify': false,
        'can_withdraw': true,
      })!;
      expect(review.underReview, isTrue);
      expect(review.canJustify, isFalse);
    });

    test('a server without withdrawal: justifiable rows only, as before', () {
      final a = OpenAttempt.fromJson({
        'id': 4,
        'type': 'check_in',
        'attempted_at': '2026-12-18T08:00:00+03:00',
        'can_justify': true,
      })!;
      expect(a.canWithdraw, isFalse);
      expect(openAttemptToday([a], AttendanceType.checkIn, _now), isNull,
          reason: 'without can_withdraw the capture is not pre-empted');
    });

    test('only today\'s open attempt of the same type blocks a capture', () {
      final today = _attempt(1, at: DateTime(2026, 12, 18, 8));
      final yesterday = _attempt(2, at: DateTime(2026, 12, 17, 8));
      expect(openAttemptToday([today], AttendanceType.checkIn, _now)?.id, 1);
      expect(openAttemptToday([today], AttendanceType.checkOut, _now), isNull);
      expect(openAttemptToday([yesterday], AttendanceType.checkIn, _now),
          isNull);
    });

    test('a refusal that names the open attempt carries it', () {
      final outcome = classifyAttemptResponse(
        422,
        {
          'message': 'لديك محاولة الحضور لهذا اليوم لم تُقبل.',
          'error': 'attempt_open',
          'attempt': {
            'id': 9,
            'type': 'check_in',
            'status': 'geo_rejected',
            'attempted_at': '2026-12-18T08:00:00+03:00',
            'can_justify': true,
            'can_withdraw': true,
          },
        },
        type: AttendanceType.checkIn,
      );
      expect(outcome, isA<AttemptRefused>());
      final refused = outcome as AttemptRefused;
      expect(refused.openAttempt?.id, 9);
      expect(refused.justifiableAttemptId, 9,
          reason: 'an app without the sheet still offers to justify it');

      final plain = classifyAttemptResponse(
        200,
        {
          'message': 'خارج النطاق',
          'attempt': {'id': 10, 'can_justify': true, 'can_withdraw': true},
        },
        type: AttendanceType.checkIn,
      ) as AttemptRefused;
      expect(plain.openAttempt, isNull,
          reason: 'a fresh refusal is shown as a refusal');
    });
  });
}
