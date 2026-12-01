import 'dart:async';
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

import 'bindings.g.dart';
import 'library.dart';
import 'native_util.dart';
import 'types.dart';

/// Real-time protection on top of `hs_watch_*`.
///
/// The C watcher runs its own threads (OS file events, debounce, a scan
/// pool that shares the engine). Each result is heap-copied by C and posted
/// to the isolate that started the watcher through a
/// `NativeCallable.listener`; the Dart side frees it with
/// `hs_watch_event_free` after reading it.
class HsWatcher {
  HsWatcher._(this._address, this._callable, this._controller);

  final int _address;
  final NativeCallable<hs_watch_cbFunction> _callable;
  final StreamController<HsWatchEvent> _controller;
  Future<void>? _stopping;

  /// Results as files are scanned. Broadcast: events with no listener are dropped.
  Stream<HsWatchEvent> get events => _controller.stream;

  bool get isStopped => _stopping != null;

  /// Starts watching [paths] (existing folders) with the engine at
  /// [engineAddress]. Throws [HsException] ([HsStatus.notFound] for a missing
  /// folder, [HsStatus.unsupported] on platforms without a watcher).
  static HsWatcher start({
    required int engineAddress,
    required List<String> paths,
    HsWatchOptions options = const HsWatchOptions(),
  }) {
    final controller = StreamController<HsWatchEvent>.broadcast();

    void onEvent(Pointer<hs_watch_event> evp, Pointer<Void> user) {
      try {
        final e = _convert(evp.ref);
        if (!controller.isClosed) controller.add(e);
      } catch (_) {
        // A malformed event must not take the listener down.
      } finally {
        hsBindings.hs_watch_event_free(evp);
      }
    }

    final callable = NativeCallable<hs_watch_cbFunction>.listener(onEvent);
    final arena = Arena();
    try {
      final opts = arena<hs_watch_opts>();
      hsBindings.hs_watch_opts_init(opts);
      opts.ref
        ..settle_ms = options.settle.inMilliseconds
        ..threads = options.threads
        ..max_file_size = options.maxFileSize
        ..report_clean = options.reportClean ? 1 : 0
        ..behavior = options.behavior ? 1 : 0;
      if (options.behaviorThreshold > 0) opts.ref.behavior_threshold = options.behaviorThreshold;
      if (options.behaviorWindow > Duration.zero) opts.ref.behavior_window_ms = options.behaviorWindow.inMilliseconds;
      if (options.exclusions.isNotEmpty) {
        final excl = arena<Pointer<Char>>(options.exclusions.length + 1);
        for (var i = 0; i < options.exclusions.length; i++) {
          excl[i] = options.exclusions[i].toNativeUtf8(allocator: arena).cast();
        }
        excl[options.exclusions.length] = nullptr;
        opts.ref.exclusions = excl;
      }
      final vault = options.quarantineDir;
      if (vault != null && vault.isNotEmpty) opts.ref.quarantine_dir = vault.toNativeUtf8(allocator: arena).cast();

      final cPaths = arena<Pointer<Char>>(paths.isEmpty ? 1 : paths.length);
      for (var i = 0; i < paths.length; i++) {
        cPaths[i] = paths[i].toNativeUtf8(allocator: arena).cast();
      }
      final out = arena<Pointer<hs_watcher>>();
      final rc = hsBindings.hs_watch_start(
        Pointer<hs_engine>.fromAddress(engineAddress),
        cPaths,
        paths.length,
        opts,
        callable.nativeFunction,
        nullptr,
        out,
      );
      if (rc != hs_status.HS_OK) {
        callable.close();
        controller.close();
        throw HsException(HsStatus.fromCode(rc), paths.join(', '));
      }
      return HsWatcher._(out.value.address, callable, controller);
    } finally {
      arena.releaseAll();
    }
  }

  /// Treats [path] as changed (as if the OS had reported it).
  void notify(String path) {
    if (isStopped) return;
    withCString(path, (p) => hsBindings.hs_watch_notify(Pointer<hs_watcher>.fromAddress(_address), p));
  }

  /// Stops watching. Waits for in-flight scans on a helper isolate so the
  /// caller's event loop keeps running.
  Future<void> stop() => _stopping ??= _stop();

  Future<void> _stop() async {
    final address = _address;
    await Isolate.run(() => hsBindings.hs_watch_stop(Pointer<hs_watcher>.fromAddress(address)));
    // Let events that C posted before it stopped reach onEvent (and be freed).
    await Future<void>.delayed(const Duration(milliseconds: 50));
    _callable.close();
    await _controller.close();
  }

  static HsWatchEvent _convert(hs_watch_event ev) {
    final path = cString(ev.path) ?? '';
    final size = ev.size;
    switch (ev.type) {
      case hs_watch_event_type.HS_WATCH_THREAT:
        final vaultName = cString(ev.vault_name);
        final sha = cString(ev.sha256);
        return HsWatchThreat(
          path,
          size,
          threatName: cString(ev.threat_name) ?? 'Unknown',
          vaultEntry: vaultName == null ? null : HsVaultEntry(vaultName, sha ?? ''),
          quarantineStatus: ev.quarantine_status < 0 ? null : HsStatus.fromCode(ev.quarantine_status),
          quarantineError: cString(ev.error_message),
          source: HsDetectionSource.fromCode(ev.source),
          severity: HsSeverity.fromCode(ev.severity),
        );
      case hs_watch_event_type.HS_WATCH_BEHAVIOR:
        return HsWatchBehavior(
          path,
          threatName: cString(ev.threat_name) ?? 'Behavior.Ransomware',
          files: ev.file_count,
          notes: ev.note_count,
        );
      case hs_watch_event_type.HS_WATCH_ERROR:
        return HsWatchError(path, size, cString(ev.error_message) ?? 'error', ev.error_code);
      default:
        return HsWatchClean(path, size);
    }
  }
}
