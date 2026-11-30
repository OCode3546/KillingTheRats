import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/dashboard/dashboard_screen.dart';
import '../features/history/history_detail_screen.dart';
import '../features/history/history_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/protection/protection_screen.dart';
import '../features/quarantine/quarantine_screen.dart';
import '../features/results/results_screen.dart';
import '../features/scan/progress_screen.dart';
import '../features/scan/scan_screen.dart';
import '../features/settings/settings_controller.dart';
import '../features/startup/startup_screen.dart';
import '../features/threat/threat_details_screen.dart';
import '../features/settings/settings_screen.dart';
import 'shell.dart';

abstract final class Routes {
  static const dashboard = '/';
  static const scan = '/scan';
  static const scanProgress = '/scan/progress';
  static const scanResults = '/scan/results';
  static const protection = '/protection';
  static const startup = '/startup';
  static const quarantine = '/quarantine';
  static const history = '/history';
  static const settings = '/settings';
  static const welcome = '/welcome';

  static const threat = '/threat';

  static String historyDetail(int id) => '/history/$id';
}

/// Where the app opens; tests override it.
final initialLocationProvider = Provider<String>((ref) => Routes.dashboard);

/// The app's router, also used by the tray to jump to a screen.
final routerProvider = Provider<GoRouter>((ref) {
  final router = createRouter(
    initialLocation: ref.watch(initialLocationProvider),
    needsOnboarding: () => !ref.read(settingsProvider).onboardingDone,
  );
  ref.onDispose(router.dispose);
  return router;
});

GoRouter createRouter({String initialLocation = Routes.dashboard, bool Function()? needsOnboarding}) {
  NoTransitionPage<void> page(GoRouterState state, Widget child) => NoTransitionPage(key: state.pageKey, child: child);

  return GoRouter(
    initialLocation: initialLocation,
    redirect: (context, state) {
      final onboarding = needsOnboarding?.call() ?? false;
      final atWelcome = state.uri.path == Routes.welcome;
      if (onboarding && !atWelcome) return Routes.welcome;
      if (!onboarding && atWelcome) return Routes.dashboard;
      return null;
    },
    routes: [
      GoRoute(path: Routes.welcome, pageBuilder: (c, s) => page(s, const OnboardingScreen())),
      ShellRoute(
        builder: (context, state, child) => AppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: Routes.dashboard, pageBuilder: (c, s) => page(s, const DashboardScreen())),
          GoRoute(path: Routes.scan, pageBuilder: (c, s) => page(s, const ScanScreen())),
          GoRoute(path: Routes.scanProgress, pageBuilder: (c, s) => page(s, const ProgressScreen())),
          GoRoute(path: Routes.scanResults, pageBuilder: (c, s) => page(s, const ResultsScreen())),
          GoRoute(path: Routes.protection, pageBuilder: (c, s) => page(s, const ProtectionScreen())),
          GoRoute(path: Routes.startup, pageBuilder: (c, s) => page(s, const StartupScreen())),
          GoRoute(path: Routes.quarantine, pageBuilder: (c, s) => page(s, const QuarantineScreen())),
          GoRoute(path: Routes.history, pageBuilder: (c, s) => page(s, const HistoryScreen())),
          GoRoute(
            path: '/history/:id',
            pageBuilder: (c, s) =>
                page(s, HistoryDetailScreen(scanId: int.tryParse(s.pathParameters['id'] ?? '') ?? -1)),
          ),
          GoRoute(path: Routes.settings, pageBuilder: (c, s) => page(s, const SettingsScreen())),
          GoRoute(
            path: Routes.threat,
            pageBuilder: (c, s) =>
                page(s, ThreatDetailsScreen(args: s.extra is ThreatDetailsArgs ? s.extra! as ThreatDetailsArgs : null)),
          ),
        ],
      ),
    ],
  );
}
