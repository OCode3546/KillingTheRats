import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'agent_connection.dart';
import '../../l10n/labels.dart';

enum AgentState {
  /// Connecting for the first time.
  starting,

  /// Connected; requests work.
  ready,

  /// The connection was lost (the agent crashed or was killed); starting it
  /// again. The UI shows "Restarting protection…".
  restarting,

  /// The agent can't be started (binary missing, refuses to run); retried
  /// slowly in the background.
  failed,
}

class AgentStatus {
  const AgentStatus(this.state, {this.message, this.restarts = 0});
  final AgentState state;
  final String? message;

  /// How often the connection was lost since the app started.
  final int restarts;

  @override
  String toString() => 'AgentStatus($state, $message, restarts: $restarts)';
}

/// Starts a detached `hs-agent` process.
typedef AgentLauncher = Future<void> Function(String executable, List<String> args);

Future<void> _launchDetached(String executable, List<String> args) async {
  await Process.start(executable, args, mode: ProcessStartMode.detached);
}

/// Keeps a connection to `hs-agent` alive: connects to a running agent
/// (`agent.json`), starts one if none answers, and after a crash starts it
/// again with a growing back-off. Every lost connection is logged to
/// `logs/agent-supervisor.log` for the diagnostics bundle.
class AgentSupervisor {
  AgentSupervisor({
    required this.dataDir,
    required this.dbDir,
    required this.executable,
    AgentLauncher? launcher,
    this.connectTimeout = const Duration(seconds: 3),
    this.startTimeout = const Duration(seconds: 8),
    DateTime Function()? clock,
  }) : _launch = launcher ?? _launchDetached,
       _clock = clock ?? DateTime.now;

  final String dataDir;
  final String dbDir;

  /// Path of the `hs-agent` binary.
  final String executable;
  final AgentLauncher _launch;
  final Duration connectTimeout;
  final Duration startTimeout;
  final DateTime Function() _clock;

  final _statuses = StreamController<AgentStatus>.broadcast();
  final _events = StreamController<Map<String, Object?>>.broadcast();
  AgentStatus _status = const AgentStatus(AgentState.starting);
  AgentConnection? _conn;
  Completer<AgentConnection> _ready = Completer<AgentConnection>();
  bool _running = false;
  bool _stopped = false;
  int _restarts = 0;
  final _recentCrashes = <DateTime>[];

  AgentStatus get status => _status;
  Stream<AgentStatus> get statuses => _statuses.stream;

  /// Every event (`evt`) from whichever agent is connected.
  Stream<Map<String, Object?>> get events => _events.stream;

  /// The current connection's `hello` reply (null while disconnected).
  Map<String, Object?>? get info => _conn?.info;

  /// Starts connecting in the background. Safe to call more than once.
  void start() {
    if (_running || _stopped) return;
    _running = true;
    unawaited(_loop());
  }

  /// Waits for a connection (starting the supervisor if needed).
  Future<AgentConnection> connection({Duration? timeout}) {
    start();
    final c = _conn;
    if (c != null && !c.isClosed) return Future.value(c);
    final f = _ready.future;
    return timeout == null ? f : f.timeout(timeout, onTimeout: () => throw const AgentDisconnectedException());
  }

  /// Sends one request on the current connection (waiting up to
  /// [waitForAgent] for one).
  Future<Map<String, Object?>> request(
    String cmd, [
    Map<String, Object?> args = const {},
    Duration waitForAgent = const Duration(seconds: 20),
  ]) async {
    final c = await connection(timeout: waitForAgent);
    return c.request(cmd, args);
  }

  void _set(AgentStatus s) {
    _status = s;
    if (!_statuses.isClosed) _statuses.add(s);
  }

