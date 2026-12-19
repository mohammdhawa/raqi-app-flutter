import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Centralised theme for the Sunaa identity, set in the brand's own fonts
/// (SARH master brand guidelines, pp. 35-37), bundled under assets/fonts/:
///
/// * Cairo — all Arabic text, i.e. the whole interface ([arabicFamily]).
/// * Poppins — numbers: codes, counters, balances ([numbers]).
/// * Inter — English-only text such as emails and version strings ([latin]).
///
/// Qomra Arabic, the brand's display face, is not used: it needs an app
/// licence first.
class AppTheme {
  AppTheme._();

  // ── Typography helpers ─────────────────────────────────────────────
  // Each returns a standalone TextStyle so screens can use them directly:
  //   style: AppTheme.heading2()
  // All use Cairo. The bundled Cairo has 300/400/600/700, so a w500 draws
  // as Regular and a w800 as Bold.

  static const String arabicFamily = 'Cairo';
  static const String numbersFamily = 'Poppins';
  static const String latinFamily = 'Inter';

  /// Numbers — document codes, counters, balances, phase/metadata lines.
  /// Poppins, per the brand's rule for numerical information.
  static TextStyle numbers({
    double size = 12,
    Color? color,
    FontWeight weight = FontWeight.w400,
    double letterSpacing = 0.3,
  }) =>
      TextStyle(
        fontFamily: numbersFamily,
        fontSize: size,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        height: 1.4,
        color: color ?? AppColors.text2,
      );

  /// English-only text (an email, a version string) in Inter. Inter ships as
  /// a variable font, so the weight is set on its `wght` axis as well.
  static TextStyle latin({
    double size = 14,
    Color? color,
    FontWeight weight = FontWeight.w400,
    double? letterSpacing,
    double? height,
  }) =>
      TextStyle(
        fontFamily: latinFamily,
        // Arabic mixed into an English string still gets the brand face.
        fontFamilyFallback: const [arabicFamily],
        fontSize: size,
        fontWeight: weight,
        fontVariations: [FontVariation('wght', weight.value.toDouble())],
        letterSpacing: letterSpacing,
        height: height,
        color: color ?? AppColors.text,
      );

  static TextStyle display({Color? color}) => TextStyle(
        fontFamily: arabicFamily,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: color ?? AppColors.text,
      );

  static TextStyle heading1({Color? color}) => TextStyle(
        fontFamily: arabicFamily,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: color ?? AppColors.text,
      );

  static TextStyle heading2({Color? color}) => TextStyle(
        fontFamily: arabicFamily,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: color ?? AppColors.text,
      );

  static TextStyle heading3({Color? color}) => TextStyle(
        fontFamily: arabicFamily,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: color ?? AppColors.text,
      );

  static TextStyle title({Color? color}) => TextStyle(
        fontFamily: arabicFamily,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: color ?? AppColors.text,
      );

  static TextStyle labelL({Color? color}) => TextStyle(
        fontFamily: arabicFamily,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: color ?? AppColors.text,
      );

  static TextStyle label({Color? color}) => TextStyle(
        fontFamily: arabicFamily,
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: color ?? AppColors.text,
      );

  static TextStyle body({Color? color}) => TextStyle(
        fontFamily: arabicFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.6,
        color: color ?? AppColors.text,
      );

  static TextStyle bodyS({Color? color}) => TextStyle(
        fontFamily: arabicFamily,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.6,
        color: color ?? AppColors.text,
      );

  static TextStyle caption({Color? color}) => TextStyle(
        fontFamily: arabicFamily,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.5,
        color: color ?? AppColors.text,
      );

  static TextStyle captionS({Color? color}) => TextStyle(
        fontFamily: arabicFamily,
        fontSize: 11,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: color ?? AppColors.text,
      );

  static TextStyle micro({Color? color}) => TextStyle(
        fontFamily: arabicFamily,
        fontSize: 10,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: color ?? AppColors.text,
      );

  // ── ThemeData ──────────────────────────────────────────────────────

  /// The light theme. Sets [AppColors.palette] to light.
  static ThemeData light() => forPalette(AppPalette.light);

  /// The dark theme. Sets [AppColors.palette] to dark.
  static ThemeData dark() => forPalette(AppPalette.dark);

