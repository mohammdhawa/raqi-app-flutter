// Renders the redesigned primary destinations with test data, real fonts
// and phone-sized viewports, and writes PNGs to build/redesign-screenshots/.
//
//   flutter test test/screenshots --dart-define=SCREENSHOTS=true
//
// Skipped in normal runs: it writes files.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:doc_approval/core/router/app_router.dart' show NotFoundScreen;
import 'package:doc_approval/core/shell/app_shell.dart';
import 'package:doc_approval/core/theme/app_colors.dart';
import 'package:doc_approval/core/theme/app_theme.dart';
import 'package:doc_approval/features/app_update/domain/app_release.dart';
import 'package:doc_approval/features/app_update/domain/whats_new.dart';
import 'package:doc_approval/features/app_update/presentation/app_update_providers.dart';
import 'package:doc_approval/features/app_update/presentation/update_required_screen.dart';
import 'package:doc_approval/features/app_update/presentation/whats_new_sheet.dart';
import 'package:doc_approval/features/attendance/domain/attendance_record.dart';
import 'package:doc_approval/features/attendance/domain/today_attendance_item.dart';
import 'package:doc_approval/features/attendance/presentation/attendance_nav_state.dart';
import 'package:doc_approval/features/attendance/presentation/screens/attendance_history_screen.dart';
import 'package:doc_approval/features/attendance/presentation/widgets/attendance_nav_button.dart';
import 'package:doc_approval/features/auth/domain/user.dart';
import 'package:doc_approval/features/auth/presentation/screens/login_screen.dart';
import 'package:doc_approval/features/auth/presentation/providers/auth_controller.dart';
import 'package:doc_approval/features/me/me_screen.dart';
import 'package:doc_approval/features/requests/presentation/requests_screen.dart';
import 'package:doc_approval/features/team/presentation/team_screen.dart';
import 'package:doc_approval/features/today/today_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../helpers/redesign_fakes.dart';

const _enabled = bool.fromEnvironment('SCREENSHOTS');
const _outDir = 'build/redesign-screenshots';

// ── Harness ─────────────────────────────────────────────────────────────

GoRouter _router(String initial) => GoRouter(
      initialLocation: initial,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, __, shell) => AppShell(navigationShell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(path: '/', builder: (_, __) => const TodayScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/requests',
                builder: (_, __) => const RequestsScreen(),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/team', builder: (_, __) => const TeamScreen()),
              GoRoute(
                path: '/my-record',
                builder: (_, __) => const AttendanceHistoryScreen(asTab: true),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/me', builder: (_, __) => const MeScreen()),
            ]),
          ],
        ),
      ],
    );

final _shotKey = GlobalKey();

