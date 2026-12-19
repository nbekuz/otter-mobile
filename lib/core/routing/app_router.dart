import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../billing/billing_logger.dart';
import '../billing/rustore_config.dart';
import '../providers/providers.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/profile_fill_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/onboarding/landing_screen.dart';
import '../../features/shell/app_shell.dart';
import '../../features/tasks/new_task_screen.dart';
import '../../features/tasks/tasks_screen.dart';
import '../../features/calendar/calendar_screen.dart';
import '../../features/matrix/matrix_screen.dart';
import '../../features/pomodoro/pomodoro_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/faq/faq_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/notifications/notification_detail_screen.dart';
import '../../features/legal/legal_screen.dart';
import '../../features/legal/static_legal_screen.dart';
import '../../features/widget/widget_screen.dart';
import '../../features/widget/widget_settings_screen.dart';

/// Root navigator for modals that must survive tab / route transitions.
final appRootNavigatorKey = GlobalKey<NavigatorState>();

class _RouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

void _scheduleBillingReturnSync(Ref ref) {
  Future.microtask(() async {
    try {
      await ref
          .read(premiumStateProvider.notifier)
          .syncAfterBillingReturn();
    } catch (e, st) {
      BillingLogger.error('billing return sync failed', e, st);
    }
  });
}

void _scheduleWebPremiumReturnSync(Ref ref) {
  Future.microtask(() async {
    try {
      await ref
          .read(premiumStateProvider.notifier)
          .syncAfterWebPremiumReturn();
    } catch (e, st) {
      BillingLogger.error('web premium return sync failed', e, st);
    }
  });
}

String _widgetAppLocation(Ref ref, Uri uri, String raw) {
  final auth = ref.read(authStateProvider);
  if (!auth.isAuthenticated && !auth.isBootstrapping) return '/login';

  final parsed = uri.scheme == 'otter'
      ? uri
      : (Uri.tryParse(raw) ?? uri);
  final action = parsed.queryParameters['action'] ?? uri.queryParameters['action'] ?? '';
  switch (action) {
    case 'settings':
      return '/app/widget-settings';
    case 'add':
      final date = parsed.queryParameters['date'] ?? '';
      if (date.length == 10) {
        return '/app/new-task?dueDate=$date&returnTo=${Uri.encodeComponent('/app/widget')}';
      }
      return '/app/new-task?returnTo=${Uri.encodeComponent('/app/widget')}';
    case 'open':
      final id = parsed.queryParameters['id'] ?? '';
      if (id.isNotEmpty) {
        return '/app/new-task?taskId=${Uri.encodeComponent(id)}&returnTo=${Uri.encodeComponent('/app/widget')}';
      }
      return '/app/widget';
    case 'refresh':
      return '/app/widget';
    default:
      return '/app/widget';
  }
}

bool _isWidgetDeepLink(Uri uri, String raw) {
  if (uri.scheme == 'otter' &&
      (uri.host == 'widget' || uri.path.contains('widget'))) {
    return true;
  }
  final value = raw.toLowerCase();
  return value.contains('otter://widget') || value.startsWith('/widget');
}

bool _isWebPremiumReturn(Uri uri, String raw) {
  final s = raw.toLowerCase();
  if (uri.scheme == 'otter' &&
      (uri.host == 'premium' || uri.path.contains('premium'))) {
    return true;
  }
  return s.contains('otter://premium') || s.contains('premium/return');
}

String _safeLocationAfterBilling(Ref ref) {
  final auth = ref.read(authStateProvider);
  if (auth.isAuthenticated) return '/app';
  return '/login';
}

