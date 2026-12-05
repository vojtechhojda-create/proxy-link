import 'dart:async';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../design/proxy_button.dart';
import '../design/proxy_status.dart';
import '../design/proxy_theme.dart';
import '../design/tokens.dart';
import '../l10n/app_localizations.dart';
import 'connection_payload.dart';
import 'qr_decoder.dart';
import '../share/qr_share.dart';

class _Job {
  const _Job(this.luma, this.width, this.height);
  final Uint8List luma;
  final int width, height;
}

String? _decodeJob(_Job j) => decodeQrLuma(j.luma, j.width, j.height);

enum _Phase { starting, scanning, noCamera, denied }

/// Scanner: okolo rámečku tmavo, kamera jen uvnitř rámečku. Vrací [ConnectionPayload]
/// (strukturálně i časově platný) nebo [QrShareContent] (malý sdílený obsah), jinak zůstává otevřený. Žádná síť, žádné ukládání snímků.
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});
  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  CameraController? _cam;
  _Phase _phase = _Phase.starting;
  ProxyStatus? _problem; // poslední odmítnutý qr
  String? _problemText;
  bool _busy = false, _done = false;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _clearProblem;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) return _set(_Phase.noCamera);
      final cam = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
      final c = CameraController(cam, ResolutionPreset.medium,
          enableAudio: false,
          imageFormatGroup: defaultTargetPlatform == TargetPlatform.iOS
              ? ImageFormatGroup.bgra8888
              : ImageFormatGroup.yuv420);
      await c.initialize();
      if (!mounted) return c.dispose();
      _cam = c;
      await c.startImageStream(_onFrame);
      _set(_Phase.scanning);
    } on CameraException catch (e) {
      // chybějící oprávnění není totéž co chybějící kamera
      _set(e.code.toLowerCase().contains('access') ? _Phase.denied : _Phase.noCamera);
    }
  }

  void _set(_Phase p) {
    if (mounted) setState(() => _phase = p);
  }

  Uint8List _luma(CameraImage img) {
    final w = img.width, h = img.height, p = img.planes[0];
    final out = Uint8List(w * h);
    if (img.format.group == ImageFormatGroup.bgra8888) {
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = y * p.bytesPerRow + x * 4;
          out[y * w + x] = (0.114 * p.bytes[i] + 0.587 * p.bytes[i + 1] + 0.299 * p.bytes[i + 2]).round();
        }
      }
    } else {
      for (var y = 0; y < h; y++) {
        out.setRange(y * w, (y + 1) * w, p.bytes, y * p.bytesPerRow);
      }
    }
    return out;
  }

  Future<void> _onFrame(CameraImage img) async {
    final now = DateTime.now();
    if (_busy || _done || now.difference(_last).inMilliseconds < 200) return;
    _busy = true;
    _last = now;
    try {
      final text = await compute(_decodeJob, _Job(_luma(img), img.width, img.height));
      if (text == null || !mounted || _done) return;
      final shared = QrShareContent.tryParse(text);
      if (shared != null) {
        _done = true;
        await _cam?.stopImageStream();
        if (mounted) Navigator.of(context).pop(shared);
        return;
      }
      try {
        final payload = ConnectionPayload.parse(text);
        if (!payload.isValidAt(DateTime.now())) return _reject(ProxyStatus.warning, AppLocalizations.of(context).scanExpired);
        _done = true;
        await _cam?.stopImageStream();
        if (mounted) Navigator.of(context).pop(payload);
      } on PayloadFormatException {
        _reject(ProxyStatus.error, AppLocalizations.of(context).scanInvalid);
      }
    } finally {
      _busy = false;
    }
  }

  void _reject(ProxyStatus s, String text) {
    setState(() {
      _problem = s;
      _problemText = text;
    });
    _clearProblem?.cancel();
    _clearProblem = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _problem = null);
    });
  }

  @override
  void dispose() {
    _clearProblem?.cancel();
    _cam?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = ProxyTheme.of(context);
    final tt = Theme.of(context).textTheme;
    Widget frame;
    if (_phase == _Phase.scanning && _cam != null && _cam!.value.isInitialized) {
      final ps = _cam!.value.previewSize!;
      frame = FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(width: ps.height, height: ps.width, child: CameraPreview(_cam!)),
      );
    } else {
      final (status, text) = switch (_phase) {
        _Phase.noCamera => (ProxyStatus.info, l.cameraUnavailable),
        _Phase.denied => (ProxyStatus.warning, l.cameraDenied),
        _ => (ProxyStatus.info, ''),
      };
      frame = Center(
        child: Padding(
          padding: const EdgeInsets.all(ProxySpace.s16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_phase != _Phase.starting) ProxyStatusIcon(status, size: 32),
            const SizedBox(height: ProxySpace.s8),
            Text(text, style: tt.bodyMedium, textAlign: TextAlign.center),
          ]),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(ProxySpace.s16),
          child: Column(children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: ProxyColors.bg,
                      borderRadius: BorderRadius.circular(ProxyRadius.r),
                      border: Border.all(color: p.accent, width: 2),
                    ),
                    child: ClipRRect(borderRadius: BorderRadius.circular(ProxyRadius.r - 2), child: frame),
                  ),
                ),
              ),
            ),
            const SizedBox(height: ProxySpace.s16),
            SizedBox(
              height: 48,
              child: _problem == null
                  ? Text(l.scanHint, style: tt.bodyMedium, textAlign: TextAlign.center)
                  : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      ProxyStatusIcon(_problem!),
                      const SizedBox(width: ProxySpace.s8),
                      Flexible(child: Text(_problemText ?? '', style: tt.bodyMedium?.copyWith(color: p.accentText))),
                    ]),
            ),
            ProxyButton(label: l.buttonBack, icon: 'back', width: 200, onPressed: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    );
  }
}
