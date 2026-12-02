import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hs_core_ffi/hs_core_ffi.dart' show HsCore;
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import 'app/app.dart';
import 'app/format.dart';
import 'app/desktop_integration.dart';
import 'app/providers.dart';
import 'data/database.dart';
import 'data/history_repository.dart';
import 'data/settings_repository.dart';
import 'features/detection/detection_controller.dart';
import 'features/protection/protection_controller.dart';
import 'features/scan/scan_guard.dart';
import 'features/settings/maintenance_section.dart';
import 'features/settings/settings_controller.dart';
import 'services/agent/agent_login.dart';
import 'services/agent/agent_services.dart';
import 'services/agent/agent_supervisor.dart';
import 'services/app_paths.dart';
import 'services/app_update_service.dart';
import 'services/desktop_services.dart';
import 'services/detection_layers.dart';
import 'services/diagnostics.dart';
import 'services/fake_scanner_service.dart';
import 'services/native_display_service.dart';
import 'services/ffi_scanner_service.dart';
import 'services/protection_service.dart';
import 'services/scanner_service.dart';
import 'services/signature_updater.dart';
import 'services/single_instance.dart';
import 'services/startup_service.dart';
import 'services/tray_service.dart';

/// `flutter run --dart-define=KTR_FAKE_SCANNER=true` runs the UI without the
/// native core (scripted scans with two fake threats).
const _useFake = bool.fromEnvironment('KTR_FAKE_SCANNER');

/// `--dart-define=KTR_IN_PROCESS=true` runs the engine inside the app (the
/// pre-Phase 8 FFI path) instead of in hs-agent. Also used automatically
/// when the hs-agent binary can't be found.
const _inProcess = bool.fromEnvironment('KTR_IN_PROCESS');

