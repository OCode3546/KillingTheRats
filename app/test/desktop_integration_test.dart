import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/app/desktop_integration.dart';
import 'package:killingtherats/app/providers.dart';
import 'package:killingtherats/features/protection/protection_controller.dart';
import 'package:killingtherats/features/scan/scan_controller.dart';
import 'package:killingtherats/features/settings/settings_controller.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/fake_scanner_service.dart';
import 'package:killingtherats/services/tray_service.dart';

import 'helpers.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

void main() {
  late TestDeps deps;
  late ProviderContainer c;
  late FakeTrayService tray;
  late DesktopIntegration desktop;
  var quit = 0;

  Future<void> boot({FakeScannerService? scanner, AppSettings? settings}) async {
    deps = TestDeps(scanner: scanner, settings: settings);
    c = makeContainer(deps);
    tray = FakeTrayService();
    quit = 0;
    desktop = DesktopIntegration(c, tray: tray, onQuit: () async => quit++);
    await desktop.start(timers: false);
    await c.read(signatureInfoProvider.future);
    await c.read(protectionControllerProvider.notifier).resync();
    await settle();
  }

  tearDown(() => desktop.dispose());

  test('tray shows protected, then paused after "Pause protection"', () async {
    await boot();
    expect(tray.state!.status, TrayStatus.protected);
    expect(tray.state!.paused, isFalse);

    tray.controller.add(TrayCommand.togglePause);
    await settle();
    expect(c.read(protectionControllerProvider).phase, ProtectionPhase.paused);
    expect(tray.state!.status, TrayStatus.paused);
    expect(tray.state!.paused, isTrue);
    expect(tray.state!.tooltip, contains('paused'));
  });

  test('tray Quick Scan starts a scan in the background; finished scans notify when the window is hidden', () async {
    await boot(
      scanner: FakeScannerService(fileCount: 3, threats: {1: 'X'}, info: freshSignatures()),
    );
    await deps.window.hide();
    tray.controller.add(TrayCommand.quickScan);
    await settle();
    for (var i = 0; i < 100 && c.read(scanControllerProvider).isScanning; i++) {
      await settle();
    }
    expect(deps.scanner.lastRequest!.type, ScanType.quick);
    expect(deps.notifications.shown.last.$1, 'Quick scan: 1 threat found');
    expect(tray.state!.status, TrayStatus.danger);
  });

  test('no "finished" notification while the user is looking at a clean scan', () async {
    await boot(scanner: FakeScannerService(fileCount: 2, info: freshSignatures()));
    await c.read(scanControllerProvider.notifier).start(c.read(scanTargetsProvider).request(ScanType.quick));
    for (var i = 0; i < 100 && c.read(scanControllerProvider).isScanning; i++) {
      await settle();
    }
    expect(deps.notifications.shown, isEmpty);
  });

  test('closing the window hides it to the tray, or quits when that is off', () async {
    await boot();
    expect(await desktop.onCloseRequested(), isFalse);
    expect(deps.window.visible, isFalse);
    expect(quit, 0);

    tray.controller.add(TrayCommand.open);
    await settle();
    expect(deps.window.visible, isTrue);

    await c.read(settingsProvider.notifier).update((s) => s.copyWith(closeToTray: false));
    expect(await desktop.onCloseRequested(), isTrue);
    expect(quit, 1);
  });

  test('tray Quit quits', () async {
    await boot();
    tray.controller.add(TrayCommand.quit);
    await settle();
    expect(quit, 1);
  });

  test('start at login follows the setting', () async {
    await boot(settings: const AppSettings(onboardingDone: true, startAtLogin: true));
    expect(deps.login.enabled, isTrue);
    await c.read(settingsProvider.notifier).update((s) => s.copyWith(startAtLogin: false));
    expect(deps.login.enabled, isFalse);
  });
}
