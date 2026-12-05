import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import '../qr/base32.dart';
import 'paired_device.dart';
import 'pairing_crypto.dart';

/// Stabilní identita zařízení: x25519 klíč (soukromý v bezpečném úložišti), kód zařízení, otisk.
class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceCode,
    required this.deviceName,
    required this.publicKey,
    required this.privateKey,
  });

  final String deviceCode; // [A-Z0-9]{8}
  final String deviceName;
  final List<int> publicKey;
  final List<int> privateKey;

  String get fingerprint => fingerprintOf(publicKey);

  static const _kPriv = 'identity_private_v1';
  static const _kCode = 'identity_code_v1';

  static Future<DeviceIdentity> loadOrCreate(SecureKv kv, {String? name}) async {
    final algo = X25519();
    var privB64 = await kv.read(_kPriv);
    var code = await kv.read(_kCode);
    if (privB64 == null || code == null) {
      final kp = await algo.newKeyPair();
      privB64 = base64.encode(await kp.extractPrivateKeyBytes());
      final rng = Random.secure();
      code = base32Encode(List<int>.generate(5, (_) => rng.nextInt(256))); // 40 bitů = 8 znaků
      await kv.write(_kPriv, privB64);
      await kv.write(_kCode, code);
    }
    final priv = base64.decode(privB64);
    final kp = await algo.newKeyPairFromSeed(priv);
    final pub = (await kp.extractPublicKey()).bytes;
    // zatím zástupný název (platforma + kód); skutečný název zařízení se doplní později
    return DeviceIdentity(
      deviceCode: code,
      deviceName: name ?? '${Platform.operatingSystem}-$code',
      publicKey: pub,
      privateKey: priv,
    );
  }
}