  /// The theme for [palette]. The tokens are global, so this also makes
  /// [palette] the active one: build the theme that is about to be shown.
  static ThemeData forPalette(AppPalette palette) {
    AppColors.palette = palette;
    final isDark = palette.brightness == Brightness.dark;
    // fontFamily here, not only on the text theme: most screens build their
    // own TextStyle(fontSize: …) and inherit the family from it.
    final base = ThemeData(
      useMaterial3: true,
      brightness: palette.brightness,
      fontFamily: arabicFamily,
    );
    final brandText = base.textTheme.apply(
      fontFamily: arabicFamily,
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    );

    return base.copyWith(
      colorScheme: ColorScheme(
        brightness: palette.brightness,
        primary: AppColors.primary,
        onPrimary: AppColors.onPrimary,
        secondary: AppColors.accent,
        onSecondary: isDark ? AppColors.bg : AppColors.textOnDark,
        tertiary: AppColors.accentSoft,
        onTertiary: AppColors.accentText,
        surface: AppColors.surface,
        onSurface: AppColors.text,
        onSurfaceVariant: AppColors.text2,
        surfaceContainerLowest: AppColors.surface,
        surfaceContainerLow: AppColors.surface,
        surfaceContainer: AppColors.surface,
        surfaceContainerHigh: AppColors.surface,
        surfaceContainerHighest: AppColors.surface2,
        surfaceTint: Colors.transparent,
        outline: AppColors.borderStrong,
        outlineVariant: AppColors.border,
        error: AppColors.rejected,
        onError: isDark ? AppColors.bg : AppColors.textOnDark,
        inverseSurface: AppColors.text,
        onInverseSurface: AppColors.bg,
      ),
      scaffoldBackgroundColor: AppColors.bg,
      textTheme: brandText,
      primaryTextTheme: brandText,
      // The redesign has no dark app bars: a bar that remains is light,
      // on the page colour, with ink text.
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.bg,
        foregroundColor: AppColors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: arabicFamily,
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppColors.text,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.rMd),
          side: BorderSide(color: AppColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 13,
        ),
        border: _outline(_controlBorder),
        enabledBorder: _outline(_controlBorder),
        disabledBorder: _outline(AppColors.border),
        focusedBorder: _outline(AppColors.primary, width: 1.5),
        errorBorder: _outline(AppColors.rejected, width: 1.5),
        focusedErrorBorder: _outline(AppColors.rejected, width: 1.5),
        labelStyle: TextStyle(
          fontFamily: arabicFamily,
          color: AppColors.text2,
          fontSize: 13,
        ),
        hintStyle: TextStyle(
          fontFamily: arabicFamily,
          color: AppColors.text3,
          fontSize: 13,
        ),
        prefixIconColor: _controlIcon,
        suffixIconColor: _controlIcon,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          minimumSize: const Size.fromHeight(47),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppColors.rLg),
          ),
          textStyle: const TextStyle(
            fontFamily: arabicFamily,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          backgroundColor: AppColors.surface,
          minimumSize: const Size.fromHeight(47),
          side: BorderSide(
            color: AppColors.pick(
                const Color(0xFFB8C7B8), const Color(0xFF4A5A52)),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppColors.rLg),
          ),
          textStyle: const TextStyle(
            fontFamily: arabicFamily,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          minimumSize: const Size(0, 47),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppColors.rLg),
          ),
          textStyle: const TextStyle(
            fontFamily: arabicFamily,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: const TextStyle(
              fontFamily: arabicFamily, fontWeight: FontWeight.w600),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.primary,
        unselectedLabelColor: AppColors.text2,
        indicatorColor: AppColors.primary,
        dividerColor: AppColors.border,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: const TextStyle(
          fontFamily: arabicFamily,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(
          fontFamily: arabicFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      // Sheet: the primary call to action is the bronze fill.
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.accent,
        foregroundColor: isDark ? AppColors.bg : AppColors.textOnDark,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.rMd),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.sheet,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.rXl),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColors.sheet,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: AppColors.barrier,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(25),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor:
            isDark ? const Color(0xFF2B3531) : AppColors.primary700,
        contentTextStyle: TextStyle(
          fontFamily: arabicFamily,
          fontSize: 14,
          color: AppColors.textOnDark,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.rMd),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: AppColors.concrete,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        side: BorderSide(color: AppColors.border),
        labelStyle: TextStyle(
          fontFamily: arabicFamily,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.rSm),
        ),
      ),
    );
  }

  static Color get _controlBorder => AppColors.controlBorder;
  static Color get _controlIcon => AppColors.controlIcon;

  static OutlineInputBorder _outline(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppColors.rMd),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
