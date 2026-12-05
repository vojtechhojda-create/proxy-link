import 'dart:typed_data';
import 'package:qr/qr.dart';
import 'qr_decoder.dart';

/// Matice modulů qr s korekcí chyb H. Jediné místo, které závisí na balíčku `qr`.
class QrMatrix {
  QrMatrix._(this.size, this.modules, this.version);
  final int size;
  final List<List<bool>> modules;
  final int version;

  /// Matice se ověří STEJNÝM dekodérem, který používá scanner aplikace. Měření ukázalo, že některé
  /// obsahy se při automaticky zvolené verzi nepřečtou ani v ideálním obrazu (asi 1 z 4). Pak se
  /// zkusí větší verze (jiné rozložení bloků a výběr masky). Když se nepřečte žádná, vrátí se první.
  factory QrMatrix.fromData(String data) {
    final first = _fromCode(QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.H));
    if (first._reads(data)) return first;
    for (var v = first.version + 1; v <= first.version + 3 && v <= 40; v++) {
      try {
        final m = _fromCode(QrCode(v, QrErrorCorrectLevel.H)..addData(data));
        if (m._reads(data)) return m;
      } catch (_) {
        // obsah se do této verze nevejde nebo ji balíček nepodporuje, zkusí se další
      }
    }
    return first;
  }

  static QrMatrix _fromCode(QrCode code) {
    final img = QrImage(code);
    final n = img.moduleCount;
    return QrMatrix._(
      n,
      List.generate(n, (r) => List.generate(n, (c) => img.isDark(r, c), growable: false), growable: false),
      code.typeNumber,
    );
  }

  /// Obyčejný černobílý obraz (8 px na modul, okolí 4 moduly) a pokus o dekódování.
  bool _reads(String data) {
    const ppm = 8, quiet = 4;
    final side = (size + 2 * quiet) * ppm;
    final luma = Uint8List(side * side)..fillRange(0, side * side, 255);
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (!modules[r][c]) continue;
        final x0 = (c + quiet) * ppm;
        for (var y = (r + quiet) * ppm; y < (r + quiet + 1) * ppm; y++) {
          luma.fillRange(y * side + x0, y * side + x0 + ppm, 0);
        }
      }
    }
    return decodeQrLuma(luma, side, side) == data;
  }
}
