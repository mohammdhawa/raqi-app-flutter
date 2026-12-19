import 'package:flutter/material.dart';

/// Sunaa UI tokens — the 2026 mobile redesign (light floating navbar set),
/// in a light and a dark palette.
///
/// Forest green is the solid colour: hero blocks, solid buttons and active
/// states. Gold is the accent on forest; wheat and sage are the quiet tints
/// behind icons and badges. In light mode the page is warm off-white with
/// white, hairline-bordered cards; in dark mode it is near-black green with
/// raised slate cards, solid buttons turn pale sage with forest text, and
/// hero blocks stay deep forest.
///
/// The tokens read the active [AppPalette], so they are getters, not
/// constants. [AppColors.palette] is set by the theme controller before the
/// tree is rebuilt.
///
/// Token names predate the redesign and are kept so call-sites did not have
/// to change: `primary` is forest, `accent` is the bronze CTA fill.
/// One complete set of colour tokens.
@immutable
class AppPalette {
  const AppPalette._({
    required this.primary,
    required this.onPrimary,
    required this.primary700,
    required this.hero,
    required this.heroBorder,
    required this.accent,
    required this.accentHover,
    required this.accentText,
    required this.accentOnDark,
    required this.accentSoft,
    required this.accentTint,
    required this.sage,
    required this.sageStrong,
    required this.sageText,
    required this.heroText2,
    required this.navSurface,
    required this.navBorder,
    required this.navActive,
    required this.navInactive,
    required this.navSpotTop,
    required this.navSpotBottom,
    required this.navRingIdle,
    required this.navRingTrack,
    required this.skyBg,
    required this.skyText,
    required this.roseBg,
    required this.roseText,
    required this.lavBg,
    required this.lavText,
    required this.sandBg,
    required this.sandText,
    required this.bg,
    required this.surface,
    required this.sheet,
    required this.surface2,
    required this.concrete,
    required this.border,
    required this.borderStrong,
    required this.controlBorder,
    required this.controlIcon,
    required this.text,
    required this.text2,
    required this.text3,
    required this.textOnDark,
    required this.textOnDark2,
    required this.pending,
    required this.pendingBg,
    required this.pendingText,
    required this.approved,
    required this.approvedBg,
    required this.approvedText,
    required this.rejected,
    required this.rejectedBg,
    required this.rejectedText,
    required this.dangerBorder,
    required this.barrier,
    required this.shadow,
    required this.brightness,
  });

  final Brightness brightness;

  /// Solid fill, active state, links.
  final Color primary;

  /// Text and icons on [primary].
  final Color onPrimary;

  /// Pressed.
  final Color primary700;

  /// Hero blocks: forest in both modes.
  final Color hero;

  /// Hairline around hero blocks (dark only).
  final Color heroBorder;

  /// Bronze fill.
  final Color accent;
  final Color accentHover;

  /// Wheat text.
  final Color accentText;

  /// Gold on forest.
  final Color accentOnDark;

  /// Wheat tint.
  final Color accentSoft;

  /// 12 % bronze.
  final Color accentTint;

  /// Active states, quiet badges.
  final Color sage;

  /// Count badge.
  final Color sageStrong;
  final Color sageText;

  /// Secondary text on forest.
  final Color heroText2;

  /// Floating navbar.
  final Color navSurface;
  final Color navBorder;
  final Color navActive;
  final Color navInactive;
  final Color navSpotTop;
  final Color navSpotBottom;
  final Color navRingIdle;
  final Color navRingTrack;
  final Color skyBg;
  final Color skyText;
  final Color roseBg;
  final Color roseText;
  final Color lavBg;
  final Color lavText;
  final Color sandBg;
  final Color sandText;

  /// Scaffold background.
  final Color bg;

  /// Cards, inputs.
  final Color surface;

  /// Bottom sheets.
  final Color sheet;

  /// Sunken wells.
  final Color surface2;

  /// Neutral fills.
  final Color concrete;

  /// Hairline.
  final Color border;
  final Color borderStrong;

