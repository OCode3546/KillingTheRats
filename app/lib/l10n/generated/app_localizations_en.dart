// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navScan => 'Scan';

  @override
  String get navProtection => 'Protection';

  @override
  String get navStartup => 'Startup';

  @override
  String get navQuarantine => 'Quarantine';

  @override
  String get navHistory => 'History';

  @override
  String get navSettings => 'Settings';

  @override
  String get dashboardTitle => 'Dashboard';

  @override
  String get dashboardSubtitle => 'Your computer at a glance';

  @override
  String get cardLastScan => 'Last scan';

  @override
  String get cardSignatures => 'Signatures';

  @override
  String get cardThisMonth => 'This month';

  @override
  String get cardEngine => 'Engine';

  @override
  String get never => 'Never';

  @override
  String filesScanned(String count) {
    return '$count files scanned';
  }

  @override
  String threatsBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count threats blocked',
      one: '1 threat blocked',
    );
    return '$_temp0';
  }

  @override
  String scansCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count scans', one: '1 scan');
    return '$_temp0';
  }

  @override
  String get agentRestarting => 'Restarting protection…';

  @override
  String agentFailed(String reason) {
    return 'Protection is not running: $reason.';
  }

  @override
  String get languageTitle => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get languageSubtitle => 'Parts of the app are translated; the rest stays in English for now.';

  @override
  String get protectionTitle => 'Real-time protection';

  @override
  String get protectionSubtitle => 'New and changed files in watched folders are scanned within seconds.';

  @override
  String protectionStatusOn(String files, int threats) {
    String _temp0 = intl.Intl.pluralLogic(
      threats,
      locale: localeName,
      other: '$threats threats found',
      one: '1 threat found',
    );
    return 'On · $files new files checked, $_temp0';
  }

  @override
  String get protectionStarting => 'Starting…';

  @override
  String get protectionWaiting => 'Waiting for the scanner to start…';

  @override
  String get protectionPausedMenuBar => 'Paused from the menu bar until you resume it.';

  @override
  String get protectionPausedTray => 'Paused from the system tray until you resume it.';

  @override
  String get protectionOff => 'Off. New files are only checked when you run a scan.';

  @override
  String get protectionError => 'Stopped because of an error.';

  @override
  String get protectionResume => 'Resume';

  @override
  String get protectionWatchedFolders => 'Watched folders';

  @override
  String protectionStopWatching(String folder) {
    return 'Stop watching $folder';
  }

  @override
  String get protectionNoFolders => 'No folders are watched. Add Downloads or another folder where new files arrive.';

  @override
  String get protectionPickFolder => 'Watch this folder';

  @override
  String get protectionAddFolder => 'Add folder…';

  @override
  String get protectionWhenFound => 'When a threat is found';

  @override
  String get protectionNotify => 'Notify me';

  @override
  String get protectionNotifySubtitle => 'Show a notification and let me decide what to do.';

  @override
  String get protectionAutoQuarantine => 'Quarantine automatically';

  @override
  String get protectionAutoQuarantineSubtitle => 'Move the file into quarantine right away. You can restore it later.';

  @override
  String get protectionRansomware => 'Ransomware';

  @override
  String get protectionRansomwareGuard => 'Warn about ransomware-like activity';

  @override
  String get protectionRansomwareGuardSubtitle =>
      'Alert me right away when many files in the watched folders are suddenly rewritten with encrypted-looking content or a ransom note appears. Files are left where they are.';

  @override
  String get protectionRecent => 'Recent detections';

  @override
  String get protectionNothingFound => 'Nothing found so far.';
}
