import 'dart:convert';
import 'share_limits.dart';

/// Malý obsah (text, odkaz) předaný přímo v qr, bez připojení. QR NENÍ šifrované:
/// kdo ho vidí, přečte obsah. Formát: PLSHARE1:<T|U>:<base64url bez výplně>
class QrShareContent {
  const QrShareContent(this.isLink, this.text);
  final bool isLink;
  final String text;

  static const prefix = 'PLSHARE1';

  String encode() {
    if (!ShareLimits.fitsQr(text)) throw ArgumentError('příliš dlouhý obsah pro qr');
    return '$prefix:${isLink ? 'U' : 'T'}:${base64Url.encode(utf8.encode(text)).replaceAll('=', '')}';
  }

  /// Striktní parser; null = není to platný obsah pro sdílení.
  static QrShareContent? tryParse(String raw) {
    if (raw.length > 400) return null;
    final p = raw.split(':');
    if (p.length != 3 || p[0] != prefix || (p[1] != 'T' && p[1] != 'U')) return null;
    if (!RegExp(r'^[A-Za-z0-9_-]{1,300}$').hasMatch(p[2])) return null;
    try {
      final bytes = base64Url.decode(base64Url.normalize(p[2]));
      if (bytes.length > ShareLimits.maxQrTextBytes) return null;
      final text = utf8.decode(bytes, allowMalformed: false);
      final isLink = p[1] == 'U';
      if (isLink && !ShareLimits.isAllowedUrl(text)) return null;
      if (text.isEmpty) return null;
      return QrShareContent(isLink, text);
    } catch (_) {
      return null;
    }
  }
}
