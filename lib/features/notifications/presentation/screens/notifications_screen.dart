import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';
import '../../../requests/presentation/decision_rows.dart' show arabicShortDate;
import '../../../attendance/presentation/providers/attendance_controller.dart';
import '../../../attendance/presentation/providers/leave_providers.dart';
import '../../domain/notification_model.dart';
import '../providers/notifications_controller.dart';

/// Full-screen notification centre: notifications grouped by day, unread
/// ones tinted with a gold dot, «تعليم الكل كمقروء» in the sub-header, and a
/// tap that opens the item the notification is about.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    if (currentScroll >= maxScroll - 200) {
      ref.read(notificationsListProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsListProvider);
    final unreadCount = state.notifications.where((n) => n.isUnread).length;
    final notifier = ref.read(notificationsListProvider.notifier);

    final markAll = state.isMarkingAllRead
        ? const Padding(
            padding: EdgeInsets.all(8),
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        : SunaaSubnavLink(
            key: const Key('notifications-mark-all'),
            label: 'تعليم الكل كمقروء',
            onTap: unreadCount > 0 ? notifier.markAllAsRead : null,
          );

    final loading = state.isLoadingFirstPage ||
        (state.isRefreshing && state.notifications.isEmpty);

    final List<Widget> slivers;
    if (loading) {
      slivers = const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    } else if (state.error != null && state.notifications.isEmpty) {
      slivers = [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: SunaaCentreState(
              compact: true,
              icon: Icons.wifi_off_rounded,
              tint: SunaaTint.rose,
              title: 'تعذّر تحميل الإشعارات',
              message: state.error!.message,
              action: SizedBox(
                width: 200,
                child: SunaaButton(
                  label: 'إعادة المحاولة',
                  icon: Icons.refresh_rounded,
                  onPressed: notifier.refresh,
                ),
              ),
            ),
          ),
        ),
      ];
    } else if (state.isEmpty) {
      slivers = const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: SunaaCentreState(
              compact: true,
              icon: Icons.notifications_none_rounded,
              tint: SunaaTint.sage,
              title: 'لا توجد إشعارات',
              message: 'ستظهر الإشعارات هنا عند وصول تحديثات جديدة.',
            ),
          ),
        ),
      ];
    } else {
      final grouped = _groupByDate(state.notifications);
      slivers = [
        for (final entry in grouped.entries) ...[
          SunaaSliverPad(
            sliver: SliverToBoxAdapter(
              child: SunaaSubhead(entry.key, top: 4),
            ),
          ),
          SunaaSliverPad(
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: SunaaCardList(
                  children: [
                    for (final n in entry.value)
                      _NotificationRow(
                        notification: n,
                        onTap: () => _onNotificationTap(n),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (state.isLoadingMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              ),
            ),
          ),
      ];
    }

    return SunaaPushedPage(
      context: 'النشاط',
      title: 'الإشعارات',
      subtitle: _unreadLine(unreadCount),
      action: markAll,
      controller: _scrollController,
      onRefresh: notifier.refresh,
      slivers: slivers,
    );
  }

  static String _unreadLine(int n) => switch (n) {
        0 => 'لا توجد إشعارات غير مقروءة',
        1 => 'إشعار واحد غير مقروء',
        2 => 'إشعاران غير مقروءين',
        >= 3 && <= 10 => '$n إشعارات غير مقروءة',
        _ => '$n إشعاراً غير مقروء',
      };

  // ── Tap handler ──────────────────────────────────────────────────

  Future<void> _onNotificationTap(AppNotification notification) async {
    // Mark as read (optimistic).
    ref.read(notificationsListProvider.notifier).markAsRead(notification.id);

    // A checkout reminder deep-links to the check-in/out screen so the user
    // can record the انصراف they forgot.
    if (notification.type == NotificationType.attendanceCheckoutReminder) {
      if (mounted) context.push('/attendance');
      return;
    }

    // A refusal read from the list is often the first the app hears of it —
    // the push may have arrived while it was closed. Refetch today's records
    // before opening the screen, forced past the same-day guard, so the
    // check-in button is back by the time the employee gets there.
    // A justification's confirmation or decision opens «تبريراتي». An
    // approval may have added a record to today, so refetch first.
    if (notification.type == NotificationType.attendanceJustification) {
      if (ref.exists(attendanceControllerProvider)) {
        ref.read(attendanceControllerProvider.notifier).reload();
      }
      if (mounted) context.push('/attendance/justifications');
      return;
    }

    if (notification.type == NotificationType.attendanceRejected) {
      if (ref.exists(attendanceControllerProvider)) {
        ref.read(attendanceControllerProvider.notifier).reload();
      }
      final date = notification.rejectionDate;
      final now = DateTime.now();
      final isToday = date != null &&
          date.year == now.year &&
          date.month == now.month &&
          date.day == now.day;
      if (!mounted) return;
      if (date == null || isToday) {
        context.push('/attendance');
      } else {
        context.push(
          '/attendance/history?date=${DateFormat('yyyy-MM-dd').format(date)}',
        );
      }
      return;
    }

    // An admin broadcast carries no document/leave id — open the dedicated
    // page to read the full message. Pass the notification as `extra` so it
    // renders instantly.
    if (notification.isBroadcast && notification.broadcastId != null) {
      if (mounted) {
        context.push(
          '/notifications/broadcast/${notification.broadcastId}',
          extra: notification,
        );
      }
      return;
    }

    // An HR-filed excuse adds an approved row the employee never submitted —
    // and takes balance days only when its type deducts. Re-read the balance
    // in that case alone: prompting someone to go check a balance that did
    // not move is exactly the confusion `deducts_balance` exists to prevent.
    // (FCM data values are strings, hence the "1".)
    if (notification.data['type'] == 'leave_excuse_recorded' &&
        notification.data['deducts_balance']?.toString() == '1') {
      ref.invalidate(leaveBalanceProvider);
    }

    // The mirror case, moving the balance the other way: the employee came back
    // before their leave was over, so the days they did not take were handed
    // back. `days_returned` is already 0 for a non-deducting type, so it — not
    // a second `deducts_balance` check — is what says whether anything moved,
    // and the same "don't send them to look at a balance that didn't change"
    // rule applies. (FCM data values are strings.)
    if (notification.data['type'] == 'leave_returned_to_work' &&
        (int.tryParse(notification.data['days_returned']?.toString() ?? '') ?? 0) > 0) {
      ref.invalidate(leaveBalanceProvider);
    }

    // Navigate based on the payload. A leave_request_id always wins so leave
    // notifications open the relevant request regardless of `type`.
    final leaveId = notification.leaveRequestId;
    if (leaveId != null) {
      if (mounted) context.push('/attendance/leave/requests/$leaveId');
      return;
    }

    // Likewise, a document_id always wins regardless of `type` — document
    // notifications can arrive as `general` (chip "وارد") yet still carry the
    // id needed to open the document.
    final docId = notification.documentId;
    if (docId != null) {
      if (mounted) {
        context.push('/documents/$docId');
      }
    }
  }

  // ── Date grouping ───────────────────────────────────────────────

  /// Groups notifications into labelled buckets: اليوم / أمس / date string.
  Map<String, List<AppNotification>> _groupByDate(
    List<AppNotification> items,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final Map<String, List<AppNotification>> groups = {};

    for (final n in items) {
      final date = DateTime(n.createdAt.year, n.createdAt.month, n.createdAt.day);
      String label;
      if (date == today) {
        label = 'اليوم';
      } else if (date == yesterday) {
        label = 'أمس';
      } else {
        label = '${arabicShortDate(n.createdAt)} ${n.createdAt.year}';
      }
      groups.putIfAbsent(label, () => []).add(n);
    }

    return groups;
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  PRIVATE WIDGETS
// ═══════════════════════════════════════════════════════════════════════

/// One notification: a tinted type icon, title and body, the time and an
/// unread dot on the far side.
class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = notification.isUnread;
    // A broadcast may arrive in the list as `general` carrying only a
    // broadcast_id — treat it as a broadcast for the icon regardless.
    final type = notification.isBroadcast
        ? NotificationType.broadcast
        : notification.type;
    final (IconData icon, SunaaTint tint) = _visual(type);
    final t = notification.createdAt;
    final time =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    return Semantics(
      label: unread ? 'غير مقروء' : null,
      child: Material(
        color: unread ? SunaaInk.unreadBg : AppColors.surface,
        child: InkWell(
          key: Key('notification-${notification.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 37,
                  decoration: BoxDecoration(
                    color: tint.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 19, color: tint.foreground),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        notification.title,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.55,
                          fontWeight:
                              unread ? FontWeight.w700 : FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                      if (notification.body.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            notification.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.65,
                              color: AppColors.text2,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        time,
                        textDirection: TextDirection.ltr,
                        style: sunaaLatin(size: 11),
                      ),
                    ),
                    if (unread)
                      Container(
                        key: const Key('notification-unread-dot'),
                        margin: const EdgeInsets.only(top: 8),
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: SunaaInk.unreadDot,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static (IconData, SunaaTint) _visual(NotificationType type) =>
      switch (type) {
        NotificationType.approval => (Icons.check_rounded, SunaaTint.sage),
        NotificationType.rejection => (Icons.close_rounded, SunaaTint.rose),
        NotificationType.document => (
            Icons.description_outlined,
            SunaaTint.sky
          ),
        NotificationType.leave => (Icons.event_outlined, SunaaTint.wheat),
        NotificationType.attendanceCheckoutReminder => (
            Icons.logout_rounded,
            SunaaTint.wheat
          ),
        NotificationType.attendanceRejected => (
            Icons.location_off_outlined,
            SunaaTint.rose
          ),
        NotificationType.attendanceJustification => (
            Icons.chat_outlined,
            SunaaTint.lav
          ),
        NotificationType.broadcast => (
            Icons.campaign_outlined,
            SunaaTint.wheat
          ),
        NotificationType.general => (
            Icons.description_outlined,
            SunaaTint.sky
          ),
      };
}
