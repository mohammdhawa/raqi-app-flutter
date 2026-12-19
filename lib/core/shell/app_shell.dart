import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/attendance/presentation/widgets/attendance_nav_button.dart';
import '../../features/auth/domain/user.dart';
import '../../features/auth/presentation/providers/auth_controller.dart';
import '../../features/requests/presentation/pending_decisions_provider.dart';
import '../../shared/widgets/sunaa_nav_bar.dart';
import '../theme/app_colors.dart';

/// Branch order of the shell, matching the router's StatefulShellRoute.
abstract final class ShellBranch {
  static const today = 0;
  static const requests = 1;
  static const team = 2;
  static const me = 3;
}

/// The paths that are primary destinations — where the navbar shows.
const shellPaths = {'/', '/requests', '/team', '/my-record', '/me'};

/// The third destination: the team board for whoever may view it, the
/// employee's own record for everyone else.
SunaaNavItem teamOrRecordItem(User? user) => user?.canViewTeam == true
    ? const SunaaNavItem(
        key: Key('nav-team'),
        icon: Icons.people_outline_rounded,
        label: 'الفريق',
      )
    : const SunaaNavItem(
        key: Key('nav-my-record'),
        icon: Icons.event_note_outlined,
        label: 'سجلّي',
      );

/// Hosts the four primary destinations under the floating [SunaaNavBar].
///
/// Each destination is its own branch navigator (an indexed stack), so a
/// tab keeps its scroll position and inner navigation when the user moves
/// away and back. Login, pushed details, forms and approval confirmations
/// are root-navigator routes and cover the bar.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  GoRouter? _router;
  bool _wasOnShell = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.maybeOf(context);
    if (router != _router) {
      _router?.routerDelegate.removeListener(_onRouteChanged);
      _router = router;
      _router?.routerDelegate.addListener(_onRouteChanged);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router?.routerDelegate.removeListener(_onRouteChanged);
    super.dispose();
  }

  /// Back on a primary destination after a pushed screen — an approval, a
  /// new request — so the awaiting-decision count is re-read.
  void _onRouteChanged() {
    final router = _router;
    if (router == null) return;
    final config = router.routerDelegate.currentConfiguration;
    if (config.isEmpty) return;
    final onShell = shellPaths.contains(config.last.matchedLocation);
    if (onShell && !_wasOnShell) ref.invalidate(pendingDecisionsProvider);
    _wasOnShell = onShell;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(pendingDecisionsProvider);
    }
  }

  void _select(int index) {
    final shell = widget.navigationShell;
    // Tapping the current tab again returns it to its first screen.
    shell.goBranch(index, initialLocation: index == shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final badge = ref.watch(pendingDecisionsCountProvider);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        extendBody: true,
        body: widget.navigationShell,
        bottomNavigationBar: SunaaNavBar(
          currentIndex: widget.navigationShell.currentIndex,
          onSelected: _select,
          items: [
            const SunaaNavItem(
              key: Key('nav-today'),
              icon: Icons.home_outlined,
              label: 'الرئيسية',
            ),
            SunaaNavItem(
              key: const Key('nav-requests'),
              icon: Icons.file_copy_outlined,
              label: 'الطلبات',
              badgeCount: badge,
            ),
            teamOrRecordItem(user),
            const SunaaNavItem(
              key: Key('nav-me'),
              icon: Icons.person_outline_rounded,
              label: 'أنا',
            ),
          ],
          centre: const AttendanceNavButton(),
        ),
      ),
    );
  }
}
