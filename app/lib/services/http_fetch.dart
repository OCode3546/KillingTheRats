import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Status code and body of an HTTP GET.
class HttpResult {
  const HttpResult(this.status, this.body);
  final int status;
  final String body;
}

/// The only way the app talks to web services (hash list downloads,
/// VirusTotal). Injectable so tests can check exactly what is sent.
typedef HttpFetch = Future<HttpResult> Function(Uri uri, {Map<String, String> headers});

/// GET with dart:io. Throws [IOException] / [TimeoutException] on network errors.
Future<HttpResult> ioFetch(Uri uri, {Map<String, String> headers = const {}}) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20)
    ..userAgent = 'KillingTheRats';
  try {
    final req = await client.getUrl(uri).timeout(const Duration(seconds: 30));
    headers.forEach(req.headers.set);
    final res = await req.close().timeout(const Duration(seconds: 30));
    final body = await res.transform(utf8.decoder).join().timeout(const Duration(minutes: 2));
    return HttpResult(res.statusCode, body);
  } finally {
    client.close(force: true);
  }
}
