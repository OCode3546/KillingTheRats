// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $ScansTable extends Scans with TableInfo<$ScansTable, ScanRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScansTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetMeta = const VerificationMeta('target');
  @override
  late final GeneratedColumn<String> target = GeneratedColumn<String>(
    'target',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta('startedAt');
  @override
  late final GeneratedColumn<int> startedAt = GeneratedColumn<int>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _finishedAtMeta = const VerificationMeta('finishedAt');
  @override
  late final GeneratedColumn<int> finishedAt = GeneratedColumn<int>(
    'finished_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filesScannedMeta = const VerificationMeta('filesScanned');
  @override
  late final GeneratedColumn<int> filesScanned = GeneratedColumn<int>(
    'files_scanned',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bytesScannedMeta = const VerificationMeta('bytesScanned');
  @override
  late final GeneratedColumn<int> bytesScanned = GeneratedColumn<int>(
    'bytes_scanned',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _threatsFoundMeta = const VerificationMeta('threatsFound');
  @override
  late final GeneratedColumn<int> threatsFound = GeneratedColumn<int>(
    'threats_found',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _errorsMeta = const VerificationMeta('errors');
  @override
  late final GeneratedColumn<int> errors = GeneratedColumn<int>(
    'errors',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _dbVersionMeta = const VerificationMeta('dbVersion');
  @override
  late final GeneratedColumn<String> dbVersion = GeneratedColumn<String>(
    'db_version',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    type,
    target,
    startedAt,
    finishedAt,
    status,
    filesScanned,
    bytesScanned,
    threatsFound,
    errors,
    dbVersion,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'scans';
  @override
  VerificationContext validateIntegrity(Insertable<ScanRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('type')) {
      context.handle(_typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('target')) {
      context.handle(_targetMeta, target.isAcceptableOrUnknown(data['target']!, _targetMeta));
    }
    if (data.containsKey('started_at')) {
      context.handle(_startedAtMeta, startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta));
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('finished_at')) {
      context.handle(_finishedAtMeta, finishedAt.isAcceptableOrUnknown(data['finished_at']!, _finishedAtMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta, status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('files_scanned')) {
      context.handle(_filesScannedMeta, filesScanned.isAcceptableOrUnknown(data['files_scanned']!, _filesScannedMeta));
    }
    if (data.containsKey('bytes_scanned')) {
      context.handle(_bytesScannedMeta, bytesScanned.isAcceptableOrUnknown(data['bytes_scanned']!, _bytesScannedMeta));
    }
    if (data.containsKey('threats_found')) {
      context.handle(_threatsFoundMeta, threatsFound.isAcceptableOrUnknown(data['threats_found']!, _threatsFoundMeta));
    }
    if (data.containsKey('errors')) {
      context.handle(_errorsMeta, errors.isAcceptableOrUnknown(data['errors']!, _errorsMeta));
    }
    if (data.containsKey('db_version')) {
      context.handle(_dbVersionMeta, dbVersion.isAcceptableOrUnknown(data['db_version']!, _dbVersionMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScanRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScanRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      type: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      target: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}target']),
      startedAt: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}started_at'])!,
      finishedAt: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}finished_at']),
      status: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      filesScanned: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}files_scanned'])!,
      bytesScanned: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}bytes_scanned'])!,
      threatsFound: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}threats_found'])!,
      errors: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}errors'])!,
      dbVersion: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}db_version']),
    );
  }

  @override
  $ScansTable createAlias(String alias) {
    return $ScansTable(attachedDatabase, alias);
  }
}

class ScanRow extends DataClass implements Insertable<ScanRow> {
  final int id;
  final String type;
  final String? target;
  final int startedAt;
  final int? finishedAt;
  final String status;
  final int filesScanned;
  final int bytesScanned;
  final int threatsFound;
  final int errors;
  final String? dbVersion;
  const ScanRow({
    required this.id,
    required this.type,
    this.target,
    required this.startedAt,
    this.finishedAt,
    required this.status,
    required this.filesScanned,
    required this.bytesScanned,
    required this.threatsFound,
    required this.errors,
    this.dbVersion,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['type'] = Variable<String>(type);
    if (!nullToAbsent || target != null) {
      map['target'] = Variable<String>(target);
    }
    map['started_at'] = Variable<int>(startedAt);
    if (!nullToAbsent || finishedAt != null) {
      map['finished_at'] = Variable<int>(finishedAt);
    }
    map['status'] = Variable<String>(status);
    map['files_scanned'] = Variable<int>(filesScanned);
    map['bytes_scanned'] = Variable<int>(bytesScanned);
    map['threats_found'] = Variable<int>(threatsFound);
    map['errors'] = Variable<int>(errors);
    if (!nullToAbsent || dbVersion != null) {
      map['db_version'] = Variable<String>(dbVersion);
    }
    return map;
  }

  ScansCompanion toCompanion(bool nullToAbsent) {
    return ScansCompanion(
      id: Value(id),
      type: Value(type),
      target: target == null && nullToAbsent ? const Value.absent() : Value(target),
      startedAt: Value(startedAt),
      finishedAt: finishedAt == null && nullToAbsent ? const Value.absent() : Value(finishedAt),
      status: Value(status),
      filesScanned: Value(filesScanned),
      bytesScanned: Value(bytesScanned),
      threatsFound: Value(threatsFound),
      errors: Value(errors),
      dbVersion: dbVersion == null && nullToAbsent ? const Value.absent() : Value(dbVersion),
    );
  }

  factory ScanRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScanRow(
      id: serializer.fromJson<int>(json['id']),
      type: serializer.fromJson<String>(json['type']),
      target: serializer.fromJson<String?>(json['target']),
      startedAt: serializer.fromJson<int>(json['startedAt']),
      finishedAt: serializer.fromJson<int?>(json['finishedAt']),
      status: serializer.fromJson<String>(json['status']),
      filesScanned: serializer.fromJson<int>(json['filesScanned']),
      bytesScanned: serializer.fromJson<int>(json['bytesScanned']),
      threatsFound: serializer.fromJson<int>(json['threatsFound']),
      errors: serializer.fromJson<int>(json['errors']),
      dbVersion: serializer.fromJson<String?>(json['dbVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'type': serializer.toJson<String>(type),
      'target': serializer.toJson<String?>(target),
      'startedAt': serializer.toJson<int>(startedAt),
      'finishedAt': serializer.toJson<int?>(finishedAt),
      'status': serializer.toJson<String>(status),
      'filesScanned': serializer.toJson<int>(filesScanned),
      'bytesScanned': serializer.toJson<int>(bytesScanned),
      'threatsFound': serializer.toJson<int>(threatsFound),
      'errors': serializer.toJson<int>(errors),
      'dbVersion': serializer.toJson<String?>(dbVersion),
    };
  }

  ScanRow copyWith({
    int? id,
    String? type,
    Value<String?> target = const Value.absent(),
    int? startedAt,
    Value<int?> finishedAt = const Value.absent(),
    String? status,
    int? filesScanned,
    int? bytesScanned,
    int? threatsFound,
    int? errors,
    Value<String?> dbVersion = const Value.absent(),
  }) => ScanRow(
    id: id ?? this.id,
    type: type ?? this.type,
    target: target.present ? target.value : this.target,
    startedAt: startedAt ?? this.startedAt,
    finishedAt: finishedAt.present ? finishedAt.value : this.finishedAt,
    status: status ?? this.status,
    filesScanned: filesScanned ?? this.filesScanned,
    bytesScanned: bytesScanned ?? this.bytesScanned,
    threatsFound: threatsFound ?? this.threatsFound,
    errors: errors ?? this.errors,
    dbVersion: dbVersion.present ? dbVersion.value : this.dbVersion,
  );
  ScanRow copyWithCompanion(ScansCompanion data) {
    return ScanRow(
      id: data.id.present ? data.id.value : this.id,
      type: data.type.present ? data.type.value : this.type,
      target: data.target.present ? data.target.value : this.target,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      finishedAt: data.finishedAt.present ? data.finishedAt.value : this.finishedAt,
      status: data.status.present ? data.status.value : this.status,
      filesScanned: data.filesScanned.present ? data.filesScanned.value : this.filesScanned,
      bytesScanned: data.bytesScanned.present ? data.bytesScanned.value : this.bytesScanned,
      threatsFound: data.threatsFound.present ? data.threatsFound.value : this.threatsFound,
      errors: data.errors.present ? data.errors.value : this.errors,
      dbVersion: data.dbVersion.present ? data.dbVersion.value : this.dbVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScanRow(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('target: $target, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('status: $status, ')
          ..write('filesScanned: $filesScanned, ')
          ..write('bytesScanned: $bytesScanned, ')
          ..write('threatsFound: $threatsFound, ')
          ..write('errors: $errors, ')
          ..write('dbVersion: $dbVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    type,
    target,
    startedAt,
    finishedAt,
    status,
    filesScanned,
    bytesScanned,
    threatsFound,
    errors,
    dbVersion,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScanRow &&
          other.id == this.id &&
          other.type == this.type &&
          other.target == this.target &&
          other.startedAt == this.startedAt &&
          other.finishedAt == this.finishedAt &&
          other.status == this.status &&
          other.filesScanned == this.filesScanned &&
          other.bytesScanned == this.bytesScanned &&
          other.threatsFound == this.threatsFound &&
          other.errors == this.errors &&
          other.dbVersion == this.dbVersion);
}

class ScansCompanion extends UpdateCompanion<ScanRow> {
  final Value<int> id;
  final Value<String> type;
  final Value<String?> target;
  final Value<int> startedAt;
  final Value<int?> finishedAt;
  final Value<String> status;
  final Value<int> filesScanned;
  final Value<int> bytesScanned;
  final Value<int> threatsFound;
  final Value<int> errors;
  final Value<String?> dbVersion;
  const ScansCompanion({
    this.id = const Value.absent(),
    this.type = const Value.absent(),
    this.target = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.status = const Value.absent(),
    this.filesScanned = const Value.absent(),
    this.bytesScanned = const Value.absent(),
    this.threatsFound = const Value.absent(),
    this.errors = const Value.absent(),
    this.dbVersion = const Value.absent(),
  });
  ScansCompanion.insert({
    this.id = const Value.absent(),
    required String type,
    this.target = const Value.absent(),
    required int startedAt,
    this.finishedAt = const Value.absent(),
    required String status,
    this.filesScanned = const Value.absent(),
    this.bytesScanned = const Value.absent(),
    this.threatsFound = const Value.absent(),
    this.errors = const Value.absent(),
    this.dbVersion = const Value.absent(),
  }) : type = Value(type),
       startedAt = Value(startedAt),
       status = Value(status);
  static Insertable<ScanRow> custom({
    Expression<int>? id,
    Expression<String>? type,
    Expression<String>? target,
    Expression<int>? startedAt,
    Expression<int>? finishedAt,
    Expression<String>? status,
    Expression<int>? filesScanned,
    Expression<int>? bytesScanned,
    Expression<int>? threatsFound,
    Expression<int>? errors,
    Expression<String>? dbVersion,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (type != null) 'type': type,
      if (target != null) 'target': target,
      if (startedAt != null) 'started_at': startedAt,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (status != null) 'status': status,
      if (filesScanned != null) 'files_scanned': filesScanned,
      if (bytesScanned != null) 'bytes_scanned': bytesScanned,
      if (threatsFound != null) 'threats_found': threatsFound,
      if (errors != null) 'errors': errors,
      if (dbVersion != null) 'db_version': dbVersion,
    });
  }

  ScansCompanion copyWith({
    Value<int>? id,
    Value<String>? type,
    Value<String?>? target,
    Value<int>? startedAt,
    Value<int?>? finishedAt,
    Value<String>? status,
    Value<int>? filesScanned,
    Value<int>? bytesScanned,
    Value<int>? threatsFound,
    Value<int>? errors,
    Value<String?>? dbVersion,
  }) {
    return ScansCompanion(
      id: id ?? this.id,
      type: type ?? this.type,
      target: target ?? this.target,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      status: status ?? this.status,
      filesScanned: filesScanned ?? this.filesScanned,
      bytesScanned: bytesScanned ?? this.bytesScanned,
      threatsFound: threatsFound ?? this.threatsFound,
      errors: errors ?? this.errors,
      dbVersion: dbVersion ?? this.dbVersion,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (target.present) {
      map['target'] = Variable<String>(target.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<int>(startedAt.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<int>(finishedAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (filesScanned.present) {
      map['files_scanned'] = Variable<int>(filesScanned.value);
    }
    if (bytesScanned.present) {
      map['bytes_scanned'] = Variable<int>(bytesScanned.value);
    }
    if (threatsFound.present) {
      map['threats_found'] = Variable<int>(threatsFound.value);
    }
    if (errors.present) {
      map['errors'] = Variable<int>(errors.value);
    }
    if (dbVersion.present) {
      map['db_version'] = Variable<String>(dbVersion.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScansCompanion(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('target: $target, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('status: $status, ')
          ..write('filesScanned: $filesScanned, ')
          ..write('bytesScanned: $bytesScanned, ')
          ..write('threatsFound: $threatsFound, ')
          ..write('errors: $errors, ')
          ..write('dbVersion: $dbVersion')
          ..write(')'))
        .toString();
  }
}

class $DetectionsTable extends Detections with TableInfo<$DetectionsTable, DetectionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DetectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _scanIdMeta = const VerificationMeta('scanId');
  @override
  late final GeneratedColumn<int> scanId = GeneratedColumn<int>(
    'scan_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('REFERENCES scans (id) ON DELETE CASCADE'),
  );
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
    'path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _threatNameMeta = const VerificationMeta('threatName');
  @override
  late final GeneratedColumn<String> threatName = GeneratedColumn<String>(
    'threat_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('clamav'),
  );
  static const VerificationMeta _severityMeta = const VerificationMeta('severity');
  @override
  late final GeneratedColumn<String> severity = GeneratedColumn<String>(
    'severity',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('threat'),
  );
  static const VerificationMeta _actionMeta = const VerificationMeta('action');
  @override
  late final GeneratedColumn<String> action = GeneratedColumn<String>(
    'action',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _detectedAtMeta = const VerificationMeta('detectedAt');
  @override
  late final GeneratedColumn<int> detectedAt = GeneratedColumn<int>(
    'detected_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, scanId, path, sha256, threatName, source, severity, action, detectedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'detections';
  @override
  VerificationContext validateIntegrity(Insertable<DetectionRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('scan_id')) {
      context.handle(_scanIdMeta, scanId.isAcceptableOrUnknown(data['scan_id']!, _scanIdMeta));
    }
    if (data.containsKey('path')) {
      context.handle(_pathMeta, path.isAcceptableOrUnknown(data['path']!, _pathMeta));
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(_sha256Meta, sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta));
    }
    if (data.containsKey('threat_name')) {
      context.handle(_threatNameMeta, threatName.isAcceptableOrUnknown(data['threat_name']!, _threatNameMeta));
    } else if (isInserting) {
      context.missing(_threatNameMeta);
    }
    if (data.containsKey('source')) {
      context.handle(_sourceMeta, source.isAcceptableOrUnknown(data['source']!, _sourceMeta));
    }
    if (data.containsKey('severity')) {
      context.handle(_severityMeta, severity.isAcceptableOrUnknown(data['severity']!, _severityMeta));
    }
    if (data.containsKey('action')) {
      context.handle(_actionMeta, action.isAcceptableOrUnknown(data['action']!, _actionMeta));
    }
    if (data.containsKey('detected_at')) {
      context.handle(_detectedAtMeta, detectedAt.isAcceptableOrUnknown(data['detected_at']!, _detectedAtMeta));
    } else if (isInserting) {
      context.missing(_detectedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DetectionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DetectionRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      scanId: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}scan_id']),
      path: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}path'])!,
      sha256: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sha256']),
      threatName: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}threat_name'])!,
      source: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}source'])!,
      severity: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}severity'])!,
      action: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}action']),
      detectedAt: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}detected_at'])!,
    );
  }

  @override
  $DetectionsTable createAlias(String alias) {
    return $DetectionsTable(attachedDatabase, alias);
  }
}

class DetectionRow extends DataClass implements Insertable<DetectionRow> {
  final int id;
  final int? scanId;
  final String path;
  final String? sha256;
  final String threatName;
  final String source;
  final String severity;
  final String? action;
  final int detectedAt;
  const DetectionRow({
    required this.id,
    this.scanId,
    required this.path,
    this.sha256,
    required this.threatName,
    required this.source,
    required this.severity,
    this.action,
    required this.detectedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || scanId != null) {
      map['scan_id'] = Variable<int>(scanId);
    }
    map['path'] = Variable<String>(path);
    if (!nullToAbsent || sha256 != null) {
      map['sha256'] = Variable<String>(sha256);
    }
    map['threat_name'] = Variable<String>(threatName);
    map['source'] = Variable<String>(source);
    map['severity'] = Variable<String>(severity);
    if (!nullToAbsent || action != null) {
      map['action'] = Variable<String>(action);
    }
    map['detected_at'] = Variable<int>(detectedAt);
    return map;
  }

  DetectionsCompanion toCompanion(bool nullToAbsent) {
    return DetectionsCompanion(
      id: Value(id),
      scanId: scanId == null && nullToAbsent ? const Value.absent() : Value(scanId),
      path: Value(path),
      sha256: sha256 == null && nullToAbsent ? const Value.absent() : Value(sha256),
      threatName: Value(threatName),
      source: Value(source),
      severity: Value(severity),
      action: action == null && nullToAbsent ? const Value.absent() : Value(action),
      detectedAt: Value(detectedAt),
    );
  }

  factory DetectionRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DetectionRow(
      id: serializer.fromJson<int>(json['id']),
      scanId: serializer.fromJson<int?>(json['scanId']),
      path: serializer.fromJson<String>(json['path']),
      sha256: serializer.fromJson<String?>(json['sha256']),
      threatName: serializer.fromJson<String>(json['threatName']),
      source: serializer.fromJson<String>(json['source']),
      severity: serializer.fromJson<String>(json['severity']),
      action: serializer.fromJson<String?>(json['action']),
      detectedAt: serializer.fromJson<int>(json['detectedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'scanId': serializer.toJson<int?>(scanId),
      'path': serializer.toJson<String>(path),
      'sha256': serializer.toJson<String?>(sha256),
      'threatName': serializer.toJson<String>(threatName),
      'source': serializer.toJson<String>(source),
      'severity': serializer.toJson<String>(severity),
      'action': serializer.toJson<String?>(action),
      'detectedAt': serializer.toJson<int>(detectedAt),
    };
  }

  DetectionRow copyWith({
    int? id,
    Value<int?> scanId = const Value.absent(),
    String? path,
    Value<String?> sha256 = const Value.absent(),
    String? threatName,
    String? source,
    String? severity,
    Value<String?> action = const Value.absent(),
    int? detectedAt,
  }) => DetectionRow(
    id: id ?? this.id,
    scanId: scanId.present ? scanId.value : this.scanId,
    path: path ?? this.path,
    sha256: sha256.present ? sha256.value : this.sha256,
    threatName: threatName ?? this.threatName,
    source: source ?? this.source,
    severity: severity ?? this.severity,
    action: action.present ? action.value : this.action,
    detectedAt: detectedAt ?? this.detectedAt,
  );
  DetectionRow copyWithCompanion(DetectionsCompanion data) {
    return DetectionRow(
      id: data.id.present ? data.id.value : this.id,
      scanId: data.scanId.present ? data.scanId.value : this.scanId,
      path: data.path.present ? data.path.value : this.path,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      threatName: data.threatName.present ? data.threatName.value : this.threatName,
      source: data.source.present ? data.source.value : this.source,
      severity: data.severity.present ? data.severity.value : this.severity,
      action: data.action.present ? data.action.value : this.action,
      detectedAt: data.detectedAt.present ? data.detectedAt.value : this.detectedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DetectionRow(')
          ..write('id: $id, ')
          ..write('scanId: $scanId, ')
          ..write('path: $path, ')
          ..write('sha256: $sha256, ')
          ..write('threatName: $threatName, ')
          ..write('source: $source, ')
          ..write('severity: $severity, ')
          ..write('action: $action, ')
          ..write('detectedAt: $detectedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, scanId, path, sha256, threatName, source, severity, action, detectedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DetectionRow &&
          other.id == this.id &&
          other.scanId == this.scanId &&
          other.path == this.path &&
          other.sha256 == this.sha256 &&
          other.threatName == this.threatName &&
          other.source == this.source &&
          other.severity == this.severity &&
          other.action == this.action &&
          other.detectedAt == this.detectedAt);
}

class DetectionsCompanion extends UpdateCompanion<DetectionRow> {
  final Value<int> id;
  final Value<int?> scanId;
  final Value<String> path;
  final Value<String?> sha256;
  final Value<String> threatName;
  final Value<String> source;
  final Value<String> severity;
  final Value<String?> action;
  final Value<int> detectedAt;
  const DetectionsCompanion({
    this.id = const Value.absent(),
    this.scanId = const Value.absent(),
    this.path = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.threatName = const Value.absent(),
    this.source = const Value.absent(),
    this.severity = const Value.absent(),
    this.action = const Value.absent(),
    this.detectedAt = const Value.absent(),
  });
  DetectionsCompanion.insert({
    this.id = const Value.absent(),
    this.scanId = const Value.absent(),
    required String path,
    this.sha256 = const Value.absent(),
    required String threatName,
    this.source = const Value.absent(),
    this.severity = const Value.absent(),
    this.action = const Value.absent(),
    required int detectedAt,
  }) : path = Value(path),
       threatName = Value(threatName),
       detectedAt = Value(detectedAt);
  static Insertable<DetectionRow> custom({
    Expression<int>? id,
    Expression<int>? scanId,
    Expression<String>? path,
    Expression<String>? sha256,
    Expression<String>? threatName,
    Expression<String>? source,
    Expression<String>? severity,
    Expression<String>? action,
    Expression<int>? detectedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (scanId != null) 'scan_id': scanId,
      if (path != null) 'path': path,
      if (sha256 != null) 'sha256': sha256,
      if (threatName != null) 'threat_name': threatName,
      if (source != null) 'source': source,
      if (severity != null) 'severity': severity,
      if (action != null) 'action': action,
      if (detectedAt != null) 'detected_at': detectedAt,
    });
  }

  DetectionsCompanion copyWith({
    Value<int>? id,
    Value<int?>? scanId,
    Value<String>? path,
    Value<String?>? sha256,
    Value<String>? threatName,
    Value<String>? source,
    Value<String>? severity,
    Value<String?>? action,
    Value<int>? detectedAt,
  }) {
    return DetectionsCompanion(
      id: id ?? this.id,
      scanId: scanId ?? this.scanId,
      path: path ?? this.path,
      sha256: sha256 ?? this.sha256,
      threatName: threatName ?? this.threatName,
      source: source ?? this.source,
      severity: severity ?? this.severity,
      action: action ?? this.action,
      detectedAt: detectedAt ?? this.detectedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (scanId.present) {
      map['scan_id'] = Variable<int>(scanId.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (threatName.present) {
      map['threat_name'] = Variable<String>(threatName.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (severity.present) {
      map['severity'] = Variable<String>(severity.value);
    }
    if (action.present) {
      map['action'] = Variable<String>(action.value);
    }
    if (detectedAt.present) {
      map['detected_at'] = Variable<int>(detectedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DetectionsCompanion(')
          ..write('id: $id, ')
          ..write('scanId: $scanId, ')
          ..write('path: $path, ')
          ..write('sha256: $sha256, ')
          ..write('threatName: $threatName, ')
          ..write('source: $source, ')
          ..write('severity: $severity, ')
          ..write('action: $action, ')
          ..write('detectedAt: $detectedAt')
          ..write(')'))
        .toString();
  }
}

class $QuarantineItemsTable extends QuarantineItems with TableInfo<$QuarantineItemsTable, QuarantineRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuarantineItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _detectionIdMeta = const VerificationMeta('detectionId');
  @override
  late final GeneratedColumn<int> detectionId = GeneratedColumn<int>(
    'detection_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('REFERENCES detections (id) ON DELETE SET NULL'),
  );
  static const VerificationMeta _vaultNameMeta = const VerificationMeta('vaultName');
  @override
  late final GeneratedColumn<String> vaultName = GeneratedColumn<String>(
    'vault_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _originalPathMeta = const VerificationMeta('originalPath');
  @override
  late final GeneratedColumn<String> originalPath = GeneratedColumn<String>(
    'original_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _threatNameMeta = const VerificationMeta('threatName');
  @override
  late final GeneratedColumn<String> threatName = GeneratedColumn<String>(
    'threat_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _quarantinedAtMeta = const VerificationMeta('quarantinedAt');
  @override
  late final GeneratedColumn<int> quarantinedAt = GeneratedColumn<int>(
    'quarantined_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _restoredAtMeta = const VerificationMeta('restoredAt');
  @override
  late final GeneratedColumn<int> restoredAt = GeneratedColumn<int>(
    'restored_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    detectionId,
    vaultName,
    originalPath,
    sha256,
    threatName,
    size,
    quarantinedAt,
    restoredAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'quarantine';
  @override
  VerificationContext validateIntegrity(Insertable<QuarantineRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('detection_id')) {
      context.handle(_detectionIdMeta, detectionId.isAcceptableOrUnknown(data['detection_id']!, _detectionIdMeta));
    }
    if (data.containsKey('vault_name')) {
      context.handle(_vaultNameMeta, vaultName.isAcceptableOrUnknown(data['vault_name']!, _vaultNameMeta));
    } else if (isInserting) {
      context.missing(_vaultNameMeta);
    }
    if (data.containsKey('original_path')) {
      context.handle(_originalPathMeta, originalPath.isAcceptableOrUnknown(data['original_path']!, _originalPathMeta));
    } else if (isInserting) {
      context.missing(_originalPathMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(_sha256Meta, sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta));
    } else if (isInserting) {
      context.missing(_sha256Meta);
    }
    if (data.containsKey('threat_name')) {
      context.handle(_threatNameMeta, threatName.isAcceptableOrUnknown(data['threat_name']!, _threatNameMeta));
    } else if (isInserting) {
      context.missing(_threatNameMeta);
    }
    if (data.containsKey('size')) {
      context.handle(_sizeMeta, size.isAcceptableOrUnknown(data['size']!, _sizeMeta));
    } else if (isInserting) {
      context.missing(_sizeMeta);
    }
    if (data.containsKey('quarantined_at')) {
      context.handle(
        _quarantinedAtMeta,
        quarantinedAt.isAcceptableOrUnknown(data['quarantined_at']!, _quarantinedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_quarantinedAtMeta);
    }
    if (data.containsKey('restored_at')) {
      context.handle(_restoredAtMeta, restoredAt.isAcceptableOrUnknown(data['restored_at']!, _restoredAtMeta));
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  QuarantineRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuarantineRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      detectionId: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}detection_id']),
      vaultName: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}vault_name'])!,
      originalPath: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}original_path'])!,
      sha256: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sha256'])!,
      threatName: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}threat_name'])!,
      size: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}size'])!,
      quarantinedAt: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}quarantined_at'])!,
      restoredAt: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}restored_at']),
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}deleted_at']),
    );
  }

  @override
  $QuarantineItemsTable createAlias(String alias) {
    return $QuarantineItemsTable(attachedDatabase, alias);
  }
}

class QuarantineRow extends DataClass implements Insertable<QuarantineRow> {
  final int id;
  final int? detectionId;
  final String vaultName;
  final String originalPath;
  final String sha256;
  final String threatName;
  final int size;
  final int quarantinedAt;
  final int? restoredAt;
  final int? deletedAt;
  const QuarantineRow({
    required this.id,
    this.detectionId,
    required this.vaultName,
    required this.originalPath,
    required this.sha256,
    required this.threatName,
    required this.size,
    required this.quarantinedAt,
    this.restoredAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || detectionId != null) {
      map['detection_id'] = Variable<int>(detectionId);
    }
    map['vault_name'] = Variable<String>(vaultName);
    map['original_path'] = Variable<String>(originalPath);
    map['sha256'] = Variable<String>(sha256);
    map['threat_name'] = Variable<String>(threatName);
    map['size'] = Variable<int>(size);
    map['quarantined_at'] = Variable<int>(quarantinedAt);
    if (!nullToAbsent || restoredAt != null) {
      map['restored_at'] = Variable<int>(restoredAt);
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  QuarantineItemsCompanion toCompanion(bool nullToAbsent) {
    return QuarantineItemsCompanion(
      id: Value(id),
      detectionId: detectionId == null && nullToAbsent ? const Value.absent() : Value(detectionId),
      vaultName: Value(vaultName),
      originalPath: Value(originalPath),
      sha256: Value(sha256),
      threatName: Value(threatName),
      size: Value(size),
      quarantinedAt: Value(quarantinedAt),
      restoredAt: restoredAt == null && nullToAbsent ? const Value.absent() : Value(restoredAt),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
    );
  }

  factory QuarantineRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuarantineRow(
      id: serializer.fromJson<int>(json['id']),
      detectionId: serializer.fromJson<int?>(json['detectionId']),
      vaultName: serializer.fromJson<String>(json['vaultName']),
      originalPath: serializer.fromJson<String>(json['originalPath']),
      sha256: serializer.fromJson<String>(json['sha256']),
      threatName: serializer.fromJson<String>(json['threatName']),
      size: serializer.fromJson<int>(json['size']),
      quarantinedAt: serializer.fromJson<int>(json['quarantinedAt']),
      restoredAt: serializer.fromJson<int?>(json['restoredAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'detectionId': serializer.toJson<int?>(detectionId),
      'vaultName': serializer.toJson<String>(vaultName),
      'originalPath': serializer.toJson<String>(originalPath),
      'sha256': serializer.toJson<String>(sha256),
      'threatName': serializer.toJson<String>(threatName),
      'size': serializer.toJson<int>(size),
      'quarantinedAt': serializer.toJson<int>(quarantinedAt),
      'restoredAt': serializer.toJson<int?>(restoredAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  QuarantineRow copyWith({
    int? id,
    Value<int?> detectionId = const Value.absent(),
    String? vaultName,
    String? originalPath,
    String? sha256,
    String? threatName,
    int? size,
    int? quarantinedAt,
    Value<int?> restoredAt = const Value.absent(),
    Value<int?> deletedAt = const Value.absent(),
  }) => QuarantineRow(
    id: id ?? this.id,
    detectionId: detectionId.present ? detectionId.value : this.detectionId,
    vaultName: vaultName ?? this.vaultName,
    originalPath: originalPath ?? this.originalPath,
    sha256: sha256 ?? this.sha256,
    threatName: threatName ?? this.threatName,
    size: size ?? this.size,
    quarantinedAt: quarantinedAt ?? this.quarantinedAt,
    restoredAt: restoredAt.present ? restoredAt.value : this.restoredAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  QuarantineRow copyWithCompanion(QuarantineItemsCompanion data) {
    return QuarantineRow(
      id: data.id.present ? data.id.value : this.id,
      detectionId: data.detectionId.present ? data.detectionId.value : this.detectionId,
      vaultName: data.vaultName.present ? data.vaultName.value : this.vaultName,
      originalPath: data.originalPath.present ? data.originalPath.value : this.originalPath,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      threatName: data.threatName.present ? data.threatName.value : this.threatName,
      size: data.size.present ? data.size.value : this.size,
      quarantinedAt: data.quarantinedAt.present ? data.quarantinedAt.value : this.quarantinedAt,
      restoredAt: data.restoredAt.present ? data.restoredAt.value : this.restoredAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuarantineRow(')
          ..write('id: $id, ')
          ..write('detectionId: $detectionId, ')
          ..write('vaultName: $vaultName, ')
          ..write('originalPath: $originalPath, ')
          ..write('sha256: $sha256, ')
          ..write('threatName: $threatName, ')
          ..write('size: $size, ')
          ..write('quarantinedAt: $quarantinedAt, ')
          ..write('restoredAt: $restoredAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    detectionId,
    vaultName,
    originalPath,
    sha256,
    threatName,
    size,
    quarantinedAt,
    restoredAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuarantineRow &&
          other.id == this.id &&
          other.detectionId == this.detectionId &&
          other.vaultName == this.vaultName &&
          other.originalPath == this.originalPath &&
          other.sha256 == this.sha256 &&
          other.threatName == this.threatName &&
          other.size == this.size &&
          other.quarantinedAt == this.quarantinedAt &&
          other.restoredAt == this.restoredAt &&
          other.deletedAt == this.deletedAt);
}

class QuarantineItemsCompanion extends UpdateCompanion<QuarantineRow> {
  final Value<int> id;
  final Value<int?> detectionId;
  final Value<String> vaultName;
  final Value<String> originalPath;
  final Value<String> sha256;
  final Value<String> threatName;
  final Value<int> size;
  final Value<int> quarantinedAt;
  final Value<int?> restoredAt;
  final Value<int?> deletedAt;
  const QuarantineItemsCompanion({
    this.id = const Value.absent(),
    this.detectionId = const Value.absent(),
    this.vaultName = const Value.absent(),
    this.originalPath = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.threatName = const Value.absent(),
    this.size = const Value.absent(),
    this.quarantinedAt = const Value.absent(),
    this.restoredAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
  });
  QuarantineItemsCompanion.insert({
    this.id = const Value.absent(),
    this.detectionId = const Value.absent(),
    required String vaultName,
    required String originalPath,
    required String sha256,
    required String threatName,
    required int size,
    required int quarantinedAt,
    this.restoredAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
  }) : vaultName = Value(vaultName),
       originalPath = Value(originalPath),
       sha256 = Value(sha256),
       threatName = Value(threatName),
       size = Value(size),
       quarantinedAt = Value(quarantinedAt);
  static Insertable<QuarantineRow> custom({
    Expression<int>? id,
    Expression<int>? detectionId,
    Expression<String>? vaultName,
    Expression<String>? originalPath,
    Expression<String>? sha256,
    Expression<String>? threatName,
    Expression<int>? size,
    Expression<int>? quarantinedAt,
    Expression<int>? restoredAt,
    Expression<int>? deletedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (detectionId != null) 'detection_id': detectionId,
      if (vaultName != null) 'vault_name': vaultName,
      if (originalPath != null) 'original_path': originalPath,
      if (sha256 != null) 'sha256': sha256,
      if (threatName != null) 'threat_name': threatName,
      if (size != null) 'size': size,
      if (quarantinedAt != null) 'quarantined_at': quarantinedAt,
      if (restoredAt != null) 'restored_at': restoredAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
    });
  }

  QuarantineItemsCompanion copyWith({
    Value<int>? id,
    Value<int?>? detectionId,
    Value<String>? vaultName,
    Value<String>? originalPath,
    Value<String>? sha256,
    Value<String>? threatName,
    Value<int>? size,
    Value<int>? quarantinedAt,
    Value<int?>? restoredAt,
    Value<int?>? deletedAt,
  }) {
    return QuarantineItemsCompanion(
      id: id ?? this.id,
      detectionId: detectionId ?? this.detectionId,
      vaultName: vaultName ?? this.vaultName,
      originalPath: originalPath ?? this.originalPath,
      sha256: sha256 ?? this.sha256,
      threatName: threatName ?? this.threatName,
      size: size ?? this.size,
      quarantinedAt: quarantinedAt ?? this.quarantinedAt,
      restoredAt: restoredAt ?? this.restoredAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (detectionId.present) {
      map['detection_id'] = Variable<int>(detectionId.value);
    }
    if (vaultName.present) {
      map['vault_name'] = Variable<String>(vaultName.value);
    }
    if (originalPath.present) {
      map['original_path'] = Variable<String>(originalPath.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (threatName.present) {
      map['threat_name'] = Variable<String>(threatName.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (quarantinedAt.present) {
      map['quarantined_at'] = Variable<int>(quarantinedAt.value);
    }
    if (restoredAt.present) {
      map['restored_at'] = Variable<int>(restoredAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuarantineItemsCompanion(')
          ..write('id: $id, ')
          ..write('detectionId: $detectionId, ')
          ..write('vaultName: $vaultName, ')
          ..write('originalPath: $originalPath, ')
          ..write('sha256: $sha256, ')
          ..write('threatName: $threatName, ')
          ..write('size: $size, ')
          ..write('quarantinedAt: $quarantinedAt, ')
          ..write('restoredAt: $restoredAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }
}

class $ExclusionsTable extends Exclusions with TableInfo<$ExclusionsTable, ExclusionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExclusionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, kind, value, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exclusions';
  @override
  VerificationContext validateIntegrity(Insertable<ExclusionRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(_kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('value')) {
      context.handle(_valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExclusionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExclusionRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      kind: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      value: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}value'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $ExclusionsTable createAlias(String alias) {
    return $ExclusionsTable(attachedDatabase, alias);
  }
}

class ExclusionRow extends DataClass implements Insertable<ExclusionRow> {
  final int id;
  final String kind;
  final String value;
  final int createdAt;
  const ExclusionRow({required this.id, required this.kind, required this.value, required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['kind'] = Variable<String>(kind);
    map['value'] = Variable<String>(value);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  ExclusionsCompanion toCompanion(bool nullToAbsent) {
    return ExclusionsCompanion(id: Value(id), kind: Value(kind), value: Value(value), createdAt: Value(createdAt));
  }

  factory ExclusionRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExclusionRow(
      id: serializer.fromJson<int>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      value: serializer.fromJson<String>(json['value']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'kind': serializer.toJson<String>(kind),
      'value': serializer.toJson<String>(value),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  ExclusionRow copyWith({int? id, String? kind, String? value, int? createdAt}) => ExclusionRow(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    value: value ?? this.value,
    createdAt: createdAt ?? this.createdAt,
  );
  ExclusionRow copyWithCompanion(ExclusionsCompanion data) {
    return ExclusionRow(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      value: data.value.present ? data.value.value : this.value,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExclusionRow(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('value: $value, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, kind, value, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExclusionRow &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.value == this.value &&
          other.createdAt == this.createdAt);
}

class ExclusionsCompanion extends UpdateCompanion<ExclusionRow> {
  final Value<int> id;
  final Value<String> kind;
  final Value<String> value;
  final Value<int> createdAt;
  const ExclusionsCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.value = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  ExclusionsCompanion.insert({
    this.id = const Value.absent(),
    required String kind,
    required String value,
    required int createdAt,
  }) : kind = Value(kind),
       value = Value(value),
       createdAt = Value(createdAt);
  static Insertable<ExclusionRow> custom({
    Expression<int>? id,
    Expression<String>? kind,
    Expression<String>? value,
    Expression<int>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (value != null) 'value': value,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  ExclusionsCompanion copyWith({Value<int>? id, Value<String>? kind, Value<String>? value, Value<int>? createdAt}) {
    return ExclusionsCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      value: value ?? this.value,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExclusionsCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('value: $value, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings with TableInfo<$SettingsTable, SettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(Insertable<SettingRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(_keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(_valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingRow(
      key: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}value'])!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class SettingRow extends DataClass implements Insertable<SettingRow> {
  final String key;
  final String value;
  const SettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(key: Value(key), value: Value(value));
  }

  factory SettingRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingRow(key: serializer.fromJson<String>(json['key']), value: serializer.fromJson<String>(json['value']));
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{'key': serializer.toJson<String>(key), 'value': serializer.toJson<String>(value)};
  }

  SettingRow copyWith({String? key, String? value}) => SettingRow(key: key ?? this.key, value: value ?? this.value);
  SettingRow copyWithCompanion(SettingsCompanion data) {
    return SettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is SettingRow && other.key == this.key && other.value == this.value);
}

class SettingsCompanion extends UpdateCompanion<SettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsCompanion.insert({required String key, required String value, this.rowid = const Value.absent()})
    : key = Value(key),
      value = Value(value);
  static Insertable<SettingRow> custom({Expression<String>? key, Expression<String>? value, Expression<int>? rowid}) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsCompanion copyWith({Value<String>? key, Value<String>? value, Value<int>? rowid}) {
    return SettingsCompanion(key: key ?? this.key, value: value ?? this.value, rowid: rowid ?? this.rowid);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ScansTable scans = $ScansTable(this);
  late final $DetectionsTable detections = $DetectionsTable(this);
  late final $QuarantineItemsTable quarantineItems = $QuarantineItemsTable(this);
  late final $ExclusionsTable exclusions = $ExclusionsTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [scans, detections, quarantineItems, exclusions, settings];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName('scans', limitUpdateKind: UpdateKind.delete),
      result: [TableUpdate('detections', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName('detections', limitUpdateKind: UpdateKind.delete),
      result: [TableUpdate('quarantine', kind: UpdateKind.update)],
    ),
  ]);
}

typedef $$ScansTableCreateCompanionBuilder = ScansCompanion Function({
  Value<int> id,
  required String type,
  Value<String?> target,
  required int startedAt,
  Value<int?> finishedAt,
  required String status,
  Value<int> filesScanned,
  Value<int> bytesScanned,
  Value<int> threatsFound,
  Value<int> errors,
  Value<String?> dbVersion,
});
typedef $$ScansTableUpdateCompanionBuilder = ScansCompanion Function({
  Value<int> id,
  Value<String> type,
  Value<String?> target,
  Value<int> startedAt,
  Value<int?> finishedAt,
  Value<String> status,
  Value<int> filesScanned,
  Value<int> bytesScanned,
  Value<int> threatsFound,
  Value<int> errors,
  Value<String?> dbVersion,
});

final class $$ScansTableReferences extends BaseReferences<_$AppDatabase, $ScansTable, ScanRow> {
  $$ScansTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$DetectionsTable, List<DetectionRow>> _detectionsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.detections, aliasName: 'scans__id__detections__scan_id');

  $$DetectionsTableProcessedTableManager get detectionsRefs {
    final manager = $$DetectionsTableTableManager(
      $_db,
      $_db.detections,
    ).filter((f) => f.scanId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_detectionsRefsTable($_db));
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$ScansTableFilterComposer extends Composer<_$AppDatabase, $ScansTable> {
  $$ScansTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get target =>
      $composableBuilder(column: $table.target, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get finishedAt =>
      $composableBuilder(column: $table.finishedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get filesScanned =>
      $composableBuilder(column: $table.filesScanned, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get bytesScanned =>
      $composableBuilder(column: $table.bytesScanned, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get threatsFound =>
      $composableBuilder(column: $table.threatsFound, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get errors =>
      $composableBuilder(column: $table.errors, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get dbVersion =>
      $composableBuilder(column: $table.dbVersion, builder: (column) => ColumnFilters(column));

  Expression<bool> detectionsRefs(Expression<bool> Function($$DetectionsTableFilterComposer f) f) {
    final $$DetectionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.detections,
      getReferencedColumn: (t) => t.scanId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$DetectionsTableFilterComposer(
            $db: $db,
            $table: $db.detections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ScansTableOrderingComposer extends Composer<_$AppDatabase, $ScansTable> {
  $$ScansTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get target =>
      $composableBuilder(column: $table.target, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get finishedAt =>
      $composableBuilder(column: $table.finishedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get filesScanned =>
      $composableBuilder(column: $table.filesScanned, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get bytesScanned =>
      $composableBuilder(column: $table.bytesScanned, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get threatsFound =>
      $composableBuilder(column: $table.threatsFound, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get errors =>
      $composableBuilder(column: $table.errors, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get dbVersion =>
      $composableBuilder(column: $table.dbVersion, builder: (column) => ColumnOrderings(column));
}

class $$ScansTableAnnotationComposer extends Composer<_$AppDatabase, $ScansTable> {
  $$ScansTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get type => $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get target => $composableBuilder(column: $table.target, builder: (column) => column);

  GeneratedColumn<int> get startedAt => $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get finishedAt => $composableBuilder(column: $table.finishedAt, builder: (column) => column);

  GeneratedColumn<String> get status => $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get filesScanned => $composableBuilder(column: $table.filesScanned, builder: (column) => column);

  GeneratedColumn<int> get bytesScanned => $composableBuilder(column: $table.bytesScanned, builder: (column) => column);

  GeneratedColumn<int> get threatsFound => $composableBuilder(column: $table.threatsFound, builder: (column) => column);

  GeneratedColumn<int> get errors => $composableBuilder(column: $table.errors, builder: (column) => column);

  GeneratedColumn<String> get dbVersion => $composableBuilder(column: $table.dbVersion, builder: (column) => column);

  Expression<T> detectionsRefs<T extends Object>(Expression<T> Function($$DetectionsTableAnnotationComposer a) f) {
    final $$DetectionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.detections,
      getReferencedColumn: (t) => t.scanId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$DetectionsTableAnnotationComposer(
            $db: $db,
            $table: $db.detections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ScansTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ScansTable,
          ScanRow,
          $$ScansTableFilterComposer,
          $$ScansTableOrderingComposer,
          $$ScansTableAnnotationComposer,
          $$ScansTableCreateCompanionBuilder,
          $$ScansTableUpdateCompanionBuilder,
          (ScanRow, $$ScansTableReferences),
          ScanRow,
          PrefetchHooks Function({bool detectionsRefs})
        > {
  $$ScansTableTableManager(_$AppDatabase db, $ScansTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$ScansTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$ScansTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$ScansTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String?> target = const Value.absent(),
                Value<int> startedAt = const Value.absent(),
                Value<int?> finishedAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> filesScanned = const Value.absent(),
                Value<int> bytesScanned = const Value.absent(),
                Value<int> threatsFound = const Value.absent(),
                Value<int> errors = const Value.absent(),
                Value<String?> dbVersion = const Value.absent(),
              }) => ScansCompanion(
                id: id,
                type: type,
                target: target,
                startedAt: startedAt,
                finishedAt: finishedAt,
                status: status,
                filesScanned: filesScanned,
                bytesScanned: bytesScanned,
                threatsFound: threatsFound,
                errors: errors,
                dbVersion: dbVersion,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String type,
                Value<String?> target = const Value.absent(),
                required int startedAt,
                Value<int?> finishedAt = const Value.absent(),
                required String status,
                Value<int> filesScanned = const Value.absent(),
                Value<int> bytesScanned = const Value.absent(),
                Value<int> threatsFound = const Value.absent(),
                Value<int> errors = const Value.absent(),
                Value<String?> dbVersion = const Value.absent(),
              }) => ScansCompanion.insert(
                id: id,
                type: type,
                target: target,
                startedAt: startedAt,
                finishedAt: finishedAt,
                status: status,
                filesScanned: filesScanned,
                bytesScanned: bytesScanned,
                threatsFound: threatsFound,
                errors: errors,
                dbVersion: dbVersion,
              ),
          withReferenceMapper: (p0) =>
              p0.map((e) => (e.readTable<$ScansTable, ScanRow>(table), $$ScansTableReferences(db, table, e))).toList(),
          prefetchHooksCallback: ({detectionsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (detectionsRefs) db.detections],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (detectionsRefs)
                    await $_getPrefetchedDataByColumns<ScanRow, $ScansTable, DetectionRow, $DetectionsTable>(
                      currentTable: table,
                      referencedTable: $$ScansTableReferences._detectionsRefsTable(db),
                      managerFromTypedResult: (p0) => $$ScansTableReferences(db, table, p0).detectionsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'scan_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ScansTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ScansTable,
      ScanRow,
      $$ScansTableFilterComposer,
      $$ScansTableOrderingComposer,
      $$ScansTableAnnotationComposer,
      $$ScansTableCreateCompanionBuilder,
      $$ScansTableUpdateCompanionBuilder,
      (ScanRow, $$ScansTableReferences),
      ScanRow,
      PrefetchHooks Function({bool detectionsRefs})
    >;
typedef $$DetectionsTableCreateCompanionBuilder = DetectionsCompanion Function({
  Value<int> id,
  Value<int?> scanId,
  required String path,
  Value<String?> sha256,
  required String threatName,
  Value<String> source,
  Value<String> severity,
  Value<String?> action,
  required int detectedAt,
});
typedef $$DetectionsTableUpdateCompanionBuilder = DetectionsCompanion Function({
  Value<int> id,
  Value<int?> scanId,
  Value<String> path,
  Value<String?> sha256,
  Value<String> threatName,
  Value<String> source,
  Value<String> severity,
  Value<String?> action,
  Value<int> detectedAt,
});

final class $$DetectionsTableReferences extends BaseReferences<_$AppDatabase, $DetectionsTable, DetectionRow> {
  $$DetectionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ScansTable _scanIdTable(_$AppDatabase db) => db.scans.createAlias('detections__scan_id__scans__id');

  $$ScansTableProcessedTableManager? get scanId {
    final $_column = $_itemColumn<int>('scan_id');
    if ($_column == null) return null;
    final manager = $$ScansTableTableManager($_db, $_db.scans).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_scanIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$QuarantineItemsTable, List<QuarantineRow>> _quarantineItemsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.quarantineItems, aliasName: 'detections__id__quarantine__detection_id');

  $$QuarantineItemsTableProcessedTableManager get quarantineItemsRefs {
    final manager = $$QuarantineItemsTableTableManager(
      $_db,
      $_db.quarantineItems,
    ).filter((f) => f.detectionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_quarantineItemsRefsTable($_db));
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$DetectionsTableFilterComposer extends Composer<_$AppDatabase, $DetectionsTable> {
  $$DetectionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get path => $composableBuilder(column: $table.path, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get threatName =>
      $composableBuilder(column: $table.threatName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get severity =>
      $composableBuilder(column: $table.severity, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get detectedAt =>
      $composableBuilder(column: $table.detectedAt, builder: (column) => ColumnFilters(column));

  $$ScansTableFilterComposer get scanId {
    final $$ScansTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.scanId,
      referencedTable: $db.scans,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$ScansTableFilterComposer(
            $db: $db,
            $table: $db.scans,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> quarantineItemsRefs(Expression<bool> Function($$QuarantineItemsTableFilterComposer f) f) {
    final $$QuarantineItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.quarantineItems,
      getReferencedColumn: (t) => t.detectionId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$QuarantineItemsTableFilterComposer(
            $db: $db,
            $table: $db.quarantineItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DetectionsTableOrderingComposer extends Composer<_$AppDatabase, $DetectionsTable> {
  $$DetectionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get threatName =>
      $composableBuilder(column: $table.threatName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get severity =>
      $composableBuilder(column: $table.severity, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get detectedAt =>
      $composableBuilder(column: $table.detectedAt, builder: (column) => ColumnOrderings(column));

  $$ScansTableOrderingComposer get scanId {
    final $$ScansTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.scanId,
      referencedTable: $db.scans,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$ScansTableOrderingComposer(
            $db: $db,
            $table: $db.scans,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DetectionsTableAnnotationComposer extends Composer<_$AppDatabase, $DetectionsTable> {
  $$DetectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get path => $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<String> get sha256 => $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<String> get threatName => $composableBuilder(column: $table.threatName, builder: (column) => column);

  GeneratedColumn<String> get source => $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get severity => $composableBuilder(column: $table.severity, builder: (column) => column);

  GeneratedColumn<String> get action => $composableBuilder(column: $table.action, builder: (column) => column);

  GeneratedColumn<int> get detectedAt => $composableBuilder(column: $table.detectedAt, builder: (column) => column);

  $$ScansTableAnnotationComposer get scanId {
    final $$ScansTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.scanId,
      referencedTable: $db.scans,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$ScansTableAnnotationComposer(
            $db: $db,
            $table: $db.scans,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> quarantineItemsRefs<T extends Object>(
    Expression<T> Function($$QuarantineItemsTableAnnotationComposer a) f,
  ) {
    final $$QuarantineItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.quarantineItems,
      getReferencedColumn: (t) => t.detectionId,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$QuarantineItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.quarantineItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$DetectionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DetectionsTable,
          DetectionRow,
          $$DetectionsTableFilterComposer,
          $$DetectionsTableOrderingComposer,
          $$DetectionsTableAnnotationComposer,
          $$DetectionsTableCreateCompanionBuilder,
          $$DetectionsTableUpdateCompanionBuilder,
          (DetectionRow, $$DetectionsTableReferences),
          DetectionRow,
          PrefetchHooks Function({bool scanId, bool quarantineItemsRefs})
        > {
  $$DetectionsTableTableManager(_$AppDatabase db, $DetectionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$DetectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$DetectionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$DetectionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> scanId = const Value.absent(),
                Value<String> path = const Value.absent(),
                Value<String?> sha256 = const Value.absent(),
                Value<String> threatName = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String> severity = const Value.absent(),
                Value<String?> action = const Value.absent(),
                Value<int> detectedAt = const Value.absent(),
              }) => DetectionsCompanion(
                id: id,
                scanId: scanId,
                path: path,
                sha256: sha256,
                threatName: threatName,
                source: source,
                severity: severity,
                action: action,
                detectedAt: detectedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> scanId = const Value.absent(),
                required String path,
                Value<String?> sha256 = const Value.absent(),
                required String threatName,
                Value<String> source = const Value.absent(),
                Value<String> severity = const Value.absent(),
                Value<String?> action = const Value.absent(),
                required int detectedAt,
              }) => DetectionsCompanion.insert(
                id: id,
                scanId: scanId,
                path: path,
                sha256: sha256,
                threatName: threatName,
                source: source,
                severity: severity,
                action: action,
                detectedAt: detectedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (e.readTable<$DetectionsTable, DetectionRow>(table), $$DetectionsTableReferences(db, table, e)),
              )
              .toList(),
          prefetchHooksCallback: ({scanId = false, quarantineItemsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (quarantineItemsRefs) db.quarantineItems],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (scanId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.scanId,
                        referencedTable: $$DetectionsTableReferences._scanIdTable(db),
                        referencedColumn: $$DetectionsTableReferences._scanIdTable(db).id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (quarantineItemsRefs)
                    await $_getPrefetchedDataByColumns<
                      DetectionRow,
                      $DetectionsTable,
                      QuarantineRow,
                      $QuarantineItemsTable
                    >(
                      currentTable: table,
                      referencedTable: $$DetectionsTableReferences._quarantineItemsRefsTable(db),
                      managerFromTypedResult: (p0) => $$DetectionsTableReferences(db, table, p0).quarantineItemsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'detection_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$DetectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DetectionsTable,
      DetectionRow,
      $$DetectionsTableFilterComposer,
      $$DetectionsTableOrderingComposer,
      $$DetectionsTableAnnotationComposer,
      $$DetectionsTableCreateCompanionBuilder,
      $$DetectionsTableUpdateCompanionBuilder,
      (DetectionRow, $$DetectionsTableReferences),
      DetectionRow,
      PrefetchHooks Function({bool scanId, bool quarantineItemsRefs})
    >;
typedef $$QuarantineItemsTableCreateCompanionBuilder = QuarantineItemsCompanion Function({
  Value<int> id,
  Value<int?> detectionId,
  required String vaultName,
  required String originalPath,
  required String sha256,
  required String threatName,
  required int size,
  required int quarantinedAt,
  Value<int?> restoredAt,
  Value<int?> deletedAt,
});
typedef $$QuarantineItemsTableUpdateCompanionBuilder = QuarantineItemsCompanion Function({
  Value<int> id,
  Value<int?> detectionId,
  Value<String> vaultName,
  Value<String> originalPath,
  Value<String> sha256,
  Value<String> threatName,
  Value<int> size,
  Value<int> quarantinedAt,
  Value<int?> restoredAt,
  Value<int?> deletedAt,
});

final class $$QuarantineItemsTableReferences
    extends BaseReferences<_$AppDatabase, $QuarantineItemsTable, QuarantineRow> {
  $$QuarantineItemsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $DetectionsTable _detectionIdTable(_$AppDatabase db) =>
      db.detections.createAlias('quarantine__detection_id__detections__id');

  $$DetectionsTableProcessedTableManager? get detectionId {
    final $_column = $_itemColumn<int>('detection_id');
    if ($_column == null) return null;
    final manager = $$DetectionsTableTableManager($_db, $_db.detections).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_detectionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$QuarantineItemsTableFilterComposer extends Composer<_$AppDatabase, $QuarantineItemsTable> {
  $$QuarantineItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get vaultName =>
      $composableBuilder(column: $table.vaultName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get originalPath =>
      $composableBuilder(column: $table.originalPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get threatName =>
      $composableBuilder(column: $table.threatName, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get size => $composableBuilder(column: $table.size, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get quarantinedAt =>
      $composableBuilder(column: $table.quarantinedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get restoredAt =>
      $composableBuilder(column: $table.restoredAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  $$DetectionsTableFilterComposer get detectionId {
    final $$DetectionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.detectionId,
      referencedTable: $db.detections,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$DetectionsTableFilterComposer(
            $db: $db,
            $table: $db.detections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QuarantineItemsTableOrderingComposer extends Composer<_$AppDatabase, $QuarantineItemsTable> {
  $$QuarantineItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get vaultName =>
      $composableBuilder(column: $table.vaultName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get originalPath =>
      $composableBuilder(column: $table.originalPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get threatName =>
      $composableBuilder(column: $table.threatName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get quarantinedAt =>
      $composableBuilder(column: $table.quarantinedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get restoredAt =>
      $composableBuilder(column: $table.restoredAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  $$DetectionsTableOrderingComposer get detectionId {
    final $$DetectionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.detectionId,
      referencedTable: $db.detections,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$DetectionsTableOrderingComposer(
            $db: $db,
            $table: $db.detections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QuarantineItemsTableAnnotationComposer extends Composer<_$AppDatabase, $QuarantineItemsTable> {
  $$QuarantineItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get vaultName => $composableBuilder(column: $table.vaultName, builder: (column) => column);

  GeneratedColumn<String> get originalPath =>
      $composableBuilder(column: $table.originalPath, builder: (column) => column);

  GeneratedColumn<String> get sha256 => $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<String> get threatName => $composableBuilder(column: $table.threatName, builder: (column) => column);

  GeneratedColumn<int> get size => $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<int> get quarantinedAt =>
      $composableBuilder(column: $table.quarantinedAt, builder: (column) => column);

  GeneratedColumn<int> get restoredAt => $composableBuilder(column: $table.restoredAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  $$DetectionsTableAnnotationComposer get detectionId {
    final $$DetectionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.detectionId,
      referencedTable: $db.detections,
      getReferencedColumn: (t) => t.id,
      builder: (joinBuilder, {$addJoinBuilderToRootComposer, $removeJoinBuilderFromRootComposer}) =>
          $$DetectionsTableAnnotationComposer(
            $db: $db,
            $table: $db.detections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer: $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QuarantineItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuarantineItemsTable,
          QuarantineRow,
          $$QuarantineItemsTableFilterComposer,
          $$QuarantineItemsTableOrderingComposer,
          $$QuarantineItemsTableAnnotationComposer,
          $$QuarantineItemsTableCreateCompanionBuilder,
          $$QuarantineItemsTableUpdateCompanionBuilder,
          (QuarantineRow, $$QuarantineItemsTableReferences),
          QuarantineRow,
          PrefetchHooks Function({bool detectionId})
        > {
  $$QuarantineItemsTableTableManager(_$AppDatabase db, $QuarantineItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$QuarantineItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$QuarantineItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$QuarantineItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> detectionId = const Value.absent(),
                Value<String> vaultName = const Value.absent(),
                Value<String> originalPath = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<String> threatName = const Value.absent(),
                Value<int> size = const Value.absent(),
                Value<int> quarantinedAt = const Value.absent(),
                Value<int?> restoredAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
              }) => QuarantineItemsCompanion(
                id: id,
                detectionId: detectionId,
                vaultName: vaultName,
                originalPath: originalPath,
                sha256: sha256,
                threatName: threatName,
                size: size,
                quarantinedAt: quarantinedAt,
                restoredAt: restoredAt,
                deletedAt: deletedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> detectionId = const Value.absent(),
                required String vaultName,
                required String originalPath,
                required String sha256,
                required String threatName,
                required int size,
                required int quarantinedAt,
                Value<int?> restoredAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
              }) => QuarantineItemsCompanion.insert(
                id: id,
                detectionId: detectionId,
                vaultName: vaultName,
                originalPath: originalPath,
                sha256: sha256,
                threatName: threatName,
                size: size,
                quarantinedAt: quarantinedAt,
                restoredAt: restoredAt,
                deletedAt: deletedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QuarantineItemsTable, QuarantineRow>(table),
                  $$QuarantineItemsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({detectionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (detectionId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.detectionId,
                        referencedTable: $$QuarantineItemsTableReferences._detectionIdTable(db),
                        referencedColumn: $$QuarantineItemsTableReferences._detectionIdTable(db).id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$QuarantineItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuarantineItemsTable,
      QuarantineRow,
      $$QuarantineItemsTableFilterComposer,
      $$QuarantineItemsTableOrderingComposer,
      $$QuarantineItemsTableAnnotationComposer,
      $$QuarantineItemsTableCreateCompanionBuilder,
      $$QuarantineItemsTableUpdateCompanionBuilder,
      (QuarantineRow, $$QuarantineItemsTableReferences),
      QuarantineRow,
      PrefetchHooks Function({bool detectionId})
    >;
typedef $$ExclusionsTableCreateCompanionBuilder = ExclusionsCompanion Function({
  Value<int> id,
  required String kind,
  required String value,
  required int createdAt,
});
typedef $$ExclusionsTableUpdateCompanionBuilder = ExclusionsCompanion Function({
  Value<int> id,
  Value<String> kind,
  Value<String> value,
  Value<int> createdAt,
});

class $$ExclusionsTableFilterComposer extends Composer<_$AppDatabase, $ExclusionsTable> {
  $$ExclusionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind => $composableBuilder(column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$ExclusionsTableOrderingComposer extends Composer<_$AppDatabase, $ExclusionsTable> {
  $$ExclusionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$ExclusionsTableAnnotationComposer extends Composer<_$AppDatabase, $ExclusionsTable> {
  $$ExclusionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind => $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get value => $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<int> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$ExclusionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExclusionsTable,
          ExclusionRow,
          $$ExclusionsTableFilterComposer,
          $$ExclusionsTableOrderingComposer,
          $$ExclusionsTableAnnotationComposer,
          $$ExclusionsTableCreateCompanionBuilder,
          $$ExclusionsTableUpdateCompanionBuilder,
          (ExclusionRow, BaseReferences<_$AppDatabase, $ExclusionsTable, ExclusionRow>),
          ExclusionRow,
          PrefetchHooks Function()
        > {
  $$ExclusionsTableTableManager(_$AppDatabase db, $ExclusionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$ExclusionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$ExclusionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$ExclusionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> kind = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> createdAt = const Value.absent(),
          }) => ExclusionsCompanion(id: id, kind: kind, value: value, createdAt: createdAt),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String kind,
            required String value,
            required int createdAt,
          }) => ExclusionsCompanion.insert(id: id, kind: kind, value: value, createdAt: createdAt),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExclusionsTable, ExclusionRow>(table),
                  BaseReferences<_$AppDatabase, $ExclusionsTable, ExclusionRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ExclusionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExclusionsTable,
      ExclusionRow,
      $$ExclusionsTableFilterComposer,
      $$ExclusionsTableOrderingComposer,
      $$ExclusionsTableAnnotationComposer,
      $$ExclusionsTableCreateCompanionBuilder,
      $$ExclusionsTableUpdateCompanionBuilder,
      (ExclusionRow, BaseReferences<_$AppDatabase, $ExclusionsTable, ExclusionRow>),
      ExclusionRow,
      PrefetchHooks Function()
    >;
typedef $$SettingsTableCreateCompanionBuilder = SettingsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$SettingsTableUpdateCompanionBuilder = SettingsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$SettingsTableFilterComposer extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$SettingsTableOrderingComposer extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$SettingsTableAnnotationComposer extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key => $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value => $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettingsTable,
          SettingRow,
          $$SettingsTableFilterComposer,
          $$SettingsTableOrderingComposer,
          $$SettingsTableAnnotationComposer,
          $$SettingsTableCreateCompanionBuilder,
          $$SettingsTableUpdateCompanionBuilder,
          (SettingRow, BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>),
          SettingRow,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableManager(_$AppDatabase db, $SettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => SettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => SettingsCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTable, SettingRow>(table),
                  BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettingsTable,
      SettingRow,
      $$SettingsTableFilterComposer,
      $$SettingsTableOrderingComposer,
      $$SettingsTableAnnotationComposer,
      $$SettingsTableCreateCompanionBuilder,
      $$SettingsTableUpdateCompanionBuilder,
      (SettingRow, BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>),
      SettingRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ScansTableTableManager get scans => $$ScansTableTableManager(_db, _db.scans);
  $$DetectionsTableTableManager get detections => $$DetectionsTableTableManager(_db, _db.detections);
  $$QuarantineItemsTableTableManager get quarantineItems =>
      $$QuarantineItemsTableTableManager(_db, _db.quarantineItems);
  $$ExclusionsTableTableManager get exclusions => $$ExclusionsTableTableManager(_db, _db.exclusions);
  $$SettingsTableTableManager get settings => $$SettingsTableTableManager(_db, _db.settings);
}
