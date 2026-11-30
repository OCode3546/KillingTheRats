import 'dart:async';
import 'dart:convert';

import 'http_fetch.dart';

/// What VirusTotal knows about a file hash.
class VtReport {
  const VtReport({
    required this.sha256,
    required this.found,
    this.malicious = 0,
    this.suspicious = 0,
    this.harmless = 0,
    this.undetected = 0,
    this.label,
    this.name,
  });

  final String sha256;

  /// False: VirusTotal has never seen this file.
  final bool found;
  final int malicious;
  final int suspicious;
  final int harmless;
  final int undetected;

  /// Suggested threat label, e.g. "trojan.amos/stealer".
  final String? label;

  /// Most common file name seen for it.
  final String? name;

  int get engines => malicious + suspicious + harmless + undetected;

  Uri get permalink => Uri.parse('https://www.virustotal.com/gui/file/$sha256');

  String get summary {
    if (!found) return 'VirusTotal has never seen this file.';
    if (malicious == 0 && suspicious == 0) return 'No engine on VirusTotal flags this file ($engines checked it).';
    return '$malicious of $engines engines flag this file${label == null ? '' : ' as $label'}.';
  }
}

class VirusTotalException implements Exception {
  const VirusTotalException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Looks up file hashes with the user's own VirusTotal API key.
///
/// Privacy: the only thing sent is the SHA-256 in the URL (a GET with no
/// body); [lookup] refuses anything that isn't a 64-digit hex string, so a
/// path or file content can't slip through. The free tier allows 4 lookups
/// a minute: extra calls wait their turn. Results are cached per session.
class VirusTotalClient {
  VirusTotalClient({
    required this.apiKey,
    HttpFetch? fetch,
    DateTime Function()? clock,
    Future<void> Function(Duration)? sleep,
    this.perMinute = 4,
  }) : _fetch = fetch ?? ioFetch,
       _clock = clock ?? DateTime.now,
       _sleep = sleep ?? Future<void>.delayed;

  static final _sha256 = RegExp(r'^[0-9a-fA-F]{64}$');

  final String apiKey;
  final int perMinute;
  final HttpFetch _fetch;
  final DateTime Function() _clock;
  final Future<void> Function(Duration) _sleep;

  final _cache = <String, VtReport>{};
  final _sent = <DateTime>[];
  Future<void> _queue = Future.value();

  static bool isSha256(String s) => _sha256.hasMatch(s);

  Future<VtReport> lookup(String sha256) {
    if (!isSha256(sha256)) throw ArgumentError.value(sha256, 'sha256', 'not a SHA-256 hex digest');
    final key = sha256.toLowerCase();
    final cached = _cache[key];
    if (cached != null) return Future.value(cached);
    final result = _queue.then((_) => _lookup(key));
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _waitForSlot() async {
    final now = _clock();
    _sent.removeWhere((t) => now.difference(t) >= const Duration(minutes: 1));
    if (_sent.length >= perMinute) {
      await _sleep(const Duration(minutes: 1) - now.difference(_sent.first));
      _sent.removeAt(0);
    }
    _sent.add(_clock());
  }

  Future<VtReport> _lookup(String sha256) async {
    final cached = _cache[sha256];
    if (cached != null) return cached;
    await _waitForSlot();
    final HttpResult res;
    try {
      res = await _fetch(Uri.https('www.virustotal.com', '/api/v3/files/$sha256'), headers: {'x-apikey': apiKey});
    } on Object catch (e) {
      throw VirusTotalException('Could not reach VirusTotal: $e');
    }
    final report = switch (res.status) {
      200 => _parse(sha256, res.body),
      404 => VtReport(sha256: sha256, found: false),
      401 || 403 => throw const VirusTotalException('VirusTotal rejected the API key. Check it in Settings.'),
      429 => throw const VirusTotalException('VirusTotal quota reached. Try again in a minute (or tomorrow).'),
      _ => throw VirusTotalException('VirusTotal answered with HTTP ${res.status}.'),
    };
    _cache[sha256] = report;
    return report;
  }

  static VtReport _parse(String sha256, String body) {
    try {
      final json = jsonDecode(body) as Map<String, Object?>;
      final attrs = (json['data'] as Map<String, Object?>?)?['attributes'] as Map<String, Object?>? ?? const {};
      final stats = attrs['last_analysis_stats'] as Map<String, Object?>? ?? const {};
      int n(String k) => stats[k] is int ? stats[k]! as int : 0;
      final classification = attrs['popular_threat_classification'] as Map<String, Object?>?;
      return VtReport(
        sha256: sha256,
        found: true,
        malicious: n('malicious'),
        suspicious: n('suspicious'),
        harmless: n('harmless'),
        undetected: n('undetected'),
        label: classification?['suggested_threat_label'] as String?,
        name: attrs['meaningful_name'] as String?,
      );
    } on Object {
      throw const VirusTotalException('VirusTotal sent an answer KillingTheRats could not read.');
    }
  }
}
