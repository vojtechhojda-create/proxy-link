import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../panel/panel_samples.dart';
import '../design/proxy_button.dart';
import '../design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../security/security_screen.dart';
import 'about_screen.dart';
import 'appearance_screen.dart';
import 'features_screen.dart';

/// Nastavení má jen čtyři kategorie: Funkce, Vzhled, Zabezpečení, O aplikaci.
/// (Kontrola zabezpečení tu není, běží automaticky při každém připojení.)
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    void open(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(ProxySpace.s16), children: [
          Text(l.settingsTitle, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: ProxySpace.s16),
          for (final e in [
            ('features', l.settingsFeatures, const FeaturesScreen()),
            ('appearance', l.settingsAppearance, const AppearanceScreen()),
            ('security', l.settingsSecurity, const SecurityScreen()),
            ('about', l.settingsAbout, const AboutScreen()),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: ProxySpace.s12),
              child: ProxyButton(label: e.$2, icon: e.$1, width: double.infinity, onPressed: () => open(e.$3)),
            ),
          // jen v ladicím sestavení; v release se nenabízí
          if (kDebugMode)
            ProxyButton(label: l.panelPreviewTitle, width: double.infinity, onPressed: () => open(const ProxyPanelPreviewScreen())),
        ]),
      ),
    );
  }
}
