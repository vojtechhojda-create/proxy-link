import 'dart:typed_data';
import 'package:crypto/crypto.dart' as cr;
import 'package:cryptography/cryptography.dart';

/// Noise_XXpsk3_25519_ChaChaPoly_SHA256 (párování, psk = token) a Noise_XX_25519_ChaChaPoly_SHA256
/// (opětovné připojení spárovaných zařízení), podle specifikace Noise rev. 34.
///
/// POZOR: toto je vlastní implementace publikovaného protokolu nad prověřenými primitivy
/// (balíček `cryptography`: x25519, chacha20-poly1305; `crypto`: sha-256, hmac). Struktura je 1:1
/// s tools/noise_ref.py, která prošla oficiálním vektorem (test/vectors/noise_vectors.json).
/// Dart verzi musí ověřit test/noise_test.dart. Nebyla auditována; za rozhraním PairingTransport
/// ji lze vyměnit za prověřenou knihovnu.
class NoiseException implements Exception {
  const NoiseException(this.message);
  final String message;
  @override
  String toString() => 'NoiseException($message)';
}

Uint8List _sha(List<int> d) => Uint8List.fromList(cr.sha256.convert(d).bytes);
Uint8List _hmac(List<int> k, List<int> d) => Uint8List.fromList(cr.Hmac(cr.sha256, k).convert(d).bytes);

List<Uint8List> _hkdf(Uint8List ck, List<int> ikm, int n) {
  final t = _hmac(ck, ikm);
  final o1 = _hmac(t, [1]);
  final o2 = _hmac(t, [...o1, 2]);
  if (n == 2) return [o1, o2];
  return [o1, o2, _hmac(t, [...o2, 3])];
}

final X25519 _x25519 = X25519();
final Chacha20 _aead = Chacha20.poly1305Aead();

Future<Uint8List> noisePublicKey(List<int> privateKey) async {
  final kp = await _x25519.newKeyPairFromSeed(privateKey);
  return Uint8List.fromList((await kp.extractPublicKey()).bytes);
}

Future<Uint8List> noiseNewPrivateKey() async {
  final kp = await _x25519.newKeyPair();
  return Uint8List.fromList(await kp.extractPrivateKeyBytes());
}

Future<Uint8List> _dh(List<int> priv, List<int> pub) async {
  final kp = await _x25519.newKeyPairFromSeed(priv);
  final s = await _x25519.sharedSecretKey(
      keyPair: kp, remotePublicKey: SimplePublicKey(pub, type: KeyPairType.x25519));
  final out = Uint8List.fromList(await s.extractBytes());
  if (out.every((b) => b == 0)) throw const NoiseException('neplatný veřejný klíč');
  return out;
}

class NoiseCipherState {
  NoiseCipherState([this.k]);
  Uint8List? k;
  int n = 0;

  List<int> _nonce() {
    final b = ByteData(12)..setUint64(4, n, Endian.little);
    return b.buffer.asUint8List();
  }

  Future<Uint8List> encrypt(List<int> ad, List<int> plain) async {
    final key = k;
    if (key == null) return Uint8List.fromList(plain);
    final box = await _aead.encrypt(plain, secretKey: SecretKey(key), nonce: _nonce(), aad: ad);
    n++;
    return Uint8List.fromList([...box.cipherText, ...box.mac.bytes]);
  }

  Future<Uint8List> decrypt(List<int> ad, List<int> data) async {
    final key = k;
    if (key == null) return Uint8List.fromList(data);
    if (data.length < 16) throw const NoiseException('krátká zpráva');
    final box = SecretBox(data.sublist(0, data.length - 16),
        nonce: _nonce(), mac: Mac(data.sublist(data.length - 16)));
    try {
      final out = await _aead.decrypt(box, secretKey: SecretKey(key), aad: ad);
      n++;
      return Uint8List.fromList(out);
    } catch (_) {
      throw const NoiseException('ověření zprávy selhalo');
    }
  }
}

class _SymmetricState {
  _SymmetricState(List<int> name) {
    h = name.length <= 32 ? (Uint8List(32)..setRange(0, name.length, name)) : _sha(name);
    ck = Uint8List.fromList(h);
  }
  late Uint8List h;
  late Uint8List ck;
  NoiseCipherState cs = NoiseCipherState();

  void mixHash(List<int> d) => h = _sha([...h, ...d]);
  void mixKey(List<int> ikm) {
    final o = _hkdf(ck, ikm, 2);
    ck = o[0];
    cs = NoiseCipherState(o[1]);
  }

  void mixKeyAndHash(List<int> ikm) {
    final o = _hkdf(ck, ikm, 3);
    ck = o[0];
    mixHash(o[1]);
    cs = NoiseCipherState(o[2]);
  }

  Future<Uint8List> encryptAndHash(List<int> pt) async {
    final ct = await cs.encrypt(h, pt);
    mixHash(ct);
    return ct;
  }

  Future<Uint8List> decryptAndHash(List<int> ct) async {
    final pt = await cs.decrypt(h, ct);
    mixHash(ct);
    return pt;
  }

