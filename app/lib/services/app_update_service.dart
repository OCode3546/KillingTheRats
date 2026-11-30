import 'package:auto_updater/auto_updater.dart';

/// Where the signed appcast lives. Release builds pass it in:
///   flutter build macos --dart-define=KTR_UPDATE_FEED=https://github.com/OWNER/REPO/releases/latest/download/appcast.xml
/// (release.yml fills in the repository). Empty = updates off (dev builds).
const kUpdateFeed = String.fromEnvironment('KTR_UPDATE_FEED');

/// App self-update (Phase 9): Sparkle on macOS, WinSparkle on Windows,
/// reading a signed appcast. Sparkle checks the EdDSA signature of every
/// download against the public key in Info.plist (SUPublicEDKey) /
/// the WinSparkle resource before installing it.
abstract class AppUpdateService {
  /// False in development builds without a feed.
  bool get isConfigured;

  /// Starts background checks (once a day).
  Future<void> init();

  /// "Check for updates…": shows Sparkle's own dialog.
  Future<void> checkNow();
}

class SparkleUpdateService implements AppUpdateService {
  SparkleUpdateService({this.feedUrl = kUpdateFeed});

  final String feedUrl;
  bool _ready = false;

  @override
  bool get isConfigured => feedUrl.isNotEmpty;

  @override
  Future<void> init() async {
    if (!isConfigured || _ready) return;
    try {
      await autoUpdater.setFeedURL(feedUrl);
      await autoUpdater.setScheduledCheckInterval(86400);
      await autoUpdater.checkForUpdates(inBackground: true);
      _ready = true;
    } on Object {
      // No Sparkle framework (unbundled dev build): stay quiet.
    }
  }

  @override
  Future<void> checkNow() async {
    if (!isConfigured) return;
    await init();
    await autoUpdater.checkForUpdates(inBackground: false);
  }
}

class NoopAppUpdateService implements AppUpdateService {
  int checks = 0;

  @override
  bool get isConfigured => false;

  @override
  Future<void> init() async {}

  @override
  Future<void> checkNow() async => checks++;
}
