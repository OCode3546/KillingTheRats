// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Dutch Flemish (`nl`).
class AppLocalizationsNl extends AppLocalizations {
  AppLocalizationsNl([String locale = 'nl']) : super(locale);

  @override
  String get navDashboard => 'Overzicht';

  @override
  String get navScan => 'Scannen';

  @override
  String get navProtection => 'Bescherming';

  @override
  String get navStartup => 'Opstarten';

  @override
  String get navQuarantine => 'Quarantaine';

  @override
  String get navHistory => 'Geschiedenis';

  @override
  String get navSettings => 'Instellingen';

  @override
  String get dashboardTitle => 'Overzicht';

  @override
  String get dashboardSubtitle => 'Je computer in één oogopslag';

  @override
  String get cardLastScan => 'Laatste scan';

  @override
  String get cardSignatures => 'Virusdefinities';

  @override
  String get cardThisMonth => 'Deze maand';

  @override
  String get cardEngine => 'Scanner';

  @override
  String get never => 'Nooit';

  @override
  String filesScanned(String count) {
    return '$count bestanden gescand';
  }

  @override
  String threatsBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bedreigingen tegengehouden',
      one: '1 bedreiging tegengehouden',
    );
    return '$_temp0';
  }

  @override
  String scansCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count scans', one: '1 scan');
    return '$_temp0';
  }

  @override
  String get agentRestarting => 'Bescherming wordt opnieuw gestart…';

  @override
  String agentFailed(String reason) {
    return 'De bescherming draait niet: $reason.';
  }

  @override
  String get languageTitle => 'Taal';

  @override
  String get languageSystem => 'Systeem';

  @override
  String get languageSubtitle => 'Een deel van de app is vertaald; de rest is voorlopig Engels.';
}
