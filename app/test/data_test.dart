import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/data/database.dart';
import 'package:killingtherats/data/history_repository.dart';
import 'package:killingtherats/data/quarantine_repository.dart';
import 'package:killingtherats/data/settings_repository.dart';
import 'package:killingtherats/models/history_models.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/fake_scanner_service.dart';
import 'package:killingtherats/services/quarantine_service.dart';
import 'package:killingtherats/services/scanner_service.dart';

import 'helpers.dart';

void main() {
  late AppDatabase db;
  late HistoryRepository history;
  late QuarantineRepository quarantine;
  late SettingsRepository settings;

  setUp(() {
    db = AppDatabase.memory();
    history = HistoryRepository(db);
    quarantine = QuarantineRepository(db);
    settings = SettingsRepository(db);
  });
  tearDown(() => db.close());

  group('database', () {
    test('runs in WAL mode with foreign keys on', () async {
      final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
      expect(fk.data.values.single, 1);
      // In-memory databases report "memory"; files report "wal".
      final mode = await db.customSelect('PRAGMA journal_mode').getSingle();
      expect(mode.data.values.single, anyOf('wal', 'memory'));
    });
  });

  group('HistoryRepository', () {
    test('records a scan from start to finish, newest first', () async {
      const req = ScanRequest(type: ScanType.quick, paths: ['/a', '/b']);
      final first = await history.startScan(req, fixedNow);
      final second = await history.startScan(req, fixedNow.add(const Duration(minutes: 5)));
      await history.finishScan(
        first,
        status: ScanRecordStatus.done,
        counters: const ScanCounters(filesScanned: 10, bytesScanned: 2048, threatsFound: 1, errors: 2),
        at: fixedNow.add(const Duration(minutes: 1)),
        dbVersion: '27000',
      );
      final scans = await history.scans();
      expect(scans.map((s) => s.id), [second, first]);
      final s = scans.last;
      expect(s.type, ScanType.quick);
      expect(s.targets, ['/a', '/b']);
      expect(s.status, ScanRecordStatus.done);
      expect(s.counters.filesScanned, 10);
      expect(s.counters.errors, 2);
      expect(s.duration, const Duration(minutes: 1));
      expect(s.dbVersion, '27000');
      expect(scans.first.status, ScanRecordStatus.running);
    });

    test('interrupted scans become failed; real-time sessions just end', () async {
      await history.startScan(const ScanRequest(type: ScanType.full, paths: ['/']), fixedNow);
      await history.startScan(const ScanRequest(type: ScanType.realtime, paths: ['/d']), fixedNow);
      await history.closeInterruptedScans(fixedNow.add(const Duration(hours: 1)));
      final byType = {for (final s in await history.scans()) s.type: s.status};
      expect(byType[ScanType.full], ScanRecordStatus.failed);
      expect(byType[ScanType.realtime], ScanRecordStatus.done);
    });

    test('detections, actions, and the recent real-time list', () async {
      final manual = await history.startScan(const ScanRequest(type: ScanType.custom, paths: ['/x']), fixedNow);
      final rt = await history.startScan(const ScanRequest(type: ScanType.realtime, paths: ['/d']), fixedNow);
      final d1 = await history.addDetection(scanId: manual, path: '/x/a', threatName: 'A', at: fixedNow);
      await history.addDetection(scanId: rt, path: '/d/b', threatName: 'B', at: fixedNow);
      await history.addDetection(
        scanId: rt,
        path: '/d/c',
        threatName: 'C',
        at: fixedNow.add(const Duration(seconds: 1)),
        action: DetectionAction.quarantined,
        sha256: 'ff',
      );
      await history.setDetectionAction(d1, DetectionAction.deleted);

      expect((await history.watchDetections(manual).first).single.action, DetectionAction.deleted);
      final recent = await history.watchRecentRealtimeDetections().first;
      expect(recent.map((d) => d.path), ['/d/c', '/d/b']);
      expect(recent.first.action, DetectionAction.quarantined);
      expect(recent.first.sha256, 'ff');
    });

    test('last scan ignores running scans and real-time sessions', () async {
      expect(await history.watchLastScan().first, isNull);
      final id = await history.startScan(const ScanRequest(type: ScanType.quick, paths: ['/']), fixedNow);
      await history.startScan(const ScanRequest(type: ScanType.realtime, paths: ['/d']), fixedNow);
      expect(await history.watchLastScan().first, isNull);
      await history.finishScan(id, status: ScanRecordStatus.done, counters: ScanCounters.zero, at: fixedNow);
      expect((await history.watchLastScan().first)!.id, id);
    });
  });

  group('SettingsRepository', () {
    test('defaults when nothing is stored', () async {
      final s = await settings.load();
      expect(s.onboardingDone, isFalse);
      expect(s.updateIntervalHours, 4);
      expect(s.protectionEnabled, isTrue);
      expect(s.watchedFolders, isNull);
      expect(s.schedule.frequency, ScheduleFrequency.off);
    });

    test('round-trips every setting and keeps exclusions in their own table', () async {
      const s = AppSettings(
        theme: ThemePreference.dark,
        onboardingDone: true,
        exclusions: ['/big/vm', '/media'],
        maxFileSizeMb: 250,
        updateIntervalHours: 6,
        startAtLogin: false,
        closeToTray: false,
        notifications: false,
        schedule: ScanSchedule(frequency: ScheduleFrequency.weekly, weekday: 3, hour: 9, minute: 30),
        protectionEnabled: false,
        watchedFolders: ['/Users/me/Downloads'],
        protectionAction: ProtectionAction.quarantine,
      );
      await settings.save(s);
      final loaded = await settings.load();
      expect(loaded.toMap(), s.toMap());
      expect(loaded.exclusions, s.exclusions);
      final rows = await db.select(db.exclusions).get();
      expect(rows.map((r) => r.kind).toSet(), {'path'});

      await settings.save(loaded.copyWith(exclusions: ['/media', '/new']));
      expect((await settings.load()).exclusions, ['/media', '/new']);
    });

    test('state values are separate from preferences', () async {
      await settings.writeState('x', {'a': 1});
      expect(await settings.readState('x'), {'a': 1});
      expect(await settings.readState('missing'), isEmpty);
      expect((await settings.load()).onboardingDone, isFalse);
    });
  });

  group('QuarantineService', () {
    late FakeVaultService vault;
    late QuarantineService service;
    var folders = <String>{'/Users/me/Downloads'};

    setUp(() {
      vault = FakeVaultService();
      folders = {'/Users/me/Downloads'};
      service = QuarantineService(
        vault: vault,
        repository: quarantine,
        history: history,
        clock: () => fixedNow,
        folderExists: folders.contains,
        fileSize: (_) => 68,
      );
    });

    test('quarantine stores the item and marks the detection', () async {
      final scan = await history.startScan(const ScanRequest(type: ScanType.quick, paths: ['/']), fixedNow);
      final det = await history.addDetection(
        scanId: scan,
        path: '/Users/me/Downloads/x.exe',
        threatName: 'Win.Test',
        at: fixedNow,
      );
      final item = await service.quarantine(
        path: '/Users/me/Downloads/x.exe',
        threatName: 'Win.Test',
        detectionId: det,
      );
      expect(item.size, 68);
      expect(item.sha256, hasLength(64));
      final active = await service.watchItems().first;
      expect(active.single.vaultName, item.vaultName);
      final d = (await history.watchDetections(scan).first).single;
      expect(d.action, DetectionAction.quarantined);
      expect(d.sha256, item.sha256);
    });

    test('restore puts it back and removes it from the list', () async {
      final item = await service.quarantine(path: '/Users/me/Downloads/x.exe', threatName: 'T');
      await service.restore(item);
      expect(vault.restored[item.vaultName], '/Users/me/Downloads/x.exe');
      expect(await service.watchItems().first, isEmpty);
    });

    test('restore asks for another place when the file exists or the folder is gone', () async {
      final item = await service.quarantine(path: '/Users/me/Downloads/x.exe', threatName: 'T');
      vault.occupied.add('/Users/me/Downloads/x.exe');
      await expectLater(
        service.restore(item),
        throwsA(isA<RestoreDestinationException>().having((e) => e.conflict, 'c', RestoreConflict.fileExists)),
      );
      folders.clear();
      await expectLater(
        service.restore(item),
        throwsA(isA<RestoreDestinationException>().having((e) => e.conflict, 'c', RestoreConflict.folderMissing)),
      );
      folders.add('/Users/me/Desktop');
      await service.restore(item, destination: '/Users/me/Desktop/x.exe');
      expect(vault.restored[item.vaultName], '/Users/me/Desktop/x.exe');
    });

    test('delete permanently removes the vault item', () async {
      final item = await service.quarantine(path: '/Users/me/Downloads/x.exe', threatName: 'T');
      await service.deletePermanently(item);
      expect(vault.vaultDeleted, [item.vaultName]);
      expect(await service.watchItems().first, isEmpty);
    });
  });
}
