import 'dart:ffi';
import 'dart:io';

import 'bindings.g.dart';

/// Set `HS_CORE_LIB` to an absolute path to load a specific build of the
/// core (used by tests that run outside a Flutter app bundle).
const _overrideEnv = 'HS_CORE_LIB';

DynamicLibrary _open() {
  final override = Platform.environment[_overrideEnv];
  if (override != null && override.isNotEmpty) {
    return DynamicLibrary.open(override);
  }
  if (Platform.isMacOS) {
    return DynamicLibrary.open('hs_core_ffi.framework/hs_core_ffi');
  }
  if (Platform.isWindows) {
    return DynamicLibrary.open('hs_core_ffi.dll');
  }
  if (Platform.isLinux) {
    return DynamicLibrary.open('libhs_core_ffi.so');
  }
  throw UnsupportedError('hs_core is not available on ${Platform.operatingSystem}');
}

/// The process-wide bindings. Each isolate that touches the core gets its own
/// instance (globals are per-isolate); the native library itself is shared.
final HsCoreBindings hsBindings = HsCoreBindings(_open());
