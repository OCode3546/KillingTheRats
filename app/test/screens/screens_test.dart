import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/fake_scanner_service.dart';
import 'package:killingtherats/services/signature_updater.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  group('Dashboard', () {
    testWidgets('shows "You\'re protected" with signature info and Quick Scan', (tester) async {
      await pumpApp(tester);
      expect(find.text("You're protected"), findsOneWidget);
      expect(find.text('Version 28197'), findsOneWidget);
      expect(find.text('Updated 3 hours ago'), findsOneWidget);
      expect(find.text('3,628,221 signatures'), findsOneWidget);
      expect(find.text('Never'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Quick Scan'), findsOneWidget);
    });

    testWidgets('shows signatures out of date', (tester) async {
      final old = SignatureInfo(
        version: '1',
        date: fixedNow.subtract(const Duration(days: 10)),
        signatureCount: 1,
        engineVersion: 'x',
      );
      await pumpApp(tester, scanner: FakeScannerService(info: old));
      expect(find.text('Signatures out of date'), findsWidgets);
    });

    testWidgets('signatures missing offers Download now, and the manual command after a failure', (tester) async {
      final deps = TestDeps(
        scanner: FakeScannerService(
          initError: const ScannerException(ScannerErrorKind.signaturesMissing, 'Virus signatures are missing.'),
        ),
        updater: FakeUpdater(outcome: const UpdateOutcome.failure('Could not connect to the update server.')),
      );
      await pumpApp(tester, deps: deps);
      expect(find.text('Virus signatures missing'), findsOneWidget);
      expect(find.text('Download virus definitions'), findsOneWidget);
      await tester.tap(find.text('Download now'));
      await settleDb(tester);
      expect(deps.updater.runs, 1);
      expect(find.textContaining('Could not connect to the update server'), findsOneWidget);
      expect(find.textContaining('freshclam --datadir="${p.join('/tmp/ktr-test', 'db')}"'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(deps.notifications.shown.map((n) => n.$1), contains('Signature update failed'));
    });

    testWidgets('Quick Scan runs a scan and lands on clean results', (tester) async {
      final scanner = FakeScannerService(fileCount: 12, info: freshSignatures());
      await pumpApp(tester, scanner: scanner);
      await tester.tap(find.widgetWithText(FilledButton, 'Quick Scan'));
      await tester.pump();
      expect(find.text('Quick scan in progress'), findsOneWidget);
      await pumpUntil(tester, find.text('No threats found'));
      expect(find.text('Your files look clean'), findsOneWidget);
      await settleDb(tester);
      await tester.tap(find.text('Done'));
      await settleDb(tester);
      expect(find.text('just now'), findsOneWidget); // last scan, read back from the database
      expect(find.text('Quick scan · no threats'), findsOneWidget);
      expect(scanner.lastRequest!.type, ScanType.quick);
      expect(scanner.lastRequest!.paths, contains('/Users/test/Downloads'));
    });
  });

  group('Scan screen', () {
    testWidgets('lists Quick, Full and Custom with their folders', (tester) async {
      await pumpApp(tester, initialLocation: '/scan');
      expect(find.text('Quick scan'), findsOneWidget);
      expect(find.text('Full scan'), findsOneWidget);
      expect(find.text('Custom scan'), findsOneWidget);
      expect(find.text('/Users/test/Downloads'), findsOneWidget);
      expect(find.text('/Applications'), findsOneWidget);
      expect(find.text('Drop files or folders here'), findsOneWidget);
      // Custom needs a selection first.
      final custom = tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Start Custom Scan'));
      expect(custom.onPressed, isNull);
    });

    testWidgets('Full scan starts with system exclusions', (tester) async {
      final scanner = FakeScannerService(fileCount: 3, info: freshSignatures());
      await pumpApp(tester, scanner: scanner, initialLocation: '/scan');
      await tester.tap(find.widgetWithText(OutlinedButton, 'Start Full Scan'));
      await pumpUntil(tester, find.text('No threats found'));
      expect(scanner.lastRequest!.paths, ['/']);
      expect(scanner.lastRequest!.exclusions, contains('/System'));
    });

    testWidgets('buttons are disabled while signatures are missing', (tester) async {
      await pumpApp(
        tester,
        initialLocation: '/scan',
        scanner: FakeScannerService(initError: const ScannerException(ScannerErrorKind.signaturesMissing, 'x')),
      );
      expect(find.textContaining('Virus signatures are missing'), findsOneWidget);
      final quick = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Start Quick Scan'));
      expect(quick.onPressed, isNull);
    });
  });

  group('Progress screen', () {
    testWidgets('shows live counters, threats so far, and cancel works', (tester) async {
      final scanner = FakeScannerService(
        fileCount: 100000,
        step: const Duration(milliseconds: 1),
        threats: {3: 'Win.Test.EICAR_HDB-1'},
        info: freshSignatures(),
      );
      await pumpApp(tester, scanner: scanner, initialLocation: '/scan');
      await tester.tap(find.widgetWithText(FilledButton, 'Start Quick Scan'));
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 5));
      }
      expect(find.text('Quick scan in progress'), findsOneWidget);
      expect(find.text('Files scanned'), findsOneWidget);
      expect(find.text('Elapsed'), findsOneWidget);
      expect(find.textContaining('1 threat found so far'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      await tester.tap(find.text('Cancel scan'));
      await tester.pump();
      await pumpUntil(tester, find.text('Scan cancelled · 1 threat'));
      expect(find.textContaining('stopped before it finished'), findsOneWidget);
    });

    testWidgets('with no scan shows an empty state', (tester) async {
      await pumpApp(tester, initialLocation: '/scan/progress');
      expect(find.text('No scan running'), findsOneWidget);
    });
  });

  group('Results screen', () {
    Future<void> runScanWithThreats(WidgetTester tester, FakeVaultService q) async {
      final scanner = FakeScannerService(
        fileCount: 6,
        threats: {1: 'Win.Test.EICAR_HDB-1', 4: 'Doc.Dropper.Agent'},
        errors: {2: 'Permission denied'},
        info: freshSignatures(),
      );
      await pumpApp(tester, scanner: scanner, vault: q, initialLocation: '/scan');
      await tester.tap(find.widgetWithText(FilledButton, 'Start Quick Scan'));
      await pumpUntil(tester, find.text('2 threats found'));
    }

    testWidgets('lists threats with names, folders and the unreadable-files card', (tester) async {
      await runScanWithThreats(tester, FakeVaultService());
      expect(find.text('file_1.bin'), findsOneWidget);
      expect(find.text('Win.Test.EICAR_HDB-1'), findsOneWidget);
      expect(find.text('Doc.Dropper.Agent'), findsOneWidget);
      expect(find.text('1 file couldn’t be read'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Quarantine'), findsWidgets);
    });

    testWidgets('per-item quarantine marks the row', (tester) async {
      final q = FakeVaultService();
      await runScanWithThreats(tester, q);
      await tester.tap(find.widgetWithText(FilledButton, 'Quarantine').at(1)); // first row
      await settleDb(tester);
      await tester.pumpAndSettle();
      expect(find.text('Quarantined'), findsOneWidget);
      expect(q.quarantined, hasLength(1));
    });

    testWidgets('select all + Delete asks for confirmation and deletes', (tester) async {
      final q = FakeVaultService();
      await runScanWithThreats(tester, q);
      await tester.tap(find.text('Select all'));
      await tester.pump();
      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete 2 files?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await settleDb(tester);
      await tester.pumpAndSettle();
      expect(find.text('Deleted'), findsNWidgets(2));
      expect(q.deleted, hasLength(2));
    });

    testWidgets('a failed action shows the error on the row', (tester) async {
      final q = FakeVaultService()..failing.add('/Users/test/Downloads/file_1.bin');
      await runScanWithThreats(tester, q);
      await tester.tap(find.widgetWithText(FilledButton, 'Quarantine').at(1));
      await settleDb(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Couldn’t complete the action'), findsOneWidget);
    });

    testWidgets('ignore via the row menu', (tester) async {
      await runScanWithThreats(tester, FakeVaultService());
      await tester.tap(find.byTooltip('More actions').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ignore').last);
      await settleDb(tester);
      await tester.pumpAndSettle();
      expect(find.text('Ignored'), findsOneWidget);
    });

    testWidgets('dashboard then asks for attention', (tester) async {
      await runScanWithThreats(tester, FakeVaultService());
      await tester.tap(find.text('Dashboard'));
      await tester.pumpAndSettle();
      expect(find.text('Threats need attention'), findsOneWidget);
      expect(find.text('Review threats'), findsOneWidget);
    });
  });

  group('Empty screens', () {
    testWidgets('Quarantine, History and Settings render', (tester) async {
      // Protection off: it would otherwise add a session row to History.
      final deps = TestDeps(settings: const AppSettings(onboardingDone: true, protectionEnabled: false));
      await pumpApp(tester, deps: deps, initialLocation: '/quarantine');
      await settleDb(tester);
      expect(find.text('Quarantine is empty'), findsOneWidget);
      await tester.tap(find.text('History'));
      await settleDb(tester);
      expect(find.text('No scans yet'), findsOneWidget);
      await tester.tap(find.text('Settings'));
      await settleDb(tester);
      expect(find.text('Theme'), findsOneWidget);
      expect(find.text('/tmp/ktr-test'), findsOneWidget);
    });
  });
}
