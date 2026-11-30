import 'dart:convert';

import '../models/settings.dart';

/// Settings import/export (Phase 10): a small JSON file the user can keep or
/// copy to another computer.
///
/// Secrets (VirusTotal and abuse.ch keys) are left out unless asked for, and
/// an import never turns onboarding back on or clears keys that the file
/// doesn't contain.
abstract final class SettingsTransfer {
  static const format = 'killingtherats-settings';
  static const version = 1;
  static const _secretKeys = {'virustotal_api_key', 'abusech_auth_key'};
  static const _localKeys = {'onboarding_done'};

  static String export(AppSettings s, {bool includeSecrets = false, DateTime? now}) {
    final map = Map<String, Object?>.of(s.toMap())..removeWhere((k, _) => _localKeys.contains(k));
    if (!includeSecrets) map.removeWhere((k, _) => _secretKeys.contains(k));
    return const JsonEncoder.withIndent('  ').convert({
      'format': format,
      'version': version,
      'exported': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'settings': map,
      'exclusions': s.exclusions,
    });
  }

  /// Applies an exported file on top of [current]. Throws [FormatException]
  /// for anything that isn't a settings export.
  static AppSettings import(String text, AppSettings current) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw const FormatException('This file is not a KillingTheRats settings export.');
    }
    if (json is! Map || json['format'] != format) {
      throw const FormatException('This file is not a KillingTheRats settings export.');
    }
    final v = json['version'];
    if (v is! int || v > version) {
      throw const FormatException('This settings file was made by a newer version of KillingTheRats.');
    }
    final incoming = json['settings'];
    if (incoming is! Map) throw const FormatException('The settings file is incomplete.');
    final merged = <String, Object?>{
      ...current.toMap(),
      for (final e in incoming.entries)
        if (e.key is String && !_localKeys.contains(e.key)) e.key as String: e.value,
    };
    for (final k in _secretKeys) {
      final value = incoming[k];
      if (value is! String || value.isEmpty) merged[k] = current.toMap()[k];
    }
    final excl = json['exclusions'];
    final exclusions = excl is List
        ? excl.whereType<String>().where((e) => e.trim().isNotEmpty).toList()
        : current.exclusions;
    return AppSettings.fromMap(merged, exclusions: exclusions);
  }
}
