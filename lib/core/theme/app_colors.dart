import 'package:flutter/material.dart';

/// Sunaa UI tokens (Digital Brand Sheet · 01 Foundations · v1.0), light set.
///
/// Brand green is the solid colour — app bars, headers, solid buttons and
/// active states. Bronze is the accent: the active-state block, the base
/// rule under dark blocks, and call-to-action fills. Surfaces are warm
/// concrete neutrals: a tinted page with white cards on top.
///
/// Token names predate the Sunaa identity and are kept so call-sites did not
/// have to change: `primary` is the sheet's `brand-green`, `accent` is the
/// sheet's `primary` (bronze).
class AppColors {
  AppColors._();

  // ── Brand ──────────────────────────────────────────────────────────
  static const Color primary = Color(0xFF1D5446); // brand-green
  static const Color primary700 = Color(0xFF163F34); // hover / pressed
  // Sunaa blocks are flat ("poured, solid"), so the gradient end-stop is the
  // same green; existing gradients render as a solid fill.
  static const Color primaryGrad = Color(0xFF1D5446);
  static const Color accent = Color(0xFF857245); // bronze (sheet: primary)
  static const Color accentHover = Color(0xFF6B5B35); // sheet: primary-hover
  static const Color accentText = Color(0xFF6B5B35); // sheet: brand-text
  // Bronze as text or icon on brand green — #857245 is fill-only there.
  static const Color accentOnDark = Color(0xFFD9C28E);
  static const Color accentSoft = Color(0xFFEFEADF); // sheet: brand-tint
  static const Color accentTint = Color(0x1F857245); // 12 % bronze

  // ── Surfaces ───────────────────────────────────────────────────────
  static const Color bg = Color(0xFFF3F1EC); // scaffold background
  static const Color surface = Color(0xFFFFFFFF); // cards, inputs
  static const Color surface2 = Color(0xFFE7E3DA); // surface-sunken, wells
  static const Color concrete = Color(0xFFD8D4CB); // neutral fills
  static const Color border = Color(0xFFD6D1C6);
  static const Color borderStrong = Color(0xFFC2BCAE);

  // ── Text ───────────────────────────────────────────────────────────
  static const Color text = Color(0xFF0E1613);
  static const Color text2 = Color(0xFF4A5551); // text-muted
  static const Color text3 = Color(0xFF6F7873);
  static const Color textOnDark = Color(0xFFFFFFFF);
  static const Color textOnDark2 = Color(0xC7FFFFFF); // 78 % white

  // ── Status (semantic) ──────────────────────────────────────────────
  // Pending is amber rather than brand bronze so a status never reads as
  // a brand accent.
  static const Color pending = Color(0xFFB7791F);
  static const Color pendingBg = Color(0xFFFBF1D9);
  static const Color pendingText = Color(0xFF8A5A0B);

  static const Color approved = Color(0xFF2E7D5B);
  static const Color approvedBg = Color(0xFFE3F1EA);
  static const Color approvedText = Color(0xFF1E5A3F);

  static const Color rejected = Color(0xFFB3261E);
  static const Color rejectedBg = Color(0xFFFBE7E5);
  static const Color rejectedText = Color(0xFF8A1B17);

  // ── Shadows ────────────────────────────────────────────────────────
  // Sunaa separates layers with hairline borders; shadows stay faint.
  static const List<BoxShadow> shCard = [
    BoxShadow(
      color: Color(0x0A0E1613),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> shCardLg = [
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

  static const List<BoxShadow> shGold = [
    BoxShadow(
      color: Color(0x33857245),
      blurRadius: 10,
      offset: Offset(0, 3),
    ),
  ];

  static const List<BoxShadow> shActionBar = [
    BoxShadow(
      color: Color(0x0D0E1613),
      blurRadius: 12,
      offset: Offset(0, -4),
    ),
  ];

  // ── Radii ──────────────────────────────────────────────────────────
  // Sheet scale is sm 2 · md 4 · lg 8. The larger legacy steps all resolve
  // to lg so nothing is rounder than 8.
  static const double rSm = 2;
  static const double rMd = 4;
  static const double rLg = 4;
  static const double rXl = 8;
  static const double r2xl = 8;
  static const double r3xl = 8;
  // Only for shapes that are genuinely round (badges, avatars, dots).
  static const double pill = 999;

  // ── Signature elements ─────────────────────────────────────────────
  static const double bronzeBlock = 8; // active-state square
  static const double bronzeBase = 4; // rule under dark blocks

  // ── Legacy aliases ────────────────────────────────────────────────
  // Keep existing call-sites compiling while the codebase migrates to
  // the new token names above.
  static const Color white = Color(0xFFFFFFFF);
  static const Color background = surface;
  static const Color textPrimary = text;
  static const Color textSecondary = text2;
  static const Color textOnPrimary = textOnDark;
  static const Color neutralLight = border;
  static const Color statusPending = pending;
  static const Color statusApproved = approved;
  static const Color statusRejected = rejected;
  static const Color statusPendingBg = pendingBg;
  static const Color statusApprovedBg = approvedBg;
  static const Color statusRejectedBg = rejectedBg;
}
