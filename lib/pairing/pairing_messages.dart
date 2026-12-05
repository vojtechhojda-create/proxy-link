import 'dart:convert';
import 'dart:typed_data';

/// Zprávy po navázání šifrovaného kanálu (párování, odpárování, sdílení).
/// Formát: json, max 60 000 B (rámec Noise má max 65 535 B včetně 16 B tagu), jen známé typy a pole.
/// hello: název zařízení a tcp port, na kterém poslouchá (pro pozdější opětovné připojení).
sealed class PairingMessage {
  const PairingMessage();
  static const int maxBytes = 60000;

  Uint8List encode();

  static PairingMessage decode(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes) throw const FormatException('délka zprávy');
    final j = jsonDecode(utf8.decode(bytes, allowMalformed: false));
    if (j is! Map<String, dynamic>) throw const FormatException('tvar zprávy');
    void only(Set<String> keys) {
      if (j.length != keys.length || !keys.every(j.containsKey)) throw const FormatException('pole zprávy');
    }

    String str(String k, int max) {
      final v = j[k];
      if (v is! String || v.length > max) throw FormatException('pole $k');
      return v;
    }

    int integer(String k, int min, int max) {
      final v = j[k];
      if (v is! int || v < min || v > max) throw FormatException('pole $k');
      return v;
    }

    String id() {
      final v = str('id', 16);
      if (!RegExp(r'^[0-9a-f]{16}$').hasMatch(v)) throw const FormatException('id');
      return v;
    }

    Uint8List b64(String k, int maxChars) {
      final v = str(k, maxChars);
      try {
        return base64.decode(v);
      } catch (_) {
        throw FormatException('base64 $k');
      }
    }

    switch (j['t']) {
      case 'hello':
        only({'t', 'name', 'port'});
        return HelloMessage(str('name', 64), integer('port', 0, 65535));
      case 'decision':
        only({'t', 'accepted'});
        if (j['accepted'] is! bool) throw const FormatException('decision');
        return DecisionMessage(j['accepted'] as bool);
      case 'unpair':
        only({'t'});
        return const UnpairMessage();
      case 'unpair_ack':
        only({'t'});
        return const UnpairAckMessage();
      case 'share_offer':
        {
          final hasText = j.containsKey('text'), hasPreview = j.containsKey('preview');
          only({'t', 'id', 'kind', 'name', 'mime', 'size', if (hasText) 'text', if (hasPreview) 'preview'});
          final kind = ShareKind.values.where((k) => k.name == j['kind']);
          if (kind.isEmpty) throw const FormatException('kind');
          final mime = str('mime', 100);
          if (!RegExp(r'^[a-z0-9.+-]+/[a-z0-9.+-]+$').hasMatch(mime)) throw const FormatException('mime');
          return ShareOfferMessage(
            id: id(),
            kind: kind.first,
            name: str('name', 255),
            mime: mime,
            size: integer('size', 0, 25 * 1024 * 1024),
            text: hasText ? str('text', 8192) : null,
            preview: hasPreview ? b64('preview', 54000) : null,
          );
        }
      case 'share_decision':
        only({'t', 'id', 'accepted'});
        if (j['accepted'] is! bool) throw const FormatException('accepted');
        return ShareDecisionMessage(id(), j['accepted'] as bool);
      case 'share_chunk':
        only({'t', 'id', 'seq', 'd'});
        return ShareChunkMessage(id(), integer('seq', 0, 1 << 20), b64('d', 45000));
      case 'share_end':
        only({'t', 'id', 'chunks', 'sha256'});
        final h = str('sha256', 64);
        if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(h)) throw const FormatException('sha256');
        return ShareEndMessage(id(), integer('chunks', 0, 1 << 20), h);
      case 'share_result':
        only({'t', 'id', 'ok'});
        if (j['ok'] is! bool) throw const FormatException('ok');
        return ShareResultMessage(id(), j['ok'] as bool);
      case 'share_cancel':
        only({'t', 'id'});
        return ShareCancelMessage(id());
      default:
        throw const FormatException('neznámý typ');
    }
  }
}

Uint8List _json(Map<String, Object?> m) => Uint8List.fromList(utf8.encode(jsonEncode(m)));

final class HelloMessage extends PairingMessage {
  const HelloMessage(this.name, this.port);
  final String name;
  final int port;
  @override
  Uint8List encode() => _json({'t': 'hello', 'name': name, 'port': port});
}

final class DecisionMessage extends PairingMessage {
  const DecisionMessage(this.accepted);
  final bool accepted;
  @override
  Uint8List encode() => _json({'t': 'decision', 'accepted': accepted});
}

final class UnpairMessage extends PairingMessage {
  const UnpairMessage();
  @override
  Uint8List encode() => _json({'t': 'unpair'});
}

final class UnpairAckMessage extends PairingMessage {
  const UnpairAckMessage();
  @override
  Uint8List encode() => _json({'t': 'unpair_ack'});
}

enum ShareKind { text, link, file, image }

/// Nabídka sdílení: text a odkaz nesou obsah přímo, soubor a obrázek jen metadata a (malý) náhled.
final class ShareOfferMessage extends PairingMessage {
  const ShareOfferMessage({
    required this.id,
    required this.kind,
    required this.name,
    required this.mime,
    required this.size,
    this.text,
    this.preview,
  });
  final String id;
  final ShareKind kind;
  final String name;
  final String mime;
  final int size;
  final String? text;
  final Uint8List? preview;
  @override
  Uint8List encode() => _json({
        't': 'share_offer',
        'id': id,
        'kind': kind.name,
        'name': name,
        'mime': mime,
        'size': size,
        if (text != null) 'text': text,
        if (preview != null) 'preview': base64.encode(preview!),
      });
}

final class ShareDecisionMessage extends PairingMessage {
  const ShareDecisionMessage(this.id, this.accepted);
  final String id;
  final bool accepted;
  @override
  Uint8List encode() => _json({'t': 'share_decision', 'id': id, 'accepted': accepted});
}

final class ShareChunkMessage extends PairingMessage {
  const ShareChunkMessage(this.id, this.seq, this.data);
  final String id;
  final int seq;
  final Uint8List data;
  @override
  Uint8List encode() => _json({'t': 'share_chunk', 'id': id, 'seq': seq, 'd': base64.encode(data)});
}

final class ShareEndMessage extends PairingMessage {
  const ShareEndMessage(this.id, this.chunks, this.sha256);
  final String id;
  final int chunks;
  final String sha256;
  @override
  Uint8List encode() => _json({'t': 'share_end', 'id': id, 'chunks': chunks, 'sha256': sha256});
}

final class ShareResultMessage extends PairingMessage {
  const ShareResultMessage(this.id, this.ok);
  final String id;
  final bool ok;
  @override
  Uint8List encode() => _json({'t': 'share_result', 'id': id, 'ok': ok});
}

final class ShareCancelMessage extends PairingMessage {
  const ShareCancelMessage(this.id);
  final String id;
  @override
  Uint8List encode() => _json({'t': 'share_cancel', 'id': id});
}

/// Název zařízení od protistrany je nedůvěryhodný vstup: bez řídicích znaků, max 40 znaků.
String? sanitizeDeviceName(String? raw) {
  if (raw == null) return null;
  final cleaned = raw.replaceAll(RegExp(r'[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2066-\u2069]'), '').trim();
  if (cleaned.isEmpty) return null;
  return cleaned.length > 40 ? cleaned.substring(0, 40) : cleaned;
}
