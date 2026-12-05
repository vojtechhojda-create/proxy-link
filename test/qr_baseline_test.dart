import 'dart:math';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:proxylink/qr/connection_payload.dart';
import 'package:proxylink/qr/qr_decoder.dart';
import 'package:proxylink/qr/qr_matrix.dart';

/// Diagnostika: obyčejný černobílý QR bez stylu a bez vykreslování ve Flutteru, s pevným obsahem.
/// Odliší chybu dekodéru nebo generátoru matice od chyby stylizovaného vykreslení.
Uint8List _plain(QrMatrix m, int ppm) {
  const quiet = 4;
  final side = (m.size + 2 * quiet) * ppm;
  final out = Uint8List(side * side)..fillRange(0, side * side, 255);
  for (var r = 0; r < m.size; r++) {
    for (var c = 0; c < m.size; c++) {
      if (!m.modules[r][c]) continue;
      final x0 = (c + quiet) * ppm;
      for (var y = (r + quiet) * ppm; y < (r + quiet + 1) * ppm; y++) {
        out.fillRange(y * side + x0, y * side + x0 + ppm, 0);
      }
    }
  }
  return out;
}

void main() {
  test('krátký text: obyčejný QR se dekóduje', () {
    final m = QrMatrix.fromData('HELLO WORLD 123');
    final side = (m.size + 8) * 8;
    expect(decodeQrLuma(_plain(m, 8), side, side), 'HELLO WORLD 123');
  });

  test('obsah spojení: 20 pevných semínek, obyčejný QR', () {
    var ok = 0;
    final versions = <int>{};
    final failed = <int>[];
    for (var seed = 0; seed < 20; seed++) {
      final payload = ConnectionPayload.generate(
        deviceCode: 'DEVTEST01',
        fingerprint: 'A' * 52,
        host: '192.168.100.200',
        port: 47631,
        now: DateTime.utc(2026, 12, 5, 12),
        random: Random(seed),
      ).encode();
      final m = QrMatrix.fromData(payload);
      versions.add(m.version);
      final side = (m.size + 8) * 8;
      if (decodeQrLuma(_plain(m, 8), side, side) == payload) {
        ok++;
      } else {
        failed.add(seed);
      }
    }
    // ignore: avoid_print
    print('obyčejný QR, obsah spojení (použité verze $versions): $ok/20, selhala semínka: $failed');
    expect(ok, 20);
  });
}
