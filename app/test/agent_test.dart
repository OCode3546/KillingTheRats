// Phase 8: the app talking to a real hs-agent process.
//
//   cmake --build core/build && HS_AGENT_BIN=$PWD/core/build/hs-agent flutter test test/agent_test.dart
//
// Skipped when HS_AGENT_BIN isn't set. Uses a one-line .hdb signature for
// EICAR (assembled at runtime), so no download is needed.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/services/agent/agent_connection.dart';
import 'package:killingtherats/services/agent/agent_services.dart';
import 'package:killingtherats/services/agent/agent_supervisor.dart';
import 'package:killingtherats/services/protection_service.dart';
import 'package:killingtherats/services/scanner_service.dart';
import 'package:path/path.dart' as p;

final _bin = Platform.environment['HS_AGENT_BIN'];
final _skip = _bin == null || _bin!.isEmpty || !File(_bin!).existsSync() ? 'HS_AGENT_BIN not set' : null;

String get eicar =>
    r'X5O!P%@AP[4\PZX54(P^)7CC)7}$EI'
    r'CAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*';

class _Env {
  _Env(this.root);
  final Directory root;
  String get data => p.join(root.path, 'data');
  String get db => p.join(data, 'db');
  String get files => p.join(root.path, 'files');

  static Future<_Env> create() async {
    final root = await Directory.systemTemp.createTemp('ktr_agent_test_');
    final env = _Env(Directory(root.resolveSymbolicLinksSync()));
    await Directory(env.db).create(recursive: true);
    await Directory(env.files).create(recursive: true);
    await File(p.join(env.db, 'ktr_test.hdb')).writeAsString('44d88612fea8a8f36de82e1278abb02f:68:KTR.Test.EICAR\n');
    return env;
  }

  AgentSupervisor supervisor() => AgentSupervisor(dataDir: data, dbDir: db, executable: _bin!);

  int? agentPid() => AgentEndpoint.read(data)?.pid;

  Future<void> dispose() async {
    final pid = agentPid();
    if (pid != null) Process.killPid(pid, ProcessSignal.sigkill);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    try {
      await root.delete(recursive: true);
    } on FileSystemException {
      // Best effort.
    }
  }
}

Future<AgentStatus> _waitFor(AgentSupervisor s, AgentState state, Duration timeout) async {
  if (s.status.state == state) return s.status;
  return s.statuses.firstWhere((x) => x.state == state).timeout(timeout);
}

