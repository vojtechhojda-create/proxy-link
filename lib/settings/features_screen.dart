import 'dart:io';
import 'package:flutter/material.dart';
import '../design/proxy_button.dart';
import '../design/proxy_status.dart';
import '../design/proxy_switch.dart';
import '../design/proxy_theme.dart';
import '../design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../services.dart';
import 'feature_settings.dart';
import 'marketplace_screen.dart';

/// Nastavení > Funkce: zapínání a vypínání volitelných funkcí, Marketplace a režim služby na pozadí.
/// Vypnutá funkce se skryje z navigace a nepřijímá se; zapnout ji lze vždy tady.
class FeaturesScreen extends StatelessWidget {
  const FeaturesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = Services.of(context);
    final f = s.features;
    final tt = Theme.of(context).textTheme;
    final p = ProxyTheme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([f, s.background]),
          builder: (context, _) => ListView(padding: const EdgeInsets.all(ProxySpace.s16), children: [
            Text(l.featuresTitle, style: tt.headlineMedium),
            const SizedBox(height: ProxySpace.s16),
            ProxySwitchTile(label: l.featureSharing, value: f.sharingEnabled, onChanged: f.setSharing),
            ProxySwitchTile(label: l.featureMarketplace, value: f.marketplaceEnabled, onChanged: f.setMarketplace),
            if (f.marketplaceEnabled)
              Padding(
                padding: const EdgeInsets.only(bottom: ProxySpace.s8),
                child: ProxyButton(
                  label: l.marketplaceOpen,
                  icon: 'marketplace',
                  width: 220,
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MarketplaceScreen())),
                ),
              ),
            ProxySwitchTile(
              label: l.featureAutoUpdate,
              subtitle: l.featureAutoUpdateHint,
              value: f.autoUpdateCheck,
              onChanged: f.setAutoUpdateCheck,
            ),
            if (Platform.isAndroid) ...[
              const SizedBox(height: ProxySpace.s16),
              Text(l.backgroundMode, style: tt.titleMedium),
              const SizedBox(height: ProxySpace.s8),
              Wrap(spacing: ProxySpace.s8, runSpacing: ProxySpace.s8, children: [
                ProxyButton(
                  label: l.backgroundWhileConnected,
                  icon: f.backgroundMode == BackgroundMode.whileConnected ? 'accept' : null,
                  width: 240,
                  onPressed: () => f.setBackgroundMode(BackgroundMode.whileConnected),
                ),
                ProxyButton(
                  label: l.backgroundAuto,
                  icon: f.backgroundMode == BackgroundMode.auto ? 'accept' : null,
                  width: 240,
                  onPressed: () => f.setBackgroundMode(BackgroundMode.auto),
                ),
              ]),
              const SizedBox(height: ProxySpace.s8),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const ProxyStatusIcon(ProxyStatus.info, size: 20),
                const SizedBox(width: ProxySpace.s8),
                Expanded(
                  child: Text(
                    s.background.running ? l.backgroundRunning : l.backgroundHint,
                    style: tt.bodyMedium?.copyWith(color: p.accentText),
                  ),
                ),
              ]),
            ],
            const SizedBox(height: ProxySpace.s16),
            ProxyButton(label: l.buttonBack, icon: 'back', width: 180, onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    );
  }
}
