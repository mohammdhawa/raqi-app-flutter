import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';

/// How the app picks light or dark: by the phone's setting, or fixed.
enum ThemePreference {
  system('تلقائي', 'حسب إعداد الهاتف'),
  light('فاتح', 'المظهر الفاتح دائماً'),
  dark('داكن', 'المظهر الداكن دائماً');

  const ThemePreference(this.label, this.description);

  final String label;
  final String description;

  /// The palette to show for this preference when the phone is in
  /// [platform] brightness.
  AppPalette paletteFor(Brightness platform) => switch (this) {
        ThemePreference.light => AppPalette.light,
        ThemePreference.dark => AppPalette.dark,
        ThemePreference.system =>
          platform == Brightness.dark ? AppPalette.dark : AppPalette.light,
      };
}

/// Reads and writes the preference on the device. Kept per device rather
/// than per account: it is a display setting, like the phone's own.
class ThemePreferenceStore {
  static const key = 'theme_preference';

  /// Until the user picks one in «المظهر», the app is light.
  static const fallback = ThemePreference.light;

  static Future<ThemePreference> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(key);
      return ThemePreference.values.firstWhere(
        (p) => p.name == name,
        orElse: () => fallback,
      );
    } catch (_) {
      return fallback;
    }
  }

  static Future<void> write(ThemePreference value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value.name);
    } catch (_) {
      // A preference that fails to save still applies for this session.
    }
  }
}

/// The preference read at start-up, before the first frame, so the app
/// opens in the right palette. Overridden in `main`.
final initialThemePreferenceProvider =
    Provider<ThemePreference>((_) => ThemePreferenceStore.fallback);

final themePreferenceProvider =
    NotifierProvider<ThemePreferenceController, ThemePreference>(
  ThemePreferenceController.new,
);

class ThemePreferenceController extends Notifier<ThemePreference> {
  @override
  ThemePreference build() => ref.read(initialThemePreferenceProvider);

  Future<void> set(ThemePreference value) async {
    if (value == state) return;
    state = value;
    await ThemePreferenceStore.write(value);
  }
}

/// Rebuilds every element under the root so widgets that read the colour
/// tokens directly (not through `Theme.of`) pick up a palette change. Const
/// widgets included: their elements rebuild even though the widget is
/// identical.
void rebuildAllForPaletteChange() {
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return;
  void mark(Element element) {
    element.markNeedsBuild();
    element.visitChildren(mark);
  }

  root.visitChildren(mark);
}
