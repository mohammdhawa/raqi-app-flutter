import 'package:doc_approval/core/errors/api_failure.dart';
import 'package:doc_approval/features/attendance/data/attendance_repository.dart';
import 'package:doc_approval/features/attendance/domain/attendance_justification.dart';
import 'package:doc_approval/features/attendance/domain/attendance_record.dart';
import 'package:doc_approval/features/attendance/domain/open_attempt.dart';
import 'package:doc_approval/features/attendance/presentation/attendance_action.dart';
import 'package:doc_approval/features/attendance/presentation/providers/attendance_controller.dart';
import 'package:doc_approval/features/attendance/presentation/providers/open_attempts_provider.dart';
import 'package:doc_approval/features/attendance/presentation/screens/my_justifications_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records captures instead of opening the camera.
class _Controller extends StateNotifier<AttendanceControllerState>
    implements AttendanceController {
  _Controller() : super(const AttendanceControllerState(isBootstrapping: false));

  final captures = <AttendanceType>[];

  @override
  Future<bool> checkInOrOut(AttendanceType type) async {
    captures.add(type);
    state = state.copyWith(captureSuccess: 'تم تسجيل الحضور بنجاح.');
    return true;
  }

  @override
  void clearCaptureError() => state = state.copyWith(clearCaptureError: true);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Repo extends Fake implements AttendanceRepository {
  _Repo({this.failWith, this.justifications = const []});

  final ApiFailure? failWith;
  List<AttendanceJustification> justifications;
  final withdrawn = <int>[];

  @override
  Future<String> withdrawAttempt(int attemptId) async {
    if (failWith != null) throw failWith!;
    withdrawn.add(attemptId);
    return 'سُحبت محاولة الحضور. يمكنك التسجيل من جديد.';
  }

  @override
  Future<JustificationsPage> myJustifications({int page = 1}) async =>
      JustificationsPage(items: justifications, currentPage: 1, lastPage: 1);
}

final _today = DateTime.now();

OpenAttempt _open({bool underReview = false, DateTime? at}) => OpenAttempt(
      id: 41,
      type: AttendanceType.checkIn,
      attemptedAt: at ?? DateTime(_today.year, _today.month, _today.day, 8, 5),
      reasonLabel: 'مرفوض جغرافياً',
      canJustify: !underReview,
      canWithdraw: true,
      underReview: underReview,
    );

Future<(_Controller, _Repo)> _pumpHost(
  WidgetTester tester, {
  List<OpenAttempt> open = const [],
  _Repo? repo,
}) async {
  final controller = _Controller();
  final r = repo ?? _Repo();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      attendanceControllerProvider.overrideWith((ref) => controller),
      attendanceRepositoryProvider.overrideWithValue(r),
      openAttemptsProvider.overrideWith((ref) async => open),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: Consumer(builder: (context, ref, _) {
          ref.watch(openAttemptsProvider);
          return Center(
            child: FilledButton(
              onPressed: () =>
                  performAttendanceCapture(context, ref, AttendanceType.checkIn),
              child: const Text('capture'),
            ),
          );
        }),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return (controller, r);
}

void main() {
  testWidgets('no open attempt: the capture runs as before', (tester) async {
    final (controller, _) = await _pumpHost(tester);
    await tester.tap(find.text('capture'));
    await tester.pumpAndSettle();
    expect(controller.captures, [AttendanceType.checkIn]);
    expect(find.byKey(const Key('open-attempt-sheet')), findsNothing);
  });

  testWidgets('an open attempt today is resolved before the camera opens',
      (tester) async {
    final (controller, repo) = await _pumpHost(tester, open: [_open()]);
    await tester.tap(find.text('capture'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('open-attempt-sheet')), findsOneWidget);
    expect(find.text('لديك محاولة حضور لم تُقبل'), findsOneWidget);
    expect(find.byKey(const Key('open-attempt-justify')), findsOneWidget);
    expect(find.text('سحبها والتسجيل من جديد'), findsOneWidget);

    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(controller.captures, isEmpty);
    expect(repo.withdrawn, isEmpty);
  });

  testWidgets('withdrawing it records again straight away', (tester) async {
    final (controller, repo) = await _pumpHost(tester, open: [_open()]);
    await tester.tap(find.text('capture'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-attempt-withdraw')));
    await tester.pumpAndSettle();

    expect(repo.withdrawn, [41]);
    expect(controller.captures, [AttendanceType.checkIn]);
  });

  testWidgets('under review: only withdrawing is offered', (tester) async {
    await _pumpHost(tester, open: [_open(underReview: true)]);
    await tester.tap(find.text('capture'));
    await tester.pumpAndSettle();

    expect(find.text('تبرير حضورك قيد المراجعة'), findsOneWidget);
    expect(find.byKey(const Key('open-attempt-justify')), findsNothing);
    expect(find.text('سحب التبرير والتسجيل من جديد'), findsOneWidget);
  });

  testWidgets('a refused withdrawal says why and captures nothing',
      (tester) async {
    final repo = _Repo(
      failWith: ApiFailure(
        code: ApiErrorCode.validationFailed,
        message: 'لا يمكن سحب هذه المحاولة: تمت مراجعة تبريرها.',
        statusCode: 409,
      ),
    );
    final (controller, _) =
        await _pumpHost(tester, open: [_open()], repo: repo);
    await tester.tap(find.text('capture'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-attempt-withdraw')));
    await tester.pumpAndSettle();

    expect(find.text('لا يمكن سحب هذه المحاولة: تمت مراجعة تبريرها.'),
        findsOneWidget);
    expect(controller.captures, isEmpty);
  });

  testWidgets('yesterday\'s open attempt does not stand in today\'s way',
      (tester) async {
    final yesterday = _today.subtract(const Duration(days: 1));
    final (controller, _) = await _pumpHost(tester, open: [
      _open(at: DateTime(yesterday.year, yesterday.month, yesterday.day, 8)),
    ]);
    await tester.tap(find.text('capture'));
    await tester.pumpAndSettle();
    expect(controller.captures, [AttendanceType.checkIn]);
  });

  group('«تبريراتي»', () {
    AttendanceJustification j({required String status, bool canWithdraw = false}) =>
        AttendanceJustification.fromJson({
          'id': 7,
          'attempt_id': 41,
          'category': 'field_visit',
          'category_label': 'زيارة ميدانية',
          'explanation': 'كنت في زيارة ميدانية لموقع المشروع.',
          'status': status,
          'status_label': status == 'pending' ? 'قيد المراجعة' : 'مسحوب',
          'attempt': {
            'id': 41,
            'type': 'check_in',
            'attempted_at': '2026-12-19T08:05:00+03:00',
            'can_withdraw': canWithdraw,
          },
        });

    Future<_Repo> pumpScreen(WidgetTester tester, _Repo repo) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [attendanceRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: MyJustificationsScreen()),
      ));
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('a pending justification can be withdrawn after confirming',
        (tester) async {
      final repo = _Repo(justifications: [j(status: 'pending', canWithdraw: true)]);
      await pumpScreen(tester, repo);

      await tester.tap(find.byKey(const Key('justification-withdraw-7')));
      await tester.pumpAndSettle();
      // The server now lists it as withdrawn.
      repo.justifications = [j(status: 'withdrawn')];
      await tester.tap(find.byKey(const Key('justification-withdraw-confirm')));
      await tester.pumpAndSettle();

      expect(repo.withdrawn, [41]);
      expect(find.text('مسحوبة'), findsOneWidget);
      expect(find.byKey(const Key('justification-withdraw-7')), findsNothing);
    });

    testWidgets('no withdraw button when the server does not allow it',
        (tester) async {
      await pumpScreen(tester, _Repo(justifications: [j(status: 'pending')]));
      expect(find.byKey(const Key('justification-withdraw-7')), findsNothing);
    });
  });
}
