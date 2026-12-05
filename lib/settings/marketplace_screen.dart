import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../design/proxy_button.dart';
import '../design/proxy_status.dart';
import '../design/proxy_switch.dart';
import '../design/proxy_theme.dart';
import '../design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../services.dart';
import 'marketplace_catalog.dart';

/// Marketplace: vestavěné funkce (zapínají se a vypínají) a katalog z GitHubu jen ke čtení.
/// Síť se použije až po stisku "Načíst katalog". Nic se nestahuje ani nespouští, pluginy až ve fázi 9.
class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({super.key, CatalogLoader? loader}) : _loader = loader;
  final CatalogLoader? _loader;
  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> {
  late final CatalogLoader _loader = widget._loader ?? CatalogLoader();
  List<CatalogEntry>? _items;
  bool _busy = false, _failed = false;

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final r = await _loader.load();
      if (mounted) setState(() => _items = r);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = Services.of(context).features;
    final tt = Theme.of(context).textTheme;
    final p = ProxyTheme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: f,
          builder: (context, _) => ListView(padding: const EdgeInsets.all(ProxySpace.s16), children: [
            Text(l.marketplaceTitle, style: tt.headlineMedium),
            const SizedBox(height: ProxySpace.s16),
            Text(l.marketplaceBuiltIn, style: tt.titleMedium),
            ProxySwitchTile(label: l.featureSharing, value: f.sharingEnabled, onChanged: f.setSharing),
            const SizedBox(height: ProxySpace.s16),
            Text(l.marketplaceCatalog, style: tt.titleMedium),
            const SizedBox(height: ProxySpace.s4),
            Text(l.marketplaceReadOnly, style: tt.bodySmall),
            const SizedBox(height: ProxySpace.s8),
            ProxyButton(label: l.marketplaceLoad, icon: 'update', width: 220, onPressed: _busy ? null : _load),
            if (_failed)
              Padding(
                padding: const EdgeInsets.only(top: ProxySpace.s8),
                child: Row(children: [
                  const ProxyStatusIcon(ProxyStatus.warning),
                  const SizedBox(width: ProxySpace.s8),
                  Expanded(child: Text(l.marketplaceFailed, style: tt.bodyMedium?.copyWith(color: p.accentText))),
                ]),
              ),
            if (_items != null && _items!.isEmpty)
              Padding(padding: const EdgeInsets.only(top: ProxySpace.s8), child: Text(l.marketplaceEmpty, style: tt.bodyMedium)),
            for (final e in _items ?? const <CatalogEntry>[])
              Padding(
                padding: const EdgeInsets.only(top: ProxySpace.s12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${e.name} ${e.version}', style: tt.bodyLarge),
                  Text(e.description, style: tt.bodyMedium),
                  Text(e.url, style: tt.bodySmall),
                  const SizedBox(height: ProxySpace.s4),
                  ProxyButton(label: l.shareCopy, onPressed: () => Clipboard.setData(ClipboardData(text: e.url))),
                ]),
              ),
            const SizedBox(height: ProxySpace.s16),
            ProxyButton(label: l.buttonBack, icon: 'back', width: 180, onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    );
  }
}
