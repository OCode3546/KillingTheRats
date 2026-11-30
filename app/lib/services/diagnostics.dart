import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// Writes uncaught Flutter and Dart errors to `logs/app-crash.log` (Phase 8).
/// Nothing is uploaded; the file ends up in the diagnostics bundle only when
/// the user saves one.
class CrashLog {
  CrashLog(this.logsDir, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final String logsDir;
  final DateTime Function() _clock;
  static const fileName = 'app-crash.log';
  static const _maxBytes = 512 * 1024;

  String get path => p.join(logsDir, fileName);

  /// Hooks into FlutterError and the platform dispatcher, keeping the
  /// existing handlers (debug builds still print to the console).
  void install() {
    final previousFlutter = FlutterError.onError;
    FlutterError.onError = (details) {
      record(details.exception, details.stack, context: details.context?.toString() ?? 'Flutter framework');
      previousFlutter?.call(details);
    };
    final previousPlatform = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      record(error, stack, context: 'uncaught');
      return previousPlatform?.call(error, stack) ?? false;
    };
  }

  void record(Object error, StackTrace? stack, {String context = ''}) {
    try {
      Directory(logsDir).createSync(recursive: true);
      final f = File(path);
      if (f.existsSync() && f.lengthSync() > _maxBytes) {
        f.renameSync('$path.1');
      }
      final text = StringBuffer()
        ..writeln('--- ${_clock().toIso8601String()} $context')
        ..writeln(error)
        ..writeln(stack ?? '(no stack)');
      File(path).writeAsStringSync(text.toString(), mode: FileMode.append, flush: true);
    } on Object {
      // A crash logger must never crash.
    }
  }
}

/// Builds the zip behind Settings → Diagnostics → "Save diagnostics…".
///
/// Contains the log files and a summary of versions and settings. Leaves out
/// the history database, the quarantine vault, signatures and every secret
/// (VirusTotal and abuse.ch keys are replaced with "set"/"not set").
class DiagnosticsBundle {
  DiagnosticsBundle({required this.dataDir, DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final String dataDir;
  final DateTime Function() _clock;

  /// Files (relative to the data folder) that may go into the bundle.
  static const included = [
    'logs/agent.log',
    'logs/agent.log.1',
    'logs/agent-crash.log',
    'logs/agent-supervisor.log',
    'logs/app-crash.log',
    'logs/app-crash.log.1',
    'logs/freshclam.log',
    'agent-state.json',
  ];

  static const _secretKeys = {'virustotal_api_key', 'abusech_auth_key'};
  static const _maxFileBytes = 4 * 1024 * 1024;

  /// Settings as stored, with secrets masked.
  static Map<String, Object?> redact(Map<String, Object?> settings) => {
    for (final e in settings.entries)
      e.key: _secretKeys.contains(e.key)
          ? ((e.value is String && (e.value! as String).isNotEmpty) ? 'set' : 'not set')
          : e.value,
  };

  /// Returns the zip bytes.
  Uint8List build({required Map<String, Object?> summary}) {
    final archive = Archive();
    final stamp = _clock().toUtc().toIso8601String();
    final info = {
      'created': stamp,
      'os': Platform.operatingSystem,
      'os_version': Platform.operatingSystemVersion,
      'dart': Platform.version.split(' ').first,
      'cpus': Platform.numberOfProcessors,
      ...summary,
    };
    final summaryBytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(info));
    archive.addFile(ArchiveFile('summary.json', summaryBytes.length, summaryBytes));
    for (final rel in included) {
      final f = File(p.joinAll([dataDir, ...rel.split('/')]));
      if (!f.existsSync()) continue;
      var bytes = f.readAsBytesSync();
      if (bytes.length > _maxFileBytes) bytes = bytes.sublist(bytes.length - _maxFileBytes);
      archive.addFile(ArchiveFile(rel, bytes.length, bytes));
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  /// Suggested file name: killingtherats-diagnostics-20261130-1405.zip
  String suggestedName() {
    final t = _clock();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'killingtherats-diagnostics-${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}.zip';
  }
}
