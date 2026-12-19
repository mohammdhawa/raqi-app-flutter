import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// One side destination of [SunaaNavBar].
class SunaaNavItem {
  const SunaaNavItem({
    required this.icon,
    required this.label,
    this.badgeCount = 0,
    this.key,
  });

  final IconData icon;
  final String label;

  /// A small pale-sage count on the icon; hidden at 0.
  final int badgeCount;
  final Key? key;
}

/// The SUNAA floating navigation bar: a white, hairline-bordered surface
/// floating above the page, four labelled destinations and a raised centre
/// control between them.
///
/// Destinations are given in reading order. Under the app's RTL
/// [Directionality] the first two sit right of the centre control and the
/// last two left of it (اليوم، الطلبات، ◉، الفريق، أنا).
///
/// Use it as a [Scaffold.bottomNavigationBar] with `extendBody: true`: its
/// height includes the bottom safe area and the raised control's lift, so
/// the body's bottom padding clears both and the last list item stays
/// reachable.
class SunaaNavBar extends StatelessWidget {
  const SunaaNavBar({
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    required this.centre,
    super.key,
  }) : assert(items.length == 4, 'Two destinations either side of centre');

  final List<SunaaNavItem> items;

  /// Index into [items] of the active destination, or -1 for none.
  final int currentIndex;
  final ValueChanged<int> onSelected;

  /// The raised control, laid out in a [raisedSize] box.
  final Widget centre;

  // Geometry at the 390-wide reference phone.
  static const double barHeight = 68;
  static const double sideInset = 12;
  static const double bottomGap = 15;
  static const double raisedSize = 76;
  static const double raisedLift = 32;

  /// Height the bar occupies above the bottom safe area, lift included.
  static const double occupiedHeight = barHeight + bottomGap + raisedLift;

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.viewPaddingOf(context).bottom;
    // Labels grow with the system text size, up to a point the slot can
    // hold; beyond it they would wrap or clip at five slots across.
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(minScaleFactor: 1, maxScaleFactor: 1.3);

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: SizedBox(
        height: occupiedHeight + safeBottom,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            sideInset,
            0,
            sideInset,
            bottomGap + safeBottom,
          ),
          child: LayoutBuilder(
            builder: (context, c) {
              final slot = c.maxWidth / 5;
              // On a narrow phone the raised control shrinks a little so it
              // never crowds the neighbouring labels.
              final scale = math.min(1.0, (slot + 18) / raisedSize);
              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: barHeight,
                    child: _BarSurface(
                      child: Row(
                        children: [
                          for (var i = 0; i < 2; i++) _slot(i),
                          const Expanded(child: SizedBox()),
                          for (var i = 2; i < 4; i++) _slot(i),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    width: slot + 24,
                    height: barHeight + raisedLift,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Transform.scale(
                        scale: scale,
                        alignment: Alignment.topCenter,
                        child: centre,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _slot(int i) {
    final item = items[i];
    return Expanded(
      child: _NavSlot(
        key: item.key,
        item: item,
        active: i == currentIndex,
        onTap: () => onSelected(i),
      ),
    );
  }
}

class _BarSurface extends StatelessWidget {
  const _BarSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.navSurface,
        borderRadius: BorderRadius.circular(AppColors.r3xl),
        border: Border.all(color: AppColors.navBorder),
        boxShadow: AppColors.shNav,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppColors.r3xl - 1),
        child: child,
      ),
    );
  }
}

class _NavSlot extends StatelessWidget {
  const _NavSlot({
    required this.item,
    required this.active,
    required this.onTap,
    super.key,
  });

  final SunaaNavItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.navActive : AppColors.navInactive;
    final badge = item.badgeCount;
    return Semantics(
      button: true,
      selected: active,
      label: badge > 0 ? '${item.label}، $badge بانتظار قرارك' : item.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (active) ...[
              // The pale sage spotlight cast down from the marker.
              Positioned.fill(
                top: 3,
                left: 2,
                right: 2,
                child: ClipPath(
                  clipper: const _SpotlightClipper(),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [AppColors.navSpotTop, AppColors.navSpotBottom],
                      ),
                    ),
                  ),
                ),
              ),
              // The short marker on the top edge.
              Align(
                alignment: Alignment.topCenter,
                child: Container(
                  width: 28,
                  height: 3,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius:
                        const BorderRadius.vertical(bottom: Radius.circular(2)),
                  ),
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(1, 0, 1, 7),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _BadgedIcon(icon: item.icon, color: color, count: badge),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      item.label,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: AppTheme.arabicFamily,
                        fontSize: 11,
                        height: 1.3,
                        color: color,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BadgedIcon extends StatelessWidget {
  const _BadgedIcon({
    required this.icon,
    required this.color,
    required this.count,
  });

  final IconData icon;
  final Color color;
  final int count;

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(icon, size: 21, color: color);
    if (count <= 0) return iconWidget;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        iconWidget,
        // Outer corner in reading order — top-left under RTL.
        PositionedDirectional(
          end: -8,
          top: -5,
          child: Container(
            key: const Key('nav-badge'),
            constraints: const BoxConstraints(minWidth: 15),
            height: 15,
            padding: const EdgeInsets.symmetric(horizontal: 3),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.sageStrong,
              borderRadius: BorderRadius.circular(AppColors.pill),
              border: Border.all(color: AppColors.navSurface, width: 1.5),
            ),
            child: Text(
              count > 99 ? '99+' : '$count',
              textDirection: TextDirection.ltr,
              textScaler: TextScaler.noScaling,
              style: AppTheme.latin(
                size: 9,
                weight: FontWeight.w600,
                color: AppColors.isDark ? AppColors.onPrimary : AppColors.primary,
                height: 1,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The trapezoid beneath the active tab: narrow at the marker, widening to
/// the bar's bottom edge.
class _SpotlightClipper extends CustomClipper<Path> {
  const _SpotlightClipper();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width * .29, 0)
    ..lineTo(size.width * .71, 0)
    ..lineTo(size.width * .94, size.height)
    ..lineTo(size.width * .06, size.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
