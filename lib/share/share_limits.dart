import 'dart:convert';

/// Limity a čištění nedůvěryhodného vstupu pro sdílení.
abstract final class ShareLimits {
  static const int maxFileBytes = 25 * 1024 * 1024;
  static const int maxTextChars = 8192;
  static const int maxQrTextBytes = 160; // qr nese jen malý obsah; větší se do něj nevejde spolehlivě
  static const int chunkBytes = 32 * 1024; // base64 ~ 43,7 kB, vejde se do rámce 65 535 B
  static const int maxPreviewBytes = 40000;
  static const Duration offerTimeout = Duration(seconds: 60);
  static const Duration chunkTimeout = Duration(seconds: 20);
  static const Duration resultTimeout = Duration(seconds: 30);

  /// Přípony, které se nikdy nepřijmou (spustitelné a skriptové soubory).
  static const Set<String> blockedExtensions = {
    'apk', 'aab', 'xapk', 'exe', 'msi', 'bat', 'cmd', 'com', 'scr', 'pif', 'js', 'jse', 'vbs', 'vbe',
    'wsf', 'ps1', 'psm1', 'sh', 'jar', 'dll', 'lnk', 'reg', 'hta', 'cpl', 'dmg', 'pkg', 'app',
  };

  static const _reserved = {
    'con', 'prn', 'aux', 'nul', 'com1', 'com2', 'com3', 'com4', 'com5', 'com6', 'com7', 'com8', 'com9',
    'lpt1', 'lpt2', 'lpt3', 'lpt4', 'lpt5', 'lpt6', 'lpt7', 'lpt8', 'lpt9',
  };

  /// Název souboru bez cesty, řídicích a nebezpečných znaků (path traversal), max 100 znaků.
  static String sanitizeFileName(String raw) {
    var n = raw.split(RegExp(r'[\\/]')).last;
    n = n.replaceAll(RegExp(r'[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2066-\u2069<>:"|?*]'), '_');
    n = n.replaceAll(RegExp(r'^[.\s]+|[.\s]+$'), '');
    if (n.isEmpty) return 'soubor';
    final dot = n.lastIndexOf('.');
    var base = dot > 0 ? n.substring(0, dot) : n;
    final ext = dot > 0 ? n.substring(dot) : '';
    if (_reserved.contains(base.toLowerCase())) base = '_$base';
    if (base.length + ext.length > 100) base = base.substring(0, 100 - ext.length > 1 ? 100 - ext.length : 1);
    return '$base$ext';
  }

  static bool isBlockedName(String name) {
    final i = name.lastIndexOf('.');
    // zachytí i "foo.exe.txt" nebo "foo.exe " tím, že kontroluje všechny přípony v názvu
    final parts = name.toLowerCase().split('.');
    if (i < 0) return false;
    return parts.skip(1).any((p) => blockedExtensions.contains(p.trim()));
  }

  /// Jen http a https odkazy bez mezer; nic se neotvírá automaticky.
  static bool isAllowedUrl(String s) {
    if (s.length > 2048 || RegExp(r'\s').hasMatch(s)) return false;
    final u = Uri.tryParse(s);
    return u != null && (u.scheme == 'http' || u.scheme == 'https') && u.host.isNotEmpty;
  }

  static bool fitsQr(String text) => utf8.encode(text).length <= maxQrTextBytes;
}
