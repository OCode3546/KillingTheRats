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

  /// No description provided for @languageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Parts of the app are translated; the rest stays in English for now.'**
  String get languageSubtitle;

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
