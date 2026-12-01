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

  static const _platforms = {
    'win': 'Windows programs',
    'unix': 'Linux and Unix programs',
    'osx': 'macOS programs',
    'macos': 'macOS programs',
    'andr': 'Android apps',
    'ios': 'iOS apps',
    'doc': 'Office documents',
    'xls': 'Excel spreadsheets',
    'ppt': 'PowerPoint files',
    'pdf': 'PDF files',
    'html': 'web pages',
    'js': 'JavaScript files',
    'php': 'PHP scripts',
    'py': 'Python scripts',
    'java': 'Java programs',
    'email': 'emails',
    'swf': 'Flash files',
    'img': 'image files',
    'txt': 'text files',
    'archive': 'archives',
    'multios': 'several operating systems',
    'asp': 'ASP web pages',
    'rtf': 'RTF documents',
  };

  static const _categories = {
    'trojan': ('Trojan', 'pretends to be something useful while doing harm in the background'),
    'downloader': ('Downloader', 'fetches and installs more malware'),
    'dropper': ('Dropper', 'carries other malware and unpacks it onto the computer'),
    'exploit': ('Exploit', 'abuses a security hole in other software'),
    'ransomware': ('Ransomware', 'encrypts your files and asks for money to unlock them'),
    'phishing': ('Phishing', 'tries to trick you into entering passwords or payment details'),
    'adware': ('Adware', 'shows unwanted advertising'),
    'coinminer': ('Coin miner', 'uses your computer to mine cryptocurrency'),
    'spyware': ('Spyware', 'secretly collects information about you'),
    'keylogger': ('Keylogger', 'records what you type'),
    'worm': ('Worm', 'spreads itself to other computers'),
    'virus': ('Virus', 'infects other files'),
    'backdoor': ('Backdoor', 'gives someone else remote control of the computer'),
    'rat': ('Remote access tool', 'gives someone else remote control of the computer'),
    'malware': ('Malware', 'is known to be harmful'),
    'packed': ('Packed program', 'is compressed or disguised in a way malware often uses'),
    'tool': ('Hacking tool', 'is a tool attackers commonly use'),
    'joke': ('Joke program', 'is a prank program, usually harmless'),
    'infostealer': ('Info stealer', 'steals saved passwords, cookies and wallets'),
    'test': ('Test file', 'is a harmless file used to check that antivirus works'),
  };

  static ThreatInfo parse(String raw) {
    var name = raw.trim();
    final unofficial = name.endsWith('.UNOFFICIAL');
    if (unofficial) name = name.substring(0, name.length - '.UNOFFICIAL'.length);

    if (name.startsWith('YARA.') || name.startsWith('HashList.')) {
      final yara = name.startsWith('YARA.');
      final rest = name.substring(name.indexOf('.') + 1);
      return ThreatInfo(
        name: raw,
        family: rest,
        summary: yara
            ? 'Matched the YARA rule “$rest”. Rules describe patterns found in malware; a match is a strong '
                  'hint, not proof.'
            : 'The file’s SHA-256 is on the “$rest” list of known malware samples. Hash matches are exact.',
        isTest: rest.toLowerCase().contains('test'),
      );
    }

    if (name.startsWith('Behavior.Ransomware')) {
      final note = name.endsWith('WithNote');
      return ThreatInfo(
        name: raw,
        category: 'Ransomware behavior',
        summary:
            'Many files in this folder were rewritten within seconds, and their new contents look encrypted'
            '${note ? ', and a ransom note appeared next to them' : ''}. That is how ransomware behaves. '
            'Encrypting, compressing or converting a batch of files yourself can look the same, so check '
            'whether you just did that. No files were moved or deleted.',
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
        category: 'Heuristic',
        summary:
            'ClamAV’s own checks found something unusual${what.isEmpty ? '' : ' ($what)'}. This is not a known '
            'malware signature, so look at where the file came from before deciding.',
      );
    }

    final platform = parts.length >= 3 ? _platforms[parts[0].toLowerCase()] : null;
    final catKey = parts.length >= 3 ? parts[1].toLowerCase() : null;
    final cat = _categories[catKey];
    final family = parts.length >= 3 ? parts.sublist(2).join('.').split('-').first : null;
    final isTest = catKey == 'test' || name.toUpperCase().contains('EICAR');

    final sentences = <String>[
      if (isTest)
        'This is a test file (such as EICAR). It is harmless and only checks that scanning works.'
      else if (cat != null)
        'A ${cat.$1.toLowerCase()}${platform == null ? '' : ' for $platform'}: something that ${cat.$2}.'
      else if (platform != null)
        'Known malware that targets $platform.',
      if (pua)
        'Marked as a potentially unwanted application: often legitimate software that behaves in ways many '
            'people don’t want.',
      if (unofficial) 'Found by a third-party signature set rather than ClamAV’s own database.',
    ];
    return ThreatInfo(
      name: raw,
      platform: platform,
      category: isTest ? 'Test file' : cat?.$1,
      family: family == null || family.isEmpty ? null : family,
      summary: sentences.isEmpty ? 'Known malware according to the signature database.' : sentences.join(' '),
      isTest: isTest,
      unofficial: unofficial,
      pua: pua,
    );
  }
}
