import 'package:doc_approval/features/app_update/domain/app_release.dart';
import 'package:doc_approval/features/app_update/presentation/app_update_providers.dart';
import 'package:doc_approval/features/app_update/presentation/update_available_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

AppRelease _release({
  int latestBuild = 12,
  int minBuild = 0,
  String url = 'https://api.example.test/download',
  bool apkAvailable = true,
}) =>
    AppRelease(
      latestVersion: '1.2.0',
      latestBuild: latestBuild,
      minBuild: minBuild,
      downloadPageUrl: url,
      apkAvailable: apkAvailable,
    );

void main() {
  group('AppUpdateStatus.evaluate', () {
    test('current build is up to date', () {
      expect(
        AppUpdateStatus.evaluate(currentBuild: 12, release: _release()),
        isA<AppUpToDate>(),
      );
    });

    test('older build above the minimum gets an optional update', () {
      expect(
        AppUpdateStatus.evaluate(
          currentBuild: 11,
          release: _release(minBuild: 10),
        ),
        isA<AppUpdateAvailable>(),
      );
    });

    test('build below the minimum is required to update', () {
      expect(
        AppUpdateStatus.evaluate(
          currentBuild: 9,
          release: _release(minBuild: 10),
        ),
        isA<AppUpdateRequired>(),
      );
    });

    test('fails open when the build or the manifest is unknown', () {
      expect(
        AppUpdateStatus.evaluate(currentBuild: null, release: _release()),
        isA<AppUpToDate>(),
      );
      expect(
        AppUpdateStatus.evaluate(currentBuild: 9, release: null),
        isA<AppUpToDate>(),
      );
    });

    test('never blocks when there is nothing to download', () {
      expect(
        AppUpdateStatus.evaluate(
          currentBuild: 9,
          release: _release(minBuild: 10, apkAvailable: false),
        ),
        isA<AppUpToDate>(),
      );
      expect(
        AppUpdateStatus.evaluate(
          currentBuild: 9,
          release: _release(minBuild: 10, url: ''),
        ),
        isA<AppUpToDate>(),
      );
    });
  });

  test('AppRelease.fromJson reads the server manifest', () {
    final release = AppRelease.fromJson({
      'latest_version': '1.2.0',
      'latest_build': 12,
      'min_build': '10',
      'released_at': '2026-11-12',
      'notes': ['a', 'b'],
      'download_page_url': 'https://api.example.test/download',
      'apk_available': true,
    });

    expect(release.latestBuild, 12);
    expect(release.minBuild, 10);
    expect(release.notes, ['a', 'b']);
    expect(release.downloadPageUrl, 'https://api.example.test/download');
  });

  group('UpdateAvailableBanner', () {
    Future<void> pump(WidgetTester tester, AppUpdateStatus status) {
      return tester.pumpWidget(
        ProviderScope(
          overrides: [
            appUpdateStatusProvider.overrideWith((ref) async => status),
          ],
          child: const MaterialApp(
            home: Scaffold(body: UpdateAvailableBanner()),
          ),
        ),
      );
    }

    testWidgets('shows for an optional update and hides once dismissed',
        (tester) async {
      await pump(tester, AppUpdateAvailable(_release()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('update-available-banner')), findsOneWidget);
      expect(find.textContaining('1.2.0'), findsOneWidget);

      await tester.tap(find.byTooltip('لاحقاً'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('update-available-banner')), findsNothing);
    });

    testWidgets('comes back on the next launch after being dismissed',
        (tester) async {
      await pump(tester, AppUpdateAvailable(_release()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('لاحقاً'));
      await tester.pumpAndSettle();

      // A fresh ProviderScope is a fresh launch: nothing carried over.
      await tester.pumpWidget(const SizedBox());
      await pump(tester, AppUpdateAvailable(_release()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('update-available-banner')), findsOneWidget);
    });

    testWidgets('comes back when the app returns to the foreground',
        (tester) async {
      await pump(tester, AppUpdateAvailable(_release()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('لاحقاً'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('update-available-banner')), findsNothing);

      // A ConsumerWidget's element is the WidgetRef main.dart hands over.
      onAppResumed(
        tester.element(find.byType(UpdateAvailableBanner)) as WidgetRef,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('update-available-banner')), findsOneWidget);
    });

    testWidgets('hidden when up to date', (tester) async {
      await pump(tester, const AppUpToDate());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('update-available-banner')), findsNothing);
    });
  });
}