  /// Text fields.
  final Color controlBorder;
  final Color controlIcon;

  /// Ink.
  final Color text;

  /// Muted.
  final Color text2;
  final Color text3;

  /// Text on forest.
  final Color textOnDark;

  /// 78 % white.
  final Color textOnDark2;
  final Color pending;
  final Color pendingBg;
  final Color pendingText;
  final Color approved;
  final Color approvedBg;
  final Color approvedText;
  final Color rejected;
  final Color rejectedBg;
  final Color rejectedText;

  /// Outline of danger buttons.
  final Color dangerBorder;

  /// Modal barrier.
  final Color barrier;

  /// Base of every shadow.
  final Color shadow;

  static const light = AppPalette._(
    brightness: Brightness.light,
    primary: Color(0xFF154836),
    onPrimary: Color(0xFFFFFFFF),
    primary700: Color(0xFF0F3528),
    hero: Color(0xFF154836),
    heroBorder: Color(0x00000000),
    accent: Color(0xFF836C3D),
    accentHover: Color(0xFF6B5B35),
    accentText: Color(0xFF795D2E),
    accentOnDark: Color(0xFFE5CB92),
    accentSoft: Color(0xFFF3EDDB),
    accentTint: Color(0x1F836C3D),
    sage: Color(0xFFE6EFE5),
    sageStrong: Color(0xFFDCEBDC),
    sageText: Color(0xFF245C44),
    heroText2: Color(0xFFD3E1D5),
    navSurface: Color(0xFFFFFFFF),
    navBorder: Color(0xFFDCE3D9),
    navActive: Color(0xFF154836),
    navInactive: Color(0xFF607065),
    navSpotTop: Color(0xFFD4E6D5),
    navSpotBottom: Color(0x99EDF4EC),
    navRingIdle: Color(0xFFC5D7C6),
    navRingTrack: Color(0xFFDED8C8),
    skyBg: Color(0xFFE5EEF2),
    skyText: Color(0xFF406378),
    roseBg: Color(0xFFF5E7DF),
    roseText: Color(0xFF8A4C43),
    lavBg: Color(0xFFECE9F2),
    lavText: Color(0xFF645B77),
    sandBg: Color(0xFFE8DFCA),
    sandText: Color(0xFF69644F),
    bg: Color(0xFFF8F8F3),
    surface: Color(0xFFFFFFFF),
    sheet: Color(0xFFF8F8F3),
    surface2: Color(0xFFEDF1E8),
    concrete: Color(0xFFE6EEE2),
    border: Color(0xFFDCE3D9),
    borderStrong: Color(0xFFC9D3C6),
    controlBorder: Color(0xFFCAD5C9),
    controlIcon: Color(0xFF68806C),
    text: Color(0xFF19382F),
    text2: Color(0xFF586B60),
    text3: Color(0xFF74857A),
    textOnDark: Color(0xFFFFFFFF),
    textOnDark2: Color(0xC7FFFFFF),
    pending: Color(0xFFB7791F),
    pendingBg: Color(0xFFFBF1D9),
    pendingText: Color(0xFF8A5A0B),
    approved: Color(0xFF2E7D5B),
    approvedBg: Color(0xFFE3F1EA),
    approvedText: Color(0xFF1E5A3F),
    rejected: Color(0xFFB3261E),
    rejectedBg: Color(0xFFFBE7E5),
    rejectedText: Color(0xFF8A1B17),
    dangerBorder: Color(0xFFD7B3AC),
    barrier: Color(0x6310251D),
    shadow: Color(0xFF19382F),
  );

