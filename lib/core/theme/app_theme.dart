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

  static ThemeData light() {
    // fontFamily here, not only on the text theme: most screens build their
    // own TextStyle(fontSize: …) and inherit the family from it.
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: arabicFamily,
    );
    final brandText = base.textTheme.apply(
      fontFamily: arabicFamily,
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    );

    return base.copyWith(
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: AppColors.textOnDark,
        secondary: AppColors.accent,
        onSecondary: AppColors.textOnDark,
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
        onError: AppColors.textOnDark,
      ),
      scaffoldBackgroundColor: AppColors.bg,
      textTheme: brandText,
      primaryTextTheme: brandText,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        // Signature 05 · Bronze base: a bronze rule under dark blocks.
        shape: const Border(
          bottom: BorderSide(
            color: AppColors.accent,
            width: AppColors.bronzeBase,
          ),
        ),
        titleTextStyle: TextStyle(
          fontFamily: arabicFamily,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColors.textOnDark,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.rMd),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: _outline(AppColors.borderStrong),
        enabledBorder: _outline(AppColors.borderStrong),
        // Sheet: focus is a bronze ring.
        focusedBorder: _outline(AppColors.accent, width: 2),
        errorBorder: _outline(AppColors.rejected, width: 1.5),
        focusedErrorBorder: _outline(AppColors.rejected, width: 1.5),
        labelStyle: TextStyle(
          fontFamily: arabicFamily,
          color: AppColors.text2,
          fontSize: 14,
        ),
        hintStyle: TextStyle(
          fontFamily: arabicFamily,
          color: AppColors.text3,
          fontSize: 14,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnDark,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppColors.rLg),
          ),
          textStyle: TextStyle(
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
          minimumSize: const Size.fromHeight(52),
          side: const BorderSide(color: AppColors.primary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppColors.rLg),
          ),
          textStyle: TextStyle(
            fontFamily: arabicFamily,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accentText,
          textStyle:
              TextStyle(fontFamily: arabicFamily, fontWeight: FontWeight.w600),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.textOnDark,
        unselectedLabelColor: AppColors.textOnDark.withValues(alpha: 0.65),
        indicatorColor: AppColors.accent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: TextStyle(
          fontFamily: arabicFamily,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: arabicFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      // Sheet: the primary call to action is the bronze fill.
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.textOnDark,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.rMd),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppColors.rXl),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppColors.rXl),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.primary700,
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
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.accent,
        linearTrackColor: AppColors.concrete,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        side: const BorderSide(color: AppColors.border),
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

  static OutlineInputBorder _outline(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppColors.rLg),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
