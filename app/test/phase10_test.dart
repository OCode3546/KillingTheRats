// Phase 10: scan pausing (battery, quiet mode), held notifications, the
// scheduler in quiet mode, dashboard statistics, history reports and the
// threat details page.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/data/history_repository.dart';
import 'package:killingtherats/app/routes.dart';
import 'package:killingtherats/features/history/history_providers.dart';
import 'package:killingtherats/features/scan/scan_controller.dart';
import 'package:killingtherats/features/scan/scan_guard.dart';
import 'package:killingtherats/features/scheduler/scan_scheduler.dart';
import 'package:killingtherats/features/settings/settings_controller.dart';
import 'package:killingtherats/features/threat/threat_details_screen.dart';
import 'package:killingtherats/features/threat/threat_info.dart';
import 'package:killingtherats/models/history_models.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/desktop_services.dart';
import 'package:killingtherats/services/fake_scanner_service.dart';
import 'package:killingtherats/services/history_report.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'helpers.dart';

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 400 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  group('pause rules', () {
    const s = AppSettings();
    test('low battery pauses only on battery and at or below 20 %', () {
      expect(
        ScanGuard.pauseReason(s, const PowerState(onBattery: true, percent: 15), quiet: false),
        ScanPauseReason.lowBattery,
      );
      expect(ScanGuard.pauseReason(s, const PowerState(onBattery: true, percent: 21), quiet: false), isNull);
      expect(ScanGuard.pauseReason(s, const PowerState(onBattery: false, percent: 5), quiet: false), isNull);
      expect(ScanGuard.pauseReason(s, const PowerState(onBattery: true), quiet: false), isNull);
    });
    test('on battery pauses when the user asked for it', () {
      final on = s.copyWith(pauseScansOnBattery: true);
      expect(
        ScanGuard.pauseReason(on, const PowerState(onBattery: true, percent: 90), quiet: false),
        ScanPauseReason.battery,
      );
    });
    test('quiet mode pauses scheduled scans only', () {
      expect(
        ScanGuard.pauseReason(s, PowerState.mains, quiet: true, type: ScanType.scheduled),
        ScanPauseReason.quietMode,
      );
      expect(ScanGuard.pauseReason(s, PowerState.mains, quiet: true, type: ScanType.quick), isNull);
    });
    test('pmset output is parsed', () {
      expect(parsePmsetPercent("Now drawing from 'Battery Power'\n -InternalBattery-0 (id=1)\t17%; discharging;"), 17);
      expect(parsePmsetPercent("Now drawing from 'AC Power'"), isNull);
    });
  });

  group('ScanGuard', () {
    test('pauses a running scan on low battery and resumes on "Resume anyway"', () async {
      final deps = TestDeps(scanner: FakeScannerService(fileCount: 50, step: const Duration(milliseconds: 2)));
      deps.power
        ..onBattery = true
        ..percent = 10;
      final c = makeContainer(deps);
      c.listen(scanControllerProvider, (_, _) {});
      c.listen(scanGuardProvider, (_, _) {});
      await c.read(scanControllerProvider.notifier).start(const ScanRequest(type: ScanType.quick, paths: ['/x']));
      await c.read(scanGuardProvider.notifier).check();
      expect(c.read(scanGuardProvider).reason, ScanPauseReason.lowBattery);
      expect(deps.scanner.paused, isTrue);

      await c.read(scanGuardProvider.notifier).resumeAnyway();
      expect(deps.scanner.paused, isFalse);
      await _until(() => !c.read(scanControllerProvider).isScanning);
      expect(c.read(scanControllerProvider).phase, ScanPhase.finished);
      expect(c.read(scanGuardProvider).paused, isFalse);
    });

    test('plugging in resumes the scan', () async {
      final deps = TestDeps(scanner: FakeScannerService(fileCount: 50, step: const Duration(milliseconds: 2)));
      deps.power
        ..onBattery = true
        ..percent = 10;
      final c = makeContainer(deps);
      c.listen(scanControllerProvider, (_, _) {});
      c.listen(scanGuardProvider, (_, _) {});
      await c.read(scanControllerProvider.notifier).start(const ScanRequest(type: ScanType.quick, paths: ['/x']));
      await c.read(scanGuardProvider.notifier).check();
      expect(deps.scanner.paused, isTrue);
      deps.power.onBattery = false;
      await c.read(scanGuardProvider.notifier).check();
      expect(deps.scanner.paused, isFalse);
    });

    test('quiet mode holds notifications and releases them afterwards', () async {
      final deps = TestDeps();
      deps.display.fullscreen = true;
      final c = makeContainer(deps);
      c.listen(scanGuardProvider, (_, _) {});
      await c.read(scanGuardProvider.notifier).check();
      expect(c.read(scanGuardProvider).quiet, isTrue);
      final n = c.read(userNotifierProvider);
      for (var i = 0; i < 5; i++) {
        n.show('Threat $i', 'body');
      }
      expect(deps.notifications.shown, isEmpty);
      deps.display.fullscreen = false;
      await c.read(scanGuardProvider.notifier).check();
      expect(deps.notifications.shown.map((e) => e.$1), ['While you were busy', 'Threat 2', 'Threat 3', 'Threat 4']);
    });

    test('quiet mode off: nothing is held', () async {
      final deps = TestDeps(settings: const AppSettings(onboardingDone: true, quietMode: false));
      deps.display.fullscreen = true;
      final c = makeContainer(deps);
      await c.read(scanGuardProvider.notifier).check();
      c.read(userNotifierProvider).show('Hi', 'there');
      expect(deps.notifications.shown, hasLength(1));
    });

    test('the scheduler waits while a full-screen app runs', () async {
      final deps = TestDeps(
        scanner: FakeScannerService(fileCount: 2, info: freshSignatures()),
        settings: const AppSettings(
          onboardingDone: true,
          schedule: ScanSchedule(frequency: ScheduleFrequency.daily, hour: 13),
        ),
      )..now = DateTime(2026, 11, 30, 12);
      final c = makeContainer(deps);
      c.listen(scanControllerProvider, (_, _) {});
      final s = c.read(scanSchedulerProvider.notifier);
      expect(await s.tick(), isFalse);
      deps.now = DateTime(2026, 11, 30, 14);
      deps.display.fullscreen = true;
      expect(await s.tick(), isFalse);
      expect(deps.scanner.scansStarted, 0);
      deps.display.fullscreen = false;
      expect(await s.tick(), isTrue);
    });

    test('scheduled scans ask for low priority, manual scans do not', () {
      expect(const ScanRequest(type: ScanType.scheduled, paths: []).lowPriority, isTrue);
      expect(const ScanRequest(type: ScanType.full, paths: []).lowPriority, isFalse);
      expect(
        const ScanRequest(type: ScanType.scheduled, paths: []).withSettings(exclusions: ['/a']).lowPriority,
        isTrue,
      );
    });
  });

  group('history data', () {
    Future<List<(ScanRecord, List<DetectionRecord>)>> seed(TestDeps deps) async {
      final repo = HistoryRepository(deps.db);
      final t = DateTime.utc(2026, 11, 20, 10);
      final a = await repo.startScan(const ScanRequest(type: ScanType.quick, paths: ['/Users/me']), t);
      await repo.finishScan(
        a,
        status: ScanRecordStatus.done,
        counters: const ScanCounters(filesScanned: 120, threatsFound: 2),
        at: t.add(const Duration(minutes: 2)),
        dbVersion: '28000',
      );
      await repo.addDetection(
        scanId: a,
        path: '/Users/me/invoice.exe',
        threatName: '=HYPERLINK("http://evil")',
        at: t,
        action: DetectionAction.quarantined,
        sha256: 'ab' * 32,
      );
      await repo.addDetection(
        scanId: a,
        path: '/Users/me/odd, "name".txt',
        threatName: 'YARA.ktr_shell_dropper',
        at: t,
        severity: Severity.suspicious,
        source: DetectionSource.yara,
      );
      final old = await repo.startScan(const ScanRequest(type: ScanType.full, paths: ['/']), DateTime.utc(2026, 10, 1));
      await repo.finishScan(
        old,
        status: ScanRecordStatus.done,
        counters: const ScanCounters(filesScanned: 5000),
        at: DateTime.utc(2026, 10, 1, 1),
      );
      return repo.reportRows();
    }

    test('monthly statistics count this month only', () async {
      final deps = TestDeps()..now = DateTime(2026, 11, 30, 12);
      final c = makeContainer(deps);
      await seed(deps);
      c.listen(monthlyStatsProvider, (_, _) {});
      final stats = await c.read(monthlyStatsProvider.future);
      expect(stats.filesScanned, 120);
      expect(stats.scans, 1);
      expect(stats.threats, 1);
      expect(stats.blocked, 1);
    });

    test('CSV escapes quotes and commas and defuses formulas', () async {
      final deps = TestDeps();
      makeContainer(deps);
      final rows = await seed(deps);
      final csv = HistoryReport.csv(rows);
      final lines = const LineSplitter().convert(csv);
      expect(lines.first, startsWith('scan_id,type,status'));
      expect(lines, hasLength(4)); // header + 2 findings + 1 scan without findings
      // A cell a spreadsheet would run as a formula gets a leading quote.
      expect(csv, contains('"\'=HYPERLINK(""http://evil"")"'));
      expect(csv, contains('"/Users/me/odd, ""name"".txt"'));
      expect(csv, contains(',/Users/me/invoice.exe,'));
    });

    test('PDF report is a real PDF', () async {
      final deps = TestDeps();
      makeContainer(deps);
      final rows = await seed(deps);
      final bytes = await HistoryReport.pdf(rows, generated: DateTime.utc(2026, 11, 30), appVersion: '0.9.0');
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(1500));
    });
  });

  group('threat details', () {
    test('ClamAV names are explained', () {
      final t = ThreatInfo.parse('Win.Trojan.Agent-1234567-0');
      expect(t.platform, 'Windows programs');
      expect(t.category, 'Trojan');
      expect(t.family, 'Agent');
      expect(t.summary, contains('trojan for Windows programs'));
      final eicar = ThreatInfo.parse('Win.Test.EICAR_HDB-1');
      expect(eicar.isTest, isTrue);
      final pua = ThreatInfo.parse('PUA.Win.Adware.Foo-1.UNOFFICIAL');
      expect(pua.pua, isTrue);
      expect(pua.unofficial, isTrue);
      expect(pua.category, 'Adware');
      expect(ThreatInfo.parse('Heuristics.Encrypted.PDF').category, 'Heuristic');
      expect(ThreatInfo.parse('HashList.malwarebazaar').summary, contains('malwarebazaar'));
      expect(ThreatInfo.parse('YARA.ktr_shell_dropper').summary, contains('ktr_shell_dropper'));
    });

    testWidgets('the details page explains, hashes and links out', (tester) async {
      final deps = TestDeps();
      await setDesktopSize(tester);
      await pumpApp(tester, deps: deps);
      await settleDb(tester);
      final ctx = tester.element(find.byType(Scaffold).first);
      GoRouter.of(ctx).push(
        Routes.threat,
        extra: const ThreatDetailsArgs(
          path: '/nonexistent/eicar.com',
          threatName: 'Win.Test.EICAR_HDB-1',
          status: 'Quarantined',
          sha256: '275a021bbfb6489e54d471899f7db9d1663fc695ec2fe2a2c4538aabf651fd0f',
        ),
      );
      await settleDb(tester);
      expect(find.text('What this means'), findsOneWidget);
      expect(find.textContaining('harmless'), findsOneWidget);
      expect(find.text('275a021bbfb6489e54d471899f7db9d1663fc695ec2fe2a2c4538aabf651fd0f'), findsOneWidget);
      expect(find.text('No (moved, quarantined or deleted)'), findsOneWidget);
      expect(find.text('Search online'), findsOneWidget);
      expect(find.text('Look up hash on VirusTotal'), findsOneWidget);
      expect(find.text('Show in Finder'), findsNothing); // the file is gone
    });
  });
}
