import 'package:drift/drift.dart';

import '../models/history_models.dart';
import '../models/scan_models.dart';
import 'database.dart';

/// Scans and their detections.
class HistoryRepository {
  HistoryRepository(this._db);

  final AppDatabase _db;

  static int _ms(DateTime t) => t.millisecondsSinceEpoch;
  static DateTime _time(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

  /// Records a scan that just started; returns its id.
  Future<int> startScan(ScanRequest request, DateTime at, {String? dbVersion}) {
    return _db
        .into(_db.scans)
        .insert(
          ScansCompanion.insert(
            type: request.type.name,
            target: Value(request.paths.join('\n')),
            startedAt: _ms(at),
            status: ScanRecordStatus.running.name,
            dbVersion: Value(dbVersion),
          ),
        );
  }

  Future<void> finishScan(
    int id, {
    required ScanRecordStatus status,
    required ScanCounters counters,
    required DateTime at,
    String? dbVersion,
  }) async {
    await (_db.update(_db.scans)..where((s) => s.id.equals(id))).write(
      ScansCompanion(
        status: Value(status.name),
        finishedAt: Value(_ms(at)),
        filesScanned: Value(counters.filesScanned),
        bytesScanned: Value(counters.bytesScanned),
        threatsFound: Value(counters.threatsFound),
        errors: Value(counters.errors),
        dbVersion: dbVersion == null ? const Value.absent() : Value(dbVersion),
      ),
    );
  }

  /// Running totals for a long-lived (real-time) scan row.
  Future<void> updateCounters(int id, ScanCounters counters) async {
    await (_db.update(_db.scans)..where((s) => s.id.equals(id))).write(
      ScansCompanion(
        filesScanned: Value(counters.filesScanned),
        bytesScanned: Value(counters.bytesScanned),
        threatsFound: Value(counters.threatsFound),
        errors: Value(counters.errors),
      ),
    );
  }

  /// Rows left "running" by a crash or forced quit: scans become failed,
  /// real-time sessions simply end.
  Future<void> closeInterruptedScans(DateTime at) async {
    final running = _db.scans.status.equals(ScanRecordStatus.running.name);
    final realtime = _db.scans.type.equals(ScanType.realtime.name);
    await (_db.update(_db.scans)..where((_) => running & realtime)).write(
      ScansCompanion(status: Value(ScanRecordStatus.done.name), finishedAt: Value(_ms(at))),
    );
    await (_db.update(_db.scans)..where((_) => running & realtime.not())).write(
      ScansCompanion(status: Value(ScanRecordStatus.failed.name), finishedAt: Value(_ms(at))),
    );
  }

  Future<int> addDetection({
    required int? scanId,
    required String path,
    required String threatName,
    required DateTime at,
    String? sha256,
    DetectionAction action = DetectionAction.none,
    DetectionSource source = DetectionSource.clamav,
    Severity severity = Severity.threat,
  }) {
    return _db
        .into(_db.detections)
        .insert(
          DetectionsCompanion.insert(
            scanId: Value(scanId),
            path: path,
            threatName: threatName,
            detectedAt: _ms(at),
            sha256: Value(sha256),
            action: Value(action.name),
            source: Value(source.dbName),
            severity: Value(severity.name),
          ),
        );
  }

  Future<void> setDetectionAction(int id, DetectionAction action, {String? sha256}) async {
    await (_db.update(_db.detections)..where((d) => d.id.equals(id))).write(
      DetectionsCompanion(action: Value(action.name), sha256: sha256 == null ? const Value.absent() : Value(sha256)),
    );
  }

  Stream<List<ScanRecord>> watchScans({int limit = 200}) {
    final q = _db.select(_db.scans)
      ..orderBy([(s) => OrderingTerm.desc(s.startedAt), (s) => OrderingTerm.desc(s.id)])
      ..limit(limit);
    return q.watch().map((rows) => rows.map(_scan).toList());
  }

  Stream<ScanRecord?> watchScan(int id) => (_db.select(
    _db.scans,
  )..where((s) => s.id.equals(id))).watchSingleOrNull().map((r) => r == null ? null : _scan(r));

  Future<List<ScanRecord>> scans({int limit = 200}) => watchScans(limit: limit).first;

  Stream<List<DetectionRecord>> watchDetections(int scanId) {
    final q = _db.select(_db.detections)
      ..where((d) => d.scanId.equals(scanId))
      ..orderBy([(d) => OrderingTerm.asc(d.id)]);
    return q.watch().map((rows) => rows.map(_detection).toList());
  }

  /// Most recent findings of real-time protection.
  Stream<List<DetectionRecord>> watchRecentRealtimeDetections({int limit = 5}) {
    final q = _db.select(_db.detections).join([innerJoin(_db.scans, _db.scans.id.equalsExp(_db.detections.scanId))])
      ..where(_db.scans.type.equals(ScanType.realtime.name))
      ..orderBy([OrderingTerm.desc(_db.detections.detectedAt), OrderingTerm.desc(_db.detections.id)])
      ..limit(limit);
    return q.watch().map((rows) => rows.map((r) => _detection(r.readTable(_db.detections))).toList());
  }

  /// The newest finished manual or scheduled scan.
  Stream<ScanRecord?> watchLastScan() {
    final q = _db.select(_db.scans)
      ..where((s) => s.type.equals(ScanType.realtime.name).not() & s.status.equals(ScanRecordStatus.running.name).not())
      ..orderBy([(s) => OrderingTerm.desc(s.startedAt), (s) => OrderingTerm.desc(s.id)])
      ..limit(1);
    return q.watch().map((rows) => rows.isEmpty ? null : _scan(rows.first));
  }

  /// Totals since [since] (Phase 10 dashboard statistics).
  Stream<UsageStats> watchStatsSince(DateTime since) {
    final ms = since.millisecondsSinceEpoch;
    return _db
        .customSelect(
          'SELECT '
          '(SELECT COALESCE(SUM(files_scanned), 0) FROM scans WHERE started_at >= ?1) AS files, '
          "(SELECT COUNT(*) FROM scans WHERE started_at >= ?1 AND type != 'realtime') AS scans, "
          "(SELECT COUNT(*) FROM detections WHERE detected_at >= ?1 AND severity = 'threat') AS threats, "
          "(SELECT COUNT(*) FROM detections WHERE detected_at >= ?1 AND action IN ('quarantined', 'deleted')) AS blocked",
          variables: [Variable.withInt(ms)],
          readsFrom: {_db.scans, _db.detections},
        )
        .watchSingle()
        .map(
          (r) => UsageStats(
            filesScanned: r.read<int>('files'),
            scans: r.read<int>('scans'),
            threats: r.read<int>('threats'),
            blocked: r.read<int>('blocked'),
          ),
        );
  }

  /// One finding by id (threat details page).
  Stream<DetectionRecord?> watchDetection(int id) => (_db.select(
    _db.detections,
  )..where((d) => d.id.equals(id))).watchSingleOrNull().map((r) => r == null ? null : _detection(r));

  /// Scans with their findings, newest first (reports).
  Future<List<(ScanRecord, List<DetectionRecord>)>> reportRows({int limit = 1000}) async {
    final scans = await this.scans(limit: limit);
    if (scans.isEmpty) return const [];
    final ids = scans.map((s) => s.id).toList();
    final rows =
        await (_db.select(_db.detections)
              ..where((d) => d.scanId.isIn(ids))
              ..orderBy([(d) => OrderingTerm.asc(d.id)]))
            .get();
    final byScan = <int, List<DetectionRecord>>{};
    for (final r in rows) {
      byScan.putIfAbsent(r.scanId!, () => []).add(_detection(r));
    }
    return [for (final s in scans) (s, byScan[s.id] ?? const <DetectionRecord>[])];
  }

  static ScanRecord _scan(ScanRow r) => ScanRecord(
    id: r.id,
    type: ScanType.parse(r.type),
    targets: (r.target ?? '').split('\n').where((s) => s.isNotEmpty).toList(),
    startedAt: _time(r.startedAt),
    finishedAt: r.finishedAt == null ? null : _time(r.finishedAt!),
    status: ScanRecordStatus.parse(r.status),
    counters: ScanCounters(
      filesScanned: r.filesScanned,
      bytesScanned: r.bytesScanned,
      threatsFound: r.threatsFound,
      errors: r.errors,
    ),
    dbVersion: r.dbVersion,
  );

  static DetectionRecord _detection(DetectionRow r) => DetectionRecord(
    id: r.id,
    scanId: r.scanId,
    path: r.path,
    threatName: r.threatName,
    detectedAt: _time(r.detectedAt),
    sha256: r.sha256,
    action: DetectionAction.parse(r.action),
    source: r.source,
    severity: r.severity,
  );
}