/// `--hidden` (used by start at login) starts in the tray without a window.
Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final hidden = args.contains('--hidden');

  final paths = AppPaths.forPlatform();
  await paths.ensureCreated();
  CrashLog(paths.logs).install();

  final instance = await SingleInstance.acquire(paths.root, args: args);
  if (instance == null) exit(0); // the running copy was asked to show itself

  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(title: 'KillingTheRats', size: Size(1180, 780), minimumSize: Size(920, 620), center: true),
    () async {
      if (!hidden) {
        await windowManager.show();
        await windowManager.focus();
      }
    },
  );
  await windowManager.setPreventClose(true);

  final db = AppDatabase.open(p.join(paths.root, 'killingtherats.sqlite'));
  final settings = await SettingsRepository(db).load();
  await HistoryRepository(db).closeInterruptedScans(DateTime.now());

  final ScannerService scanner;
  final VaultService vault;
  final ProtectionService protection;
  final SignatureUpdater updater;
  final DetectionLayersService layers;
  final StartupService startup;
  final Future<String> Function(String path) hasher;
  AgentSupervisor? supervisor;
  AgentLoginService agentLogin = NoopAgentLoginService();
  final agentPath = _useFake || _inProcess ? null : AgentSupervisor.locate();
  if (_useFake) {
    scanner = FakeScannerService(
      fileCount: 400,
      step: const Duration(milliseconds: 15),
      threats: const {37: 'Win.Test.EICAR_HDB-1', 211: 'Doc.Dropper.Agent-1234'},
      errors: const {120: 'Permission denied'},
    );
    vault = FakeVaultService();
    protection = FakeProtectionService();
    updater = const UnavailableUpdater();
    layers = FakeDetectionLayers();
    startup = FakeStartupService();
    hasher = (_) async => '275a021bbfb6489e54d471899f7db9d1663fc695ec2fe2a2c4538aabf651fd0f';
  } else if (agentPath != null) {
    // Phase 8: engine, watcher and vault live in hs-agent.
    final s = supervisor = AgentSupervisor(dataDir: paths.root, dbDir: paths.signatures, executable: agentPath)
      ..start();
    scanner = AgentScannerService(s);
    vault = AgentVaultService(s);
    protection = AgentProtectionService(s);
    layers = AgentDetectionLayers(s);
    updater = FreshclamUpdater(paths);
    startup = NativeStartupService(paths);
    hasher = HsCore.sha256File;
    if (Platform.isMacOS) agentLogin = MacAgentLoginService();
    if (Platform.isWindows) agentLogin = WindowsAgentLoginService(agentPath);
  } else {
    final ffi = FfiScannerService();
    scanner = ffi;
    vault = FfiVaultService(paths.quarantine);
    protection = FfiProtectionService(ffi);
    updater = FreshclamUpdater(paths);
    layers = FfiDetectionLayers(ffi);
    startup = NativeStartupService(paths);
    hasher = HsCore.sha256File;
  }

  // The tray menu and early notifications come before the first frame, where
  // KtrApp sets the language; start in the one the app will be shown in.
  final systemLanguage = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  formatLanguage = settings.localeCode ?? (systemLanguage == 'nl' ? 'nl' : 'en');

  // Set once the desktop integration exists (the uninstaller quits through it).
  Future<void> Function() quit = () async => exit(0);
  final container = ProviderContainer(
    // Engine failures are shown with a "Try again" button; don't auto-retry.
    retry: (_, _) => null,
    overrides: [
      appPathsProvider.overrideWithValue(paths),
      databaseProvider.overrideWithValue(db),
      initialSettingsProvider.overrideWithValue(settings),
      scannerServiceProvider.overrideWithValue(scanner),
      vaultServiceProvider.overrideWithValue(vault),
      protectionServiceProvider.overrideWithValue(protection),
      signatureUpdaterProvider.overrideWithValue(updater),
      detectionLayersServiceProvider.overrideWithValue(layers),
      startupServiceProvider.overrideWithValue(startup),
      fileHasherProvider.overrideWithValue(hasher),
      notificationServiceProvider.overrideWithValue(NativeNotificationService()),
      loginItemServiceProvider.overrideWithValue(NativeLoginItemService()),
      powerServiceProvider.overrideWithValue(SystemPowerService()),
      appWindowProvider.overrideWithValue(DesktopAppWindow()),
      displayServiceProvider.overrideWithValue(_useFake ? FixedDisplayService() : NativeDisplayService()),
      agentSupervisorProvider.overrideWithValue(supervisor),
      agentLoginServiceProvider.overrideWithValue(agentLogin),
      appUpdateServiceProvider.overrideWithValue(_useFake ? NoopAppUpdateService() : SparkleUpdateService()),
      quitAppProvider.overrideWithValue(() => quit()),
    ],
  );

  late final DesktopIntegration desktop;
  desktop = DesktopIntegration(
    container,
    tray: NativeTrayService(),
    onQuit: () async {
      // With hs-agent, protection keeps running after the UI quits; the
      // agent only exits when protection is off.
      final keepAgent = supervisor != null && container.read(settingsProvider).protectionEnabled;
      if (!keepAgent) await container.read(protectionServiceProvider).stop();
      container.dispose();
      await supervisor?.stop(shutdownAgent: !keepAgent);
      await scanner.dispose();
      await db.close();
      await instance.release();
      await windowManager.setPreventClose(false);
      await windowManager.destroy();
      exit(0);
    },
  );
  quit = desktop.quit;
  windowManager.addListener(_CloseToTray(desktop));
  instance.activations.listen((_) => desktop.showWindow());

  // Start the engine and real-time protection right away, even when hidden.
  unawaited(container.read(signatureInfoProvider.future).then((_) {}, onError: (_) {}));
  container.read(protectionControllerProvider);
  container.read(detectionControllerProvider); // YARA rules + hash lists once the engine is up
  await desktop.start();
  unawaited(container.read(appUpdateServiceProvider).init());

  runApp(UncontrolledProviderScope(container: container, child: const KtrApp()));
}

class _CloseToTray with WindowListener {
  _CloseToTray(this.desktop);
  final DesktopIntegration desktop;

  @override
  void onWindowClose() => unawaited(desktop.onCloseRequested());
}
