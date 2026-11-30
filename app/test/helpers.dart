import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/features/scan/scan_guard.dart';
import 'package:killingtherats/features/settings/maintenance_section.dart';
import 'package:killingtherats/services/agent/agent_login.dart';
import 'package:killingtherats/services/app_update_service.dart';
import 'package:killingtherats/app/app.dart';
import 'package:killingtherats/app/providers.dart';
import 'package:killingtherats/app/routes.dart';
import 'package:killingtherats/data/database.dart';
import 'package:killingtherats/features/onboarding/onboarding_screen.dart';
import 'package:killingtherats/features/quarantine/quarantine_screen.dart';
import 'package:killingtherats/features/settings/settings_controller.dart';
import 'package:killingtherats/features/settings/settings_screen.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/app_paths.dart';
import 'package:killingtherats/services/desktop_services.dart';
import 'package:killingtherats/services/detection_layers.dart';
import 'package:killingtherats/services/fake_scanner_service.dart';
import 'package:killingtherats/services/http_fetch.dart';
import 'package:killingtherats/services/protection_service.dart';
import 'package:killingtherats/services/scan_targets.dart';
import 'package:killingtherats/services/signature_updater.dart';
import 'package:killingtherats/services/startup_service.dart';
import 'package:material_ui/material_ui.dart';

final fixedNow = DateTime.utc(2026, 11, 30, 12);

SignatureInfo freshSignatures() => SignatureInfo(
  version: '28197',
  date: fixedNow.subtract(const Duration(hours: 3)),
  signatureCount: 3628221,
  engineVersion: '0.1.0',
);

ScanTargets testTargets() =>
    ScanTargets(environment: const {'HOME': '/Users/test'}, operatingSystem: 'macos', exists: (_) => true);

/// Scripted freshclam.
class FakeUpdater implements SignatureUpdater {
  FakeUpdater({this.outcome = const UpdateOutcome.success(updated: true), this.onRun});
  UpdateOutcome outcome;
  void Function()? onRun;
  int runs = 0;

  @override
  Future<UpdateOutcome> run({void Function(String line)? onOutput}) async {
    runs++;
    onOutput?.call('Downloading daily.cvd [100%]');
    onRun?.call();
    return outcome;
  }
}

/// Scripted HTTP: records every request; answers with [respond].
class FakeHttp {
  final requests = <(Uri, Map<String, String>)>[];
  HttpResult Function(Uri uri) respond = (_) => const HttpResult(503, 'offline in tests');

  Future<HttpResult> call(Uri uri, {Map<String, String> headers = const {}}) async {
    requests.add((uri, Map.of(headers)));
    return respond(uri);
  }
}

/// Everything the app needs, with fakes. One in-memory database per call.
class TestDeps {
  TestDeps({
    FakeScannerService? scanner,
    FakeVaultService? vault,
    FakeProtectionService? protection,
    FakeUpdater? updater,
    AppSettings? settings,
    AppDatabase? db,
  }) : scanner = scanner ?? FakeScannerService(info: freshSignatures()),
       vault = vault ?? FakeVaultService(),
       protection = protection ?? FakeProtectionService(),
       updater = updater ?? FakeUpdater(),
       settings = settings ?? const AppSettings(onboardingDone: true),
       db = db ?? AppDatabase.memory();

  final FakeScannerService scanner;
  final FakeVaultService vault;
  final FakeProtectionService protection;
  final FakeUpdater updater;
  final AppSettings settings;
  final AppDatabase db;
  final notifications = SilentNotificationService();
  final power = FixedPowerService();
  final window = HeadlessAppWindow();
  final login = NoopLoginItemService();
  final layers = FakeDetectionLayers();
  final startup = FakeStartupService();
  final http = FakeHttp();
  final openedFolders = <String>[];
  final updates = NoopAppUpdateService();
  final display = FixedDisplayService();
  final agentLogin = NoopAgentLoginService();

  /// "Save as…" answers with this path (null = cancelled).
  String? saveLocation;

  /// "Open…" returns this text (null = cancelled).
  String? openedText;