Future<void> _shoot(
  WidgetTester tester,
  String name, {
  required String location,
  User user = manager,
  AttendanceNavState nav =
      const AttendanceNavState(AttendanceNavPhase.beforeCheckIn),
  List<TodayAttendanceItem> today = const [],
  String? blockReason,
  Size size = const Size(390, 844),
  double safeBottom = 0,
  double textScale = 1,
  bool dark = false,
}) async {
  const dpr = 2.0;
  tester.view.physicalSize = size * dpr;
  tester.view.devicePixelRatio = dpr;
  tester.view.padding =
      FakeViewPadding(top: 30 * dpr, bottom: safeBottom * dpr);
  tester.view.viewPadding =
      FakeViewPadding(top: 30 * dpr, bottom: safeBottom * dpr);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserProvider.overrideWithValue(user),
        ...redesignOverrides(
          user: user,
          nav: nav,
          today: today,
          blockReason: blockReason,
        ),
      ],
      child: RepaintBoundary(
        key: _shotKey,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          routerConfig: _router(location),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(() async {
    for (final el in find.byType(Image).evaluate()) {
      await precacheImage((el.widget as Image).image, el);
    }
  });
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));

  final boundary =
      _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: dpr);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(_outDir).createSync(recursive: true);
    File('$_outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(loadAppFonts);

  final checkedInAt =
      fixtureNow.subtract(const Duration(hours: 3, minutes: 42));
  final atWork = AttendanceNavState(
    AttendanceNavPhase.atWork,
    checkedInAt: checkedInAt,
  );
  final todayIn = [
    TodayAttendanceItem.remote(AttendanceRecord(
      id: 1,
      userId: 1,
      type: AttendanceType.checkIn,
      latitude: 0,
      longitude: 0,
      recordedAt: checkedInAt,
      createdAt: checkedInAt,
    )),
  ];

  testWidgets('01 Today — before check-in (manager)', (tester) async {
    await _shoot(tester, '01-today-before-checkin', location: '/');
  }, skip: !_enabled);

  testWidgets('10 Today — whole page, «فريقي اليوم» (manager)', (tester) async {
    await _shoot(tester, '10-today-team-strip',
        location: '/', size: const Size(390, 1500));
  }, skip: !_enabled);

  testWidgets('02 Today — active shift', (tester) async {
    await _shoot(
      tester,
      '02-today-active-shift',
      location: '/',
      nav: atWork,
      today: todayIn,
    );
  }, skip: !_enabled);

  testWidgets('03 Requests (manager)', (tester) async {
    await _shoot(tester, '03-requests', location: '/requests', nav: atWork);
  }, skip: !_enabled);

  testWidgets('04 Team (manager)', (tester) async {
    await _shoot(tester, '04-team', location: '/team', nav: atWork);
  }, skip: !_enabled);

  testWidgets('05 سجلّي (employee)', (tester) async {
    await _shoot(
      tester,
      '05-employee-my-record',
      location: '/my-record',
      user: employee,
      nav: atWork,
    );
  }, skip: !_enabled);

  testWidgets('06 Today — narrow phone 320', (tester) async {
    await _shoot(
      tester,
      '06-today-narrow-320',
      location: '/',
      size: const Size(320, 640),
    );
  }, skip: !_enabled);

  testWidgets('07 Requests — large text, bottom safe area', (tester) async {
    await _shoot(
      tester,
      '07-requests-large-text-safe-area',
      location: '/requests',
      nav: atWork,
      textScale: 1.3,
      safeBottom: 34,
    );
  }, skip: !_enabled);

  testWidgets('08 أنا (employee)', (tester) async {
    await _shoot(tester, '08-employee-me', location: '/me', user: employee);
  }, skip: !_enabled);

  testWidgets('09 raised button states', (tester) async {
    await _buttonStates(tester, '09-button-states', dark: false);
  }, skip: !_enabled);

  // ── Dark mode ───────────────────────────────────────────────────────

  group('dark', () {
    tearDown(() => AppColors.palette = AppPalette.light);

    testWidgets('D01 Today', (tester) async {
      await _shoot(tester, 'D01-today', location: '/', dark: true);
    });
    testWidgets('D12 Today — whole page, «فريقي اليوم»', (tester) async {
      await _shoot(tester, 'D12-today-team-strip',
          location: '/', size: const Size(390, 1500), dark: true);
    });
    testWidgets('D02 Today — active shift', (tester) async {
      await _shoot(tester, 'D02-today-shift',
          location: '/', nav: atWork, today: todayIn, dark: true);
    });
    testWidgets('D03 Requests', (tester) async {
      await _shoot(tester, 'D03-requests',
          location: '/requests', nav: atWork, dark: true);
    });
    testWidgets('D04 Team', (tester) async {
      await _shoot(tester, 'D04-team',
          location: '/team', nav: atWork, dark: true);
    });
    testWidgets('D05 سجلّي (employee)', (tester) async {
      await _shoot(tester, 'D05-my-record',
          location: '/my-record', user: employee, dark: true);
    });
    testWidgets('D06 أنا', (tester) async {
      await _shoot(tester, 'D06-me', location: '/me', dark: true);
    });
    testWidgets('D07 raised button states', (tester) async {
      await _buttonStates(tester, 'D07-button-states', dark: true);
    });
    testWidgets('D08 Login', (tester) async {
      await _shootPage(tester, 'D08-login', const LoginScreen(), dark: true);
    });
    testWidgets('D09 Update required', (tester) async {
      await _shootPage(
        tester,
        'D09-update-required',
        const UpdateRequiredScreen(),
        dark: true,
        overrides: [
          appUpdateStatusProvider.overrideWith(
            (ref) async => const AppUpdateRequired(AppRelease(
              latestVersion: '1.3.0',
              latestBuild: 18,
              minBuild: 17,
              downloadPageUrl: 'https://example.test/download',
              notes: ['تحسينات في تسجيل الحضور', 'إصلاحات عامة'],
            )),
          ),
        ],
      );
    });
    testWidgets('D10 Not found', (tester) async {
      await _shootPage(tester, 'D10-not-found', const NotFoundScreen(),
          dark: true);
    });
    testWidgets('D11 What\'s new', (tester) async {
      await _shootPage(
        tester,
        'D11-whats-new',
        Builder(
          builder: (context) => Scaffold(
            backgroundColor: AppColors.bg,
            body: Center(
              child: TextButton(
                key: const Key('open'),
                onPressed: () =>
                    showWhatsNewSheet(context, kWhatsNew.values.last),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        dark: true,
        before: (tester) async {
          await tester.tap(find.byKey(const Key('open')));
          await tester.pump(const Duration(seconds: 1));
        },
      );
    });
  }, skip: !_enabled);
}

/// A single page outside the shell, in a plain router.
Future<void> _shootPage(
  WidgetTester tester,
  String name,
  Widget page, {
  bool dark = false,
  List<Override> overrides = const [],
  Future<void> Function(WidgetTester)? before,
}) async {
  const dpr = 2.0;
  tester.view.physicalSize = const Size(390, 844) * dpr;
  tester.view.devicePixelRatio = dpr;
  tester.view.padding = const FakeViewPadding(top: 30 * dpr);
  tester.view.viewPadding = const FakeViewPadding(top: 30 * dpr);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...redesignOverrides(user: manager),
        currentUserProvider.overrideWithValue(manager),
        ...overrides,
      ],
      child: RepaintBoundary(
        key: _shotKey,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
          routerConfig: GoRouter(
            routes: [GoRoute(path: '/', builder: (_, __) => page)],
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(() async {
    for (final el in find.byType(Image).evaluate()) {
      await precacheImage((el.widget as Image).image, el);
    }
  });
  await tester.pump(const Duration(seconds: 1));
  if (before != null) await before(tester);
  await tester.pump(const Duration(seconds: 1));
  final boundary =
      _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: dpr);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(_outDir).createSync(recursive: true);
    File('$_outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> _buttonStates(
  WidgetTester tester,
  String name, {
  required bool dark,
}) async {
  final checkedInAt =
      fixtureNow.subtract(const Duration(hours: 3, minutes: 42));
  final atWork = AttendanceNavState(
    AttendanceNavPhase.atWork,
    checkedInAt: checkedInAt,
  );
  const dpr = 2.0;
  tester.view.physicalSize = const Size(390, 300) * dpr;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  final states = [
    const AttendanceNavState(AttendanceNavPhase.beforeCheckIn),
    atWork,
    const AttendanceNavState(AttendanceNavPhase.dayComplete),
    const AttendanceNavState(AttendanceNavPhase.savedOffline),
    const AttendanceNavState(AttendanceNavPhase.onLeave),
  ];
  await tester.pumpWidget(
    RepaintBoundary(
      key: _shotKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: AppColors.bg,
            body: Center(
              child: Wrap(
                spacing: 2,
                children: [
                  for (final s in states)
                    AttendanceNavFace(state: s, now: fixtureNow),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  final boundary =
      _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: dpr);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(_outDir).createSync(recursive: true);
    File('$_outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
