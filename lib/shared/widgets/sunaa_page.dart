import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import 'sunaa_ui.dart';

/// Pushed-screen building blocks of the 2026 SUNAA redesign: the sub-header
/// with its back button, the page intro, the fixed action bar, buttons,
/// segmented control, chips, search, rows, form fields and bottom sheets.
///
/// Measurements follow the approved 390-wide mockups.

// ── Palette details used only by these components ─────────────────────────

abstract final class SunaaInk {
  static Color get controlBorder =>
      AppColors.pick(const Color(0xFFCAD5C9), const Color(0xFF35423C));
  static Color get controlIcon =>
      AppColors.pick(const Color(0xFF68806C), const Color(0xFF9FB2A5));
  static Color get outlineBorder =>
      AppColors.pick(const Color(0xFFB8C7B8), const Color(0xFF4A5A52));
  static Color get dangerText =>
      AppColors.pick(const Color(0xFF8B3E33), const Color(0xFFF2AE98));
  static Color get dangerBg =>
      AppColors.pick(const Color(0xFFFFFAF7), const Color(0xFF312522));
  static Color get dangerBorder =>
      AppColors.pick(const Color(0xFFD8B7AE), const Color(0xFF6A4840));
  static Color get dangerIcon =>
      AppColors.pick(const Color(0xFF965043), const Color(0xFFF2AE98));
  static Color get segmentTrack =>
      AppColors.pick(const Color(0xFFE9EDE5), const Color(0xFF1D2523));
  static Color get chipBorder =>
      AppColors.pick(const Color(0xFFD7DED3), const Color(0xFF35423C));
  static Color get chipOnBg =>
      AppColors.pick(const Color(0xFFE5EFE4), const Color(0xFF2A4033));
  static Color get chipOnBorder =>
      AppColors.pick(const Color(0xFFADC6AD), const Color(0xFF4F7A5C));
  static Color get rowDivider =>
      AppColors.pick(const Color(0xFFE9ECE5), const Color(0xFF2E3934));
  static Color get noteBg =>
      AppColors.pick(const Color(0xFFEDF1E8), const Color(0xFF1F2926));
  static Color get noteText =>
      AppColors.pick(const Color(0xFF4A604F), const Color(0xFFB9C9BE));
  static Color get uploadBg =>
      AppColors.pick(const Color(0xFFEEF3EB), const Color(0xFF1B2422));
  static Color get uploadBorder =>
      AppColors.pick(const Color(0xFF9BB39E), const Color(0xFF4F6B57));
  static Color get handle =>
      AppColors.pick(const Color(0xFFC9D2C7), const Color(0xFF55635B));
  static Color get scrim => AppColors.barrier;
  static Color get unreadBg =>
      AppColors.pick(const Color(0xFFF6F8EF), const Color(0xFF1A2422));
  static Color get unreadDot =>
      AppColors.pick(const Color(0xFFA68143), const Color(0xFFD9BC82));
  static Color get heroSub =>
      AppColors.pick(const Color(0xFFD4E3D5), const Color(0xFFD4E3D5));
  static Color get countBg =>
      AppColors.pick(const Color(0xFFDCE4D6), const Color(0xFF2B3531));
  static Color get rule =>
      AppColors.pick(const Color(0xFFBAA16B), const Color(0xFFD9BC82));
  static Color get blurb =>
      AppColors.pick(const Color(0xFF486055), const Color(0xFFB1BFB5));
}

// ── Sub-header and page intro ──────────────────────────────────────────────

/// The 49-tall bar on top of a pushed screen: the back button on the start
/// side, the parent's name in the middle and an optional [action] on the end.
class SunaaSubnav extends StatelessWidget {
  const SunaaSubnav({
    required this.context,
    this.action,
    this.onBack,
    super.key,
  });

  /// The name of the screen this one was opened from.
  final String context;
  final Widget? action;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 49,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 19),
        child: Row(
          children: [
            SunaaBackButton(onPressed: onBack),
            Expanded(
              child: Text(
                this.context,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text2,
                ),
              ),
            ),
            // Keeps the label centred when there is no action.
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 33),
              child: action ?? const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

/// The white, hairline-bordered back button. Under RTL its chevron points
/// right, toward where the user came from.
class SunaaBackButton extends StatelessWidget {
  const SunaaBackButton({this.onPressed, super.key});

  final VoidCallback? onPressed;