  Future<void> _loop() async {
    var attempt = 0;
    while (!_stopped) {
      AgentConnection? conn;
      try {
        conn = await _connectOrLaunch();
      } on Object catch (e) {
        attempt++;
        final crashLoop = _recentCrashes.length >= 5;
        final state = attempt >= 4 || crashLoop ? AgentState.failed : _status.state;
        _set(
          AgentStatus(
            state == AgentState.ready ? AgentState.restarting : state,
            message: crashLoop ? currentL10n().agentCrashLoop : '$e',
            restarts: _restarts,
          ),
        );
        _log('could not reach hs-agent (attempt $attempt): $e');
        await Future<void>.delayed(_backoff(attempt, crashLoop));
        continue;
      }
      if (_stopped) {
        await conn.close();
        break;
      }
      attempt = 0;
      _conn = conn;
      final sub = conn.events.listen(_events.add);
      if (!_ready.isCompleted) _ready.complete(conn);
      _set(AgentStatus(AgentState.ready, restarts: _restarts));

      await conn.closed;
      await sub.cancel();
      _conn = null;
      if (_stopped) break;
      _ready = Completer<AgentConnection>();
      _restarts++;
      final now = _clock();
      _recentCrashes
        ..add(now)
        ..removeWhere((t) => now.difference(t) > const Duration(minutes: 2));
      _log('lost the connection to hs-agent (pid ${conn.info['pid']}); restarting');
      _set(AgentStatus(AgentState.restarting, message: currentL10n().agentRestarting, restarts: _restarts));
    }
  }

  Duration _backoff(int attempt, bool crashLoop) {
    if (crashLoop) return const Duration(minutes: 1);
    const steps = [250, 500, 1000, 2000, 4000, 8000];
    return Duration(milliseconds: steps[(attempt - 1).clamp(0, steps.length - 1)]);
  }

  Future<AgentConnection> _connectOrLaunch() async {
    final existing = AgentEndpoint.read(dataDir);
    if (existing != null) {
      try {
        return await AgentConnection.connect(existing.port, existing.token, timeout: connectTimeout);
      } on Object {
        // Stale agent.json (the agent died): start a new one below.
      }
    }
    if (!File(executable).existsSync()) {
      throw StateError('hs-agent not found at $executable');
    }
    await _launch(executable, ['--data', dataDir, '--db', dbDir]);
    final deadline = _clock().add(startTimeout);
    Object? lastError;
    while (_clock().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final ep = AgentEndpoint.read(dataDir);
      if (ep == null || ep.pid == existing?.pid) continue;
      try {
        return await AgentConnection.connect(ep.port, ep.token, timeout: connectTimeout);
      } on Object catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? TimeoutException('hs-agent did not start', startTimeout);
  }

  void _log(String message) {
    try {
      final dir = Directory(p.join(dataDir, 'logs'))..createSync(recursive: true);
      final file = File(p.join(dir.path, 'agent-supervisor.log'));
      if (file.existsSync() && file.lengthSync() > 512 * 1024) file.writeAsStringSync('');
      file.writeAsStringSync('${_clock().toIso8601String()} $message\n', mode: FileMode.append);
    } on Object {
      // Logging must never break protection.
    }
  }

  /// Disconnects. With [shutdownAgent], also asks the agent to exit (used
  /// when real-time protection is off and the app quits).
  Future<void> stop({bool shutdownAgent = false}) async {
    _stopped = true;
    final c = _conn;
    if (c != null && shutdownAgent) {
      try {
        await c.request('shutdown').timeout(const Duration(seconds: 3));
      } on Object {
        // Already gone.
      }
    }
    await c?.close();
    _conn = null;
    await _statuses.close();
    await _events.close();
  }

  /// Finds the agent binary: `KTR_AGENT`, next to the app's executable
  /// (macOS `Contents/MacOS`, Windows next to the .exe), or `core/build`
  /// above the current folder (development).
  static String? locate({Map<String, String>? environment, String? resolvedExecutable, String? currentDir}) {
    final env = environment ?? Platform.environment;
    final exeName = Platform.isWindows ? 'hs-agent.exe' : 'hs-agent';
    final fromEnv = env['KTR_AGENT'];
    if (fromEnv != null && fromEnv.isNotEmpty) return File(fromEnv).existsSync() ? fromEnv : null;
    final exeDir = p.dirname(resolvedExecutable ?? Platform.resolvedExecutable);
    for (final c in [p.join(exeDir, exeName), p.join(exeDir, '..', 'Helpers', exeName)]) {
      if (File(c).existsSync()) return p.normalize(c);
    }
    var dir = Directory(currentDir ?? Directory.current.path).absolute;
    for (var i = 0; i < 6; i++) {
      for (final build in ['build', 'build-shared']) {
        final c = p.join(dir.path, 'core', build, exeName);
        if (File(c).existsSync()) return p.normalize(c);
      }
      if (dir.parent.path == dir.path) break;
      dir = dir.parent;
    }
    return null;
  }
}
