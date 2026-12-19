import 'package:flutter/foundation.dart';
import 'package:quick_actions/quick_actions.dart';

import '../../features/auth/domain/user.dart';
import '../../features/requests/presentation/pending_decisions_provider.dart';

/// One app-icon shortcut (long-press on the launcher icon). A shortcut only
/// opens a screen: it never records attendance or submits anything.
class AppShortcut {
  const AppShortcut(this.type, this.label, this.icon, this.route);

  final String type;
  final String label;

  /// Android drawable name (res/drawable).
  final String icon;
  final String route;

  /// Whether [route] belongs to a tab (go) rather than a pushed page (push).
  bool get isTab => route == '/requests';
}

const attendanceShortcut = AppShortcut(
    'attendance', 'تسجيل الحضور', 'ic_shortcut_attendance', '/attendance');
const leaveShortcut = AppShortcut(
    'leave_new', 'طلب إجازة', 'ic_shortcut_leave', '/attendance/leave/new');
const decisionsShortcut = AppShortcut(
    'requests', 'بانتظار قراري', 'ic_shortcut_requests', '/requests');

const _all = [attendanceShortcut, leaveShortcut, decisionsShortcut];

/// The shortcuts [user] gets, by the same gates as the screens they open.
/// None while signed out.
List<AppShortcut> shortcutsFor(User? user) {
  if (user == null) return const [];
  return [
    if (user.attendanceCheck) attendanceShortcut,
    leaveShortcut,
    if (readsDocumentDecisions(user) || readsLeaveDecisions(user))
      decisionsShortcut,
  ];
}

AppShortcut? shortcutOfType(String? type) {
  for (final s in _all) {
    if (s.type == type) return s;
  }
  return null;
}

/// Thin wrapper over the plugin so a platform without it (tests, desktop)
/// is a no-op instead of an error.
class AppShortcuts {
  AppShortcuts([QuickActions? plugin])
      : _plugin = plugin ?? const QuickActions();

  final QuickActions _plugin;

  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> initialize(void Function(AppShortcut) onOpen) async {
    if (!supported) return;
    try {
      await _plugin.initialize((type) {
        final s = shortcutOfType(type);
        if (s != null) onOpen(s);
      });
    } catch (_) {}
  }

  Future<void> show(List<AppShortcut> shortcuts) async {
    if (!supported) return;
    try {
      if (shortcuts.isEmpty) {
        await _plugin.clearShortcutItems();
      } else {
        await _plugin.setShortcutItems([
          for (final s in shortcuts)
            ShortcutItem(type: s.type, localizedTitle: s.label, icon: s.icon),
        ]);
      }
    } catch (_) {}
  }
}
