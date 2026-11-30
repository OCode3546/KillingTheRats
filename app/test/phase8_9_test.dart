// Phase 8 (diagnostics, crash log, agent login, endpoint) and Phase 9
// (uninstall, updates) logic and the Settings → Maintenance section.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/app/routes.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/agent/agent_connection.dart';
import 'package:killingtherats/services/agent/agent_login.dart';
import 'package:killingtherats/services/agent/agent_supervisor.dart';
import 'package:killingtherats/services/app_paths.dart';
import 'package:killingtherats/services/diagnostics.dart';
import 'package:killingtherats/services/uninstall_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'helpers.dart';

/// Lets real file I/O finish, pumping frames until [finder] shows up.
Future<void> pumpIo(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsOneWidget);
}

void main() {
  late Directory tmp;
  setUp(() async => tmp = await Directory.systemTemp.createTemp('ktr_p89_'));
  tearDown(() async => tmp.delete(recursive: true));

  group('diagnostics bundle', () {
    test('contains logs and a summary, never secrets, history or the vault', () {
      final data = tmp.path;
      Directory(p.join(data, 'logs')).createSync();
      File(p.join(data, 'logs', 'agent.log')).writeAsStringSync('agent says hi\n');
      File(p.join(data, 'logs', 'app-crash.log')).writeAsStringSync('boom\n');
      File(p.join(data, 'killingtherats.sqlite')).writeAsStringSync('history');
      Directory(p.join(data, 'quarantine')).createSync();
      File(p.join(data, 'quarantine', 'x')).writeAsStringSync('vault');
      final settings = const AppSettings(virusTotalApiKey: 'SECRET-VT', abuseChAuthKey: '').toMap();

      final bundle = DiagnosticsBundle(dataDir: data, clock: () => DateTime(2026, 11, 30, 14, 5));
      final zip = ZipDecoder().decodeBytes(bundle.build(summary: {'settings': DiagnosticsBundle.redact(settings)}));
      final names = zip.files.map((f) => f.name).toSet();
      expect(names, containsAll(['summary.json', 'logs/agent.log', 'logs/app-crash.log']));
      expect(names.any((n) => n.contains('sqlite') || n.contains('quarantine')), isFalse);
      final summary = utf8.decode(zip.findFile('summary.json')!.content as List<int>);
      expect(summary, isNot(contains('SECRET-VT')));
      expect(jsonDecode(summary)['settings']['virustotal_api_key'], 'set');
      expect(jsonDecode(summary)['settings']['abusech_auth_key'], 'not set');
      expect(bundle.suggestedName(), 'killingtherats-diagnostics-20261130-1405.zip');
    });

    test('crash log appends and rotates', () {
      final log = CrashLog(tmp.path, clock: () => DateTime(2026, 11, 30));
      log.record(StateError('first'), StackTrace.current, context: 'test');
      log.record(StateError('second'), null);
      final text = File(log.path).readAsStringSync();
      expect(text, contains('Bad state: first'));
      expect(text, contains('Bad state: second'));
      expect(text, contains('(no stack)'));
      File(log.path).writeAsStringSync('x' * (600 * 1024));
      log.record(StateError('third'), null);
      expect(File('${log.path}.1').existsSync(), isTrue);
      expect(File(log.path).readAsStringSync(), contains('third'));
    });
  });

  group('agent plumbing', () {
    test('agent.json is read only when well-formed', () {
      expect(AgentEndpoint.read(tmp.path), isNull);
      final f = File(p.join(tmp.path, 'agent.json'));
      f.writeAsStringSync('{"port":1234,"token":"${'a' * 64}","pid":42}');
      final ep = AgentEndpoint.read(tmp.path)!;
      expect((ep.port, ep.pid), (1234, 42));
      f.writeAsStringSync('{"port":"1234","token":"short","pid":42}');
      expect(AgentEndpoint.read(tmp.path), isNull);
      f.writeAsStringSync('not json');
      expect(AgentEndpoint.read(tmp.path), isNull);
    });

    test('the agent binary is found from KTR_AGENT, the app folder or core/build', () {
      final exe = Platform.isWindows ? 'hs-agent.exe' : 'hs-agent';
      final app = Directory(p.join(tmp.path, 'App.app', 'Contents', 'MacOS'))..createSync(recursive: true);
      File(p.join(app.path, exe)).writeAsStringSync('');
      expect(
        AgentSupervisor.locate(environment: {}, resolvedExecutable: p.join(app.path, 'app'), currentDir: tmp.path),
        p.join(app.path, exe),
      );
      final repo = Directory(p.join(tmp.path, 'repo'));
      Directory(p.join(repo.path, 'core', 'build')).createSync(recursive: true);
      File(p.join(repo.path, 'core', 'build', exe)).writeAsStringSync('');
      Directory(p.join(repo.path, 'app')).createSync();
      expect(
        AgentSupervisor.locate(
          environment: {},
          resolvedExecutable: p.join(tmp.path, 'x', 'flutter_tester'),
          currentDir: p.join(repo.path, 'app'),
        ),
        p.join(repo.path, 'core', 'build', exe),
      );
      expect(AgentSupervisor.locate(environment: {'KTR_AGENT': p.join(tmp.path, 'missing')}), isNull);
    });

    test('a supervisor without an agent binary reports failure and keeps trying', () async {
      final s = AgentSupervisor(dataDir: tmp.path, dbDir: tmp.path, executable: p.join(tmp.path, 'nope'))..start();
      final failed = await s.statuses
          .firstWhere((x) => x.state == AgentState.failed)
          .timeout(const Duration(seconds: 10));
      expect(failed.message, contains('not found'));
      await s.stop();
      expect(File(p.join(tmp.path, 'logs', 'agent-supervisor.log')).readAsStringSync(), contains('could not reach'));
    });

    test('Windows login item writes and removes the Run value', () async {
      final calls = <List<String>>[];
      final svc = WindowsAgentLoginService(
        r'C:\Program Files\KillingTheRats\hs-agent.exe',
        run: (exe, args) async {
          calls.add([exe, ...args]);
          return ProcessResult(0, args.first == 'query' ? 1 : 0, '', '');
        },
      );
      await svc.setEnabled(true);
      await svc.setEnabled(false);
      expect(await svc.status(), 'notRegistered');
      expect(calls[0], containsAllInOrder(['reg', 'add', '/v', 'KillingTheRatsAgent', '/d']));
      expect(calls[0], contains(r'"C:\Program Files\KillingTheRats\hs-agent.exe"'));
      expect(calls[1], containsAllInOrder(['reg', 'delete', '/v', 'KillingTheRatsAgent', '/f']));
    });
  });

  group('uninstall', () {
    void makeData(String root) {
      for (final d in ['db', 'logs', 'quarantine', 'rules/user', 'hashlists']) {
        Directory(p.join(root, d)).createSync(recursive: true);
      }
      for (final f in ['killingtherats.sqlite', 'killingtherats.sqlite-wal', 'agent-state.json', 'scan-cache.bin']) {
        File(p.join(root, f)).writeAsStringSync('x');
      }
      File(p.join(root, 'quarantine', 'item')).writeAsStringSync('vault');
    }

    test('keeps quarantine and history when asked', () {
      final root = p.join(tmp.path, 'KillingTheRats');
      makeData(root);
      final plan = UninstallPlan(dataDir: root, keepQuarantineAndHistory: true);
      expect(plan.targets().map(p.basename), containsAll(['db', 'logs', 'agent-state.json', 'scan-cache.bin']));
      expect(plan.run(), isEmpty);
      expect(Directory(root).listSync().map((e) => p.basename(e.path)).toSet(), {
        'quarantine',
        'killingtherats.sqlite',
        'killingtherats.sqlite-wal',
      });
      expect(File(p.join(root, 'quarantine', 'item')).existsSync(), isTrue);
    });

    test('removes everything otherwise', () {
      final root = p.join(tmp.path, 'KillingTheRats');
      makeData(root);
      UninstallPlan(dataDir: root, keepQuarantineAndHistory: false).run();
      expect(Directory(root).existsSync(), isFalse);
    });

    test('finds the app bundle of the running app', () {
      expect(
        appBundlePath(executable: '/Applications/KillingTheRats.app/Contents/MacOS/killingtherats'),
        '/Applications/KillingTheRats.app',
      );
    });
  });

  group('Settings → Maintenance', () {
    testWidgets('exports and imports the settings file', (tester) async {
      final deps = TestDeps(settings: const AppSettings(onboardingDone: true, virusTotalApiKey: 'KEEP-ME'));
      deps.paths = AppPaths(tmp.path);
      final out = p.join(tmp.path, 'settings.json');
      deps.saveLocation = out;
      await pumpApp(tester, deps: deps, initialLocation: Routes.settings);
      await settleDb(tester);

      await tester.scrollUntilVisible(find.text('Export…'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Export…'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      final exported = File(out).readAsStringSync();
      expect(exported, contains('killingtherats-settings'));
      expect(exported, isNot(contains('KEEP-ME')));

      final edited = jsonDecode(exported) as Map<String, Object?>;
      (edited['settings']! as Map)['update_interval_hours'] = 12;
      deps.openedText = jsonEncode(edited);
      await tester.tap(find.text('Import…'));
      await pumpIo(tester, find.text('Settings imported.'));

      deps.openedText = '{"hello": 1}';
      // Let the first snack bar time out; it covers the bottom of the page.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Import…'));
      await pumpIo(tester, find.text('This file is not a KillingTheRats settings export.'));
    });

    testWidgets('saves a diagnostics zip and shows the in-process scanner', (tester) async {
      final deps = TestDeps();
      deps.paths = AppPaths(tmp.path);
      Directory(deps.paths.logs).createSync(recursive: true);
      File(p.join(deps.paths.logs, 'agent.log')).writeAsStringSync('line\n');
      final out = p.join(tmp.path, 'diag.zip');
      deps.saveLocation = out;
      await pumpApp(tester, deps: deps, initialLocation: Routes.settings);
      await settleDb(tester);
      expect(find.text('Runs inside the app.'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Save diagnostics…'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Save diagnostics…'));
      await pumpIo(tester, find.text('Diagnostics saved.'));
      final zip = ZipDecoder().decodeBytes(File(out).readAsBytesSync());
      expect(zip.files.map((f) => f.name), contains('logs/agent.log'));
      // Updates are off in a build without a feed.
      expect(find.text('Not available in this build.'), findsOneWidget);
    });
  });
}
