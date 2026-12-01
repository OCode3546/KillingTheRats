@TestOn('mac-os || linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/services/app_paths.dart';
import 'package:killingtherats/services/signature_updater.dart';

void main() {
  late Directory tmp;
  late AppPaths paths;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('ktr_freshclam');
    paths = AppPaths(tmp.path);
  });
  tearDown(() => tmp.delete(recursive: true));

  /// A stand-in freshclam that records its arguments and exits with [code].
  String fakeFreshclam(int code, {String output = ''}) {
    final f = File('${tmp.path}/freshclam')
      ..writeAsStringSync('#!/bin/sh\necho "\$@" > "${tmp.path}/args.txt"\nprintf "$output"\nexit $code\n');
    Process.runSync('chmod', ['+x', f.path]);
    return f.path;
  }

  test('writes its own config and passes it with the data dir', () async {
    final u = FreshclamUpdater(paths, executable: fakeFreshclam(0, output: 'daily.cvd updated\\n'));
    final lines = <String>[];
    final r = await u.run(onOutput: lines.add);
    expect(r.ok, isTrue);
    expect(r.updated, isTrue);
    expect(lines, ['daily.cvd updated']);

    final conf = File(u.configFile).readAsStringSync();
    expect(conf, contains('DatabaseDirectory ${paths.signatures}'));
    expect(conf, contains('DatabaseMirror database.clamav.net'));
    expect(conf, isNot(contains('Example')));
    final args = File('${tmp.path}/args.txt').readAsStringSync();
    expect(args, contains('--config-file=${u.configFile}'));
    expect(args, contains('--datadir=${paths.signatures}'));
  });

  test('exit code 1 means already up to date', () async {
    final r = await FreshclamUpdater(paths, executable: fakeFreshclam(1)).run();
    expect(r.ok, isTrue);
    expect(r.updated, isFalse);
  });

  test('errors come from freshclam output or the exit code', () async {
    final a = await FreshclamUpdater(
      paths,
      executable: fakeFreshclam(52, output: 'ERROR: Can\\x27t connect to port 443 of host database.clamav.net\\n'),
    ).run();
    expect(a.ok, isFalse);
    expect(a.error, contains('connect to port 443'));
    final b = await FreshclamUpdater(paths, executable: fakeFreshclam(52)).run();
    expect(b.error, contains('internet connection'));
  });

  test('a bundled certs folder is passed as CVD_CERTS_DIR', () async {
    final certs = await Directory('${tmp.path}/certs').create();
    final f = File('${tmp.path}/freshclam')
      ..writeAsStringSync('#!/bin/sh\necho "\$CVD_CERTS_DIR" > "${tmp.path}/env.txt"\nexit 0\n');
    Process.runSync('chmod', ['+x', f.path]);
    final u = FreshclamUpdater(paths, executable: f.path, environment: {'HS_CLAMAV_CERTS': certs.path});
    expect(u.certsDir(), certs.path);
    await u.run();
    expect(File('${tmp.path}/env.txt').readAsStringSync().trim(), certs.path);
    expect(FreshclamUpdater(paths, environment: const {}).certsDir(), isNull);
  });

  test('a missing binary is reported', () async {
    final r = await FreshclamUpdater(paths, executable: '${tmp.path}/nope').run();
    expect(r.ok, isFalse);
  });
}
