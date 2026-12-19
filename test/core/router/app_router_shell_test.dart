import 'package:doc_approval/core/router/app_router.dart';
import 'package:doc_approval/core/theme/app_theme.dart';
import 'package:doc_approval/features/auth/domain/user.dart';
import 'package:doc_approval/features/auth/presentation/providers/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/redesign_fakes.dart';

/// A signed-in session without the network.
class _SignedIn extends StateNotifier<AuthState> implements AuthController {
  _SignedIn(User user) : super(AuthAuthenticated(user));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Pumps the real app router for [user] and waits out the splash.
Future<GoRouter> pumpApp(WidgetTester tester, User user) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(
    overrides: [
      authControllerProvider.overrideWith((ref) => _SignedIn(user)),
      ...redesignOverrides(user: user),
    ],
  );
  addTearDown(container.dispose);
  final router = container.read(routerProvider);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: router,
      ),
    ),
  );
  // Splash: a minimum delay, then it routes to `/`.
  await tester.pump(const Duration(milliseconds: 1300));
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
  return router;
}

String location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('every role lands on اليوم inside the navbar shell',
      (tester) async {
    final router = await pumpApp(tester, manager);
    expect(location(router), '/');
    expect(find.byKey(const Key('nav-today')), findsOneWidget);
    expect(find.text('إجراءات سريعة'), findsOneWidget);
  });

  testWidgets('a pushed screen covers the navbar; back returns to the tab',
      (tester) async {
    final router = await pumpApp(tester, manager);
    // How a notification tap opens its target (main.dart uses push).
    router.push('/notifications');
    await settle(tester);
    expect(find.byKey(const Key('nav-today')), findsNothing);

    router.pop();
    await settle(tester);
    expect(location(router), '/');
    expect(find.byKey(const Key('nav-today')), findsOneWidget);
  });

  testWidgets('a cold deep link still builds the home underneath',
      (tester) async {
    final router = await pumpApp(tester, manager);
    router.go('/notifications');
    await settle(tester);
    expect(location(router), '/notifications');
    expect(router.canPop(), isTrue, reason: 'back must have somewhere to go');
    router.pop();
    await settle(tester);
    expect(location(router), '/');
  });

  testWidgets('a team viewer opens the board on الفريق', (tester) async {
    final router = await pumpApp(tester, manager);
    await tester.tap(find.byKey(const Key('nav-team')));
    await settle(tester);
    expect(location(router), '/team');
    expect(find.byKey(const Key('team-stat-0')), findsOneWidget);
  });

  testWidgets('an employee opening /team directly gets سجلّي instead',
      (tester) async {
    final router = await pumpApp(tester, employee);
    router.go('/team');
    await settle(tester);
    expect(location(router), '/my-record');
    expect(find.byKey(const Key('team-stat-0')), findsNothing);
    expect(find.byKey(const Key('nav-my-record')), findsOneWidget);
  });

  testWidgets('an employee cannot open document routes directly',
      (tester) async {
    final router = await pumpApp(tester, employee);
    router.go('/documents');
    await settle(tester);
    expect(location(router), '/');
    router.go('/documents/101');
    await settle(tester);
    expect(location(router), '/');
  });

  testWidgets('الطلبات shows what awaits the manager, with the badge',
      (tester) async {
    final router = await pumpApp(tester, manager);
    final badge = find.byKey(const Key('nav-badge'));
    expect(
        find.descendant(of: badge, matching: find.text('4')), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav-requests')));
    await settle(tester);
    expect(location(router), '/requests');
    expect(find.byKey(const Key('decision-doc-101')), findsOneWidget);
    expect(find.byKey(const Key('decision-leave-201')), findsOneWidget);
  });
}
