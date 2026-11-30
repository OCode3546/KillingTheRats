import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/features/scan/scan_controller.dart';
import 'package:killingtherats/features/scheduler/scan_scheduler.dart';
import 'package:killingtherats/features/settings/settings_controller.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/fake_scanner_service.dart';

import 'helpers.dart';

void main() {
  group('nextScheduledRun', () {
    const daily = ScanSchedule(frequency: ScheduleFrequency.daily, hour: 12, minute: 30);
    const weekly = ScanSchedule(frequency: ScheduleFrequency.weekly, weekday: DateTime.friday, hour: 9, minute: 0);

    test('daily: later today, or tomorrow once the time has passed', () {
      expect(nextScheduledRun(daily, DateTime(2026, 11, 30, 8)), DateTime(2026, 11, 30, 12, 30));
      expect(nextScheduledRun(daily, DateTime(2026, 11, 30, 12, 30)), DateTime(2026, 12, 1, 12, 30));
      expect(nextScheduledRun(daily, DateTime(2026, 12, 31, 13)), DateTime(2027, 1, 1, 12, 30));
    });

    test('weekly: the next matching weekday', () {
      // 30 Nov 2026 is a Monday.
      expect(nextScheduledRun(weekly, DateTime(2026, 11, 30, 10)), DateTime(2026, 12, 4, 9));
      expect(nextScheduledRun(weekly, DateTime(2026, 12, 4, 8, 59)), DateTime(2026, 12, 4, 9));
      expect(nextScheduledRun(weekly, DateTime(2026, 12, 4, 9)), DateTime(2026, 12, 11, 9));
    });
  });

  group('ScanScheduler', () {
    TestDeps deps0({ScanSchedule schedule = const ScanSchedule(frequency: ScheduleFrequency.daily, hour: 13)}) =>
        TestDeps(
          scanner: FakeScannerService(fileCount: 2, info: freshSignatures()),
          settings: AppSettings(onboardingDone: true, schedule: schedule),
        );

    test('runs once when due, catches up after sleep, and not twice', () async {
      final deps = deps0()..now = DateTime(2026, 11, 30, 12); // local
      final c = makeContainer(deps);
      c.listen(scanControllerProvider, (_, _) {});
      final s = c.read(scanSchedulerProvider.notifier);

      expect(await s.tick(), isFalse); // anchor = 12:00, next = 13:00
      deps.now = DateTime(2026, 11, 30, 18); // the laptop slept through 13:00
      expect(await s.tick(), isTrue);
      for (var i = 0; i < 100 && c.read(scanControllerProvider).isScanning; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(deps.scanner.lastRequest!.type, ScanType.scheduled);
      expect(deps.scanner.lastRequest!.paths, contains('/Users/test/Downloads'));
      expect(await s.tick(), isFalse); // next is tomorrow 13:00
      deps.now = DateTime(2026, 12, 1, 13, 1);
      expect(await s.tick(), isTrue);
      for (var i = 0; i < 100 && c.read(scanControllerProvider).isScanning; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(deps.scanner.scansStarted, 2);
    });

    test('skips on battery when asked to', () async {
      final deps = deps0()..now = DateTime(2026, 11, 30, 12);
      deps.power.onBattery = true;
      final c = makeContainer(deps);
      final s = c.read(scanSchedulerProvider.notifier);
      await s.tick();
      deps.now = DateTime(2026, 11, 30, 13, 5);
      expect(await s.tick(), isFalse);
      expect(c.read(scanSchedulerProvider).lastSkippedOnBattery, isTrue);
      expect(deps.scanner.scansStarted, 0);
    });

    test('changing the schedule starts counting from now', () async {
      final deps = deps0(schedule: const ScanSchedule())..now = DateTime(2026, 11, 30, 12);
      final c = makeContainer(deps);
      final s = c.read(scanSchedulerProvider.notifier);
      await s.tick();
      deps.now = DateTime(2026, 11, 30, 20);
      await c
          .read(settingsProvider.notifier)
          .update((x) => x.copyWith(schedule: const ScanSchedule(frequency: ScheduleFrequency.daily, hour: 13)));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(await s.tick(), isFalse); // 13:00 today already passed before the change
      expect(c.read(scanSchedulerProvider).nextRun(c.read(settingsProvider).schedule), DateTime(2026, 12, 1, 13));
    });
  });
}
