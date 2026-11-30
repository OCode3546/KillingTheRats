import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/app/providers.dart';
import 'package:killingtherats/app/routes.dart';
import 'package:killingtherats/data/settings_repository.dart';
import 'package:killingtherats/features/detection/detection_controller.dart';
import 'package:killingtherats/features/protection/protection_controller.dart';
import 'package:killingtherats/features/scan/scan_controller.dart';
import 'package:killingtherats/features/settings/settings_controller.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/app_paths.dart';
import 'package:killingtherats/services/detection_layers.dart';
import 'package:killingtherats/services/fake_scanner_service.dart';
import 'package:killingtherats/services/http_fetch.dart';
import 'package:killingtherats/services/protection_service.dart';
import 'package:killingtherats/services/startup_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'helpers.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

void main() {
  group('DetectionController', () {
    late Directory tmp;
    setUp(() async => tmp = await Directory.systemTemp.createTemp('ktr_detect'));
    tearDown(() => tmp.delete(recursive: true));

    Future<ProviderContainer> start(TestDeps deps) async {
      deps.paths = AppPaths(tmp.path);
      final c = makeContainer(deps);
      c.listen(detectionControllerProvider, (_, _) {});
      await c.read(signatureInfoProvider.future);
      await settle();
      await c.read(detectionControllerProvider.notifier).resync();
      return c;
    }

    test('loads the bundled and user rules once the engine is ready, and follows Settings', () async {
      final deps = TestDeps();
      final c = await start(deps);
      expect(deps.layers.yaraDirs, ['/app/rules/yara', p.join(tmp.path, 'rules', 'user')]);
      expect(c.read(detectionControllerProvider).yaraRules, 8);
      expect(deps.layers.hashFiles, isEmpty);

      await c.read(settingsProvider.notifier).update((s) => s.copyWith(yaraEnabled: false, hashListEnabled: false));
      await settle();
      await c.read(detectionControllerProvider.notifier).resync();
      expect(deps.layers.yaraDirs, isEmpty);
      expect(c.read(detectionControllerProvider).yaraRules, 0);
    });

    test('reports rule files that did not compile', () async {
      final deps = TestDeps();
      deps.layers.nextYara = const YaraStatus(rules: 3, badFiles: 1, error: 'mine.yar(2): syntax error');
      final c = await start(deps);
      final s = c.read(detectionControllerProvider);
      expect(s.yaraBadFiles, 1);
      expect(s.yaraError, contains('mine.yar'));
    });

    test('no MalwareBazaar download without an Auth-Key', () async {
      final deps = TestDeps();
      await start(deps);
      expect(deps.http.requests, isEmpty);
    });

    test('downloads the MalwareBazaar list when due, loads it, and waits an hour after a failure', () async {
      final deps = TestDeps(settings: const AppSettings(onboardingDone: true, abuseChAuthKey: 'k'));
      final c = await start(deps);
      // First run: due immediately, but the fake network is down.
      expect(deps.http.requests.map((r) => r.$1.host), ['mb-api.abuse.ch']);
      expect(c.read(detectionControllerProvider).hashError, contains('503'));

      await c.read(detectionControllerProvider.notifier).maybeUpdateHashList();
      expect(deps.http.requests, hasLength(1), reason: 'at most once an hour');

      deps.now = deps.now.add(const Duration(hours: 1));
      deps.http.respond = (_) => HttpResult(200, '${'1' * 64}\n${'2' * 64}\n');
      await c.read(detectionControllerProvider.notifier).maybeUpdateHashList();
      final s = c.read(detectionControllerProvider);
      expect(s.hashError, isNull);
      expect(s.hashLastSuccess, deps.now);
      expect(deps.layers.hashFiles, [p.join(tmp.path, 'hashlists', 'malwarebazaar.txt')]);
      expect(s.hashCount, 1000);

      final stored = await c.read(settingsRepositoryProvider).readState('hash_list');
      expect(stored['lastSuccess'], deps.now.millisecondsSinceEpoch);
    });

    test('a YARA self-test scans the marker file', () async {
      final deps = TestDeps(scanner: FakeScannerService(fileCount: 1, threats: {0: 'YARA.KTR.TestMarker'}));
      final c = await start(deps);
      expect(await c.read(detectionControllerProvider.notifier).selfTest(), 'YARA.KTR.TestMarker');
      expect(deps.scanner.lastRequest!.paths.single, endsWith('ktr-yara-selftest.txt'));
    });

    test('VirusTotal client only exists when enabled with a key', () async {
      final deps = TestDeps();
      final c = await start(deps);
      expect(c.read(virusTotalClientProvider), isNull);
      await c.read(settingsProvider.notifier).update((s) => s.copyWith(virusTotalEnabled: true));
      expect(c.read(virusTotalClientProvider), isNull);
      await c.read(settingsProvider.notifier).update((s) => s.copyWith(virusTotalApiKey: ' key '));
      expect(c.read(virusTotalClientProvider)!.apiKey, 'key');
    });
  });

  test('scan results keep the detection source and severity in history', () async {
    final deps = TestDeps(
      scanner: FakeScannerService(
        fileCount: 4,
        threats: {1: 'Win.Test.EICAR_HDB-1'},
        suspicious: {2: 'YARA.KTR_Suspicious_Shell_Dropper'},
        info: freshSignatures(),
      ),
    );
    final c = makeContainer(deps);
    c.listen(scanControllerProvider, (_, _) {});
    await c.read(scanControllerProvider.notifier).start(const ScanRequest(type: ScanType.custom, paths: ['/x']));
    for (var i = 0; i < 50 && c.read(scanControllerProvider).isScanning; i++) {
      await settle();
    }
    await settle();
    final s = c.read(scanControllerProvider);
    expect(s.detections.map((d) => d.severity), [Severity.threat, Severity.suspicious]);
    expect(s.detections.last.source, DetectionSource.yara);

    final history = c.read(historyRepositoryProvider);
    final scan = (await history.scans()).single;
    final rows = await history.watchDetections(scan.id).first;
    expect(rows.map((r) => (r.source, r.severity)), [('clamav', 'threat'), ('yara', 'suspicious')]);
  });

  test('real-time: a suspicious file is recorded and notified, not called a threat', () async {
    final deps = TestDeps();
    final c = makeContainer(deps);
    c.listen(protectionControllerProvider, (_, _) {});
    await c.read(signatureInfoProvider.future);
    await c.read(protectionControllerProvider.notifier).resync();
    await settle();
    deps.protection.emit(
      const ProtectionThreat(
        '/Users/test/Downloads/run.sh',
        'YARA.KTR_Suspicious_Shell_Dropper',
        size: 200,
        source: DetectionSource.yara,
        severity: Severity.suspicious,
      ),
    );
    await settle();
    expect(deps.notifications.shown.single.$1, 'Suspicious file');
    final recent = await c.read(historyRepositoryProvider).watchRecentRealtimeDetections().first;
    expect((recent.single.source, recent.single.severity), ('yara', 'suspicious'));
  });

  group('Startup Items screen', () {
    testWidgets('suspicious items first, Apple items hidden until asked, and Turn off', (tester) async {
      final deps = TestDeps();
      await pumpApp(tester, deps: deps, initialLocation: Routes.startup);
      await pumpUntil(tester, find.text('com.weird.sync'));
      expect(find.text('com.example.updater'), findsOneWidget);
      expect(find.text('com.apple.fake.helper'), findsNothing);
      expect(find.textContaining('1 item looks unusual'), findsOneWidget);
      expect(find.text('Unsigned'), findsOneWidget);
      expect(find.text('• It runs from a hidden file or folder.'), findsOneWidget);

      await tester.tap(find.text('Show Apple items (1)'));
      await tester.pump();
      expect(find.text('com.apple.fake.helper'), findsOneWidget);

      await tester.tap(find.byTooltip('Actions for com.weird.sync'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Turn off'));
      await tester.pumpAndSettle();
      expect(deps.startup.toggled.values.single, isFalse);
      expect(find.text('Off'), findsOneWidget);
    });

    testWidgets('Scan program starts a custom scan of the item', (tester) async {
      final deps = TestDeps();
      await pumpApp(tester, deps: deps, initialLocation: Routes.startup);
      await pumpUntil(tester, find.text('com.example.updater'));
      await tester.tap(find.byTooltip('Actions for com.example.updater'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scan program'));
      await pumpUntil(tester, find.text('No threats found'));
      expect(deps.scanner.lastRequest!.paths, ['/Applications/Example.app/Contents/MacOS/Updater']);
    });

    testWidgets('listing errors are shown', (tester) async {
      final deps = TestDeps();
      deps.startup.error = const StartupException('boom');
      await pumpApp(tester, deps: deps, initialLocation: Routes.startup);
      await pumpUntil(tester, find.textContaining('could not be listed: boom'));
    });
  });

  testWidgets('Results: suspicious files are labelled and VirusTotal gets only the hash', (tester) async {
    final deps = TestDeps(
      scanner: FakeScannerService(
        fileCount: 5,
        threats: {1: 'Win.Test.EICAR_HDB-1'},
        suspicious: {3: 'YARA.KTR_Suspicious_Shell_Dropper'},
        info: freshSignatures(),
      ),
      settings: const AppSettings(onboardingDone: true, virusTotalEnabled: true, virusTotalApiKey: 'k'),
    );
    deps.http.respond = (uri) => uri.host == 'www.virustotal.com'
        ? HttpResult(
            200,
            jsonEncode({
              'data': {
                'attributes': {
                  'last_analysis_stats': {'malicious': 2, 'suspicious': 0, 'harmless': 0, 'undetected': 70},
                },
              },
            }),
          )
        : const HttpResult(503, '');
    await pumpApp(tester, deps: deps, initialLocation: '/scan');
    await tester.tap(find.widgetWithText(FilledButton, 'Start Quick Scan'));
    await pumpUntil(tester, find.text('1 threat · 1 suspicious file found'));
    expect(find.text('Suspicious · YARA.KTR_Suspicious_Shell_Dropper'), findsOneWidget);
    expect(find.textContaining('Suspicious (YARA rule)'), findsOneWidget);

    await tester.tap(find.byTooltip('More actions').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check on VirusTotal'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 72 engines flag this file.'), findsOneWidget);
    expect(find.text('Only this hash was sent to VirusTotal, never the file.'), findsOneWidget);
    final vt = deps.http.requests.where((r) => r.$1.host == 'www.virustotal.com').single;
    expect(vt.$1.path, '/api/v3/files/${'ab' * 32}');
  });

  testWidgets('Settings: Detection section shows rules and saves the VirusTotal key', (tester) async {
    final deps = TestDeps();
    await pumpApp(tester, deps: deps, initialLocation: Routes.settings);
    await settleDb(tester);
    await pumpUntil(tester, find.textContaining('8 rules active'));
    await tester.ensureVisible(find.text('VirusTotal lookups'));
    await tester.tap(find.text('VirusTotal lookups'));
    await settleDb(tester);
    await tester.ensureVisible(find.text('Add key…'));
    await tester.tap(find.text('Add key…'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' secret-key-1234 ');
    await tester.tap(find.text('Save'));
    await settleDb(tester);
    expect(find.text('••••••••1234'), findsOneWidget);
    final saved = (await tester.runAsync(() => SettingsRepository(deps.db).load()))!;
    expect(saved.virusTotalEnabled, isTrue);
    expect(saved.virusTotalApiKey, 'secret-key-1234');

    await tester.ensureVisible(find.text('Open').first);
    await tester.tap(find.text('Open').first);
    expect(deps.openedFolders.single, endsWith(p.join('rules', 'user')));
  });

  test('FakeDetectionLayers is the safe default', () {
    expect(FakeDetectionLayers().yaraAvailable, isTrue);
    expect(const UnsupportedStartupService().isSupported, isFalse);
  });
}
