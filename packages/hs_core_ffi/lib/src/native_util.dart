import 'dart:convert';
import 'dart:ffi';

import 'package:ffi/ffi.dart';

/// Copies a C string into Dart. Tolerates invalid UTF-8 (odd file names).
String? cString(Pointer<Char> p) {
  if (p == nullptr) return null;
  final u = p.cast<Utf8>();
  final len = u.length;
  return utf8.decode(p.cast<Uint8>().asTypedList(len), allowMalformed: true);
}

/// Runs [body] with [s] as a temporary NUL-terminated UTF-8 string.
R withCString<R>(String s, R Function(Pointer<Char> p) body) {
  final p = s.toNativeUtf8(allocator: calloc);
  try {
    return body(p.cast());
  } finally {
    calloc.free(p);
  }
}
