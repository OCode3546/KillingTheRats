import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/app/providers.dart';
import 'package:killingtherats/features/updates/update_controller.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/fake_scanner_service.dart';
import 'package:killingtherats/services/signature_updater.dart';

import 'helpers.dart';

/// A scanner whose signatures appear once the updater "downloads" them.
class _SwitchingScanner extends FakeScannerService {
  _SwitchingScanner() : super(info: freshSignatures());
  bool hasSignatures = false;
  int reloads = 0;

  @override
  Future<void> init({required String dbDir}) async {
    if (!hasSignatures) throw const ScannerException(ScannerErrorKind.signaturesMissing, 'missing');
  }

  @override
  Future<void> reloadSignatures() async => reloads++;
}

void main() {
  ProviderContainer container(TestDeps deps) {
    final c = makeContainer(deps);
    c.listen(updateControllerProvider, (_, _) {});
    return c;
  }

  test('first run: downloads, then starts the engine', () async {
    final scanner = _SwitchingScanner();
    final deps = TestDeps(scanner: scanner);
    deps.updater.onRun = () => scanner.hasSignatures = true;
    final c = container(deps);
    await expectLater(c.read(signatureInfoProvider.future), throwsA(isA<ScannerException>()));

    expect(await c.read(updateControllerProvider.notifier).check(manual: true), isTrue);
    final info = await c.read(signatureInfoProvider.future);
    expect(info.version, '28197');
    expect(scanner.reloads, 0); // started fresh rather than reloaded
    final u = c.read(updateControllerProvider);
    expect(u.lastSuccess, fixedNow);
    expect(u.lastError, isNull);
    expect(deps.notifications.shown.single.$1, 'Virus signatures updated');
  });

  test('an update while the engine runs reloads it in place', () async {
    final scanner = _SwitchingScanner()..hasSignatures = true;
    final deps = TestDeps(scanner: scanner);
    final c = container(deps);
    await c.read(signatureInfoProvider.future);
    await c.read(updateControllerProvider.notifier).check();
    expect(scanner.reloads, 1);
  });

  test('already up to date: no reload, no notification', () async {
    final scanner = _SwitchingScanner()..hasSignatures = true;
    final deps = TestDeps(
      scanner: scanner,
      updater: FakeUpdater(outcome: const UpdateOutcome.success(updated: false)),
    );
    final c = container(deps);
    await c.read(signatureInfoProvider.future);
    expect(await c.read(updateControllerProvider.notifier).check(), isTrue);
    expect(scanner.reloads, 0);
    expect(deps.notifications.shown, isEmpty);
  });

  test('never contacts the mirror more than once an hour', () async {
    final deps = TestDeps(settings: const AppSettings(onboardingDone: true, updateIntervalHours: 4));
    final c = container(deps);
    final u = c.read(updateControllerProvider.notifier);
    await u.checkIfDue();
    expect(deps.updater.runs, 1); // never updated before: due
    deps.now = fixedNow.add(const Duration(minutes: 30));
    await u.checkIfDue();
    await u.check(manual: true);
    expect(deps.updater.runs, 1);
    deps.now = fixedNow.add(const Duration(hours: 3));
    await u.checkIfDue();
    expect(deps.updater.runs, 1); // interval not reached
    deps.now = fixedNow.add(const Duration(hours: 4));
    await u.checkIfDue();
    expect(deps.updater.runs, 2);
  });

  test('failures are recorded, notified, and can be retried shortly after', () async {
    final deps = TestDeps(updater: FakeUpdater(outcome: const UpdateOutcome.failure('mirror down')));
    final c = container(deps);
    final u = c.read(updateControllerProvider.notifier);
    expect(await u.check(manual: true), isFalse);
    expect(c.read(updateControllerProvider).lastError, 'mirror down');
    expect(deps.notifications.shown.single, ('Signature update failed', 'mirror down'));
    expect(u.canCheckNow(fixedNow.add(const Duration(seconds: 5))), isFalse);
    expect(u.canCheckNow(fixedNow.add(const Duration(seconds: 30))), isTrue);
    expect(u.isDue(fixedNow.add(const Duration(minutes: 2))), isFalse); // automatic checks wait an hour
  });

  test('status survives a restart', () async {
    final deps = TestDeps();
    final c1 = ProviderContainer(retry: (_, _) => null, overrides: deps.overrides());
    await c1.read(updateControllerProvider.notifier).check();
    c1.dispose();
    final c2 = container(deps);
    await c2.read(updateControllerProvider.notifier).checkIfDue(); // waits for the stored status
    expect(c2.read(updateControllerProvider).lastSuccess, fixedNow);
    expect(deps.updater.runs, 1);
  });

  test('notifications respect the setting', () async {
    final deps = TestDeps(
      updater: FakeUpdater(outcome: const UpdateOutcome.failure('x')),
      settings: const AppSettings(onboardingDone: true, notifications: false),
    );
    final c = container(deps);
    await c.read(updateControllerProvider.notifier).check();
    expect(deps.notifications.shown, isEmpty);
  });
}
