import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design/proxy_theme.dart';
import '../design/tokens.dart';
import 'qr_matrix.dart';
import 'qr_style.dart';

/// Vykreslí qr podle zadání: kulaté tečky, čtyři stejné rohové čtverce 7x7
/// (prstenec 1, mezera 1, jádro 3x3), pravý dolní nese logo. Bez textu na kartě.
/// Geometrie odpovídá scripts/qr_experiment.py.
class ProxyQrPainter extends CustomPainter {
  ProxyQrPainter({
    required this.matrix,
    required this.accent,
    this.style = kQrStyleDefault,
    this.cardTheme = ProxyQrCardTheme.light,
  });

  final QrMatrix matrix;
  final Color accent;
  final ProxyQrStyle style;
  final ProxyQrCardTheme cardTheme;

  static const int quietZone = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final n = matrix.size;
    final total = n + 2 * quietZone;
    final m = size.shortestSide / total;
    final light = cardTheme == ProxyQrCardTheme.light;
    final cardColor = light ? ProxyColors.text : ProxyColors.surface;
    final dotColor = light ? ProxyColors.bg : ProxyColors.text;
    const coreColor = ProxyColors.text;
    final logoColor = light ? accent : darkenForContrast(accent, coreColor);
    final o = quietZone * m;

    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & Size.square(m * total), const Radius.circular(ProxyRadius.r)),
      Paint()..color = cardColor,
    );

    final finders = <math.Point<int>>[math.Point(0, 0), math.Point(n - 7, 0), math.Point(0, n - 7)];
    final logoPos = math.Point(n - 7, n - 7);
    bool inSq(int x, int y, math.Point<int> p) => x >= p.x && x < p.x + 7 && y >= p.y && y < p.y + 7;

    final dots = Path();
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (!matrix.modules[y][x]) continue;
        if (inSq(x, y, logoPos) || finders.any((p) => inSq(x, y, p))) continue;
        final r = Rect.fromLTWH(o + x * m, o + y * m, m, m);
        if (style.squareDots) {
          dots.addRRect(RRect.fromRectAndRadius(r, Radius.circular(0.3 * m)));
        } else {
          dots.addOval(r); // kruh s poloměrem 0,5 modulu, sousední tečky se dotýkají
        }
      }
    }
    canvas.drawPath(dots, Paint()..color = dotColor..isAntiAlias = true);

    RRect rr(double x, double y, double w, double rad) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, w), Radius.circular(rad * m));

    void finder(math.Point<int> p, bool withLogo) {
      final x = o + p.x * m, y = o + p.y * m;
      final ring = Path()
        ..fillType = PathFillType.evenOdd
        ..addRRect(rr(x, y, 7 * m, style.outer))
        ..addRRect(rr(x + m, y + m, 5 * m, style.ring));
      canvas.drawPath(ring, Paint()..color = dotColor..isAntiAlias = true);
      final core = rr(x + 2 * m, y + 2 * m, 3 * m, style.core);
      canvas.drawRRect(core, Paint()..color = withLogo ? coreColor : dotColor..isAntiAlias = true);
      if (withLogo) _paintLogo(canvas, Offset(x + 3.5 * m, y + 3.5 * m), 2.7 * m, logoColor);
    }

    for (final p in finders) {
      finder(p, false);
    }
    finder(logoPos, true);
  }

  /// Logo pro qr: dvě C a můstek, kulatá zakončení. Předloha: assets/logos/logo_mark_*.svg
  /// (viewBox 100, tah 5,5). Zde překresleno s kulatými konci; v ikoně aplikace se nepřekresluje.
  void _paintLogo(Canvas canvas, Offset center, double width, Color color) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(width / 50);
    canvas.translate(-50, -50);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    const r = 10.25;
    final left = Path()
      ..moveTo(45, 39.75)
      ..lineTo(38, 39.75)
      ..arcTo(Rect.fromCircle(center: const Offset(38, 50), radius: r), -math.pi / 2, -math.pi, false)
      ..lineTo(45, 60.25);
    final right = Path()
      ..moveTo(55, 39.75)
      ..lineTo(62, 39.75)
      ..arcTo(Rect.fromCircle(center: const Offset(62, 50), radius: r), -math.pi / 2, math.pi, false)
      ..lineTo(55, 60.25);
    final bridge = Path()
      ..moveTo(42.25, 50)
      ..lineTo(57.75, 50);
    canvas.drawPath(left, paint);
    canvas.drawPath(right, paint);
    canvas.drawPath(bridge, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ProxyQrPainter old) =>
      !identical(old.matrix, matrix) || old.accent != accent || old.style != style || old.cardTheme != cardTheme;
}

/// Karta s qr (zaoblené rohy, bez titulku). [semanticLabel] předává volající z řetězců.
class ProxyQrCard extends StatelessWidget {
  const ProxyQrCard({
    super.key,
    required this.matrix,
    required this.semanticLabel,
    this.style = kQrStyleDefault,
    this.cardTheme = ProxyQrCardTheme.light,
  });

  final QrMatrix matrix;
  final String semanticLabel;
  final ProxyQrStyle style;
  final ProxyQrCardTheme cardTheme;

  @override
  Widget build(BuildContext context) {
    final accent = ProxyTheme.of(context).accent;
    return Semantics(
      image: true,
      label: semanticLabel,
      child: RepaintBoundary(
        child: AspectRatio(
          aspectRatio: 1,
          child: CustomPaint(
            painter: ProxyQrPainter(matrix: matrix, accent: accent, style: style, cardTheme: cardTheme),
          ),
        ),
      ),
    );
  }
}
