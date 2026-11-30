import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Keeps one copy of the app running. The first instance holds an exclusive
/// lock on `instance.lock` and listens on a loopback port (written to
/// `instance.port`); a second instance sends it "show" and exits.
class SingleInstance {
  SingleInstance._(this._lock, this._server, this._portFile);

  final RandomAccessFile _lock;
  final ServerSocket _server;
  final File _portFile;
  final _activations = StreamController<List<String>>.broadcast();

  /// Fires with the second instance's arguments when it asks us to come forward.
  Stream<List<String>> get activations => _activations.stream;

  /// Returns the instance handle, or null if another instance is running (it
  /// has then been asked to show its window).
  static Future<SingleInstance?> acquire(String dataDir, {List<String> args = const []}) async {
    await Directory(dataDir).create(recursive: true);
    final lockFile = File(p.join(dataDir, 'instance.lock'));
    final portFile = File(p.join(dataDir, 'instance.port'));
    final raf = await lockFile.open(mode: FileMode.append);
    try {
      await raf.lock(FileLock.exclusive);
    } on FileSystemException {
      await raf.close();
      await _signalExisting(portFile, args);
      return null;
    }
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    await portFile.writeAsString('${server.port}', flush: true);
    final instance = SingleInstance._(raf, server, portFile);
    server.listen(instance._onClient);
    return instance;
  }

  static Future<void> _signalExisting(File portFile, List<String> args) async {
    try {
      final port = int.parse((await portFile.readAsString()).trim());
      final s = await Socket.connect(InternetAddress.loopbackIPv4, port, timeout: const Duration(seconds: 2));
      s.write(jsonEncode({'cmd': 'show', 'args': args}));
      await s.flush().timeout(const Duration(seconds: 2));
      s.destroy(); // the server reads until EOF
    } catch (_) {
      // The other instance is starting or stuck; nothing more we can do.
    }
  }

  Future<void> _onClient(Socket s) async {
    try {
      final text = await utf8.decoder.bind(s).take(64).join().timeout(const Duration(seconds: 5));
      final msg = jsonDecode(text);
      if (msg is Map && msg['cmd'] == 'show' && !_activations.isClosed) {
        _activations.add([for (final a in (msg['args'] as List? ?? const [])) '$a']);
      }
    } catch (_) {
      // Ignore anything that isn't ours.
    } finally {
      s.destroy();
    }
  }

  Future<void> release() async {
    await _server.close();
    await _activations.close();
    try {
      await _portFile.delete();
    } on FileSystemException {
      // Already gone.
    }
    await _lock.unlock();
    await _lock.close();
  }
}
