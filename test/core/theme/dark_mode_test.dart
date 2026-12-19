import 'package:doc_approval/core/theme/app_colors.dart';
import 'package:doc_approval/core/theme/app_theme.dart';
import 'package:doc_approval/core/theme/theme_preference.dart';
import 'package:doc_approval/features/auth/presentation/providers/auth_controller.dart';
import 'package:doc_approval/features/me/me_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/redesign_fakes.dart';

/// Reads a token in build, the way most screens do (not through the theme).
class _Probe extends StatelessWidget {
  const _Probe();

  @override
  Widget build(BuildContext context) =>
      ColoredBox(key: const Key('probe'), color: AppColors.bg);
}

Color _probeColor(WidgetTester tester) =>
    tester.widget<ColoredBox>(find.byKey(const Key('probe'))).color;

void main() {
  tearDown(() => AppColors.palette = AppPalette.light);

  group('ThemePreference', () {
    test('system follows the phone; light and dark are fixed', () {
      expect(ThemePreference.system.paletteFor(Brightness.dark),
          same(AppPalette.dark));
      expect(ThemePreference.system.paletteFor(Brightness.light),
          same(AppPalette.light));
      expect(ThemePreference.light.paletteFor(Brightness.dark),
          same(AppPalette.light));
      expect(ThemePreference.dark.paletteFor(Brightness.light),
          same(AppPalette.dark));
    });

    test('is stored on the device and read back', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await ThemePreferenceStore.read(), ThemePreference.light);
      await ThemePreferenceStore.write(ThemePreference.dark);
      expect(await ThemePreferenceStore.read(), ThemePreference.dark);
    });

    test('an unknown stored value falls back to light', () async {
      SharedPreferences.setMockInitialValues(
          {ThemePreferenceStore.key: 'sepia'});
      expect(await ThemePreferenceStore.read(), ThemePreference.light);
    });
  });

  group('palette', () {
    test('building a theme makes its palette active', () {
      final dark = AppTheme.dark();
      expect(dark.brightness, Brightness.dark);
      expect(AppColors.isDark, isTrue);
      expect(AppColors.bg, AppPalette.dark.bg);
      expect(dark.scaffoldBackgroundColor, AppPalette.dark.bg);

      final light = AppTheme.light();
      expect(light.brightness, Brightness.light);
      expect(AppColors.bg, AppPalette.light.bg);
    });

    test('solid buttons keep readable text in both palettes', () {
      for (final p in [AppPalette.light, AppPalette.dark]) {
        final ratio = _contrast(p.primary, p.onPrimary);
        expect(ratio, greaterThan(4.5), reason: '${p.brightness}');
        expect(_contrast(p.bg, p.text), greaterThan(7), reason: '${p.brightness}');
        expect(_contrast(p.surface, p.text2), greaterThan(4.5),
            reason: '${p.brightness}');
      }
    });

    testWidgets('a palette change reaches const widgets', (tester) async {
      await tester.pumpWidget(const Directionality(
        textDirection: TextDirection.rtl,
        child: _Probe(),
      ));
      expect(_probeColor(tester), AppPalette.light.bg);

      AppColors.palette = AppPalette.dark;
      rebuildAllForPaletteChange();
      await tester.pump();
      expect(_probeColor(tester), AppPalette.dark.bg);
    });
  });

  testWidgets('«المظهر» in أنا sets the preference', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 1400) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [
      currentUserProvider.overrideWithValue(manager),
      ...redesignOverrides(user: manager),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: AppTheme.light(), home: const MeScreen()),
    ));
    await tester.pump();

    await tester.scrollUntilVisible(
      find.byKey(const Key('me-appearance')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // Light until the user picks otherwise.
    expect(find.text('فاتح'), findsOneWidget);
    await tester.tap(find.byKey(const Key('me-appearance')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('appearance-sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('appearance-dark')));
    await tester.pumpAndSettle();
    expect(container.read(themePreferenceProvider), ThemePreference.dark);
    expect(find.byKey(const Key('appearance-sheet')), findsNothing);
    expect(await ThemePreferenceStore.read(), ThemePreference.dark);
  });
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
