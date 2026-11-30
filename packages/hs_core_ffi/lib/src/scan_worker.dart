import 'dart:async';
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

import 'bindings.g.dart';
import 'library.dart';
import 'native_util.dart';
import 'types.dart';
import 'watcher.dart';

/// Owns the ClamAV engine in a long-lived background isolate.
///
/// Creating the engine takes seconds and ~1 GB of RAM, so it is done once.
/// Scans run on the worker isolate (the C callback fires synchronously on
/// that thread); events are forwarded to the caller through a [SendPort], so
/// the UI isolate never blocks. [cancel] works from the calling isolate by
/// writing to shared native memory and calling `hs_scan_cancel`, which is
/// thread-safe. [reload] builds the new engine on a helper isolate and swaps
/// it in under the core's lock, so running scans and watchers keep going.
class ScanWorker {
  ScanWorker._(this._toWorker, this._fromWorker, this._engineAddress, this._cancelFlagAddress, this._info);

  final SendPort _toWorker;
  final ReceivePort _fromWorker;
  final int _engineAddress;
  final int _cancelFlagAddress;
  HsEngineInfo _info;

  final _scans = <int, StreamController<HsEvent>>{};
  final _watchers = <HsWatcher>{};
  final _disposed = Completer<void>();
  Future<HsEngineInfo>? _reloading;
  int _nextId = 1;
  bool _isDisposed = false;

  /// Signature info as of the last create/reload.
  HsEngineInfo get info => _info;

  /// True while at least one scan has been started and not finished.
  bool get isScanning => _scans.isNotEmpty;

  /// Starts the worker isolate and loads signatures from [dbDir].
  /// Throws [HsException] if the engine cannot be created.
  static Future<ScanWorker> spawn({required String dbDir}) async {
    final port = ReceivePort('hs-scan-worker');
    final first = Completer<Object?>();
    ScanWorker? worker;

    port.listen((msg) {
      if (!first.isCompleted) {
        first.complete(msg);
      } else {
        worker?._onMessage(msg);
      }
    });

    try {
      await Isolate.spawn(_workerMain, _Boot(port.sendPort, dbDir), debugName: 'hs-scan-worker');
    } catch (_) {
      port.close();
      rethrow;
    }

    final reply = await first.future;
    switch (reply) {
      case _Ready r:
        worker = ScanWorker._(r.inbox, port, r.engineAddress, r.cancelFlagAddress, r.info);
        return worker;
      case _Failed f:
        port.close();
        throw HsException(f.status, f.detail);
      default:
        port.close();
        throw StateError('unexpected worker reply: $reply');
    }
  }

  /// Scans [paths] one after another and returns a single stream of events
  /// that always ends with [HsDone]. Paths that don't exist are skipped when
  /// more than one path is given.
  Stream<HsEvent> scan(List<String> paths, {HsScanOptions options = const HsScanOptions()}) {
    _checkAlive();
    final id = _nextId++;
    final controller = StreamController<HsEvent>();
    _scans[id] = controller;
    _toWorker.send(_ScanCmd(id, List.unmodifiable(paths), options));
    return controller.stream;
  }

  /// Cancels every scan started so far. The running scan stops after the
  /// current file and still emits [HsDone] with [HsStatus.cancelled].
  void cancel() {
    if (_isDisposed) return;
    Pointer<Int64>.fromAddress(_cancelFlagAddress).value = _nextId - 1;
    hsBindings.hs_scan_cancel(Pointer<hs_engine>.fromAddress(_engineAddress));
  }

  /// Holds running scans before their next file (thread-safe, like
  /// [cancel]). Real-time protection keeps scanning.
  void pause(bool paused) {
    if (_isDisposed) return;
    hsBindings.hs_scan_pause(Pointer<hs_engine>.fromAddress(_engineAddress), paused ? 1 : 0);
  }

