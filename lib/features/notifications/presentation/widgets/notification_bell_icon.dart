import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/notifications_controller.dart';

/// Bell button with an unread-count badge, styled for the app's dark
/// (`AppColors.primary`) headers. Tapping it opens `/notifications`.
///
/// Drop this into any custom header row, alongside the screen's other
/// 36×36 icon buttons:
/// ```dart
/// Row(
///   children: const [
///     _HeaderIconBtn(icon: Icons.logout, onTap: onLogout),
///     SizedBox(width: 8),
///     NotificationBellIcon(),
///   ],
/// )
/// ```
///
/// Watching [unreadCountProvider] here — rather than in the parent header —
/// keeps rebuilds scoped to the badge when the count changes.
class NotificationBellIcon extends ConsumerWidget {
  const NotificationBellIcon({super.key, this.onLight = false});

  /// The redesign's light headers: a white, hairline-bordered button with
  /// an ink bell and a gold count.
  final bool onLight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(unreadCountProvider);

    return GestureDetector(
      onTap: () => context.push('/notifications'),
      child: SizedBox(
        width: 36,
        height: 36,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: onLight
                    ? AppColors.surface
                    : Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(onLight ? 12 : 4),
                border: onLight ? Border.all(color: AppColors.border) : null,
              ),
              child: Icon(
                Icons.notifications_outlined,
                color: onLight ? AppColors.text : Colors.white,
                size: 20,
              ),
            ),
            if (count > 0)
              Positioned(
                top: -4,
                left: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: onLight ? const Color(0xFFE7CA88) : AppColors.rejected,
                    borderRadius: BorderRadius.circular(AppColors.pill),
                    border: Border.all(
                      color: onLight ? AppColors.surface : AppColors.primary,
                      width: 1.5,
                    ),
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  child: Center(
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: TextStyle(
                        color: onLight ? const Color(0xFF453923) : Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
