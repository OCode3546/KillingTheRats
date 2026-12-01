// Real FFI tests against a host build of the core:
//
//   cmake -S core -B core/build-shared -DHS_CORE_SHARED=ON && cmake --build core/build-shared
//   HS_CORE_LIB=$PWD/core/build-shared/libhs_core.dylib flutter test   (in packages/hs_core_ffi)
//
// Skipped when HS_CORE_LIB is not set.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hs_core_ffi/hs_core_ffi.dart';

/// EICAR assembled at runtime so this file is never flagged.
String eicar() =>
    r'X5O!P%@AP[4\PZX54(P^)7CC)7}$EI'
    r'CAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*';

void main() {
  final lib = Platform.environment['HS_CORE_LIB'];
  final skip = (lib == null || lib.isEmpty) ? 'HS_CORE_LIB not set' : null;

  late Directory tmp;
  late Directory db;
  late ScanWorker worker;

  setUpAll(() async {
    if (skip != null) return;
    tmp = await Directory.systemTemp.createTemp('hs_ffi_test');
    db = await Directory('${tmp.path}/db').create();
    await File('${db.path}/ktr_test.hdb').writeAsString('44d88612fea8a8f36de82e1278abb02f:68:KTR.Test.EICAR\n');
    worker = await ScanWorker.spawn(dbDir: db.path);
  });

  tearDownAll(() async {
    if (skip != null) return;
    await worker.dispose();
    await tmp.delete(recursive: true);
  });

  test('engine info is available after spawn', () {
    expect(worker.info.signatureCount, greaterThan(0));
    expect(worker.info.coreVersion, isNotEmpty);
    expect(HsCore.version, worker.info.coreVersion);
  }, skip: skip);

  test('spawn fails with signaturesUnavailable for an empty db folder', () async {
    final empty = await Directory('${tmp.path}/emptydb').create();
    await expectLater(
      ScanWorker.spawn(dbDir: empty.path),
      throwsA(isA<HsException>().having((e) => e.status, 'status', HsStatus.signaturesUnavailable)),
    );
  }, skip: skip);

  test('scanning a folder with EICAR yields exactly one threat', () async {
    final dir = await Directory('${tmp.path}/scan1').create();
    await File('${dir.path}/eicar.com').writeAsString(eicar());
    await File('${dir.path}/clean.txt').writeAsString('hello');

    final events = await worker.scan([dir.path]).toList();
    final threats = events.whereType<HsThreat>().toList();
    expect(threats, hasLength(1));
    expect(threats.single.path, endsWith('eicar.com'));
    expect(threats.single.threatName, contains('EICAR'));

    final done = events.last as HsDone;
    expect(done.status, HsStatus.ok);
    expect(done.counters.filesScanned, 2);
    expect(done.counters.threatsFound, 1);
  }, skip: skip);

  test('multiple paths are aggregated and missing ones are ignored', () async {
    final a = await Directory('${tmp.path}/multiA').create();
    final b = await Directory('${tmp.path}/multiB').create();
    await File('${a.path}/x.txt').writeAsString('x');
    await File('${b.path}/y.txt').writeAsString('y');
    await File('${b.path}/bad.com').writeAsString(eicar());

    final events = await worker.scan([a.path, '${tmp.path}/nope', b.path]).toList();
    final done = events.last as HsDone;
    expect(done.status, HsStatus.ok);
    expect(done.counters.filesScanned, 3);
    expect(done.counters.threatsFound, 1);
  }, skip: skip);

  test('a single missing path fails with notFound', () async {
    final events = await worker.scan(['${tmp.path}/does-not-exist']).toList();
    expect((events.last as HsDone).status, HsStatus.notFound);
  }, skip: skip);

  test('exclusions are honoured', () async {
    final dir = await Directory('${tmp.path}/excl').create();
    final sub = await Directory('${dir.path}/skip').create();
    await File('${sub.path}/eicar.com').writeAsString(eicar());
    final events = await worker.scan([dir.path], options: HsScanOptions(exclusions: [sub.path])).toList();
    expect(events.whereType<HsThreat>(), isEmpty);
    expect((events.last as HsDone).counters.filesSkipped, 1);
  }, skip: skip);

  test('cancel stops a running scan', () async {
    final dir = await Directory('${tmp.path}/many').create();
    for (var i = 0; i < 3000; i++) {
      File('${dir.path}/f$i.txt').writeAsStringSync('file $i');
    }
    final stream = worker.scan([dir.path]);
    final events = <HsEvent>[];
    var cancelled = false;
    await for (final e in stream) {
      events.add(e);
      if (!cancelled && e is HsProgress) {
        cancelled = true;
        worker.cancel();
      }
    }
    final done = events.last as HsDone;
    // A tiny folder may finish before the first progress event arrives.
    if (cancelled && done.counters.filesScanned < 3000) {
      expect(done.status, HsStatus.cancelled);
    }

    // The next scan is not affected by the earlier cancel.
    final again = await worker.scan([dir.path]).toList();
    expect((again.last as HsDone).status, HsStatus.ok);
    expect((again.last as HsDone).counters.filesScanned, 3000);
  }, skip: skip);

  test('reload keeps the engine usable', () async {
    final info = await worker.reload();
    expect(info.signatureCount, greaterThan(0));
    final dir = await Directory('${tmp.path}/afterReload').create();
    await File('${dir.path}/eicar.com').writeAsString(eicar());
    final events = await worker.scan([dir.path]).toList();
    expect(events.whereType<HsThreat>(), hasLength(1));
  }, skip: skip);

  test('reload while a scan runs keeps both working', () async {
    final dir = await Directory('${tmp.path}/reloadDuringScan').create();
    for (var i = 0; i < 500; i++) {
      File('${dir.path}/f$i.txt').writeAsStringSync('file $i');
    }
    File('${dir.path}/zz.com').writeAsStringSync(eicar());
    final scan = worker.scan([dir.path]).toList();
    final info = await worker.reload();
    final events = await scan;
    expect(info.signatureCount, greaterThan(0));
    expect((events.last as HsDone).status, HsStatus.ok);
    expect(events.whereType<HsThreat>(), hasLength(1));
  }, skip: skip);

  group('watcher', () {
    Future<Directory> realDir(String name) async {
      final d = await Directory('${tmp.path}/$name').create();
      return Directory(d.resolveSymbolicLinksSync()); // FSEvents reports /private/var/...
    }

    test('detects EICAR written into a watched folder within 5 seconds', () async {
      final dir = await realDir('watchA');
      final w = worker.watch([dir.path], options: const HsWatchOptions(settle: Duration(milliseconds: 500)));
      final threat = w.events.firstWhere((e) => e is HsWatchThreat);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      File('${dir.path}/new.com').writeAsStringSync(eicar());
      final e = await threat.timeout(const Duration(seconds: 5)) as HsWatchThreat;
      expect(e.path, '${dir.path}/new.com');
      expect(e.threatName, contains('EICAR'));
      expect(e.vaultEntry, isNull);
      await worker.unwatch(w);
      expect(w.isStopped, isTrue);
    }, skip: skip);

    test('auto-quarantine moves the threat into the vault', () async {
      final dir = await realDir('watchB');
      final vault = '${tmp.path}/watchVault';
      final w = worker.watch([
        dir.path,
      ], options: HsWatchOptions(settle: const Duration(milliseconds: 300), quarantineDir: vault));
      final threat = w.events.firstWhere((e) => e is HsWatchThreat);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final f = File('${dir.path}/dropper.exe')..writeAsStringSync(eicar());
      final e = await threat.timeout(const Duration(seconds: 5)) as HsWatchThreat;
      expect(e.quarantineStatus, HsStatus.ok);
      expect(e.vaultEntry!.sha256, hasLength(64));
      expect(f.existsSync(), isFalse);
      expect(File('$vault/${e.vaultEntry!.name}').existsSync(), isTrue);
      await w.stop();
    }, skip: skip);

    test('many quick saves are scanned once; notify() injects a path', () async {
      final dir = await realDir('watchC');
      final w = worker.watch([dir.path], options: const HsWatchOptions(settle: Duration(milliseconds: 400)));
      final events = <HsWatchEvent>[];
      final sub = w.events.listen(events.add);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final f = File('${dir.path}/doc.txt');
      for (var i = 0; i < 50; i++) {
        f.writeAsStringSync('version $i');
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await Future<void>.delayed(const Duration(seconds: 3));
      expect(events.where((e) => e.path == f.path), hasLength(1));

      final g = File('${dir.path}/later.txt')..writeAsStringSync('x');
      w.notify(g.path);
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(events.where((e) => e.path == g.path), hasLength(1));
      await sub.cancel();
      await w.stop();
    }, skip: skip);

    test('many files rewritten with random bytes raise one behavior alert', () async {
      final dir = await realDir('watchRansom');
      final w = worker.watch([
        dir.path,
      ], options: const HsWatchOptions(settle: Duration(milliseconds: 300), reportClean: false, behaviorThreshold: 8));
      final alerts = <HsWatchBehavior>[];
      final sub = w.events.listen((e) {
        if (e is HsWatchBehavior) alerts.add(e);
      });
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final rnd = Random.secure();
      for (var i = 0; i < 12; i++) {
        File('${dir.path}/doc$i.docx').writeAsBytesSync(List.generate(8192, (_) => rnd.nextInt(256)));
      }
      File('${dir.path}/HOW_TO_DECRYPT.txt').writeAsStringSync('pay up');
      for (var t = 0; t < 50 && alerts.isEmpty; t++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await Future<void>.delayed(const Duration(milliseconds: 800));
      expect(alerts, hasLength(1));
      expect(alerts.single.path, dir.path);
      expect(alerts.single.files, greaterThanOrEqualTo(3));
      expect(alerts.single.threatName, startsWith('Behavior.Ransomware'));
      await sub.cancel();
      await w.stop();
    }, skip: skip);

    test('a missing folder is reported as notFound', () {
      expect(
        () => worker.watch(['${tmp.path}/nope']),
        throwsA(isA<HsException>().having((e) => e.status, 'status', HsStatus.notFound)),
      );
    }, skip: skip);
  });

  test('quarantine, restore and delete round-trip', () async {
    final dir = await Directory('${tmp.path}/q').create();
    final vault = '${tmp.path}/vault';
    final file = File('${dir.path}/bad.exe')..writeAsStringSync(eicar());
    final hash = await HsCore.sha256File(file.path);
    expect(hash, hasLength(64));

    final entry = await HsCore.quarantine(file.path, vault);
    expect(entry.sha256, hash);
    expect(file.existsSync(), isFalse);
    final item = File('$vault/${entry.name}');
    expect(item.existsSync(), isTrue);
    expect(latin1.decode(item.readAsBytesSync()).contains('EICAR'), isFalse, reason: 'stored encoded');

    await expectLater(
      HsCore.restore(vault, entry.name, '${dir.path}/../q'),
      throwsA(isA<HsException>().having((e) => e.status, 'status', HsStatus.alreadyExists)),
    );
    await HsCore.restore(vault, entry.name, file.path);
    expect(await HsCore.sha256File(file.path), hash);

    final entry2 = await HsCore.quarantine(file.path, vault);
    await HsCore.vaultDelete(vault, entry2.name);
    expect(File('$vault/${entry2.name}').existsSync(), isFalse);

    await expectLater(
      HsCore.vaultDelete(vault, '../escape'),
      throwsA(isA<HsException>().having((e) => e.status, 'status', HsStatus.invalidArguments)),
    );
  }, skip: skip);

  // --- Phase 7 -------------------------------------------------------------

  test('YARA rules from the repo flag the self-test marker; removing them clears it', () async {
    if (!HsCore.yaraAvailable) return;
    final rules = Directory('../../rules/yara').absolute.path;
    final load = await worker.setYaraRules([rules, '${tmp.path}/no-such-folder']);
    expect(load.rules, greaterThanOrEqualTo(4));
    expect(load.badFiles, 0);

    final dir = await Directory('${tmp.path}/yara').create();
    final marker = File('${dir.path}/marker.txt')
      ..writeAsStringSync(
        'KTR-YARA-SELF'
        'TEST-7f3a91c2',
      );
    var threats = (await worker.scan([dir.path]).toList()).whereType<HsThreat>().toList();
    expect(threats, hasLength(1));
    expect(threats.single.threatName, 'YARA.KTR.TestMarker');
    expect(threats.single.source, HsDetectionSource.yara);
    expect(threats.single.severity, HsSeverity.threat);

    final bad = await Directory('${tmp.path}/badrules').create();
    File('${bad.path}/broken.yar').writeAsStringSync(r'rule X { condition: $nope }');
    final partial = await worker.setYaraRules([rules, bad.path]);
    expect(partial.badFiles, 1);
    expect(partial.firstError, contains('broken.yar'));

    expect((await worker.setYaraRules(const [])).rules, 0);
    threats = (await worker.scan([marker.path]).toList()).whereType<HsThreat>().toList();
    expect(threats, isEmpty);
  }, skip: skip);

  test('hash lists flag a file by its SHA-256', () async {
    final dir = await Directory('${tmp.path}/hashes').create();
    final sample = File('${dir.path}/sample.bin')..writeAsStringSync('pretend sample');
    final list = File('${tmp.path}/malwarebazaar.txt')
      ..writeAsStringSync('# header\n${await HsCore.sha256File(sample.path)}\n');
    expect(await worker.setHashLists([list.path]), 1);

    final threats = (await worker.scan([dir.path]).toList()).whereType<HsThreat>().toList();
    expect(threats.single.threatName, 'HashList.malwarebazaar');
    expect(threats.single.source, HsDetectionSource.hashList);
    expect(await worker.setHashLists(const []), 0);
  }, skip: skip);

  test('startup items and code signatures (macOS)', () async {
    if (!Platform.isMacOS) return;
    final items = await HsCore.startupItems();
    for (final i in items) {
      expect(i.location, endsWith('.plist'));
      expect(i.kind, isIn([HsStartupKind.launchAgent, HsStartupKind.launchDaemon]));
    }
    final (status, signer) = await HsCore.codeSignature('/bin/ls');
    expect(status, HsSignatureStatus.system);
    expect(signer, 'Apple');

    final item = await HsCore.describeStartupItem(
      kind: HsStartupKind.loginItem,
      name: 'shell',
      program: '/bin/sh',
      command: '/bin/sh -c "echo aGk= | base64 -d | sh"',
    );
    expect(item.suspicious, isTrue);
    expect(item.flags, containsAll([HsStartupFlag.interpreter, HsStartupFlag.encoded]));
    expect(item.signature, HsSignatureStatus.system);
  }, skip: skip);
}
