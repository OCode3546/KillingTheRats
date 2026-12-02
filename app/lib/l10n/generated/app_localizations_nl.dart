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

  @override
  String get scanTitle => 'Scannen';

  @override
  String get scanSubtitle => 'Kies wat je wilt controleren op malware';

  @override
  String get scanBlockedSignatures =>
      'De virusdefinities ontbreken, dus scans kunnen nog niet draaien. Kijk op het Overzicht hoe je dit oplost.';

  @override
  String scanBlockedEngine(String reason) {
    return 'De scanner kon niet worden gestart: $reason';
  }

  @override
  String get unknownError => 'onbekende fout';

  @override
  String get scanOpenDashboard => 'Overzicht openen';

  @override
  String get scanRunning => 'Er loopt een scan.';

  @override
  String get scanViewProgress => 'Voortgang bekijken';

  @override
  String get scanQuickTitle => 'Snelle scan';

  @override
  String get scanQuickDescription =>
      'Controleert de plekken waar malware meestal binnenkomt of zich verstopt: downloads, bureaublad, documenten en programma’s die automatisch starten. Duurt een paar minuten.';

  @override
  String get scanQuickStart => 'Snelle scan starten';

  @override
  String get scanFullTitle => 'Volledige scan';

  @override
  String get scanFullDescription =>
      'Controleert elk bestand op je computer, ook in archieven. Kan een uur of langer duren; je kunt ondertussen gewoon doorwerken.';

  @override
  String get scanFullStart => 'Volledige scan starten';

  @override
  String scanRemovePath(String path) {
    return '$path verwijderen';
  }

  @override
  String get scanPickFolderConfirm => 'Deze map scannen';

  @override
  String get scanPickFilesConfirm => 'Scannen';

  @override
  String get scanCustomTitle => 'Aangepaste scan';

  @override
  String get scanCustomDescription => 'Kies mappen of bestanden, of sleep ze op deze kaart.';

  @override
  String get scanDropToAdd => 'Loslaten om toe te voegen';

  @override
  String get scanDropHere => 'Sleep bestanden of mappen hierheen';

  @override
  String get scanChooseFolder => 'Map kiezen…';

  @override
  String get scanChooseFiles => 'Bestanden kiezen…';

  @override
  String get scanCustomStart => 'Aangepaste scan starten';

  @override
  String get scanTypeQuick => 'Snelle scan';

  @override
  String get scanTypeFull => 'Volledige scan';

  @override
  String get scanTypeCustom => 'Aangepaste scan';

  @override
  String get scanTypeScheduled => 'Geplande scan';

  @override
  String get scanTypeRealtime => 'Realtimebeveiliging';

  @override
  String get sourceYara => 'YARA-regel';

  @override
  String get sourceHashList => 'Hashlijst';

  @override
  String get sourceHeuristic => 'Heuristiek';

  @override
  String get sourceBehavior => 'Gedrag';

  @override
  String get startupKindLoginItem => 'Inlogonderdeel';

  @override
  String get startupKindRunKey => 'Run-sleutel';

  @override
  String get startupKindRunOnceKey => 'RunOnce-sleutel';

  @override
  String get startupKindStartupFolder => 'Opstartmap';

  @override
  String get startupKindScheduledTask => 'Geplande taak';

  @override
  String get startupKindUnknown => 'Opstartonderdeel';

  @override
  String get progressNoScan => 'Er loopt geen scan';

  @override
  String get progressNoScanMessage => 'Start een snelle, volledige of aangepaste scan op de pagina Scannen.';

  @override
  String get progressChooseScan => 'Kies een scan';

  @override
  String progressTitle(String type) {
    return '$type bezig';
  }

  @override
  String get progressStopping => 'Stopt na het huidige bestand…';

  @override
  String get progressKeepWorking => 'Je kunt je computer gewoon blijven gebruiken.';

  @override
  String get progressScanning => 'Bezig met scannen';

  @override
  String get progressPreparing => 'Voorbereiden…';

  @override
  String get metricFilesScanned => 'Bestanden gescand';

  @override
  String get metricDataScanned => 'Gegevens gescand';

  @override
  String get metricThreatsFound => 'Bedreigingen gevonden';

  @override
  String get metricElapsed => 'Verstreken';

  @override
  String get progressResumeAnyway => 'Toch hervatten';

  @override
  String progressCached(String count) {
    return '$count ongewijzigde bestanden zijn volgens de scancache schoon.';
  }

  @override
  String progressThreatsSoFar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tot nu toe $count bedreigingen gevonden. Je kunt er iets mee doen als de scan klaar is.',
      one: 'Tot nu toe 1 bedreiging gevonden. Je kunt er iets mee doen als de scan klaar is.',
    );
    return '$_temp0';
  }

  @override
  String get progressCancelling => 'Bezig met stoppen…';

  @override
  String get progressCancel => 'Scan stoppen';

  @override
  String get pauseBattery => 'Gepauzeerd zolang de computer op de accu draait.';

  @override
  String get pauseLowBattery => 'Gepauzeerd: de accu is bijna leeg.';

  @override
  String get pauseQuietMode => 'Gepauzeerd zolang er een app op volledig scherm draait.';

  @override
  String deleteFilesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bestanden verwijderen?',
      one: 'Dit bestand verwijderen?',
    );
    return '$_temp0';
  }

  @override
  String deleteOneBody(String name) {
    return '“$name” wordt definitief verwijderd. Dit kan niet ongedaan worden gemaakt.\n\nQuarantaine is veiliger als je het niet zeker weet.';
  }

  @override
  String get deleteManyBody =>
      'Deze bestanden worden definitief verwijderd. Dit kan niet ongedaan worden gemaakt.\n\nQuarantaine is veiliger als je het niet zeker weet.';

  @override
  String get cancel => 'Annuleren';

  @override
  String get delete => 'Verwijderen';

  @override
  String get resultsTitle => 'Resultaten';

  @override
  String get resultsStillRunning => 'De scan loopt nog';

  @override
  String get resultsNone => 'Nog geen resultaten';

  @override
  String get resultsStillRunningMessage => 'De resultaten verschijnen hier als de scan klaar is.';

  @override
  String get resultsNoneMessage => 'Voer een scan uit om hier resultaten te zien.';

  @override
  String get resultsFailed => 'Scan mislukt';

  @override
  String get resultsCancelled => 'Scan gestopt';

  @override
  String get resultsNoThreats => 'Geen bedreigingen gevonden';

  @override
  String resultsFound(String summary) {
    return '$summary gevonden';
  }

  @override
  String filesCount(String count) {
    return '$count bestanden';
  }

  @override
  String get resultsNewScan => 'Nieuwe scan';

  @override
  String get resultsFailedMessage => 'De scan kon niet worden afgerond.';

  @override
  String get resultsCancelledMessage =>
      'De scan is gestopt voordat hij klaar was, dus sommige bestanden zijn niet gecontroleerd.';

  @override
  String get resultsClean => 'Je bestanden zien er schoon uit';

  @override
  String resultsCleanMessage(String count) {
    return 'Er is geen bekende malware gevonden in $count bestanden.';
  }

  @override
  String get done => 'Klaar';

  @override
  String threatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count bedreigingen', one: '1 bedreiging');
    return '$_temp0';
  }

  @override
  String suspiciousFilesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count verdachte bestanden',
      one: '1 verdacht bestand',
    );
    return '$_temp0';
  }

  @override
  String problemsTitle(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted bestanden konden niet worden gelezen',
      one: '1 bestand kon niet worden gelezen',
    );
    return '$_temp0';
  }

  @override
  String get problemsFullDiskAccess =>
      'macOS heeft de toegang tot sommige mappen geblokkeerd. Geef KillingTheRats ‘Volledige schijftoegang’ om ze te scannen.';

  @override
  String get problemsProtected => 'Sommige bestanden zijn beveiligd of in gebruik door een ander programma.';

  @override
  String get problemsSkipped => 'Deze bestanden zijn overgeslagen.';

  @override
  String get openSettings => 'Instellingen openen';

  @override
  String andMore(String count) {
    return '…en nog $count';
  }

  @override
  String get selectAllThreats => 'Alle bedreigingen selecteren';

  @override
  String selectedCount(int count) {
    return '$count geselecteerd';
  }

  @override
  String get selectAll => 'Alles selecteren';

  @override
  String get quarantineAction => 'Quarantaine';

  @override
  String get ignore => 'Negeren';

  @override
  String selectFile(String name) {
    return '$name selecteren';
  }

  @override
  String suspiciousExplanation(String source) {
    return 'Verdacht ($source): geen bekende malware, maar het bekijken waard. Negeer het als je dit bestand vertrouwt.';
  }

  @override
  String foundBy(String source) {
    return 'Gevonden door $source';
  }

  @override
  String actionFailed(String error) {
    return 'De actie kon niet worden uitgevoerd: $error';
  }

  @override
  String get details => 'Details';

  @override
  String get statusWaiting => 'Wacht op jouw beslissing';

  @override
  String get quarantineRecommended => 'Naar quarantaine verplaatsen (aanbevolen)';

  @override
  String get moreActions => 'Meer acties';

  @override
  String get checkVirusTotal => 'Controleren op VirusTotal';

  @override
  String get deletePermanently => 'Definitief verwijderen';

  @override
  String get suspicious => 'Verdacht';

  @override
  String get statusPending => 'In afwachting';

  @override
  String get statusQuarantined => 'In quarantaine';

  @override
  String get statusDeleted => 'Verwijderd';

  @override
  String get statusIgnored => 'Genegeerd';

  @override
  String historyExported(String file) {
    return 'Geschiedenis geëxporteerd naar $file.';
  }

  @override
  String historyExportFailed(String error) {
    return 'Exporteren is mislukt: $error';
  }

  @override
  String get historyTitle => 'Geschiedenis';

  @override
  String get historySubtitle => 'Elke scan, ook geplande scans en sessies van de realtimebeveiliging';

  @override
  String get historyExport => 'Exporteren…';

  @override
  String get historyExportCsv => 'Spreadsheet (CSV)';

  @override
  String get historyExportPdf => 'Rapport (PDF)';

  @override
  String get historyReadError => 'De geschiedenis kon niet worden gelezen';

  @override
  String get historyEmpty => 'Nog geen scans';

  @override
  String get historyEmptyMessage => 'Scans die je uitvoert, komen hier te staan.';

  @override
  String get runAScan => 'Een scan uitvoeren';

  @override
  String get recordRunning => 'bezig';

  @override
  String get recordDone => 'voltooid';

  @override
  String get recordCancelled => 'gestopt';

  @override
  String get recordFailed => 'mislukt';

  @override
  String get quarantineRestoreHere => 'Hier terugzetten';

  @override
  String quarantineRestored(String name) {
    return '$name is teruggezet.';
  }

  @override
  String get quarantineChooseWhere => 'Kies waar je het wilt terugzetten';

  @override
  String quarantineFileExists(String path) {
    return 'Er staat al een bestand op\n$path\n\nKies een andere naam of map voor het teruggezette bestand.';
  }

  @override
  String quarantineFolderGone(String folder) {
    return 'De oorspronkelijke map bestaat niet meer:\n$folder\n\nKies een map voor het teruggezette bestand.';
  }

  @override
  String get choose => 'Kiezen…';

  @override
  String quarantineRestoredTo(String name, String path) {
    return '$name is teruggezet naar $path.';
  }

  @override
  String get quarantineDeleteTitle => 'Definitief verwijderen?';

  @override
  String quarantineDeleteBody(String name, String threat) {
    return '“$name” ($threat) wordt uit quarantaine gehaald en definitief verwijderd. Dit kan niet ongedaan worden gemaakt.';
  }

  @override
  String get quarantineTitle => 'Quarantaine';

  @override
  String get quarantineSubtitle =>
      'Bestanden hier zijn gecodeerd en weggesloten, zodat ze niet kunnen worden uitgevoerd. Zet ze terug als ze veilig zijn.';

  @override
  String get quarantineReadError => 'De quarantainelijst kon niet worden gelezen';

  @override
  String get quarantineEmpty => 'De quarantaine is leeg';

  @override
  String get quarantineEmptyMessage =>
      'Als een scan een bedreiging vindt, kies dan Quarantaine om die hier weg te sluiten.';

  @override
  String quarantinedAgo(String when) {
    return '$when in quarantaine geplaatst';
  }

  @override
  String quarantineFrom(String folder) {
    return 'Uit $folder';
  }

  @override
  String get restore => 'Terugzetten';

  @override
  String get historyScanNotFound => 'Scan niet gevonden';

  @override
  String get historyScanNotFoundMessage => 'Deze scan staat niet meer in de geschiedenis.';

  @override
  String get metricUnreadable => 'Onleesbaar';

  @override
  String get metricDuration => 'Duur';

  @override
  String get historyScanned => 'Gescand';

  @override
  String get historyNoThreats => 'Geen bedreigingen';

  @override
  String get historyNoThreatsMessage => 'Deze scan heeft niets gevonden.';

  @override
  String get actionNone => 'Geen actie';

  @override
  String get actionRestored => 'Teruggezet';

  @override
  String dashUpdateFailed(String error) {
    return 'Bijwerken van de virusdefinities is mislukt: $error';
  }

  @override
  String get retry => 'Opnieuw proberen';

  @override
  String dashVersion(String version) {
    return 'Versie $version';
  }

  @override
  String dashSignatureCount(String count) {
    return '$count definities';
  }

  @override
  String get dashCheckingUpdates => 'Zoeken naar updates…';

  @override
  String dashUpdated(String when) {
    return 'Bijgewerkt: $when';
  }

  @override
  String get dashDateUnknown => 'Datum onbekend';

  @override
  String dashChecked(String when) {
    return 'gecontroleerd: $when';
  }

  @override
  String get dashNoScanYet => 'Voer een snelle scan uit om de gebruikelijke schuilplaatsen te controleren.';

  @override
  String get dashNoThreats => 'geen bedreigingen';

  @override
  String get statusLoadingTitle => 'De scanner wordt gestart…';

  @override
  String get statusLoadingBody => 'De virusdefinities worden geladen. Dit duurt een paar seconden.';

  @override
  String get statusProtectedTitle => 'Je bent beschermd';

  @override
  String get statusProtectedBody => 'De virusdefinities zijn bijgewerkt en er wachten geen bedreigingen op je.';

  @override
  String get statusOutOfDateTitle => 'Virusdefinities verouderd';

  @override
  String get statusOutOfDateBody =>
      'Je virusdefinities zijn meer dan een week oud, dus nieuwe bedreigingen kunnen worden gemist.';

  @override
  String get statusThreatsTitle => 'Bedreigingen vragen je aandacht';

  @override
  String statusThreatsBodyLastScan(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Over $count bedreigingen uit je laatste scan moet je nog een beslissing nemen.',
      one: 'Over 1 bedreiging uit je laatste scan moet je nog een beslissing nemen.',
    );
    return '$_temp0';
  }

  @override
  String statusThreatsBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Over $count gevonden bedreigingen moet je nog een beslissing nemen.',
      one: 'Over 1 gevonden bedreiging moet je nog een beslissing nemen.',
    );
    return '$_temp0';
  }

  @override
  String get statusMissingTitle => 'Virusdefinities ontbreken';

  @override
  String get statusMissingBody => 'KillingTheRats kan pas scannen als de virusdefinities zijn gedownload.';

  @override
  String get statusEngineErrorTitle => 'Scanner niet beschikbaar';

  @override
  String get statusEngineErrorBody => 'De scanner kon niet worden gestart.';

  @override
  String get reviewThreats => 'Bedreigingen bekijken';

  @override
  String get tryAgain => 'Opnieuw proberen';

  @override
  String get viewRunningScan => 'Lopende scan bekijken';

  @override
  String get quickScanButton => 'Snelle scan';

  @override
  String get downloading => 'Bezig met downloaden…';

  @override
  String get downloadNow => 'Nu downloaden';

  @override
  String get signaturesHelpTitle => 'Virusdefinities downloaden';

  @override
  String get signaturesHelpDownloading =>
      'De ClamAV-database met virusdefinities wordt gedownload (ongeveer 250 MB). Dit kan een paar minuten duren.';

  @override
  String get signaturesHelpBody =>
      'KillingTheRats downloadt de database met virusdefinities van ClamAV (ongeveer 250 MB) en houdt die zelf bij. Klik op ‘Nu downloaden’ om te beginnen.';

  @override
  String signaturesHelpFailed(String error) {
    return 'De laatste poging is mislukt: $error';
  }

  @override
  String get signaturesHelpManual =>
      'Je kunt ze ook zelf downloaden in een terminal en daarna op ‘Opnieuw proberen’ klikken:';

  @override
  String get copyCommand => 'Opdracht kopiëren';

  @override
  String get commandCopied => 'Opdracht gekopieerd';

  @override
  String get protCardOn => 'Realtimebeveiliging staat aan';

  @override
  String watchingFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mappen bewaakt',
      one: '1 map bewaakt',
    );
    return '$_temp0';
  }

  @override
  String newFilesChecked(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted nieuwe bestanden gecontroleerd',
      one: '1 nieuw bestand gecontroleerd',
    );
    return '$_temp0';
  }

  @override
  String get protCardPaused => 'Realtimebeveiliging is gepauzeerd';

  @override
  String get protCardPausedBody => 'Nieuwe bestanden worden pas weer gecontroleerd als je hervat.';

  @override
  String get protCardOff => 'Realtimebeveiliging staat uit';

  @override
  String get protCardOffBody => 'Zet hem aan om nieuwe downloads automatisch te controleren.';

  @override
  String get protCardStopped => 'Realtimebeveiliging is gestopt';

  @override
  String get somethingWentWrong => 'Er is iets misgegaan.';

  @override
  String get protCardStarting => 'Realtimebeveiliging wordt gestart';

  @override
  String get protCardWaiting => 'Wachten op de scanner.';

  @override
  String get manage => 'Beheren';

  @override
  String get recentRealtimeDetections => 'Recente realtime-detecties';

  @override
  String get needsAttention => 'Vraagt aandacht';

  @override
  String possibleRansomwareIn(String folder) {
    return 'Mogelijke ransomware-activiteit in $folder';
  }

  @override
  String get startupTitle => 'Opstartonderdelen';

  @override
  String get startupUnsupported => 'Niet beschikbaar op dit systeem';

  @override
  String get startupUnsupportedMessage => 'Opstartonderdelen kunnen worden gecontroleerd op macOS en Windows.';

  @override
  String startupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count onderdelen starten mee met je computer',
      one: '1 onderdeel start mee met je computer',
    );
    return '$_temp0';
  }

  @override
  String startupSuspiciousCount(int count) {
    return '$count verdacht';
  }

  @override
  String get startupSubtitle => 'Wat er met je computer meestart, en of het ondertekend is';

  @override
  String get startupLoginChecked => 'Inlogonderdelen gecontroleerd';

  @override
  String get startupCheckLogin => 'Inlogonderdelen controleren';

  @override
  String get refresh => 'Vernieuwen';

  @override
  String startupListError(String error) {
    return 'De opstartonderdelen konden niet worden opgehaald: $error';
  }

  @override
  String startupSuspiciousBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count onderdelen zien er ongewoon uit. Verdacht betekent niet dat het malware is: kijk of je ze herkent, scan het programma of zet ze uit.',
      one: '1 onderdeel ziet er ongewoon uit. Verdacht betekent niet dat het malware is: kijk of je het herkent, scan het programma of zet het uit.',
    );
    return '$_temp0';
  }

  @override
  String startupShowSystem(String vendor, int count) {
    return 'Onderdelen van $vendor tonen ($count)';
  }

  @override
  String get startupNothing => 'Niets te tonen';

  @override
  String get startupNothingMessage => 'Er starten geen programma’s van derden mee met je computer.';

  @override
  String get scanAlreadyRunning => 'Er loopt al een scan.';

  @override
  String get startupAllUsers => 'Alle gebruikers';

  @override
  String get off => 'Uit';

  @override
  String startupActionsFor(String name) {
    return 'Acties voor $name';
  }

  @override
  String get startupScanProgram => 'Programma scannen';

  @override
  String get startupTurnOff => 'Uitzetten';

  @override
  String get startupTurnOffAdmin => 'Uitzetten (beheerder nodig)';

  @override
  String get startupTurnOn => 'Weer aanzetten';

  @override
  String get startupCopyLocation => 'Locatie kopiëren';

  @override
  String get sigProgramUnknown => 'Programma onbekend';

  @override
  String get sigProgramMissing => 'Programma niet gevonden';

  @override
  String sigSignedBy(String signer) {
    return 'Ondertekend door $signer';
  }

  @override
  String get sigKnownDeveloper => 'een bekende ontwikkelaar';

  @override
  String get sigInvalid => 'Handtekening klopt niet';

  @override
  String get sigAdhoc => 'Ad-hoc ondertekend (geen ontwikkelaarsidentiteit)';

  @override
  String get sigUnsigned => 'Niet ondertekend';

  @override
  String get sigUnknown => 'Handtekening niet gecontroleerd';

  @override
  String get flagUnsigned => 'Het programma heeft geen codehandtekening.';

  @override
  String get flagAdhoc => 'Het programma is ad-hoc ondertekend: niemand staat ervoor in.';

  @override
  String get flagBadSignature => 'De handtekening van het programma klopt niet. Het is mogelijk aangepast.';

  @override
  String get flagUserFolder => 'Het draait vanuit een map waarin elk programma dat je start kan schrijven.';

  @override
  String get flagTempFolder => 'Het draait vanuit een tijdelijke map.';

  @override
  String get flagHidden => 'Het draait vanuit een verborgen bestand of map.';

  @override
  String get flagMissing => 'Het programma waarnaar het verwijst, bestaat niet meer.';

  @override
  String get flagInterpreter => 'Het start een shell, scripthost of systeemtool die andere code uitvoert.';

  @override
  String get flagEncoded => 'De opdrachtregel is gecodeerd of versluierd.';

  @override
  String get platWin => 'Windows-programma’s';

  @override
  String get platUnix => 'Linux- en Unix-programma’s';

  @override
  String get platMac => 'macOS-programma’s';

  @override
  String get platAndroid => 'Android-apps';

  @override
  String get platIos => 'iOS-apps';

  @override
  String get platDoc => 'Office-documenten';

  @override
  String get platXls => 'Excel-werkbladen';

  @override
  String get platPpt => 'PowerPoint-bestanden';

  @override
  String get platPdf => 'pdf-bestanden';

  @override
  String get platHtml => 'webpagina’s';

  @override
  String get platJs => 'JavaScript-bestanden';

  @override
  String get platPhp => 'PHP-scripts';

  @override
  String get platPy => 'Python-scripts';

  @override
  String get platJava => 'Java-programma’s';

  @override
  String get platEmail => 'e-mails';

  @override
  String get platSwf => 'Flash-bestanden';

  @override
  String get platImg => 'afbeeldingen';

  @override
  String get platTxt => 'tekstbestanden';

  @override
  String get platArchive => 'archieven';

  @override
  String get platMultiOs => 'meerdere besturingssystemen';

  @override
  String get platAsp => 'ASP-webpagina’s';

  @override
  String get platRtf => 'RTF-documenten';

  @override
  String get catTrojan => 'Trojan';

  @override
  String get catTrojanWhat => 'zich voordoet als iets nuttigs maar op de achtergrond schade aanricht';

  @override
  String get catDownloader => 'Downloader';

  @override
  String get catDownloaderWhat => 'meer malware ophaalt en installeert';

  @override
  String get catDropper => 'Dropper';

  @override
  String get catDropperWhat => 'andere malware meedraagt en die op de computer uitpakt';

  @override
  String get catExploit => 'Exploit';

  @override
  String get catExploitWhat => 'misbruik maakt van een beveiligingslek in andere software';

  @override
  String get catRansomware => 'Ransomware';

  @override
  String get catRansomwareWhat => 'je bestanden versleutelt en geld vraagt om ze weer vrij te geven';

  @override
  String get catPhishing => 'Phishing';

  @override
  String get catPhishingWhat => 'je probeert te verleiden om wachtwoorden of betaalgegevens in te voeren';

  @override
  String get catAdware => 'Adware';

  @override
  String get catAdwareWhat => 'ongewenste advertenties toont';

  @override
  String get catCoinminer => 'Cryptominer';

  @override
  String get catCoinminerWhat => 'je computer gebruikt om cryptovaluta te minen';

  @override
  String get catSpyware => 'Spyware';

  @override
  String get catSpywareWhat => 'stiekem informatie over je verzamelt';

  @override
  String get catKeylogger => 'Keylogger';

  @override
  String get catKeyloggerWhat => 'vastlegt wat je typt';

  @override
  String get catWorm => 'Worm';

  @override
  String get catWormWhat => 'zichzelf naar andere computers verspreidt';

  @override
  String get catVirus => 'Virus';

  @override
  String get catVirusWhat => 'andere bestanden besmet';

  @override
  String get catBackdoor => 'Achterdeur';

  @override
  String get catBackdoorWhat => 'iemand anders op afstand controle over de computer geeft';

  @override
  String get catRat => 'Programma voor toegang op afstand';

  @override
  String get catRatWhat => 'iemand anders op afstand controle over de computer geeft';

  @override
  String get catMalware => 'Malware';

  @override
  String get catMalwareWhat => 'bekend staat als schadelijk';

  @override
  String get catPacked => 'Ingepakt programma';

  @override
  String get catPackedWhat => 'is gecomprimeerd of vermomd op een manier die malware vaak gebruikt';

  @override
  String get catTool => 'Hackingtool';

  @override
  String get catToolWhat => 'een hulpmiddel is dat aanvallers vaak gebruiken';

  @override
  String get catJoke => 'Grapprogramma';

  @override
  String get catJokeWhat => 'een grapprogramma is, meestal onschuldig';

  @override
  String get catInfostealer => 'Infostealer';

  @override
  String get catInfostealerWhat => 'opgeslagen wachtwoorden, cookies en wallets steelt';

  @override
  String get catTest => 'Testbestand';

  @override
  String get catTestWhat => 'een onschuldig bestand is om te controleren of antivirus werkt';

  @override
  String get catRansomwareBehavior => 'Ransomware-gedrag';

  @override
  String infoYara(String rule) {
    return 'Komt overeen met de YARA-regel ‘$rule’. Regels beschrijven patronen die in malware voorkomen; een overeenkomst is een sterke aanwijzing, geen bewijs.';
  }

  @override
  String infoHashList(String list) {
    return 'De SHA-256 van het bestand staat op de lijst ‘$list’ met bekende malware. Een hash-overeenkomst is exact.';
  }

  @override
  String get infoRansomware =>
      'Veel bestanden in deze map zijn binnen enkele seconden herschreven en hun nieuwe inhoud lijkt versleuteld. Zo gedraagt ransomware zich. Zelf een reeks bestanden versleutelen, comprimeren of omzetten kan er net zo uitzien, dus kijk of je dat net zelf hebt gedaan. Er zijn geen bestanden verplaatst of verwijderd.';

  @override
  String get infoRansomwareWithNote =>
      'Veel bestanden in deze map zijn binnen enkele seconden herschreven, hun nieuwe inhoud lijkt versleuteld en er verscheen een losgeldbrief naast. Zo gedraagt ransomware zich. Zelf een reeks bestanden versleutelen, comprimeren of omzetten kan er net zo uitzien, dus kijk of je dat net zelf hebt gedaan. Er zijn geen bestanden verplaatst of verwijderd.';

  @override
  String get infoHeuristic =>
      'De eigen controles van ClamAV vonden iets ongewoons. Dit is geen bekende malwaredefinitie, dus kijk waar het bestand vandaan komt voordat je beslist.';

  @override
  String infoHeuristicWhat(String what) {
    return 'De eigen controles van ClamAV vonden iets ongewoons ($what). Dit is geen bekende malwaredefinitie, dus kijk waar het bestand vandaan komt voordat je beslist.';
  }

  @override
  String get infoTest =>
      'Dit is een testbestand (zoals EICAR). Het is onschuldig en controleert alleen of het scannen werkt.';

  @override
  String infoCategory(String category, String what) {
    return 'Een $category: iets dat $what.';
  }

  @override
  String infoCategoryFor(String category, String platform, String what) {
    return 'Een $category voor $platform: iets dat $what.';
  }

  @override
  String infoPlatform(String platform) {
    return 'Bekende malware die het voorzien heeft op $platform.';
  }

  @override
  String get infoPua =>
      'Gemarkeerd als mogelijk ongewenste software: vaak legitieme software die zich gedraagt op een manier die veel mensen niet willen.';

  @override
  String get infoUnofficial => 'Gevonden met definities van derden, niet met de eigen database van ClamAV.';

  @override
  String get infoKnown => 'Bekende malware volgens de database met virusdefinities.';

  @override
  String get threatTitle => 'Details van de bedreiging';

  @override
  String get threatNothingSelected => 'Niets geselecteerd';

  @override
  String get threatNothingSelectedMessage => 'Open een vondst uit de scanresultaten of de geschiedenis.';

  @override
  String get threatGoToHistory => 'Naar Geschiedenis';

  @override
  String get threatSuspiciousSubtitle => 'Verdacht bestand · jouw oordeel is nodig';

  @override
  String get threatKnown => 'Bekende bedreiging';

  @override
  String get back => 'Terug';

  @override
  String get threatWhatThisMeans => 'Wat dit betekent';

  @override
  String threatFamily(String family) {
    return 'Familie: $family';
  }

  @override
  String get threatPua => 'Mogelijk ongewenst';

  @override
  String get threatFile => 'Bestand';

  @override
  String get threatName => 'Naam';

  @override
  String get threatFolder => 'Map';

  @override
  String get threatOnDisk => 'Op schijf';

  @override
  String get yes => 'Ja';

  @override
  String get threatNotOnDisk => 'Nee (verplaatst, in quarantaine of verwijderd)';

  @override
  String get calculating => 'Bezig met berekenen…';

  @override
  String get unknown => 'Onbekend';

  @override
  String get status => 'Status';

  @override
  String get detected => 'Gedetecteerd';

  @override
  String get threatSearchOnline => 'Online zoeken';

  @override
  String get threatLookupVt => 'Hash opzoeken op VirusTotal';

  @override
  String get threatCopyHash => 'Hash kopiëren';

  @override
  String get showInFinder => 'Toon in Finder';

  @override
  String get showInFolder => 'Toon in map';

  @override
  String get ransomStep1 =>
      'Heb je deze bestanden niet net zelf versleuteld, gecomprimeerd of omgezet? Kom dan nu in actie.';

  @override
  String get ransomStep2 =>
      'Verbreek de internetverbinding (wifi uit, kabel eruit) en koppel back-upschijven los zodat ze veilig blijven.';

  @override
  String get ransomStep3 => 'Sla je werk op en sluit apps af die je niet herkent; start daarna de computer opnieuw op.';

  @override
  String get ransomStep4 =>
      'Voer een volledige scan uit. Zet beschadigde bestanden terug vanaf een back-up van vóór de waarschuwing, niet vanaf gesynchroniseerde kopieën.';

  @override
  String get ransomTitle => 'Mogelijke ransomware-activiteit';

  @override
  String get ransomSubtitle => 'Verdachte activiteit · jouw oordeel is nodig';

  @override
  String get ransomWhatToDo => 'Wat je nu moet doen';

  @override
  String get detection => 'Detectie';

  @override
  String get openInFinder => 'Openen in Finder';

  @override
  String get openFolder => 'Map openen';

  @override
  String get vtNotConfigured => 'Zet VirusTotal-controles aan en vul je API-sleutel in bij Instellingen → Detectie.';

  @override
  String vtFailed(String error) {
    return 'Dit bestand kon niet worden gecontroleerd: $error';
  }

  @override
  String get vtHashing => 'De SHA-256 van het bestand wordt berekend…';

  @override
  String get vtAsking => 'VirusTotal raadplegen…';

  @override
  String get vtPrivacy => 'Alleen deze hash is naar VirusTotal gestuurd, nooit het bestand.';

  @override
  String get vtCopyLink => 'VirusTotal-link kopiëren';

  @override
  String get close => 'Sluiten';

  @override
  String get vtNeverSeen => 'VirusTotal heeft dit bestand nog nooit gezien.';

  @override
  String vtClean(int engines) {
    return 'Geen enkele scanner op VirusTotal markeert dit bestand ($engines hebben het gecontroleerd).';
  }

  @override
  String vtFlagged(int count, int engines) {
    return '$count van de $engines scanners markeren dit bestand.';
  }

  @override
  String vtFlaggedAs(int count, int engines, String label) {
    return '$count van de $engines scanners markeren dit bestand als $label.';
  }

  @override
  String vtUnreachable(String error) {
    return 'VirusTotal is niet bereikbaar: $error';
  }

  @override
  String get vtKeyRejected => 'VirusTotal heeft de API-sleutel geweigerd. Controleer hem bij Instellingen.';

  @override
  String get vtQuota => 'Het VirusTotal-quotum is bereikt. Probeer het over een minuut (of morgen) opnieuw.';

  @override
  String vtHttp(int status) {
    return 'VirusTotal antwoordde met HTTP $status.';
  }

  @override
  String get vtUnreadable => 'VirusTotal stuurde een antwoord dat KillingTheRats niet kon lezen.';

  @override
  String onbStep(int step, int total) {
    return 'Stap $step van $total';
  }

  @override
  String get onbWelcome => 'Welkom bij KillingTheRats';

  @override
  String get onbPointScan => 'Scan bestanden, mappen of je hele computer op bekende malware met de ClamAV-scanner.';

  @override
  String get onbPointWatch => 'Bewaak je Downloads en bureaublad en controleer nieuwe bestanden zodra ze binnenkomen.';

  @override
  String get onbPointQuarantine =>
      'Sluit bedreigingen op in quarantaine, waar ze niet kunnen worden uitgevoerd. Je kunt ze altijd terugzetten.';

  @override
  String onbPointAlongside(String builtin) {
    return 'Werkt naast $builtin; laat dat gewoon aanstaan.';
  }

  @override
  String get onbContinue => 'Doorgaan';

  @override
  String onbSignaturesReady(String version) {
    return 'De virusdefinities zijn klaar (versie $version).';
  }

  @override
  String get onbContactingMirror => 'Verbinding maken met de ClamAV-server…';

  @override
  String get onbLoadingSignatures => 'De definities worden geladen…';

  @override
  String get onbDownloadFailed => 'De virusdefinities konden niet worden gedownload.';

  @override
  String get onbDownloadingTitle => 'Virusdefinities downloaden…';

  @override
  String get onbDownloadingBody =>
      'KillingTheRats heeft de database met virusdefinities van ClamAV nodig (ongeveer 250 MB) om malware te herkennen. Die wordt één keer gedownload en daarna op de achtergrond bijgewerkt.';

  @override
  String get onbSkipForNow => 'Nu overslaan';

  @override
  String get onbFdaTitle => 'Volledige schijftoegang toestaan';

  @override
  String get onbFdaBody =>
      'macOS beschermt mappen zoals Mail, Berichten, Safari en gegevens van andere apps. Om die te scannen, heeft KillingTheRats ‘Volledige schijftoegang’ nodig:';

  @override
  String get onbFdaStep1 => 'Klik op ‘Systeeminstellingen openen’.';

  @override
  String get onbFdaStep2 => 'Zet KillingTheRats aan in de lijst (voeg het toe met + als het er niet tussen staat).';

  @override
  String get onbFdaStep3 => 'Kom hier terug en klik op Doorgaan.';

  @override
  String get onbFdaSkip => 'Je kunt dit overslaan; scans melden dan welke mappen ze niet konden lezen.';

  @override
  String get onbOpenSystemSettings => 'Systeeminstellingen openen';

  @override
  String get onbFoldersTitle => 'Bewaak je mappen';

  @override
  String get onbFoldersBody =>
      'Realtimebeveiliging controleert nieuwe en gewijzigde bestanden in deze mappen binnen enkele seconden, ook als dit venster dicht is. De meeste malware komt binnen via Downloads en het bureaublad.';

  @override
  String get onbFirstScanTitle => 'Voer je eerste scan uit';

  @override
  String get onbFirstScanBody =>
      'Een snelle scan controleert Downloads, het bureaublad, Documenten en de plekken die programma’s gebruiken om met je computer mee te starten. Dat duurt meestal een paar minuten en je kunt ondertussen gewoon doorwerken.';

  @override
  String get onbGoToDashboard => 'Naar het overzicht';

  @override
  String get onbRunQuickScan => 'Snelle scan uitvoeren';

  @override
  String get monday => 'maandag';

  @override
  String get tuesday => 'dinsdag';

  @override
  String get wednesday => 'woensdag';

  @override
  String get thursday => 'donderdag';

  @override
  String get friday => 'vrijdag';

  @override
  String get saturday => 'zaterdag';

  @override
  String get sunday => 'zondag';

  @override
  String get settingsTitle => 'Instellingen';

  @override
  String get setGeneral => 'Algemeen';

  @override
  String get setStartAtLogin => 'Starten bij inloggen';

  @override
  String setStartAtLoginBody(String tray) {
    return 'Opent verborgen in de $tray als je inlogt.';
  }

  @override
  String setStartAtLoginBodyDev(String tray) {
    return 'Opent verborgen in de $tray als je inlogt (geldt voor geïnstalleerde versies).';
  }

  @override
  String get setCloseToTray => 'Blijven draaien als het venster dicht is';

  @override
  String setCloseToTrayBody(String tray) {
    return 'Als je het venster sluit, verdwijnt KillingTheRats naar de $tray.';
  }

  @override
  String get setNotifications => 'Meldingen';

  @override
  String get setNotificationsBody => 'Gevonden bedreigingen, afgeronde scans en updates van de virusdefinities.';

  @override
  String get setScheduled => 'Geplande scans';

  @override
  String get setDaily => 'Dagelijks';

  @override
  String get setWeekly => 'Wekelijks';

  @override
  String get setDay => 'Dag';

  @override
  String get setTime => 'Tijd';

  @override
  String get setSkipOnBattery => 'Overslaan als de computer op de accu draait';

  @override
  String get setScanning => 'Scannen';

  @override
  String get setMaxFileSize => 'Maximale bestandsgrootte';

  @override
  String get setMaxFileSizeBody => 'Grotere bestanden worden overgeslagen door scans en de realtimebeveiliging.';

  @override
  String get setDefaultSize => 'Standaard (100 MB)';

  @override
  String get setExclusions => 'Uitzonderingen';

  @override
  String get setNoExclusions => 'Er zijn geen mappen uitgezonderd.';

  @override
  String setExclusionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mappen worden door elke scan overgeslagen.',
      one: '1 map wordt door elke scan overgeslagen.',
    );
    return '$_temp0';
  }

  @override
  String get setExcludeFolder => 'Deze map uitzonderen';

  @override
  String get setPerformance => 'Prestaties';

  @override
  String get setQuietMode => 'Stille modus';

  @override
  String get setQuietModeBody =>
      'Zolang een game of andere app op volledig scherm draait, wachten geplande scans en worden meldingen tegengehouden tot je klaar bent.';

  @override
  String get setPauseOnBattery => 'Scans pauzeren op de accu';

  @override
  String get setPauseOnBatteryBody => 'Lopende scans wachten tot de computer aan de lader hangt.';

  @override
  String get setPauseLowBattery => 'Scans pauzeren als de accu bijna leeg is';

  @override
  String setPauseLowBatteryBody(int percent) {
    return 'Bij $percent % of minder wachten lopende scans op een lader.';
  }

  @override
  String get setSignatureUpdates => 'Updates van virusdefinities';

  @override
  String get setCheckForUpdates => 'Zoeken naar updates';

  @override
  String get setCheckForUpdatesBody => 'ClamAV vraagt om hooguit één keer per uur te controleren.';

  @override
  String get setOnceADay => 'Eén keer per dag';

  @override
  String setEveryHours(int hours) {
    return 'Elke $hours uur';
  }

  @override
  String get setChecking => 'Bezig met controleren…';

  @override
  String get setNeverChecked => 'Nog nooit gecontroleerd';

  @override
  String setLastChecked(String when) {
    return 'Laatst gecontroleerd: $when';
  }

  @override
  String setLastAttemptFailed(String error) {
    return 'Laatste poging mislukt: $error';
  }

  @override
  String get setCheckNow => 'Nu controleren';

  @override
  String get setAppearance => 'Weergave';

  @override
  String get setTheme => 'Thema';

  @override
  String get setLight => 'Licht';

  @override
  String get setDark => 'Donker';

  @override
  String get setAbout => 'Over';

  @override
  String get setAppVersion => 'Appversie';

  @override
  String get setScannerCore => 'Scannerkern';

  @override
  String get loading => 'Laden…';

  @override
  String get notLoaded => 'Niet geladen';

  @override
  String get setDataFolder => 'Gegevensmap';

  @override
  String get menuBar => 'menubalk';

  @override
  String get systemTray => 'systeemvak';

  @override
  String get setNotScheduled => 'Niet gepland';

  @override
  String setEveryDayAt(String time) {
    return 'Elke dag om $time';
  }

  @override
  String setEveryWeekdayAt(String day, String time) {
    return 'Elke $day om $time';
  }

  @override
  String setLastSkipped(String when) {
    return 'laatst overgeslagen (op de accu): $when';
  }

  @override
  String setLastRan(String when) {
    return 'laatst uitgevoerd: $when';
  }

  @override
  String setNext(String when) {
    return 'volgende: $when';
  }

  @override
  String get setDetection => 'Detectie';

  @override
  String get detYaraUnavailable => 'Niet beschikbaar in deze versie (libyara ontbreekt).';

  @override
  String get detYaraOff => 'Uit. Alleen de definities van ClamAV worden gebruikt.';

  @override
  String detYaraActive(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted regels actief (meegeleverd en eigen). Draaien na ClamAV op elk bestand.',
      one: '1 regel actief (meegeleverd en eigen). Draait na ClamAV op elk bestand.',
    );
    return '$_temp0';
  }

  @override
  String get detOff => 'Uit.';

  @override
  String get detHashDownloading => 'De nieuwste hashes van MalwareBazaar worden gedownload…';

  @override
  String detHashCount(String count) {
    return '$count hashes van bekende malware';
  }

  @override
  String get detNeverDownloaded => 'nog nooit gedownload';

  @override
  String detUpdated(String when) {
    return 'bijgewerkt: $when';
  }

  @override
  String get detYaraRules => 'YARA-regels';

  @override
  String get detYourRules => 'Map met je eigen regels';

  @override
  String detRuleFilesSkipped(int count, String error) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regelbestanden overgeslagen: $error',
      one: '1 regelbestand overgeslagen: $error',
    );
    return '$_temp0';
  }

  @override
  String get error => 'fout';

  @override
  String get open => 'Openen';

  @override
  String get detReloadRules => 'Regels opnieuw laden';

  @override
  String get detSelfTestMissed =>
      'Het YARA-testbestand werd niet gedetecteerd. Zijn de meegeleverde regels geïnstalleerd?';

  @override
  String detSelfTestOk(String name) {
    return 'YARA werkt: het testbestand werd gedetecteerd als $name.';
  }

  @override
  String detSelfTestFailed(String error) {
    return 'De YARA-test kon niet worden uitgevoerd: $error';
  }

  @override
  String get detTest => 'Testen';

  @override
  String get detHashList => 'Hashlijst met bekende malware';

  @override
  String detNeedsAuthKey(String url) {
    return 'Hiervoor is een gratis Auth-Key van abuse.ch nodig ($url). Lijsten die je zelf als .txt-bestand toevoegt, worden hoe dan ook gebruikt.';
  }

  @override
  String detLastDownloadFailed(String error) {
    return 'Laatste download mislukt: $error';
  }

  @override
  String get detHashListBody =>
      'Recente malwarehashes, elke 12 uur gecontroleerd. Voeg je eigen lijsten toe als .txt-bestanden.';

  @override
  String detAuthKeyHelp(String url) {
    return 'Voor downloads van MalwareBazaar is een gratis Auth-Key nodig van $url. Die wordt op deze computer bewaard en alleen naar abuse.ch gestuurd.';
  }

  @override
  String get detAddAuthKey => 'Auth-Key toevoegen…';

  @override
  String get detUpdateNow => 'Nu bijwerken';

  @override
  String get detVtLookups => 'Controleren via VirusTotal';

  @override
  String get detVtLookupsBody =>
      'Voegt ‘Controleren op VirusTotal’ toe aan resultaten en opstartonderdelen. Alleen de SHA-256 van het bestand wordt verstuurd, nooit het bestand zelf. Gebruikt je eigen gratis API-sleutel (4 controles per minuut).';

  @override
  String get detVtKey => 'API-sleutel van VirusTotal';

  @override
  String get detVtKeyMissing => 'Niet ingesteld: controles staan uit tot je er een toevoegt.';

  @override
  String get detVtKeyHelp =>
      'Je vindt hem op virustotal.com onder je profiel → API key. Hij wordt alleen op deze computer bewaard.';

  @override
  String get detAddKey => 'Sleutel toevoegen…';

  @override
  String get change => 'Wijzigen…';

  @override
  String get save => 'Opslaan';

  @override
  String get maintTitle => 'Onderhoud';

  @override
  String get maintProcess => 'Scannerproces';

  @override
  String get maintClearCache => 'Scancache wissen';

  @override
  String get maintAppUpdates => 'App-updates';

  @override
  String get maintAppUpdatesBody =>
      'Dagelijks gecontroleerd. Updates zijn ondertekend en worden gecontroleerd voordat ze worden geïnstalleerd.';

  @override
  String get maintUnavailable => 'Niet beschikbaar in deze versie.';

  @override
  String get maintCheckUpdates => 'Zoeken naar updates…';

  @override
  String get maintSettingsFile => 'Instellingenbestand';

  @override
  String get maintSettingsFileBody =>
      'Kopieer je instellingen naar een andere computer. API-sleutels worden niet geëxporteerd.';

  @override
  String get maintImport => 'Importeren…';

  @override
  String get maintDiagnostics => 'Diagnose';

  @override
  String get maintDiagnosticsBody =>
      'Bewaart logboeken en versiegegevens als zip die je bij een foutmelding kunt voegen. Er wordt niets verstuurd; geschiedenis, bestanden in quarantaine en API-sleutels zitten er nooit in.';

  @override
  String get maintSaveDiagnostics => 'Diagnose opslaan…';

  @override
  String get maintUninstall => 'KillingTheRats verwijderen';

  @override
  String get maintUninstallBody =>
      'Stopt de beveiliging, verwijdert de inlogonderdelen en verplaatst de app naar de prullenmand.';

  @override
  String get maintUninstallButton => 'Verwijderen…';

  @override
  String get maintInProcess => 'Draait binnen de app.';

  @override
  String get maintAgentRunning => 'Draait apart (hs-agent)';

  @override
  String maintAgentRunningPid(String pid) {
    return 'Draait apart (hs-agent, proces $pid)';
  }

  @override
  String get maintRestarting => 'Bezig met herstarten…';

  @override
  String maintNotRunning(String reason) {
    return 'Draait niet: $reason';
  }

  @override
  String maintRestarts(int count) {
    return '$count× herstart sinds de app is gestart';
  }

  @override
  String maintCached(String count) {
    return '$count bestanden bekend als schoon';
  }

  @override
  String get maintCacheCleared => 'Scancache gewist. De volgende scan controleert elk bestand opnieuw.';

  @override
  String maintCacheClearFailed(String error) {
    return 'De cache kon niet worden gewist: $error';
  }

  @override
  String get maintExported => 'Instellingen geëxporteerd.';

  @override
  String maintSaveFailed(String error) {
    return 'Opslaan is mislukt: $error';
  }

  @override
  String get maintImported => 'Instellingen geïmporteerd.';

  @override
  String get maintZipArchive => 'Zip-archief';

  @override
  String get maintDiagnosticsSaved => 'Diagnose opgeslagen.';

  @override
  String get maintUninstallTitle => 'KillingTheRats verwijderen?';

  @override
  String get maintUninstallDialogBody => 'De realtimebeveiliging stopt en de app gaat naar de prullenmand.';

  @override
  String get maintKeepData => 'Bestanden in quarantaine en scangeschiedenis bewaren';

  @override
  String get maintKeepDataBody => 'Handig als je de app later opnieuw installeert.';

  @override
  String get maintUninstallConfirm => 'Verwijderen';

  @override
  String trayThreats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bedreigingen vragen aandacht',
      one: '1 bedreiging vraagt aandacht',
    );
    return '$_temp0';
  }

  @override
  String get trayPaused => 'Realtimebeveiliging gepauzeerd';

  @override
  String get trayOff => 'Realtimebeveiliging uit';

  @override
  String get trayScanning => 'bezig met scannen';

  @override
  String notifScanFinished(String type) {
    return '$type voltooid';
  }

  @override
  String notifScanThreats(String type, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$type: $count bedreigingen gevonden',
      one: '$type: 1 bedreiging gevonden',
    );
    return '$_temp0';
  }

  @override
  String notifNoThreatsIn(int count) {
    return 'Geen bedreigingen gevonden in $count bestanden.';
  }

  @override
  String notifOpenToAct(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Open KillingTheRats om de bedreigingen in quarantaine te plaatsen of te verwijderen.',
      one: 'Open KillingTheRats om de bedreiging in quarantaine te plaatsen of te verwijderen.',
    );
    return '$_temp0';
  }

  @override
  String notifScanFailed(String type) {
    return '$type mislukt';
  }

  @override
  String notifScanCancelled(String type) {
    return '$type gestopt';
  }

  @override
  String notifFoundBeforeStop(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Er zijn $count bedreigingen gevonden voordat de scan stopte.',
      one: 'Er is 1 bedreiging gevonden voordat de scan stopte.',
    );
    return '$_temp0';
  }

  @override
  String get protNoFolders => 'Geen mappen om te bewaken.';

  @override
  String notifRansomware(int count, String folder) {
    return '$count bestanden in $folder zijn zojuist herschreven met inhoud die versleuteld lijkt. Heb je dit niet zelf gedaan? Verbreek dan nu de netwerkverbinding en koppel back-upschijven los, en open daarna KillingTheRats.';
  }

  @override
  String notifRansomwareNote(int count, String folder) {
    return '$count bestanden in $folder zijn zojuist herschreven met inhoud die versleuteld lijkt, en er verscheen een losgeldbrief. Heb je dit niet zelf gedaan? Verbreek dan nu de netwerkverbinding en koppel back-upschijven los, en open daarna KillingTheRats.';
  }

  @override
  String get notifSuspiciousFile => 'Verdacht bestand';

  @override
  String notifSuspiciousBody(String name, String threat) {
    return '$name komt overeen met $threat. Het is blijven staan; open KillingTheRats om te beslissen wat je ermee doet.';
  }

  @override
  String get notifQuarantined => 'Bedreiging in quarantaine geplaatst';

  @override
  String notifQuarantinedBody(String name, String threat) {
    return '$name bevatte $threat en is naar quarantaine verplaatst.';
  }

  @override
  String get notifThreatFound => 'Bedreiging gevonden';

  @override
  String notifThreatBody(String name, String threat) {
    return '$name bevat $threat. Open KillingTheRats om er iets mee te doen.';
  }

  @override
  String notifThreatNotQuarantined(String name, String threat, String error) {
    return '$name bevat $threat, maar kon niet in quarantaine worden geplaatst: $error';
  }

  @override
  String get trayOpen => 'KillingTheRats openen';

  @override
  String get trayPause => 'Beveiliging pauzeren';

  @override
  String get trayResume => 'Beveiliging hervatten';

  @override
  String get trayQuit => 'KillingTheRats afsluiten';

  @override
  String get notifWhileBusy => 'Terwijl je bezig was';

  @override
  String notifEarlier(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count eerdere meldingen staan in Geschiedenis.',
      one: '1 eerdere melding staat in Geschiedenis.',
    );
    return '$_temp0';
  }

  @override
  String get notifSigUpdated => 'Virusdefinities bijgewerkt';

  @override
  String notifSigUpdatedBody(String version) {
    return 'Nu met definitieversie $version.';
  }

  @override
  String get notifSigFailed => 'Bijwerken van de virusdefinities mislukt';

  @override
  String get scanNothingToScan => 'Er is niets te scannen: geen van de gekozen mappen bestaat.';

  @override
  String get scanStoppedUnexpectedly => 'De scanner is onverwacht gestopt.';

  @override
  String get protDotOn => 'aan';

  @override
  String get protDotStarting => 'wordt gestart';

  @override
  String get protDotPaused => 'gepauzeerd';

  @override
  String get protDotError => 'fout';

  @override
  String get protDotOff => 'uit';

  @override
  String protDot(String state) {
    return 'Beveiliging $state';
  }

  @override
  String get footerLoading => 'Definities laden…';

  @override
  String get footerMissing => 'Definities ontbreken';

  @override
  String footerVersion(String version) {
    return 'Definities $version';
  }

  @override
  String get agentCrashLoop => 'De beveiliging blijft stoppen. Over een minuut wordt het opnieuw geprobeerd.';

  @override
  String get scanCouldNotRun => 'De scan kon niet worden uitgevoerd.';

  @override
  String scanCouldNotRunReason(String reason) {
    return 'De scan kon niet worden uitgevoerd ($reason).';
  }

  @override
  String scanStoppedWhile(String path) {
    return 'De scanner is onverwacht gestopt tijdens het scannen van $path.';
  }

  @override
  String hashNeedsKey(String url) {
    return 'MalwareBazaar heeft een gratis Auth-Key van abuse.ch nodig ($url). Voeg die toe bij Instellingen → Detectie.';
  }

  @override
  String hashUnreachable(String error) {
    return 'MalwareBazaar is niet bereikbaar ($error).';
  }

  @override
  String get hashKeyRejected =>
      'MalwareBazaar heeft de Auth-Key geweigerd. Controleer hem bij Instellingen → Detectie.';

  @override
  String hashHttp(int status) {
    return 'MalwareBazaar antwoordde met HTTP $status.';
  }

  @override
  String get hashEmpty => 'De gedownloade hashlijst was leeg.';

  @override
  String fcStart(String error) {
    return 'freshclam kon niet worden gestart: $error';
  }

  @override
  String get fc40 => 'freshclam kreeg een onbekende optie.';

  @override
  String get fc50 => 'freshclam kon de map met definities niet openen.';

  @override
  String get fc51 => 'freshclam kon de versie van de definities niet controleren (DNS).';

  @override
  String get fc52 => 'Geen verbinding met de updateserver van ClamAV. Controleer je internetverbinding.';

  @override
  String get fc53 => 'freshclam kon de bestaande definities niet lezen.';

  @override
  String get fc54 =>
      'De updateserver antwoordde met een fout. Mogelijk worden te veel verzoeken geweigerd; probeer het later opnieuw.';

  @override
  String get fc55 => 'freshclam had te weinig geheugen.';

  @override
  String get fc56 => 'De gedownloade definities waren ongeldig.';

  @override
  String get fc57 => 'freshclam kon de definities niet naar schijf schrijven.';

  @override
  String get fc58 => 'freshclam kon zijn configuratie niet lezen.';

  @override
  String get fc59 => 'freshclam kon de huidige gebruiker niet bepalen.';

  @override
  String get fc62 => 'freshclam kon zijn logbestand niet openen.';

  @override
  String fcOther(int code) {
    return 'freshclam is mislukt (afsluitcode $code).';
  }

  @override
  String get fcUnavailable => 'Updates van de virusdefinities zijn niet beschikbaar in deze versie.';

  @override
  String get importNotSettings => 'Dit bestand is geen export van KillingTheRats-instellingen.';

  @override
  String get importNewer => 'Dit instellingenbestand is gemaakt met een nieuwere versie van KillingTheRats.';

  @override
  String get importIncomplete => 'Het instellingenbestand is onvolledig.';

  @override
  String get startupLoginDenied =>
      'macOS liet KillingTheRats je inlogonderdelen niet lezen. Sta het toe onder Systeeminstellingen → Privacy en beveiliging → Automatisering en probeer het opnieuw.';

  @override
  String get startupNeedsAdmin => 'Voor het wijzigen van dit onderdeel zijn beheerdersrechten nodig.';

  @override
  String startupNoRecord(String name) {
    return 'KillingTheRats weet niet dat het $name heeft uitgezet.';
  }

  @override
  String startupExistsAgain(String name) {
    return '$name staat al weer in LaunchAgents.';
  }

  @override
  String get startupCopyMissing => 'De bewaarde kopie van dit onderdeel ontbreekt.';

  @override
  String startupWindowsRefused(int code) {
    return 'Windows weigerde de wijziging (afsluitcode $code).';
  }
}
