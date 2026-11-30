import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/app/providers.dart';
import 'package:killingtherats/features/dashboard/dashboard_status.dart';
import 'package:killingtherats/features/scan/scan_controller.dart';
import 'package:killingtherats/models/history_models.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/fake_scanner_service.dart';

import 'helpers.dart' hide makeContainer;
import 'helpers.dart' as h;

ProviderContainer makeContainer({FakeScannerService? scanner, FakeVaultService? quarantine, AppSettings? settings}) {
  final deps = TestDeps(scanner: scanner, vault: quarantine, settings: settings);
  final c = h.makeContainer(deps);
  // Keep the controller alive between reads.
  c.listen(scanControllerProvider, (_, _) {});
  return c;
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

Future<void> waitFor(ProviderContainer c, bool Function(ScanState s) test) async {
  for (var i = 0; i < 1000; i++) {
    if (test(c.read(scanControllerProvider))) return;
    await Future<void>.delayed(Duration.zero);
  }
  fail('condition not reached: ${c.read(scanControllerProvider).phase}');
}

const request = ScanRequest(type: ScanType.custom, paths: ['/scan/here']);

void main() {
  test('starts idle', () {
    final c = makeContainer();
    expect(c.read(scanControllerProvider).phase, ScanPhase.idle);
  });

  test('idle → scanning → finished, collecting threats and errors', () async {
    final scanner = FakeScannerService(
      fileCount: 10,
      threats: {2: 'Win.Test.EICAR_HDB-1', 7: 'Doc.Malware'},
      errors: {5: 'Permission denied'},
      info: freshSignatures(),
    );
    final c = makeContainer(scanner: scanner);
    final ctrl = c.read(scanControllerProvider.notifier);

    final started = ctrl.start(request);
    expect(c.read(scanControllerProvider).phase, ScanPhase.scanning);
    await started;
    await waitFor(c, (s) => !s.isScanning);

    final s = c.read(scanControllerProvider);
    expect(s.phase, ScanPhase.finished);
    expect(s.detections.map((d) => d.threatName), ['Win.Test.EICAR_HDB-1', 'Doc.Malware']);
    expect(s.counters.filesScanned, 9);
    expect(s.counters.errors, 1);
    expect(s.permissionDenied, 1);
    expect(s.problems.single.message, 'Permission denied');
    expect(s.finishedAt, fixedNow);
    expect(scanner.lastRequest!.paths, request.paths);
  });

  test('a second start while scanning is ignored', () async {
    final scanner = FakeScannerService(fileCount: 50, info: freshSignatures());
    final c = makeContainer(scanner: scanner);
    final ctrl = c.read(scanControllerProvider.notifier);
    await ctrl.start(request);
    expect(await ctrl.start(request), isFalse);
    await waitFor(c, (s) => !s.isScanning);
    expect(scanner.scansStarted, 1);
  });

  test('cancel → cancelled', () async {
    final c = makeContainer(scanner: FakeScannerService(fileCount: 10000, info: freshSignatures()));
    final ctrl = c.read(scanControllerProvider.notifier);
    await ctrl.start(request);
    await waitFor(c, (s) => s.counters.filesScanned > 3);
    await ctrl.cancel();
    expect(c.read(scanControllerProvider).cancelRequested, isTrue);
    await waitFor(c, (s) => !s.isScanning);
    final s = c.read(scanControllerProvider);
    expect(s.phase, ScanPhase.cancelled);
    expect(s.counters.filesScanned, lessThan(10000));
  });

  test('engine failure → failed with the message', () async {
    final c = makeContainer(
      scanner: FakeScannerService(
        initError: const ScannerException(ScannerErrorKind.signaturesMissing, 'Virus signatures are missing'),
      ),
    );
    await c.read(scanControllerProvider.notifier).start(request);
    final s = c.read(scanControllerProvider);
    expect(s.phase, ScanPhase.failed);
    expect(s.failure, contains('signatures are missing'));
  });

  test('a request with no existing paths fails immediately', () async {
    final c = makeContainer();
    await c.read(scanControllerProvider.notifier).start(const ScanRequest(type: ScanType.quick, paths: []));
    expect(c.read(scanControllerProvider).phase, ScanPhase.failed);
  });

  test('quarantine, delete and ignore update detections; failures are kept per row', () async {
    final quarantine = FakeVaultService();
    final scanner = FakeScannerService(
      fileCount: 5,
      threats: {0: 'A', 1: 'B', 2: 'C', 3: 'D'},
      info: freshSignatures(),
    );
    final c = makeContainer(scanner: scanner, quarantine: quarantine);
    final ctrl = c.read(scanControllerProvider.notifier);
    await ctrl.start(request);
    await waitFor(c, (s) => !s.isScanning);

    final paths = c.read(scanControllerProvider).detections.map((d) => d.path).toList();
    quarantine.failing.add(paths[3]);

    await ctrl.quarantine([paths[0]]);
    await ctrl.delete([paths[1]]);
    await ctrl.ignore([paths[2]]);
    await ctrl.quarantine([paths[3]]);

    final d = c.read(scanControllerProvider).detections;
    expect(d[0].status, DetectionStatus.quarantined);
    expect(d[0].vaultName, isNotNull);
    expect(d[1].status, DetectionStatus.deleted);
    expect(d[2].status, DetectionStatus.ignored);
    expect(d[3].status, DetectionStatus.pending);
    expect(d[3].error, contains('Permission denied'));
    expect(quarantine.quarantined, [paths[0]]);
    expect(quarantine.deleted, [paths[1]]);
    expect(c.read(scanControllerProvider).pendingThreats, 1);
  });

  test('scans and detections are saved to history, with the actions taken', () async {
    final scanner = FakeScannerService(fileCount: 4, threats: {1: 'A', 2: 'B'}, info: freshSignatures());
    final c = makeContainer(scanner: scanner);
    final ctrl = c.read(scanControllerProvider.notifier);
    await ctrl.start(request);
    await waitFor(c, (s) => !s.isScanning);
    await settle();

    final paths = c.read(scanControllerProvider).detections.map((d) => d.path).toList();
    await ctrl.quarantine([paths[0]]);
    await ctrl.ignore([paths[1]]);
    await settle();

    final history = c.read(historyRepositoryProvider);
    final scans = await history.scans();
    expect(scans, hasLength(1));
    expect(scans.single.type, ScanType.custom);
    expect(scans.single.status, ScanRecordStatus.done);
    expect(scans.single.counters.threatsFound, 2);
    expect(scans.single.dbVersion, '28197');
    expect(scans.single.targets, ['/scan/here']);
    final detections = await history.watchDetections(scans.single.id).first;
    expect(detections.map((d) => d.action), [DetectionAction.quarantined, DetectionAction.ignored]);
    expect(detections.first.sha256, isNotNull);

    final items = await c.read(quarantineRepositoryProvider).active();
    expect(items.single.originalPath, paths[0]);
    expect(items.single.threatName, 'A');
    expect(items.single.detectionId, detections.first.id);
  });

  test('settings exclusions and size limit are added to every scan', () async {
    final scanner = FakeScannerService(fileCount: 1, info: freshSignatures());
    final c = makeContainer(
      scanner: scanner,
      settings: const AppSettings(onboardingDone: true, exclusions: ['/skip/me'], maxFileSizeMb: 25),
    );
    await c.read(scanControllerProvider.notifier).start(request);
    await waitFor(c, (s) => !s.isScanning);
    expect(scanner.lastRequest!.exclusions, ['/skip/me']);
    expect(scanner.lastRequest!.maxFileSize, 25 * 1024 * 1024);
  });

  group('dashboard status', () {
    test('protected when signatures are fresh and nothing is pending', () async {
      final c = makeContainer();
      await c.read(signatureInfoProvider.future);
      expect(c.read(dashboardStatusProvider).kind, DashboardStatusKind.protected);
    });

    test('out of date when signatures are older than a week', () async {
      final old = SignatureInfo(
        version: '1',
        date: fixedNow.subtract(const Duration(days: 9)),
        signatureCount: 10,
        engineVersion: 'x',
      );
      final c = makeContainer(scanner: FakeScannerService(info: old));
      await c.read(signatureInfoProvider.future);
      expect(c.read(dashboardStatusProvider).kind, DashboardStatusKind.outOfDate);
    });

    test('threats when the last scan left detections pending', () async {
      final c = makeContainer(
        scanner: FakeScannerService(fileCount: 3, threats: {1: 'X'}, info: freshSignatures()),
      );
      await c.read(scanControllerProvider.notifier).start(request);
      await waitFor(c, (s) => !s.isScanning);
      final st = c.read(dashboardStatusProvider);
      expect(st.kind, DashboardStatusKind.threats);
      expect(st.pendingThreats, 1);
    });

    test('signatures missing when the engine reports it', () async {
      final c = makeContainer(
        scanner: FakeScannerService(initError: const ScannerException(ScannerErrorKind.signaturesMissing, 'missing')),
      );
      await expectLater(c.read(signatureInfoProvider.future), throwsA(isA<ScannerException>()));
      expect(c.read(dashboardStatusProvider).kind, DashboardStatusKind.signaturesMissing);
    });
  });
}
