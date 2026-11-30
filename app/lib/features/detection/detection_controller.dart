import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../models/scan_models.dart';
import '../../services/hash_list_updater.dart';
import '../../services/virustotal.dart';
import '../settings/settings_controller.dart';

class DetectionState {
  const DetectionState({
    this.yaraAvailable = true,
    this.yaraRules = 0,
    this.yaraBadFiles = 0,
    this.yaraError,
    this.hashCount = 0,
    this.hashUpdating = false,
    this.hashLastAttempt,
    this.hashLastSuccess,
    this.hashError,
    this.applied = false,
  });

  /// False when the core was built without libyara.
  final bool yaraAvailable;
  final int yaraRules;
  final int yaraBadFiles;

  /// First rule-file compile error, or why the rules couldn't be loaded.
  final String? yaraError;
  final int hashCount;
  final bool hashUpdating;
  final DateTime? hashLastAttempt;
  final DateTime? hashLastSuccess;
  final String? hashError;

  /// The layers were loaded into the engine at least once.
  final bool applied;

  DetectionState copyWith({
    int? yaraRules,
    int? yaraBadFiles,
    String? yaraError,
    bool clearYaraError = false,
    int? hashCount,
    bool? hashUpdating,
    DateTime? hashLastAttempt,
    DateTime? hashLastSuccess,
    String? hashError,
    bool clearHashError = false,
    bool? applied,
  }) => DetectionState(
    yaraAvailable: yaraAvailable,
    yaraRules: yaraRules ?? this.yaraRules,
    yaraBadFiles: yaraBadFiles ?? this.yaraBadFiles,
    yaraError: clearYaraError ? null : (yaraError ?? this.yaraError),
    hashCount: hashCount ?? this.hashCount,
    hashUpdating: hashUpdating ?? this.hashUpdating,
    hashLastAttempt: hashLastAttempt ?? this.hashLastAttempt,
    hashLastSuccess: hashLastSuccess ?? this.hashLastSuccess,
    hashError: clearHashError ? null : (hashError ?? this.hashError),
    applied: applied ?? this.applied,
  );
}

final detectionControllerProvider = NotifierProvider<DetectionController, DetectionState>(DetectionController.new);

/// Loads the Phase 7 layers into the engine to match Settings (YARA: the
/// bundled rules plus the user's folder; every hash list in the app's
/// `hashlists/` folder) and keeps the MalwareBazaar list fresh: every
/// [refreshEvery] while the app runs, never more than once an hour.
class DetectionController extends Notifier<DetectionState> {
  static const refreshEvery = Duration(hours: 12);
  static const minGap = Duration(hours: 1);
  static const _stateKey = 'hash_list';

  Timer? _timer;
  Future<void> _sync = Future.value();

  @override
  DetectionState build() {
    ref.listen(signatureInfoProvider, (prev, next) {
      if (next.hasValue && !next.isLoading) resync();
    });
    ref.listen(settingsProvider.select((s) => (s.yaraEnabled, s.hashListEnabled)), (_, _) => resync());
    ref.listen(settingsProvider.select((s) => s.abuseChAuthKey), (_, _) => maybeUpdateHashList());
    _timer = Timer.periodic(const Duration(minutes: 30), (_) => maybeUpdateHashList());
    ref.onDispose(() => _timer?.cancel());
    Future.microtask(() async {
      await _load();
      await resync();
      await maybeUpdateHashList();
    });
    return DetectionState(yaraAvailable: ref.read(detectionLayersServiceProvider).yaraAvailable);
  }

  DateTime _now() => ref.read(clockProvider)();

  Future<void> _load() async {
    try {
      final m = await ref.read(settingsRepositoryProvider).readState(_stateKey);
      if (!ref.mounted) return;
      DateTime? t(Object? v) => v is int ? DateTime.fromMillisecondsSinceEpoch(v, isUtc: true) : null;
      state = state.copyWith(
        hashLastAttempt: t(m['lastAttempt']),
        hashLastSuccess: t(m['lastSuccess']),
        hashError: m['lastError'] is String ? m['lastError']! as String : null,
      );
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      await ref.read(settingsRepositoryProvider).writeState(_stateKey, {
        'lastAttempt': state.hashLastAttempt?.millisecondsSinceEpoch,
        'lastSuccess': state.hashLastSuccess?.millisecondsSinceEpoch,
        'lastError': state.hashError,
      });
    } catch (_) {}
  }

