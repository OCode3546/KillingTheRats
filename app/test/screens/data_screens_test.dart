import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:killingtherats/app/routes.dart';
import 'package:killingtherats/data/history_repository.dart';
import 'package:killingtherats/data/quarantine_repository.dart';
import 'package:killingtherats/data/settings_repository.dart';
import 'package:killingtherats/models/history_models.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/fake_scanner_service.dart';
import 'package:killingtherats/services/protection_service.dart';
import 'package:killingtherats/services/signature_updater.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  group('Quarantine screen', () {
    Future<TestDeps> withItem(WidgetTester tester, {String path = '/Users/test/Downloads/bad.exe'}) async {
      final deps = TestDeps();
      await tester.runAsync(
        () => QuarantineRepository(deps.db).add(
          vaultName: '11111111-2222-4333-8444-555555555555',
          originalPath: path,
          sha256: 'a' * 64,
          threatName: 'Win.Test.EICAR_HDB-1',
          size: 68,
          at: fixedNow.subtract(const Duration(hours: 2)),
        ),
      );
      await pumpApp(tester, deps: deps, initialLocation: Routes.quarantine);
      await settleDb(tester);
      return deps;
    }

    testWidgets('lists items from the database', (tester) async {
      await withItem(tester);
      expect(find.text('bad.exe'), findsOneWidget);
      expect(find.textContaining('Win.Test.EICAR_HDB-1 · 68 B · quarantined 2 hours ago'), findsOneWidget);
      expect(find.text('Restore'), findsOneWidget);
      expect(find.text('Delete permanently'), findsOneWidget);
    });

    testWidgets('restore puts the file back and empties the list', (tester) async {
      final bad = p.join(Directory.systemTemp.path, 'bad.exe'); // the folder exists, so no prompt
      final deps = await withItem(tester, path: bad);
      await tester.tap(find.text('Restore'));
      await settleDb(tester);
      await tester.pumpAndSettle();
      expect(deps.vault.restored.values, [bad]);
      expect(find.text('Quarantine is empty'), findsOneWidget);
    });

    testWidgets('restore asks for another place when the folder is gone', (tester) async {
      final deps = await withItem(tester, path: '/no/such/folder/bad.exe');
      final restored = p.join(Directory.systemTemp.path, 'restored.exe');
      deps.pickedRestoreLocation = restored;
      await tester.tap(find.text('Restore'));
      await settleDb(tester);
      await tester.pump(const Duration(milliseconds: 300)); // dialog animation (a spinner keeps running)
      expect(find.text('Choose where to restore'), findsOneWidget);
      await tester.tap(find.text('Choose…'));
      await tester.pump(const Duration(milliseconds: 300));
      await settleDb(tester);
      expect(deps.vault.restored.values, [restored]);
    });

    testWidgets('delete permanently asks first', (tester) async {
      final deps = await withItem(tester);
      await tester.tap(find.text('Delete permanently'));
      await tester.pumpAndSettle();
      expect(find.text('Delete permanently?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete permanently'));
      await settleDb(tester);
      await tester.pumpAndSettle();
      expect(deps.vault.vaultDeleted, hasLength(1));
      expect(find.text('Quarantine is empty'), findsOneWidget);
    });
  });

  group('History screen', () {
    testWidgets('lists stored scans and opens the details', (tester) async {
      final deps = TestDeps();
      await tester.runAsync(() async {
        final h = HistoryRepository(deps.db);
        final id = await h.startScan(
          const ScanRequest(type: ScanType.full, paths: ['/']),
          fixedNow.subtract(const Duration(hours: 1)),
        );
        await h.addDetection(scanId: id, path: '/Users/test/x.zip', threatName: 'Doc.Dropper', at: fixedNow);
        await h.finishScan(
          id,
          status: ScanRecordStatus.done,
          counters: const ScanCounters(filesScanned: 1234, threatsFound: 1),
          at: fixedNow.subtract(const Duration(minutes: 30)),
          dbVersion: '28000',
        );
      });
      await pumpApp(tester, deps: deps, initialLocation: Routes.history);
      await settleDb(tester);
      expect(find.textContaining('Full scan ·'), findsOneWidget);
      expect(find.text('1,234 files · 1 threat · 30:00 · completed'), findsOneWidget);

      await tester.tap(find.textContaining('Full scan ·'));
      await settleDb(tester);
      expect(find.text('x.zip'), findsOneWidget);
      expect(find.text('No action'), findsOneWidget);
      expect(find.text('28000'), findsOneWidget);
    });

    testWidgets('scans run in the app show up after restart-proof storage', (tester) async {
      final deps = TestDeps(scanner: FakeScannerService(fileCount: 3, info: freshSignatures()));
      await pumpApp(tester, deps: deps, initialLocation: Routes.scan);
      await tester.tap(find.widgetWithText(FilledButton, 'Start Quick Scan'));
      await pumpUntil(tester, find.text('No threats found'));
      await settleDb(tester);
      await tester.tap(find.text('History'));
      await settleDb(tester);
      expect(find.text('3 files · 0 threats · 00:00 · completed'), findsOneWidget);
    });
  });

  group('Settings screen', () {
    testWidgets('exclusions can be added and removed, and are saved', (tester) async {
      final deps = TestDeps()..pickedFolder = '/Users/test/VMs';
      await pumpApp(tester, deps: deps, initialLocation: Routes.settings);
      await tester.tap(find.text('Add folder…'));
      await settleDb(tester);
      expect(find.text('1 folder skipped by every scan.'), findsOneWidget);
      final saved = await tester.runAsync(() => SettingsRepository(deps.db).load());
      expect(saved!.exclusions, ['/Users/test/VMs']);

      await tester.tap(find.byTooltip('Remove /Users/test/VMs'));
      await settleDb(tester);
      expect(find.text('No folders are excluded.'), findsOneWidget);
    });

    testWidgets('schedule, update interval and general switches', (tester) async {
      final deps = TestDeps();
      await pumpApp(tester, deps: deps, initialLocation: Routes.settings);
      await settleDb(tester);
      expect(find.text('Not scheduled'), findsOneWidget);
      await tester.tap(find.text('Weekly'));
      await settleDb(tester);
      expect(find.text('Day'), findsOneWidget);
      expect(find.textContaining('Every Monday at 12:00 · next'), findsOneWidget);
      expect(find.text('Skip when running on battery'), findsOneWidget);

      await tester.ensureVisible(find.text('Every 4 hours'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Every 4 hours'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Every 12 hours').last);
      await settleDb(tester);

      await tester.ensureVisible(find.text('Keep running when the window is closed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep running when the window is closed'));
      await settleDb(tester);

      final saved = await tester.runAsync(() => SettingsRepository(deps.db).load());
      expect(saved!.schedule.frequency, ScheduleFrequency.weekly);
      expect(saved.updateIntervalHours, 12);
      expect(saved.closeToTray, isFalse);
    });

    testWidgets('Check now runs the updater', (tester) async {
      final deps = TestDeps(updater: FakeUpdater(outcome: const UpdateOutcome.success(updated: false)));
      await pumpApp(tester, deps: deps, initialLocation: Routes.settings);
      await settleDb(tester);
      expect(find.text('Never checked'), findsOneWidget);
      await tester.ensureVisible(find.text('Check now'));
      await tester.pump();
      await tester.tap(find.text('Check now'));
      await settleDb(tester);
      expect(deps.updater.runs, 1);
      expect(find.text('Last checked just now'), findsOneWidget);
    });
  });

  group('Protection screen', () {
    testWidgets('shows the watched folders and status; actions are saved', (tester) async {
      final deps = TestDeps()..pickedFolder = '/Users/test/Inbox';
      await pumpApp(tester, deps: deps, initialLocation: Routes.protection);
      await settleDb(tester);
      expect(find.text('Real-time protection'), findsWidgets);
      expect(find.byType(Switch), findsNWidgets(2)); // protection on/off and the ransomware guard

      await tester.tap(find.text('Add folder…'));
      await settleDb(tester);
      await tester.tap(find.text('Quarantine automatically'));
      await settleDb(tester);
      final saved = await tester.runAsync(() => SettingsRepository(deps.db).load());
      expect(saved!.watchedFolders, ['/Users/test/Downloads', '/Users/test/Desktop', '/Users/test/Inbox']);
      expect(saved.protectionAction, ProtectionAction.quarantine);

      await tester.tap(find.byType(Switch).first);
      await settleDb(tester);
      expect(find.textContaining('Off. New files are only checked'), findsOneWidget);
      expect(deps.protection.isRunning, isFalse);
    });

    testWidgets('a real-time detection shows on the Dashboard and can be quarantined', (tester) async {
      final deps = TestDeps();
      await pumpApp(tester, deps: deps);
      await settleDb(tester);
      deps.protection.emit(const ProtectionThreat('/Users/test/Downloads/evil.exe', 'Win.Trojan.Agent', size: 10));
      await settleDb(tester);
      await settleDb(tester);
      expect(find.text('Threats need attention'), findsOneWidget);
      expect(find.text('evil.exe · Win.Trojan.Agent'), findsOneWidget);
      expect(deps.notifications.shown.single.$1, 'Threat found');

      await tester.tap(find.widgetWithText(TextButton, 'Quarantine'));
      await settleDb(tester);
      await settleDb(tester);
      expect(deps.vault.quarantined, ['/Users/test/Downloads/evil.exe']);
      expect(find.text('Quarantined'), findsOneWidget);
      expect(find.text("You're protected"), findsOneWidget);
    });
  });

  group('First run', () {
    testWidgets('welcome → signatures → Full Disk Access → folders → first scan → dashboard', (tester) async {
      var downloaded = false;
      final scanner = _FirstRunScanner(() => downloaded);
      final deps = TestDeps(scanner: scanner, settings: const AppSettings());
      deps.updater.onRun = () => downloaded = true;
      await pumpApp(tester, deps: deps);
      await settleDb(tester);
      expect(find.text('Welcome to KillingTheRats'), findsOneWidget);
      expect(find.text('Dashboard'), findsNothing); // no sidebar yet

      await tester.tap(find.text('Continue'));
      await settleDb(tester);
      await settleDb(tester);
      expect(deps.updater.runs, 1);
      expect(find.textContaining('Virus definitions are ready'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Allow Full Disk Access'), findsOneWidget);
      await tester.tap(find.text('Open System Settings'));
      expect(deps.fullDiskAccessOpened, 1);

      await tester.tap(find.text('Continue'));
      await settleDb(tester);
      expect(find.text('Watch your folders'), findsOneWidget);
      deps.pickedFolder = '/Users/me/Projects';
      await tester.tap(find.text('Add folder…'));
      await settleDb(tester);
      expect(find.text('/Users/me/Projects'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await settleDb(tester);
      expect(find.text('Run your first scan'), findsOneWidget);
      expect(find.text('Step 5 of 5'), findsOneWidget);
      await tester.tap(find.text('Go to the dashboard'));
      await settleDb(tester);
      expect(find.text("You're protected"), findsOneWidget);
      final saved = await tester.runAsync(() => SettingsRepository(deps.db).load());
      expect(saved!.onboardingDone, isTrue);
      expect(saved.watchedFolders, contains('/Users/me/Projects'));
    });

    testWidgets('the last step can start the first Quick Scan', (tester) async {
      final deps = TestDeps(settings: const AppSettings());
      await pumpApp(tester, deps: deps);
      await settleDb(tester);
      for (final _ in [1, 2]) {
        await tester.tap(find.text('Continue'));
        await settleDb(tester);
      }
      // macOS: Full Disk Access, then folders.
      await tester.tap(find.text('Continue'));
      await settleDb(tester);
      await tester.tap(find.text('Continue'));
      await settleDb(tester);
      await tester.tap(find.text('Run Quick Scan'));
      await settleDb(tester);
      expect(deps.scanner.scansStarted, 1);
      expect(deps.scanner.lastRequest!.type, ScanType.quick);
    });

    testWidgets('a failed download can be retried or skipped', (tester) async {
      final deps = TestDeps(
        scanner: _FirstRunScanner(() => false),
        settings: const AppSettings(),
        updater: FakeUpdater(outcome: const UpdateOutcome.failure('No internet connection.')),
      );
      await pumpApp(tester, deps: deps);
      await tester.tap(find.text('Continue'));
      await settleDb(tester);
      await settleDb(tester);
      expect(find.text('No internet connection.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Skip for now'));
      await tester.pumpAndSettle();
      expect(find.text('Allow Full Disk Access'), findsOneWidget);
    });
  });
}

class _FirstRunScanner extends FakeScannerService {
  _FirstRunScanner(this.ready) : super(info: freshSignatures());
  final bool Function() ready;

  @override
  Future<void> init({required String dbDir}) async {
    if (!ready()) throw const ScannerException(ScannerErrorKind.signaturesMissing, 'missing');
  }
}