  /// Rebuilds the engine from the signature folder (after an update) and
  /// swaps it in. Scans and watchers keep running meanwhile. Keeps the old
  /// engine if loading fails ([HsException]).
  Future<HsEngineInfo> reload() {
    _checkAlive();
    return _reloading ??= _reload().whenComplete(() => _reloading = null);
  }

  Future<HsEngineInfo> _reload() async {
    final address = _engineAddress;
    final rc = await Isolate.run(() => hsBindings.hs_engine_reload(Pointer<hs_engine>.fromAddress(address)));
    if (rc != hs_status.HS_OK) throw HsException(HsStatus.fromCode(rc));
    _info = _readInfo(hsBindings, Pointer<hs_engine>.fromAddress(address));
    return _info;
  }

  /// Compiles the YARA rules in [dirs] (recursively; missing folders are
  /// ignored) and uses them for every scan and watcher from now on. An empty
  /// list removes them. Throws [HsException] ([HsStatus.unsupported] when
  /// the core was built without libyara).
  Future<HsYaraLoad> setYaraRules(List<String> dirs) async {
    _checkAlive();
    final address = _engineAddress;
    final list = List<String>.of(dirs);
    final r = await Isolate.run(() => _setYara(address, list));
    if (r.$1 != hs_status.HS_OK) throw HsException(HsStatus.fromCode(r.$1), r.$4);
    return HsYaraLoad(rules: r.$2, badFiles: r.$3, firstError: r.$4);
  }

  /// Loads SHA-256 lists (one hash per line). An empty list removes them.
  /// Returns the number of distinct hashes now active.
  Future<int> setHashLists(List<String> files) async {
    _checkAlive();
    final address = _engineAddress;
    final list = List<String>.of(files);
    final r = await Isolate.run(() => _setHashes(address, list));
    if (r.$1 != hs_status.HS_OK) throw HsException(HsStatus.fromCode(r.$1));
    return r.$2;
  }

  /// Starts real-time protection on [paths] with this worker's engine.
  /// The watcher is stopped automatically by [dispose].
  HsWatcher watch(List<String> paths, {HsWatchOptions options = const HsWatchOptions()}) {
    _checkAlive();
    final w = HsWatcher.start(engineAddress: _engineAddress, paths: paths, options: options);
    _watchers.add(w);
    return w;
  }

  /// Stops [watcher] (same as `watcher.stop()`, and forgets it).
  Future<void> unwatch(HsWatcher watcher) async {
    _watchers.remove(watcher);
    await watcher.stop();
  }

  /// Frees the engine and stops the isolate. Cancels a running scan and
  /// stops watchers first.
  Future<void> dispose() async {
    if (_isDisposed) return _disposed.future;
    cancel();
    _isDisposed = true;
    final watchers = List.of(_watchers);
    _watchers.clear();
    await Future.wait(watchers.map((w) => w.stop()));
    try {
      await _reloading;
    } catch (_) {}
    _toWorker.send(const _DisposeCmd());
    await _disposed.future.timeout(const Duration(seconds: 30), onTimeout: () {});
    _fromWorker.close();
  }

  void _checkAlive() {
    if (_isDisposed) throw StateError('ScanWorker has been disposed');
  }

  void _onMessage(Object? msg) {
    switch (msg) {
      case _ScanEvent(:final id, :final event):
        final c = _scans[id];
        if (c == null) return;
        c.add(event);
        if (event is HsDone) {
          _scans.remove(id);
          c.close();
        }
      case _Disposed():
        for (final c in _scans.values) {
          c.add(const HsDone(HsCounters(), HsStatus.cancelled));
          c.close();
        }
        _scans.clear();
        if (!_disposed.isCompleted) _disposed.complete();
    }
  }
}

// --------------------------------------------------------------------------
// Messages (same isolate group, so plain Dart objects can be sent).

class _Boot {
  const _Boot(this.reply, this.dbDir);
  final SendPort reply;
  final String dbDir;
}

