import 'package:flutter/material.dart';
import 'design/proxy_icon.dart';
import 'design/proxy_theme.dart';
import 'design/tokens.dart';
import 'l10n/app_localizations.dart';
import 'pairing/connection_screen.dart';
import 'services.dart';
import 'settings/settings_screen.dart';
import 'share/share_screen.dart';

/// Hlavní navigace: Připojení, Sdílení, Nastavení. Vypnutá funkce (sdílení) se z navigace skryje;
/// zapnout ji lze v Nastavení > Funkce.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

enum _Tab { connection, share, settings }

class _HomeShellState extends State<HomeShell> {
  _Tab _tab = _Tab.connection;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = Services.of(context);
    final p = ProxyTheme.of(context);
    return ListenableBuilder(
      listenable: s.features,
      builder: (context, _) {
        final tabs = [_Tab.connection, if (s.features.sharingEnabled) _Tab.share, _Tab.settings];
        final current = tabs.contains(_tab) ? _tab : _Tab.connection;
        final index = tabs.indexOf(current);
        String label(_Tab t) => switch (t) {
              _Tab.connection => l.tabConnection,
              _Tab.share => l.tabShare,
              _Tab.settings => l.tabSettings,
            };
        String icon(_Tab t) => switch (t) { _Tab.connection => 'connected', _Tab.share => 'share', _Tab.settings => 'settings' };
        return Scaffold(
          body: IndexedStack(
            index: index,
            children: [
              for (final t in tabs)
                switch (t) {
                  _Tab.connection => const ConnectionScreen(showBack: false),
                  _Tab.share => const ShareScreen(showBack: false),
                  _Tab.settings => const SettingsScreen(),
                },
            ],
          ),
          bottomNavigationBar: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: ProxyColors.surface,
              indicatorColor: ProxyColors.surface2,
              indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ProxyRadius.r)),
              labelTextStyle: WidgetStatePropertyAll(Theme.of(context).textTheme.bodySmall?.copyWith(color: ProxyColors.text)),
            ),
            child: NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (i) => setState(() => _tab = tabs[i]),
              destinations: [
                for (final t in tabs)
                  NavigationDestination(
                    icon: ProxyIcon(icon(t), color: ProxyColors.textMuted),
                    selectedIcon: ProxyIcon(icon(t), color: p.accent),
                    label: label(t),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