  static void defaultBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else if (router != null) {
      router.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'رجوع',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('sunaa-back'),
          onTap: onPressed ?? () => defaultBack(context),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.text,
              // Physical right in either direction: «back» in Arabic.
              textDirection: TextDirection.ltr,
            ),
          ),
        ),
      ),
    );
  }
}

/// A text link for [SunaaSubnav.action] («تعليم الكل كمقروء»).
class SunaaSubnavLink extends StatelessWidget {
  const SunaaSubnavLink({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: onTap == null ? AppColors.text3 : AppColors.primary,
          ),
        ),
      ),
    );
  }
}

/// The large title and muted line under the sub-header.
class SunaaPageIntro extends StatelessWidget {
  const SunaaPageIntro({
    required this.title,
    this.subtitle,
    this.subtitleWidget,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTheme.display().copyWith(
              fontSize: 28,
              height: 1.42,
              letterSpacing: -0.4,
            ),
          ),
          if (subtitleWidget != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: subtitleWidget,
            )
          else if (subtitle != null && subtitle!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                subtitle!,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.55,
                  color: AppColors.text2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Pushed page scaffold ───────────────────────────────────────────────────

/// A pushed screen: sub-header, a scrolling body padded 19 on both sides,
/// and an optional fixed [bottomBar] (see [SunaaActionBar]).
///
/// Give [children] for a simple column, or [slivers] for lists. [onRefresh]
/// adds pull-to-refresh.
class SunaaPushedPage extends StatelessWidget {
  const SunaaPushedPage({
    required this.context,
    this.title,
    this.subtitle,
    this.subtitleWidget,
    this.children,
    this.slivers,
    this.body,
    this.bottomBar,
    this.action,
    this.onRefresh,
    this.onBack,
    this.controller,
    this.bottomPadding = 24,
    super.key,
  }) : assert(
          (children != null ? 1 : 0) +
                  (slivers != null ? 1 : 0) +
                  (body != null ? 1 : 0) ==
              1,
          'Give exactly one of children, slivers or body',
        );

  final String context;
  final String? title;
  final String? subtitle;
  final Widget? subtitleWidget;
  final List<Widget>? children;
  final List<Widget>? slivers;

  /// A custom body under the sub-header, for screens that lay out their own
  /// scrolling (a PDF viewer, an image).
  final Widget? body;
  final Widget? bottomBar;
  final Widget? action;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onBack;
  final ScrollController? controller;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (body != null) {
      content = body!;
    } else {
      final intro = title == null
          ? null
          : SunaaPageIntro(
              title: title!,
              subtitle: subtitle,
              subtitleWidget: subtitleWidget,
            );
      final allSlivers = <Widget>[
        if (intro != null)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(19, 6, 19, 0),
            sliver: SliverToBoxAdapter(child: intro),
          ),
        if (children != null)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
                19, intro == null ? 6 : 0, 19, bottomPadding),
            sliver: SliverList.list(children: children!),
          )
        else ...[
          ...slivers!,
          SliverToBoxAdapter(child: SizedBox(height: bottomPadding)),
        ],
      ];
      content = CustomScrollView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: allSlivers,
      );
      if (onRefresh != null) {
        content = RefreshIndicator(
          color: AppColors.primary,
          onRefresh: onRefresh!,
          child: content,
        );
      }
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        bottomNavigationBar: bottomBar,
        body: SafeArea(
          bottom: bottomBar == null,
          child: Column(
            children: [
              SunaaSubnav(
                context: this.context,
                action: action,
                onBack: onBack,
              ),
              Expanded(child: content),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontal padding for a sliver inside [SunaaPushedPage.slivers].
class SunaaSliverPad extends StatelessWidget {
  const SunaaSliverPad({required this.sliver, super.key});

  final Widget sliver;

  @override
  Widget build(BuildContext context) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 19),
        sliver: sliver,
      );
}

/// The fixed bar under a pushed screen's content: a hairline on top and one
/// or two buttons. It lifts above the keyboard and respects the bottom safe
/// area.
class SunaaActionBar extends StatelessWidget {
  const SunaaActionBar({required this.children, this.top, super.key});

  final List<Widget> children;

  /// Optional line above the buttons (a validation hint).
  final Widget? top;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.viewPaddingOf(context).bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.bg,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              19,
              12,
              19,
              keyboard > 0 ? 12 : math.max(20, safe + 8),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (top != null) ...[top!, const SizedBox(height: 8)],
                Row(
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0) const SizedBox(width: 9),
                      Expanded(child: children[i]),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Buttons ────────────────────────────────────────────────────────────────

enum SunaaButtonKind { primary, outline, danger }

/// The redesign's buttons: forest fill, white outline, or the soft danger
/// outline. 47 tall, 13 radius.
class SunaaButton extends StatelessWidget {
  const SunaaButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = SunaaButtonKind.primary,
    this.loading = false,
    this.height = 47,
    super.key,
  });

  const SunaaButton.outline({
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.height = 47,
    super.key,
  }) : kind = SunaaButtonKind.outline;

  const SunaaButton.danger({
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.height = 47,
    super.key,
  }) : kind = SunaaButtonKind.danger;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final SunaaButtonKind kind;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final (Color bg, Color fg, Color? border) = switch (kind) {
      SunaaButtonKind.primary => (
          enabled
              ? AppColors.primary
              : AppColors.pick(const Color(0xFF8DA597), const Color(0xFF3A4A42)),
          enabled ? AppColors.onPrimary : AppColors.pick(Colors.white, const Color(0xFF8D9C92)),
          null
        ),
      SunaaButtonKind.outline => (
          AppColors.surface,
          enabled ? AppColors.primary : AppColors.text3,
          SunaaInk.outlineBorder
        ),
      SunaaButtonKind.danger => (
          SunaaInk.dangerBg,
          enabled ? SunaaInk.dangerText : AppColors.text3,
          SunaaInk.dangerBorder
        ),
    };
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: border == null ? BorderSide.none : BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loading)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fg,
                    ),
                  )
                else if (icon != null)
                  Icon(icon, size: 19, color: fg),
                if (loading || icon != null) const SizedBox(width: 9),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: kind == SunaaButtonKind.primary ? 15 : 14,
                      fontWeight: FontWeight.w700,
                      color: fg,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Segmented control and chips ────────────────────────────────────────────

