import 'package:flutter/material.dart';
import '../design/proxy_icon.dart';
import '../design/proxy_theme.dart';
import 'panel_models.dart';

/// JEN VIZUÁL (nic nerozpoznává): animovaná šipka doprava a skenování.
/// Šipka doleva je zrcadlení šipky doprava (bez samostatné animace). Základem šipky je ikona `back`
/// (šipka doleva) převrácená vodorovně, nová ikona se nekreslila.
/// Při omezeném pohybu (MediaQuery.disableAnimations) se zobrazí statický snímek a animace neběží.
class ProxyPanelVisualView extends StatefulWidget {
  const ProxyPanelVisualView({super.key, required this.visual});
  final ProxyPanelVisual visual;

  @override
  State<ProxyPanelVisualView> createState() => _ProxyPanelVisualViewState();
}

class _ProxyPanelVisualViewState extends State<ProxyPanelVisualView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c
        ..stop()
        ..value = 0.5; // statický snímek
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.visual == ProxyPanelVisual.none) return const SizedBox.shrink();
    final accent = ProxyTheme.of(context).accent;
    // dekorativní prvek: význam nese text v panelu
    return ExcludeSemantics(
      child: SizedBox(
        height: 120,
        child: Center(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = Curves.easeInOut.transform(_c.value);
              switch (widget.visual) {
                case ProxyPanelVisual.scanning:
                  return CustomPaint(size: const Size(112, 112), painter: _ScanPainter(t, accent));
                case ProxyPanelVisual.arrowRight:
                  return _arrowRight(t);
                case ProxyPanelVisual.arrowLeft:
                  // zrcadlení celé šipky doprava, ne samostatná animace
                  return Transform.flip(key: const ValueKey('mirrored-arrow'), flipX: true, child: _arrowRight(t));
                case ProxyPanelVisual.none:
                  return const SizedBox.shrink();
              }
            },
          ),
        ),
      ),
    );
  }

  Widget _arrowRight(double t) => Transform.translate(
        offset: Offset((t - 0.5) * 24, 0),
        child: Transform.flip(flipX: true, child: const ProxyIcon('back', size: 64)),
      );
}

class _ScanPainter extends CustomPainter {
  _ScanPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const r = 14.0, l = 26.0;
    // čtyři rohové závorky rámečku
    for (final sx in [0.0, 1.0]) {
      for (final sy in [0.0, 1.0]) {
        final x = sx * s.width, y = sy * s.height;
        final dx = sx == 0 ? 1.0 : -1.0, dy = sy == 0 ? 1.0 : -1.0;
        final path = Path()
          ..moveTo(x + dx * l, y)
          ..lineTo(x + dx * r, y)
          ..arcToPoint(Offset(x, y + dy * r), radius: const Radius.circular(r), clockwise: (dx * dy) < 0)
          ..lineTo(x, y + dy * l);
        canvas.drawPath(path, p);
      }
    }
    // skenovací čára
    final y = 12 + (s.height - 24) * t;
    canvas.drawLine(Offset(14, y), Offset(s.width - 14, y), p..color = color.withValues(alpha: 0.85));
  }

  @override
  bool shouldRepaint(_ScanPainter o) => o.t != t || o.color != color;
}
