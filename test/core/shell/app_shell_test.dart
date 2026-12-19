import 'package:doc_approval/core/shell/app_shell.dart';
import 'package:doc_approval/features/attendance/presentation/attendance_nav_state.dart';
import 'package:doc_approval/features/auth/domain/user.dart';
import 'package:doc_approval/features/auth/presentation/providers/auth_controller.dart';
import 'package:doc_approval/features/requests/presentation/pending_decisions_provider.dart';
import 'package:doc_approval/features/attendance/domain/leave.dart';
import 'package:doc_approval/shared/widgets/sunaa_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const manager =
    User(id: 1, name: 'Manager', email: '', role: 'manager', permissions: {
  'attendance.report.view',
});
const employee =
    User(id: 2, name: 'Employee', email: '', role: 'employee', permissions: {});

/// A tab page with a counter (to prove state survives switching) and a long
/// list (to prove the last item clears the floating bar).
class _Page extends StatefulWidget {
  const _Page(this.name);

  final String name;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  int taps = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        key: PageStorageKey(widget.name),
        children: [
          TextButton(
            key: Key('${widget.name}-tap'),
            onPressed: () => setState(() => taps++),
            child: Text('${widget.name} $taps'),
          ),
          for (var i = 0; i < 40; i++)
            SizedBox(height: 48, child: Text('${widget.name} row $i')),
          SizedBox(
            key: Key('${widget.name}-last'),
            height: 48,
            child: const Text('last'),
          ),
        ],
      ),
    );
  }
}

GoRouter _router() => GoRouter(
      initialLocation: '/',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, __, shell) => AppShell(navigationShell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(path: '/', builder: (_, __) => const _Page('today')),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/requests',
                builder: (_, __) => const _Page('requests'),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/team', builder: (_, __) => const _Page('team')),
              GoRoute(
                path: '/my-record',
                builder: (_, __) => const _Page('record'),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/me', builder: (_, __) => const _Page('me')),
            ]),
          ],
        ),
      ],
    );

Future<void> pumpShell(
  WidgetTester tester, {
  User user = manager,
  int pendingLeaves = 0,
  Size size = const Size(390, 844),
  double safeBottom = 0,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(bottom: safeBottom);
  tester.view.viewPadding = FakeViewPadding(bottom: safeBottom);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserProvider.overrideWithValue(user),
        pendingDecisionsProvider.overrideWith(
          (ref) async => PendingDecisions(
            leaves: [
              for (var i = 0; i < pendingLeaves; i++)
                LeaveRequest(
                  id: i,
                  startDate: DateTime(2026, 12, 20),
                  endDate: DateTime(2026, 12, 20),
                  status: LeaveStatus.pending,
                ),
            ],
          ),
        ),
        // The button's own states are covered in attendance_nav_button_test.
        attendanceNavStateProvider.overrideWith(
          (ref) => const AttendanceNavState(AttendanceNavPhase.beforeCheckIn),
        ),
        attendanceCapturingProvider.overrideWith((ref) => false),
      ],
      child: MaterialApp.router(
        routerConfig: _router(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('390 wide: 68-high bar, 12 side insets, 15 above the edge',
      (tester) async {
    await pumpShell(tester);
    final today = tester.getRect(find.byKey(const Key('nav-today')));
    final me = tester.getRect(find.byKey(const Key('nav-me')));
    expect(today.height, SunaaNavBar.barHeight);
    expect(today.bottom, 844 - SunaaNavBar.bottomGap);
    expect(me.left, SunaaNavBar.sideInset);
    expect(today.right, 390 - SunaaNavBar.sideInset);
    // The raised control rises 32 above the bar.
    final ring = tester.getRect(find.byKey(const Key('attendance-nav-button')));
    expect(ring.top, closeTo(today.top - SunaaNavBar.raisedLift, 0.01));
  });

  testWidgets('RTL order: اليوم، الطلبات، ◉، الفريق، أنا', (tester) async {
    await pumpShell(tester);
    double x(String key) => tester.getCenter(find.byKey(Key(key))).dx;
    final centre = tester.getCenter(find.text('حضور')).dx;
    expect(x('nav-today'), greaterThan(x('nav-requests')));
    expect(x('nav-requests'), greaterThan(centre));
    expect(centre, greaterThan(x('nav-team')));
    expect(x('nav-team'), greaterThan(x('nav-me')));
    for (final label in ['الرئيسية', 'الطلبات', 'الفريق', 'أنا', 'حضور']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('a team viewer gets الفريق, an employee سجلّي', (tester) async {
    await pumpShell(tester, user: employee);
    expect(find.text('سجلّي'), findsOneWidget);
    expect(find.text('الفريق'), findsNothing);
  });

  testWidgets('a manager with the team capability gets الفريق', (tester) async {
    await pumpShell(tester, user: manager);
    expect(find.text('الفريق'), findsOneWidget);
    expect(find.text('سجلّي'), findsNothing);
  });

  testWidgets('no badge when nothing awaits the user', (tester) async {
    await pumpShell(tester, pendingLeaves: 0);
    expect(find.byKey(const Key('nav-badge')), findsNothing);
  });

  testWidgets('the الطلبات badge counts the items awaiting a decision',
      (tester) async {
    await pumpShell(tester, pendingLeaves: 3);
    final badge = find.byKey(const Key('nav-badge'));
    expect(badge, findsOneWidget);
    expect(
      find.descendant(of: badge, matching: find.text('3')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('nav-requests')),
        matching: badge,
      ),
      findsOneWidget,
    );
  });

  testWidgets('each tab keeps its state when the user switches away',
      (tester) async {
    await pumpShell(tester);
    await tester.tap(find.byKey(const Key('today-tap')));
    await tester.tap(find.byKey(const Key('today-tap')));
    await tester.pump();
    expect(find.text('today 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav-requests')));
    await tester.pumpAndSettle();
    expect(find.text('requests 0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav-today')));
    await tester.pumpAndSettle();
    expect(find.text('today 2'), findsOneWidget);
  });

  for (final (name, size, safe, scale) in [
    ('narrow phone', const Size(320, 640), 0.0, 1.0),
    ('390 phone with a bottom safe area', const Size(390, 844), 34.0, 1.0),
    ('narrow phone, large text', const Size(320, 640), 24.0, 2.0),
  ]) {
    testWidgets('$name: the last item scrolls clear of the bar',
        (tester) async {
      await pumpShell(
        tester,
        size: size,
        safeBottom: safe,
        textScale: scale,
      );
      expect(tester.takeException(), isNull);

      final barTop = tester.getRect(find.byKey(const Key('nav-today'))).top;
      expect(barTop, size.height - safe - SunaaNavBar.bottomGap - 68);

      await tester.scrollUntilVisible(
        find.byKey(const Key('today-last')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      final last = tester.getRect(find.byKey(const Key('today-last')));
      final ringTop =
          tester.getRect(find.byKey(const Key('attendance-nav-button'))).top;
      expect(last.bottom, lessThanOrEqualTo(ringTop + 0.5),
          reason: 'the raised button must not cover the last row');
    });
  }
}
