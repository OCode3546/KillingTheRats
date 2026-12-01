/// User preferences, stored as JSON values in the `settings` table (and path
/// exclusions in the `exclusions` table).
library;

enum ThemePreference { system, light, dark }

enum ScheduleFrequency { off, daily, weekly }

/// What real-time protection does when it finds a threat.
enum ProtectionAction { notify, quarantine }

class ScanSchedule {
  const ScanSchedule({
    this.frequency = ScheduleFrequency.off,
    this.weekday = DateTime.monday,
    this.hour = 12,
    this.minute = 0,
    this.skipOnBattery = true,
  });

  final ScheduleFrequency frequency;

  /// 1 = Monday … 7 = Sunday (only for weekly).
  final int weekday;
  final int hour;
  final int minute;
  final bool skipOnBattery;

  bool get isEnabled => frequency != ScheduleFrequency.off;

  ScanSchedule copyWith({ScheduleFrequency? frequency, int? weekday, int? hour, int? minute, bool? skipOnBattery}) =>
      ScanSchedule(
        frequency: frequency ?? this.frequency,
        weekday: weekday ?? this.weekday,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        skipOnBattery: skipOnBattery ?? this.skipOnBattery,
      );

  Map<String, Object?> toJson() => {
    'frequency': frequency.name,
    'weekday': weekday,
    'hour': hour,
    'minute': minute,
    'skipOnBattery': skipOnBattery,
  };

