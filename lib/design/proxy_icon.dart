import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'proxy_theme.dart';

/// Ikona ze sady assets/icons (ic_<name>.svg), vybarvená akcentem.
/// Ikony se nepřekreslují a nemají stíny ani výplně.
class ProxyIcon extends StatelessWidget {
  const ProxyIcon(this.name, {super.key, this.size = 24, this.color, this.semanticLabel});
  final String name;
  final double size;
  final Color? color;
  final String? semanticLabel;

  /// ic_warning je návrh k posouzení a leží zatím odděleně.
  static String assetFor(String name) =>
      name == 'warning' ? 'assets/proposed/ic_warning.svg' : 'assets/icons/ic_$name.svg';

  @override
  Widget build(BuildContext context) {
    final c = color ?? ProxyTheme.of(context).accent;
    return SvgPicture.asset(
      assetFor(name),
      width: size,
      height: size,
      semanticsLabel: semanticLabel,
      theme: SvgTheme(currentColor: c),
    );
  }
}