class SunaaSegment<T> {
  const SunaaSegment({
    required this.value,
    required this.label,
    this.count,
    this.key,
  });

  final T value;
  final String label;

  /// A number after the label («الواردة 11»); hidden when null.
  final int? count;
  final Key? key;
}

/// The pale track with a white pill on the selected segment.
class SunaaSegmented<T> extends StatelessWidget {
  const SunaaSegmented({
    required this.segments,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final List<SunaaSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: SunaaInk.segmentTrack,
        borderRadius: BorderRadius.circular(12),
        border: AppColors.isDark ? Border.all(color: AppColors.border) : null,
      ),
      child: Row(
        children: [
          for (var i = 0; i < segments.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(child: _segment(segments[i])),
          ],
        ],
      ),
    );
  }

  Widget _segment(SunaaSegment<T> s) {
    final on = s.value == selected;
    final label = s.count == null ? s.label : '${s.label} ${s.count}';
    return Semantics(
      selected: on,
      button: true,
      child: GestureDetector(
        key: s.key,
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(s.value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on
                ? (AppColors.isDark ? AppColors.sage : AppColors.surface)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: on && AppColors.isDark
                ? Border.all(color: SunaaInk.chipOnBorder)
                : null,
            boxShadow: on && !AppColors.isDark
                ? const [
                    BoxShadow(
                      color: Color(0x12213325),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              fontWeight: on ? FontWeight.w700 : FontWeight.w400,
              color: on ? AppColors.primary : AppColors.text2,
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded filter or choice chip.
class SunaaChip extends StatelessWidget {
  const SunaaChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.primary : AppColors.text2;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? SunaaInk.chipOnBg : AppColors.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? SunaaInk.chipOnBorder : SunaaInk.chipBorder,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 14, color: fg),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Chips wrapped onto as many lines as they need.
class SunaaChipWrap extends StatelessWidget {
  const SunaaChipWrap({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Wrap(spacing: 6, runSpacing: 6, children: children),
      );
}

// ── Search ─────────────────────────────────────────────────────────────────

/// The white search field with the magnifier on the start side.
class SunaaSearchField extends StatelessWidget {
  const SunaaSearchField({
    required this.hint,
    this.controller,
    this.onChanged,
    this.fieldKey,
    super.key,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: fieldKey,
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: TextStyle(fontSize: 13, color: AppColors.text),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 13, color: AppColors.text2),
        isDense: true,
        filled: true,
        fillColor: AppColors.surface,
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 20,
          color: AppColors.text2,
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 42),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: _searchBorder(AppColors.border),
        enabledBorder: _searchBorder(AppColors.border),
        focusedBorder: _searchBorder(AppColors.primary),
      ),
    );
  }

  static OutlineInputBorder _searchBorder(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c),
      );
}

// ── Rows ───────────────────────────────────────────────────────────────────

/// One row in a grouped card: a leading tile, a bold title over a muted
/// line, and a trailing widget (chevron, pill, action).
class SunaaRow extends StatelessWidget {
  const SunaaRow({
    required this.title,
    this.subtitle,
    this.subtitleWidget,
    this.leading,
    this.trailing,
    this.onTap,
    this.minHeight = 55,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    this.titleMaxLines = 2,
    this.background,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final double minHeight;
  final EdgeInsetsGeometry padding;
  final int titleMaxLines;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final body = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 10)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: titleMaxLines,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.55,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                  if (subtitleWidget != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: subtitleWidget,
                    )
                  else if (subtitle != null && subtitle!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.6,
                          color: AppColors.text2,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ],
        ),
      ),
    );
    return Material(
      color: background ?? Colors.transparent,
      child: onTap == null ? body : InkWell(onTap: onTap, child: body),
    );
  }
}

