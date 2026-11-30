import 'package:flutter_test/flutter_test.dart';
import 'package:killingtherats/app/format.dart';
import 'package:killingtherats/models/scan_models.dart';
import 'package:killingtherats/services/app_paths.dart';
import 'package:killingtherats/services/scan_targets.dart';

void main() {
  group('ScanTargets macOS', () {
    final t = ScanTargets(environment: const {'HOME': '/Users/ann'}, operatingSystem: 'macos', exists: (_) => true);

    test('quick scan covers the roadmap folders', () {
      expect(t.quick(), [
        '/Users/ann/Downloads',
        '/Users/ann/Desktop',
        '/Users/ann/Documents',
        '/Users/ann/Library/LaunchAgents',
        '/Library/LaunchAgents',
        '/Library/LaunchDaemons',
        '/Applications',
      ]);
    });

    test('full scan is the whole disk minus system and duplicate volumes', () {
      final r = t.request(ScanType.full);
      expect(r.paths, ['/']);
      expect(r.exclusions, containsAll(['/System', '/Volumes', '/dev']));
    });

    test('missing folders are dropped', () {
      final t2 = ScanTargets(
        environment: const {'HOME': '/Users/ann'},
        operatingSystem: 'macos',
        exists: (p) => p.contains('Downloads'),
      );
      expect(t2.quick(), ['/Users/ann/Downloads']);
    });

    test('custom paths nested in another selection are removed', () {
      final r = t.request(ScanType.custom, customPaths: ['/a/b', '/a', '/c', '/a']);
      expect(r.paths, ['/a', '/c']);
    });
  });

  group('ScanTargets Windows', () {
    final env = {
      'USERPROFILE': r'C:\Users\Ann',
      'APPDATA': r'C:\Users\Ann\AppData\Roaming',
      'TEMP': r'C:\Users\Ann\AppData\Local\Temp',
      'ProgramData': r'C:\ProgramData',
    };

    test('quick scan includes AppData, Temp and both Startup folders without duplicates', () {
      final t = ScanTargets(environment: env, operatingSystem: 'windows', exists: (_) => true);
      expect(t.quick(), [
        r'C:\Users\Ann\Downloads',
        r'C:\Users\Ann\Desktop',
        r'C:\Users\Ann\Documents',
        r'C:\Users\Ann\AppData\Roaming', // contains the per-user Startup folder
        r'C:\Users\Ann\AppData\Local\Temp',
        r'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\StartUp',
      ]);
    });

    test('full scan lists existing drives', () {
      final t = ScanTargets(environment: env, operatingSystem: 'windows', exists: (p) => p == r'C:\' || p == r'D:\');
      expect(t.full(), [r'C:\', r'D:\']);
    });
  });

  test('AppPaths per platform', () {
    expect(
      AppPaths.forPlatform(environment: const {'HOME': '/Users/ann'}, operatingSystem: 'macos').quarantine,
      '/Users/ann/Library/Application Support/KillingTheRats/quarantine',
    );
    expect(
      AppPaths.forPlatform(
        environment: const {'LOCALAPPDATA': r'C:\Users\Ann\AppData\Local'},
        operatingSystem: 'windows',
      ).root,
      r'C:\Users\Ann\AppData\Local\KillingTheRats',
    );
  });

  group('format', () {
    test('ellipsizeMiddle keeps both ends', () {
      expect(ellipsizeMiddle('/Users/ann/Downloads/some/deep/file.zip', 20), '/Users/ann…/file.zip');
      expect(ellipsizeMiddle('short', 20), 'short');
      expect(ellipsizeMiddle('/Users/ann/Downloads/some/deep/file.zip', 20).length, 20);
    });

    test('bytes, counts, durations', () {
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1536), '1.5 KB');
      expect(formatBytes(5 * 1024 * 1024 * 1024), '5.0 GB');
      expect(formatCount(3628221), '3,628,221');
      expect(formatDuration(const Duration(minutes: 3, seconds: 7)), '03:07');
      expect(formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
    });

    test('relative time', () {
      final now = DateTime.utc(2026, 1, 10, 12);
      expect(formatRelative(now.subtract(const Duration(seconds: 5)), now), 'just now');
      expect(formatRelative(now.subtract(const Duration(minutes: 1)), now), '1 minute ago');
      expect(formatRelative(now.subtract(const Duration(hours: 3)), now), '3 hours ago');
      expect(formatRelative(now.subtract(const Duration(days: 1)), now), 'yesterday');
    });
  });
}
