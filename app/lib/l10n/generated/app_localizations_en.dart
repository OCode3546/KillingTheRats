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
}