class _Ready {
  const _Ready(this.inbox, this.engineAddress, this.cancelFlagAddress, this.info);
  final SendPort inbox;
  final int engineAddress;
  final int cancelFlagAddress;
  final HsEngineInfo info;
}

class _Failed {
  const _Failed(this.status, [this.detail]);
  final HsStatus status;
  final String? detail;
}

class _ScanCmd {
  const _ScanCmd(this.id, this.paths, this.options);
  final int id;
  final List<String> paths;
  final HsScanOptions options;
}

class _DisposeCmd {
  const _DisposeCmd();
}

class _ScanEvent {
  const _ScanEvent(this.id, this.event);
  final int id;
  final HsEvent event;
}

class _Disposed {
  const _Disposed();
}

// --------------------------------------------------------------------------
// Detection layers (run on a helper isolate: compiling rules takes a moment).

Pointer<Pointer<Char>> _cStrings(Arena arena, List<String> items) {
  final out = arena<Pointer<Char>>(items.isEmpty ? 1 : items.length);
  for (var i = 0; i < items.length; i++) {
    out[i] = items[i].toNativeUtf8(allocator: arena).cast();
  }
  return out;
}

(int, int, int, String?) _setYara(int engineAddress, List<String> dirs) => using((arena) {
  final rules = arena<Uint32>();
  final bad = arena<Uint32>();
  const cap = 1024;
  final err = arena<Char>(cap);
  final rc = hsBindings.hs_engine_set_yara_rules(
    Pointer<hs_engine>.fromAddress(engineAddress),
    _cStrings(arena, dirs),
    dirs.length,
    rules,
    bad,
    err,
    cap,
  );
  final message = cString(err);
  return (rc, rules.value, bad.value, message == null || message.isEmpty ? null : message);
});

(int, int) _setHashes(int engineAddress, List<String> files) => using((arena) {
  final count = arena<Uint64>();
  final rc = hsBindings.hs_engine_set_hash_lists(
    Pointer<hs_engine>.fromAddress(engineAddress),
    _cStrings(arena, files),
    files.length,
    count,
  );
  return (rc, count.value);
});

// --------------------------------------------------------------------------
// Worker isolate.

HsEngineInfo _readInfo(HsCoreBindings b, Pointer<hs_engine> e) {
  final t = b.hs_engine_db_time(e);
  return HsEngineInfo(
    dbVersion: cString(b.hs_engine_db_version(e)) ?? '',
    dbTime: t == 0 ? null : DateTime.fromMillisecondsSinceEpoch(t * 1000, isUtc: true),
    signatureCount: b.hs_engine_signature_count(e),
    coreVersion: cString(b.hs_version()) ?? '',
  );
}

void _workerMain(_Boot boot) {
  final HsCoreBindings b;
  try {
    b = hsBindings;
  } catch (e) {
    boot.reply.send(_Failed(HsStatus.initFailed, 'could not load hs_core: $e'));
    return;
  }

  final out = calloc<Pointer<hs_engine>>();
  final rc = withCString(boot.dbDir, (p) => b.hs_engine_create(p, out));
  final engine = out.value;
  calloc.free(out);
  if (rc != hs_status.HS_OK) {
    boot.reply.send(_Failed(HsStatus.fromCode(rc), boot.dbDir));
    return;
  }

  final cancelFlag = calloc<Int64>()..value = 0;
  final inbox = ReceivePort('hs-scan-worker-inbox');
  boot.reply.send(_Ready(inbox.sendPort, engine.address, cancelFlag.address, _readInfo(b, engine)));

  inbox.listen((msg) {
    switch (msg) {
      case _ScanCmd cmd:
        _runScan(b, engine, cancelFlag, cmd, boot.reply);
      case _DisposeCmd():
        b.hs_engine_destroy(engine);
        calloc.free(cancelFlag);
        inbox.close();
        Isolate.exit(boot.reply, const _Disposed());
    }
  });
}

