import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' as cr;
import 'package:flutter/foundation.dart';
import '../pairing/pairing_messages.dart';
import '../pairing/pairing_transport.dart';
import '../security/sensitive_action.dart';
import 'share_limits.dart';

/// Co odesíláme.
class ShareItem {
  ShareItem.text(this.text)
      : kind = ShareKind.text,
        name = 'text',
        mime = 'text/plain',
        bytes = null,
        preview = null;
  ShareItem.link(this.text)
      : kind = ShareKind.link,
        name = 'odkaz',
        mime = 'text/uri-list',
        bytes = null,
        preview = null;
  ShareItem.file(this.name, this.mime, Uint8List this.bytes, {this.preview})
      : kind = mime.startsWith('image/') ? ShareKind.image : ShareKind.file,
        text = null;

  final ShareKind kind;
  final String name;
  final String mime;
  final String? text;
  final Uint8List? bytes;
  final Uint8List? preview;

  int get size => bytes?.length ?? utf8.encode(text ?? '').length;
}

enum ShareOutcome { sent, declined, failed, timeout, tooLarge, notAllowed }

class IncomingOffer {
  const IncomingOffer(this.link, this.offer);
  final PairingLink link;
  final ShareOfferMessage offer;
}

class ReceivedItem {
  const ReceivedItem({required this.kind, required this.name, required this.size, required this.time, this.text, this.location});
  final ShareKind kind;
  final String name;
  final int size;
  final DateTime time;
  final String? text;
  final String? location;
}

/// Uložení přijatého souboru přes systém (dialog uložení). Vrací popis místa, null = uživatel zrušil.
abstract interface class ReceivedSaver {
  Future<String?> save(String fileName, Uint8List bytes);
}

class _Transfer {
  _Transfer(this.link, this.offer);
  final PairingLink link;
  final ShareOfferMessage offer;
  final BytesBuilder data = BytesBuilder(copy: false);
  int nextSeq = 0;
  int received = 0;
  Timer? timer;
}

/// Odesílání a příjem. Nic se neotevírá automaticky, schránka se nečte, soubory se ukládají
/// až po přijetí a ověření velikosti i kontrolního součtu.
class ShareService extends ChangeNotifier {
  ShareService({
    required this.saver,
    required this.isEnabled,
    this.authorize,
    this.offerTimeout = ShareLimits.offerTimeout,
    this.chunkTimeout = ShareLimits.chunkTimeout,
    this.resultTimeout = ShareLimits.resultTimeout,
  });

  final ReceivedSaver saver;
  final bool Function() isEnabled;
  final Future<bool> Function(SensitiveAction)? authorize;
  final Duration offerTimeout, chunkTimeout, resultTimeout;

  /// Zavolá se po úspěšném odeslání na připojené zařízení (spuštění služby na pozadí v základním režimu).
  void Function()? onSent;

  IncomingOffer? pending;
  final List<ReceivedItem> received = [];
  _Transfer? _t;