/// The muted chevron that ends a tappable row, pointing forward (left under
/// RTL).
class SunaaChevron extends StatelessWidget {
  const SunaaChevron({super.key});

  @override
  Widget build(BuildContext context) => Icon(
        Icons.chevron_left_rounded,
        size: 20,
        color: AppColors.text2,
        textDirection: TextDirection.ltr,
      );
}

/// The icon tile at the start of a [SunaaRow]: 36×37, 12 radius.
class SunaaRowIcon extends StatelessWidget {
  const SunaaRowIcon(this.icon, {this.tint = SunaaTint.sage, super.key});

  final IconData icon;
  final SunaaTint tint;

  @override
  Widget build(BuildContext context) => Container(
        width: 37,
        height: 37,
        decoration: BoxDecoration(
          color: tint.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 19, color: tint.foreground),
      );
}

/// A round initials avatar on a tint, for people rows.
class SunaaTintAvatar extends StatelessWidget {
  const SunaaTintAvatar({
    required this.name,
    this.tint = SunaaTint.sage,
    this.size = 37,
    super.key,
  });

  final String name;
  final SunaaTint tint;
  final double size;

  /// A stable tint per name, so the same person keeps their colour.
  static SunaaTint tintFor(String name) {
    const tints = [
      SunaaTint.sage,
      SunaaTint.lav,
      SunaaTint.wheat,
      SunaaTint.sky,
    ];
    final code = name.runes.fold<int>(0, (a, r) => a + r);
    return tints[code % tints.length];
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tint.background, shape: BoxShape.circle),
      child: Text(
        initialsOf(name),
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
          color: tint.foreground,
          height: 1.1,
        ),
      ),
    );
  }
}

/// A label / value line inside a padded card («أيام العمل المحسوبة · 3 أيام»).
class SunaaKeyValue extends StatelessWidget {
  const SunaaKeyValue({
    required this.label,
    required this.value,
    this.valueWidget,
    this.last = false,
    super.key,
  });

  final String label;
  final String value;
  final Widget? valueWidget;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(bottom: BorderSide(color: SunaaInk.rowDivider)),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: AppColors.text2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: valueWidget ??
                  Text(
                    value,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A padded white card holding [SunaaKeyValue] lines or free content.
class SunaaPaddedCard extends StatelessWidget {
  const SunaaPaddedCard({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) =>
      SunaaCard(padding: padding, child: child);
}

/// The quiet sage note under a section («يتطلب التسجيل موقعك…»).
class SunaaNote extends StatelessWidget {
  const SunaaNote(this.text, {this.icon, this.color, super.key});

  final String text;
  final IconData? icon;

  /// Background override, e.g. the wheat warning tone.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final warn = color != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color ?? SunaaInk.noteBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                icon,
                size: 16,
                color: warn ? AppColors.accentText : SunaaInk.noteText,
              ),
            ),
            const SizedBox(width: 7),
          ],
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                height: 1.75,
                color: warn ? AppColors.accentText : SunaaInk.noteText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Section header for pushed screens: a 16-bold title and a small muted
/// meta («٤ أجهزة», «تعديل القائمة») or a link on the far side.
class SunaaSubhead extends StatelessWidget {
  const SunaaSubhead(
    this.title, {
    this.meta,
    this.onMeta,
    this.metaKey,
    this.top = 15,
    super.key,
  });

