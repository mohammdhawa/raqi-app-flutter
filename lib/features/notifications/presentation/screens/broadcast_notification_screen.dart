import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';
import '../../../requests/presentation/decision_rows.dart' show arabicShortDate;
import '../../domain/notification_model.dart';
import '../providers/notifications_controller.dart';
import '../../../../core/theme/app_colors.dart';

/// Full-screen view of a single admin broadcast (`type == "broadcast"`).
///
/// Broadcasts carry only a title + body — there is no document or leave
/// request to open — so tapping one lands here to read the full message.
///
/// The screen resolves the broadcast in two ways:
///  * [initial] is supplied when opened from the in-app notifications list,
///    so the content renders instantly with no flicker.
///  * Otherwise (opened from an FCM push tap) it looks the broadcast up in
///    the notifications list by its stable [broadcastId] — the list refreshes
///    itself on first watch, and broadcasts are recent so they land on page 1.
class BroadcastNotificationScreen extends ConsumerStatefulWidget {
  const BroadcastNotificationScreen({
    super.key,
    required this.broadcastId,
    this.initial,
  });

  /// Stable broadcast id (uuid) from the FCM payload / list field.
  final String broadcastId;

  /// The already-loaded notification, when navigated from the list.
  final AppNotification? initial;

  @override
  ConsumerState<BroadcastNotificationScreen> createState() =>
      _BroadcastNotificationScreenState();
}

class _BroadcastNotificationScreenState
    extends ConsumerState<BroadcastNotificationScreen> {
  bool _markedRead = false;

  /// Finds the matching broadcast in the current list state, falling back to
  /// the [initial] passed in via navigation.
  AppNotification? _resolve(NotificationsListState state) {
    for (final n in state.notifications) {
      if (n.broadcastId == widget.broadcastId) return n;
    }
    return widget.initial;
  }

  /// Marks the broadcast read once, using the resolved server id. Safe to call
  /// repeatedly — the controller no-ops when the row is already read.
  void _markReadOnce(AppNotification notification) {
    if (_markedRead || notification.isRead) return;
    _markedRead = true;
    Future.microtask(() {
      ref
          .read(notificationsListProvider.notifier)
          .markAsRead(notification.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsListProvider);
    final notification = _resolve(state);

    if (notification != null) {
      _markReadOnce(notification);
    }

    final when = notification == null
        ? null
        : '${arabicShortDate(notification.createdAt)} ${notification.createdAt.year}، '
            '${ltr(_hm(notification.createdAt))}';

    if (notification != null) {
      return SunaaPushedPage(
        context: 'الإشعارات',
        title: 'تعميم إداري',
        subtitle: when,
        children: [
          SunaaHeroMini(
            eyebrow: 'تعميم للموظفين',
            title: notification.title,
          ),
          const SunaaSubhead('تفاصيل التعميم', top: 18),
          SunaaCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: SelectableText(
              notification.body,
              style: TextStyle(
                fontSize: 14,
                height: 2,
                color: AppColors.pick(const Color(0xFF486055), const Color(0xFFB1BFB5)),
              ),
            ),
          ),
        ],
      );
    }

    // Still fetching the list — show a spinner while we look for the
    // broadcast. Once loaded without it (buried past page 1, or a load
    // error), offer the full notifications list.
    final loading = state.isRefreshing || state.isLoadingFirstPage;
    return SunaaPushedPage(
      context: 'الإشعارات',
      body: Center(
        child: loading
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(24),
                child: SunaaCentreState(
                  compact: true,
                  icon: Icons.campaign_outlined,
                  title: 'تعذّر عرض التعميم',
                  message: 'يمكنك الاطلاع عليه من قائمة الإشعارات.',
                  action: SizedBox(
                    width: 200,
                    child: SunaaButton(
                      label: 'الإشعارات',
                      icon: Icons.notifications_none_rounded,
                      onPressed: () => context.go('/notifications'),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  static String _hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}