  (NoiseCipherState, NoiseCipherState) split() {
    final o = _hkdf(ck, const [], 2);
    return (NoiseCipherState(o[0]), NoiseCipherState(o[1]));
  }
}

/// Výsledek handshaku: [send] šifruje odchozí, [recv] dešifruje příchozí zprávy.
class NoiseSession {
  NoiseSession(this.send, this.recv, this.remoteStatic, this.handshakeHash);
  final NoiseCipherState send;
  final NoiseCipherState recv;
  final Uint8List remoteStatic;
  final Uint8List handshakeHash;
}

/// Handshake XX; s [psk] jako XXpsk3 (psk se míchá na konci zprávy 3, "e" míchá i do klíče).
class NoiseHandshake {
  NoiseHandshake._(this.initiator, this._s, this._sPub, this._psk, this._eFixed, List<int> prologue)
      : _ss = _SymmetricState((_psk != null ? _namePsk : _nameXx).codeUnits) {
    _ss.mixHash(prologue);
    _pattern = [
      ['e'],
      ['e', 'ee', 's', 'es'],
      ['s', 'se', if (_psk != null) 'psk'],
    ];
  }

  static const _namePsk = 'Noise_XXpsk3_25519_ChaChaPoly_SHA256';
  static const _nameXx = 'Noise_XX_25519_ChaChaPoly_SHA256';

  /// [ephemeralPrivate] a [prologue] slouží jen testům s oficiálními vektory.
  static Future<NoiseHandshake> create({
    required bool initiator,
    required List<int> staticPrivate,
    List<int>? psk,
    List<int> prologue = const [],
    List<int>? ephemeralPrivate,
  }) async {
    if (psk != null && psk.length != 32) throw const NoiseException('psk musí mít 32 B');
    return NoiseHandshake._(
      initiator,
      Uint8List.fromList(staticPrivate),
      await noisePublicKey(staticPrivate),
      psk == null ? null : Uint8List.fromList(psk),
      ephemeralPrivate == null ? null : Uint8List.fromList(ephemeralPrivate),
      prologue,
    );
  }

  final bool initiator;
  final Uint8List _s;
  final Uint8List _sPub;
  final Uint8List? _psk;
  final Uint8List? _eFixed;
  final _SymmetricState _ss;
  late final List<List<String>> _pattern;
  Uint8List? _e, _re, _rs;
  int _i = 0;

  bool get isFinished => _i == 3;
  Uint8List? get remoteStatic => _rs;
  Uint8List get handshakeHash => _ss.h;
  bool get _myTurn => (_i % 2 == 0) == initiator;

  Future<Uint8List> write([List<int> payload = const []]) async {
    if (!_myTurn || _i >= 3) throw const NoiseException('nesprávné pořadí zpráv');
    final out = BytesBuilder();
    for (final t in _pattern[_i]) {
      switch (t) {
        case 'e':
          _e = _eFixed ?? await noiseNewPrivateKey();
          final ep = await noisePublicKey(_e!);
          out.add(ep);
          _ss.mixHash(ep);
          if (_psk != null) _ss.mixKey(ep);
        case 's':
          out.add(await _ss.encryptAndHash(_sPub));
        case 'psk':
          _ss.mixKeyAndHash(_psk!);
        default:
          _ss.mixKey(await _dh2(t));
      }
    }
    out.add(await _ss.encryptAndHash(payload));
    _i++;
    return out.toBytes();
  }

  Future<Uint8List> read(List<int> msg) async {
    if (_myTurn || _i >= 3) throw const NoiseException('nesprávné pořadí zpráv');
    var pos = 0;
    List<int> take(int n) {
      if (pos + n > msg.length) throw const NoiseException('krátká zpráva');
      final r = msg.sublist(pos, pos + n);
      pos += n;
      return r;
    }

    for (final t in _pattern[_i]) {
      switch (t) {
        case 'e':
          _re = Uint8List.fromList(take(32));
          _ss.mixHash(_re!);
          if (_psk != null) _ss.mixKey(_re!);
        case 's':
          _rs = await _ss.decryptAndHash(take(_ss.cs.k != null ? 48 : 32));
        case 'psk':
          _ss.mixKeyAndHash(_psk!);
        default:
          _ss.mixKey(await _dh2(t));
      }
    }
    final payload = await _ss.decryptAndHash(msg.sublist(pos));
    _i++;
    return payload;
  }

  /// Token "ee", "es", "se", "ss": první písmeno patří iniciátorovi, druhé responderovi.
  Future<Uint8List> _dh2(String t) {
    final a = t[0], b = t[1];
    Uint8List? mine(String k) => k == 'e' ? _e : _s;
    Uint8List? theirs(String k) => k == 'e' ? _re : _rs;
    final my = initiator ? mine(a) : mine(b);
    final their = initiator ? theirs(b) : theirs(a);
    if (my == null || their == null) throw const NoiseException('chybí klíč');
    return _dh(my, their);
  }

  NoiseSession finish() {
    if (!isFinished || _rs == null) throw const NoiseException('handshake není dokončen');
    final (c1, c2) = _ss.split();
    return initiator
        ? NoiseSession(c1, c2, _rs!, _ss.h)
        : NoiseSession(c2, c1, _rs!, _ss.h);
  }
}