  final String title;
  final String? meta;
  final VoidCallback? onMeta;
  final Key? metaKey;
  final double top;

  @override
  Widget build(BuildContext context) {
    final metaText = meta == null
        ? null
        : Text(
            meta!,
            style: TextStyle(
              fontSize: 11,
              fontWeight: onMeta == null ? FontWeight.w400 : FontWeight.w700,
              color: onMeta == null ? AppColors.text2 : AppColors.primary,
            ),
          );
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 17,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
          ),
          if (metaText != null)
            onMeta == null
                ? metaText
                : InkWell(
                    key: metaKey,
                    onTap: onMeta,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 6),
                      child: metaText,
                    ),
                  ),
        ],
      ),
    );
  }
}

// ── Hero ───────────────────────────────────────────────────────────────────

/// The compact forest block on pushed screens: eyebrow, a 21 title and a
/// muted line, with optional [art] on the far side.
class SunaaHeroMini extends StatelessWidget {
  const SunaaHeroMini({
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.subtitleWidget,
    this.art,
    this.titleStyle,
    this.minHeight = 92,
    super.key,
  });

  final String? eyebrow;
  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;
  final Widget? art;
  final TextStyle? titleStyle;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: minHeight),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.hero,
        borderRadius: BorderRadius.circular(AppColors.r2xl),
        border: AppColors.heroOutline,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (eyebrow != null) HeroEyebrow(eyebrow!),
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    title,
                    style: titleStyle ??
                        TextStyle(
                          fontSize: 21,
                          height: 1.45,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textOnDark,
                        ),
                  ),
                ),
                if (subtitleWidget != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: subtitleWidget,
                  )
                else if (subtitle != null && subtitle!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.55,
                        color: SunaaInk.heroSub,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (art != null) ...[const SizedBox(width: 12), art!],
        ],
      ),
    );
  }
}

// ── Forms ──────────────────────────────────────────────────────────────────

/// A form field label over its control.
class SunaaField extends StatelessWidget {
  const SunaaField({
    required this.label,
    required this.child,
    this.top = 12,
    super.key,
  });

  final String label;
  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// A tappable control that looks like a text field (a picker, a date).
class SunaaControl extends StatelessWidget {
  const SunaaControl({
    required this.text,
    this.placeholder = false,
    this.icon,
    this.onTap,
    this.error = false,
    super.key,
  });

  final String text;
  final bool placeholder;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: error ? AppColors.rejected : SunaaInk.controlBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 13,
                      color: placeholder ? AppColors.text3 : AppColors.text,
                    ),
                  ),
                ),
                if (icon != null)
                  Icon(icon, size: 18, color: SunaaInk.controlIcon),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The dashed well for picking a file.
class SunaaUploadBox extends StatelessWidget {
  const SunaaUploadBox({
    required this.label,
    this.icon = Icons.upload_file_outlined,
    this.onTap,
    this.trailing,
    this.error = false,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _DashedRRectPainter(
        color: error ? AppColors.rejected : SunaaInk.uploadBorder,
        radius: 11,
      ),
      child: Material(
        color: SunaaInk.uploadBg,
        borderRadius: BorderRadius.circular(11),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
            child: Row(
              children: [
                Icon(icon, size: 20, color: AppColors.primary),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(radius),
      ).deflate(0.5));
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
        d += 7;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter old) =>
      old.color != color || old.radius != radius;
}

/// A small outlined pill button («+ مرفقات إضافية», «+ إضافة عنصر»).
class SunaaPillButton extends StatelessWidget {
  const SunaaPillButton({
    required this.label,
    required this.onPressed,
    this.icon = Icons.add_rounded,
    this.strong = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData icon;

  /// Sage (true) or plain white.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return SunaaChip(
      label: label,
      selected: strong,
      onTap: onPressed,
      icon: icon,
    );
  }
}

// ── Bottom sheets ──────────────────────────────────────────────────────────

/// Opens a redesign bottom sheet over a dimmed page.
Future<T?> showSunaaSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool useRootNavigator = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    useRootNavigator: useRootNavigator,
    backgroundColor: AppColors.sheet,
    barrierColor: SunaaInk.scrim,
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
      side: AppColors.isDark
          ? BorderSide(color: AppColors.navBorder)
          : BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: builder(context),
    ),
  );
}