  /// Data folder; tests that write files point it at a temp folder.
  AppPaths paths = const AppPaths('/tmp/ktr-test');

  /// Tests can move time: `deps.now = ...`.
  DateTime now = fixedNow;
  String? pickedFolder;
  String? pickedRestoreLocation;
  int fullDiskAccessOpened = 0;

  List<Override> overrides({String initialLocation = Routes.dashboard}) => [
    appPathsProvider.overrideWithValue(paths),
    databaseProvider.overrideWithValue(db),
    initialSettingsProvider.overrideWithValue(settings),
    scannerServiceProvider.overrideWithValue(scanner),
    vaultServiceProvider.overrideWithValue(vault),
    protectionServiceProvider.overrideWithValue(protection),
    signatureUpdaterProvider.overrideWithValue(updater),
    notificationServiceProvider.overrideWithValue(notifications),
    powerServiceProvider.overrideWithValue(power),
    appWindowProvider.overrideWithValue(window),
    loginItemServiceProvider.overrideWithValue(login),
    scanTargetsProvider.overrideWithValue(testTargets()),
    clockProvider.overrideWithValue(() => now),
    folderExistsProvider.overrideWithValue((_) => true),
    initialLocationProvider.overrideWithValue(initialLocation),
    folderPickerProvider.overrideWithValue((_) async => pickedFolder),
    restoreLocationPickerProvider.overrideWithValue((_) async => pickedRestoreLocation),
    isMacOSProvider.overrideWithValue(true),
    openFullDiskAccessProvider.overrideWithValue(() async => fullDiskAccessOpened++),
    detectionLayersServiceProvider.overrideWithValue(layers),
    startupServiceProvider.overrideWithValue(startup),
    httpFetchProvider.overrideWithValue(http.call),
    bundledRulesDirProvider.overrideWithValue('/app/rules/yara'),
    fileHasherProvider.overrideWithValue((_) async => 'ab' * 32),
    openFolderProvider.overrideWithValue((path) async => openedFolders.add(path)),
    saveLocationProvider.overrideWithValue((name, label, ext) async => saveLocation),
    openTextFileProvider.overrideWithValue((label, ext) async => openedText),
    appUpdateServiceProvider.overrideWithValue(updates),
    agentLoginServiceProvider.overrideWithValue(agentLogin),
    displayServiceProvider.overrideWithValue(display),
  ];
}

/// A container for logic tests; closes the database afterwards.
ProviderContainer makeContainer(TestDeps deps) {
  final c = ProviderContainer(retry: (_, _) => null, overrides: deps.overrides());
  addTearDown(() async {
    c.dispose();
    await deps.db.close();
  });
  return c;
}

Future<void> setDesktopSize(WidgetTester tester, [Size size = const Size(1280, 900)]) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<TestDeps> pumpApp(
  WidgetTester tester, {
  TestDeps? deps,
  FakeScannerService? scanner,
  FakeVaultService? vault,
  String initialLocation = Routes.dashboard,
  ThemePreference? theme,
  Size size = const Size(1280, 900),
}) async {
  await setDesktopSize(tester, size);
  final d =
      deps ??
      TestDeps(
        scanner: scanner,
        vault: vault,
        settings: AppSettings(onboardingDone: true, theme: theme ?? ThemePreference.system),
      );
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: d.overrides(initialLocation: initialLocation),
      child: const KtrApp(),
    ),
  );
  addTearDown(() async {
    // Unmount first so drift's stream queries are cancelled, then close.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
    await d.db.close();
  });
  await tester.pump();
  await tester.pump();
  return d;
}

/// Pumps frames until [finder] matches (scans run on zero-delay timers).
Future<void> pumpUntil(WidgetTester tester, Finder finder, {int maxFrames = 500}) async {
  for (var i = 0; i < maxFrames; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(finder, findsWidgets, reason: 'timed out waiting for $finder');
}

/// Lets real async work (in-memory database) finish inside a widget test.
/// Builds the current frame first so new stream queries subscribe, then lets
/// them run (twice: a write can trigger a re-query).
Future<void> settleDb(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 2; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
}
