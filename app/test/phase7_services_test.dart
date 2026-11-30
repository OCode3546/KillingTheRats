import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/models/startup_models.dart';
import 'package:killingtherats/services/app_paths.dart';
import 'package:killingtherats/services/detection_layers.dart';
import 'package:killingtherats/services/hash_list_updater.dart';
import 'package:killingtherats/services/http_fetch.dart';
import 'package:killingtherats/services/startup_service.dart';
import 'package:killingtherats/services/virustotal.dart';
import 'package:path/path.dart' as p;

import 'helpers.dart';

final _sha = 'a' * 64;

String _vtJson({int malicious = 3, int undetected = 60}) => jsonEncode({
  'data': {
    'attributes': {
      'last_analysis_stats': {'malicious': malicious, 'suspicious': 0, 'harmless': 0, 'undetected': undetected},
      'popular_threat_classification': {'suggested_threat_label': 'trojan.test/agent'},
      'meaningful_name': 'evil.exe',
    },
  },
});

void main() {
  group('VirusTotalClient', () {
    test('sends only the SHA-256 (in the URL) and the API key header', () async {
      final http = FakeHttp()..respond = (_) => HttpResult(200, _vtJson());
      final vt = VirusTotalClient(apiKey: 'k3y', fetch: http.call);
      final r = await vt.lookup(_sha.toUpperCase());

      expect(http.requests, hasLength(1));
      final (uri, headers) = http.requests.single;
      expect(uri.toString(), 'https://www.virustotal.com/api/v3/files/$_sha');
      expect(uri.query, isEmpty);
      expect(headers, {'x-apikey': 'k3y'});
      expect(r.found, isTrue);
      expect(r.malicious, 3);
      expect(r.engines, 63);
      expect(r.label, 'trojan.test/agent');
      expect(r.summary, '3 of 63 engines flag this file as trojan.test/agent.');
    });

    test('refuses anything that is not a hash, so paths or content cannot leak', () {
      final http = FakeHttp();
      final vt = VirusTotalClient(apiKey: 'k', fetch: http.call);
      for (final bad in ['/Users/me/secret.docx', 'a' * 63, '${'a' * 63}g', 'a' * 65, '']) {
        expect(() => vt.lookup(bad), throwsArgumentError, reason: bad);
      }
      expect(http.requests, isEmpty);
    });

    test('unknown files, bad keys and quota errors', () async {
      final http = FakeHttp()..respond = (_) => const HttpResult(404, '{}');
      final vt = VirusTotalClient(apiKey: 'k', fetch: http.call);
      final r = await vt.lookup(_sha);
      expect(r.found, isFalse);
      expect(r.summary, contains('never seen'));

      http.respond = (_) => const HttpResult(401, '');
      await expectLater(vt.lookup('b' * 64), throwsA(isA<VirusTotalException>()));
      http.respond = (_) => const HttpResult(429, '');
      await expectLater(
        vt.lookup('c' * 64),
        throwsA(isA<VirusTotalException>().having((e) => e.message, 'message', contains('quota'))),
      );
    });

    test('caches results and waits to stay within 4 lookups a minute', () async {
      final http = FakeHttp()..respond = (_) => HttpResult(200, _vtJson());
      var now = DateTime.utc(2026, 1, 1);
      final sleeps = <Duration>[];
      final vt = VirusTotalClient(
        apiKey: 'k',
        fetch: http.call,
        clock: () => now,
        sleep: (d) async {
          sleeps.add(d);
          now = now.add(d);
        },
      );
      for (final c in ['1', '2', '3', '4', '5']) {
        await vt.lookup(c * 64);
        now = now.add(const Duration(seconds: 1));
      }
      await vt.lookup('1' * 64); // cached: no request, no wait
      expect(http.requests, hasLength(5));
      expect(sleeps, hasLength(1));
      expect(sleeps.single, const Duration(seconds: 56));
    });
  });

  group('HashListUpdater', () {
    late Directory tmp;
    setUp(() async => tmp = await Directory.systemTemp.createTemp('ktr_hashes'));
    tearDown(() => tmp.delete(recursive: true));

    test('parse takes the SHA-256 from plain lists and MalwareBazaar CSV rows', () {
      expect(HashListUpdater.parse('# c ${'d' * 64}\n${'A' * 64}\r\nnot a hash\n${'b' * 63}\n${'c' * 64}\n'), [
        'a' * 64,
        'c' * 64,
      ]);
      final csv =
          '# "first_seen_utc","sha256_hash","md5_hash","sha1_hash"\n'
          '"2026-11-30 10:00:00","${'e' * 64}","${'1' * 32}","${'2' * 40}","T1${'3' * 70}"\n';
      expect(HashListUpdater.parse(csv), ['e' * 64]);
    });

    test('merges downloads, drops duplicates and caps the list', () async {
      var body = '# MalwareBazaar\n${'1' * 64}\n${'2' * 64}\n';
      final http = FakeHttp()..respond = (_) => HttpResult(200, body);
      final u = HashListUpdater(dir: tmp.path, fetch: http.call, maxEntries: 3);

      var r = await u.update(authKey: ' k3y ');
      expect((r.added, r.total), (2, 2));
      expect(http.requests.single.$1.toString(), 'https://mb-api.abuse.ch/v2/files/exports/k3y/recent.csv');
      expect(http.requests.single.$2, isEmpty);

      body = '${'2' * 64}\n${'3' * 64}\n${'4' * 64}\n';
      r = await u.update(authKey: 'k3y');
      expect((r.added, r.total), (2, 3));
      expect(HashListUpdater.parse(File(u.file).readAsStringSync()), ['2' * 64, '3' * 64, '4' * 64]);

      File(p.join(tmp.path, 'mine.txt')).writeAsStringSync('${'5' * 64}\n');
      File(p.join(tmp.path, 'notes.md')).writeAsStringSync('x');
      expect(u.listFiles().map(p.basename), ['malwarebazaar.txt', 'mine.txt']);
    });

    test('needs an Auth-Key; explains refused and failed downloads', () async {
      final http = FakeHttp()..respond = (_) => const HttpResult(401, '');
      final u = HashListUpdater(dir: tmp.path, fetch: http.call);
      await expectLater(
        u.update(authKey: ' '),
        throwsA(isA<HashListException>().having((e) => e.message, 'message', contains('auth.abuse.ch'))),
      );
      expect(http.requests, isEmpty);
      await expectLater(
        u.update(authKey: 'k'),
        throwsA(isA<HashListException>().having((e) => e.message, 'message', contains('rejected the Auth-Key'))),
      );
      http.respond = (_) => const HttpResult(200, '# nothing\n');
      await expectLater(u.update(authKey: 'k'), throwsA(isA<HashListException>()));
      expect(File(u.file).existsSync(), isFalse);
    });
  });

  group('NativeStartupService', () {
    late Directory tmp;
    late List<List<String>> calls;
    Future<ProcessResult> run(String exe, List<String> args) async {
      calls.add([exe, ...args]);
      return ProcessResult(0, 0, exe == 'id' ? '501\n' : '', '');
    }

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('ktr_startup');
      calls = [];
    });
    tearDown(() => tmp.delete(recursive: true));

    test('Windows: Run key and Startup folder use StartupApproved; tasks use schtasks', () async {
      final s = NativeStartupService(AppPaths(tmp.path), run: run, operatingSystem: 'windows');
      const run1 = StartupItem(
        kind: StartupKind.runKey,
        name: 'Updater',
        location: r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run',
      );
      const machine = StartupItem(
        kind: StartupKind.runKey,
        name: 'Agent',
        location: r'HKLM\Software\Microsoft\Windows\CurrentVersion\Run',
        systemWide: true,
      );
      const folder = StartupItem(
        kind: StartupKind.startupFolder,
        name: 'Tool',
        location: r'C:\Users\me\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Startup\Tool.lnk',
      );
      const task = StartupItem(kind: StartupKind.scheduledTask, name: 'Sync', location: r'\Sync', systemWide: true);
      expect(s.canToggle(run1), isTrue);
      expect(s.canToggle(machine), isFalse);
      expect(s.canToggle(folder), isTrue);
      expect(s.canToggle(task), isTrue);

      await s.setEnabled(run1, false);
      await s.setEnabled(folder, true);
      await s.setEnabled(task, false);
      await expectLater(s.setEnabled(machine, false), throwsA(isA<StartupException>()));
      const approved = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved';
      expect(calls, [
        ['reg', 'add', '$approved\\Run', '/v', 'Updater', '/t', 'REG_BINARY', '/d', '030000000000000000000000', '/f'],
        [
          'reg',
          'add',
          '$approved\\StartupFolder',
          '/v',
          'Tool.lnk',
          '/t',
          'REG_BINARY',
          '/d',
          '020000000000000000000000',
          '/f',
        ],
        ['schtasks', '/Change', '/TN', r'\Sync', '/DISABLE'],
      ]);
    });

    test('macOS: a user LaunchAgent is booted out, moved aside and restored', () async {
      final agents = await Directory(p.join(tmp.path, 'LaunchAgents')).create();
      final plist = File(p.join(agents.path, 'com.example.x.plist'))..writeAsStringSync('<plist/>');
      final paths = AppPaths(p.join(tmp.path, 'data'));
      final s = NativeStartupService(paths, run: run, operatingSystem: 'macos');
      final item = StartupItem(
        kind: StartupKind.launchAgent,
        name: 'com.example.x',
        location: plist.path,
        program: '/bin/echo',
        command: '/bin/echo hi',
      );
      expect(s.canToggle(item), isTrue);
      expect(
        s.canToggle(
          const StartupItem(kind: StartupKind.launchDaemon, name: 'd', location: '/Library/x', systemWide: true),
        ),
        isFalse,
      );

      await s.setEnabled(item, false);
      expect(plist.existsSync(), isFalse);
      expect(File(p.join(paths.disabledStartup, 'com.example.x.plist')).existsSync(), isTrue);
      expect(calls, [
        ['id', '-u'],
        ['launchctl', 'bootout', 'gui/501', plist.path],
      ]);

      // The disabled item is reported (the core listing itself isn't used here).
      final manifest = jsonDecode(File(p.join(paths.disabledStartup, 'manifest.json')).readAsStringSync()) as List;
      expect((manifest.single as Map)['original'], plist.path);

      await s.setEnabled(item.copyWith(enabled: false, disabledByApp: true), true);
      expect(plist.readAsStringSync(), '<plist/>');
      expect(calls.last, ['launchctl', 'bootstrap', 'gui/501', plist.path]);
      expect(jsonDecode(File(p.join(paths.disabledStartup, 'manifest.json')).readAsStringSync()), isEmpty);
    });
  });

  test('Phase 7 settings survive a round trip', () {
    const s = AppSettings(
      yaraEnabled: false,
      hashListEnabled: false,
      virusTotalEnabled: true,
      virusTotalApiKey: 'abc',
      abuseChAuthKey: 'def',
    );
    final back = AppSettings.fromMap(jsonDecode(jsonEncode(s.toMap())) as Map<String, Object?>);
    expect(back.yaraEnabled, isFalse);
    expect(back.hashListEnabled, isFalse);
    expect(back.virusTotalEnabled, isTrue);
    expect(back.virusTotalApiKey, 'abc');
    expect(back.abuseChAuthKey, 'def');
    expect(back.virusTotalReady, isTrue);
    expect(AppSettings.fromMap(const {}).yaraEnabled, isTrue);
    expect(AppSettings.fromMap(const {}).virusTotalEnabled, isFalse);
  });

  test('the bundled YARA rules are found from the app folder during development', () {
    final dir = locateBundledRules(
      environment: const {},
      executable: '/nowhere/app',
      currentDir: Directory.current.path,
    );
    expect(dir, isNotNull);
    expect(File(p.join(dir!, 'ktr_test.yar')).existsSync(), isTrue);
  });
}
