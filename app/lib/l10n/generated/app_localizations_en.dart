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

  @override
  String get scanTitle => 'Scan';

  @override
  String get scanSubtitle => 'Choose what to check for malware';

  @override
  String get scanBlockedSignatures =>
      'Virus signatures are missing, so scans can’t run yet. See the Dashboard for how to fix this.';

  @override
  String scanBlockedEngine(String reason) {
    return 'The scanner could not be started: $reason';
  }

  @override
  String get unknownError => 'unknown error';

  @override
  String get scanOpenDashboard => 'Open Dashboard';

  @override
  String get scanRunning => 'A scan is running.';

  @override
  String get scanViewProgress => 'View progress';

  @override
  String get scanQuickTitle => 'Quick scan';

  @override
  String get scanQuickDescription =>
      'Checks the places malware usually lands or hides: downloads, desktop, documents and programs that start automatically. Takes a few minutes.';

  @override
  String get scanQuickStart => 'Start Quick Scan';

  @override
  String get scanFullTitle => 'Full scan';

  @override
  String get scanFullDescription =>
      'Checks every file on your computer, including inside archives. Can take an hour or more; you can keep working meanwhile.';

  @override
  String get scanFullStart => 'Start Full Scan';

  @override
  String scanRemovePath(String path) {
    return 'Remove $path';
  }

  @override
  String get scanPickFolderConfirm => 'Scan this folder';

  @override
  String get scanPickFilesConfirm => 'Scan';

  @override
  String get scanCustomTitle => 'Custom scan';

  @override
  String get scanCustomDescription => 'Pick folders or files, or drag them onto this card.';

  @override
  String get scanDropToAdd => 'Drop to add';

  @override
  String get scanDropHere => 'Drop files or folders here';

  @override
  String get scanChooseFolder => 'Choose folder…';

  @override
  String get scanChooseFiles => 'Choose files…';

  @override
  String get scanCustomStart => 'Start Custom Scan';

  @override
  String get scanTypeQuick => 'Quick scan';

  @override
  String get scanTypeFull => 'Full scan';

  @override
  String get scanTypeCustom => 'Custom scan';

  @override
  String get scanTypeScheduled => 'Scheduled scan';

  @override
  String get scanTypeRealtime => 'Real-time protection';

  @override
  String get sourceYara => 'YARA rule';

  @override
  String get sourceHashList => 'Hash list';

  @override
  String get sourceHeuristic => 'Heuristic';

  @override
  String get sourceBehavior => 'Behavior';

  @override
  String get startupKindLoginItem => 'Login Item';

  @override
  String get startupKindRunKey => 'Run key';

  @override
  String get startupKindRunOnceKey => 'RunOnce key';

  @override
  String get startupKindStartupFolder => 'Startup folder';

  @override
  String get startupKindScheduledTask => 'Scheduled task';

  @override
  String get startupKindUnknown => 'Startup item';

  @override
  String get progressNoScan => 'No scan running';

  @override
  String get progressNoScanMessage => 'Start a Quick, Full or Custom scan from the Scan page.';

  @override
  String get progressChooseScan => 'Choose a scan';

  @override
  String progressTitle(String type) {
    return '$type in progress';
  }

  @override
  String get progressStopping => 'Stopping after the current file…';

  @override
  String get progressKeepWorking => 'You can keep using your computer.';

  @override
  String get progressScanning => 'Scanning';

  @override
  String get progressPreparing => 'Preparing…';

  @override
  String get metricFilesScanned => 'Files scanned';

  @override
  String get metricDataScanned => 'Data scanned';

  @override
  String get metricThreatsFound => 'Threats found';

  @override
  String get metricElapsed => 'Elapsed';

  @override
  String get progressResumeAnyway => 'Resume anyway';

  @override
  String progressCached(String count) {
    return '$count unchanged files were confirmed clean from the scan cache.';
  }

  @override
  String progressThreatsSoFar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count threats found so far. You can act on them when the scan finishes.',
      one: '1 threat found so far. You can act on it when the scan finishes.',
    );
    return '$_temp0';
  }

  @override
  String get progressCancelling => 'Cancelling…';

  @override
  String get progressCancel => 'Cancel scan';

  @override
  String get pauseBattery => 'Paused while running on battery.';

  @override
  String get pauseLowBattery => 'Paused: the battery is low.';

  @override
  String get pauseQuietMode => 'Paused while a full-screen app is running.';

  @override
  String deleteFilesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count files?',
      one: 'Delete this file?',
    );
    return '$_temp0';
  }

  @override
  String deleteOneBody(String name) {
    return '“$name” will be permanently deleted. This can’t be undone.\n\nQuarantine is safer if you’re not sure.';
  }

  @override
  String get deleteManyBody =>
      'These files will be permanently deleted. This can’t be undone.\n\nQuarantine is safer if you’re not sure.';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get resultsTitle => 'Results';

  @override
  String get resultsStillRunning => 'Scan still running';

  @override
  String get resultsNone => 'No results yet';

  @override
  String get resultsStillRunningMessage => 'Results appear here when the scan finishes.';

  @override
  String get resultsNoneMessage => 'Run a scan to see results here.';

  @override
  String get resultsFailed => 'Scan failed';

  @override
  String get resultsCancelled => 'Scan cancelled';

  @override
  String get resultsNoThreats => 'No threats found';

  @override
  String resultsFound(String summary) {
    return '$summary found';
  }

  @override
  String filesCount(String count) {
    return '$count files';
  }

  @override
  String get resultsNewScan => 'New scan';

  @override
  String get resultsFailedMessage => 'The scan could not be completed.';

  @override
  String get resultsCancelledMessage => 'The scan was stopped before it finished, so some files were not checked.';

  @override
  String get resultsClean => 'Your files look clean';

  @override
  String resultsCleanMessage(String count) {
    return 'No known malware was found in $count files.';
  }

  @override
  String get done => 'Done';

  @override
  String threatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count threats', one: '1 threat');
    return '$_temp0';
  }

  @override
  String suspiciousFilesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count suspicious files',
      one: '1 suspicious file',
    );
    return '$_temp0';
  }

  @override
  String problemsTitle(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted files couldn’t be read',
      one: '1 file couldn’t be read',
    );
    return '$_temp0';
  }

  @override
  String get problemsFullDiskAccess =>
      'macOS blocked access to some folders. Give KillingTheRats Full Disk Access to scan them.';

  @override
  String get problemsProtected => 'Some files are protected or in use by another program.';

  @override
  String get problemsSkipped => 'These files were skipped.';

  @override
  String get openSettings => 'Open Settings';

  @override
  String andMore(String count) {
    return '…and $count more';
  }

  @override
  String get selectAllThreats => 'Select all threats';

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String get selectAll => 'Select all';

  @override
  String get quarantineAction => 'Quarantine';

  @override
  String get ignore => 'Ignore';

  @override
  String selectFile(String name) {
    return 'Select $name';
  }

  @override
  String suspiciousExplanation(String source) {
    return 'Suspicious ($source): not known malware, but worth a look. Ignore it if you trust this file.';
  }

  @override
  String foundBy(String source) {
    return 'Found by $source';
  }

  @override
  String actionFailed(String error) {
    return 'Couldn’t complete the action: $error';
  }

  @override
  String get details => 'Details';

  @override
  String get statusWaiting => 'Waiting for your decision';

  @override
  String get quarantineRecommended => 'Move to quarantine (recommended)';

  @override
  String get moreActions => 'More actions';

  @override
  String get checkVirusTotal => 'Check on VirusTotal';

  @override
  String get deletePermanently => 'Delete permanently';

  @override
  String get suspicious => 'Suspicious';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusQuarantined => 'Quarantined';

  @override
  String get statusDeleted => 'Deleted';

  @override
  String get statusIgnored => 'Ignored';

  @override
  String historyExported(String file) {
    return 'History exported to $file.';
  }

  @override
  String historyExportFailed(String error) {
    return 'Could not export: $error';
  }

  @override
  String get historyTitle => 'History';

  @override
  String get historySubtitle => 'Every scan, including scheduled scans and real-time protection sessions';

  @override
  String get historyExport => 'Export…';

  @override
  String get historyExportCsv => 'Spreadsheet (CSV)';

  @override
  String get historyExportPdf => 'Report (PDF)';

  @override
  String get historyReadError => 'Couldn’t read the history';

  @override
  String get historyEmpty => 'No scans yet';

  @override
  String get historyEmptyMessage => 'Scans you run will be listed here.';

  @override
  String get runAScan => 'Run a scan';

  @override
  String get recordRunning => 'running';

  @override
  String get recordDone => 'completed';

  @override
  String get recordCancelled => 'cancelled';

  @override
  String get recordFailed => 'failed';

  @override
  String get quarantineRestoreHere => 'Restore here';

  @override
  String quarantineRestored(String name) {
    return '$name was restored.';
  }

  @override
  String get quarantineChooseWhere => 'Choose where to restore';

  @override
  String quarantineFileExists(String path) {
    return 'There is already a file at\n$path\n\nPick another name or folder for the restored file.';
  }

  @override
  String quarantineFolderGone(String folder) {
    return 'The original folder no longer exists:\n$folder\n\nPick a folder for the restored file.';
  }

  @override
  String get choose => 'Choose…';

  @override
  String quarantineRestoredTo(String name, String path) {
    return '$name was restored to $path.';
  }

  @override
  String get quarantineDeleteTitle => 'Delete permanently?';

  @override
  String quarantineDeleteBody(String name, String threat) {
    return '“$name” ($threat) will be removed from quarantine and deleted for good. This can’t be undone.';
  }

  @override
  String get quarantineTitle => 'Quarantine';

  @override
  String get quarantineSubtitle =>
      'Files here are encoded and locked away, so they can’t run. Restore them if they are safe.';

  @override
  String get quarantineReadError => 'Couldn’t read the quarantine list';

  @override
  String get quarantineEmpty => 'Quarantine is empty';

  @override
  String get quarantineEmptyMessage => 'When a scan finds a threat, choose Quarantine to lock it away here.';

  @override
  String quarantinedAgo(String when) {
    return 'quarantined $when';
  }

  @override
  String quarantineFrom(String folder) {
    return 'From $folder';
  }

  @override
  String get restore => 'Restore';

  @override
  String get historyScanNotFound => 'Scan not found';

  @override
  String get historyScanNotFoundMessage => 'This scan is no longer in the history.';

  @override
  String get metricUnreadable => 'Unreadable';

  @override
  String get metricDuration => 'Duration';

  @override
  String get historyScanned => 'Scanned';

  @override
  String get historyNoThreats => 'No threats';

  @override
  String get historyNoThreatsMessage => 'Nothing was found in this scan.';

  @override
  String get actionNone => 'No action';

  @override
  String get actionRestored => 'Restored';

  @override
  String dashUpdateFailed(String error) {
    return 'Signature update failed: $error';
  }

  @override
  String get retry => 'Retry';

  @override
  String dashVersion(String version) {
    return 'Version $version';
  }

  @override
  String dashSignatureCount(String count) {
    return '$count signatures';
  }

  @override
  String get dashCheckingUpdates => 'Checking for updates…';

  @override
  String dashUpdated(String when) {
    return 'Updated $when';
  }

  @override
  String get dashDateUnknown => 'Date unknown';

  @override
  String dashChecked(String when) {
    return 'checked $when';
  }

  @override
  String get dashNoScanYet => 'Run a Quick Scan to check the usual hiding places.';

  @override
  String get dashNoThreats => 'no threats';

  @override
  String get statusLoadingTitle => 'Starting the scanner…';

  @override
  String get statusLoadingBody => 'Loading virus signatures. This takes a few seconds.';

  @override
  String get statusProtectedTitle => 'You\'re protected';

  @override
  String get statusProtectedBody => 'Virus signatures are up to date and no threats are waiting for you.';

  @override
  String get statusOutOfDateTitle => 'Signatures out of date';

  @override
  String get statusOutOfDateBody => 'Your virus signatures are more than a week old, so new threats may be missed.';

  @override
  String get statusThreatsTitle => 'Threats need attention';

  @override
  String statusThreatsBodyLastScan(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count threats found in your last scan still need a decision.',
      one: '1 threat found in your last scan still needs a decision.',
    );
    return '$_temp0';
  }

  @override
  String statusThreatsBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count threats found still need a decision.',
      one: '1 threat found still needs a decision.',
    );
    return '$_temp0';
  }

  @override
  String get statusMissingTitle => 'Virus signatures missing';

  @override
  String get statusMissingBody => 'KillingTheRats can’t scan until virus signatures are downloaded.';

  @override
  String get statusEngineErrorTitle => 'Scanner unavailable';

  @override
  String get statusEngineErrorBody => 'The scanning engine could not be started.';

  @override
  String get reviewThreats => 'Review threats';

  @override
  String get tryAgain => 'Try again';

  @override
  String get viewRunningScan => 'View running scan';

  @override
  String get quickScanButton => 'Quick Scan';

  @override
  String get downloading => 'Downloading…';

  @override
  String get downloadNow => 'Download now';

  @override
  String get signaturesHelpTitle => 'Download virus definitions';

  @override
  String get signaturesHelpDownloading =>
      'Downloading the ClamAV signature database (about 250 MB). This can take a few minutes.';

  @override
  String get signaturesHelpBody =>
      'KillingTheRats downloads ClamAV’s signature database (about 250 MB) and keeps it up to date by itself. Press “Download now” to start.';

  @override
  String signaturesHelpFailed(String error) {
    return 'The last attempt failed: $error';
  }

  @override
  String get signaturesHelpManual => 'You can also download them yourself in a terminal, then press “Try again”:';

  @override
  String get copyCommand => 'Copy command';

  @override
  String get commandCopied => 'Command copied';

  @override
  String get protCardOn => 'Real-time protection is on';

  @override
  String watchingFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Watching $count folders',
      one: 'Watching 1 folder',
    );
    return '$_temp0';
  }

  @override
  String newFilesChecked(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted new files checked',
      one: '1 new file checked',
    );
    return '$_temp0';
  }

  @override
  String get protCardPaused => 'Real-time protection is paused';

  @override
  String get protCardPausedBody => 'New files are not checked until you resume.';

  @override
  String get protCardOff => 'Real-time protection is off';

  @override
  String get protCardOffBody => 'Turn it on to check new downloads automatically.';

  @override
  String get protCardStopped => 'Real-time protection stopped';

  @override
  String get somethingWentWrong => 'Something went wrong.';

  @override
  String get protCardStarting => 'Real-time protection is starting';

  @override
  String get protCardWaiting => 'Waiting for the scanner.';

  @override
  String get manage => 'Manage';

  @override
  String get recentRealtimeDetections => 'Recent real-time detections';

  @override
  String get needsAttention => 'Needs attention';

  @override
  String possibleRansomwareIn(String folder) {
    return 'Possible ransomware activity in $folder';
  }

  @override
  String get startupTitle => 'Startup Items';

  @override
  String get startupUnsupported => 'Not available on this system';

  @override
  String get startupUnsupportedMessage => 'Startup items can be checked on macOS and Windows.';

  @override
  String startupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items start with your computer',
      one: '1 item starts with your computer',
    );
    return '$_temp0';
  }

  @override
  String startupSuspiciousCount(int count) {
    return '$count suspicious';
  }

  @override
  String get startupSubtitle => 'What starts with your computer, and whether it’s signed';

  @override
  String get startupLoginChecked => 'Login Items checked';

  @override
  String get startupCheckLogin => 'Check Login Items';

  @override
  String get refresh => 'Refresh';

  @override
  String startupListError(String error) {
    return 'Startup items could not be listed: $error';
  }

  @override
  String startupSuspiciousBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count items look unusual. Suspicious doesn’t mean malware: check that you recognise them, scan the program, or turn them off.',
      one: '1 item looks unusual. Suspicious doesn’t mean malware: check that you recognise it, scan the program, or turn it off.',
    );
    return '$_temp0';
  }

  @override
  String startupShowSystem(String vendor, int count) {
    return 'Show $vendor items ($count)';
  }

  @override
  String get startupNothing => 'Nothing to show';

  @override
  String get startupNothingMessage => 'No third-party programs start with your computer.';

  @override
  String get scanAlreadyRunning => 'A scan is already running.';

  @override
  String get startupAllUsers => 'All users';

  @override
  String get off => 'Off';

  @override
  String startupActionsFor(String name) {
    return 'Actions for $name';
  }

  @override
  String get startupScanProgram => 'Scan program';

  @override
  String get startupTurnOff => 'Turn off';

  @override
  String get startupTurnOffAdmin => 'Turn off (needs admin)';

  @override
  String get startupTurnOn => 'Turn back on';

  @override
  String get startupCopyLocation => 'Copy location';

  @override
  String get sigProgramUnknown => 'Program unknown';

  @override
  String get sigProgramMissing => 'Program not found';

  @override
  String sigSignedBy(String signer) {
    return 'Signed by $signer';
  }

  @override
  String get sigKnownDeveloper => 'a known developer';

  @override
  String get sigInvalid => 'Signature does not verify';

  @override
  String get sigAdhoc => 'Ad-hoc signed (no developer identity)';

  @override
  String get sigUnsigned => 'Unsigned';

  @override
  String get sigUnknown => 'Signature not checked';

  @override
  String get flagUnsigned => 'The program has no code signature.';

  @override
  String get flagAdhoc => 'The program is ad-hoc signed: nobody vouches for it.';

  @override
  String get flagBadSignature => 'The program’s signature doesn’t verify. It may have been modified.';

  @override
  String get flagUserFolder => 'It runs from a folder any program you run can write to.';

  @override
  String get flagTempFolder => 'It runs from a temporary folder.';

  @override
  String get flagHidden => 'It runs from a hidden file or folder.';

  @override
  String get flagMissing => 'The program it points to no longer exists.';

  @override
  String get flagInterpreter => 'It starts a shell, script host or system tool that runs other code.';

  @override
  String get flagEncoded => 'Its command line is encoded or obfuscated.';

  @override
  String get platWin => 'Windows programs';

  @override
  String get platUnix => 'Linux and Unix programs';

  @override
  String get platMac => 'macOS programs';

  @override
  String get platAndroid => 'Android apps';

  @override
  String get platIos => 'iOS apps';

  @override
  String get platDoc => 'Office documents';

  @override
  String get platXls => 'Excel spreadsheets';

  @override
  String get platPpt => 'PowerPoint files';

  @override
  String get platPdf => 'PDF files';

  @override
  String get platHtml => 'web pages';

  @override
  String get platJs => 'JavaScript files';

  @override
  String get platPhp => 'PHP scripts';

  @override
  String get platPy => 'Python scripts';

  @override
  String get platJava => 'Java programs';

  @override
  String get platEmail => 'emails';

  @override
  String get platSwf => 'Flash files';

  @override
  String get platImg => 'image files';

  @override
  String get platTxt => 'text files';

  @override
  String get platArchive => 'archives';

  @override
  String get platMultiOs => 'several operating systems';

  @override
  String get platAsp => 'ASP web pages';

  @override
  String get platRtf => 'RTF documents';

  @override
  String get catTrojan => 'Trojan';

  @override
  String get catTrojanWhat => 'pretends to be something useful while doing harm in the background';

  @override
  String get catDownloader => 'Downloader';

  @override
  String get catDownloaderWhat => 'fetches and installs more malware';

  @override
  String get catDropper => 'Dropper';

  @override
  String get catDropperWhat => 'carries other malware and unpacks it onto the computer';

  @override
  String get catExploit => 'Exploit';

  @override
  String get catExploitWhat => 'abuses a security hole in other software';

  @override
  String get catRansomware => 'Ransomware';

  @override
  String get catRansomwareWhat => 'encrypts your files and asks for money to unlock them';

  @override
  String get catPhishing => 'Phishing';

  @override
  String get catPhishingWhat => 'tries to trick you into entering passwords or payment details';

  @override
  String get catAdware => 'Adware';

  @override
  String get catAdwareWhat => 'shows unwanted advertising';

  @override
  String get catCoinminer => 'Coin miner';

  @override
  String get catCoinminerWhat => 'uses your computer to mine cryptocurrency';

  @override
  String get catSpyware => 'Spyware';

  @override
  String get catSpywareWhat => 'secretly collects information about you';

  @override
  String get catKeylogger => 'Keylogger';

  @override
  String get catKeyloggerWhat => 'records what you type';

  @override
  String get catWorm => 'Worm';

  @override
  String get catWormWhat => 'spreads itself to other computers';

  @override
  String get catVirus => 'Virus';

  @override
  String get catVirusWhat => 'infects other files';

  @override
  String get catBackdoor => 'Backdoor';

  @override
  String get catBackdoorWhat => 'gives someone else remote control of the computer';

  @override
  String get catRat => 'Remote access tool';

  @override
  String get catRatWhat => 'gives someone else remote control of the computer';

  @override
  String get catMalware => 'Malware';

  @override
  String get catMalwareWhat => 'is known to be harmful';

  @override
  String get catPacked => 'Packed program';

  @override
  String get catPackedWhat => 'is compressed or disguised in a way malware often uses';

  @override
  String get catTool => 'Hacking tool';

  @override
  String get catToolWhat => 'is a tool attackers commonly use';

  @override
  String get catJoke => 'Joke program';

  @override
  String get catJokeWhat => 'is a prank program, usually harmless';

  @override
  String get catInfostealer => 'Info stealer';

  @override
  String get catInfostealerWhat => 'steals saved passwords, cookies and wallets';

  @override
  String get catTest => 'Test file';

  @override
  String get catTestWhat => 'is a harmless file used to check that antivirus works';

  @override
  String get catRansomwareBehavior => 'Ransomware behavior';

  @override
  String infoYara(String rule) {
    return 'Matched the YARA rule “$rule”. Rules describe patterns found in malware; a match is a strong hint, not proof.';
  }

  @override
  String infoHashList(String list) {
    return 'The file’s SHA-256 is on the “$list” list of known malware samples. Hash matches are exact.';
  }

  @override
  String get infoRansomware =>
      'Many files in this folder were rewritten within seconds, and their new contents look encrypted. That is how ransomware behaves. Encrypting, compressing or converting a batch of files yourself can look the same, so check whether you just did that. No files were moved or deleted.';

  @override
  String get infoRansomwareWithNote =>
      'Many files in this folder were rewritten within seconds, and their new contents look encrypted, and a ransom note appeared next to them. That is how ransomware behaves. Encrypting, compressing or converting a batch of files yourself can look the same, so check whether you just did that. No files were moved or deleted.';

  @override
  String get infoHeuristic =>
      'ClamAV’s own checks found something unusual. This is not a known malware signature, so look at where the file came from before deciding.';

  @override
  String infoHeuristicWhat(String what) {
    return 'ClamAV’s own checks found something unusual ($what). This is not a known malware signature, so look at where the file came from before deciding.';
  }

  @override
  String get infoTest => 'This is a test file (such as EICAR). It is harmless and only checks that scanning works.';

  @override
  String infoCategory(String category, String what) {
    return 'A $category: something that $what.';
  }

  @override
  String infoCategoryFor(String category, String platform, String what) {
    return 'A $category for $platform: something that $what.';
  }

  @override
  String infoPlatform(String platform) {
    return 'Known malware that targets $platform.';
  }

  @override
  String get infoPua =>
      'Marked as a potentially unwanted application: often legitimate software that behaves in ways many people don’t want.';

  @override
  String get infoUnofficial => 'Found by a third-party signature set rather than ClamAV’s own database.';

  @override
  String get infoKnown => 'Known malware according to the signature database.';

  @override
  String get threatTitle => 'Threat details';

  @override
  String get threatNothingSelected => 'Nothing selected';

  @override
  String get threatNothingSelectedMessage => 'Open a finding from scan results or history.';

  @override
  String get threatGoToHistory => 'Go to History';

  @override
  String get threatSuspiciousSubtitle => 'Suspicious file · needs your judgment';

  @override
  String get threatKnown => 'Known threat';

  @override
  String get back => 'Back';

  @override
  String get threatWhatThisMeans => 'What this means';

  @override
  String threatFamily(String family) {
    return 'Family: $family';
  }

  @override
  String get threatPua => 'Potentially unwanted';

  @override
  String get threatFile => 'File';

  @override
  String get threatName => 'Name';

  @override
  String get threatFolder => 'Folder';

  @override
  String get threatOnDisk => 'On disk';

  @override
  String get yes => 'Yes';

  @override
  String get threatNotOnDisk => 'No (moved, quarantined or deleted)';

  @override
  String get calculating => 'Calculating…';

  @override
  String get unknown => 'Unknown';

  @override
  String get status => 'Status';

  @override
  String get detected => 'Detected';

  @override
  String get threatSearchOnline => 'Search online';

  @override
  String get threatLookupVt => 'Look up hash on VirusTotal';

  @override
  String get threatCopyHash => 'Copy hash';

  @override
  String get showInFinder => 'Show in Finder';

  @override
  String get showInFolder => 'Show in folder';

  @override
  String get ransomStep1 => 'If you did not just encrypt, compress or convert these files yourself, act now.';

  @override
  String get ransomStep2 =>
      'Disconnect from the internet (Wi-Fi off, cable out) and unplug backup drives so they stay safe.';

  @override
  String get ransomStep3 => 'Save your work and quit apps you do not recognise; then restart the computer.';

  @override
  String get ransomStep4 =>
      'Run a Full Scan. Restore damaged files from a backup taken before the alert, not from synced copies.';

  @override
  String get ransomTitle => 'Possible ransomware activity';

  @override
  String get ransomSubtitle => 'Suspicious activity · needs your judgment';

  @override
  String get ransomWhatToDo => 'What to do now';

  @override
  String get detection => 'Detection';

  @override
  String get openInFinder => 'Open in Finder';

  @override
  String get openFolder => 'Open folder';

  @override
  String get vtNotConfigured => 'Turn on VirusTotal lookups and enter your API key in Settings → Detection.';

  @override
  String vtFailed(String error) {
    return 'Could not check this file: $error';
  }

  @override
  String get vtHashing => 'Calculating the file’s SHA-256…';

  @override
  String get vtAsking => 'Asking VirusTotal…';

  @override
  String get vtPrivacy => 'Only this hash was sent to VirusTotal, never the file.';

  @override
  String get vtCopyLink => 'Copy VirusTotal link';

  @override
  String get close => 'Close';

  @override
  String get vtNeverSeen => 'VirusTotal has never seen this file.';

  @override
  String vtClean(int engines) {
    return 'No engine on VirusTotal flags this file ($engines checked it).';
  }

  @override
  String vtFlagged(int count, int engines) {
    return '$count of $engines engines flag this file.';
  }

  @override
  String vtFlaggedAs(int count, int engines, String label) {
    return '$count of $engines engines flag this file as $label.';
  }

  @override
  String vtUnreachable(String error) {
    return 'Could not reach VirusTotal: $error';
  }

  @override
  String get vtKeyRejected => 'VirusTotal rejected the API key. Check it in Settings.';

  @override
  String get vtQuota => 'VirusTotal quota reached. Try again in a minute (or tomorrow).';

  @override
  String vtHttp(int status) {
    return 'VirusTotal answered with HTTP $status.';
  }

  @override
  String get vtUnreadable => 'VirusTotal sent an answer KillingTheRats could not read.';

  @override
  String onbStep(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get onbWelcome => 'Welcome to KillingTheRats';

  @override
  String get onbPointScan => 'Scan files, folders or your whole computer for known malware with the ClamAV engine.';

  @override
  String get onbPointWatch => 'Watch your Downloads and Desktop and check new files as they arrive.';

  @override
  String get onbPointQuarantine => 'Lock threats away in quarantine, where they can’t run. Restore them any time.';

  @override
  String onbPointAlongside(String builtin) {
    return 'Works alongside $builtin; keep that turned on.';
  }

  @override
  String get onbContinue => 'Continue';

  @override
  String onbSignaturesReady(String version) {
    return 'Virus definitions are ready (version $version).';
  }

  @override
  String get onbContactingMirror => 'Contacting the ClamAV mirror…';

  @override
  String get onbLoadingSignatures => 'Loading the signatures…';

  @override
  String get onbDownloadFailed => 'The virus definitions could not be downloaded.';

  @override
  String get onbDownloadingTitle => 'Downloading virus definitions…';

  @override
  String get onbDownloadingBody =>
      'KillingTheRats needs ClamAV’s signature database (about 250 MB) to recognise malware. It is downloaded once and then kept up to date in the background.';

  @override
  String get onbSkipForNow => 'Skip for now';

  @override
  String get onbFdaTitle => 'Allow Full Disk Access';

  @override
  String get onbFdaBody =>
      'macOS protects folders like Mail, Messages, Safari and other apps’ data. To scan them, KillingTheRats needs Full Disk Access:';

  @override
  String get onbFdaStep1 => 'Click “Open System Settings”.';

  @override
  String get onbFdaStep2 => 'Turn on KillingTheRats in the list (add it with + if it isn’t there).';

  @override
  String get onbFdaStep3 => 'Come back here and click Continue.';

  @override
  String get onbFdaSkip => 'You can skip this; scans then report the folders they couldn’t read.';

  @override
  String get onbOpenSystemSettings => 'Open System Settings';

  @override
  String get onbFoldersTitle => 'Watch your folders';

  @override
  String get onbFoldersBody =>
      'Real-time protection checks new and changed files in these folders within seconds, even when this window is closed. Downloads and Desktop are where most malware arrives.';

  @override
  String get onbFirstScanTitle => 'Run your first scan';

  @override
  String get onbFirstScanBody =>
      'A Quick Scan checks Downloads, Desktop, Documents and the places programs use to start with your computer. It usually takes a few minutes, and you can keep working meanwhile.';

  @override
  String get onbGoToDashboard => 'Go to the dashboard';

  @override
  String get onbRunQuickScan => 'Run Quick Scan';

  @override
  String get monday => 'Monday';

  @override
  String get tuesday => 'Tuesday';

  @override
  String get wednesday => 'Wednesday';

  @override
  String get thursday => 'Thursday';

  @override
  String get friday => 'Friday';

  @override
  String get saturday => 'Saturday';

  @override
  String get sunday => 'Sunday';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get setGeneral => 'General';

  @override
  String get setStartAtLogin => 'Start at login';

  @override
  String setStartAtLoginBody(String tray) {
    return 'Opens hidden in the $tray when you sign in.';
  }

  @override
  String setStartAtLoginBodyDev(String tray) {
    return 'Opens hidden in the $tray when you sign in (applies to installed builds).';
  }

  @override
  String get setCloseToTray => 'Keep running when the window is closed';

  @override
  String setCloseToTrayBody(String tray) {
    return 'Closing the window hides KillingTheRats in the $tray.';
  }

  @override
  String get setNotifications => 'Notifications';

  @override
  String get setNotificationsBody => 'Threats found, finished scans and signature updates.';

  @override
  String get setScheduled => 'Scheduled scans';

  @override
  String get setDaily => 'Daily';

  @override
  String get setWeekly => 'Weekly';

  @override
  String get setDay => 'Day';

  @override
  String get setTime => 'Time';

  @override
  String get setSkipOnBattery => 'Skip when running on battery';

  @override
  String get setScanning => 'Scanning';

  @override
  String get setMaxFileSize => 'Maximum file size';

  @override
  String get setMaxFileSizeBody => 'Larger files are skipped by scans and real-time protection.';

  @override
  String get setDefaultSize => 'Default (100 MB)';

  @override
  String get setExclusions => 'Exclusions';

  @override
  String get setNoExclusions => 'No folders are excluded.';

  @override
  String setExclusionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders skipped by every scan.',
      one: '1 folder skipped by every scan.',
    );
    return '$_temp0';
  }

  @override
  String get setExcludeFolder => 'Exclude this folder';

  @override
  String get setPerformance => 'Performance';

  @override
  String get setQuietMode => 'Quiet mode';

  @override
  String get setQuietModeBody =>
      'While a game or another app runs full screen, scheduled scans wait and notifications are held back until you are done.';

  @override
  String get setPauseOnBattery => 'Pause scans on battery';

  @override
  String get setPauseOnBatteryBody => 'Running scans wait until the computer is plugged in.';

  @override
  String get setPauseLowBattery => 'Pause scans when the battery is low';

  @override
  String setPauseLowBatteryBody(int percent) {
    return 'At $percent % or less, running scans wait for a charger.';
  }

  @override
  String get setSignatureUpdates => 'Signature updates';

  @override
  String get setCheckForUpdates => 'Check for updates';

  @override
  String get setCheckForUpdatesBody => 'ClamAV asks clients to check at most once an hour.';

  @override
  String get setOnceADay => 'Once a day';

  @override
  String setEveryHours(int hours) {
    return 'Every $hours hours';
  }

  @override
  String get setChecking => 'Checking…';

  @override
  String get setNeverChecked => 'Never checked';

  @override
  String setLastChecked(String when) {
    return 'Last checked $when';
  }

  @override
  String setLastAttemptFailed(String error) {
    return 'Last attempt failed: $error';
  }

  @override
  String get setCheckNow => 'Check now';

  @override
  String get setAppearance => 'Appearance';

  @override
  String get setTheme => 'Theme';

  @override
  String get setLight => 'Light';

  @override
  String get setDark => 'Dark';

  @override
  String get setAbout => 'About';

  @override
  String get setAppVersion => 'App version';

  @override
  String get setScannerCore => 'Scanner core';

  @override
  String get loading => 'Loading…';

  @override
  String get notLoaded => 'Not loaded';

  @override
  String get setDataFolder => 'Data folder';

  @override
  String get menuBar => 'menu bar';

  @override
  String get systemTray => 'system tray';

  @override
  String get setNotScheduled => 'Not scheduled';

  @override
  String setEveryDayAt(String time) {
    return 'Every day at $time';
  }

  @override
  String setEveryWeekdayAt(String day, String time) {
    return 'Every $day at $time';
  }

  @override
  String setLastSkipped(String when) {
    return 'last skipped (on battery) $when';
  }

  @override
  String setLastRan(String when) {
    return 'last ran $when';
  }

  @override
  String setNext(String when) {
    return 'next $when';
  }

  @override
  String get setDetection => 'Detection';

  @override
  String get detYaraUnavailable => 'Not available in this build (libyara missing).';

  @override
  String get detYaraOff => 'Off. Only ClamAV signatures are used.';

  @override
  String detYaraActive(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted rules active (bundled and your own). Runs after ClamAV on every file.',
      one: '1 rule active (bundled and your own). Runs after ClamAV on every file.',
    );
    return '$_temp0';
  }

  @override
  String get detOff => 'Off.';

  @override
  String get detHashDownloading => 'Downloading the latest MalwareBazaar hashes…';

  @override
  String detHashCount(String count) {
    return '$count known-malware hashes';
  }

  @override
  String get detNeverDownloaded => 'never downloaded';

  @override
  String detUpdated(String when) {
    return 'updated $when';
  }

  @override
  String get detYaraRules => 'YARA rules';

  @override
  String get detYourRules => 'Your rules folder';

  @override
  String detRuleFilesSkipped(int count, String error) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rule files skipped: $error',
      one: '1 rule file skipped: $error',
    );
    return '$_temp0';
  }

  @override
  String get error => 'error';

  @override
  String get open => 'Open';

  @override
  String get detReloadRules => 'Reload rules';

  @override
  String get detSelfTestMissed => 'The YARA self-test file was not detected. Are the bundled rules installed?';

  @override
  String detSelfTestOk(String name) {
    return 'YARA works: the test file was detected as $name.';
  }

  @override
  String detSelfTestFailed(String error) {
    return 'The YARA test could not run: $error';
  }

  @override
  String get detTest => 'Test';

  @override
  String get detHashList => 'Known-malware hash list';

  @override
  String detNeedsAuthKey(String url) {
    return 'Needs a free abuse.ch Auth-Key ($url). Lists you add as .txt files are used either way.';
  }

  @override
  String detLastDownloadFailed(String error) {
    return 'Last download failed: $error';
  }

  @override
  String get detHashListBody => 'Recent malware hashes, checked every 12 hours. Add your own lists as .txt files.';

  @override
  String detAuthKeyHelp(String url) {
    return 'MalwareBazaar downloads need a free Auth-Key from $url. It is stored on this computer and only sent to abuse.ch.';
  }

  @override
  String get detAddAuthKey => 'Add Auth-Key…';

  @override
  String get detUpdateNow => 'Update now';

  @override
  String get detVtLookups => 'VirusTotal lookups';

  @override
  String get detVtLookupsBody =>
      'Adds “Check on VirusTotal” to results and startup items. Only the file’s SHA-256 is sent, never the file. Uses your own free API key (4 lookups a minute).';

  @override
  String get detVtKey => 'VirusTotal API key';

  @override
  String get detVtKeyMissing => 'Not set: lookups are off until you add one.';

  @override
  String get detVtKeyHelp =>
      'Find it on virustotal.com under your profile → API key. It is stored on this computer only.';

  @override
  String get detAddKey => 'Add key…';

  @override
  String get change => 'Change…';

  @override
  String get save => 'Save';

  @override
  String get maintTitle => 'Maintenance';

  @override
  String get maintProcess => 'Scanner process';

  @override
  String get maintClearCache => 'Clear scan cache';

  @override
  String get maintAppUpdates => 'App updates';

  @override
  String get maintAppUpdatesBody => 'Checked daily. Updates are signed and verified before they install.';

  @override
  String get maintUnavailable => 'Not available in this build.';

  @override
  String get maintCheckUpdates => 'Check for updates…';

  @override
  String get maintSettingsFile => 'Settings file';

  @override
  String get maintSettingsFileBody => 'Copy your settings to another computer. API keys are not exported.';

  @override
  String get maintImport => 'Import…';

  @override
  String get maintDiagnostics => 'Diagnostics';

  @override
  String get maintDiagnosticsBody =>
      'Saves logs and version details as a zip you can attach to a bug report. Nothing is sent anywhere; history, quarantined files and API keys are never included.';

  @override
  String get maintSaveDiagnostics => 'Save diagnostics…';

  @override
  String get maintUninstall => 'Uninstall KillingTheRats';

  @override
  String get maintUninstallBody => 'Stops protection, removes the login items and moves the app to the Trash.';

  @override
  String get maintUninstallButton => 'Uninstall…';

  @override
  String get maintInProcess => 'Runs inside the app.';

  @override
  String get maintAgentRunning => 'Running separately (hs-agent)';

  @override
  String maintAgentRunningPid(String pid) {
    return 'Running separately (hs-agent, process $pid)';
  }

  @override
  String get maintRestarting => 'Restarting…';

  @override
  String maintNotRunning(String reason) {
    return 'Not running: $reason';
  }

  @override
  String maintRestarts(int count) {
    return 'restarted $count× since the app started';
  }

  @override
  String maintCached(String count) {
    return '$count files known clean';
  }

  @override
  String get maintCacheCleared => 'Scan cache cleared. The next scan checks every file again.';

  @override
  String maintCacheClearFailed(String error) {
    return 'Could not clear the cache: $error';
  }

  @override
  String get maintExported => 'Settings exported.';

  @override
  String maintSaveFailed(String error) {
    return 'Could not save: $error';
  }

  @override
  String get maintImported => 'Settings imported.';

  @override
  String get maintZipArchive => 'Zip archive';

  @override
  String get maintDiagnosticsSaved => 'Diagnostics saved.';

  @override
  String get maintUninstallTitle => 'Uninstall KillingTheRats?';

  @override
  String get maintUninstallDialogBody => 'Real-time protection stops and the app moves to the Trash.';

  @override
  String get maintKeepData => 'Keep quarantined files and scan history';

  @override
  String get maintKeepDataBody => 'Useful if you reinstall later.';

  @override
  String get maintUninstallConfirm => 'Uninstall';

  @override
  String trayThreats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count threats need attention',
      one: '1 threat needs attention',
    );
    return '$_temp0';
  }

  @override
  String get trayPaused => 'Real-time protection paused';

  @override
  String get trayOff => 'Real-time protection off';

  @override
  String get trayScanning => 'scanning';

  @override
  String notifScanFinished(String type) {
    return '$type finished';
  }

  @override
  String notifScanThreats(String type, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$type: $count threats found',
      one: '$type: 1 threat found',
    );
    return '$_temp0';
  }

  @override
  String notifNoThreatsIn(int count) {
    return 'No threats found in $count files.';
  }

  @override
  String notifOpenToAct(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Open KillingTheRats to quarantine or delete them.',
      one: 'Open KillingTheRats to quarantine or delete it.',
    );
    return '$_temp0';
  }

  @override
  String notifScanFailed(String type) {
    return '$type failed';
  }

  @override
  String notifScanCancelled(String type) {
    return '$type cancelled';
  }

  @override
  String notifFoundBeforeStop(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count threats were found before it stopped.',
      one: '1 threat was found before it stopped.',
    );
    return '$_temp0';
  }

  @override
  String get protNoFolders => 'No folders to watch.';

  @override
  String notifRansomware(int count, String folder) {
    return '$count files in $folder were just rewritten with encrypted-looking content. If you did not do this, disconnect from the network and unplug backup drives now, then open KillingTheRats.';
  }

  @override
  String notifRansomwareNote(int count, String folder) {
    return '$count files in $folder were just rewritten with encrypted-looking content and a ransom note appeared. If you did not do this, disconnect from the network and unplug backup drives now, then open KillingTheRats.';
  }

  @override
  String get notifSuspiciousFile => 'Suspicious file';

  @override
  String notifSuspiciousBody(String name, String threat) {
    return '$name matches $threat. It was left in place; open KillingTheRats to decide what to do.';
  }

  @override
  String get notifQuarantined => 'Threat quarantined';

  @override
  String notifQuarantinedBody(String name, String threat) {
    return '$name contained $threat and was moved to quarantine.';
  }

  @override
  String get notifThreatFound => 'Threat found';

  @override
  String notifThreatBody(String name, String threat) {
    return '$name contains $threat. Open KillingTheRats to deal with it.';
  }

  @override
  String notifThreatNotQuarantined(String name, String threat, String error) {
    return '$name contains $threat, but it could not be quarantined: $error';
  }

  @override
  String get trayOpen => 'Open KillingTheRats';

  @override
  String get trayPause => 'Pause protection';

  @override
  String get trayResume => 'Resume protection';

  @override
  String get trayQuit => 'Quit KillingTheRats';

  @override
  String get notifWhileBusy => 'While you were busy';

  @override
  String notifEarlier(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count earlier notifications are in History.',
      one: '1 earlier notification is in History.',
    );
    return '$_temp0';
  }

  @override
  String get notifSigUpdated => 'Virus signatures updated';

  @override
  String notifSigUpdatedBody(String version) {
    return 'Now using signature version $version.';
  }

  @override
  String get notifSigFailed => 'Signature update failed';

  @override
  String get scanNothingToScan => 'There is nothing to scan: none of the selected folders exist.';

  @override
  String get scanStoppedUnexpectedly => 'The scanner stopped unexpectedly.';

  @override
  String get protDotOn => 'on';

  @override
  String get protDotStarting => 'starting';

  @override
  String get protDotPaused => 'paused';

  @override
  String get protDotError => 'error';

  @override
  String get protDotOff => 'off';

  @override
  String protDot(String state) {
    return 'Protection $state';
  }

  @override
  String get footerLoading => 'Loading signatures…';

  @override
  String get footerMissing => 'Signatures missing';

  @override
  String footerVersion(String version) {
    return 'Signatures $version';
  }

  @override
  String get agentCrashLoop => 'Protection keeps stopping. Retrying in a minute.';

  @override
  String get scanCouldNotRun => 'The scan could not run.';

  @override
  String scanCouldNotRunReason(String reason) {
    return 'The scan could not run ($reason).';
  }

  @override
  String scanStoppedWhile(String path) {
    return 'The scanner stopped unexpectedly while scanning $path.';
  }

  @override
  String hashNeedsKey(String url) {
    return 'MalwareBazaar needs a free abuse.ch Auth-Key ($url). Add it in Settings → Detection.';
  }

  @override
  String hashUnreachable(String error) {
    return 'Could not reach MalwareBazaar ($error).';
  }

  @override
  String get hashKeyRejected => 'MalwareBazaar rejected the Auth-Key. Check it in Settings → Detection.';

  @override
  String hashHttp(int status) {
    return 'MalwareBazaar answered with HTTP $status.';
  }

  @override
  String get hashEmpty => 'The downloaded hash list was empty.';

  @override
  String fcStart(String error) {
    return 'Could not start freshclam: $error';
  }

  @override
  String get fc40 => 'freshclam was given an unknown option.';

  @override
  String get fc50 => 'freshclam could not open the signature folder.';

  @override
  String get fc51 => 'freshclam could not check the signature version (DNS).';

  @override
  String get fc52 => 'Could not connect to the ClamAV update server. Check your internet connection.';

  @override
  String get fc53 => 'freshclam could not read the existing signatures.';

  @override
  String get fc54 => 'The update server answered with an error. It may be rate limiting; try again later.';

  @override
  String get fc55 => 'freshclam ran out of memory.';

  @override
  String get fc56 => 'The downloaded signatures were invalid.';

  @override
  String get fc57 => 'freshclam could not write the signatures to disk.';

  @override
  String get fc58 => 'freshclam could not read its configuration.';

  @override
  String get fc59 => 'freshclam could not determine the current user.';

  @override
  String get fc62 => 'freshclam could not open its log file.';

  @override
  String fcOther(int code) {
    return 'freshclam failed (exit code $code).';
  }

  @override
  String get fcUnavailable => 'Signature updates are not available in this build.';

  @override
  String get importNotSettings => 'This file is not a KillingTheRats settings export.';

  @override
  String get importNewer => 'This settings file was made by a newer version of KillingTheRats.';

  @override
  String get importIncomplete => 'The settings file is incomplete.';

  @override
  String get startupLoginDenied =>
      'macOS didn’t let KillingTheRats read your Login Items. Allow it under System Settings → Privacy & Security → Automation, then try again.';

  @override
  String get startupNeedsAdmin => 'Changing this item needs administrator rights.';

  @override
  String startupNoRecord(String name) {
    return 'KillingTheRats has no record of turning off $name.';
  }

  @override
  String startupExistsAgain(String name) {
    return '$name already exists again in LaunchAgents.';
  }

  @override
  String get startupCopyMissing => 'The saved copy of this item is missing.';

  @override
  String startupWindowsRefused(int code) {
    return 'Windows refused the change (exit code $code).';
  }
}
