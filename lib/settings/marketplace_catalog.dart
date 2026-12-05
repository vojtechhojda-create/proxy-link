import 'dart:convert';
import '../app_info.dart';
import 'net_fetch.dart';

class CatalogEntry {
  const CatalogEntry({required this.id, required this.name, required this.description, required this.version, required this.url});
  final String id, name, description, version, url;
}

String _clean(String s) => s.replaceAll(RegExp(r'[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2066-\u2069]'), '').trim();

/// Striktní čtení katalogu (jen čtení): max 100 kB a 50 položek, omezené délky, odkazy jen https na github.com.
/// Katalog je jen seznam k zobrazení; nic z něj se nestahuje ani nespouští.
List<CatalogEntry> parseCatalog(String body) {
  if (body.length > 100000) throw const FormatException('katalog je příliš velký');
  final j = jsonDecode(body);
  if (j is! Map<String, dynamic> || j['schema'] != 1 || j['items'] is! List) throw const FormatException('schéma');
  final items = j['items'] as List;
  if (items.length > 50) throw const FormatException('příliš mnoho položek');
  final out = <CatalogEntry>[];
  final ids = <String>{};
  for (final e in items) {
    if (e is! Map) throw const FormatException('položka');
    String field(String k, int max) {
      final v = e[k];
      if (v is! String) throw FormatException('pole $k');
      final c = _clean(v);
      if (c.isEmpty || c.length > max) throw FormatException('pole $k');
      return c;
    }

    final id = field('id', 40);
    if (!RegExp(r'^[a-z0-9-]+$').hasMatch(id) || !ids.add(id)) throw const FormatException('id');
    final version = field('version', 20);
    if (!RegExp(r'^\d{1,4}\.\d{1,4}\.\d{1,4}$').hasMatch(version)) throw const FormatException('verze');
    final url = field('url', 300);
    final u = Uri.tryParse(url);
    if (u == null || u.scheme != 'https' || u.host != 'github.com') throw const FormatException('odkaz');
    out.add(CatalogEntry(id: id, name: field('name', 60), description: field('description', 300), version: version, url: url));
  }
  return out;
}

class CatalogLoader {
  CatalogLoader({HttpGet? get}) : _get = get ?? githubGet;
  final HttpGet _get;

  Future<List<CatalogEntry>> load() async => parseCatalog(await _get(Uri.parse(kCatalogUrl), maxBytes: 100000));
}