/// The body of a redesign sheet: grabber, a 23 title, a muted line, then
/// [children]. Scrolls when taller than the screen and lifts with the
/// keyboard.
class SunaaSheet extends StatelessWidget {
  const SunaaSheet({
    required this.title,
    this.subtitle,
    this.subtitleWidget,
    this.children = const [],
    this.actions = const [],
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;
  final List<Widget> children;

  /// Buttons stacked under the content, outside the scroll.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final safe = MediaQuery.viewPaddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 11),
          Center(
            child: Container(
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                color: SunaaInk.handle,
                borderRadius: BorderRadius.circular(9),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 19),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: AppTheme.display().copyWith(
                      fontSize: 23,
                      height: 1.42,
                    ),
                  ),
                  if (subtitleWidget != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 10),
                      child: subtitleWidget,
                    )
                  else if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 10),
                      child: Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.55,
                          color: AppColors.text2,
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 10),
                  ...children,
                ],
              ),
            ),
          ),
          if (actions.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(
                19,
                14,
                19,
                keyboard > 0 ? 12 : math.max(20, safe + 8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < actions.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    actions[i],
                  ],
                ],
              ),
            )
          else
            SizedBox(height: math.max(20, safe + 8)),
        ],
      ),
    );
  }
}

/// A confirmation sheet with an optional note field. Returns the note
/// (possibly empty) when confirmed, null when dismissed.
///
/// When [noteRequired] is set the confirm button stays disabled until the
/// note has [noteMinLength] non-blank characters.
Future<String?> showSunaaConfirmSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required String confirmLabel,
  IconData? confirmIcon = Icons.check_rounded,
  bool danger = false,
  String? noteLabel,
  String? noteHint,
  bool noteRequired = false,
  int noteMinLength = 1,
  int noteMaxLength = 1000,
  String cancelLabel = 'إلغاء',
  Key? confirmKey,
}) {
  return showSunaaSheet<String>(
    context,
    builder: (_) => _ConfirmSheet(
      title: title,
      subtitle: subtitle,
      confirmLabel: confirmLabel,
      confirmIcon: confirmIcon,
      danger: danger,
      noteLabel: noteLabel,
      noteHint: noteHint,
      noteRequired: noteRequired,
      noteMinLength: noteMinLength,
      noteMaxLength: noteMaxLength,
      cancelLabel: cancelLabel,
      confirmKey: confirmKey,
    ),
  );
}

class _ConfirmSheet extends StatefulWidget {
  const _ConfirmSheet({
    required this.title,
    required this.subtitle,
    required this.confirmLabel,
    required this.confirmIcon,
    required this.danger,
    required this.noteLabel,
    required this.noteHint,
    required this.noteRequired,
    required this.noteMinLength,
    required this.noteMaxLength,
    required this.cancelLabel,
    required this.confirmKey,
  });

  final String title;
  final String? subtitle;
  final String confirmLabel;
  final IconData? confirmIcon;
  final bool danger;
  final String? noteLabel;
  final String? noteHint;
  final bool noteRequired;
  final int noteMinLength;
  final int noteMaxLength;
  final String cancelLabel;
  final Key? confirmKey;

