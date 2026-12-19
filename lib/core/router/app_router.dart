import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/about/about_screen.dart';
import '../../features/app_update/domain/app_release.dart';
import '../../features/app_update/presentation/app_update_providers.dart';
import '../../features/app_update/presentation/update_required_screen.dart';
import '../../features/attendance/presentation/screens/attendance_history_screen.dart';
import '../../features/attendance/presentation/screens/attendance_screen.dart';
import '../../features/me/me_screen.dart';
import '../../features/requests/presentation/requests_screen.dart';
import '../../features/today/today_screen.dart';
import '../shell/app_shell.dart';
import '../theme/app_colors.dart';
import '../../shared/widgets/sunaa_page.dart';
import '../../shared/widgets/sunaa_ui.dart';
import '../../features/attendance/presentation/screens/justification_form_screen.dart';
import '../../features/attendance/presentation/screens/my_justifications_screen.dart';
import '../../features/attendance/presentation/screens/leave_request_detail_screen.dart';
import '../../features/attendance/presentation/screens/leave_request_form_screen.dart';
import '../../features/attendance/presentation/screens/leave_screen.dart';
import '../../features/devices/presentation/devices_screen.dart';
import '../../features/auth/presentation/providers/auth_controller.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/documents/presentation/screens/create_document_screen.dart';
import '../../features/documents/presentation/screens/document_details_screen.dart';
import '../../features/documents/presentation/screens/documents_home_screen.dart';
import '../../features/my_team/presentation/screens/my_team_screen.dart';
import '../../features/notifications/domain/notification_model.dart';
import '../../features/notifications/presentation/screens/broadcast_notification_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/team/presentation/team_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// App router. Uses a small [Listenable] adapter so go_router rebuilds when
/// the auth state changes (login / logout / forced-logout via 401).
final routerProvider = Provider<GoRouter>((ref) {
  final notifier = _AuthRouterNotifier(ref);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: notifier,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final onSplash = state.matchedLocation == '/splash';
      final loggingIn = state.matchedLocation == '/login';

      // While on splash, let SplashScreen handle its own navigation.
      if (onSplash) return null;

      // A build below the server's minimum goes nowhere but the update screen,
      // logged in or not. The check fails open (see appUpdateStatusProvider),
      // so this only ever fires on an explicit answer from the server.
      final updateRequired =
          ref.read(appUpdateStatusProvider).valueOrNull is AppUpdateRequired;
      final onUpdateScreen = state.matchedLocation == '/update-required';
      if (updateRequired) return onUpdateScreen ? null : '/update-required';
      if (onUpdateScreen) return '/splash';

      // Wait for the bootstrap to finish before redirecting anywhere.
      if (authState is AuthInitial) return '/splash';

      final isAuthenticated = authState is AuthAuthenticated;
      if (!isAuthenticated && !loggingIn) return '/login';
      if (isAuthenticated && loggingIn) return '/';

      // A missing/unknown role is a no-capabilities state, never an implicit
      // manager. Keep document routes out of reach until `/me` returns a known
      // document-workflow role; the backend remains the final authorization.
      final onDocumentRoute = state.matchedLocation.startsWith('/documents');
      if (authState is AuthAuthenticated &&
          onDocumentRoute &&
          !authState.user.canUseDocumentWorkflow) {
        return '/';
      }

      // Same fail-closed reading for the team board: the server refuses the
      // data anyway, but a user without the capability shouldn't land on a
      // screen that can only show an error. Their third tab is سجلّي.
      if (authState is AuthAuthenticated &&
          state.matchedLocation == '/team' &&
          !authState.user.canViewTeam) {
        return '/my-record';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, __) => const SplashScreen(),
      ),
      GoRoute(
        path: '/update-required',
        builder: (_, __) => const UpdateRequiredScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => AppShell(navigationShell: shell),
        branches: [
          // اليوم. Every screen reached from the app is a child of `/` on
          // the root navigator: it covers the navbar, and a deep link still
          // builds the home underneath so back has somewhere to go.
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, __) => const TodayScreen(),
                routes: [
                  GoRoute(
                    parentNavigatorKey: _rootNavigatorKey,
                    path: 'documents/new',
                    builder: (_, __) => const CreateDocumentScreen(),
                  ),
                  GoRoute(
                    parentNavigatorKey: _rootNavigatorKey,
                    path: 'documents/:id',
                    builder: (context, state) {
                      final id = int.tryParse(state.pathParameters['id'] ?? '');
                      if (id == null) {
                        return const NotFoundScreen();
                      }
                      return DocumentDetailsScreen(documentId: id);
                    },
                  ),
                  // The full inbox / outbox, reached from the Requests tab.
                  GoRoute(
                    parentNavigatorKey: _rootNavigatorKey,
                    path: 'documents',
                    builder: (_, __) => const DocumentsHomeScreen(),
                  ),
                  GoRoute(
                    parentNavigatorKey: _rootNavigatorKey,
                    path: 'notifications',
                    builder: (_, __) => const NotificationsScreen(),
                    routes: [
                      GoRoute(
                        parentNavigatorKey: _rootNavigatorKey,
                        path: 'broadcast/:id',
                        builder: (context, state) {
                          final id = state.pathParameters['id'] ?? '';
                          if (id.isEmpty) return const NotFoundScreen();
                          // When opened from the in-app list, the notification comes
                          // through as `extra` so its content renders immediately.
                          final extra = state.extra;
                          return BroadcastNotificationScreen(
                            broadcastId: id,
                            initial: extra is AppNotification ? extra : null,
                          );
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    parentNavigatorKey: _rootNavigatorKey,
                    path: 'about',
                    builder: (_, __) => const AboutScreen(),
                  ),
                  // Open to everyone signed in: the server lists only the caller's
                  // own direct reports, and an empty team for anyone else.
                  GoRoute(
                    parentNavigatorKey: _rootNavigatorKey,
                    path: 'my-team',
                    builder: (_, __) => const MyTeamScreen(),
                  ),
                  GoRoute(
                    parentNavigatorKey: _rootNavigatorKey,
                    path: 'devices',
                    builder: (_, __) => const DevicesScreen(),
                  ),
                  GoRoute(
                    parentNavigatorKey: _rootNavigatorKey,
                    path: 'attendance',
                    builder: (_, __) => const AttendanceScreen(),
                    routes: [
                      GoRoute(
                        parentNavigatorKey: _rootNavigatorKey,
                        path: 'history',
                        // `?date=YYYY-MM-DD` opens the listing on a single day — how
                        // an `attendance_rejected` notification for an earlier date
                        // lands on the day it is about. A malformed value is ignored
                        // rather than failing the route: the unfiltered history is
                        // still the right screen.
                        builder: (context, state) {
                          final raw = state.uri.queryParameters['date'];
                          final parsed =
                              raw == null ? null : DateTime.tryParse(raw);
                          return AttendanceHistoryScreen(
                            initialDate: parsed == null
                                ? null
                                : DateTime(
                                    parsed.year, parsed.month, parsed.day),
                          );
                        },
                      ),
                      // «إرسال تبرير» for a refused attempt, and «تبريراتي».
                      GoRoute(
                        parentNavigatorKey: _rootNavigatorKey,
                        path: 'justify/:attemptId',
                        builder: (context, state) {
                          final id = int.tryParse(
                              state.pathParameters['attemptId'] ?? '');
                          if (id == null) return const NotFoundScreen();
                          return JustificationFormScreen(attemptId: id);
                        },
                      ),
                      GoRoute(
                        parentNavigatorKey: _rootNavigatorKey,
                        path: 'justifications',
                        builder: (_, __) => const MyJustificationsScreen(),
                      ),
                      GoRoute(
                        parentNavigatorKey: _rootNavigatorKey,
                        path: 'leave',
                        builder: (context, state) {
                          // Optional `{ 'tab': 1 }` extra selects the approvals tab.
                          final extra = state.extra;
                          final tab = extra is Map && extra['tab'] is int
                              ? extra['tab'] as int
                              : 0;
                          return LeaveScreen(initialTab: tab);
                        },
                        routes: [
                          GoRoute(
                            parentNavigatorKey: _rootNavigatorKey,
                            path: 'new',
                            builder: (_, __) => const LeaveRequestFormScreen(),
                          ),
                          GoRoute(
                            parentNavigatorKey: _rootNavigatorKey,
                            path: 'requests/:id',
                            builder: (context, state) {
                              final id = int.tryParse(
                                  state.pathParameters['id'] ?? '');
                              if (id == null) return const NotFoundScreen();
                              return LeaveRequestDetailScreen(
                                  leaveRequestId: id);
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          // الطلبات
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/requests',
                builder: (_, __) => const RequestsScreen(),
              ),
            ],
          ),
          // الفريق for team viewers, سجلّي for everyone else (the redirect
          // above sends a user without the team capability to /my-record).
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/team',
                builder: (_, state) => TeamScreen(
                  focus: TeamFocus.fromQuery(state.uri.queryParameters),
                ),
              ),
              GoRoute(
                path: '/my-record',
                builder: (_, __) => const AttendanceHistoryScreen(asTab: true),
              ),
            ],
          ),
          // أنا
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/me',
                builder: (_, __) => const MeScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (_, __) => const NotFoundScreen(),
  );
});

class _AuthRouterNotifier extends ChangeNotifier {
  _AuthRouterNotifier(Ref ref) {
    _sub = ref.listen<AuthState>(authControllerProvider, (_, __) {
      notifyListeners();
    });
    // Re-run the redirect when the update check lands or is re-checked, so a
    // raised minimum blocks the app and an installed update releases it.
    _updateSub = ref.listen<AsyncValue<AppUpdateStatus>>(
      appUpdateStatusProvider,
      (_, __) => notifyListeners(),
    );
  }

  late final ProviderSubscription<AuthState> _sub;
  late final ProviderSubscription<AsyncValue<AppUpdateStatus>> _updateSub;

  @override
  void dispose() {
    _sub.close();
    _updateSub.close();
    super.dispose();
  }
}

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 19),
            children: [
              const SunaaBrandBar(),
              const SizedBox(height: 56),
              const SunaaCentreState(
                icon: Icons.search_rounded,
                title: 'الصفحة غير موجودة',
                message: 'يمكنك العودة إلى الرئيسية ومتابعة عملك.',
                tint: SunaaTint.wheat,
              ),
              const SizedBox(height: 18),
              SunaaButton(
                key: const Key('not-found-home'),
                label: 'العودة للرئيسية',
                icon: Icons.home_outlined,
                onPressed: () => GoRouter.of(context).go('/'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
