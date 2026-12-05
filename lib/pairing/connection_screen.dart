import 'package:flutter/material.dart';
import '../design/proxy_button.dart';
import '../design/proxy_status.dart';
import '../design/proxy_theme.dart';
import '../design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../qr/connection_payload.dart';
import '../qr/proxy_qr_painter.dart';
import '../qr/qr_matrix.dart';
import '../qr/scanner_screen.dart';
import 'pairing_controller.dart';
import '../services.dart';

/// Obrazovka připojení (fáze 3): tlačítka Vygenerovat a Naskenovat, po připojení vedle nich Odpojit.
class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({super.key, this.showBack = true});
  final bool showBack;
  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen> {
  String? _matrixFor;
  QrMatrix? _matrix;

  QrMatrix _matrixOf(String data) {
    if (_matrixFor != data) {
      _matrixFor = data;
      _matrix = QrMatrix.fromData(data);
    }
    return _matrix!;
  }

  Future<void> _scan(PairingController c) async {
    final r = await Navigator.of(context).push<Object>(MaterialPageRoute(builder: (_) => const ScannerScreen()));
    if (r is ConnectionPayload) await c.scan(r);
  }

  String _failureText(AppLocalizations l, PairingFailure f) => switch (f) {
        PairingFailure.blocked => l.pairingBlocked,
        PairingFailure.unavailable => l.pairingUnavailable,
        PairingFailure.noNetwork => l.pairingNoNetwork,
        PairingFailure.unreachable => l.pairingUnreachable,
        PairingFailure.fingerprint => l.pairingFingerprint,
        PairingFailure.locked => l.pairingLocked,
        PairingFailure.expired => l.scanExpired,
        PairingFailure.rejected => l.pairingRejected,
        PairingFailure.timeout => l.pairingTimeout,
        _ => l.pairingError,
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tt = Theme.of(context).textTheme;
    final p = ProxyTheme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Builder(
          builder: (context) {
            final c = Services.of(context).pairing;
            return ListenableBuilder(
              listenable: c,
              builder: (context, _) {
                final active = c.activeDevices;
                final qr = c.qr;
                Widget status(ProxyStatus s, String text) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: ProxySpace.s8),
                      child: Row(children: [
                        ProxyStatusIcon(s),
                        const SizedBox(width: ProxySpace.s8),
                        Flexible(child: Text(text, style: tt.bodyLarge?.copyWith(color: p.accentText))),
                      ]),
                    );
                return ListView(padding: const EdgeInsets.all(ProxySpace.s16), children: [
                  if (c.phase == PairingPhase.showingQr && qr != null)
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 360),
                        child: ProxyQrCard(matrix: _matrixOf(qr.payload.encode()), semanticLabel: l.qrSemantics),
                      ),
                    ),
                  if (c.phase == PairingPhase.awaitingConfirmation) ...[
                    status(ProxyStatus.info, l.pairingConfirmBody(c.peerName ?? '?')),
                    Row(children: [
                      Expanded(child: ProxyButton(label: l.buttonAccept, icon: 'accept', onPressed: () => c.decide(true))),
                      const SizedBox(width: ProxySpace.s8),
                      Expanded(child: ProxyButton(label: l.buttonReject, icon: 'reject', onPressed: () => c.decide(false))),
                    ]),
                  ],
                  if (c.phase == PairingPhase.connecting || c.phase == PairingPhase.awaitingPeer)
                    status(ProxyStatus.info, l.pairingConnecting),
                  if (c.phase == PairingPhase.paired)
                    status(ProxyStatus.success, l.pairingConnected(active.isNotEmpty ? active.last.name : '')),
                  if (c.phase == PairingPhase.failed) status(ProxyStatus.warning, _failureText(l, c.failure)),
                  if (c.failure == PairingFailure.locked && c.phase == PairingPhase.showingQr)
                    status(ProxyStatus.warning, l.pairingLocked),
                  if (c.hasPendingUnpair) status(ProxyStatus.info, l.pairingWaitingUnpair),
                  if (active.isNotEmpty && c.phase != PairingPhase.paired)
                    status(ProxyStatus.success, l.pairingConnected(active.first.name)),
                  const SizedBox(height: ProxySpace.s16),
                  Wrap(spacing: ProxySpace.s8, runSpacing: ProxySpace.s8, children: [
                    ProxyButton(label: l.buttonGenerate, icon: 'qr_show', width: 180, onPressed: c.startShowing),
                    ProxyButton(label: l.buttonScan, icon: 'qr_scan', width: 180, onPressed: () => _scan(c)),
                    if (active.isNotEmpty)
                      ProxyButton(
                        label: l.buttonDisconnect,
                        width: 120,
                        onPressed: () async {
                          for (final d in active) {
                            await c.unpair(d.id);
                          }
                        },
                      ),
                  ]),
                  if (widget.showBack) ...[
                    const SizedBox(height: ProxySpace.s16),
                    ProxyButton(label: l.buttonBack, icon: 'back', width: 180, onPressed: () => Navigator.of(context).pop()),
                  ],
                ]);
              },
            );
          },
        ),
      ),
    );
  }
}
