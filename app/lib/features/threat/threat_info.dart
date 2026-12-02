import 'dart:ui' show Locale;

import '../../l10n/generated/app_localizations.dart';

/// Explains a detection name in plain words (Phase 10 threat details).
///
/// ClamAV names follow `Platform.Category.Family-SignatureId-Revision`
/// (for example `Win.Trojan.Agent-1234567-0`); third-party signatures end in
/// `.UNOFFICIAL`, `PUA.` marks potentially unwanted apps and `Heuristics.`
/// comes from ClamAV's own checks. YARA findings are `YARA.<rule>` or the
/// rule's `threat_name`, hash lists `HashList.<list>`.
class ThreatInfo {
  const ThreatInfo({
    required this.name,
    this.platform,
    this.category,
    this.family,
    this.summary = '',
    this.isTest = false,
    this.unofficial = false,
    this.pua = false,
  });

  final String name;

  /// "Windows programs", "Office documents", … (null if unknown).
  final String? platform;

  /// "Trojan", "Phishing", … (null if unknown).
  final String? category;
  final String? family;

  /// One or two sentences for the details page.
  final String summary;

  /// EICAR and other harmless test files.
  final bool isTest;

  /// From a third-party signature set, not ClamAV's own database.
  final bool unofficial;

  /// Potentially unwanted application, not strictly malware.
  final bool pua;

  static String? _platform(AppLocalizations l, String key) => switch (key) {
    'win' => l.platWin,
    'unix' => l.platUnix,
    'osx' || 'macos' => l.platMac,
    'andr' => l.platAndroid,
    'ios' => l.platIos,
    'doc' => l.platDoc,
    'xls' => l.platXls,
    'ppt' => l.platPpt,
    'pdf' => l.platPdf,
    'html' => l.platHtml,
    'js' => l.platJs,
    'php' => l.platPhp,
    'py' => l.platPy,
    'java' => l.platJava,
    'email' => l.platEmail,
    'swf' => l.platSwf,
    'img' => l.platImg,
    'txt' => l.platTxt,
    'archive' => l.platArchive,
    'multios' => l.platMultiOs,
    'asp' => l.platAsp,
    'rtf' => l.platRtf,
    _ => null,
  };

  /// (name, "something that …" clause) for a ClamAV category.
  static (String, String)? _category(AppLocalizations l, String? key) => switch (key) {
    'trojan' => (l.catTrojan, l.catTrojanWhat),
    'downloader' => (l.catDownloader, l.catDownloaderWhat),
    'dropper' => (l.catDropper, l.catDropperWhat),
    'exploit' => (l.catExploit, l.catExploitWhat),
    'ransomware' => (l.catRansomware, l.catRansomwareWhat),
    'phishing' => (l.catPhishing, l.catPhishingWhat),
    'adware' => (l.catAdware, l.catAdwareWhat),
    'coinminer' => (l.catCoinminer, l.catCoinminerWhat),
    'spyware' => (l.catSpyware, l.catSpywareWhat),
    'keylogger' => (l.catKeylogger, l.catKeyloggerWhat),
    'worm' => (l.catWorm, l.catWormWhat),
    'virus' => (l.catVirus, l.catVirusWhat),
    'backdoor' => (l.catBackdoor, l.catBackdoorWhat),
    'rat' => (l.catRat, l.catRatWhat),
    'malware' => (l.catMalware, l.catMalwareWhat),
    'packed' => (l.catPacked, l.catPackedWhat),
    'tool' => (l.catTool, l.catToolWhat),
    'joke' => (l.catJoke, l.catJokeWhat),
    'infostealer' => (l.catInfostealer, l.catInfostealerWhat),
    'test' => (l.catTest, l.catTestWhat),
    _ => null,
  };

  /// [l] picks the language of the texts; English when omitted.
  static ThreatInfo parse(String raw, [AppLocalizations? l]) {
    l ??= lookupAppLocalizations(const Locale('en'));
    var name = raw.trim();
    final unofficial = name.endsWith('.UNOFFICIAL');
    if (unofficial) name = name.substring(0, name.length - '.UNOFFICIAL'.length);

    if (name.startsWith('YARA.') || name.startsWith('HashList.')) {
      final yara = name.startsWith('YARA.');
      final rest = name.substring(name.indexOf('.') + 1);
      return ThreatInfo(
        name: raw,
        family: rest,
        summary: yara ? l.infoYara(rest) : l.infoHashList(rest),
        isTest: rest.toLowerCase().contains('test'),
      );
    }

    if (name.startsWith('Behavior.Ransomware')) {
      final note = name.endsWith('WithNote');
      return ThreatInfo(
        name: raw,
        category: l.catRansomwareBehavior,
        summary: note ? l.infoRansomwareWithNote : l.infoRansomware,
      );
    }

    var parts = name.split('.');
    var pua = false;
    if (parts.length > 1 && parts.first.toLowerCase() == 'pua') {
      pua = true;
      parts = parts.sublist(1);
    }
    if (parts.first.toLowerCase() == 'heuristics') {
      final what = parts.skip(1).join(' ').replaceAll('-', ' ');
      return ThreatInfo(
        name: raw,
        category: l.sourceHeuristic,
        summary: what.isEmpty ? l.infoHeuristic : l.infoHeuristicWhat(what),
      );
    }

    final platform = parts.length >= 3 ? _platform(l, parts[0].toLowerCase()) : null;
    final catKey = parts.length >= 3 ? parts[1].toLowerCase() : null;
    final cat = _category(l, catKey);
    final family = parts.length >= 3 ? parts.sublist(2).join('.').split('-').first : null;
    final isTest = catKey == 'test' || name.toUpperCase().contains('EICAR');

    final sentences = <String>[
      if (isTest)
        l.infoTest
      else if (cat != null)
        platform == null
            ? l.infoCategory(cat.$1.toLowerCase(), cat.$2)
            : l.infoCategoryFor(cat.$1.toLowerCase(), platform, cat.$2)
      else if (platform != null)
        l.infoPlatform(platform),
      if (pua) l.infoPua,
      if (unofficial) l.infoUnofficial,
    ];
    return ThreatInfo(
      name: raw,
      platform: platform,
      category: isTest ? l.catTest : cat?.$1,
      family: family == null || family.isEmpty ? null : family,
      summary: sentences.isEmpty ? l.infoKnown : sentences.join(' '),
      isTest: isTest,
      unofficial: unofficial,
      pua: pua,
    );
  }
}
