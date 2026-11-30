import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/models/settings.dart';
import 'package:killingtherats/services/settings_transfer.dart';

void main() {
  const current = AppSettings(
    onboardingDone: true,
    exclusions: ['/a'],
    virusTotalApiKey: 'vt-key',
    abuseChAuthKey: 'abuse-key',
    updateIntervalHours: 4,
  );

  test('export leaves out secrets and local state', () {
    final text = SettingsTransfer.export(current, now: DateTime.utc(2026, 11, 30));
    final json = jsonDecode(text) as Map<String, Object?>;
    expect(json['format'], 'killingtherats-settings');
    final s = json['settings']! as Map;
    expect(s.containsKey('virustotal_api_key'), isFalse);
    expect(s.containsKey('abusech_auth_key'), isFalse);
    expect(s.containsKey('onboarding_done'), isFalse);
    expect(json['exclusions'], ['/a']);
    expect(SettingsTransfer.export(current, includeSecrets: true), contains('vt-key'));
  });

  test('import applies values and keeps secrets and onboarding', () {
    final other = const AppSettings(
      updateIntervalHours: 12,
      exclusions: ['/b', '/c'],
      theme: ThemePreference.dark,
      onboardingDone: false,
    );
    final next = SettingsTransfer.import(SettingsTransfer.export(other), current);
    expect(next.updateIntervalHours, 12);
    expect(next.theme, ThemePreference.dark);
    expect(next.exclusions, ['/b', '/c']);
    expect(next.virusTotalApiKey, 'vt-key');
    expect(next.abuseChAuthKey, 'abuse-key');
    expect(next.onboardingDone, isTrue);
  });

  test('import rejects other files and newer formats', () {
    expect(() => SettingsTransfer.import('nope', current), throwsFormatException);
    expect(() => SettingsTransfer.import('{"format":"x"}', current), throwsFormatException);
    expect(
      () => SettingsTransfer.import('{"format":"killingtherats-settings","version":99,"settings":{}}', current),
      throwsFormatException,
    );
    // Bad values fall back to safe defaults instead of failing.
    final next = SettingsTransfer.import(
      '{"format":"killingtherats-settings","version":1,"settings":{"update_interval_hours":"soon"}}',
      current,
    );
    expect(next.updateIntervalHours, 4);
    expect(next.exclusions, ['/a']);
  });
}
