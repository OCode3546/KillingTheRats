// Runs FfiScannerService against a host build of the native core.
//   HS_CORE_LIB=<repo>/core/build-shared/libhs_core.dylib flutter test test/ffi_scanner_service_test.dart
// Skipped when HS_CORE_LIB is not set.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/services/ffi_scanner_service.dart';
import 'package:killingtherats/services/protection_service.dart';
import 'package:killingtherats/services/scanner_service.dart';

String eicar() =>
    r'X5O!P%@AP[4\PZX54(P^)7CC)7}$EI'
    r'CAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*';

void main() {
  final lib = Platform.environment['HS_CORE_LIB'];
  final skip = (lib == null || lib.isEmpty) ? 'HS_CORE_LIB not set' : null;

  test('scan → threat → quarantine through the real core', () async {
    final tmp = await Directory.systemTemp.createTemp('ktr_ffi_service');
    addTearDown(() => tmp.delete(recursive: true));
    final db = await Directory('${tmp.path}/db').create();
    await File('${db.path}/ktr_test.hdb').writeAsString('44d88612fea8a8f36de82e1278abb02f:68:KTR.Test.EICAR\n');
    final target = await Directory('${tmp.path}/target').create();
    final bad = File('${target.path}/eicar.com')..writeAsStringSync(eicar());
    File('${target.path}/ok.txt').writeAsStringSync('ok');

    final service = FfiScannerService();
    addTearDown(service.dispose);
    await service.init(dbDir: db.path);
    final info = await service.signatureInfo();
    expect(info.signatureCount, 1);

    final events = await service.scan(ScanRequest(type: ScanType.custom, paths: [target.path])).toList();
    final threats = events.whereType<ScanThreat>().toList();
    expect(threats.single.path, bad.path);
    final done = events.last as ScanDone;
    expect(done.outcome, ScanOutcome.completed);
    expect(done.counters.filesScanned, 2);

    final q = FfiVaultService('${tmp.path}/vault');
    final entry = await q.quarantine(bad.path);
    expect(bad.existsSync(), isFalse);
    expect(entry.sha256, hasLength(64));
    expect(File('${tmp.path}/vault/${entry.name}').existsSync(), isTrue);

    File(bad.path).writeAsStringSync('someone else');
    await expectLater(
      q.restore(entry.name, bad.path),
      throwsA(isA<RestoreDestinationException>().having((e) => e.conflict, 'conflict', RestoreConflict.fileExists)),
    );
    await q.restore(entry.name, '${target.path}/restored.com');
    expect(File('${target.path}/restored.com').readAsStringSync(), eicar());
    await q.delete(entry.name); // already gone: not an error
  }, skip: skip);

  test('real-time protection reports a threat dropped into a watched folder', () async {
    final tmp = await Directory.systemTemp.createTemp('ktr_ffi_protection');
    addTearDown(() => tmp.delete(recursive: true));
    final db = await Directory('${tmp.path}/db').create();
    await File('${db.path}/ktr_test.hdb').writeAsString('44d88612fea8a8f36de82e1278abb02f:68:KTR.Test.EICAR\n');
    final watched = Directory((await Directory('${tmp.path}/Downloads').create()).resolveSymbolicLinksSync());

    final scanner = FfiScannerService();
    addTearDown(scanner.dispose);
    await scanner.init(dbDir: db.path);
    final protection = FfiProtectionService(scanner);
    await protection.start(
      ProtectionConfig(
        folders: [watched.path],
        quarantineDir: '${tmp.path}/vault',
        settle: const Duration(milliseconds: 400),
      ),
    );
    expect(protection.isRunning, isTrue);
    final threat = protection.events.firstWhere((e) => e is ProtectionThreat);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    File('${watched.path}/setup.exe').writeAsStringSync(eicar());
    final e = await threat.timeout(const Duration(seconds: 5)) as ProtectionThreat;
    expect(e.path, '${watched.path}/setup.exe');
    expect(e.vaultEntry, isNotNull);
    expect(File('${watched.path}/setup.exe').existsSync(), isFalse);
    await protection.stop();
    expect(protection.isRunning, isFalse);
  }, skip: skip);

  test('missing signatures map to ScannerErrorKind.signaturesMissing', () async {
    final tmp = await Directory.systemTemp.createTemp('ktr_ffi_service_empty');
    addTearDown(() => tmp.delete(recursive: true));
    final service = FfiScannerService();
    await expectLater(
      service.init(dbDir: tmp.path),
      throwsA(isA<ScannerException>().having((e) => e.kind, 'kind', ScannerErrorKind.signaturesMissing)),
    );
  }, skip: skip);
}
