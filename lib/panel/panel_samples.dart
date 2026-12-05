import 'package:flutter/material.dart';
import '../design/proxy_icon.dart';
import '../design/proxy_button.dart';
import '../design/tokens.dart';
import '../l10n/app_localizations.dart';
import 'panel_controller.dart';
import 'panel_models.dart';
import 'panel_scope.dart';

/// Zkušební stavy panelu (ukázková data). Používá je náhled i testy.
List<(String, ProxyPanelData)> proxyPanelSamples(AppLocalizations l) {
  ProxyPanelData expired() => ProxyPanelData(
        kind: ProxyPanelKind.expired,
        title: l.panelTitleExpired,
        message: l.panelSampleExpired,
        closeLabel: l.panelClose,
      );
  ProxyPanelData request({ProxyPanelVisual visual = ProxyPanelVisual.none, String? message}) => ProxyPanelData(
        kind: ProxyPanelKind.request,
        title: l.panelTitleRequest,
        message: message ?? l.panelSampleRequest,
        preview: const ProxyIcon('file', size: 56),
        visual: visual,
        closeLabel: l.panelDeny,
        acceptLabel: l.buttonAccept,
        denyLabel: l.panelDeny,
        expiresIn: const Duration(seconds: 30),
        expired: expired(),
      );
  return [
    (l.panelSampleRequestLabel, request()),
    (l.panelSampleArrowRight, request(visual: ProxyPanelVisual.arrowRight, message: l.panelSampleTurnRight)),
    (l.panelSampleArrowLeft, request(visual: ProxyPanelVisual.arrowLeft, message: l.panelSampleTurnLeft)),
    (l.panelSampleScanning, request(visual: ProxyPanelVisual.scanning, message: l.panelSampleScanningText)),
    (l.panelTitleWarning,
        ProxyPanelData(kind: ProxyPanelKind.warning, title: l.panelTitleWarning, message: l.panelSampleWarning, closeLabel: l.panelClose)),
    (l.panelTitleFailed,
        ProxyPanelData(kind: ProxyPanelKind.failed, title: l.panelTitleFailed, message: l.panelSampleFailed, closeLabel: l.panelClose)),
    (l.panelTitleSuccess,
        ProxyPanelData(kind: ProxyPanelKind.success, title: l.panelTitleSuccess, message: l.panelSampleSuccess, closeLabel: l.panelClose)),
    (l.panelTitleExpired, expired()),
  ];
}

/// Náhled stavů panelu (zkušební obrazovka, v nastavení se nabízí jen v ladicím sestavení).
/// Zobrazuje poslední výsledek, aby šlo zkusit tlačítka, křížek i Zpět.
class ProxyPanelPreviewScreen extends StatefulWidget {
  const ProxyPanelPreviewScreen({super.key});
  @override
  State<ProxyPanelPreviewScreen> createState() => _ProxyPanelPreviewScreenState();
}

class _ProxyPanelPreviewScreenState extends State<ProxyPanelPreviewScreen> {
  String? _last;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final ProxyPanelController panel = ProxyPanelScope.of(context);
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(ProxySpace.s16), children: [
          Text(l.panelPreviewTitle, style: tt.headlineMedium),
          const SizedBox(height: ProxySpace.s16),
          for (final (label, data) in proxyPanelSamples(l))
            Padding(
              padding: const EdgeInsets.only(bottom: ProxySpace.s8),
              child: ProxyButton(
                label: label,
                width: double.infinity,
                onPressed: () async {
                  final r = await panel.show(data);
                  if (mounted) setState(() => _last = r.name);
                },
              ),
            ),
          if (_last != null) Text(l.panelLastResult(_last!), style: tt.bodyMedium),
          const SizedBox(height: ProxySpace.s16),
          ProxyButton(label: l.buttonBack, icon: 'back', width: 180, onPressed: () => Navigator.of(context).pop()),
        ]),
      ),
    );
  }
}