void _runScan(HsCoreBindings b, Pointer<hs_engine> engine, Pointer<Int64> cancelFlag, _ScanCmd cmd, SendPort reply) {
  var base = const HsCounters();
  var current = const HsCounters();
  var status = HsStatus.ok;
  String? errorMessage;

  bool cancelRequested() => cancelFlag.value >= cmd.id;
  void send(HsEvent e) => reply.send(_ScanEvent(cmd.id, e));

  void onEvent(Pointer<hs_event> evp, Pointer<Void> user) {
    try {
      final ev = evp.ref;
      current = HsCounters(
        filesScanned: ev.files_scanned,
        bytesScanned: ev.bytes_scanned,
        threatsFound: ev.threats_found,
        filesSkipped: ev.files_skipped,
        errors: ev.errors,
        filesCached: ev.files_cached,
      );
      switch (ev.type) {
        case hs_event_type.HS_EVT_FILE_START:
          // Closes the race where cancel() lands between two paths.
          if (cancelRequested()) b.hs_scan_cancel(engine);
        case hs_event_type.HS_EVT_PROGRESS:
          send(HsProgress(base + current, cString(ev.path)));
        case hs_event_type.HS_EVT_THREAT:
          send(
            HsThreat(
              cString(ev.path) ?? '',
              cString(ev.threat_name) ?? 'Unknown',
              source: HsDetectionSource.fromCode(ev.source),
              severity: HsSeverity.fromCode(ev.severity),
            ),
          );
        case hs_event_type.HS_EVT_FILE_ERROR:
          send(HsFileError(cString(ev.path) ?? '', cString(ev.error_message) ?? 'error', ev.error_code));
        default:
          break;
      }
    } catch (_) {
      // Never let an exception unwind into C.
    }
  }

  final callback = NativeCallable<hs_event_cbFunction>.isolateLocal(onEvent);
  final opts = calloc<hs_scan_opts>();
  final excl = calloc<Pointer<Char>>(cmd.options.exclusions.length + 1);
  try {
    b.hs_scan_opts_init(opts);
    opts.ref
      ..recursive = cmd.options.recursive ? 1 : 0
      ..follow_symlinks = cmd.options.followSymlinks ? 1 : 0
      ..skip_cloud_placeholders = cmd.options.skipCloudPlaceholders ? 1 : 0
      ..max_file_size = cmd.options.maxFileSize
      ..threads = cmd.options.threads
      ..low_priority = cmd.options.lowPriority ? 1 : 0;
    for (var i = 0; i < cmd.options.exclusions.length; i++) {
      excl[i] = cmd.options.exclusions[i].toNativeUtf8(allocator: calloc).cast();
    }
    excl[cmd.options.exclusions.length] = nullptr;
    opts.ref.exclusions = cmd.options.exclusions.isEmpty ? nullptr : excl;

    final single = cmd.paths.length == 1;
    for (final path in cmd.paths) {
      if (cancelRequested()) {
        status = HsStatus.cancelled;
        break;
      }
      current = const HsCounters();
      final rc = withCString(path, (p) => b.hs_scan_path(engine, p, opts, callback.nativeFunction, nullptr));
      base = base + current;
      final st = HsStatus.fromCode(rc);
      if (st == HsStatus.cancelled) {
        status = HsStatus.cancelled;
        break;
      }
      if (st != HsStatus.ok) {
        if (single) {
          status = st;
          errorMessage = path;
        } else if (st != HsStatus.notFound) {
          send(HsFileError(path, st.message, -rc));
        }
      }
    }
  } finally {
    for (var i = 0; i < cmd.options.exclusions.length; i++) {
      calloc.free(excl[i]);
    }
    calloc.free(excl);
    calloc.free(opts);
    callback.close();
  }

  send(HsDone(base, status, errorMessage));
}
