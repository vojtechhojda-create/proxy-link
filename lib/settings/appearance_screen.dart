import 'package:flutter/material.dart';
import '../design/proxy_button.dart';
import '../design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../services.dart';

/// Nastavení > Vzhled: jen motiv.
class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final a = Services.of(context).appearance;
    final names = {
      ProxyAccent.brand: l.themeBrand,
      ProxyAccent.granat: l.themeGranat,
      ProxyAccent.ocel: l.themeOcel,
      ProxyAccent.jantar: l.themeJantar,
    };
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: a,
          builder: (context, _) => ListView(padding: const EdgeInsets.all(ProxySpace.s16), children: [
            Text(l.appearanceTitle, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: ProxySpace.s16),
            Wrap(spacing: ProxySpace.s8, runSpacing: ProxySpace.s8, children: [
              for (final k in ProxyAccent.values)
                ProxyButton(
                  label: names[k]!,
                  icon: a.accent == k ? 'accept' : null,
                  width: 160,
                  onPressed: () => a.setAccent(k),
                ),
            ]),
            const SizedBox(height: ProxySpace.s16),
            ProxyButton(label: l.buttonBack, icon: 'back', width: 180, onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    );
  }
}