  factory ScanSchedule.fromJson(Object? json) {
    if (json is! Map) return const ScanSchedule();
    int clampInt(Object? v, int min, int max, int fallback) => v is int && v >= min && v <= max ? v : fallback;
    return ScanSchedule(
      frequency: ScheduleFrequency.values.firstWhere(
        (f) => f.name == json['frequency'],
        orElse: () => ScheduleFrequency.off,
      ),
      weekday: clampInt(json['weekday'], 1, 7, DateTime.monday),
      hour: clampInt(json['hour'], 0, 23, 12),
      minute: clampInt(json['minute'], 0, 59, 0),
      skipOnBattery: json['skipOnBattery'] != false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ScanSchedule &&
      other.frequency == frequency &&
      other.weekday == weekday &&
      other.hour == hour &&
      other.minute == minute &&
      other.skipOnBattery == skipOnBattery;

  @override
  int get hashCode => Object.hash(frequency, weekday, hour, minute, skipOnBattery);
}

class AppSettings {
  const AppSettings({
    this.theme = ThemePreference.system,
    this.onboardingDone = false,
    this.exclusions = const [],
    this.maxFileSizeMb = 0,
    this.updateIntervalHours = 4,
    this.startAtLogin = true,
    this.closeToTray = true,
    this.notifications = true,
    this.schedule = const ScanSchedule(),
    this.protectionEnabled = true,
    this.watchedFolders,
    this.protectionAction = ProtectionAction.notify,
    this.ransomwareGuard = true,
    this.yaraEnabled = true,
    this.hashListEnabled = true,
    this.virusTotalEnabled = false,
    this.virusTotalApiKey = '',
    this.abuseChAuthKey = '',
    this.quietMode = true,
    this.pauseScansOnBattery = false,
    this.pauseScansOnLowBattery = true,
    this.localeCode,
  });

  final ThemePreference theme;
  final bool onboardingDone;

  /// Path prefixes skipped by every scan and by real-time protection.
  final List<String> exclusions;

  /// 0 = engine default (100 MB).
  final int maxFileSizeMb;

  /// Signature update interval; updates never run more than once an hour.
  final int updateIntervalHours;

  final bool startAtLogin;
  final bool closeToTray;
  final bool notifications;
  final ScanSchedule schedule;

  final bool protectionEnabled;

  /// null = the defaults (Downloads and Desktop).
  final List<String>? watchedFolders;
  final ProtectionAction protectionAction;

  /// Phase 11: warn when many watched files are suddenly rewritten with
  /// encrypted-looking content (possible ransomware).
  final bool ransomwareGuard;

  /// Phase 7 detection layers: YARA rules and known-malware hash lists run
  /// after ClamAV on every file.
  final bool yaraEnabled;
  final bool hashListEnabled;

  /// Optional VirusTotal lookups. Only a file's SHA-256 is ever sent.
  final bool virusTotalEnabled;

  /// The user's own (free) VirusTotal API key.
  final String virusTotalApiKey;

  /// Optional abuse.ch Auth-Key for the MalwareBazaar download.
  final String abuseChAuthKey;

  /// Phase 10 "game / quiet mode": while another app runs full screen,
  /// scheduled scans wait and notifications are held back until it ends.
  final bool quietMode;

  /// Pause running scans while on battery / when the battery is low (≤ 20 %).
  final bool pauseScansOnBattery;
  final bool pauseScansOnLowBattery;

  /// UI language ("en", "nl"); null follows the system.
  final String? localeCode;

  static const lowBatteryPercent = 20;

  bool get virusTotalReady => virusTotalEnabled && virusTotalApiKey.trim().isNotEmpty;

  static const updateIntervals = [4, 6, 12, 24];
  static const maxFileSizes = [0, 25, 50, 100, 250, 500, 1024];

  int get maxFileSizeBytes => maxFileSizeMb * 1024 * 1024;

  AppSettings copyWith({
    ThemePreference? theme,
    bool? onboardingDone,
    List<String>? exclusions,
    int? maxFileSizeMb,
    int? updateIntervalHours,
    bool? startAtLogin,
    bool? closeToTray,
    bool? notifications,
    ScanSchedule? schedule,
    bool? protectionEnabled,
    List<String>? watchedFolders,
    ProtectionAction? protectionAction,
    bool? ransomwareGuard,
    bool? yaraEnabled,
    bool? hashListEnabled,
    bool? virusTotalEnabled,
    String? virusTotalApiKey,
    String? abuseChAuthKey,
    bool? quietMode,
    bool? pauseScansOnBattery,
    bool? pauseScansOnLowBattery,
    String? localeCode,
    bool clearLocale = false,
  }) => AppSettings(
    theme: theme ?? this.theme,
    onboardingDone: onboardingDone ?? this.onboardingDone,
    exclusions: exclusions ?? this.exclusions,
    maxFileSizeMb: maxFileSizeMb ?? this.maxFileSizeMb,
    updateIntervalHours: updateIntervalHours ?? this.updateIntervalHours,
    startAtLogin: startAtLogin ?? this.startAtLogin,
    closeToTray: closeToTray ?? this.closeToTray,
    notifications: notifications ?? this.notifications,
    schedule: schedule ?? this.schedule,
    protectionEnabled: protectionEnabled ?? this.protectionEnabled,
    watchedFolders: watchedFolders ?? this.watchedFolders,
    protectionAction: protectionAction ?? this.protectionAction,
    ransomwareGuard: ransomwareGuard ?? this.ransomwareGuard,
    yaraEnabled: yaraEnabled ?? this.yaraEnabled,
    hashListEnabled: hashListEnabled ?? this.hashListEnabled,
    virusTotalEnabled: virusTotalEnabled ?? this.virusTotalEnabled,
    virusTotalApiKey: virusTotalApiKey ?? this.virusTotalApiKey,
    abuseChAuthKey: abuseChAuthKey ?? this.abuseChAuthKey,
    quietMode: quietMode ?? this.quietMode,
    pauseScansOnBattery: pauseScansOnBattery ?? this.pauseScansOnBattery,
    pauseScansOnLowBattery: pauseScansOnLowBattery ?? this.pauseScansOnLowBattery,
    localeCode: clearLocale ? null : (localeCode ?? this.localeCode),
  );

  /// Key → JSON-encodable value, one row per key. Exclusions are stored in
  /// their own table.
  Map<String, Object?> toMap() => {
    'theme': theme.name,
    'onboarding_done': onboardingDone,
    'max_file_size_mb': maxFileSizeMb,
    'update_interval_hours': updateIntervalHours,
    'start_at_login': startAtLogin,
    'close_to_tray': closeToTray,
    'notifications': notifications,
    'schedule': schedule.toJson(),
    'protection_enabled': protectionEnabled,
    'watched_folders': watchedFolders,
    'protection_action': protectionAction.name,
    'ransomware_guard': ransomwareGuard,
    'yara_enabled': yaraEnabled,
    'hashlist_enabled': hashListEnabled,
    'virustotal_enabled': virusTotalEnabled,
    'virustotal_api_key': virusTotalApiKey,
    'abusech_auth_key': abuseChAuthKey,
    'quiet_mode': quietMode,
    'pause_scans_on_battery': pauseScansOnBattery,
    'pause_scans_on_low_battery': pauseScansOnLowBattery,
    'locale': localeCode,
  };

  factory AppSettings.fromMap(Map<String, Object?> m, {List<String> exclusions = const []}) {
    bool flag(String k, bool fallback) => m[k] is bool ? m[k]! as bool : fallback;
    final interval = m['update_interval_hours'];
    final maxSize = m['max_file_size_mb'];
    final folders = m['watched_folders'];
    String text(String k) => m[k] is String ? m[k]! as String : '';
    return AppSettings(
      theme: ThemePreference.values.firstWhere((t) => t.name == m['theme'], orElse: () => ThemePreference.system),
      onboardingDone: flag('onboarding_done', false),
      exclusions: exclusions,
      maxFileSizeMb: maxSize is int && maxSize >= 0 ? maxSize : 0,
      updateIntervalHours: interval is int && interval >= 1 ? interval : 4,
      startAtLogin: flag('start_at_login', true),
      closeToTray: flag('close_to_tray', true),
      notifications: flag('notifications', true),
      schedule: ScanSchedule.fromJson(m['schedule']),
      protectionEnabled: flag('protection_enabled', true),
      watchedFolders: folders is List ? folders.whereType<String>().toList() : null,
      protectionAction: ProtectionAction.values.firstWhere(
        (a) => a.name == m['protection_action'],
        orElse: () => ProtectionAction.notify,
      ),
      ransomwareGuard: flag('ransomware_guard', true),
      yaraEnabled: flag('yara_enabled', true),
      hashListEnabled: flag('hashlist_enabled', true),
      virusTotalEnabled: flag('virustotal_enabled', false),
      virusTotalApiKey: text('virustotal_api_key'),
      abuseChAuthKey: text('abusech_auth_key'),
      quietMode: flag('quiet_mode', true),
      pauseScansOnBattery: flag('pause_scans_on_battery', false),
      pauseScansOnLowBattery: flag('pause_scans_on_low_battery', true),
      localeCode: const {'en', 'nl'}.contains(m['locale']) ? m['locale']! as String : null,
    );
  }
}
