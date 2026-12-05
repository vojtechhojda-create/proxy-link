import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import '../qr/base32.dart';

final List<int> _pskInfo = 'proxylink/v1/pairing-psk'.codeUnits;

/// psk pro Noise = HKDF-SHA256(token), prázdná sůl, info "proxylink/v1/pairing-psk", 32 B.
/// Výsledek je shodný s referenčním výpočtem v scripts/noise_prototype.py.
Uint8List derivePairingPsk(String token) {
  final prk = Hmac(sha256, Uint8List(32)).convert(token.codeUnits).bytes; // extract
  return Uint8List.fromList(Hmac(sha256, prk).convert([..._pskInfo, 1]).bytes); // expand, 1 blok
}

/// Otisk veřejného klíče: sha-256 v base32 (52 znaků), stejný tvar jako v qr.
String fingerprintOf(List<int> publicKey) => base32Encode(sha256.convert(publicKey).bytes);

bool constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var d = 0;
  for (var i = 0; i < a.length; i++) {
    d |= a[i] ^ b[i];
  }
  return d == 0;
}
