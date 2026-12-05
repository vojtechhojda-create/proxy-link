import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../app_info.dart';
import 'net_fetch.dart';

sealed class UpdateResult {
  const UpdateResult();
}

final class UpToDate extends UpdateResult {
  const UpToDate(this.version);
  final String version;
}

final class UpdateAvailable extends UpdateResult {
  const UpdateAvailable({required this.version, required this.pageUrl, this.apkUrl, this.sha256});
  final String version;
  final String pageUrl;
  final String? apkUrl;

  /// Kontrolní součet z přiloženého souboru .sha256, pokud je dostupný (jinak null).
  final String? sha256;
}

final class UpdateFailed extends UpdateResult {
  const UpdateFailed(this.reason);
  final String reason;
}

/// -1, 0, 1 podle porovnání verzí tvaru a.b.c; null, když tvar nesedí.
int? compareVersions(String a, String b) {
  final re = RegExp(r'^(\d{1,4})\.(\d{1,4})\.(\d{1,4})$');
  final ma = re.firstMatch(a), mb = re.firstMatch(b);
  if (ma == null || mb == null) return null;
  for (var i = 1; i <= 3; i++) {
    final c = int.parse(ma.group(i)!).compareTo(int.parse(mb.group(i)!));
    if (c != 0) return c < 0 ? -1 : 1;
  }
  return 0;
}

bool _trustedAssetUrl(String u) {
  final x = Uri.tryParse(u);
  return x != null && x.scheme == 'https' && (x.host == 'github.com' || x.host.endsWith('.githubusercontent.com'));
}

/// Kontrola aktualizací z GitHub Releases: jen oznámení a odkaz, nic se neinstaluje ani nestahuje.
/// Ověřuje tvar verze (vX.Y.Z), že odkaz míří na repozitář projektu, a kontrolní součet, pokud existuje.
class UpdateChecker {
  UpdateChecker({HttpGet? get, this.currentVersion = kAppVersion}) : _get = get ?? githubGet;
  final HttpGet _get;
  final String currentVersion;

  Future<UpdateResult> check() async {
    try {
      final body = await _get(Uri.parse(kReleasesApi));
      final j = jsonDecode(body);
      if (j is! Map<String, dynamic>) return const UpdateFailed('tvar odpovědi');
      final tag = j['tag_name'];
      if (tag is! String || !RegExp(r'^v\d{1,4}\.\d{1,4}\.\d{1,4}$').hasMatch(tag)) {
        return const UpdateFailed('neplatná verze vydání');
      }
      final version = tag.substring(1);
      final cmp = compareVersions(version, currentVersion);
      if (cmp == null) return const UpdateFailed('neplatná verze');
      if (cmp <= 0) return UpToDate(currentVersion);

      final page = j['html_url'];
      if (page is! String || !page.startsWith(kReleasesPagePrefix)) return const UpdateFailed('odkaz nepatří projektu');
      String? apk, shaUrl;
      for (final a in (j['assets'] is List ? j['assets'] as List : const [])) {
        if (a is! Map) continue;
        final name = a['name'], url = a['browser_download_url'];
        if (name is! String || url is! String || !_trustedAssetUrl(url)) continue;
        if (name == 'ProxyLink-$tag.apk') apk = url;
        if (name == 'ProxyLink-$tag.apk.sha256') shaUrl = url;
      }
      String? sha;
      if (shaUrl != null) {
        try {
          final m = RegExp(r'^([0-9a-fA-F]{64})\b').firstMatch((await _get(Uri.parse(shaUrl), maxBytes: 1024)).trim());
          sha = m?.group(1)?.toLowerCase();
        } catch (e) {
          if (kDebugMode) debugPrint('kontrolní součet se nepodařilo načíst');
        }
      }
      return UpdateAvailable(version: version, pageUrl: page, apkUrl: apk, sha256: sha);
    } on FormatException {
      return const UpdateFailed('neplatná odpověď');
    } catch (_) {
      return const UpdateFailed('síť');
    }
  }
}

/// Stav kontroly pro UI. Síť se používá jen při [check] (po akci uživatele, nebo po jeho zapnutí kontroly při startu).
class UpdateService extends ChangeNotifier {
  UpdateService([UpdateChecker? checker]) : _checker = checker ?? UpdateChecker();
  final UpdateChecker _checker;
  UpdateResult? last;
  bool busy = false;

  Future<void> check() async {
    if (busy) return;
    busy = true;
    notifyListeners();
    last = await _checker.check();
    busy = false;
    notifyListeners();
  }
}
