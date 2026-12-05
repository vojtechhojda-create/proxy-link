import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../design/proxy_button.dart';
import '../design/proxy_icon.dart';
import '../design/proxy_status.dart';
import '../design/proxy_theme.dart';
import '../design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../pairing/pairing_messages.dart';
import '../qr/proxy_qr_painter.dart';
import '../qr/qr_matrix.dart';
import '../services.dart';
import 'qr_share.dart';
import 'share_intent.dart';
import 'share_limits.dart';
import 'share_service.dart';
import 'thumbnail.dart';
import '../panel/panel_controller.dart';
import '../panel/panel_models.dart';

String formatBytes(int b) {
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} kB';
  return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
}

String guessMime(String? given, String path) {
  if (given != null && RegExp(r'^[a-z0-9.+-]+/[a-z0-9.+-]+$').hasMatch(given.toLowerCase())) return given.toLowerCase();
  const m = {
    'png': 'image/png', 'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'gif': 'image/gif', 'webp': 'image/webp',
    'pdf': 'application/pdf', 'txt': 'text/plain', 'mp3': 'audio/mpeg', 'mp4': 'video/mp4', 'zip': 'application/zip',
  };
  return m[path.split('.').last.toLowerCase()] ?? 'application/octet-stream';
}

/// Obrazovka Sdílení: odeslání textu, odkazu nebo souboru na připojené zařízení, nebo (malý obsah) QR kódem.
class ShareScreen extends StatefulWidget {
  const ShareScreen({super.key, this.initial, this.showBack = true});
  final IncomingShare? initial;
  final bool showBack;
  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  final _text = TextEditingController();
  ShareItem? _item;
  String? _msg;
  ProxyStatus _kind = ProxyStatus.info;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    if (i?.text != null) {
      _text.text = i!.text!;
    } else if (i?.filePath != null) {
      _loadFile(i!.filePath!, i.mime);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _say(ProxyStatus k, String m) => setState(() {
        _kind = k;
        _msg = m;
      });

  Future<void> _loadFile(String path, String? mime, {Uint8List? data}) async {
    final l = AppLocalizations.of(context);
    try {
      final size = data?.length ?? await File(path).length();
      if (size > ShareLimits.maxFileBytes) return _say(ProxyStatus.warning, l.shareTooLarge(25));
      final bytes = data ?? await File(path).readAsBytes();
      final name = ShareLimits.sanitizeFileName(path.split(RegExp(r'[\\/]')).last);
      final m = guessMime(mime, name);
      final thumb = m.startsWith('image/') ? await makeThumbnail(bytes) : null;
      setState(() => _item = ShareItem.file(name, m, bytes, preview: thumb));
    } catch (_) {
      _say(ProxyStatus.error, l.shareFailed);
    }
  }

  Future<void> _pick() async {
    final r = await FilePicker.platform.pickFiles(withData: true);
    final f = r?.files.single;
    if (f == null) return;
    await _loadFile(f.name, null, data: f.bytes ?? (f.path != null ? await File(f.path!).readAsBytes() : null));
  }

  ShareItem? _current() {
    if (_item != null) return _item;
    final t = _text.text.trim();
    if (t.isEmpty) return null;
    return ShareLimits.isAllowedUrl(t) ? ShareItem.link(t) : ShareItem.text(t);
  }

  Future<void> _sendToDevice() async {
    final l = AppLocalizations.of(context);
    final s = Services.of(context);
    final item = _current();
    if (item == null) return;
    final devices = s.pairing.activeDevices;
    if (devices.isEmpty) return _say(ProxyStatus.info, l.shareNoDevice);
    setState(() => _busy = true);
    try {
      final link = await s.pairing.openLink(devices.first);
      if (link == null) return _say(ProxyStatus.warning, l.shareUnreachable);
      final r = await s.share.send(link, item);
      if (!mounted) return;
      switch (r) {
        case ShareOutcome.sent:
          _say(ProxyStatus.success, l.shareSent);
        case ShareOutcome.declined:
          _say(ProxyStatus.info, l.shareDeclined);
        case ShareOutcome.timeout:
          _say(ProxyStatus.warning, l.shareTimeout);
        case ShareOutcome.tooLarge:
          _say(ProxyStatus.warning, l.shareTooLarge(25));
        case ShareOutcome.notAllowed:
          _say(ProxyStatus.warning, l.shareNotAllowed);
        case ShareOutcome.failed:
          _say(ProxyStatus.error, l.shareFailed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showQr() async {
    final l = AppLocalizations.of(context);
    final item = _current();
    if (item == null || (item.kind != ShareKind.text && item.kind != ShareKind.link)) return;
    if (!ShareLimits.fitsQr(item.text!)) return _say(ProxyStatus.warning, l.shareQrTooLong(ShareLimits.maxQrTextBytes));
    final data = QrShareContent(item.kind == ShareKind.link, item.text!).encode();
    final matrix = QrMatrix.fromData(data);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ProxyColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ProxyRadius.r)),
        content: SizedBox(
          width: 320,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ProxyQrCard(matrix: matrix, semanticLabel: l.shareViaQr),
            const SizedBox(height: ProxySpace.s12),
            Row(children: [
              const ProxyStatusIcon(ProxyStatus.warning, size: 20),
              const SizedBox(width: ProxySpace.s8),
              Expanded(child: Text(l.shareQrWarning, style: Theme.of(ctx).textTheme.bodySmall)),
            ]),
          ]),
        ),
        actions: [ProxyButton(label: l.shareClose, onPressed: () => Navigator.of(ctx).pop())],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = Services.of(context);
    final tt = Theme.of(context).textTheme;
    final p = ProxyTheme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([s.features, s.share, s.pairing]),
          builder: (context, _) {
            if (!s.features.sharingEnabled) {
              return _centered(ProxyStatus.info, l.shareDisabled, tt, p);
            }
            final item = _current();
            final canQr = item != null && (item.kind == ShareKind.text || item.kind == ShareKind.link) && ShareLimits.fitsQr(item.text!);
            return ListView(padding: const EdgeInsets.all(ProxySpace.s16), children: [
              Text(l.shareTitle, style: tt.headlineMedium),
              const SizedBox(height: ProxySpace.s16),
              if (_item == null)
                TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 6,
                  maxLength: ShareLimits.maxTextChars,
                  decoration: InputDecoration(hintText: l.shareTextHint),
                  onChanged: (_) => setState(() {}),
                )
              else
                Row(children: [
                  SafePreview(bytes: _item!.preview, size: 64, fallback: const ProxyIcon('about', size: 32)),
                  const SizedBox(width: ProxySpace.s12),
                  Expanded(child: Text('${_item!.name} (${formatBytes(_item!.size)})', style: tt.bodyLarge)),
                  ProxyButton(label: l.buttonReject, onPressed: () => setState(() => _item = null)),
                ]),
              const SizedBox(height: ProxySpace.s12),
              Wrap(spacing: ProxySpace.s8, runSpacing: ProxySpace.s8, children: [
                ProxyButton(label: l.sharePickFile, icon: 'share', width: 200, onPressed: _busy ? null : _pick),
                ProxyButton(label: l.shareViaDevice, icon: 'share', width: 240, onPressed: _busy || item == null ? null : _sendToDevice),
                ProxyButton(label: l.shareViaQr, icon: 'qr_show', width: 200, onPressed: _busy || !canQr ? null : _showQr),
              ]),
              if (_msg != null) Padding(
                padding: const EdgeInsets.only(top: ProxySpace.s12),
                child: Row(children: [
                  ProxyStatusIcon(_kind),
                  const SizedBox(width: ProxySpace.s8),
                  Expanded(child: Text(_msg!, style: tt.bodyLarge?.copyWith(color: p.accentText))),
                ]),
              ),
              const SizedBox(height: ProxySpace.s24),
              Text(l.shareReceived, style: tt.titleMedium),
              const SizedBox(height: ProxySpace.s8),
              for (final r in s.share.received)
                Padding(
                  padding: const EdgeInsets.only(bottom: ProxySpace.s8),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.text ?? r.name, maxLines: 3, overflow: TextOverflow.ellipsis, style: tt.bodyLarge),
                        Text(r.location ?? formatBytes(r.size), style: tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                    if (r.text != null)
                      ProxyButton(label: l.shareCopy, onPressed: () => Clipboard.setData(ClipboardData(text: r.text!))),
                  ]),
                ),
              if (widget.showBack) ...[
                const SizedBox(height: ProxySpace.s16),
                ProxyButton(label: l.buttonBack, icon: 'back', width: 180, onPressed: () => Navigator.of(context).pop()),
              ],
            ]);
          },
        ),
      ),
    );
  }

  Widget _centered(ProxyStatus k, String text, TextTheme tt, ProxyTheme p) => Center(
        child: Padding(
          padding: const EdgeInsets.all(ProxySpace.s16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ProxyStatusIcon(k, size: 32),
            const SizedBox(height: ProxySpace.s8),
            Text(text, style: tt.bodyLarge, textAlign: TextAlign.center),
            if (widget.showBack) ...[
              const SizedBox(height: ProxySpace.s16),
              ProxyButton(label: l(context).buttonBack, icon: 'back', width: 180, onPressed: () => Navigator.of(context).pop()),
            ],
          ]),
        ),
      );

  AppLocalizations l(BuildContext c) => AppLocalizations.of(c);
}

