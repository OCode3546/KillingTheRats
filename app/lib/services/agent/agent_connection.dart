import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// What `hs-agent` writes to `agent.json` in the data folder (mode 0600).
class AgentEndpoint {
  const AgentEndpoint({required this.port, required this.token, required this.pid});

  final int port;
  final String token;
  final int pid;

  static const fileName = 'agent.json';

  /// Reads the endpoint file, or null when it is missing or malformed.
  static AgentEndpoint? read(String dataDir) {
    try {
      final file = File('$dataDir${Platform.pathSeparator}$fileName');
      if (!file.existsSync()) return null;
      final json = jsonDecode(file.readAsStringSync());
      if (json is! Map) return null;
      final port = json['port'], token = json['token'], pid = json['pid'];
      if (port is! int || token is! String || pid is! int || token.length != 64) return null;
      return AgentEndpoint(port: port, token: token, pid: pid);
    } on Object {
      return null;
    }
  }
}

/// The agent answered a request with `"ok": false`. [status] is the core's
/// `hs_status` code (see `hs_core.h`).
class AgentRequestException implements Exception {
  const AgentRequestException(this.command, this.status, this.message);
  final String command;
  final int status;
  final String message;

  static const args = 1, init = 2, db = 3, io = 4, cancelled = 5, noMemory = 6;
  static const exists = 7, notFound = 8, verify = 9, unsupported = 10;

  @override
  String toString() => 'hs-agent $command: $message (status $status)';
}

/// The connection to the agent went away before a reply arrived.
class AgentDisconnectedException implements Exception {
  const AgentDisconnectedException([this.message = 'The scanner process stopped.']);
  final String message;

  @override
  String toString() => message;
}

/// One authenticated connection to `hs-agent`: newline-delimited JSON over
/// loopback TCP. Requests carry an `id`; replies echo it. Everything with an
/// `evt` field is an event and goes to [events].
class AgentConnection {
  AgentConnection._(this._socket, this.info);

  final Socket _socket;

  /// The agent's reply to `hello`: engine state, versions, counts.
  final Map<String, Object?> info;

  final _pending = <int, Completer<Map<String, Object?>>>{};

  /// Single-subscription so events that arrive right after `hello` (the
  /// agent replays watcher events from while the UI was closed) are buffered
  /// until the supervisor listens.
  final _events = StreamController<Map<String, Object?>>();
  final _closed = Completer<void>();
  int _nextId = 2;

  Stream<Map<String, Object?>> get events => _events.stream;

  /// Completes when the socket closes for any reason.
  Future<void> get closed => _closed.future;
  bool get isClosed => _closed.isCompleted;

  /// Connects to 127.0.0.1:[port] and authenticates with [token].
  static Future<AgentConnection> connect(
    int port,
    String token, {
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final socket = await Socket.connect(InternetAddress.loopbackIPv4, port, timeout: timeout);
    socket.setOption(SocketOption.tcpNoDelay, true);
    final lines = socket.cast<List<int>>().transform(utf8.decoder).transform(const LineSplitter());
    final first = Completer<Map<String, Object?>>();
    final early = <Map<String, Object?>>[];
    var ended = false;
    AgentConnection? conn;
    late final StreamSubscription<String> sub;
    sub = lines.listen(
      (line) {
        final msg = _decode(line);
        if (msg == null) return;
        if (conn != null) {
          conn._dispatch(msg);
        } else if (!first.isCompleted) {
          first.complete(msg);
        } else {
          early.add(msg);
        }
      },
      onError: (Object e) {
        ended = true;
        if (!first.isCompleted) first.completeError(e);
        conn?._shutdown();
      },
      onDone: () {
        ended = true;
        if (!first.isCompleted) {
          first.completeError(const AgentDisconnectedException('The agent closed the connection.'));
        }
        conn?._shutdown();
      },
      cancelOnError: true,
    );
    socket.write('${jsonEncode({'id': 1, 'cmd': 'hello', 'token': token})}\n');
    try {
      final hello = await first.future.timeout(timeout);
      if (hello['ok'] != true) throw const AgentDisconnectedException('The agent refused the connection.');
      final created = AgentConnection._(socket, hello);
      created._sub = sub;
      early.forEach(created._dispatch);
      conn = created;
      if (ended) created._shutdown();
      return created;
    } catch (_) {
      await sub.cancel();
      socket.destroy();
      rethrow;
    }
  }

  StreamSubscription<String>? _sub;

  static Map<String, Object?>? _decode(String line) {
    try {
      final v = jsonDecode(line);
      return v is Map<String, Object?> ? v : null;
    } on FormatException {
      return null;
    }
  }

  void _dispatch(Map<String, Object?> msg) {
    if (msg.containsKey('evt')) {
      _events.add(msg);
      return;
    }
    final id = msg['id'];
    if (id is! int) return;
    final c = _pending.remove(id);
    if (c == null) return;
    c.complete(msg);
  }

  /// Sends [cmd] with [args] and returns the reply. Throws
  /// [AgentRequestException] for an error reply and
  /// [AgentDisconnectedException] if the agent goes away.
  Future<Map<String, Object?>> request(String cmd, [Map<String, Object?> args = const {}]) async {
    if (isClosed) throw const AgentDisconnectedException();
    final id = _nextId++;
    final c = Completer<Map<String, Object?>>();
    _pending[id] = c;
    try {
      _socket.write('${jsonEncode({...args, 'id': id, 'cmd': cmd})}\n');
    } on Object {
      _pending.remove(id);
      throw const AgentDisconnectedException();
    }
    final reply = await c.future;
    if (reply['ok'] != true) {
      final status = reply['status'];
      throw AgentRequestException(cmd, status is int ? status : -1, '${reply['error'] ?? 'request failed'}');
    }
    return reply;
  }

  /// Sends a request and returns its id without waiting for the reply
  /// (scans: their events can arrive before the caller awaits).
  int send(String cmd, Map<String, Object?> args, {void Function(Object error)? onError}) {
    final id = _nextId++;
    final c = Completer<Map<String, Object?>>();
    _pending[id] = c;
    c.future.then((reply) {
      if (reply['ok'] != true) {
        final status = reply['status'];
        onError?.call(AgentRequestException(cmd, status is int ? status : -1, '${reply['error'] ?? 'request failed'}'));
      }
    }, onError: (Object e) => onError?.call(e));
    try {
      _socket.write('${jsonEncode({...args, 'id': id, 'cmd': cmd})}\n');
    } on Object catch (e) {
      _pending.remove(id);
      onError?.call(e);
    }
    return id;
  }

  void _shutdown() {
    if (_closed.isCompleted) return;
    for (final c in _pending.values) {
      if (!c.isCompleted) c.completeError(const AgentDisconnectedException());
    }
    _pending.clear();
    _closed.complete();
    _events.close();
    _socket.destroy();
  }

  Future<void> close() async {
    await _sub?.cancel();
    _shutdown();
  }
}
