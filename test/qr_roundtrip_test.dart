import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proxylink/design/tokens.dart';
import 'package:proxylink/qr/connection_payload.dart';
import 'package:proxylink/qr/proxy_qr_painter.dart';
import 'package:proxylink/qr/qr_decoder.dart';
import 'package:proxylink/qr/qr_matrix.dart';
import 'package:proxylink/qr/qr_style.dart';

/// Ověření generátoru STEJNÝM dekodérem, který používá scanner aplikace (zxing2).
/// Jeden úspěšný pokus nestačí: styl × velikost (px/modul) × lehké rozmazání × motiv.
/// Výsledek každého stylu se vypíše; výchozí styl (kQrStyleDefault) musí projít vždy.
const _sizes = [8, 10, 12, 14, 16, 20, 24, 28, 32];

/// Snímek z kamery má řádově 480-1080 px, qr verze 12-13 tam zabere kolem 5-15 px na modul.
/// Větší velikosti se jen měří a vypisují: dekodér zxing (HybridBinarizer, bloky 8x8 px) si s obřími
/// moduly a rozmazáním neporadí, ale takový obraz kamera nedodá. O úspěchu testu rozhoduje jen rozsah do tohoto limitu.
const _realisticMaxPpm = 20;

Future<Uint8List> _luma(QrMatrix m, ProxyQrStyle style, ProxyQrCardTheme theme, Color accent, int ppm, double blur) async {
  final total = m.size + 2 * ProxyQrPainter.quietZone;
  const margin = 2; // okolí karty, jako v aplikaci
  final side = (total + 2 * margin) * ppm;
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  canvas.drawRect(Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()), Paint()..color = ProxyColors.bg);
  canvas.translate(margin * ppm.toDouble(), margin * ppm.toDouble());
  ProxyQrPainter(matrix: m, accent: accent, style: style, cardTheme: theme)
      .paint(canvas, Size.square(total * ppm.toDouble()));
  var img = await rec.endRecording().toImage(side, side);
  if (blur > 0) {
    final r2 = ui.PictureRecorder();
    final c2 = Canvas(r2);
    c2.drawImage(img, Offset.zero, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: blur * ppm, sigmaY: blur * ppm));
    img = await r2.endRecording().toImage(side, side);
  }
  final bd = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final out = Uint8List(side * side);
  for (var i = 0; i < out.length; i++) {
    final r = bd.getUint8(i * 4), g = bd.getUint8(i * 4 + 1), b = bd.getUint8(i * 4 + 2);
    out[i] = (0.299 * r + 0.587 * g + 0.114 * b).round();
  }
  return out;
}

void main() {
  final payload = ConnectionPayload.generate(deviceCode: 'DEVTEST01', fingerprint: 'A' * 52, host: '192.168.100.200', port: 47631).encode();

  for (final theme in ProxyQrCardTheme.values) {
    for (final style in ProxyQrStyle.values) {
      testWidgets('qr ${style.name} / ${theme.name}', (tester) async {
        await tester.runAsync(() async {
          final m = QrMatrix.fromData(payload);
          var ok = 0, all = 0, okReal = 0, allReal = 0;
          final failed = <String>[];
          for (final acc in kAccentTokens.values) {
            for (final ppm in _sizes) {
              for (final blur in const [0.0, 0.15]) {
                all++;
                final real = ppm <= _realisticMaxPpm;
                if (real) allReal++;
                final side = (m.size + 2 * ProxyQrPainter.quietZone + 4) * ppm;
                final luma = await _luma(m, style, theme, acc.accent, ppm, blur);
                final text = decodeQrLuma(luma, side, side);
                if (text == payload) {
                  ok++;
                  if (real) okReal++;
                } else {
                  failed.add('${ppm}px blur=$blur');
                }
              }
            }
          }
          // ignore: avoid_print
          print('QR ${style.name}/${theme.name}: $ok/$all, do $_realisticMaxPpm px/modul: $okReal/$allReal (verze ${m.version}) selhalo: ${failed.take(8).join(', ')}');
          if (style == kQrStyleDefault && (theme == ProxyQrCardTheme.light || kOfferDarkQrCard)) {
            expect(okReal, allReal, reason: 'výchozí styl musí dekódovat ve všech realistických velikostech (do $_realisticMaxPpm px/modul)');
          }
        });
      });
    }
  }
}
