import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:killingtherats/app/providers.dart';
import 'package:killingtherats/features/protection/protection_controller.dart';
import 'package:killingtherats/features/settings/settings_controller.dart';
import 'package:killingtherats/models/history_models.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/fake_scanner_service.dart';
import 'package:killingtherats/services/protection_service.dart';
import 'package:killingtherats/services/scanner_service.dart';

import 'helpers.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

void main() {
  Future<ProviderContainer> start(TestDeps deps) async {
    final c = makeContainer(deps);
    c.listen(protectionControllerProvider, (_, _) {});
    await c.read(signatureInfoProvider.future).catchError((_) => freshSignatures());
    await c.read(protectionControllerProvider.notifier).resync();
    await settle();
    return c;
  }

  test('starts on the default folders once the engine is ready', () async {
    final deps = TestDeps();
    final c = await start(deps);
    expect(c.read(protectionControllerProvider).phase, ProtectionPhase.on);
    expect(deps.protection.config!.folders, ['/Users/test/Downloads', '/Users/test/Desktop']);
    expect(deps.protection.config!.quarantineDir, isNull); // notify only by default
    final sessions = await c.read(historyRepositoryProvider).scans();
    expect(sessions.single.type, ScanType.realtime);
  });

  test('waits while signatures are missing', () async {
    final deps = TestDeps(
      scanner: FakeScannerService(initError: const ScannerException(ScannerErrorKind.signaturesMissing, 'x')),
    );
    final c = await start(deps);
    expect(c.read(protectionControllerProvider).phase, ProtectionPhase.waiting);
    expect(deps.protection.isRunning, isFalse);
  });

  test('follows settings: off, folders, auto-quarantine, exclusions', () async {
    final deps = TestDeps();
    final c = await start(deps);
    final settings = c.read(settingsProvider.notifier);

    await settings.update((s) => s.copyWith(protectionEnabled: false));
    await settle();
    expect(c.read(protectionControllerProvider).phase, ProtectionPhase.off);
    expect(deps.protection.isRunning, isFalse);

    await settings.update(
      (s) => s.copyWith(
        protectionEnabled: true,
        watchedFolders: ['/data/in'],
        protectionAction: ProtectionAction.quarantine,
        exclusions: ['/data/in/big'],
        maxFileSizeMb: 50,
      ),
    );
    await settle();
    final cfg = deps.protection.config!;
    expect(cfg.folders, ['/data/in']);
    expect(cfg.quarantineDir, p.join('/tmp/ktr-test', 'quarantine'));
    expect(cfg.exclusions, ['/data/in/big']);
    expect(cfg.maxFileSize, 50 * 1024 * 1024);
  });

  test('pause and resume from the tray', () async {
    final deps = TestDeps();
    final c = await start(deps);
    final ctrl = c.read(protectionControllerProvider.notifier);
    ctrl.togglePause();
    await settle();
    expect(c.read(protectionControllerProvider).phase, ProtectionPhase.paused);
    expect(deps.protection.isRunning, isFalse);
    ctrl.togglePause();
    await settle();
    expect(c.read(protectionControllerProvider).phase, ProtectionPhase.on);
  });

  test('a start failure is shown as an error', () async {
    final deps = TestDeps(
      protection: FakeProtectionService()..startError = const ScannerException(ScannerErrorKind.other, 'not supported'),
    );
    final c = await start(deps);
    final s = c.read(protectionControllerProvider);
    expect(s.phase, ProtectionPhase.error);
    expect(s.message, contains('not supported'));
  });

  test('threats are recorded and notified; auto-quarantined ones go into the index', () async {
    final deps = TestDeps();
    final c = await start(deps);
    deps.protection.emit(const ProtectionScanned('/Users/test/Downloads/ok.pdf', 100));
    deps.protection.emit(const ProtectionThreat('/Users/test/Downloads/bad.exe', 'Win.Trojan', size: 68));
    deps.protection.emit(
      const ProtectionThreat(
        '/Users/test/Downloads/worse.exe',
        'Win.Worm',
        size: 70,
        vaultEntry: VaultEntry(name: '11111111-2222-4333-8444-555555555555', sha256: 'abc'),
      ),
    );
    await settle();

    final s = c.read(protectionControllerProvider);
    expect(s.counters.filesScanned, 3);
    expect(s.counters.threatsFound, 2);
    final recent = await c.read(historyRepositoryProvider).watchRecentRealtimeDetections().first;
    expect(
      {for (final d in recent) d.threatName: d.action},
      {'Win.Trojan': DetectionAction.none, 'Win.Worm': DetectionAction.quarantined},
    );
    final items = await c.read(quarantineRepositoryProvider).active();
    expect(items.single.originalPath, '/Users/test/Downloads/worse.exe');
    expect(items.single.size, 70);
    expect(deps.notifications.shown.map((n) => n.$1), ['Threat found', 'Threat quarantined']);

    // The user quarantines the other one from the Dashboard.
    final pending = recent.firstWhere((d) => d.action == DetectionAction.none);
    await c.read(protectionControllerProvider.notifier).quarantine(pending);
    expect(deps.vault.quarantined, ['/Users/test/Downloads/bad.exe']);
    final after = await c.read(historyRepositoryProvider).watchRecentRealtimeDetections().first;
    expect(after.every((d) => d.action == DetectionAction.quarantined), isTrue);
  });
}
