import 'package:hs_core_ffi/hs_core_ffi.dart' show HsCore;

import 'desktop_services.dart';

/// Full-screen detection from the C core (CoreGraphics window list on
/// macOS, SHQueryUserNotificationState on Windows).
class NativeDisplayService implements DisplayService {
  @override
  Future<bool> fullscreenActive() async {
    try {
      return HsCore.fullscreenActive() == 1;
    } on Object {
      return false; // core not loadable: never block anything
    }
  }
}
