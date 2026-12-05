import 'package:flutter/material.dart';
import 'proxy_icon.dart';
import 'proxy_theme.dart';
import 'tokens.dart';

/// Jediný styl tlačítka v aplikaci (včetně "Odpojit"): tmavé pozadí surface-2,
/// obrys v akcentu, nikdy holý text. Dotykový cíl min. 48 dp.
/// [width] umožňuje širší tlačítko s pevnou šířkou.
class ProxyButton extends StatelessWidget {
  const ProxyButton({super.key, required this.label, required this.onPressed, this.icon, this.width});
  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final p = ProxyTheme.of(context);
    final enabled = onPressed != null;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ProxyRadius.r),
      side: BorderSide(color: enabled ? p.accent : ProxyColors.line, width: 1.5),
    );
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: ProxySpace.s16, vertical: ProxySpace.s12),
      child: Row(
        mainAxisSize: width == null ? MainAxisSize.min : MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            ProxyIcon(icon!, color: enabled ? p.accent : ProxyColors.textMuted),
            const SizedBox(width: ProxySpace.s8),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: enabled ? ProxyColors.text : ProxyColors.textMuted,
                  ),
            ),
          ),
        ],
      ),
    );
    final button = Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: ProxyColors.surface2,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kMinTouch, minWidth: kMinTouch),
            child: Center(widthFactor: width == null ? 1 : null, heightFactor: 1, child: content),
          ),
        ),
      ),
    );
    return width == null ? button : SizedBox(width: width, child: button);
  }
}
