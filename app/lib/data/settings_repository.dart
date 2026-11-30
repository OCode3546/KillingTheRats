import 'dart:convert';

import 'package:drift/drift.dart';

import '../models/settings.dart';
import 'database.dart';

/// Preferences (key → JSON in `settings`) and path exclusions (`exclusions`).
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  Future<AppSettings> load() async {
    final rows = await _db.select(_db.settings).get();
    final map = <String, Object?>{};
    for (final r in rows) {
      try {
        map[r.key] = jsonDecode(r.value);
      } on FormatException {
        // Ignore a corrupt value; the default applies.
      }
    }
    final excl =
        await (_db.select(_db.exclusions)
              ..where((e) => e.kind.equals('path'))
              ..orderBy([(e) => OrderingTerm.asc(e.id)]))
            .get();
    return AppSettings.fromMap(map, exclusions: excl.map((e) => e.value).toList());
  }

  Future<void> save(AppSettings s, {DateTime? now}) async {
    await _db.transaction(() async {
      for (final e in s.toMap().entries) {
        await _db
            .into(_db.settings)
            .insertOnConflictUpdate(SettingsCompanion.insert(key: e.key, value: jsonEncode(e.value)));
      }
      final current = await (_db.select(_db.exclusions)..where((e) => e.kind.equals('path'))).get();
      final have = current.map((e) => e.value).toSet();
      final want = s.exclusions.toSet();
      await (_db.delete(
        _db.exclusions,
      )..where((e) => e.kind.equals('path') & e.value.isIn(have.difference(want)))).go();
      final at = (now ?? DateTime.now()).millisecondsSinceEpoch;
      for (final v in s.exclusions.where((v) => !have.contains(v))) {
        await _db.into(_db.exclusions).insert(ExclusionsCompanion.insert(kind: 'path', value: v, createdAt: at));
      }
    });
  }

  /// Small app state that isn't a preference (update and schedule status).
  Future<Map<String, Object?>> readState(String key) async {
    final row = await (_db.select(_db.settings)..where((s) => s.key.equals('state.$key'))).getSingleOrNull();
    if (row == null) return const {};
    try {
      final v = jsonDecode(row.value);
      return v is Map<String, Object?> ? v : const {};
    } on FormatException {
      return const {};
    }
  }

  Future<void> writeState(String key, Map<String, Object?> value) async {
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(SettingsCompanion.insert(key: 'state.$key', value: jsonEncode(value)));
  }
}