/// Kořenový posluchač: při příchozí nabídce sdílení zobrazí spodní panel s náhledem a tlačítky
/// Přijmout / Zamítnout (křížek a Zpět = Zamítnout), ať je uživatel na jakékoli obrazovce.
class ShareOfferHost extends StatefulWidget {
  const ShareOfferHost({super.key, required this.panel, required this.child});
  final ProxyPanelController panel;
  final Widget child;
  @override
  State<ShareOfferHost> createState() => _ShareOfferHostState();
}

class _ShareOfferHostState extends State<ShareOfferHost> {
  ShareService? _share;
  bool _showing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = Services.of(context).share;
    if (!identical(s, _share)) {
      _share?.removeListener(_onChange);
      _share = s..addListener(_onChange);
    }
  }

  @override
  void dispose() {
    _share?.removeListener(_onChange);
    super.dispose();
  }

  Future<void> _onChange() async {
    final s = _share!;
    if (s.pending == null) {
      if (_showing) widget.panel.closeIfRequest(); // odesílatel nabídku zrušil
      return;
    }
    if (_showing) return;
    _showing = true;
    final l = AppLocalizations.of(context);
    final svc = Services.of(context);
    final offer = s.pending!;
    final o = offer.offer;
    final from = svc.pairing.devices.where((d) => d.id == offer.link.peerFingerprint).map((d) => d.name).firstOrNull ?? '?';
    final isText = o.kind == ShareKind.text || o.kind == ShareKind.link;
    final text = isText ? (o.text!.length > 500 ? '${o.text!.substring(0, 500)}…' : o.text!) : l.shareOfferFile(o.name, formatBytes(o.size));
    final result = await widget.panel.show(ProxyPanelData(
      kind: ProxyPanelKind.request,
      title: l.shareOfferTitle,
      message: '${l.shareOfferFrom(from)}\n$text',
      preview: isText ? null : SafePreview(bytes: o.preview, size: 96, fallback: const ProxyIcon('about', size: 40)),
      closeLabel: l.panelDeny,
      acceptLabel: l.buttonAccept,
      denyLabel: l.panelDeny,
      expiresIn: ShareLimits.offerTimeout,
      expired: ProxyPanelData(
        kind: ProxyPanelKind.expired,
        title: l.panelTitleExpired,
        message: l.panelSampleExpired,
        closeLabel: l.panelClose,
      ),
    ));
    // odpověď platí jen pro ještě čekající nabídku; vypršení, zavření a nahrazení = zamítnuto
    await s.decide(result == ProxyPanelResult.accepted);
    _showing = false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
