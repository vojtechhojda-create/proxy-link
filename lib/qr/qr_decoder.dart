import 'dart:typed_data';
import 'package:zxing2/qrcode.dart';

/// Dekodér qr z jasové roviny (8 bit, řádek po řádku, bez paddingu).
/// Jeden dekodér (zxing2) pro scanner i pro ověření generátoru v testech.
/// Zkouší běžný i inverzní obraz (tmavá karta).
String? decodeQrLuma(Uint8List luma, int width, int height) =>
    _attempt(luma, width, height, false) ?? _attempt(luma, width, height, true);

String? _attempt(Uint8List luma, int width, int height, bool invert) {
  final px = Int32List(width * height);
  for (var i = 0; i < px.length; i++) {
    final g = invert ? 255 - luma[i] : luma[i];
    px[i] = 0xFF000000 | (g << 16) | (g << 8) | g;
  }
  try {
    final bitmap = BinaryBitmap(HybridBinarizer(RGBLuminanceSource(width, height, px)));
    return QRCodeReader().decode(bitmap).text;
  } catch (_) {
    return null; // nenalezeno, chybný formát nebo kontrolní součet
  }
}
