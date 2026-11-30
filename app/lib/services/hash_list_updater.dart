import 'dart:io';

import 'package:path/path.dart' as p;

import 'http_fetch.dart';

class HashListUpdate {
  const HashListUpdate({required this.added, required this.total});

  /// New hashes from this download.
  final int added;

  /// Hashes in the MalwareBazaar list after merging.
  final int total;
}

class HashListException implements Exception {
  const HashListException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Keeps a local list of known-malware SHA-256 hashes from MalwareBazaar.
///
/// Since October 2026 abuse.ch exports need a free Auth-Key, which goes in
/// the URL path. The "recent" export covers the last 48 hours, so each
/// download is merged into `malwarebazaar.txt` (oldest dropped beyond
/// [maxEntries]). Other `*.txt` files the user puts in the folder are
/// loaded too.
class HashListUpdater {
  HashListUpdater({required this.dir, HttpFetch? fetch, this.maxEntries = 1000000}) : _fetch = fetch ?? ioFetch;

  /// Where an Auth-Key comes from (shown in Settings).
  static const authPortal = 'auth.abuse.ch';

  /// The recent-additions export for [authKey].
  static Uri source(String authKey) =>
      Uri(scheme: 'https', host: 'mb-api.abuse.ch', pathSegments: ['v2', 'files', 'exports', authKey, 'recent.csv']);

  /// A SHA-256 on its own (other hashes in a CSV row are shorter or longer).
  static final _hash = RegExp(r'(?<![0-9a-f])[0-9a-f]{64}(?![0-9a-f])');

  final String dir;
  final int maxEntries;
  final HttpFetch _fetch;

  String get file => p.join(dir, 'malwarebazaar.txt');

  /// Every list in the folder, sorted.
  List<String> listFiles() {
    final d = Directory(dir);
    if (!d.existsSync()) return const [];
    return d.listSync().whereType<File>().map((f) => f.path).where((f) => f.toLowerCase().endsWith('.txt')).toList()
      ..sort();
  }

  /// The first SHA-256 on each line: plain lists and MalwareBazaar's CSV
  /// (`"first_seen","sha256","md5","sha1",...`). Comments are skipped.
  static List<String> parse(String text) => [
    for (final raw in text.split('\n'))
      if (!raw.trimLeft().startsWith('#'))
        if (_hash.firstMatch(raw.toLowerCase()) case final m?) m.group(0)!,
  ];

  /// Downloads the recent list and merges it. Throws [HashListException].
  Future<HashListUpdate> update({required String authKey}) async {
    final key = authKey.trim();
    if (key.isEmpty) {
      throw const HashListException(
        'MalwareBazaar needs a free abuse.ch Auth-Key ($authPortal). Add it in Settings → Detection.',
      );
    }
    final HttpResult res;
    try {
      res = await _fetch(source(key));
    } on Object catch (e) {
      // Not "$e" with the URL: it contains the key.
      throw HashListException('Could not reach MalwareBazaar (${e.runtimeType}).');
    }
    if (res.status == 401 || res.status == 403) {
      throw const HashListException('MalwareBazaar rejected the Auth-Key. Check it in Settings → Detection.');
    }
    if (res.status != 200) throw HashListException('MalwareBazaar answered with HTTP ${res.status}.');
    final fresh = parse(res.body);
    if (fresh.isEmpty) throw const HashListException('The downloaded hash list was empty.');

    await Directory(dir).create(recursive: true);
    final f = File(file);
    final existing = f.existsSync() ? parse(await f.readAsString()) : <String>[];
    final seen = existing.toSet();
    final merged = [...existing];
    var added = 0;
    for (final h in fresh) {
      if (seen.add(h)) {
        merged.add(h);
        added++;
      }
    }
    final kept = merged.length > maxEntries ? merged.sublist(merged.length - maxEntries) : merged;
    final tmp = File('$file.tmp');
    await tmp.writeAsString(
      '# MalwareBazaar SHA-256 hashes (recent exports), merged by KillingTheRats\n${kept.join('\n')}\n',
    );
    await tmp.rename(file);
    return HashListUpdate(added: added, total: kept.length);
  }
}