GoRouter createAppRouter(Ref ref, Listenable refreshListenable) {
  return GoRouter(
    navigatorKey: appRootNavigatorKey,
    initialLocation: '/',
    refreshListenable: refreshListenable,
    onException: (context, state, router) {
      final raw = state.uri.toString();
      if (_isWebPremiumReturn(state.uri, raw)) {
        BillingLogger.info('Web premium return (onException): $raw');
        _scheduleWebPremiumReturnSync(ref);
        router.go(_safeLocationAfterBilling(ref));
        return;
      }
      if (RuStoreConfig.isBillingReturnUri(state.uri) ||
          RuStoreConfig.isBillingReturnLocation(raw)) {
        BillingLogger.info('RuStore billing deep link (onException): $raw');
        _scheduleBillingReturnSync(ref);
        router.go(_safeLocationAfterBilling(ref));
        return;
      }
      if (_isWidgetDeepLink(state.uri, raw)) {
        router.go(_widgetAppLocation(ref, state.uri, raw));
        return;
      }
      BillingLogger.info('Unhandled route exception: $raw');
      router.go(_safeLocationAfterBilling(ref));
    },
    redirect: (context, state) {
      // PayLib / SBP / SberPay return — never treat as an app route.
      final raw = state.uri.toString();
      if (_isWebPremiumReturn(state.uri, raw)) {
        BillingLogger.info('Web premium return (redirect): $raw');
        _scheduleWebPremiumReturnSync(ref);
        return _safeLocationAfterBilling(ref);
      }
      if (RuStoreConfig.isBillingReturnUri(state.uri) ||
          RuStoreConfig.isBillingReturnLocation(raw) ||
          RuStoreConfig.isBillingReturnLocation(state.matchedLocation)) {
        BillingLogger.info('RuStore billing deep link (redirect): $raw');
        _scheduleBillingReturnSync(ref);
        return _safeLocationAfterBilling(ref);
      }
      if (_isWidgetDeepLink(state.uri, raw)) {
        return _widgetAppLocation(ref, state.uri, raw);
      }

      final auth = ref.read(authStateProvider);
      final loc = state.matchedLocation;
      final isAuthRoute =
          loc == '/' ||
          loc == '/login' ||
          loc == '/register' ||
          loc.startsWith('/profile-fill');

      final isPublicLegal = loc.startsWith('/legal/');

      if (auth.isBootstrapping) return null;

      if (!auth.isAuthenticated) {
        if (loc.startsWith('/app')) return '/login';
        if (isPublicLegal) return null;
        return null;
      }

      if (auth.requiresProfileFill && loc != '/profile-fill') {
        return '/profile-fill';
      }

      if (auth.isAuthenticated && isAuthRoute && loc != '/profile-fill') {
        return '/app';
      }

      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const LandingScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/profile-fill',
        builder: (_, _) => const ProfileFillScreen(),
      ),
      GoRoute(
        path: '/legal/:slug',
        builder: (context, state) =>
            StaticLegalScreen(slug: state.pathParameters['slug']!),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/app',
            builder: (_, _) => const TasksScreen(),
            routes: [
              GoRoute(
                path: 'new-task',
                builder: (context, state) => NewTaskScreen(
                  key: ValueKey(state.uri.toString()),
                  taskId: state.uri.queryParameters['taskId'],
                  initialDueDate: state.uri.queryParameters['dueDate'],
                  initialDueTime: state.uri.queryParameters['dueTime'],
                  initialDurationStart:
                      state.uri.queryParameters['durationStart'],
                  initialDurationEnd: state.uri.queryParameters['durationEnd'],
                  initialMatrixBlock: state.uri.queryParameters['matrixBlock'],
                  initialPriority: state.uri.queryParameters['priority'],
                  returnTo: state.uri.queryParameters['returnTo'],
                ),
              ),
              GoRoute(
                path: 'calendar',
                builder: (_, _) => const CalendarScreen(),
              ),
              GoRoute(
                path: 'widget',
                builder: (_, _) => const WidgetScreen(),
              ),
              GoRoute(
                path: 'widget-settings',
                builder: (_, _) => const WidgetSettingsScreen(),
              ),
              GoRoute(path: 'matrix', builder: (_, _) => const MatrixScreen()),
              GoRoute(
                path: 'pomodoro',
                builder: (_, _) => const PomodoroScreen(),
              ),
              GoRoute(
                path: 'settings',
                builder: (context, state) {
                  final openContact =
                      state.uri.queryParameters['openContact'] == '1';
                  final openPremium =
                      state.uri.queryParameters['openPremium'] == '1';
                  return SettingsScreen(
                    openContact: openContact,
                    openPremium: openPremium,
                  );
                },
              ),
              GoRoute(path: 'faq', builder: (_, _) => const FaqScreen()),
              GoRoute(
                path: 'notifications',
                builder: (_, _) => const NotificationsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) {
                      final id =
                          int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
                      return NotificationDetailScreen(notificationId: id);
                    },
                  ),
                ],
              ),
              GoRoute(path: 'legal', builder: (_, _) => const LegalScreen()),
              GoRoute(
                path: 'profile',
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  final router = createAppRouter(ref, refresh);

  ref.listen<AuthState>(authStateProvider, (previous, next) {
    // Only refresh routes when auth identity changes — not on isLoading,
    // which would remount login/register and dismiss the keyboard.
    if (previous?.isAuthenticated != next.isAuthenticated ||
        previous?.requiresProfileFill != next.requiresProfileFill ||
        previous?.isBootstrapping != next.isBootstrapping) {
      refresh.refresh();
    }
  });
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });

  return router;
});