  /// The YARA folders in use: the bundled rules, then the user's own.
  List<String> ruleDirs() => [?ref.read(bundledRulesDirProvider), ref.read(appPathsProvider).userRules];

  /// Reloads rules and lists into the engine (after editing rule files, or
  /// when Settings change). Calls are serialised.
  Future<void> resync() => _sync = _sync.then((_) => _apply()).catchError((Object _) {});

  Future<void> _apply() async {
    if (!ref.mounted) return;
    final engine = ref.read(signatureInfoProvider);
    if (!engine.hasValue || engine.hasError) return; // retried when the engine is ready
    final settings = ref.read(settingsProvider);
    final layers = ref.read(detectionLayersServiceProvider);

    if (layers.yaraAvailable) {
      try {
        final r = await layers.setYaraRules(settings.yaraEnabled ? ruleDirs() : const []);
        if (!ref.mounted) return;
        state = state.copyWith(
          yaraRules: r.rules,
          yaraBadFiles: r.badFiles,
          yaraError: r.error,
          clearYaraError: r.error == null,
        );
      } on ScannerException catch (e) {
        if (ref.mounted) state = state.copyWith(yaraError: e.message);
      }
    }
    try {
      final files = settings.hashListEnabled ? ref.read(hashListUpdaterProvider).listFiles() : const <String>[];
      final n = await layers.setHashLists(files);
      if (ref.mounted) state = state.copyWith(hashCount: n, applied: true);
    } on ScannerException catch (e) {
      if (ref.mounted) state = state.copyWith(hashError: e.message, applied: true);
    }
  }

  bool _due(DateTime now) =>
      (state.hashLastSuccess == null || now.difference(state.hashLastSuccess!) >= refreshEvery) &&
      (state.hashLastAttempt == null || now.difference(state.hashLastAttempt!) >= minGap);

  /// Downloads the MalwareBazaar list when it's due (and an Auth-Key is set).
  Future<void> maybeUpdateHashList() async {
    if (!ref.mounted || state.hashUpdating) return;
    final settings = ref.read(settingsProvider);
    if (!settings.hashListEnabled || settings.abuseChAuthKey.trim().isEmpty) return;
    if (_due(_now())) await updateHashList();
  }

  /// Manual "Update now" is allowed a few seconds after the last attempt.
  bool canUpdateNow(DateTime now) =>
      !state.hashUpdating &&
      (state.hashLastAttempt == null || now.difference(state.hashLastAttempt!) >= const Duration(seconds: 10));

  Future<void> updateHashList() async {
    if (state.hashUpdating) return;
    state = state.copyWith(hashUpdating: true, hashLastAttempt: _now());
    try {
      await ref.read(hashListUpdaterProvider).update(authKey: ref.read(settingsProvider).abuseChAuthKey);
      if (!ref.mounted) return;
      state = state.copyWith(hashUpdating: false, hashLastSuccess: _now(), clearHashError: true);
      await resync();
    } on HashListException catch (e) {
      if (ref.mounted) state = state.copyWith(hashUpdating: false, hashError: e.message);
    } catch (e) {
      if (ref.mounted) state = state.copyWith(hashUpdating: false, hashError: e.toString());
    }
    if (ref.mounted) await _save();
  }

  /// Scans a harmless marker file that the bundled test rule matches.
  /// Returns the detection name, or null if nothing matched.
  Future<String?> selfTest() async {
    final dir = await Directory.systemTemp.createTemp('ktr-yara-test');
    final file = File(p.join(dir.path, 'ktr-yara-selftest.txt'));
    await file.writeAsString(
      'KTR-YARA-SELF'
      'TEST-7f3a91c2',
    );
    try {
      final events = await ref
          .read(scannerServiceProvider)
          .scan(ScanRequest(type: ScanType.custom, paths: [file.path]))
          .toList();
      return events.whereType<ScanThreat>().firstOrNull?.threatName;
    } finally {
      await dir.delete(recursive: true);
    }
  }
}

/// A VirusTotal client when the user turned lookups on and entered a key.
final virusTotalClientProvider = Provider<VirusTotalClient?>((ref) {
  final (ready, key) = ref.watch(settingsProvider.select((s) => (s.virusTotalReady, s.virusTotalApiKey.trim())));
  if (!ready) return null;
  return VirusTotalClient(apiKey: key, fetch: ref.watch(httpFetchProvider), clock: ref.watch(clockProvider));
});