  static String _newId() {
    final r = Random.secure();
    return List.generate(8, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  // ---------------- odesílání ----------------

  Future<ShareOutcome> send(PairingLink link, ShareItem item, {void Function(double)? onProgress}) async {
    if (!isEnabled()) return ShareOutcome.notAllowed;
    final isFile = item.kind == ShareKind.file || item.kind == ShareKind.image;
    if (item.size > ShareLimits.maxFileBytes || (!isFile && (item.text ?? '').length > ShareLimits.maxTextChars)) {
      return ShareOutcome.tooLarge;
    }
    if (item.kind == ShareKind.link && !ShareLimits.isAllowedUrl(item.text ?? '')) return ShareOutcome.notAllowed;
    final preview = item.preview != null && item.preview!.length <= ShareLimits.maxPreviewBytes ? item.preview : null;
    final id = _newId();
    final decision = Completer<ShareDecisionMessage>();
    final result = Completer<ShareResultMessage>();
    decision.future.ignore(); // chyba ukončeného spojení nesmí skončit jako neošetřená
    result.future.ignore();
    final sub = link.messages.listen((m) {
      if (m is ShareDecisionMessage && m.id == id && !decision.isCompleted) decision.complete(m);
      if (m is ShareResultMessage && m.id == id && !result.isCompleted) result.complete(m);
    }, onError: (_) {}, onDone: () {
      if (!decision.isCompleted) decision.completeError(StateError('spojení zavřeno'));
      if (!result.isCompleted) result.completeError(StateError('spojení zavřeno'));
    });
    try {
      await link.send(ShareOfferMessage(
        id: id,
        kind: item.kind,
        name: ShareLimits.sanitizeFileName(item.name),
        mime: item.mime.toLowerCase(),
        size: item.size,
        text: item.text,
        preview: preview,
      ));
      final d = await decision.future.timeout(offerTimeout);
      if (!d.accepted) return ShareOutcome.declined;
      if (isFile) {
        final bytes = item.bytes!;
        var seq = 0;
        for (var off = 0; off < bytes.length; off += ShareLimits.chunkBytes) {
          final end = min(off + ShareLimits.chunkBytes, bytes.length);
          await link.send(ShareChunkMessage(id, seq++, Uint8List.sublistView(bytes, off, end)));
          onProgress?.call(end / bytes.length);
        }
        await link.send(ShareEndMessage(id, seq, cr.sha256.convert(bytes).toString()));
      }
      final r = await result.future.timeout(resultTimeout);
      if (r.ok) onSent?.call();
      return r.ok ? ShareOutcome.sent : ShareOutcome.failed;
    } on TimeoutException {
      try {
        await link.send(ShareCancelMessage(id));
      } catch (_) {}
      return ShareOutcome.timeout;
    } catch (_) {
      return ShareOutcome.failed;
    } finally {
      await sub.cancel();
      unawaited(link.close());
    }
  }

  // ---------------- příjem ----------------

  Future<void> handleMessage(PairingLink link, PairingMessage m) async {
    switch (m) {
      case ShareOfferMessage():
        await _onOffer(link, m);
      case ShareChunkMessage():
        _onChunk(link, m);
      case ShareEndMessage():
        await _onEnd(link, m);
      case ShareCancelMessage():
        if (_t?.offer.id == m.id) _abort(notify: true);
        if (pending?.offer.id == m.id) {
          pending = null;
          notifyListeners();
        }
      default:
        break;
    }
  }

  Future<void> _onOffer(PairingLink link, ShareOfferMessage o) async {
    final isFile = o.kind == ShareKind.file || o.kind == ShareKind.image;
    final bad = !isEnabled() ||
        _t != null ||
        pending != null ||
        (isFile && (o.size < 1 || o.size > ShareLimits.maxFileBytes || ShareLimits.isBlockedName(o.name))) ||
        (!isFile && (o.text == null || o.text!.isEmpty)) ||
        (o.kind == ShareKind.link && !ShareLimits.isAllowedUrl(o.text ?? '')) ||
        (o.preview != null && o.preview!.length > ShareLimits.maxPreviewBytes);
    if (bad) {
      await link.send(ShareDecisionMessage(o.id, false));
      return;
    }
    pending = IncomingOffer(link, o);
    notifyListeners();
  }

  /// Přijmout / odmítnout nabídku z vyskakovacího okna.
  Future<void> decide(bool accept) async {
    final p = pending;
    if (p == null) return;
    pending = null;
    final o = p.offer;
    final isFile = o.kind == ShareKind.file || o.kind == ShareKind.image;
    var ok = accept;
    if (ok && isFile && authorize != null) ok = await authorize!(SensitiveAction.acceptFile);
    try {
      if (!ok) {
        await p.link.send(ShareDecisionMessage(o.id, false));
      } else if (!isFile) {
        received.insert(0, ReceivedItem(kind: o.kind, name: o.name, size: o.size, time: DateTime.now(), text: o.text));
        await p.link.send(ShareDecisionMessage(o.id, true));
        await p.link.send(ShareResultMessage(o.id, true));
      } else {
        final t = _Transfer(p.link, o);
        _t = t;
        _restartTimer(t);
        await p.link.send(ShareDecisionMessage(o.id, true));
      }
    } catch (_) {
      _abort();
    }
    notifyListeners();
  }

  void _restartTimer(_Transfer t) {
    t.timer?.cancel();
    t.timer = Timer(chunkTimeout, () {
      if (identical(_t, t)) {
        _abort(notify: true);
      }
    });
  }

  void _onChunk(PairingLink link, ShareChunkMessage c) {
    final t = _t;
    if (t == null || t.offer.id != c.id || !identical(t.link, link)) return;
    if (c.seq != t.nextSeq || t.received + c.data.length > t.offer.size || c.data.isEmpty) {
      _fail(t);
      return;
    }
    t.nextSeq++;
    t.received += c.data.length;
    t.data.add(c.data);
    _restartTimer(t);
  }

  Future<void> _onEnd(PairingLink link, ShareEndMessage e) async {
    final t = _t;
    if (t == null || t.offer.id != e.id || !identical(t.link, link)) return;
    t.timer?.cancel();
    final bytes = t.data.takeBytes();
    final valid = e.chunks == t.nextSeq &&
        bytes.length == t.offer.size &&
        cr.sha256.convert(bytes).toString() == e.sha256;
    String? where;
    if (valid) {
      try {
        where = await saver.save(ShareLimits.sanitizeFileName(t.offer.name), Uint8List.fromList(bytes));
      } catch (_) {
        where = null;
      }
    }
    _t = null;
    final ok = valid && where != null;
    if (ok) {
      received.insert(
          0,
          ReceivedItem(
              kind: t.offer.kind, name: ShareLimits.sanitizeFileName(t.offer.name), size: bytes.length, time: DateTime.now(), location: where));
    }
    try {
      await link.send(ShareResultMessage(e.id, ok));
    } catch (_) {}
    notifyListeners();
  }

  void _fail(_Transfer t) {
    unawaited(t.link.send(ShareResultMessage(t.offer.id, false)).catchError((_) {}));
    _abort(notify: true);
  }

  void _abort({bool notify = false}) {
    _t?.timer?.cancel();
    _t = null;
    if (notify) notifyListeners();
  }

  @override
  void dispose() {
    _abort();
    super.dispose();
  }
}
