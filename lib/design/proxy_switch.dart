import 'package:flutter/material.dart';
import 'proxy_theme.dart';
import 'tokens.dart';

/// Přepínač s popiskem. Vždy odpovídá skutečnému stavu (žádné falešné přepínače);
/// nedostupnou volbu předá volající jako [onChanged] = null.
class ProxySwitchTile extends StatelessWidget {
  const ProxySwitchTile({super.key, required this.label, required this.value, required this.onChanged, this.subtitle});
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = ProxyTheme.of(context);
    final tt = Theme.of(context).textTheme;
    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      label: label,
      excludeSemantics: true,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kMinTouch),
        child: InkWell(
          onTap: onChanged == null ? null : () => onChanged!(!value),
          borderRadius: BorderRadius.circular(ProxyRadius.r),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: ProxySpace.s8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: tt.bodyLarge?.copyWith(color: onChanged == null ? ProxyColors.textMuted : ProxyColors.text)),
                  if (subtitle != null) Text(subtitle!, style: tt.bodySmall),
                ]),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? ProxyColors.bg : ProxyColors.textMuted),
                trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.accent : ProxyColors.surface2),
                trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.accent : ProxyColors.line),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