void main() {
  if (_skip != null) {
    test('hs-agent integration', () {}, skip: _skip);
    return;
  }
  late _Env env;
  late AgentSupervisor sup;

  setUp(() async {
    env = await _Env.create();
    sup = env.supervisor()..start();
  });

  tearDown(() async {
    await sup.stop(shutdownAgent: true);
    await env.dispose();
  });

  test('starts the agent, scans and reports EICAR', () async {
    final scanner = AgentScannerService(sup);
    await scanner.init(dbDir: env.db);
    final info = await scanner.signatureInfo();
    expect(info.signatureCount, 1);
    await File(p.join(env.files, 'eicar.com')).writeAsString(eicar);
    await File(p.join(env.files, 'clean.txt')).writeAsString('hello');

    final events = await scanner.scan(ScanRequest(type: ScanType.custom, paths: [env.files])).toList();
    final threats = events.whereType<ScanThreat>().toList();
    expect(threats, hasLength(1));
    expect(threats.single.threatName, startsWith('KTR.Test.EICAR'));
    final done = events.last as ScanDone;
    expect(done.outcome, ScanOutcome.completed);
    expect(done.counters.filesScanned, 2);

    // A second scan is answered from the cache for the clean file.
    final again = await scanner.scan(ScanRequest(type: ScanType.custom, paths: [env.files])).toList();
    expect((again.last as ScanDone).counters.filesCached, 1);
  });

  test('quarantine and restore go through the agent; bad paths are refused', () async {
    final scanner = AgentScannerService(sup);
    await scanner.init(dbDir: env.db);
    final vault = AgentVaultService(sup);
    final file = File(p.join(env.files, 'eicar.com'))..writeAsStringSync(eicar);
    final entry = await vault.quarantine(file.path);
    expect(file.existsSync(), isFalse);
    expect(entry.sha256, hasLength(64));
    expect(File(p.join(env.data, 'quarantine', entry.name)).existsSync(), isTrue);

    await vault.restore(entry.name, file.path);
    expect(file.readAsStringSync(), eicar);

    expect(() => vault.quarantine('relative/path'), throwsA(isA<ScannerException>()));
    expect(() => vault.restore('../../etc/passwd', p.join(env.files, 'x')), throwsA(isA<ScannerException>()));
    final entry2 = await vault.quarantine(file.path);
    file.writeAsStringSync('in the way');
    expect(() => vault.restore(entry2.name, file.path), throwsA(isA<RestoreDestinationException>()));
    await vault.delete(entry2.name);
    await vault.delete(entry2.name); // missing is fine
  });

  test('rejects connections without the token, while a client is connected', () async {
    await sup.connection(timeout: const Duration(seconds: 10));
    final ep = AgentEndpoint.read(env.data)!;
    if (!Platform.isWindows) {
      final mode = File(p.join(env.data, AgentEndpoint.fileName)).statSync().mode & 0x1ff;
      expect(mode, 0x180, reason: 'agent.json must be 0600');
    }
    await expectLater(
      AgentConnection.connect(ep.port, 'f' * 64, timeout: const Duration(seconds: 2)),
      throwsA(anything),
    );
    // A first message other than hello gets no reply: the agent hangs up.
    final raw = await Socket.connect(InternetAddress.loopbackIPv4, ep.port);
    final got = <int>[];
    final closed = Completer<void>();
    raw.listen(
      got.addAll,
      onError: (Object _) => closed.isCompleted ? null : closed.complete(),
      onDone: () => closed.isCompleted ? null : closed.complete(),
    );
    raw.write(
      '${jsonEncode({
        'id': 1,
        'cmd': 'scan',
        'paths': ['/'],
      })}\n',
    );
    // A reset can surface on the write side instead of the read stream.
    unawaited(
      raw.done.then((_) {}, onError: (Object _) {}).whenComplete(() => closed.isCompleted ? null : closed.complete()),
    );
    await closed.future.timeout(const Duration(seconds: 3));
    expect(got, isEmpty);
    raw.destroy();
  });

  test('real-time protection detects EICAR and keeps events while the UI is away', () async {
    final scanner = AgentScannerService(sup);
    await scanner.init(dbDir: env.db);
    final protection = AgentProtectionService(sup);
    final threats = <ProtectionThreat>[];
    final sub = protection.events.listen((e) {
      if (e is ProtectionThreat) threats.add(e);
    });
    await protection.start(
      ProtectionConfig(
        folders: [env.files],
        settle: const Duration(milliseconds: 300),
        quarantineDir: p.join(env.data, 'quarantine'),
      ),
    );
    await File(p.join(env.files, 'live.com')).writeAsString(eicar);
    final deadline = DateTime.now().add(const Duration(seconds: 8));
    while (threats.isEmpty && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(threats, hasLength(1));
    expect(threats.single.vaultEntry, isNotNull, reason: 'auto-quarantine happens in the agent');
    await sub.cancel();
    await protection.dispose();

    // The UI goes away; the agent keeps watching.
    await sup.stop();
    await File(p.join(env.files, 'while_closed.com')).writeAsString(eicar);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(File(p.join(env.files, 'while_closed.com')).existsSync(), isFalse, reason: 'quarantined without a UI');

    // The next UI receives what happened meanwhile.
    sup = env.supervisor()..start();
    final protection2 = AgentProtectionService(sup);
    final replayed = <ProtectionThreat>[];
    final sub2 = protection2.events.listen((e) {
      if (e is ProtectionThreat) replayed.add(e);
    });
    await sup.connection(timeout: const Duration(seconds: 10));
    final until = DateTime.now().add(const Duration(seconds: 5));
    while (replayed.isEmpty && DateTime.now().isBefore(until)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(replayed.map((t) => p.basename(t.path)), contains('while_closed.com'));
    await sub2.cancel();
    await protection2.dispose();
  });

  test('DoD: killing hs-agent shows "restarting" and it is back within seconds', () async {
    final scanner = AgentScannerService(sup);
    await scanner.init(dbDir: env.db);
    final protection = AgentProtectionService(sup);
    await protection.start(ProtectionConfig(folders: [env.files], settle: const Duration(milliseconds: 300)));
    final pid = env.agentPid()!;

    final seen = <AgentState>[];
    final sub = sup.statuses.listen((s) => seen.add(s.state));
    final killedAt = DateTime.now();
    Process.killPid(pid, ProcessSignal.sigkill);

    await _waitFor(sup, AgentState.restarting, const Duration(seconds: 5));
    await _waitFor(sup, AgentState.ready, const Duration(seconds: 10));
    final took = DateTime.now().difference(killedAt);
    expect(seen.first, AgentState.restarting);
    expect(took, lessThan(const Duration(seconds: 10)));
    expect(env.agentPid(), isNot(pid));
    expect(sup.status.restarts, 1);

    // The new agent restored the watcher by itself and scans work again.
    await scanner.init(dbDir: env.db);
    final info = await sup.request('info');
    expect(info['watching'], isTrue);
    await File(p.join(env.files, 'after.com')).writeAsString(eicar);
    final events = await scanner.scan(ScanRequest(type: ScanType.custom, paths: [env.files])).toList();
    expect(events.whereType<ScanThreat>(), isNotEmpty);
    await sub.cancel();
    await protection.dispose();
    final crashLog = File(p.join(env.data, 'logs', 'agent-supervisor.log')).readAsStringSync();
    expect(crashLog, contains('lost the connection'));
  });

  test('a scan in flight fails cleanly when the agent dies', () async {
    final scanner = AgentScannerService(sup);
    await scanner.init(dbDir: env.db);
    for (var i = 0; i < 3000; i++) {
      File(p.join(env.files, 'f$i.txt')).writeAsStringSync('file $i ' * 50);
    }
    final events = <ScanEvent>[];
    final done = Completer<void>();
    scanner.scan(ScanRequest(type: ScanType.custom, paths: [env.files])).listen(events.add, onDone: done.complete);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    Process.killPid(env.agentPid()!, ProcessSignal.sigkill);
    await done.future.timeout(const Duration(seconds: 10));
    final last = events.last as ScanDone;
    // Either it finished before the kill landed, or it reports the failure.
    if (last.outcome != ScanOutcome.completed) {
      expect(last.outcome, ScanOutcome.failed);
      expect(last.errorMessage, contains('stopped unexpectedly'));
    }
    await _waitFor(sup, AgentState.ready, const Duration(seconds: 10));
  }, skip: Platform.isWindows ? 'SIGKILL' : null);
}