  @override
  State<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<_ConfirmSheet> {
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _note.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _valid =>
      !widget.noteRequired ||
      _note.text.trim().length >= widget.noteMinLength;

  @override
  Widget build(BuildContext context) {
    final confirm = widget.danger
        ? SunaaButton.danger(
            key: widget.confirmKey,
            label: widget.confirmLabel,
            icon: widget.confirmIcon,
            onPressed: _valid
                ? () => Navigator.of(context).pop(_note.text.trim())
                : null,
          )
        : SunaaButton(
            key: widget.confirmKey,
            label: widget.confirmLabel,
            icon: widget.confirmIcon,
            onPressed: _valid
                ? () => Navigator.of(context).pop(_note.text.trim())
                : null,
          );
    return SunaaSheet(
      title: widget.title,
      subtitle: widget.subtitle,
      children: [
        if (widget.noteLabel != null)
          SunaaField(
            top: 2,
            label: widget.noteLabel!,
            child: TextField(
              key: const Key('sunaa-confirm-note'),
              controller: _note,
              minLines: 1,
              maxLines: 4,
              maxLength: widget.noteMaxLength,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: widget.noteHint,
                counterText: '',
              ),
            ),
          ),
      ],
      actions: [
        confirm,
        SunaaButton.outline(
          label: widget.cancelLabel,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

// ── Workflow stages ────────────────────────────────────────────────────────

enum SunaaStageState { done, current, waiting, rejected }

/// One step in an approval chain: a 24 circle (check or number), the
/// approver and a muted status line.
class SunaaStageRow extends StatelessWidget {
  const SunaaStageRow({
    required this.index,
    required this.title,
    required this.subtitle,
    this.state = SunaaStageState.waiting,
    this.subtitleColor,
    super.key,
  });

  final int index;
  final String title;
  final String subtitle;
  final SunaaStageState state;
  final Color? subtitleColor;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Widget glyph) = switch (state) {
      SunaaStageState.done => (
          AppColors.sage,
          AppColors.primary,
          Icon(Icons.check_rounded, size: 16, color: AppColors.primary)
        ),
      SunaaStageState.rejected => (
          AppColors.roseBg,
          AppColors.roseText,
          Icon(Icons.close_rounded, size: 16, color: AppColors.roseText)
        ),
      SunaaStageState.current => (
          AppColors.accentSoft,
          AppColors.accentText,
          _num(index, AppColors.accentText)
        ),
      SunaaStageState.waiting => (
          AppColors.sage,
          AppColors.primary,
          _num(index, AppColors.primary)
        ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: glyph,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: fg == AppColors.roseText ? fg : AppColors.text,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: subtitleColor ?? AppColors.text2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget _num(int n, Color c) => Text(
        '$n',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: c,
          height: 1,
        ),
      );
}

// ── Centred states ─────────────────────────────────────────────────────────

/// The centred icon, title, message and action used for not-found, update
/// and empty states.
class SunaaCentreState extends StatelessWidget {
  const SunaaCentreState({
    required this.icon,
    required this.title,
    this.message,
    this.tint = SunaaTint.wheat,
    this.action,
    this.compact = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? message;
  final SunaaTint tint;
  final Widget? action;

  /// Smaller icon and title, for empty lists inside a screen.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final box = compact ? 52.0 : 64.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: box,
          height: box,
          decoration: BoxDecoration(
            color: tint.background,
            borderRadius: BorderRadius.circular(compact ? 17 : 21),
          ),
          child: Icon(icon, size: box * 0.47, color: tint.foreground),
        ),
        SizedBox(height: compact ? 10 : 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppTheme.display().copyWith(
            fontSize: compact ? 16 : 28,
            height: 1.4,
          ),
        ),
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 12 : 13,
                height: 1.9,
                color: AppColors.text2,
              ),
            ),
          ),
        if (action != null) ...[
          SizedBox(height: compact ? 12 : 14),
          action!,
        ],
      ],
    );
  }
}

/// A white paper sheet with a forest top edge, for attachment previews.
class SunaaPaper extends StatelessWidget {
  const SunaaPaper({required this.child, this.padding, super.key});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(3),
        border: Border(
          top: BorderSide(color: AppColors.primary, width: 4),
          left: const BorderSide(color: Color(0xFFE2E5DC)),
          right: const BorderSide(color: Color(0xFFE2E5DC)),
          bottom: const BorderSide(color: Color(0xFFE2E5DC)),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x09294332),
            blurRadius: 15,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 19, vertical: 24),
      child: child,
    );
  }
}

/// A count chip in a segment or header («11»).
class SunaaCount extends StatelessWidget {
  const SunaaCount(this.value, {super.key});

  final int value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: SunaaInk.countBg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          '$value',
          textDirection: TextDirection.ltr,
          style: AppTheme.latin(size: 10, weight: FontWeight.w600),
        ),
      );
}

/// Latin digits and IDs (DOC-173, 1.2 MB, 07:29) in Inter.
TextStyle sunaaLatin({
  double size = 12,
  Color? color,
  FontWeight weight = FontWeight.w500,
}) =>
    AppTheme.latin(size: size, color: color ?? AppColors.text2, weight: weight);
