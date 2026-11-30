import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' show Database;

part 'database.g.dart';

// Schema from ROADMAP §7. Times are unix milliseconds. Regenerate after
// changes with: dart run build_runner build --delete-conflicting-outputs

/// One row per scan (manual, scheduled, or a real-time protection session).
@DataClassName('ScanRow')
class Scans extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get type => text()(); // quick | full | custom | scheduled | realtime
  TextColumn get target => text().nullable()(); // folders, newline-separated
  IntColumn get startedAt => integer()();
  IntColumn get finishedAt => integer().nullable()();
  TextColumn get status => text()(); // running | done | cancelled | failed
  IntColumn get filesScanned => integer().withDefault(const Constant(0))();
  IntColumn get bytesScanned => integer().withDefault(const Constant(0))();
  IntColumn get threatsFound => integer().withDefault(const Constant(0))();
  IntColumn get errors => integer().withDefault(const Constant(0))();
  TextColumn get dbVersion => text().nullable()();
}

/// One row per threat or suspicious finding.
@DataClassName('DetectionRow')
class Detections extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get scanId => integer().nullable().references(Scans, #id, onDelete: KeyAction.cascade)();
  TextColumn get path => text()();
  TextColumn get sha256 => text().nullable()();
  TextColumn get threatName => text()();
  TextColumn get source => text().withDefault(const Constant('clamav'))(); // clamav | yara | hashlist | ...
  TextColumn get severity => text().withDefault(const Constant('threat'))(); // threat | suspicious
  TextColumn get action => text().nullable()(); // none | quarantined | deleted | ignored
  IntColumn get detectedAt => integer()();
}

/// Files currently or previously in quarantine.
@DataClassName('QuarantineRow')
class QuarantineItems extends Table {
  @override
  String get tableName => 'quarantine';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get detectionId => integer().nullable().references(Detections, #id, onDelete: KeyAction.setNull)();
  TextColumn get vaultName => text().unique()();
  TextColumn get originalPath => text()();
  TextColumn get sha256 => text()();
  TextColumn get threatName => text()();
  IntColumn get size => integer()();
  IntColumn get quarantinedAt => integer()();
  IntColumn get restoredAt => integer().nullable()();
  IntColumn get deletedAt => integer().nullable()();
}

/// Exclusions and "always ignore" items.
@DataClassName('ExclusionRow')
class Exclusions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get kind => text()(); // path | sha256 | threat_name
  TextColumn get value => text()();
  IntColumn get createdAt => integer()();
}

@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()(); // JSON

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(tables: [Scans, Detections, QuarantineItems, Exclusions, Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// The app database in WAL mode, so the Phase 8 agent process can share it.
  factory AppDatabase.open(String file) {
    return AppDatabase(NativeDatabase.createInBackground(File(file), setup: _setup));
  }

  /// In-memory database for tests.
  factory AppDatabase.memory() => AppDatabase(NativeDatabase.memory(setup: _setup));

  static void _setup(Database db) {
    db.execute('PRAGMA journal_mode = WAL');
    db.execute('PRAGMA foreign_keys = ON');
    db.execute('PRAGMA busy_timeout = 5000');
  }

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement('CREATE INDEX IF NOT EXISTS detections_scan ON detections (scan_id)');
      await customStatement('CREATE INDEX IF NOT EXISTS scans_started ON scans (started_at)');
    },
  );
}
