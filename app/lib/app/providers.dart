import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../data/history_repository.dart';
import '../data/quarantine_repository.dart';
import '../data/settings_repository.dart';
import '../models/scan_models.dart';
import '../services/agent/agent_login.dart';
import '../services/agent/agent_supervisor.dart';
import '../services/app_paths.dart';
import '../services/desktop_services.dart';
import '../services/detection_layers.dart';
import '../services/hash_list_updater.dart';
import '../services/http_fetch.dart';
import '../services/protection_service.dart';
import '../services/quarantine_service.dart';
import '../services/scan_targets.dart';
import '../services/scanner_service.dart';
import '../services/signature_updater.dart';
import '../services/startup_service.dart';
import 'version.dart';

/// The app's version (Settings → About, diagnostics).
final appVersionProvider = Provider<String>((ref) => kAppVersion);

/// Overridden in main() and in tests.
final appPathsProvider = Provider<AppPaths>((ref) => AppPaths.forPlatform());

// --- L6 data -------------------------------------------------------------

final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);

final historyRepositoryProvider = Provider<HistoryRepository>((ref) => HistoryRepository(ref.watch(databaseProvider)));

final quarantineRepositoryProvider = Provider<QuarantineRepository>(
  (ref) => QuarantineRepository(ref.watch(databaseProvider)),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(databaseProvider)),
);

// --- L2/L3 services --------------------------------------------------------

final scannerServiceProvider = Provider<ScannerService>(
  (ref) => throw UnimplementedError('scannerServiceProvider must be overridden'),
);

final vaultServiceProvider = Provider<VaultService>(
  (ref) => throw UnimplementedError('vaultServiceProvider must be overridden'),
);

final protectionServiceProvider = Provider<ProtectionService>(
  (ref) => throw UnimplementedError('protectionServiceProvider must be overridden'),
);

final quarantineServiceProvider = Provider<QuarantineService>(
  (ref) => QuarantineService(
    vault: ref.watch(vaultServiceProvider),
    repository: ref.watch(quarantineRepositoryProvider),
    history: ref.watch(historyRepositoryProvider),
    clock: ref.watch(clockProvider),
  ),
);

final signatureUpdaterProvider = Provider<SignatureUpdater>((ref) => const UnavailableUpdater());

// --- Phase 7 detection layers ----------------------------------------------

final detectionLayersServiceProvider = Provider<DetectionLayersService>((ref) => FakeDetectionLayers());

/// HTTP for MalwareBazaar and VirusTotal; tests override it.
final httpFetchProvider = Provider<HttpFetch>((ref) => ioFetch);

final hashListUpdaterProvider = Provider<HashListUpdater>(
  (ref) => HashListUpdater(dir: ref.watch(appPathsProvider).hashLists, fetch: ref.watch(httpFetchProvider)),
);

/// The YARA rules shipped with the app (null if not found).
final bundledRulesDirProvider = Provider<String?>((ref) => locateBundledRules());

/// SHA-256 of a file (lowercase hex); main() uses the C core.
final fileHasherProvider = Provider<Future<String> Function(String path)>(
  (ref) =>
      (path) => throw UnsupportedError('no file hasher configured'),
);

final startupServiceProvider = Provider<StartupService>((ref) => const UnsupportedStartupService());

// --- Phase 8: hs-agent --------------------------------------------------------

/// The supervisor of the separate scanner process; null when the engine runs
/// in-process (FFI fallback, tests, `KTR_FAKE_SCANNER`).
final agentSupervisorProvider = Provider<AgentSupervisor?>((ref) => null);

/// Connection state of hs-agent. Always "ready" without an agent.
final agentStatusProvider = StreamProvider<AgentStatus>((ref) {
  final s = ref.watch(agentSupervisorProvider);
  if (s == null) return Stream.value(const AgentStatus(AgentState.ready));
  return Stream<AgentStatus>.multi((c) {
    c.add(s.status);
    final sub = s.statuses.listen(c.add, onError: c.addError, onDone: c.close);
    c.onCancel = sub.cancel;
  });
});

final agentLoginServiceProvider = Provider<AgentLoginService>((ref) => NoopAgentLoginService());

// --- L7 OS integration (no-op defaults; main() installs the real ones) -----

final notificationServiceProvider = Provider<NotificationService>((ref) => SilentNotificationService());

final loginItemServiceProvider = Provider<LoginItemService>((ref) => NoopLoginItemService());

final powerServiceProvider = Provider<PowerService>((ref) => FixedPowerService());

final appWindowProvider = Provider<AppWindow>((ref) => HeadlessAppWindow());

final scanTargetsProvider = Provider<ScanTargets>((ref) => ScanTargets());

/// Whether a folder exists (real-time protection skips missing ones).
final folderExistsProvider = Provider<bool Function(String path)>(
  (ref) =>
      (p) => Directory(p).existsSync(),
);

/// Injectable clock so tests are deterministic.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Loads the engine once and exposes the signature version and date.
/// `ref.invalidate(signatureInfoProvider)` retries after a failure and
/// refreshes the info after a signature update.
final signatureInfoProvider = FutureProvider<SignatureInfo>((ref) async {
  final scanner = ref.watch(scannerServiceProvider);
  await scanner.init(dbDir: ref.watch(appPathsProvider).signatures);
  return scanner.signatureInfo();
});
