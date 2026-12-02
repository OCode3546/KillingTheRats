// Translated names for model enums. The models keep their English `label`
// for logs and exports; screens use these.
import 'dart:ui' show Locale;

import '../app/format.dart';
import '../features/scan/scan_guard.dart';
import '../models/scan_models.dart';
import '../models/startup_models.dart';
import 'generated/app_localizations.dart';

/// Translations for code outside the widget tree (native dialogs,
/// notifications, the tray menu): the language the app is shown in.
AppLocalizations currentL10n() => lookupAppLocalizations(Locale(formatLanguage));

extension ScanTypeL10n on ScanType {
  String localized(AppLocalizations l) => switch (this) {
    ScanType.quick => l.scanTypeQuick,
    ScanType.full => l.scanTypeFull,
    ScanType.custom => l.scanTypeCustom,
    ScanType.scheduled => l.scanTypeScheduled,
    ScanType.realtime => l.scanTypeRealtime,
  };
}

extension DetectionSourceL10n on DetectionSource {
  String localized(AppLocalizations l) => switch (this) {
    DetectionSource.clamav => 'ClamAV',
    DetectionSource.yara => l.sourceYara,
    DetectionSource.hashList => l.sourceHashList,
    DetectionSource.virusTotal => 'VirusTotal',
    DetectionSource.heuristic => l.sourceHeuristic,
    DetectionSource.behavior => l.sourceBehavior,
  };
}

extension StartupKindL10n on StartupKind {
  String localized(AppLocalizations l) => switch (this) {
    // Names Apple and Microsoft use in their own (localized) UIs stay as they are.
    StartupKind.launchAgent => 'LaunchAgent',
    StartupKind.launchDaemon => 'LaunchDaemon',
    StartupKind.loginItem => l.startupKindLoginItem,
    StartupKind.runKey => l.startupKindRunKey,
    StartupKind.runOnceKey => l.startupKindRunOnceKey,
    StartupKind.startupFolder => l.startupKindStartupFolder,
    StartupKind.scheduledTask => l.startupKindScheduledTask,
    StartupKind.unknown => l.startupKindUnknown,
  };
}

extension ScanPauseReasonL10n on ScanPauseReason {
  String localized(AppLocalizations l) => switch (this) {
    ScanPauseReason.battery => l.pauseBattery,
    ScanPauseReason.lowBattery => l.pauseLowBattery,
    ScanPauseReason.quietMode => l.pauseQuietMode,
  };
}

extension DetectionStatusL10n on DetectionStatus {
  String localized(AppLocalizations l) => switch (this) {
    DetectionStatus.pending => l.statusPending,
    DetectionStatus.quarantined => l.statusQuarantined,
    DetectionStatus.deleted => l.statusDeleted,
    DetectionStatus.ignored => l.statusIgnored,
  };
}

extension StartupFlagL10n on StartupFlag {
  String localized(AppLocalizations l) => switch (this) {
    StartupFlag.unsigned => l.flagUnsigned,
    StartupFlag.adhoc => l.flagAdhoc,
    StartupFlag.badSignature => l.flagBadSignature,
    StartupFlag.userFolder => l.flagUserFolder,
    StartupFlag.tempFolder => l.flagTempFolder,
    StartupFlag.hidden => l.flagHidden,
    StartupFlag.missing => l.flagMissing,
    StartupFlag.interpreter => l.flagInterpreter,
    StartupFlag.encoded => l.flagEncoded,
  };
}
