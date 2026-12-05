import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../app_info.dart';

typedef HttpGet = Future<String> Function(Uri uri, {int maxBytes});

bool _hostAllowed(String h) =>
    h == 'api.github.com' || h == 'raw.githubusercontent.com' || h == 'github.com' || h.endsWith('.githubusercontent.com');

/// Jediný síťový přístup mimo místní síť: čtení z GitHubu (https, jen povolené domény, limit velikosti).
/// Volá se vždy až po akci uživatele (nebo po jeho výslovném zapnutí kontroly při startu).
Future<String> githubGet(Uri uri, {int maxBytes = 256 * 1024}) async {
  if (uri.scheme != 'https' || !_hostAllowed(uri.host)) throw const FormatException('adresa není povolena');
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client.getUrl(uri).timeout(const Duration(seconds: 10));
    req.headers.set(HttpHeaders.userAgentHeader, 'ProxyLink/$kAppVersion');
    req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json, application/json, text/plain');
    final res = await req.close().timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw HttpException('stav ${res.statusCode}');
    if (!_hostAllowed(res.redirects.isEmpty ? uri.host : res.redirects.last.location.host)) {
      throw const FormatException('přesměrování na nepovolenou adresu');
    }
    final bytes = <int>[];
    await for (final chunk in res.timeout(const Duration(seconds: 15))) {
      bytes.addAll(chunk);
      if (bytes.length > maxBytes) throw const FormatException('odpověď je příliš velká');
    }
    return utf8.decode(bytes);
  } finally {
    client.close(force: true);
  }
}
