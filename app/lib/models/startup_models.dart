/// Things that start with the computer (Phase 7 persistence checks).
library;

enum StartupKind {
  launchAgent('LaunchAgent'),
  launchDaemon('LaunchDaemon'),
  loginItem('Login Item'),
  runKey('Run key'),
  runOnceKey('RunOnce key'),
  startupFolder('Startup folder'),
  scheduledTask('Scheduled task'),
  unknown('Startup item');

  const StartupKind(this.label);
  final String label;
}

enum SignatureState {
  unknown('Not checked'),
  unsigned('Unsigned'),
  adhoc('Ad-hoc signed'),
  invalid('Invalid signature'),
  signed('Signed'),
  system('System');

  const SignatureState(this.label);
  final String label;

  bool get isTrusted => this == signed || this == system;
}

/// Why an item may be worth a look.
enum StartupFlag {
  unsigned('The program has no code signature.'),
  adhoc('The program is ad-hoc signed: nobody vouches for it.'),
  badSignature('The program’s signature doesn’t verify. It may have been modified.'),
  userFolder('It runs from a folder any program you run can write to.'),
  tempFolder('It runs from a temporary folder.'),
  hidden('It runs from a hidden file or folder.'),
  missing('The program it points to no longer exists.'),
  interpreter('It starts a shell, script host or system tool that runs other code.'),
  encoded('Its command line is encoded or obfuscated.');

  const StartupFlag(this.description);
  final String description;
}

class StartupItem {
  const StartupItem({
    required this.kind,
    required this.name,
    required this.location,
    this.systemWide = false,
    this.enabled = true,
    this.program,
    this.command,
    this.programExists = false,
    this.signature = SignatureState.unknown,
    this.signer,
    this.flags = const {},
    this.suspicious = false,
    this.disabledByApp = false,
  });

  final StartupKind kind;
  final String name;

  /// Plist file, registry key, shortcut file or task path.
  final String location;
  final bool systemWide;
  final bool enabled;
  final String? program;
  final String? command;
  final bool programExists;
  final SignatureState signature;
  final String? signer;
  final Set<StartupFlag> flags;
  final bool suspicious;

  /// Switched off from KillingTheRats (the plist was moved aside).
  final bool disabledByApp;

  /// Stable identity across refreshes.
  String get key => '${kind.name}|$location|$name';

  /// Apple- or Microsoft-signed OS items (hidden by default).
  bool get isSystem => signature == SignatureState.system && !suspicious;

  StartupItem copyWith({bool? enabled, bool? disabledByApp, String? location}) => StartupItem(
    kind: kind,
    name: name,
    location: location ?? this.location,
    systemWide: systemWide,
    enabled: enabled ?? this.enabled,
    program: program,
    command: command,
    programExists: programExists,
    signature: signature,
    signer: signer,
    flags: flags,
    suspicious: suspicious,
    disabledByApp: disabledByApp ?? this.disabledByApp,
  );
}
