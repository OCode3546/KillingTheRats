import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/services/single_instance.dart';

/// The Dart SDK's own binary. (Flutter's `bin/dart` wrapper would wait on the
/// lock that the running `flutter test` holds.)
String? dartBinary() {
  final exe = Platform.resolvedExecutable;
  final i = exe.indexOf('${Platform.pathSeparator}cache${Platform.pathSeparator}');
  if (i < 0) return null;
  final sdk = '${exe.substring(0, i)}/cache/dart-sdk/bin/dart${Platform.isWindows ? '.exe' : ''}';
  return File(sdk).existsSync() ? sdk : null;
}

void main() {
  final dart = dartBinary();

  test('a second instance is refused and asks the first to show itself', () async {
    final dir = await Directory.systemTemp.createTemp('ktr_single');
    addTearDown(() => dir.delete(recursive: true));

    final first = await SingleInstance.acquire(dir.path);
    expect(first, isNotNull);
    final activation = first!.activations.first;

    // File locks are per process, so the second instance is a child process
    // running a tiny script that does what SingleInstance.acquire does.
    final script = File('${dir.path}/second.dart')
      ..writeAsStringSync('''
import 'dart:io';
Future<void> main() async {
  final raf = await File(r'${dir.path}/instance.lock').open(mode: FileMode.append);
  try {
    await raf.lock(FileLock.exclusive);
    stdout.write('locked');
  } on FileSystemException {
    final port = int.parse(File(r'${dir.path}/instance.port').readAsStringSync());
    final s = await Socket.connect(InternetAddress.loopbackIPv4, port);
    s.write('{"cmd":"show","args":["--from-test"]}');
    await s.flush();
    s.destroy();
    stdout.write('refused');
  }
}
''');
    final proc = await Process.start(dart!, [script.path]);
    final out = StringBuffer();
    proc.stdout.listen((d) => out.write(String.fromCharCodes(d)));
    proc.stderr.listen((d) => out.write(String.fromCharCodes(d)));
    final code = await proc.exitCode.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        proc.kill();
        return -99;
      },
    );
    expect('$code $out', '0 refused');
    expect(await activation.timeout(const Duration(seconds: 5)), ['--from-test']);

    await first.release();
    final again = await SingleInstance.acquire(dir.path);
    expect(again, isNotNull);
    await again!.release();
  }, skip: dart == null ? 'Dart SDK binary not found' : null);
}
