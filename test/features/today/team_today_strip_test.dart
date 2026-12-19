import 'package:doc_approval/core/theme/app_theme.dart';
import 'package:doc_approval/features/auth/domain/user.dart';
import 'package:doc_approval/features/auth/presentation/providers/auth_controller.dart';
import 'package:doc_approval/features/team/data/team_repository.dart';
import 'package:doc_approval/features/team/domain/team_day.dart';
import 'package:doc_approval/features/team/presentation/team_screen.dart';
import 'package:doc_approval/features/today/team_today_strip.dart';
import 'package:doc_approval/features/today/today_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/redesign_fakes.dart';

Future<void> _pumpStrip(
  WidgetTester tester, {
  required Future<TeamDay> Function() day,
}) async {
  tester.view.physicalSize = const Size(390, 900) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final router = GoRouter(routes: [
    GoRoute(
      path: '/',
      builder: (_, __) => const Scaffold(
        body: Padding(padding: EdgeInsets.all(19), child: TeamTodayStrip()),
      ),
    ),
    GoRoute(
      path: '/team',
      builder: (_, state) => Scaffold(
        body: Text('team:${state.uri.queryParameters['show'] ?? '-'}'),
      ),
    ),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [teamDayProvider.overrideWith((ref, date) => day())],
    child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

String _count(WidgetTester tester, String view) {
  final cell = find.byKey(Key('today-team-$view'));
  final text = tester.widgetList<Text>(
    find.descendant(of: cell, matching: find.byType(Text)),
  );
  return text.first.data!;
}

void main() {
  testWidgets('shows the day in four numbers', (tester) async {
    await _pumpStrip(tester, day: () async => teamDayFixture());
    expect(find.text('فريقي اليوم'), findsOneWidget);
    expect(_count(tester, 'present'), '5');
    expect(_count(tester, 'absent'), '1');
    expect(_count(tester, 'away'), '1');
    expect(_count(tester, 'flagged'), '0');
  });

  testWidgets('a number opens that list on the Team tab', (tester) async {
    await _pumpStrip(tester, day: () async => teamDayFixture());
    await tester.tap(find.byKey(const Key('today-team-absent')));
    await tester.pumpAndSettle();
    expect(find.text('team:absent'), findsOneWidget);
  });

  testWidgets('a failure says so and offers a retry', (tester) async {
    await _pumpStrip(tester, day: () async => throw Exception('offline'));
    expect(find.text('تعذّر تحميل حضور الفريق.'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
  });

  group('who sees it', () {
    Future<void> pumpToday(WidgetTester tester, User user) async {
      tester.view.physicalSize = const Size(390, 2400) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(user),
          ...redesignOverrides(user: user),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const TodayScreen()),
      ));
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('a manager with team attendance', (tester) async {
      expect(manager.canViewTeam, isTrue);
      await pumpToday(tester, manager);
      expect(find.byKey(const Key('today-team-strip')), findsOneWidget);
    });

    testWidgets('not an employee', (tester) async {
      expect(employee.canViewTeam, isFalse);
      await pumpToday(tester, employee);
      expect(find.byKey(const Key('today-team-strip')), findsNothing);
      expect(find.text('فريقي اليوم'), findsNothing);
    });
  });

  group('TeamFocus', () {
    test('reads its link; ignores anything else', () {
      final link = Uri.parse(TeamFocus.location(TeamView.flagged));
      final focus = TeamFocus.fromQuery(link.queryParameters)!;
      expect(link.path, '/team');
      expect(focus.view, TeamView.flagged);
      expect(TeamFocus.fromQuery(const {'show': 'nope'}), isNull);
      expect(TeamFocus.fromQuery(const {}), isNull);
    });

    test('two taps on the same list are two requests', () {
      expect(const TeamFocus(TeamView.absent, '1'),
          isNot(const TeamFocus(TeamView.absent, '2')));
    });

    testWidgets('the board opens on the requested list', (tester) async {
      tester.view.physicalSize = const Size(390, 900) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(manager),
          ...redesignOverrides(user: manager),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const TeamScreen(focus: TeamFocus(TeamView.absent, 'x')),
        ),
      ));
      await tester.pumpAndSettle();
      // The absent list names the absentee from the fixture.
      expect(find.text('خالد منصور'), findsOneWidget);
    });
  });
}
