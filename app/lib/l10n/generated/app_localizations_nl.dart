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

  @override
  String get protectionTitle => 'Realtimebeveiliging';

  @override
  String get protectionSubtitle =>
      'Nieuwe en gewijzigde bestanden in bewaakte mappen worden binnen enkele seconden gescand.';

  @override
  String protectionStatusOn(String files, int threats) {
    String _temp0 = intl.Intl.pluralLogic(
      threats,
      locale: localeName,
      other: '$threats bedreigingen gevonden',
      one: '1 bedreiging gevonden',
    );
    return 'Aan · $files nieuwe bestanden gecontroleerd, $_temp0';
  }

  @override
  String get protectionStarting => 'Bezig met starten…';

  @override
  String get protectionWaiting => 'Wachten tot de scanner gestart is…';

  @override
  String get protectionPausedMenuBar => 'Gepauzeerd via de menubalk tot je het hervat.';

  @override
  String get protectionPausedTray => 'Gepauzeerd via het systeemvak tot je het hervat.';

  @override
  String get protectionOff => 'Uit. Nieuwe bestanden worden alleen gecontroleerd als je een scan uitvoert.';

  @override
  String get protectionError => 'Gestopt door een fout.';

  @override
  String get protectionResume => 'Hervatten';

  @override
  String get protectionWatchedFolders => 'Bewaakte mappen';

  @override
  String protectionStopWatching(String folder) {
    return '$folder niet meer bewaken';
  }

  @override
  String get protectionNoFolders =>
      'Er worden geen mappen bewaakt. Voeg Downloads toe, of een andere map waar nieuwe bestanden binnenkomen.';

  @override
  String get protectionPickFolder => 'Deze map bewaken';

  @override
  String get protectionAddFolder => 'Map toevoegen…';

  @override
  String get protectionWhenFound => 'Als er een bedreiging wordt gevonden';

  @override
  String get protectionNotify => 'Laat het me weten';

  @override
  String get protectionNotifySubtitle => 'Toon een melding en laat mij beslissen wat er moet gebeuren.';

  @override
  String get protectionAutoQuarantine => 'Automatisch in quarantaine plaatsen';

  @override
  String get protectionAutoQuarantineSubtitle =>
      'Verplaats het bestand meteen naar quarantaine. Je kunt het later terugzetten.';

  @override
  String get protectionRansomware => 'Ransomware';

  @override
  String get protectionRansomwareGuard => 'Waarschuwen bij ransomware-achtige activiteit';

  @override
  String get protectionRansomwareGuardSubtitle =>
      'Waarschuw me meteen als veel bestanden in de bewaakte mappen plotseling worden herschreven met inhoud die versleuteld lijkt, of als er een losgeldbrief verschijnt. Bestanden blijven staan waar ze staan.';

  @override
  String get protectionRecent => 'Recente detecties';

  @override
  String get protectionNothingFound => 'Tot nu toe niets gevonden.';
}
