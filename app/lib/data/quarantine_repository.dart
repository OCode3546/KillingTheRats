import 'package:drift/drift.dart';

import '../models/history_models.dart';
import 'database.dart';

/// Index of the quarantine vault: what each random vault name used to be.
class QuarantineRepository {
  QuarantineRepository(this._db);

  final AppDatabase _db;

  Future<QuarantineItem> add({
    required String vaultName,
    required String originalPath,
    required String sha256,
    required String threatName,
    required int size,
    required DateTime at,
    int? detectionId,
  }) async {
    final id = await _db
        .into(_db.quarantineItems)
        .insert(
          QuarantineItemsCompanion.insert(
            vaultName: vaultName,
            originalPath: originalPath,
            sha256: sha256,
            threatName: threatName,
            size: size,
            quarantinedAt: at.millisecondsSinceEpoch,
            detectionId: Value(detectionId),
          ),
        );
    return QuarantineItem(
      id: id,
      detectionId: detectionId,
      vaultName: vaultName,
      originalPath: originalPath,
      sha256: sha256,
      threatName: threatName,
      size: size,
      quarantinedAt: DateTime.fromMillisecondsSinceEpoch(at.millisecondsSinceEpoch, isUtc: true),
    );
  }

  /// Items still in the vault, newest first.
  Stream<List<QuarantineItem>> watchActive() {
    final q = _db.select(_db.quarantineItems)
      ..where((i) => i.restoredAt.isNull() & i.deletedAt.isNull())
      ..orderBy([(i) => OrderingTerm.desc(i.quarantinedAt), (i) => OrderingTerm.desc(i.id)]);
    return q.watch().map((rows) => rows.map(_item).toList());
  }

  Future<List<QuarantineItem>> active() => watchActive().first;

  Future<void> markRestored(int id, DateTime at) => _mark(id, QuarantineItemsCompanion(restoredAt: Value(_ms(at))));

  Future<void> markDeleted(int id, DateTime at) => _mark(id, QuarantineItemsCompanion(deletedAt: Value(_ms(at))));

  Future<void> _mark(int id, QuarantineItemsCompanion c) async {
    await (_db.update(_db.quarantineItems)..where((i) => i.id.equals(id))).write(c);
  }

  static int _ms(DateTime t) => t.millisecondsSinceEpoch;

  static QuarantineItem _item(QuarantineRow r) => QuarantineItem(
    id: r.id,
    detectionId: r.detectionId,
    vaultName: r.vaultName,
    originalPath: r.originalPath,
    sha256: r.sha256,
    threatName: r.threatName,
    size: r.size,
    quarantinedAt: DateTime.fromMillisecondsSinceEpoch(r.quarantinedAt, isUtc: true),
    restoredAt: r.restoredAt == null ? null : DateTime.fromMillisecondsSinceEpoch(r.restoredAt!, isUtc: true),
    deletedAt: r.deletedAt == null ? null : DateTime.fromMillisecondsSinceEpoch(r.deletedAt!, isUtc: true),
  );
}
