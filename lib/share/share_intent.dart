import 'dart:io';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// Obsah předaný z androidu přes systémové Sdílet > "ProxyLink (v3.0.0)".
class IncomingShare {
  const IncomingShare.text(this.text)
      : filePath = null,
        mime = null;
  const IncomingShare.file(this.filePath, this.mime) : text = null;
  final String? text;
  final String? filePath;
  final String? mime;
}

/// Share target (android, ios jen s dodatečným share extension, zatím ne).
/// Nic se neposílá automaticky: obsah se jen předá obrazovce Sdílení, kde se uživatel rozhodne.
class ShareIntentService {
  Future<void> start(void Function(IncomingShare) onShare) async {
    if (!Platform.isAndroid) return;
    void handle(List<SharedMediaFile> files) {
      if (files.isEmpty) return;
      final f = files.first;
      if (f.type == SharedMediaType.text || f.type == SharedMediaType.url) {
        onShare(IncomingShare.text(f.path));
      } else {
        onShare(IncomingShare.file(f.path, f.mimeType));
      }
    }

    ReceiveSharingIntent.instance.getMediaStream().listen(handle, onError: (_) {});
    handle(await ReceiveSharingIntent.instance.getInitialMedia());
    ReceiveSharingIntent.instance.reset();
  }
}
