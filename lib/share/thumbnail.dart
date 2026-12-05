import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'share_limits.dart';

/// Malý náhled (png, max 160 px) z vlastního obrázku odesílatele; null, když se nepovede nebo je velký.
Future<Uint8List?> makeThumbnail(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 160);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    final out = data?.buffer.asUint8List();
    return out != null && out.length <= ShareLimits.maxPreviewBytes ? out : null;
  } catch (_) {
    return null;
  }
}

/// Opatrné vykreslení náhledu z nedůvěryhodných dat: jen png, malá velikost, dekódování se zmenšením,
/// při jakékoli chybě se zobrazí náhradní prvek.
class SafePreview extends StatelessWidget {
  const SafePreview({super.key, required this.bytes, required this.fallback, this.size = 120});
  final Uint8List? bytes;
  final Widget fallback;
  final double size;

  static bool looksLikePng(Uint8List b) =>
      b.length > 8 && b.length <= ShareLimits.maxPreviewBytes &&
      b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47 && b[4] == 0x0D && b[5] == 0x0A && b[6] == 0x1A && b[7] == 0x0A;

  @override
  Widget build(BuildContext context) {
    final b = bytes;
    if (b == null || !looksLikePng(b)) return fallback;
    return SizedBox(
      width: size,
      height: size,
      child: Image.memory(b, cacheWidth: 160, fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, __, ___) => fallback),
    );
  }
}
