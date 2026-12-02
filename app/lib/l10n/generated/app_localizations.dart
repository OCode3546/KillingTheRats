import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_nl.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('nl')];

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get navScan;

  /// No description provided for @navProtection.
  ///
  /// In en, this message translates to:
  /// **'Protection'**
  String get navProtection;

  /// No description provided for @navStartup.
  ///
  /// In en, this message translates to:
  /// **'Startup'**
  String get navStartup;

  /// No description provided for @navQuarantine.
  ///
  /// In en, this message translates to:
  /// **'Quarantine'**
  String get navQuarantine;

  /// No description provided for @navHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get navHistory;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @dashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboardTitle;

  /// No description provided for @dashboardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your computer at a glance'**
  String get dashboardSubtitle;

  /// No description provided for @cardLastScan.
  ///
  /// In en, this message translates to:
  /// **'Last scan'**
  String get cardLastScan;

  /// No description provided for @cardSignatures.
  ///
  /// In en, this message translates to:
  /// **'Signatures'**
  String get cardSignatures;

  /// No description provided for @cardThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get cardThisMonth;

  /// No description provided for @cardEngine.
  ///
  /// In en, this message translates to:
  /// **'Engine'**
  String get cardEngine;

  /// No description provided for @never.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get never;

  /// No description provided for @filesScanned.
  ///
  /// In en, this message translates to:
  /// **'{count} files scanned'**
  String filesScanned(String count);

  /// No description provided for @threatsBlocked.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 threat blocked} other{{count} threats blocked}}'**
  String threatsBlocked(int count);

  /// No description provided for @scansCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 scan} other{{count} scans}}'**
  String scansCount(int count);

  /// No description provided for @agentRestarting.
  ///
  /// In en, this message translates to:
  /// **'Restarting protection…'**
  String get agentRestarting;

  /// No description provided for @agentFailed.
  ///
  /// In en, this message translates to:
  /// **'Protection is not running: {reason}.'**
  String agentFailed(String reason);

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @protectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Real-time protection'**
  String get protectionTitle;

  /// No description provided for @protectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'New and changed files in watched folders are scanned within seconds.'**
  String get protectionSubtitle;

  /// No description provided for @protectionStatusOn.
  ///
  /// In en, this message translates to:
  /// **'On · {files} new files checked, {threats, plural, =1{1 threat found} other{{threats} threats found}}'**
  String protectionStatusOn(String files, int threats);

  /// No description provided for @protectionStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get protectionStarting;

  /// No description provided for @protectionWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the scanner to start…'**
  String get protectionWaiting;

  /// No description provided for @protectionPausedMenuBar.
  ///
  /// In en, this message translates to:
  /// **'Paused from the menu bar until you resume it.'**
  String get protectionPausedMenuBar;

  /// No description provided for @protectionPausedTray.
  ///
  /// In en, this message translates to:
  /// **'Paused from the system tray until you resume it.'**
  String get protectionPausedTray;

  /// No description provided for @protectionOff.
  ///
  /// In en, this message translates to:
  /// **'Off. New files are only checked when you run a scan.'**
  String get protectionOff;

  /// No description provided for @protectionError.
  ///
  /// In en, this message translates to:
  /// **'Stopped because of an error.'**
  String get protectionError;

  /// No description provided for @protectionResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get protectionResume;

  /// No description provided for @protectionWatchedFolders.
  ///
  /// In en, this message translates to:
  /// **'Watched folders'**
  String get protectionWatchedFolders;

  /// No description provided for @protectionStopWatching.
  ///
  /// In en, this message translates to:
  /// **'Stop watching {folder}'**
  String protectionStopWatching(String folder);

  /// No description provided for @protectionNoFolders.
  ///
  /// In en, this message translates to:
  /// **'No folders are watched. Add Downloads or another folder where new files arrive.'**
  String get protectionNoFolders;

  /// No description provided for @protectionPickFolder.
  ///
  /// In en, this message translates to:
  /// **'Watch this folder'**
  String get protectionPickFolder;

  /// No description provided for @protectionAddFolder.
  ///
  /// In en, this message translates to:
  /// **'Add folder…'**
  String get protectionAddFolder;

  /// No description provided for @protectionWhenFound.
  ///
  /// In en, this message translates to:
  /// **'When a threat is found'**
  String get protectionWhenFound;

  /// No description provided for @protectionNotify.
  ///
  /// In en, this message translates to:
  /// **'Notify me'**
  String get protectionNotify;

  /// No description provided for @protectionNotifySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show a notification and let me decide what to do.'**
  String get protectionNotifySubtitle;

  /// No description provided for @protectionAutoQuarantine.
  ///
  /// In en, this message translates to:
  /// **'Quarantine automatically'**
  String get protectionAutoQuarantine;

  /// No description provided for @protectionAutoQuarantineSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Move the file into quarantine right away. You can restore it later.'**
  String get protectionAutoQuarantineSubtitle;

  /// No description provided for @protectionRansomware.
  ///
  /// In en, this message translates to:
  /// **'Ransomware'**
  String get protectionRansomware;

  /// No description provided for @protectionRansomwareGuard.
  ///
  /// In en, this message translates to:
  /// **'Warn about ransomware-like activity'**
  String get protectionRansomwareGuard;

  /// No description provided for @protectionRansomwareGuardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Alert me right away when many files in the watched folders are suddenly rewritten with encrypted-looking content or a ransom note appears. Files are left where they are.'**
  String get protectionRansomwareGuardSubtitle;

  /// No description provided for @protectionRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent detections'**
  String get protectionRecent;

  /// No description provided for @protectionNothingFound.
  ///
  /// In en, this message translates to:
  /// **'Nothing found so far.'**
  String get protectionNothingFound;

  /// No description provided for @scanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get scanTitle;

  /// No description provided for @scanSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose what to check for malware'**
  String get scanSubtitle;

  /// No description provided for @scanBlockedSignatures.
  ///
  /// In en, this message translates to:
  /// **'Virus signatures are missing, so scans can’t run yet. See the Dashboard for how to fix this.'**
  String get scanBlockedSignatures;

  /// No description provided for @scanBlockedEngine.
  ///
  /// In en, this message translates to:
  /// **'The scanner could not be started: {reason}'**
  String scanBlockedEngine(String reason);

  /// No description provided for @unknownError.
  ///
  /// In en, this message translates to:
  /// **'unknown error'**
  String get unknownError;

  /// No description provided for @scanOpenDashboard.
  ///
  /// In en, this message translates to:
  /// **'Open Dashboard'**
  String get scanOpenDashboard;

  /// No description provided for @scanRunning.
  ///
  /// In en, this message translates to:
  /// **'A scan is running.'**
  String get scanRunning;

  /// No description provided for @scanViewProgress.
  ///
  /// In en, this message translates to:
  /// **'View progress'**
  String get scanViewProgress;

  /// No description provided for @scanQuickTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick scan'**
  String get scanQuickTitle;

  /// No description provided for @scanQuickDescription.
  ///
  /// In en, this message translates to:
  /// **'Checks the places malware usually lands or hides: downloads, desktop, documents and programs that start automatically. Takes a few minutes.'**
  String get scanQuickDescription;

  /// No description provided for @scanQuickStart.
  ///
  /// In en, this message translates to:
  /// **'Start Quick Scan'**
  String get scanQuickStart;

  /// No description provided for @scanFullTitle.
  ///
  /// In en, this message translates to:
  /// **'Full scan'**
  String get scanFullTitle;

  /// No description provided for @scanFullDescription.
  ///
  /// In en, this message translates to:
  /// **'Checks every file on your computer, including inside archives. Can take an hour or more; you can keep working meanwhile.'**
  String get scanFullDescription;

  /// No description provided for @scanFullStart.
  ///
  /// In en, this message translates to:
  /// **'Start Full Scan'**
  String get scanFullStart;

  /// No description provided for @scanRemovePath.
  ///
  /// In en, this message translates to:
  /// **'Remove {path}'**
  String scanRemovePath(String path);

  /// No description provided for @scanPickFolderConfirm.
  ///
  /// In en, this message translates to:
  /// **'Scan this folder'**
  String get scanPickFolderConfirm;

  /// No description provided for @scanPickFilesConfirm.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get scanPickFilesConfirm;

  /// No description provided for @scanCustomTitle.
  ///
  /// In en, this message translates to:
  /// **'Custom scan'**
  String get scanCustomTitle;

  /// No description provided for @scanCustomDescription.
  ///
  /// In en, this message translates to:
  /// **'Pick folders or files, or drag them onto this card.'**
  String get scanCustomDescription;

  /// No description provided for @scanDropToAdd.
  ///
  /// In en, this message translates to:
  /// **'Drop to add'**
  String get scanDropToAdd;

  /// No description provided for @scanDropHere.
  ///
  /// In en, this message translates to:
  /// **'Drop files or folders here'**
  String get scanDropHere;

  /// No description provided for @scanChooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose folder…'**
  String get scanChooseFolder;

  /// No description provided for @scanChooseFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose files…'**
  String get scanChooseFiles;

  /// No description provided for @scanCustomStart.
  ///
  /// In en, this message translates to:
  /// **'Start Custom Scan'**
  String get scanCustomStart;

  /// No description provided for @scanTypeQuick.
  ///
  /// In en, this message translates to:
  /// **'Quick scan'**
  String get scanTypeQuick;

  /// No description provided for @scanTypeFull.
  ///
  /// In en, this message translates to:
  /// **'Full scan'**
  String get scanTypeFull;

  /// No description provided for @scanTypeCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom scan'**
  String get scanTypeCustom;

  /// No description provided for @scanTypeScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled scan'**
  String get scanTypeScheduled;

  /// No description provided for @scanTypeRealtime.
  ///
  /// In en, this message translates to:
  /// **'Real-time protection'**
  String get scanTypeRealtime;

  /// No description provided for @sourceYara.
  ///
  /// In en, this message translates to:
  /// **'YARA rule'**
  String get sourceYara;

  /// No description provided for @sourceHashList.
  ///
  /// In en, this message translates to:
  /// **'Hash list'**
  String get sourceHashList;

  /// No description provided for @sourceHeuristic.
  ///
  /// In en, this message translates to:
  /// **'Heuristic'**
  String get sourceHeuristic;

  /// No description provided for @sourceBehavior.
  ///
  /// In en, this message translates to:
  /// **'Behavior'**
  String get sourceBehavior;

  /// No description provided for @startupKindLoginItem.
  ///
  /// In en, this message translates to:
  /// **'Login Item'**
  String get startupKindLoginItem;

  /// No description provided for @startupKindRunKey.
  ///
  /// In en, this message translates to:
  /// **'Run key'**
  String get startupKindRunKey;

  /// No description provided for @startupKindRunOnceKey.
  ///
  /// In en, this message translates to:
  /// **'RunOnce key'**
  String get startupKindRunOnceKey;

  /// No description provided for @startupKindStartupFolder.
  ///
  /// In en, this message translates to:
  /// **'Startup folder'**
  String get startupKindStartupFolder;

  /// No description provided for @startupKindScheduledTask.
  ///
  /// In en, this message translates to:
  /// **'Scheduled task'**
  String get startupKindScheduledTask;

  /// No description provided for @startupKindUnknown.
  ///
  /// In en, this message translates to:
  /// **'Startup item'**
  String get startupKindUnknown;

  /// No description provided for @progressNoScan.
  ///
  /// In en, this message translates to:
  /// **'No scan running'**
  String get progressNoScan;

  /// No description provided for @progressNoScanMessage.
  ///
  /// In en, this message translates to:
  /// **'Start a Quick, Full or Custom scan from the Scan page.'**
  String get progressNoScanMessage;

  /// No description provided for @progressChooseScan.
  ///
  /// In en, this message translates to:
  /// **'Choose a scan'**
  String get progressChooseScan;

  /// No description provided for @progressTitle.
  ///
  /// In en, this message translates to:
  /// **'{type} in progress'**
  String progressTitle(String type);

  /// No description provided for @progressStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping after the current file…'**
  String get progressStopping;

  /// No description provided for @progressKeepWorking.
  ///
  /// In en, this message translates to:
  /// **'You can keep using your computer.'**
  String get progressKeepWorking;

  /// No description provided for @progressScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning'**
  String get progressScanning;

  /// No description provided for @progressPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing…'**
  String get progressPreparing;

  /// No description provided for @metricFilesScanned.
  ///
  /// In en, this message translates to:
  /// **'Files scanned'**
  String get metricFilesScanned;

  /// No description provided for @metricDataScanned.
  ///
  /// In en, this message translates to:
  /// **'Data scanned'**
  String get metricDataScanned;

  /// No description provided for @metricThreatsFound.
  ///
  /// In en, this message translates to:
  /// **'Threats found'**
  String get metricThreatsFound;

  /// No description provided for @metricElapsed.
  ///
  /// In en, this message translates to:
  /// **'Elapsed'**
  String get metricElapsed;

  /// No description provided for @progressResumeAnyway.
  ///
  /// In en, this message translates to:
  /// **'Resume anyway'**
  String get progressResumeAnyway;

  /// No description provided for @progressCached.
  ///
  /// In en, this message translates to:
  /// **'{count} unchanged files were confirmed clean from the scan cache.'**
  String progressCached(String count);

  /// No description provided for @progressThreatsSoFar.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 threat found so far. You can act on it when the scan finishes.} other{{count} threats found so far. You can act on them when the scan finishes.}}'**
  String progressThreatsSoFar(int count);

  /// No description provided for @progressCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling…'**
  String get progressCancelling;

  /// No description provided for @progressCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel scan'**
  String get progressCancel;

  /// No description provided for @pauseBattery.
  ///
  /// In en, this message translates to:
  /// **'Paused while running on battery.'**
  String get pauseBattery;

  /// No description provided for @pauseLowBattery.
  ///
  /// In en, this message translates to:
  /// **'Paused: the battery is low.'**
  String get pauseLowBattery;

  /// No description provided for @pauseQuietMode.
  ///
  /// In en, this message translates to:
  /// **'Paused while a full-screen app is running.'**
  String get pauseQuietMode;

  /// No description provided for @deleteFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete this file?} other{Delete {count} files?}}'**
  String deleteFilesTitle(int count);

  /// No description provided for @deleteOneBody.
  ///
  /// In en, this message translates to:
  /// **'“{name}” will be permanently deleted. This can’t be undone.\n\nQuarantine is safer if you’re not sure.'**
  String deleteOneBody(String name);

  /// No description provided for @deleteManyBody.
  ///
  /// In en, this message translates to:
  /// **'These files will be permanently deleted. This can’t be undone.\n\nQuarantine is safer if you’re not sure.'**
  String get deleteManyBody;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @resultsTitle.
  ///
  /// In en, this message translates to:
  /// **'Results'**
  String get resultsTitle;

  /// No description provided for @resultsStillRunning.
  ///
  /// In en, this message translates to:
  /// **'Scan still running'**
  String get resultsStillRunning;

  /// No description provided for @resultsNone.
  ///
  /// In en, this message translates to:
  /// **'No results yet'**
  String get resultsNone;

  /// No description provided for @resultsStillRunningMessage.
  ///
  /// In en, this message translates to:
  /// **'Results appear here when the scan finishes.'**
  String get resultsStillRunningMessage;

  /// No description provided for @resultsNoneMessage.
  ///
  /// In en, this message translates to:
  /// **'Run a scan to see results here.'**
  String get resultsNoneMessage;

  /// No description provided for @resultsFailed.
  ///
  /// In en, this message translates to:
  /// **'Scan failed'**
  String get resultsFailed;

  /// No description provided for @resultsCancelled.
  ///
  /// In en, this message translates to:
  /// **'Scan cancelled'**
  String get resultsCancelled;

  /// No description provided for @resultsNoThreats.
  ///
  /// In en, this message translates to:
  /// **'No threats found'**
  String get resultsNoThreats;

  /// No description provided for @resultsFound.
  ///
  /// In en, this message translates to:
  /// **'{summary} found'**
  String resultsFound(String summary);

  /// No description provided for @filesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files'**
  String filesCount(String count);

  /// No description provided for @resultsNewScan.
  ///
  /// In en, this message translates to:
  /// **'New scan'**
  String get resultsNewScan;

  /// No description provided for @resultsFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'The scan could not be completed.'**
  String get resultsFailedMessage;

  /// No description provided for @resultsCancelledMessage.
  ///
  /// In en, this message translates to:
  /// **'The scan was stopped before it finished, so some files were not checked.'**
  String get resultsCancelledMessage;

  /// No description provided for @resultsClean.
  ///
  /// In en, this message translates to:
  /// **'Your files look clean'**
  String get resultsClean;

  /// No description provided for @resultsCleanMessage.
  ///
  /// In en, this message translates to:
  /// **'No known malware was found in {count} files.'**
  String resultsCleanMessage(String count);

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @threatsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 threat} other{{count} threats}}'**
  String threatsCount(int count);

  /// No description provided for @suspiciousFilesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 suspicious file} other{{count} suspicious files}}'**
  String suspiciousFilesCount(int count);

  /// No description provided for @problemsTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file couldn’t be read} other{{formatted} files couldn’t be read}}'**
  String problemsTitle(int count, String formatted);

  /// No description provided for @problemsFullDiskAccess.
  ///
  /// In en, this message translates to:
  /// **'macOS blocked access to some folders. Give KillingTheRats Full Disk Access to scan them.'**
  String get problemsFullDiskAccess;

  /// No description provided for @problemsProtected.
  ///
  /// In en, this message translates to:
  /// **'Some files are protected or in use by another program.'**
  String get problemsProtected;

  /// No description provided for @problemsSkipped.
  ///
  /// In en, this message translates to:
  /// **'These files were skipped.'**
  String get problemsSkipped;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get openSettings;

  /// No description provided for @andMore.
  ///
  /// In en, this message translates to:
  /// **'…and {count} more'**
  String andMore(String count);

  /// No description provided for @selectAllThreats.
  ///
  /// In en, this message translates to:
  /// **'Select all threats'**
  String get selectAllThreats;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(int count);

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @quarantineAction.
  ///
  /// In en, this message translates to:
  /// **'Quarantine'**
  String get quarantineAction;

  /// No description provided for @ignore.
  ///
  /// In en, this message translates to:
  /// **'Ignore'**
  String get ignore;

  /// No description provided for @selectFile.
  ///
  /// In en, this message translates to:
  /// **'Select {name}'**
  String selectFile(String name);

  /// No description provided for @suspiciousExplanation.
  ///
  /// In en, this message translates to:
  /// **'Suspicious ({source}): not known malware, but worth a look. Ignore it if you trust this file.'**
  String suspiciousExplanation(String source);

  /// No description provided for @foundBy.
  ///
  /// In en, this message translates to:
  /// **'Found by {source}'**
  String foundBy(String source);

  /// No description provided for @actionFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t complete the action: {error}'**
  String actionFailed(String error);

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @statusWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your decision'**
  String get statusWaiting;

  /// No description provided for @quarantineRecommended.
  ///
  /// In en, this message translates to:
  /// **'Move to quarantine (recommended)'**
  String get quarantineRecommended;

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get moreActions;

  /// No description provided for @checkVirusTotal.
  ///
  /// In en, this message translates to:
  /// **'Check on VirusTotal'**
  String get checkVirusTotal;

  /// No description provided for @deletePermanently.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get deletePermanently;

  /// No description provided for @suspicious.
  ///
  /// In en, this message translates to:
  /// **'Suspicious'**
  String get suspicious;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusQuarantined.
  ///
  /// In en, this message translates to:
  /// **'Quarantined'**
  String get statusQuarantined;

  /// No description provided for @statusDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get statusDeleted;

  /// No description provided for @statusIgnored.
  ///
  /// In en, this message translates to:
  /// **'Ignored'**
  String get statusIgnored;

  /// No description provided for @historyExported.
  ///
  /// In en, this message translates to:
  /// **'History exported to {file}.'**
  String historyExported(String file);

  /// No description provided for @historyExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export: {error}'**
  String historyExportFailed(String error);

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @historySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Every scan, including scheduled scans and real-time protection sessions'**
  String get historySubtitle;

  /// No description provided for @historyExport.
  ///
  /// In en, this message translates to:
  /// **'Export…'**
  String get historyExport;

  /// No description provided for @historyExportCsv.
  ///
  /// In en, this message translates to:
  /// **'Spreadsheet (CSV)'**
  String get historyExportCsv;

  /// No description provided for @historyExportPdf.
  ///
  /// In en, this message translates to:
  /// **'Report (PDF)'**
  String get historyExportPdf;

  /// No description provided for @historyReadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read the history'**
  String get historyReadError;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No scans yet'**
  String get historyEmpty;

  /// No description provided for @historyEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Scans you run will be listed here.'**
  String get historyEmptyMessage;

  /// No description provided for @runAScan.
  ///
  /// In en, this message translates to:
  /// **'Run a scan'**
  String get runAScan;

  /// No description provided for @recordRunning.
  ///
  /// In en, this message translates to:
  /// **'running'**
  String get recordRunning;

  /// No description provided for @recordDone.
  ///
  /// In en, this message translates to:
  /// **'completed'**
  String get recordDone;

  /// No description provided for @recordCancelled.
  ///
  /// In en, this message translates to:
  /// **'cancelled'**
  String get recordCancelled;

  /// No description provided for @recordFailed.
  ///
  /// In en, this message translates to:
  /// **'failed'**
  String get recordFailed;

  /// No description provided for @quarantineRestoreHere.
  ///
  /// In en, this message translates to:
  /// **'Restore here'**
  String get quarantineRestoreHere;

  /// No description provided for @quarantineRestored.
  ///
  /// In en, this message translates to:
  /// **'{name} was restored.'**
  String quarantineRestored(String name);

  /// No description provided for @quarantineChooseWhere.
  ///
  /// In en, this message translates to:
  /// **'Choose where to restore'**
  String get quarantineChooseWhere;

  /// No description provided for @quarantineFileExists.
  ///
  /// In en, this message translates to:
  /// **'There is already a file at\n{path}\n\nPick another name or folder for the restored file.'**
  String quarantineFileExists(String path);

  /// No description provided for @quarantineFolderGone.
  ///
  /// In en, this message translates to:
  /// **'The original folder no longer exists:\n{folder}\n\nPick a folder for the restored file.'**
  String quarantineFolderGone(String folder);

  /// No description provided for @choose.
  ///
  /// In en, this message translates to:
  /// **'Choose…'**
  String get choose;

  /// No description provided for @quarantineRestoredTo.
  ///
  /// In en, this message translates to:
  /// **'{name} was restored to {path}.'**
  String quarantineRestoredTo(String name, String path);

  /// No description provided for @quarantineDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently?'**
  String get quarantineDeleteTitle;

  /// No description provided for @quarantineDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'“{name}” ({threat}) will be removed from quarantine and deleted for good. This can’t be undone.'**
  String quarantineDeleteBody(String name, String threat);

  /// No description provided for @quarantineTitle.
  ///
  /// In en, this message translates to:
  /// **'Quarantine'**
  String get quarantineTitle;

  /// No description provided for @quarantineSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Files here are encoded and locked away, so they can’t run. Restore them if they are safe.'**
  String get quarantineSubtitle;

  /// No description provided for @quarantineReadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read the quarantine list'**
  String get quarantineReadError;

  /// No description provided for @quarantineEmpty.
  ///
  /// In en, this message translates to:
  /// **'Quarantine is empty'**
  String get quarantineEmpty;

  /// No description provided for @quarantineEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'When a scan finds a threat, choose Quarantine to lock it away here.'**
  String get quarantineEmptyMessage;

  /// No description provided for @quarantinedAgo.
  ///
  /// In en, this message translates to:
  /// **'quarantined {when}'**
  String quarantinedAgo(String when);

  /// No description provided for @quarantineFrom.
  ///
  /// In en, this message translates to:
  /// **'From {folder}'**
  String quarantineFrom(String folder);

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @historyScanNotFound.
  ///
  /// In en, this message translates to:
  /// **'Scan not found'**
  String get historyScanNotFound;

  /// No description provided for @historyScanNotFoundMessage.
  ///
  /// In en, this message translates to:
  /// **'This scan is no longer in the history.'**
  String get historyScanNotFoundMessage;

  /// No description provided for @metricUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Unreadable'**
  String get metricUnreadable;

  /// No description provided for @metricDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get metricDuration;

  /// No description provided for @historyScanned.
  ///
  /// In en, this message translates to:
  /// **'Scanned'**
  String get historyScanned;

  /// No description provided for @historyNoThreats.
  ///
  /// In en, this message translates to:
  /// **'No threats'**
  String get historyNoThreats;

  /// No description provided for @historyNoThreatsMessage.
  ///
  /// In en, this message translates to:
  /// **'Nothing was found in this scan.'**
  String get historyNoThreatsMessage;

  /// No description provided for @actionNone.
  ///
  /// In en, this message translates to:
  /// **'No action'**
  String get actionNone;

  /// No description provided for @actionRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored'**
  String get actionRestored;

  /// No description provided for @dashUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Signature update failed: {error}'**
  String dashUpdateFailed(String error);

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @dashVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String dashVersion(String version);

  /// No description provided for @dashSignatureCount.
  ///
  /// In en, this message translates to:
  /// **'{count} signatures'**
  String dashSignatureCount(String count);

  /// No description provided for @dashCheckingUpdates.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get dashCheckingUpdates;

  /// No description provided for @dashUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated {when}'**
  String dashUpdated(String when);

  /// No description provided for @dashDateUnknown.
  ///
  /// In en, this message translates to:
  /// **'Date unknown'**
  String get dashDateUnknown;

  /// No description provided for @dashChecked.
  ///
  /// In en, this message translates to:
  /// **'checked {when}'**
  String dashChecked(String when);

  /// No description provided for @dashNoScanYet.
  ///
  /// In en, this message translates to:
  /// **'Run a Quick Scan to check the usual hiding places.'**
  String get dashNoScanYet;

  /// No description provided for @dashNoThreats.
  ///
  /// In en, this message translates to:
  /// **'no threats'**
  String get dashNoThreats;

  /// No description provided for @statusLoadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Starting the scanner…'**
  String get statusLoadingTitle;

  /// No description provided for @statusLoadingBody.
  ///
  /// In en, this message translates to:
  /// **'Loading virus signatures. This takes a few seconds.'**
  String get statusLoadingBody;

  /// No description provided for @statusProtectedTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re protected'**
  String get statusProtectedTitle;

  /// No description provided for @statusProtectedBody.
  ///
  /// In en, this message translates to:
  /// **'Virus signatures are up to date and no threats are waiting for you.'**
  String get statusProtectedBody;

  /// No description provided for @statusOutOfDateTitle.
  ///
  /// In en, this message translates to:
  /// **'Signatures out of date'**
  String get statusOutOfDateTitle;

  /// No description provided for @statusOutOfDateBody.
  ///
  /// In en, this message translates to:
  /// **'Your virus signatures are more than a week old, so new threats may be missed.'**
  String get statusOutOfDateBody;

  /// No description provided for @statusThreatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Threats need attention'**
  String get statusThreatsTitle;

  /// No description provided for @statusThreatsBodyLastScan.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 threat found in your last scan still needs a decision.} other{{count} threats found in your last scan still need a decision.}}'**
  String statusThreatsBodyLastScan(int count);

  /// No description provided for @statusThreatsBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 threat found still needs a decision.} other{{count} threats found still need a decision.}}'**
  String statusThreatsBody(int count);

  /// No description provided for @statusMissingTitle.
  ///
  /// In en, this message translates to:
  /// **'Virus signatures missing'**
  String get statusMissingTitle;

  /// No description provided for @statusMissingBody.
  ///
  /// In en, this message translates to:
  /// **'KillingTheRats can’t scan until virus signatures are downloaded.'**
  String get statusMissingBody;

  /// No description provided for @statusEngineErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Scanner unavailable'**
  String get statusEngineErrorTitle;

  /// No description provided for @statusEngineErrorBody.
  ///
  /// In en, this message translates to:
  /// **'The scanning engine could not be started.'**
  String get statusEngineErrorBody;

  /// No description provided for @reviewThreats.
  ///
  /// In en, this message translates to:
  /// **'Review threats'**
  String get reviewThreats;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @viewRunningScan.
  ///
  /// In en, this message translates to:
  /// **'View running scan'**
  String get viewRunningScan;

  /// No description provided for @quickScanButton.
  ///
  /// In en, this message translates to:
  /// **'Quick Scan'**
  String get quickScanButton;

  /// No description provided for @downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get downloading;

  /// No description provided for @downloadNow.
  ///
  /// In en, this message translates to:
  /// **'Download now'**
  String get downloadNow;

  /// No description provided for @signaturesHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Download virus definitions'**
  String get signaturesHelpTitle;

  /// No description provided for @signaturesHelpDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading the ClamAV signature database (about 250 MB). This can take a few minutes.'**
  String get signaturesHelpDownloading;

  /// No description provided for @signaturesHelpBody.
  ///
  /// In en, this message translates to:
  /// **'KillingTheRats downloads ClamAV’s signature database (about 250 MB) and keeps it up to date by itself. Press “Download now” to start.'**
  String get signaturesHelpBody;

  /// No description provided for @signaturesHelpFailed.
  ///
  /// In en, this message translates to:
  /// **'The last attempt failed: {error}'**
  String signaturesHelpFailed(String error);

  /// No description provided for @signaturesHelpManual.
  ///
  /// In en, this message translates to:
  /// **'You can also download them yourself in a terminal, then press “Try again”:'**
  String get signaturesHelpManual;

  /// No description provided for @copyCommand.
  ///
  /// In en, this message translates to:
  /// **'Copy command'**
  String get copyCommand;

  /// No description provided for @commandCopied.
  ///
  /// In en, this message translates to:
  /// **'Command copied'**
  String get commandCopied;

  /// No description provided for @protCardOn.
  ///
  /// In en, this message translates to:
  /// **'Real-time protection is on'**
  String get protCardOn;

  /// No description provided for @watchingFolders.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Watching 1 folder} other{Watching {count} folders}}'**
  String watchingFolders(int count);

  /// No description provided for @newFilesChecked.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new file checked} other{{formatted} new files checked}}'**
  String newFilesChecked(int count, String formatted);

  /// No description provided for @protCardPaused.
  ///
  /// In en, this message translates to:
  /// **'Real-time protection is paused'**
  String get protCardPaused;

  /// No description provided for @protCardPausedBody.
  ///
  /// In en, this message translates to:
  /// **'New files are not checked until you resume.'**
  String get protCardPausedBody;

  /// No description provided for @protCardOff.
  ///
  /// In en, this message translates to:
  /// **'Real-time protection is off'**
  String get protCardOff;

  /// No description provided for @protCardOffBody.
  ///
  /// In en, this message translates to:
  /// **'Turn it on to check new downloads automatically.'**
  String get protCardOffBody;

  /// No description provided for @protCardStopped.
  ///
  /// In en, this message translates to:
  /// **'Real-time protection stopped'**
  String get protCardStopped;

  /// No description provided for @somethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong.'**
  String get somethingWentWrong;

  /// No description provided for @protCardStarting.
  ///
  /// In en, this message translates to:
  /// **'Real-time protection is starting'**
  String get protCardStarting;

  /// No description provided for @protCardWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the scanner.'**
  String get protCardWaiting;

  /// No description provided for @manage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get manage;

  /// No description provided for @recentRealtimeDetections.
  ///
  /// In en, this message translates to:
  /// **'Recent real-time detections'**
  String get recentRealtimeDetections;

  /// No description provided for @needsAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get needsAttention;

  /// No description provided for @possibleRansomwareIn.
  ///
  /// In en, this message translates to:
  /// **'Possible ransomware activity in {folder}'**
  String possibleRansomwareIn(String folder);

  /// No description provided for @startupTitle.
  ///
  /// In en, this message translates to:
  /// **'Startup Items'**
  String get startupTitle;

  /// No description provided for @startupUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Not available on this system'**
  String get startupUnsupported;

  /// No description provided for @startupUnsupportedMessage.
  ///
  /// In en, this message translates to:
  /// **'Startup items can be checked on macOS and Windows.'**
  String get startupUnsupportedMessage;

  /// No description provided for @startupCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item starts with your computer} other{{count} items start with your computer}}'**
  String startupCount(int count);

  /// No description provided for @startupSuspiciousCount.
  ///
  /// In en, this message translates to:
  /// **'{count} suspicious'**
  String startupSuspiciousCount(int count);

  /// No description provided for @startupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What starts with your computer, and whether it’s signed'**
  String get startupSubtitle;

  /// No description provided for @startupLoginChecked.
  ///
  /// In en, this message translates to:
  /// **'Login Items checked'**
  String get startupLoginChecked;

  /// No description provided for @startupCheckLogin.
  ///
  /// In en, this message translates to:
  /// **'Check Login Items'**
  String get startupCheckLogin;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @startupListError.
  ///
  /// In en, this message translates to:
  /// **'Startup items could not be listed: {error}'**
  String startupListError(String error);

  /// No description provided for @startupSuspiciousBanner.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item looks unusual. Suspicious doesn’t mean malware: check that you recognise it, scan the program, or turn it off.} other{{count} items look unusual. Suspicious doesn’t mean malware: check that you recognise them, scan the program, or turn them off.}}'**
  String startupSuspiciousBanner(int count);

  /// No description provided for @startupShowSystem.
  ///
  /// In en, this message translates to:
  /// **'Show {vendor} items ({count})'**
  String startupShowSystem(String vendor, int count);

  /// No description provided for @startupNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing to show'**
  String get startupNothing;

  /// No description provided for @startupNothingMessage.
  ///
  /// In en, this message translates to:
  /// **'No third-party programs start with your computer.'**
  String get startupNothingMessage;

  /// No description provided for @scanAlreadyRunning.
  ///
  /// In en, this message translates to:
  /// **'A scan is already running.'**
  String get scanAlreadyRunning;

  /// No description provided for @startupAllUsers.
  ///
  /// In en, this message translates to:
  /// **'All users'**
  String get startupAllUsers;

  /// No description provided for @off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get off;

  /// No description provided for @startupActionsFor.
  ///
  /// In en, this message translates to:
  /// **'Actions for {name}'**
  String startupActionsFor(String name);

  /// No description provided for @startupScanProgram.
  ///
  /// In en, this message translates to:
  /// **'Scan program'**
  String get startupScanProgram;

  /// No description provided for @startupTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get startupTurnOff;

  /// No description provided for @startupTurnOffAdmin.
  ///
  /// In en, this message translates to:
  /// **'Turn off (needs admin)'**
  String get startupTurnOffAdmin;

  /// No description provided for @startupTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn back on'**
  String get startupTurnOn;

  /// No description provided for @startupCopyLocation.
  ///
  /// In en, this message translates to:
  /// **'Copy location'**
  String get startupCopyLocation;

  /// No description provided for @sigProgramUnknown.
  ///
  /// In en, this message translates to:
  /// **'Program unknown'**
  String get sigProgramUnknown;

  /// No description provided for @sigProgramMissing.
  ///
  /// In en, this message translates to:
  /// **'Program not found'**
  String get sigProgramMissing;

  /// No description provided for @sigSignedBy.
  ///
  /// In en, this message translates to:
  /// **'Signed by {signer}'**
  String sigSignedBy(String signer);

  /// No description provided for @sigKnownDeveloper.
  ///
  /// In en, this message translates to:
  /// **'a known developer'**
  String get sigKnownDeveloper;

  /// No description provided for @sigInvalid.
  ///
  /// In en, this message translates to:
  /// **'Signature does not verify'**
  String get sigInvalid;

  /// No description provided for @sigAdhoc.
  ///
  /// In en, this message translates to:
  /// **'Ad-hoc signed (no developer identity)'**
  String get sigAdhoc;

  /// No description provided for @sigUnsigned.
  ///
  /// In en, this message translates to:
  /// **'Unsigned'**
  String get sigUnsigned;

  /// No description provided for @sigUnknown.
  ///
  /// In en, this message translates to:
  /// **'Signature not checked'**
  String get sigUnknown;

  /// No description provided for @flagUnsigned.
  ///
  /// In en, this message translates to:
  /// **'The program has no code signature.'**
  String get flagUnsigned;

  /// No description provided for @flagAdhoc.
  ///
  /// In en, this message translates to:
  /// **'The program is ad-hoc signed: nobody vouches for it.'**
  String get flagAdhoc;

  /// No description provided for @flagBadSignature.
  ///
  /// In en, this message translates to:
  /// **'The program’s signature doesn’t verify. It may have been modified.'**
  String get flagBadSignature;

  /// No description provided for @flagUserFolder.
  ///
  /// In en, this message translates to:
  /// **'It runs from a folder any program you run can write to.'**
  String get flagUserFolder;

  /// No description provided for @flagTempFolder.
  ///
  /// In en, this message translates to:
  /// **'It runs from a temporary folder.'**
  String get flagTempFolder;

  /// No description provided for @flagHidden.
  ///
  /// In en, this message translates to:
  /// **'It runs from a hidden file or folder.'**
  String get flagHidden;

  /// No description provided for @flagMissing.
  ///
  /// In en, this message translates to:
  /// **'The program it points to no longer exists.'**
  String get flagMissing;

  /// No description provided for @flagInterpreter.
  ///
  /// In en, this message translates to:
  /// **'It starts a shell, script host or system tool that runs other code.'**
  String get flagInterpreter;

  /// No description provided for @flagEncoded.
  ///
  /// In en, this message translates to:
  /// **'Its command line is encoded or obfuscated.'**
  String get flagEncoded;

  /// No description provided for @platWin.
  ///
  /// In en, this message translates to:
  /// **'Windows programs'**
  String get platWin;

  /// No description provided for @platUnix.
  ///
  /// In en, this message translates to:
  /// **'Linux and Unix programs'**
  String get platUnix;

  /// No description provided for @platMac.
  ///
  /// In en, this message translates to:
  /// **'macOS programs'**
  String get platMac;

  /// No description provided for @platAndroid.
  ///
  /// In en, this message translates to:
  /// **'Android apps'**
  String get platAndroid;

  /// No description provided for @platIos.
  ///
  /// In en, this message translates to:
  /// **'iOS apps'**
  String get platIos;

  /// No description provided for @platDoc.
  ///
  /// In en, this message translates to:
  /// **'Office documents'**
  String get platDoc;

  /// No description provided for @platXls.
  ///
  /// In en, this message translates to:
  /// **'Excel spreadsheets'**
  String get platXls;

  /// No description provided for @platPpt.
  ///
  /// In en, this message translates to:
  /// **'PowerPoint files'**
  String get platPpt;

  /// No description provided for @platPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF files'**
  String get platPdf;

  /// No description provided for @platHtml.
  ///
  /// In en, this message translates to:
  /// **'web pages'**
  String get platHtml;

  /// No description provided for @platJs.
  ///
  /// In en, this message translates to:
  /// **'JavaScript files'**
  String get platJs;

  /// No description provided for @platPhp.
  ///
  /// In en, this message translates to:
  /// **'PHP scripts'**
  String get platPhp;

  /// No description provided for @platPy.
  ///
  /// In en, this message translates to:
  /// **'Python scripts'**
  String get platPy;

  /// No description provided for @platJava.
  ///
  /// In en, this message translates to:
  /// **'Java programs'**
  String get platJava;

  /// No description provided for @platEmail.
  ///
  /// In en, this message translates to:
  /// **'emails'**
  String get platEmail;

  /// No description provided for @platSwf.
  ///
  /// In en, this message translates to:
  /// **'Flash files'**
  String get platSwf;

  /// No description provided for @platImg.
  ///
  /// In en, this message translates to:
  /// **'image files'**
  String get platImg;

  /// No description provided for @platTxt.
  ///
  /// In en, this message translates to:
  /// **'text files'**
  String get platTxt;

  /// No description provided for @platArchive.
  ///
  /// In en, this message translates to:
  /// **'archives'**
  String get platArchive;

  /// No description provided for @platMultiOs.
  ///
  /// In en, this message translates to:
  /// **'several operating systems'**
  String get platMultiOs;

  /// No description provided for @platAsp.
  ///
  /// In en, this message translates to:
  /// **'ASP web pages'**
  String get platAsp;

  /// No description provided for @platRtf.
  ///
  /// In en, this message translates to:
  /// **'RTF documents'**
  String get platRtf;

  /// No description provided for @catTrojan.
  ///
  /// In en, this message translates to:
  /// **'Trojan'**
  String get catTrojan;

  /// No description provided for @catTrojanWhat.
  ///
  /// In en, this message translates to:
  /// **'pretends to be something useful while doing harm in the background'**
  String get catTrojanWhat;

  /// No description provided for @catDownloader.
  ///
  /// In en, this message translates to:
  /// **'Downloader'**
  String get catDownloader;

  /// No description provided for @catDownloaderWhat.
  ///
  /// In en, this message translates to:
  /// **'fetches and installs more malware'**
  String get catDownloaderWhat;

  /// No description provided for @catDropper.
  ///
  /// In en, this message translates to:
  /// **'Dropper'**
  String get catDropper;

  /// No description provided for @catDropperWhat.
  ///
  /// In en, this message translates to:
  /// **'carries other malware and unpacks it onto the computer'**
  String get catDropperWhat;

  /// No description provided for @catExploit.
  ///
  /// In en, this message translates to:
  /// **'Exploit'**
  String get catExploit;

  /// No description provided for @catExploitWhat.
  ///
  /// In en, this message translates to:
  /// **'abuses a security hole in other software'**
  String get catExploitWhat;

  /// No description provided for @catRansomware.
  ///
  /// In en, this message translates to:
  /// **'Ransomware'**
  String get catRansomware;

  /// No description provided for @catRansomwareWhat.
  ///
  /// In en, this message translates to:
  /// **'encrypts your files and asks for money to unlock them'**
  String get catRansomwareWhat;

  /// No description provided for @catPhishing.
  ///
  /// In en, this message translates to:
  /// **'Phishing'**
  String get catPhishing;

  /// No description provided for @catPhishingWhat.
  ///
  /// In en, this message translates to:
  /// **'tries to trick you into entering passwords or payment details'**
  String get catPhishingWhat;

  /// No description provided for @catAdware.
  ///
  /// In en, this message translates to:
  /// **'Adware'**
  String get catAdware;

  /// No description provided for @catAdwareWhat.
  ///
  /// In en, this message translates to:
  /// **'shows unwanted advertising'**
  String get catAdwareWhat;

  /// No description provided for @catCoinminer.
  ///
  /// In en, this message translates to:
  /// **'Coin miner'**
  String get catCoinminer;

  /// No description provided for @catCoinminerWhat.
  ///
  /// In en, this message translates to:
  /// **'uses your computer to mine cryptocurrency'**
  String get catCoinminerWhat;

  /// No description provided for @catSpyware.
  ///
  /// In en, this message translates to:
  /// **'Spyware'**
  String get catSpyware;

  /// No description provided for @catSpywareWhat.
  ///
  /// In en, this message translates to:
  /// **'secretly collects information about you'**
  String get catSpywareWhat;

  /// No description provided for @catKeylogger.
  ///
  /// In en, this message translates to:
  /// **'Keylogger'**
  String get catKeylogger;

  /// No description provided for @catKeyloggerWhat.
  ///
  /// In en, this message translates to:
  /// **'records what you type'**
  String get catKeyloggerWhat;

  /// No description provided for @catWorm.
  ///
  /// In en, this message translates to:
  /// **'Worm'**
  String get catWorm;

  /// No description provided for @catWormWhat.
  ///
  /// In en, this message translates to:
  /// **'spreads itself to other computers'**
  String get catWormWhat;

  /// No description provided for @catVirus.
  ///
  /// In en, this message translates to:
  /// **'Virus'**
  String get catVirus;

  /// No description provided for @catVirusWhat.
  ///
  /// In en, this message translates to:
  /// **'infects other files'**
  String get catVirusWhat;

  /// No description provided for @catBackdoor.
  ///
  /// In en, this message translates to:
  /// **'Backdoor'**
  String get catBackdoor;

  /// No description provided for @catBackdoorWhat.
  ///
  /// In en, this message translates to:
  /// **'gives someone else remote control of the computer'**
  String get catBackdoorWhat;

  /// No description provided for @catRat.
  ///
  /// In en, this message translates to:
  /// **'Remote access tool'**
  String get catRat;

  /// No description provided for @catRatWhat.
  ///
  /// In en, this message translates to:
  /// **'gives someone else remote control of the computer'**
  String get catRatWhat;

  /// No description provided for @catMalware.
  ///
  /// In en, this message translates to:
  /// **'Malware'**
  String get catMalware;

  /// No description provided for @catMalwareWhat.
  ///
  /// In en, this message translates to:
  /// **'is known to be harmful'**
  String get catMalwareWhat;

  /// No description provided for @catPacked.
  ///
  /// In en, this message translates to:
  /// **'Packed program'**
  String get catPacked;

  /// No description provided for @catPackedWhat.
  ///
  /// In en, this message translates to:
  /// **'is compressed or disguised in a way malware often uses'**
  String get catPackedWhat;

  /// No description provided for @catTool.
  ///
  /// In en, this message translates to:
  /// **'Hacking tool'**
  String get catTool;

  /// No description provided for @catToolWhat.
  ///
  /// In en, this message translates to:
  /// **'is a tool attackers commonly use'**
  String get catToolWhat;

  /// No description provided for @catJoke.
  ///
  /// In en, this message translates to:
  /// **'Joke program'**
  String get catJoke;

  /// No description provided for @catJokeWhat.
  ///
  /// In en, this message translates to:
  /// **'is a prank program, usually harmless'**
  String get catJokeWhat;

  /// No description provided for @catInfostealer.
  ///
  /// In en, this message translates to:
  /// **'Info stealer'**
  String get catInfostealer;

  /// No description provided for @catInfostealerWhat.
  ///
  /// In en, this message translates to:
  /// **'steals saved passwords, cookies and wallets'**
  String get catInfostealerWhat;

  /// No description provided for @catTest.
  ///
  /// In en, this message translates to:
  /// **'Test file'**
  String get catTest;

  /// No description provided for @catTestWhat.
  ///
  /// In en, this message translates to:
  /// **'is a harmless file used to check that antivirus works'**
  String get catTestWhat;

  /// No description provided for @catRansomwareBehavior.
  ///
  /// In en, this message translates to:
  /// **'Ransomware behavior'**
  String get catRansomwareBehavior;

  /// No description provided for @infoYara.
  ///
  /// In en, this message translates to:
  /// **'Matched the YARA rule “{rule}”. Rules describe patterns found in malware; a match is a strong hint, not proof.'**
  String infoYara(String rule);

  /// No description provided for @infoHashList.
  ///
  /// In en, this message translates to:
  /// **'The file’s SHA-256 is on the “{list}” list of known malware samples. Hash matches are exact.'**
  String infoHashList(String list);

  /// No description provided for @infoRansomware.
  ///
  /// In en, this message translates to:
  /// **'Many files in this folder were rewritten within seconds, and their new contents look encrypted. That is how ransomware behaves. Encrypting, compressing or converting a batch of files yourself can look the same, so check whether you just did that. No files were moved or deleted.'**
  String get infoRansomware;

  /// No description provided for @infoRansomwareWithNote.
  ///
  /// In en, this message translates to:
  /// **'Many files in this folder were rewritten within seconds, and their new contents look encrypted, and a ransom note appeared next to them. That is how ransomware behaves. Encrypting, compressing or converting a batch of files yourself can look the same, so check whether you just did that. No files were moved or deleted.'**
  String get infoRansomwareWithNote;

  /// No description provided for @infoHeuristic.
  ///
  /// In en, this message translates to:
  /// **'ClamAV’s own checks found something unusual. This is not a known malware signature, so look at where the file came from before deciding.'**
  String get infoHeuristic;

  /// No description provided for @infoHeuristicWhat.
  ///
  /// In en, this message translates to:
  /// **'ClamAV’s own checks found something unusual ({what}). This is not a known malware signature, so look at where the file came from before deciding.'**
  String infoHeuristicWhat(String what);

  /// No description provided for @infoTest.
  ///
  /// In en, this message translates to:
  /// **'This is a test file (such as EICAR). It is harmless and only checks that scanning works.'**
  String get infoTest;

  /// No description provided for @infoCategory.
  ///
  /// In en, this message translates to:
  /// **'A {category}: something that {what}.'**
  String infoCategory(String category, String what);

  /// No description provided for @infoCategoryFor.
  ///
  /// In en, this message translates to:
  /// **'A {category} for {platform}: something that {what}.'**
  String infoCategoryFor(String category, String platform, String what);

  /// No description provided for @infoPlatform.
  ///
  /// In en, this message translates to:
  /// **'Known malware that targets {platform}.'**
  String infoPlatform(String platform);

  /// No description provided for @infoPua.
  ///
  /// In en, this message translates to:
  /// **'Marked as a potentially unwanted application: often legitimate software that behaves in ways many people don’t want.'**
  String get infoPua;

  /// No description provided for @infoUnofficial.
  ///
  /// In en, this message translates to:
  /// **'Found by a third-party signature set rather than ClamAV’s own database.'**
  String get infoUnofficial;

  /// No description provided for @infoKnown.
  ///
  /// In en, this message translates to:
  /// **'Known malware according to the signature database.'**
  String get infoKnown;

  /// No description provided for @threatTitle.
  ///
  /// In en, this message translates to:
  /// **'Threat details'**
  String get threatTitle;

  /// No description provided for @threatNothingSelected.
  ///
  /// In en, this message translates to:
  /// **'Nothing selected'**
  String get threatNothingSelected;

  /// No description provided for @threatNothingSelectedMessage.
  ///
  /// In en, this message translates to:
  /// **'Open a finding from scan results or history.'**
  String get threatNothingSelectedMessage;

  /// No description provided for @threatGoToHistory.
  ///
  /// In en, this message translates to:
  /// **'Go to History'**
  String get threatGoToHistory;

  /// No description provided for @threatSuspiciousSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Suspicious file · needs your judgment'**
  String get threatSuspiciousSubtitle;

  /// No description provided for @threatKnown.
  ///
  /// In en, this message translates to:
  /// **'Known threat'**
  String get threatKnown;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @threatWhatThisMeans.
  ///
  /// In en, this message translates to:
  /// **'What this means'**
  String get threatWhatThisMeans;

  /// No description provided for @threatFamily.
  ///
  /// In en, this message translates to:
  /// **'Family: {family}'**
  String threatFamily(String family);

  /// No description provided for @threatPua.
  ///
  /// In en, this message translates to:
  /// **'Potentially unwanted'**
  String get threatPua;

  /// No description provided for @threatFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get threatFile;

  /// No description provided for @threatName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get threatName;

  /// No description provided for @threatFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get threatFolder;

  /// No description provided for @threatOnDisk.
  ///
  /// In en, this message translates to:
  /// **'On disk'**
  String get threatOnDisk;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @threatNotOnDisk.
  ///
  /// In en, this message translates to:
  /// **'No (moved, quarantined or deleted)'**
  String get threatNotOnDisk;

  /// No description provided for @calculating.
  ///
  /// In en, this message translates to:
  /// **'Calculating…'**
  String get calculating;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @detected.
  ///
  /// In en, this message translates to:
  /// **'Detected'**
  String get detected;

  /// No description provided for @threatSearchOnline.
  ///
  /// In en, this message translates to:
  /// **'Search online'**
  String get threatSearchOnline;

  /// No description provided for @threatLookupVt.
  ///
  /// In en, this message translates to:
  /// **'Look up hash on VirusTotal'**
  String get threatLookupVt;

  /// No description provided for @threatCopyHash.
  ///
  /// In en, this message translates to:
  /// **'Copy hash'**
  String get threatCopyHash;

  /// No description provided for @showInFinder.
  ///
  /// In en, this message translates to:
  /// **'Show in Finder'**
  String get showInFinder;

  /// No description provided for @showInFolder.
  ///
  /// In en, this message translates to:
  /// **'Show in folder'**
  String get showInFolder;

  /// No description provided for @ransomStep1.
  ///
  /// In en, this message translates to:
  /// **'If you did not just encrypt, compress or convert these files yourself, act now.'**
  String get ransomStep1;

  /// No description provided for @ransomStep2.
  ///
  /// In en, this message translates to:
  /// **'Disconnect from the internet (Wi-Fi off, cable out) and unplug backup drives so they stay safe.'**
  String get ransomStep2;

  /// No description provided for @ransomStep3.
  ///
  /// In en, this message translates to:
  /// **'Save your work and quit apps you do not recognise; then restart the computer.'**
  String get ransomStep3;

  /// No description provided for @ransomStep4.
  ///
  /// In en, this message translates to:
  /// **'Run a Full Scan. Restore damaged files from a backup taken before the alert, not from synced copies.'**
  String get ransomStep4;

  /// No description provided for @ransomTitle.
  ///
  /// In en, this message translates to:
  /// **'Possible ransomware activity'**
  String get ransomTitle;

  /// No description provided for @ransomSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Suspicious activity · needs your judgment'**
  String get ransomSubtitle;

  /// No description provided for @ransomWhatToDo.
  ///
  /// In en, this message translates to:
  /// **'What to do now'**
  String get ransomWhatToDo;

  /// No description provided for @detection.
  ///
  /// In en, this message translates to:
  /// **'Detection'**
  String get detection;

  /// No description provided for @openInFinder.
  ///
  /// In en, this message translates to:
  /// **'Open in Finder'**
  String get openInFinder;

  /// No description provided for @openFolder.
  ///
  /// In en, this message translates to:
  /// **'Open folder'**
  String get openFolder;

  /// No description provided for @vtNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Turn on VirusTotal lookups and enter your API key in Settings → Detection.'**
  String get vtNotConfigured;

  /// No description provided for @vtFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check this file: {error}'**
  String vtFailed(String error);

  /// No description provided for @vtHashing.
  ///
  /// In en, this message translates to:
  /// **'Calculating the file’s SHA-256…'**
  String get vtHashing;

  /// No description provided for @vtAsking.
  ///
  /// In en, this message translates to:
  /// **'Asking VirusTotal…'**
  String get vtAsking;

  /// No description provided for @vtPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Only this hash was sent to VirusTotal, never the file.'**
  String get vtPrivacy;

  /// No description provided for @vtCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy VirusTotal link'**
  String get vtCopyLink;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @vtNeverSeen.
  ///
  /// In en, this message translates to:
  /// **'VirusTotal has never seen this file.'**
  String get vtNeverSeen;

  /// No description provided for @vtClean.
  ///
  /// In en, this message translates to:
  /// **'No engine on VirusTotal flags this file ({engines} checked it).'**
  String vtClean(int engines);

  /// No description provided for @vtFlagged.
  ///
  /// In en, this message translates to:
  /// **'{count} of {engines} engines flag this file.'**
  String vtFlagged(int count, int engines);

  /// No description provided for @vtFlaggedAs.
  ///
  /// In en, this message translates to:
  /// **'{count} of {engines} engines flag this file as {label}.'**
  String vtFlaggedAs(int count, int engines, String label);

  /// No description provided for @vtUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach VirusTotal: {error}'**
  String vtUnreachable(String error);

  /// No description provided for @vtKeyRejected.
  ///
  /// In en, this message translates to:
  /// **'VirusTotal rejected the API key. Check it in Settings.'**
  String get vtKeyRejected;

  /// No description provided for @vtQuota.
  ///
  /// In en, this message translates to:
  /// **'VirusTotal quota reached. Try again in a minute (or tomorrow).'**
  String get vtQuota;

  /// No description provided for @vtHttp.
  ///
  /// In en, this message translates to:
  /// **'VirusTotal answered with HTTP {status}.'**
  String vtHttp(int status);

  /// No description provided for @vtUnreadable.
  ///
  /// In en, this message translates to:
  /// **'VirusTotal sent an answer KillingTheRats could not read.'**
  String get vtUnreadable;

  /// No description provided for @onbStep.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String onbStep(int step, int total);

  /// No description provided for @onbWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to KillingTheRats'**
  String get onbWelcome;

  /// No description provided for @onbPointScan.
  ///
  /// In en, this message translates to:
  /// **'Scan files, folders or your whole computer for known malware with the ClamAV engine.'**
  String get onbPointScan;

  /// No description provided for @onbPointWatch.
  ///
  /// In en, this message translates to:
  /// **'Watch your Downloads and Desktop and check new files as they arrive.'**
  String get onbPointWatch;

  /// No description provided for @onbPointQuarantine.
  ///
  /// In en, this message translates to:
  /// **'Lock threats away in quarantine, where they can’t run. Restore them any time.'**
  String get onbPointQuarantine;

  /// No description provided for @onbPointAlongside.
  ///
  /// In en, this message translates to:
  /// **'Works alongside {builtin}; keep that turned on.'**
  String onbPointAlongside(String builtin);

  /// No description provided for @onbContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get onbContinue;

  /// No description provided for @onbSignaturesReady.
  ///
  /// In en, this message translates to:
  /// **'Virus definitions are ready (version {version}).'**
  String onbSignaturesReady(String version);

  /// No description provided for @onbContactingMirror.
  ///
  /// In en, this message translates to:
  /// **'Contacting the ClamAV mirror…'**
  String get onbContactingMirror;

  /// No description provided for @onbLoadingSignatures.
  ///
  /// In en, this message translates to:
  /// **'Loading the signatures…'**
  String get onbLoadingSignatures;

  /// No description provided for @onbDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'The virus definitions could not be downloaded.'**
  String get onbDownloadFailed;

  /// No description provided for @onbDownloadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Downloading virus definitions…'**
  String get onbDownloadingTitle;

  /// No description provided for @onbDownloadingBody.
  ///
  /// In en, this message translates to:
  /// **'KillingTheRats needs ClamAV’s signature database (about 250 MB) to recognise malware. It is downloaded once and then kept up to date in the background.'**
  String get onbDownloadingBody;

  /// No description provided for @onbSkipForNow.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get onbSkipForNow;

  /// No description provided for @onbFdaTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow Full Disk Access'**
  String get onbFdaTitle;

  /// No description provided for @onbFdaBody.
  ///
  /// In en, this message translates to:
  /// **'macOS protects folders like Mail, Messages, Safari and other apps’ data. To scan them, KillingTheRats needs Full Disk Access:'**
  String get onbFdaBody;

  /// No description provided for @onbFdaStep1.
  ///
  /// In en, this message translates to:
  /// **'Click “Open System Settings”.'**
  String get onbFdaStep1;

  /// No description provided for @onbFdaStep2.
  ///
  /// In en, this message translates to:
  /// **'Turn on KillingTheRats in the list (add it with + if it isn’t there).'**
  String get onbFdaStep2;

  /// No description provided for @onbFdaStep3.
  ///
  /// In en, this message translates to:
  /// **'Come back here and click Continue.'**
  String get onbFdaStep3;

  /// No description provided for @onbFdaSkip.
  ///
  /// In en, this message translates to:
  /// **'You can skip this; scans then report the folders they couldn’t read.'**
  String get onbFdaSkip;

  /// No description provided for @onbOpenSystemSettings.
  ///
  /// In en, this message translates to:
  /// **'Open System Settings'**
  String get onbOpenSystemSettings;

  /// No description provided for @onbFoldersTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch your folders'**
  String get onbFoldersTitle;

  /// No description provided for @onbFoldersBody.
  ///
  /// In en, this message translates to:
  /// **'Real-time protection checks new and changed files in these folders within seconds, even when this window is closed. Downloads and Desktop are where most malware arrives.'**
  String get onbFoldersBody;

  /// No description provided for @onbFirstScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Run your first scan'**
  String get onbFirstScanTitle;

  /// No description provided for @onbFirstScanBody.
  ///
  /// In en, this message translates to:
  /// **'A Quick Scan checks Downloads, Desktop, Documents and the places programs use to start with your computer. It usually takes a few minutes, and you can keep working meanwhile.'**
  String get onbFirstScanBody;

  /// No description provided for @onbGoToDashboard.
  ///
  /// In en, this message translates to:
  /// **'Go to the dashboard'**
  String get onbGoToDashboard;

  /// No description provided for @onbRunQuickScan.
  ///
  /// In en, this message translates to:
  /// **'Run Quick Scan'**
  String get onbRunQuickScan;

  /// No description provided for @monday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get monday;

  /// No description provided for @tuesday.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get tuesday;

  /// No description provided for @wednesday.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get wednesday;

  /// No description provided for @thursday.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get thursday;

  /// No description provided for @friday.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get friday;

  /// No description provided for @saturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get saturday;

  /// No description provided for @sunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get sunday;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @setGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get setGeneral;

  /// No description provided for @setStartAtLogin.
  ///
  /// In en, this message translates to:
  /// **'Start at login'**
  String get setStartAtLogin;

  /// No description provided for @setStartAtLoginBody.
  ///
  /// In en, this message translates to:
  /// **'Opens hidden in the {tray} when you sign in.'**
  String setStartAtLoginBody(String tray);

  /// No description provided for @setStartAtLoginBodyDev.
  ///
  /// In en, this message translates to:
  /// **'Opens hidden in the {tray} when you sign in (applies to installed builds).'**
  String setStartAtLoginBodyDev(String tray);

  /// No description provided for @setCloseToTray.
  ///
  /// In en, this message translates to:
  /// **'Keep running when the window is closed'**
  String get setCloseToTray;

  /// No description provided for @setCloseToTrayBody.
  ///
  /// In en, this message translates to:
  /// **'Closing the window hides KillingTheRats in the {tray}.'**
  String setCloseToTrayBody(String tray);

  /// No description provided for @setNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get setNotifications;

  /// No description provided for @setNotificationsBody.
  ///
  /// In en, this message translates to:
  /// **'Threats found, finished scans and signature updates.'**
  String get setNotificationsBody;

  /// No description provided for @setScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled scans'**
  String get setScheduled;

  /// No description provided for @setDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get setDaily;

  /// No description provided for @setWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get setWeekly;

  /// No description provided for @setDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get setDay;

  /// No description provided for @setTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get setTime;

  /// No description provided for @setSkipOnBattery.
  ///
  /// In en, this message translates to:
  /// **'Skip when running on battery'**
  String get setSkipOnBattery;

  /// No description provided for @setScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning'**
  String get setScanning;

  /// No description provided for @setMaxFileSize.
  ///
  /// In en, this message translates to:
  /// **'Maximum file size'**
  String get setMaxFileSize;

  /// No description provided for @setMaxFileSizeBody.
  ///
  /// In en, this message translates to:
  /// **'Larger files are skipped by scans and real-time protection.'**
  String get setMaxFileSizeBody;

  /// No description provided for @setDefaultSize.
  ///
  /// In en, this message translates to:
  /// **'Default (100 MB)'**
  String get setDefaultSize;

  /// No description provided for @setExclusions.
  ///
  /// In en, this message translates to:
  /// **'Exclusions'**
  String get setExclusions;

  /// No description provided for @setNoExclusions.
  ///
  /// In en, this message translates to:
  /// **'No folders are excluded.'**
  String get setNoExclusions;

  /// No description provided for @setExclusionsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 folder skipped by every scan.} other{{count} folders skipped by every scan.}}'**
  String setExclusionsCount(int count);

  /// No description provided for @setExcludeFolder.
  ///
  /// In en, this message translates to:
  /// **'Exclude this folder'**
  String get setExcludeFolder;

  /// No description provided for @setPerformance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get setPerformance;

  /// No description provided for @setQuietMode.
  ///
  /// In en, this message translates to:
  /// **'Quiet mode'**
  String get setQuietMode;

  /// No description provided for @setQuietModeBody.
  ///
  /// In en, this message translates to:
  /// **'While a game or another app runs full screen, scheduled scans wait and notifications are held back until you are done.'**
  String get setQuietModeBody;

  /// No description provided for @setPauseOnBattery.
  ///
  /// In en, this message translates to:
  /// **'Pause scans on battery'**
  String get setPauseOnBattery;

  /// No description provided for @setPauseOnBatteryBody.
  ///
  /// In en, this message translates to:
  /// **'Running scans wait until the computer is plugged in.'**
  String get setPauseOnBatteryBody;

  /// No description provided for @setPauseLowBattery.
  ///
  /// In en, this message translates to:
  /// **'Pause scans when the battery is low'**
  String get setPauseLowBattery;

  /// No description provided for @setPauseLowBatteryBody.
  ///
  /// In en, this message translates to:
  /// **'At {percent} % or less, running scans wait for a charger.'**
  String setPauseLowBatteryBody(int percent);

  /// No description provided for @setSignatureUpdates.
  ///
  /// In en, this message translates to:
  /// **'Signature updates'**
  String get setSignatureUpdates;

  /// No description provided for @setCheckForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get setCheckForUpdates;

  /// No description provided for @setCheckForUpdatesBody.
  ///
  /// In en, this message translates to:
  /// **'ClamAV asks clients to check at most once an hour.'**
  String get setCheckForUpdatesBody;

  /// No description provided for @setOnceADay.
  ///
  /// In en, this message translates to:
  /// **'Once a day'**
  String get setOnceADay;

  /// No description provided for @setEveryHours.
  ///
  /// In en, this message translates to:
  /// **'Every {hours} hours'**
  String setEveryHours(int hours);

  /// No description provided for @setChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get setChecking;

  /// No description provided for @setNeverChecked.
  ///
  /// In en, this message translates to:
  /// **'Never checked'**
  String get setNeverChecked;

  /// No description provided for @setLastChecked.
  ///
  /// In en, this message translates to:
  /// **'Last checked {when}'**
  String setLastChecked(String when);

  /// No description provided for @setLastAttemptFailed.
  ///
  /// In en, this message translates to:
  /// **'Last attempt failed: {error}'**
  String setLastAttemptFailed(String error);

  /// No description provided for @setCheckNow.
  ///
  /// In en, this message translates to:
  /// **'Check now'**
  String get setCheckNow;

  /// No description provided for @setAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get setAppearance;

  /// No description provided for @setTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get setTheme;

  /// No description provided for @setLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get setLight;

  /// No description provided for @setDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get setDark;

  /// No description provided for @setAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get setAbout;

  /// No description provided for @setAppVersion.
  ///
  /// In en, this message translates to:
  /// **'App version'**
  String get setAppVersion;

  /// No description provided for @setScannerCore.
  ///
  /// In en, this message translates to:
  /// **'Scanner core'**
  String get setScannerCore;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @notLoaded.
  ///
  /// In en, this message translates to:
  /// **'Not loaded'**
  String get notLoaded;

  /// No description provided for @setDataFolder.
  ///
  /// In en, this message translates to:
  /// **'Data folder'**
  String get setDataFolder;

  /// No description provided for @menuBar.
  ///
  /// In en, this message translates to:
  /// **'menu bar'**
  String get menuBar;

  /// No description provided for @systemTray.
  ///
  /// In en, this message translates to:
  /// **'system tray'**
  String get systemTray;

  /// No description provided for @setNotScheduled.
  ///
  /// In en, this message translates to:
  /// **'Not scheduled'**
  String get setNotScheduled;

  /// No description provided for @setEveryDayAt.
  ///
  /// In en, this message translates to:
  /// **'Every day at {time}'**
  String setEveryDayAt(String time);

  /// No description provided for @setEveryWeekdayAt.
  ///
  /// In en, this message translates to:
  /// **'Every {day} at {time}'**
  String setEveryWeekdayAt(String day, String time);

  /// No description provided for @setLastSkipped.
  ///
  /// In en, this message translates to:
  /// **'last skipped (on battery) {when}'**
  String setLastSkipped(String when);

  /// No description provided for @setLastRan.
  ///
  /// In en, this message translates to:
  /// **'last ran {when}'**
  String setLastRan(String when);

  /// No description provided for @setNext.
  ///
  /// In en, this message translates to:
  /// **'next {when}'**
  String setNext(String when);

  /// No description provided for @setDetection.
  ///
  /// In en, this message translates to:
  /// **'Detection'**
  String get setDetection;

  /// No description provided for @detYaraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not available in this build (libyara missing).'**
  String get detYaraUnavailable;

  /// No description provided for @detYaraOff.
  ///
  /// In en, this message translates to:
  /// **'Off. Only ClamAV signatures are used.'**
  String get detYaraOff;

  /// No description provided for @detYaraActive.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 rule active (bundled and your own). Runs after ClamAV on every file.} other{{formatted} rules active (bundled and your own). Runs after ClamAV on every file.}}'**
  String detYaraActive(int count, String formatted);

  /// No description provided for @detOff.
  ///
  /// In en, this message translates to:
  /// **'Off.'**
  String get detOff;

  /// No description provided for @detHashDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading the latest MalwareBazaar hashes…'**
  String get detHashDownloading;

  /// No description provided for @detHashCount.
  ///
  /// In en, this message translates to:
  /// **'{count} known-malware hashes'**
  String detHashCount(String count);

  /// No description provided for @detNeverDownloaded.
  ///
  /// In en, this message translates to:
  /// **'never downloaded'**
  String get detNeverDownloaded;

  /// No description provided for @detUpdated.
  ///
  /// In en, this message translates to:
  /// **'updated {when}'**
  String detUpdated(String when);

  /// No description provided for @detYaraRules.
  ///
  /// In en, this message translates to:
  /// **'YARA rules'**
  String get detYaraRules;

  /// No description provided for @detYourRules.
  ///
  /// In en, this message translates to:
  /// **'Your rules folder'**
  String get detYourRules;

  /// No description provided for @detRuleFilesSkipped.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 rule file skipped: {error}} other{{count} rule files skipped: {error}}}'**
  String detRuleFilesSkipped(int count, String error);

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'error'**
  String get error;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @detReloadRules.
  ///
  /// In en, this message translates to:
  /// **'Reload rules'**
  String get detReloadRules;

  /// No description provided for @detSelfTestMissed.
  ///
  /// In en, this message translates to:
  /// **'The YARA self-test file was not detected. Are the bundled rules installed?'**
  String get detSelfTestMissed;

  /// No description provided for @detSelfTestOk.
  ///
  /// In en, this message translates to:
  /// **'YARA works: the test file was detected as {name}.'**
  String detSelfTestOk(String name);

  /// No description provided for @detSelfTestFailed.
  ///
  /// In en, this message translates to:
  /// **'The YARA test could not run: {error}'**
  String detSelfTestFailed(String error);

  /// No description provided for @detTest.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get detTest;

  /// No description provided for @detHashList.
  ///
  /// In en, this message translates to:
  /// **'Known-malware hash list'**
  String get detHashList;

  /// No description provided for @detNeedsAuthKey.
  ///
  /// In en, this message translates to:
  /// **'Needs a free abuse.ch Auth-Key ({url}). Lists you add as .txt files are used either way.'**
  String detNeedsAuthKey(String url);

  /// No description provided for @detLastDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Last download failed: {error}'**
  String detLastDownloadFailed(String error);

  /// No description provided for @detHashListBody.
  ///
  /// In en, this message translates to:
  /// **'Recent malware hashes, checked every 12 hours. Add your own lists as .txt files.'**
  String get detHashListBody;

  /// No description provided for @detAuthKeyHelp.
  ///
  /// In en, this message translates to:
  /// **'MalwareBazaar downloads need a free Auth-Key from {url}. It is stored on this computer and only sent to abuse.ch.'**
  String detAuthKeyHelp(String url);

  /// No description provided for @detAddAuthKey.
  ///
  /// In en, this message translates to:
  /// **'Add Auth-Key…'**
  String get detAddAuthKey;

  /// No description provided for @detUpdateNow.
  ///
  /// In en, this message translates to:
  /// **'Update now'**
  String get detUpdateNow;

  /// No description provided for @detVtLookups.
  ///
  /// In en, this message translates to:
  /// **'VirusTotal lookups'**
  String get detVtLookups;

  /// No description provided for @detVtLookupsBody.
  ///
  /// In en, this message translates to:
  /// **'Adds “Check on VirusTotal” to results and startup items. Only the file’s SHA-256 is sent, never the file. Uses your own free API key (4 lookups a minute).'**
  String get detVtLookupsBody;

  /// No description provided for @detVtKey.
  ///
  /// In en, this message translates to:
  /// **'VirusTotal API key'**
  String get detVtKey;

  /// No description provided for @detVtKeyMissing.
  ///
  /// In en, this message translates to:
  /// **'Not set: lookups are off until you add one.'**
  String get detVtKeyMissing;

  /// No description provided for @detVtKeyHelp.
  ///
  /// In en, this message translates to:
  /// **'Find it on virustotal.com under your profile → API key. It is stored on this computer only.'**
  String get detVtKeyHelp;

  /// No description provided for @detAddKey.
  ///
  /// In en, this message translates to:
  /// **'Add key…'**
  String get detAddKey;

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change…'**
  String get change;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @maintTitle.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get maintTitle;

  /// No description provided for @maintProcess.
  ///
  /// In en, this message translates to:
  /// **'Scanner process'**
  String get maintProcess;

  /// No description provided for @maintClearCache.
  ///
  /// In en, this message translates to:
  /// **'Clear scan cache'**
  String get maintClearCache;

  /// No description provided for @maintAppUpdates.
  ///
  /// In en, this message translates to:
  /// **'App updates'**
  String get maintAppUpdates;

  /// No description provided for @maintAppUpdatesBody.
  ///
  /// In en, this message translates to:
  /// **'Checked daily. Updates are signed and verified before they install.'**
  String get maintAppUpdatesBody;

  /// No description provided for @maintUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not available in this build.'**
  String get maintUnavailable;

  /// No description provided for @maintCheckUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates…'**
  String get maintCheckUpdates;

  /// No description provided for @maintSettingsFile.
  ///
  /// In en, this message translates to:
  /// **'Settings file'**
  String get maintSettingsFile;

  /// No description provided for @maintSettingsFileBody.
  ///
  /// In en, this message translates to:
  /// **'Copy your settings to another computer. API keys are not exported.'**
  String get maintSettingsFileBody;

  /// No description provided for @maintImport.
  ///
  /// In en, this message translates to:
  /// **'Import…'**
  String get maintImport;

  /// No description provided for @maintDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get maintDiagnostics;

  /// No description provided for @maintDiagnosticsBody.
  ///
  /// In en, this message translates to:
  /// **'Saves logs and version details as a zip you can attach to a bug report. Nothing is sent anywhere; history, quarantined files and API keys are never included.'**
  String get maintDiagnosticsBody;

  /// No description provided for @maintSaveDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Save diagnostics…'**
  String get maintSaveDiagnostics;

  /// No description provided for @maintUninstall.
  ///
  /// In en, this message translates to:
  /// **'Uninstall KillingTheRats'**
  String get maintUninstall;

  /// No description provided for @maintUninstallBody.
  ///
  /// In en, this message translates to:
  /// **'Stops protection, removes the login items and moves the app to the Trash.'**
  String get maintUninstallBody;

  /// No description provided for @maintUninstallButton.
  ///
  /// In en, this message translates to:
  /// **'Uninstall…'**
  String get maintUninstallButton;

  /// No description provided for @maintInProcess.
  ///
  /// In en, this message translates to:
  /// **'Runs inside the app.'**
  String get maintInProcess;

  /// No description provided for @maintAgentRunning.
  ///
  /// In en, this message translates to:
  /// **'Running separately (hs-agent)'**
  String get maintAgentRunning;

  /// No description provided for @maintAgentRunningPid.
  ///
  /// In en, this message translates to:
  /// **'Running separately (hs-agent, process {pid})'**
  String maintAgentRunningPid(String pid);

  /// No description provided for @maintRestarting.
  ///
  /// In en, this message translates to:
  /// **'Restarting…'**
  String get maintRestarting;

  /// No description provided for @maintNotRunning.
  ///
  /// In en, this message translates to:
  /// **'Not running: {reason}'**
  String maintNotRunning(String reason);

  /// No description provided for @maintRestarts.
  ///
  /// In en, this message translates to:
  /// **'restarted {count}× since the app started'**
  String maintRestarts(int count);

  /// No description provided for @maintCached.
  ///
  /// In en, this message translates to:
  /// **'{count} files known clean'**
  String maintCached(String count);

  /// No description provided for @maintCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Scan cache cleared. The next scan checks every file again.'**
  String get maintCacheCleared;

  /// No description provided for @maintCacheClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not clear the cache: {error}'**
  String maintCacheClearFailed(String error);

  /// No description provided for @maintExported.
  ///
  /// In en, this message translates to:
  /// **'Settings exported.'**
  String get maintExported;

  /// No description provided for @maintSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save: {error}'**
  String maintSaveFailed(String error);

  /// No description provided for @maintImported.
  ///
  /// In en, this message translates to:
  /// **'Settings imported.'**
  String get maintImported;

  /// No description provided for @maintZipArchive.
  ///
  /// In en, this message translates to:
  /// **'Zip archive'**
  String get maintZipArchive;

  /// No description provided for @maintDiagnosticsSaved.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics saved.'**
  String get maintDiagnosticsSaved;

  /// No description provided for @maintUninstallTitle.
  ///
  /// In en, this message translates to:
  /// **'Uninstall KillingTheRats?'**
  String get maintUninstallTitle;

  /// No description provided for @maintUninstallDialogBody.
  ///
  /// In en, this message translates to:
  /// **'Real-time protection stops and the app moves to the Trash.'**
  String get maintUninstallDialogBody;

  /// No description provided for @maintKeepData.
  ///
  /// In en, this message translates to:
  /// **'Keep quarantined files and scan history'**
  String get maintKeepData;

  /// No description provided for @maintKeepDataBody.
  ///
  /// In en, this message translates to:
  /// **'Useful if you reinstall later.'**
  String get maintKeepDataBody;

  /// No description provided for @maintUninstallConfirm.
  ///
  /// In en, this message translates to:
  /// **'Uninstall'**
  String get maintUninstallConfirm;

  /// No description provided for @trayThreats.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 threat needs attention} other{{count} threats need attention}}'**
  String trayThreats(int count);

  /// No description provided for @trayPaused.
  ///
  /// In en, this message translates to:
  /// **'Real-time protection paused'**
  String get trayPaused;

  /// No description provided for @trayOff.
  ///
  /// In en, this message translates to:
  /// **'Real-time protection off'**
  String get trayOff;

  /// No description provided for @trayScanning.
  ///
  /// In en, this message translates to:
  /// **'scanning'**
  String get trayScanning;

  /// No description provided for @notifScanFinished.
  ///
  /// In en, this message translates to:
  /// **'{type} finished'**
  String notifScanFinished(String type);

  /// No description provided for @notifScanThreats.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{type}: 1 threat found} other{{type}: {count} threats found}}'**
  String notifScanThreats(String type, int count);

  /// No description provided for @notifNoThreatsIn.
  ///
  /// In en, this message translates to:
  /// **'No threats found in {count} files.'**
  String notifNoThreatsIn(int count);

  /// No description provided for @notifOpenToAct.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Open KillingTheRats to quarantine or delete it.} other{Open KillingTheRats to quarantine or delete them.}}'**
  String notifOpenToAct(int count);

  /// No description provided for @notifScanFailed.
  ///
  /// In en, this message translates to:
  /// **'{type} failed'**
  String notifScanFailed(String type);

  /// No description provided for @notifScanCancelled.
  ///
  /// In en, this message translates to:
  /// **'{type} cancelled'**
  String notifScanCancelled(String type);

  /// No description provided for @notifFoundBeforeStop.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 threat was found before it stopped.} other{{count} threats were found before it stopped.}}'**
  String notifFoundBeforeStop(int count);

  /// No description provided for @protNoFolders.
  ///
  /// In en, this message translates to:
  /// **'No folders to watch.'**
  String get protNoFolders;

  /// No description provided for @notifRansomware.
  ///
  /// In en, this message translates to:
  /// **'{count} files in {folder} were just rewritten with encrypted-looking content. If you did not do this, disconnect from the network and unplug backup drives now, then open KillingTheRats.'**
  String notifRansomware(int count, String folder);

  /// No description provided for @notifRansomwareNote.
  ///
  /// In en, this message translates to:
  /// **'{count} files in {folder} were just rewritten with encrypted-looking content and a ransom note appeared. If you did not do this, disconnect from the network and unplug backup drives now, then open KillingTheRats.'**
  String notifRansomwareNote(int count, String folder);

  /// No description provided for @notifSuspiciousFile.
  ///
  /// In en, this message translates to:
  /// **'Suspicious file'**
  String get notifSuspiciousFile;

  /// No description provided for @notifSuspiciousBody.
  ///
  /// In en, this message translates to:
  /// **'{name} matches {threat}. It was left in place; open KillingTheRats to decide what to do.'**
  String notifSuspiciousBody(String name, String threat);

  /// No description provided for @notifQuarantined.
  ///
  /// In en, this message translates to:
  /// **'Threat quarantined'**
  String get notifQuarantined;

  /// No description provided for @notifQuarantinedBody.
  ///
  /// In en, this message translates to:
  /// **'{name} contained {threat} and was moved to quarantine.'**
  String notifQuarantinedBody(String name, String threat);

  /// No description provided for @notifThreatFound.
  ///
  /// In en, this message translates to:
  /// **'Threat found'**
  String get notifThreatFound;

  /// No description provided for @notifThreatBody.
  ///
  /// In en, this message translates to:
  /// **'{name} contains {threat}. Open KillingTheRats to deal with it.'**
  String notifThreatBody(String name, String threat);

  /// No description provided for @notifThreatNotQuarantined.
  ///
  /// In en, this message translates to:
  /// **'{name} contains {threat}, but it could not be quarantined: {error}'**
  String notifThreatNotQuarantined(String name, String threat, String error);

  /// No description provided for @trayOpen.
  ///
  /// In en, this message translates to:
  /// **'Open KillingTheRats'**
  String get trayOpen;

  /// No description provided for @trayPause.
  ///
  /// In en, this message translates to:
  /// **'Pause protection'**
  String get trayPause;

  /// No description provided for @trayResume.
  ///
  /// In en, this message translates to:
  /// **'Resume protection'**
  String get trayResume;

  /// No description provided for @trayQuit.
  ///
  /// In en, this message translates to:
  /// **'Quit KillingTheRats'**
  String get trayQuit;

  /// No description provided for @notifWhileBusy.
  ///
  /// In en, this message translates to:
  /// **'While you were busy'**
  String get notifWhileBusy;

  /// No description provided for @notifEarlier.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 earlier notification is in History.} other{{count} earlier notifications are in History.}}'**
  String notifEarlier(int count);

  /// No description provided for @notifSigUpdated.
  ///
  /// In en, this message translates to:
  /// **'Virus signatures updated'**
  String get notifSigUpdated;

  /// No description provided for @notifSigUpdatedBody.
  ///
  /// In en, this message translates to:
  /// **'Now using signature version {version}.'**
  String notifSigUpdatedBody(String version);

  /// No description provided for @notifSigFailed.
  ///
  /// In en, this message translates to:
  /// **'Signature update failed'**
  String get notifSigFailed;

  /// No description provided for @scanNothingToScan.
  ///
  /// In en, this message translates to:
  /// **'There is nothing to scan: none of the selected folders exist.'**
  String get scanNothingToScan;

  /// No description provided for @scanStoppedUnexpectedly.
  ///
  /// In en, this message translates to:
  /// **'The scanner stopped unexpectedly.'**
  String get scanStoppedUnexpectedly;

  /// No description provided for @protDotOn.
  ///
  /// In en, this message translates to:
  /// **'on'**
  String get protDotOn;

  /// No description provided for @protDotStarting.
  ///
  /// In en, this message translates to:
  /// **'starting'**
  String get protDotStarting;

  /// No description provided for @protDotPaused.
  ///
  /// In en, this message translates to:
  /// **'paused'**
  String get protDotPaused;

  /// No description provided for @protDotError.
  ///
  /// In en, this message translates to:
  /// **'error'**
  String get protDotError;

  /// No description provided for @protDotOff.
  ///
  /// In en, this message translates to:
  /// **'off'**
  String get protDotOff;

  /// No description provided for @protDot.
  ///
  /// In en, this message translates to:
  /// **'Protection {state}'**
  String protDot(String state);

  /// No description provided for @footerLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading signatures…'**
  String get footerLoading;

  /// No description provided for @footerMissing.
  ///
  /// In en, this message translates to:
  /// **'Signatures missing'**
  String get footerMissing;

  /// No description provided for @footerVersion.
  ///
  /// In en, this message translates to:
  /// **'Signatures {version}'**
  String footerVersion(String version);

  /// No description provided for @agentCrashLoop.
  ///
  /// In en, this message translates to:
  /// **'Protection keeps stopping. Retrying in a minute.'**
  String get agentCrashLoop;

  /// No description provided for @scanCouldNotRun.
  ///
  /// In en, this message translates to:
  /// **'The scan could not run.'**
  String get scanCouldNotRun;

  /// No description provided for @scanCouldNotRunReason.
  ///
  /// In en, this message translates to:
  /// **'The scan could not run ({reason}).'**
  String scanCouldNotRunReason(String reason);

  /// No description provided for @scanStoppedWhile.
  ///
  /// In en, this message translates to:
  /// **'The scanner stopped unexpectedly while scanning {path}.'**
  String scanStoppedWhile(String path);

  /// No description provided for @hashNeedsKey.
  ///
  /// In en, this message translates to:
  /// **'MalwareBazaar needs a free abuse.ch Auth-Key ({url}). Add it in Settings → Detection.'**
  String hashNeedsKey(String url);

  /// No description provided for @hashUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach MalwareBazaar ({error}).'**
  String hashUnreachable(String error);

  /// No description provided for @hashKeyRejected.
  ///
  /// In en, this message translates to:
  /// **'MalwareBazaar rejected the Auth-Key. Check it in Settings → Detection.'**
  String get hashKeyRejected;

  /// No description provided for @hashHttp.
  ///
  /// In en, this message translates to:
  /// **'MalwareBazaar answered with HTTP {status}.'**
  String hashHttp(int status);

  /// No description provided for @hashEmpty.
  ///
  /// In en, this message translates to:
  /// **'The downloaded hash list was empty.'**
  String get hashEmpty;

  /// No description provided for @fcStart.
  ///
  /// In en, this message translates to:
  /// **'Could not start freshclam: {error}'**
  String fcStart(String error);

  /// No description provided for @fc40.
  ///
  /// In en, this message translates to:
  /// **'freshclam was given an unknown option.'**
  String get fc40;

  /// No description provided for @fc50.
  ///
  /// In en, this message translates to:
  /// **'freshclam could not open the signature folder.'**
  String get fc50;

  /// No description provided for @fc51.
  ///
  /// In en, this message translates to:
  /// **'freshclam could not check the signature version (DNS).'**
  String get fc51;

  /// No description provided for @fc52.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to the ClamAV update server. Check your internet connection.'**
  String get fc52;

  /// No description provided for @fc53.
  ///
  /// In en, this message translates to:
  /// **'freshclam could not read the existing signatures.'**
  String get fc53;

  /// No description provided for @fc54.
  ///
  /// In en, this message translates to:
  /// **'The update server answered with an error. It may be rate limiting; try again later.'**
  String get fc54;

  /// No description provided for @fc55.
  ///
  /// In en, this message translates to:
  /// **'freshclam ran out of memory.'**
  String get fc55;

  /// No description provided for @fc56.
  ///
  /// In en, this message translates to:
  /// **'The downloaded signatures were invalid.'**
  String get fc56;

  /// No description provided for @fc57.
  ///
  /// In en, this message translates to:
  /// **'freshclam could not write the signatures to disk.'**
  String get fc57;

  /// No description provided for @fc58.
  ///
  /// In en, this message translates to:
  /// **'freshclam could not read its configuration.'**
  String get fc58;

  /// No description provided for @fc59.
  ///
  /// In en, this message translates to:
  /// **'freshclam could not determine the current user.'**
  String get fc59;

  /// No description provided for @fc62.
  ///
  /// In en, this message translates to:
  /// **'freshclam could not open its log file.'**
  String get fc62;

  /// No description provided for @fcOther.
  ///
  /// In en, this message translates to:
  /// **'freshclam failed (exit code {code}).'**
  String fcOther(int code);

  /// No description provided for @fcUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Signature updates are not available in this build.'**
  String get fcUnavailable;

  /// No description provided for @importNotSettings.
  ///
  /// In en, this message translates to:
  /// **'This file is not a KillingTheRats settings export.'**
  String get importNotSettings;

  /// No description provided for @importNewer.
  ///
  /// In en, this message translates to:
  /// **'This settings file was made by a newer version of KillingTheRats.'**
  String get importNewer;

  /// No description provided for @importIncomplete.
  ///
  /// In en, this message translates to:
  /// **'The settings file is incomplete.'**
  String get importIncomplete;

  /// No description provided for @startupLoginDenied.
  ///
  /// In en, this message translates to:
  /// **'macOS didn’t let KillingTheRats read your Login Items. Allow it under System Settings → Privacy & Security → Automation, then try again.'**
  String get startupLoginDenied;

  /// No description provided for @startupNeedsAdmin.
  ///
  /// In en, this message translates to:
  /// **'Changing this item needs administrator rights.'**
  String get startupNeedsAdmin;

  /// No description provided for @startupNoRecord.
  ///
  /// In en, this message translates to:
  /// **'KillingTheRats has no record of turning off {name}.'**
  String startupNoRecord(String name);

  /// No description provided for @startupExistsAgain.
  ///
  /// In en, this message translates to:
  /// **'{name} already exists again in LaunchAgents.'**
  String startupExistsAgain(String name);

  /// No description provided for @startupCopyMissing.
  ///
  /// In en, this message translates to:
  /// **'The saved copy of this item is missing.'**
  String get startupCopyMissing;

  /// No description provided for @startupWindowsRefused.
  ///
  /// In en, this message translates to:
  /// **'Windows refused the change (exit code {code}).'**
  String startupWindowsRefused(int code);
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'nl'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'nl':
      return AppLocalizationsNl();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
