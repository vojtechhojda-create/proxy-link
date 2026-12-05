import 'package:flutter/widgets.dart';
import 'proxy_icon.dart';

enum ProxyStatus { success, error, info, warning }

/// Stavy se rozlišují tvarem (fajfka, křížek, i, trojúhelník), ne jen barvou.
/// Krátká animace při zobrazení (zvětšení a prolnutí, 220 ms) se při zapnutém "reduce motion"
/// (MediaQuery.disableAnimations) přeskočí. Konkrétní podoba animace fajfky a křížku podle
/// dokumentu LAB se doplní, až bude LAB k dispozici; tohle je obecné řešení bez LAB.
class ProxyStatusIcon extends StatelessWidget {
  const ProxyStatusIcon(this.status, {super.key, this.size = 24, this.semanticLabel});
  final ProxyStatus status;
  final double size;
  final String? semanticLabel;

  static const _names = {
    ProxyStatus.success: 'accept',
    ProxyStatus.error: 'reject',
    ProxyStatus.info: 'about',
    ProxyStatus.warning: 'warning',
  };

  @override
  Widget build(BuildContext context) {
    final icon = ProxyIcon(_names[status]!, size: size, semanticLabel: semanticLabel);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return icon;
    return TweenAnimationBuilder<double>(
      key: ValueKey(status),
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: v, child: child)),
      child: icon,
    );
  }
}