  static const dark = AppPalette._(
    brightness: Brightness.dark,
    primary: Color(0xFFAFD6B4),
    onPrimary: Color(0xFF17372A),
    primary700: Color(0xFF92C29A),
    hero: Color(0xFF224537),
    heroBorder: Color(0xFF3B5E49),
    accent: Color(0xFFD9BC82),
    accentHover: Color(0xFFC6A86D),
    accentText: Color(0xFFE5CB92),
    accentOnDark: Color(0xFFE5CB92),
    accentSoft: Color(0xFF403729),
    accentTint: Color(0x29D9BC82),
    sage: Color(0xFF2A4033),
    sageStrong: Color(0xFFD3E9CE),
    sageText: Color(0xFFB4D6B9),
    heroText2: Color(0xFFD3E1D5),
    navSurface: Color(0xFF26312B),
    navBorder: Color(0xFF3A4741),
    navActive: Color(0xFFD3E9CE),
    navInactive: Color(0xFFB9C7BC),
    navSpotTop: Color(0xFF3A5544),
    navSpotBottom: Color(0x0026312B),
    navRingIdle: Color(0xFF5F8468),
    navRingTrack: Color(0xFF3A4741),
    skyBg: Color(0xFF293C45),
    skyText: Color(0xFFA9CBDC),
    roseBg: Color(0xFF3D2A27),
    roseText: Color(0xFFF2B2A5),
    lavBg: Color(0xFF352F40),
    lavText: Color(0xFFCDBFE6),
    sandBg: Color(0xFF3F382B),
    sandText: Color(0xFFDCCFA9),
    bg: Color(0xFF121817),
    surface: Color(0xFF1D2523),
    sheet: Color(0xFF242E29),
    surface2: Color(0xFF171E1C),
    concrete: Color(0xFF2B3531),
    border: Color(0xFF35423C),
    borderStrong: Color(0xFF4A5A52),
    controlBorder: Color(0xFF35423C),
    controlIcon: Color(0xFF9FB2A5),
    text: Color(0xFFEEF3EE),
    text2: Color(0xFFB1BFB5),
    text3: Color(0xFF8D9C92),
    textOnDark: Color(0xFFFFFFFF),
    textOnDark2: Color(0xC7FFFFFF),
    pending: Color(0xFFE0B05E),
    pendingBg: Color(0xFF3D3022),
    pendingText: Color(0xFFE5CB92),
    approved: Color(0xFF8CCB9F),
    approvedBg: Color(0xFF243A2E),
    approvedText: Color(0xFFB4D6B9),
    rejected: Color(0xFFF2A28F),
    rejectedBg: Color(0xFF312522),
    rejectedText: Color(0xFFF2B2A5),
    dangerBorder: Color(0xFF6A4840),
    barrier: Color(0x99060A09),
    shadow: Color(0xFF000000),
  );
}

class AppColors {
  AppColors._();

  /// The palette every token reads. Set by the theme controller.
  static AppPalette palette = AppPalette.light;

  static bool get isDark => palette.brightness == Brightness.dark;

  /// [light] or [dark], by the active palette — for one-off colours that
  /// have no token.
  static Color pick(Color light, Color dark) => isDark ? dark : light;

  /// Text and icons on a solid status or accent fill (white in light mode,
  /// the page colour in dark mode, where those fills turn light).
  static Color get onSolid => isDark ? palette.bg : const Color(0xFFFFFFFF);

  /// The hairline around hero blocks: none in light mode.
  static BoxBorder? get heroOutline =>
      isDark ? Border.all(color: palette.heroBorder) : null;

