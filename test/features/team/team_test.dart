import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:doc_approval/core/errors/api_failure.dart';
import 'package:doc_approval/core/network/api_client.dart';
import 'package:doc_approval/core/storage/token_storage.dart';
import 'package:doc_approval/core/theme/app_theme.dart';
import 'package:doc_approval/features/auth/domain/user.dart';
import 'package:doc_approval/features/auth/presentation/providers/auth_controller.dart';
import 'package:doc_approval/features/team/data/team_repository.dart';
import 'package:doc_approval/features/team/domain/team_day.dart';
import 'package:doc_approval/features/team/presentation/return_to_work_sheet.dart';
import 'package:doc_approval/features/team/presentation/team_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers by method + path; records each request.
class _RoutedAdapter implements HttpClientAdapter {
  _RoutedAdapter(this.respond);

  final (int, Object) Function(RequestOptions) respond;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) = respond(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _TokenStorage extends Fake implements TokenStorage {
  @override
  Future<String?> read() async => 'token';

  @override
  Future<void> clear() async {}
}

TeamRepository _repo(_RoutedAdapter adapter) {
  final client = ApiClient(
    tokenStorage: _TokenStorage(),
    onUnauthenticated: () {},
  );
  client.dio.httpClientAdapter = adapter;
  return TeamRepository(client);
}

Map<String, Object?> _row(int id, String name, String status, {String? out}) =>
    {
      'record_id': id,
      'user_id': id,
      'name': name,
      'department': 'Demo',
      'section': 'A',
      'status': status,
      'check_in_time': '2026-11-12 08:05:00',
      'check_out_time': out,
      'work_hours': out == null ? null : 8.5,
    };

Map<String, Object?> _leave(int leaveId, String name, {bool excuse = false}) =>
    {
      'leave_request_id': leaveId,
      'user_id': 100 + leaveId,
      'name': name,
      'department': 'Demo',
      'section': 'B',
      'status': excuse ? 'excused' : 'on_leave',
      'leave_type_name': 'إجازة سنوية',
      'is_excuse': excuse,
      'start_date': '2026-11-10',
      'end_date': '2026-11-16',
      'approved_by': excuse ? null : 'Demo Manager',
    };

TeamDay _day() => TeamDay(
      date: DateTime(2026, 11, 12),
      workingDay: true,
      present: [
        TeamAttendanceRow.fromJson(
            _row(1, 'Ali', 'checked_out', out: '2026-11-12 16:30:00')),
        TeamAttendanceRow.fromJson(_row(2, 'Sara', 'checked_in')),
      ],
      absent: const [TeamMember(id: 3, name: 'Khaled', department: 'Demo')],
      absentTotal: 1,
      onLeave: [TeamLeaveRow.fromJson(_leave(7, 'Lina'))],
      excused: [TeamLeaveRow.fromJson(_leave(8, 'Nour', excuse: true))],
      missingCheckout: [
        TeamAttendanceRow.fromJson(_row(4, 'Omar', 'missing_checkout')),
      ],
    );

void main() {
  group('User permissions', () {
    User user(Map<String, Object?> extra) => User.fromJson({
          'id': 1,
          'name': 'X',
          'role': 'employee',
          ...extra,
        });

    test('follow the permission keys from /me when present', () {
      final hr = user({
        'permissions': ['attendance.report.view', 'leave.excuse'],
      });
      expect(hr.canViewTeam, isTrue);
      expect(hr.canRecordReturnToWork, isTrue);

      final viewer = user({
        'role': 'manager',
        'permissions': ['attendance.report.view'],
      });
      expect(viewer.canViewTeam, isTrue);
      // A manager without leave.excuse doesn't get the action, whatever
      // the legacy role says.
      expect(viewer.canRecordReturnToWork, isFalse);
    });

    test('fall back to the legacy roles when the keys are unknown', () {
      expect(user({}).canViewTeam, isFalse);
      expect(user({'can_view_attendance': true}).canViewTeam, isTrue);
      expect(user({'role': 'manager'}).canRecordReturnToWork, isTrue);
    });

    test('survive the cached-session round trip', () {
      final u = user({
        'permissions': ['leave.excuse'],
      });
      final restored = User.fromJson(u.toJson());
      expect(restored.permissions, {'leave.excuse'});
      expect(
          restored.copyWith(sessionStale: true).permissions, {'leave.excuse'});
    });
  });

  group('TeamRepository', () {
    test('builds the day from the report and every absentee page', () async {
      final adapter = _RoutedAdapter((o) {
        if (o.path == '/attendance/report') {
          return (
            200,
            {
              'date': '2026-11-12',
              'working_day': true,
              'present': [_row(1, 'Ali', 'checked_in')],
              'on_leave': [_leave(7, 'Lina')],
              'excused': [_leave(8, 'Nour', excuse: true)],
              'missing_checkout': [_row(4, 'Omar', 'missing_checkout')],
              'rejected': [
                {
                  ..._row(5, 'Huda', 'checked_in'),
                  'rejection': {
                    'reason': 'location',
                    'reason_label': 'خارج الموقع'
                  },
                },
              ],
            }
          );
        }
        final page = o.queryParameters['page'] as int;
        return (
          200,
          {
            'date': '2026-11-12',
            'working_day': true,
            'employees': {
              'data': [
                {
                  'id': 10 + page,
                  'name': 'Absent $page',
                  'department': {'id': 1, 'name': 'Demo'},
                  'section': null,
                },
              ],
              'total': 2,
              'last_page': 2,
            },
          }
        );
      });

      final day = await _repo(adapter).day(DateTime(2026, 11, 12, 15));

      expect(day.present.single.name, 'Ali');
      expect(day.absent.map((m) => m.name), ['Absent 1', 'Absent 2']);
      expect(day.absent.first.department, 'Demo');
      expect(day.absentTotal, 2);
      expect(day.onLeave.single.leaveRequestId, 7);
      expect(day.excused.single.isExcuse, isTrue);
      expect(
          day.flagged.map((r) => r.status), ['missing_checkout', 'rejected']);
      expect(day.rejected.single.rejectionReason, 'خارج الموقع');
      expect(
        adapter.requests.map((r) => r.queryParameters['date']).toSet(),
        {'2026-11-12'},
      );
      expect(
        adapter.requests
            .where((r) => r.path == '/attendance/absent-today')
            .map((r) => r.queryParameters['per_page']),
        [100, 100],
      );
    });

    test('return to work posts the date and reason, reads the outcome',
        () async {
      final adapter = _RoutedAdapter(
        (_) => (200, {'cancelled': false, 'days_returned': 3}),
      );

      final result = await _repo(adapter).returnToWork(
        7,
        returnedOn: DateTime(2026, 11, 12),
        reason: '  came back early  ',
      );

      final sent = adapter.requests.single;
      expect(sent.method, 'POST');
      expect(sent.path, '/attendance/leave-requests/7/return-to-work');
      expect(sent.data,
          {'returned_on': '2026-11-12', 'reason': 'came back early'});
      expect(result.cancelled, isFalse);
      expect(result.daysReturned, 3);
    });

    test('a refusal surfaces as an ApiFailure with its status', () async {
      final adapter = _RoutedAdapter(
        (_) => (422, {'message': 'Only an approved leave can be cut short.'}),
      );

      await expectLater(
        _repo(adapter).returnToWork(7, returnedOn: DateTime(2026, 11, 12)),
        throwsA(isA<ApiFailure>().having((f) => f.statusCode, 'status', 422)),
      );
    });
  });

  test('wording helpers', () {
    expect(formatWorkHours(8.5), '8 س 30 د');
    expect(formatWorkHours(8), '8 س');
    expect(arabicDays(1), 'يوم واحد');
    expect(arabicDays(2), 'يومان');
    expect(arabicDays(4), '4 أيام');
    expect(arabicDays(15), '15 يوماً');

    final now = DateTime(2026, 11, 12, 10);
    expect(teamDateLabel(DateTime(2026, 11, 12), now: now),
        'اليوم · الخميس 2026/11/12');
    expect(teamDateLabel(DateTime(2026, 11, 11), now: now),
        'أمس · الأربعاء 2026/11/11');

    expect(
      returnToWorkErrorMessage(ApiFailure(
        code: ApiErrorCode.validationFailed,
        message: 'english',
        statusCode: 422,
      )),
      contains('لا يمكن إنهاء هذه الإجازة'),
    );
  });

  group('can_manage', () {
    test('is read from every row shape', () {
      expect(
        TeamAttendanceRow.fromJson(
            {..._row(1, 'Ali', 'checked_in'), 'can_manage': false}).canManage,
        isFalse,
      );
      expect(
        TeamLeaveRow.fromJson({..._leave(7, 'Lina'), 'can_manage': false})
            .canManage,
        isFalse,
      );
      expect(
        TeamMember.fromJson({'id': 3, 'name': 'Khaled', 'can_manage': false})
            .canManage,
        isFalse,
      );
      expect(
        TeamMember.fromJson({'id': 3, 'name': 'Khaled', 'can_manage': true})
            .canManage,
        isTrue,
      );
    });

    test('defaults to manageable when an older backend sends none', () {
      expect(TeamAttendanceRow.fromJson(_row(1, 'Ali', 'checked_in')).canManage,
          isTrue);
      expect(TeamLeaveRow.fromJson(_leave(7, 'Lina')).canManage, isTrue);
      expect(
          TeamMember.fromJson({'id': 3, 'name': 'Khaled'}).canManage, isTrue);
    });
  });

  group('TeamScreen', () {
    Future<void> pump(
      WidgetTester tester, {
      required User user,
      TeamDay Function()? day,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(user),
            teamDayProvider.overrideWith((ref, date) async => (day ?? _day)()),
          ],
          // The real theme: its full-width button default once broke a row.
          child: MaterialApp(theme: AppTheme.light(), home: const TeamScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    const hr = User(
      id: 1,
      name: 'HR',
      role: 'employee',
      permissions: {'attendance.report.view', 'leave.excuse'},
    );

    testWidgets('counts each tab and lists who is in', (tester) async {
      await pump(tester, user: hr);

      expect(find.bySemanticsLabel('حاضرون (2)'), findsOneWidget);
      expect(find.bySemanticsLabel('غائبون (1)'), findsOneWidget);
      expect(find.bySemanticsLabel('في إجازة (2)'), findsOneWidget);
      expect(find.bySemanticsLabel('تنبيه (1)'), findsOneWidget);
      expect(find.text('Ali'), findsOneWidget);
      expect(find.text('في العمل'), findsOneWidget); // Sara, still in
    });

    testWidgets('offers back-to-work on a leave, never on an excuse',
        (tester) async {
      await pump(tester, user: hr);
      await tester.tap(find.byKey(const Key('team-stat-2')));
      await tester.pumpAndSettle();

      expect(find.text('Lina'), findsOneWidget);
      expect(find.text('Nour'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('away-7')),
          matching: find.text('عاد للعمل'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('away-8')),
          matching: find.text('عاد للعمل'),
        ),
        findsNothing,
      );

      await tester.tap(find.text('عاد للعمل'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('return-to-work-sheet')), findsOneWidget);
    });

    testWidgets('hides back-to-work without leave.excuse', (tester) async {
      await pump(
        tester,
        user: const User(
          id: 2,
          name: 'Viewer',
          role: 'manager',
          permissions: {'attendance.report.view'},
        ),
      );
      await tester.tap(find.byKey(const Key('team-stat-2')));
      await tester.pumpAndSettle();

      expect(find.text('Lina'), findsOneWidget);
      expect(find.text('عاد للعمل'), findsNothing);
    });

    testWidgets('hides back-to-work on someone the viewer only tracks',
        (tester) async {
      await pump(
        tester,
        user: hr,
        day: () => TeamDay(
          date: DateTime(2026, 11, 12),
          workingDay: true,
          onLeave: [
            TeamLeaveRow.fromJson(_leave(7, 'Lina')),
            TeamLeaveRow.fromJson({..._leave(9, 'Huda'), 'can_manage': false}),
          ],
        ),
      );
      await tester.tap(find.byKey(const Key('team-stat-2')));
      await tester.pumpAndSettle();

      expect(find.text('Huda'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('away-9')),
          matching: find.text('عاد للعمل'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('away-7')),
          matching: find.text('عاد للعمل'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('search narrows the list', (tester) async {
      await pump(tester, user: hr);
      await tester.enterText(find.byType(TextField), 'sar');
      await tester.pumpAndSettle();

      expect(find.text('Sara'), findsOneWidget);
      expect(find.text('Ali'), findsNothing);
    });
  });
}
