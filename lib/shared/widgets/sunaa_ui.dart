import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import 'sunaa_building_art.dart';

/// Building blocks of the 2026 SUNAA mobile redesign, shared by the tabs.

/// White, hairline-bordered card with the redesign's 16 radius.
class SunaaCard extends StatelessWidget {
  const SunaaCard({
    required this.child,
    this.padding = EdgeInsets.zero,
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppColors.rXl);
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// A list inside a [SunaaCard], rows split by hairlines.
class SunaaCardList extends StatelessWidget {
  const SunaaCardList({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SunaaCard(
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: AppColors.border),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// The forest hero block. [watermark] draws the building line art on the
/// trailing side.
class SunaaHero extends StatelessWidget {
  const SunaaHero({
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 16),
    this.watermark = true,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool watermark;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.hero,
        borderRadius: BorderRadius.circular(AppColors.r2xl),
        border: AppColors.heroOutline,
      ),
      child: Stack(
        children: [
          // The towers and crane on the trailing side (the left in RTL),
          // fading out toward the text.
          if (watermark)
            const Positioned.fill(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FractionallySizedBox(
                  widthFactor: 0.5,
                  heightFactor: 0.94,
                  child: SunaaBuildingArt(),
                ),
              ),
            ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// The small eyebrow on a hero: a gold dash, then the text.
class HeroEyebrow extends StatelessWidget {
  const HeroEyebrow(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 17, height: 2, color: AppColors.accentOnDark),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFFD2E2CD),
            ),
          ),
        ),
      ],
    );
  }
}

/// The page title of a tab: large heading and a muted subtitle.
class SunaaPageTitle extends StatelessWidget {
  const SunaaPageTitle({
    required this.title,
    this.subtitle,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTheme.display().copyWith(
                  fontSize: 28,
                  height: 1.35,
                  color: AppColors.text,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.text2,
                  ),
                ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// A section label with an optional link on the far side.
class SunaaSectionHeader extends StatelessWidget {
  const SunaaSectionHeader({
    required this.title,
    this.linkLabel,
    this.onLink,
    this.linkKey,
    super.key,
  });

  final String title;
  final String? linkLabel;
  final VoidCallback? onLink;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
          ),
          if (linkLabel != null)
            InkWell(
              key: linkKey,
              onTap: onLink,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      linkLabel!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Colour pairs for tinted icon tiles.
enum SunaaTint {
  sage,
  wheat,
  sky,
  rose,
  lav;

  Color get background => switch (this) {
        sage => AppColors.sage,
        wheat => AppColors.accentSoft,
        sky => AppColors.skyBg,
        rose => AppColors.roseBg,
        lav => AppColors.lavBg,
      };

  Color get foreground => switch (this) {
        sage => AppColors.sageText,
        wheat => AppColors.accentText,
        sky => AppColors.skyText,
        rose => AppColors.roseText,
        lav => AppColors.lavText,
      };
}

/// A rounded square holding an icon on a tint.
class SunaaIconBox extends StatelessWidget {
  const SunaaIconBox({
    required this.icon,
    this.tint = SunaaTint.sage,
    this.size = 39,
    super.key,
  });

  final IconData icon;
  final SunaaTint tint;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: size * 0.54, color: tint.foreground),
    );
  }
}

/// A status pill: dot and short label on a tint.
class SunaaPill extends StatelessWidget {
  const SunaaPill({
    required this.label,
    required this.foreground,
    required this.background,
    super.key,
  });

  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: foreground,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Up to two initials of [name] for an avatar.
String initialsOf(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '؟';
  // «الخطيب» gives «خ», not the article's «ا».
  String initial(String p) => (p.startsWith('ال') && p.characters.length > 2
          ? p.characters.skip(2)
          : p.characters)
      .first;
  if (parts.length == 1) return initial(parts.first);
  return '${initial(parts.first)} ${initial(parts[1])}';
}

/// A round initials avatar on wheat.
class SunaaAvatar extends StatelessWidget {
  const SunaaAvatar({
    required this.name,
    this.size = 33,
    this.strong = false,
    super.key,
  });

  final String name;
  final double size;

  /// Forest disc with white initials, as on the «أنا» profile card.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: strong
            ? AppColors.pick(AppColors.primary, const Color(0xFF244A39))
            : AppColors.pick(const Color(0xFFECE8DB), const Color(0xFF403B30)),
        shape: BoxShape.circle,
      ),
      child: Text(
        initialsOf(name),
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: size * 0.33,
          fontWeight: FontWeight.w700,
          color: strong
              ? AppColors.pick(Colors.white, const Color(0xFFD3E9CE))
              : AppColors.pick(const Color(0xFF665A40), const Color(0xFFE3D3AE)),
          height: 1.1,
        ),
      ),
    );
  }
}

/// The SUNAA brand bar at the top of a tab: mark and wordmark on the start
/// side, [actions] on the end side.
class SunaaBrandBar extends StatelessWidget {
  const SunaaBrandBar({this.actions = const [], super.key});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 49,
      child: Row(
        children: [
          Image.asset(
            AppColors.isDark
                ? 'assets/sunaa-mark-on-dark.png'
                : 'assets/sunaa-mark.png',
            width: 29,
            height: 29,
            errorBuilder: (_, __, ___) => Icon(
              Icons.apartment_rounded,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'SUNAA',
            textDirection: TextDirection.ltr,
            style: AppTheme.latin(
              size: 13,
              weight: FontWeight.w700,
              letterSpacing: 2,
              color: AppColors.text,
            ),
          ),
          const Spacer(),
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            actions[i],
          ],
        ],
      ),
    );
  }
}

/// A short isolated left-to-right run (a time, an ID, a filename) inside
/// Arabic text, so its digits and punctuation keep their order.
String ltr(String s) => '\u2066$s\u2069';