  static Color get primary => palette.primary;
  static Color get onPrimary => palette.onPrimary;
  static Color get primary700 => palette.primary700;
  static Color get hero => palette.hero;
  static Color get heroBorder => palette.heroBorder;
  static Color get accent => palette.accent;
  static Color get accentHover => palette.accentHover;
  static Color get accentText => palette.accentText;
  static Color get accentOnDark => palette.accentOnDark;
  static Color get accentSoft => palette.accentSoft;
  static Color get accentTint => palette.accentTint;
  static Color get sage => palette.sage;
  static Color get sageStrong => palette.sageStrong;
  static Color get sageText => palette.sageText;
  static Color get heroText2 => palette.heroText2;
  static Color get navSurface => palette.navSurface;
  static Color get navBorder => palette.navBorder;
  static Color get navActive => palette.navActive;
  static Color get navInactive => palette.navInactive;
  static Color get navSpotTop => palette.navSpotTop;
  static Color get navSpotBottom => palette.navSpotBottom;
  static Color get navRingIdle => palette.navRingIdle;
  static Color get navRingTrack => palette.navRingTrack;
  static Color get skyBg => palette.skyBg;
  static Color get skyText => palette.skyText;
  static Color get roseBg => palette.roseBg;
  static Color get roseText => palette.roseText;
  static Color get lavBg => palette.lavBg;
  static Color get lavText => palette.lavText;
  static Color get sandBg => palette.sandBg;
  static Color get sandText => palette.sandText;
  static Color get bg => palette.bg;
  static Color get surface => palette.surface;
  static Color get sheet => palette.sheet;
  static Color get surface2 => palette.surface2;
  static Color get concrete => palette.concrete;
  static Color get border => palette.border;
  static Color get borderStrong => palette.borderStrong;
  static Color get controlBorder => palette.controlBorder;
  static Color get controlIcon => palette.controlIcon;
  static Color get text => palette.text;
  static Color get text2 => palette.text2;
  static Color get text3 => palette.text3;
  static Color get textOnDark => palette.textOnDark;
  static Color get textOnDark2 => palette.textOnDark2;
  static Color get pending => palette.pending;
  static Color get pendingBg => palette.pendingBg;
  static Color get pendingText => palette.pendingText;
  static Color get approved => palette.approved;
  static Color get approvedBg => palette.approvedBg;
  static Color get approvedText => palette.approvedText;
  static Color get rejected => palette.rejected;
  static Color get rejectedBg => palette.rejectedBg;
  static Color get rejectedText => palette.rejectedText;
  static Color get dangerBorder => palette.dangerBorder;
  static Color get barrier => palette.barrier;
  static Color get shadow => palette.shadow;

  // Blocks are flat, so the gradient end-stop is the hero colour.
  static Color get primaryGrad => palette.hero;

  // ── Shadows ────────────────────────────────────────────────────────
  // Layers are separated by hairline borders; shadows stay faint, and in
  // dark mode the navbar alone keeps a lift.

  /// The floating navbar's lift.
  static List<BoxShadow> get shNav => [
        BoxShadow(
          color: palette.shadow.withValues(alpha: isDark ? 0.45 : 0.063),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ];
  static List<BoxShadow> get shCard => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x0A19382F),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ];

  static List<BoxShadow> get shCardLg => isDark
      ? const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x140E1613),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
          BoxShadow(
            color: Color(0x0A0E1613),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ];

  static List<BoxShadow> get shGold => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x33857245),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ];

  static List<BoxShadow> get shActionBar => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x0D0E1613),
            blurRadius: 12,
            offset: Offset(0, -4),
          ),
        ];

  // ── Radii ──────────────────────────────────────────────────────────
  // The redesign is soft: inputs and buttons 13, cards 16, hero blocks 20,
  // the floating navbar 22.
  static const double rSm = 6;
  static const double rMd = 10;
  static const double rLg = 13;
  static const double rXl = 16;
  static const double r2xl = 20;
  static const double r3xl = 22;
  // Only for shapes that are genuinely round (badges, avatars, dots).
  static const double pill = 999;

  // ── Signature elements ─────────────────────────────────────────────
  static const double bronzeBlock = 8; // active-state square
  static const double bronzeBase = 4; // rule under dark blocks

  // ── Legacy aliases ────────────────────────────────────────────────
  // Keep existing call-sites compiling while the codebase migrates to
  // the new token names above.
  static const Color white = Color(0xFFFFFFFF);
  static Color get background => surface;
  static Color get textPrimary => text;
  static Color get textSecondary => text2;
  static Color get textOnPrimary => onPrimary;
  static Color get neutralLight => border;
  static Color get statusPending => pending;
  static Color get statusApproved => approved;
  static Color get statusRejected => rejected;
  static Color get statusPendingBg => pendingBg;
  static Color get statusApprovedBg => approvedBg;
  static Color get statusRejectedBg => rejectedBg;
}
