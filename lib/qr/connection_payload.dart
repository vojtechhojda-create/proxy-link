import 'dart:math';
import 'base32.dart';

enum PayloadError { empty, tooLong, notAscii, format, version, token, validity, deviceCode, fingerprint, endpoint }

class PayloadFormatException implements Exception {
  const PayloadFormatException(this.error);
  final PayloadError error;
  @override
  String toString() => 'PayloadFormatException(${error.name})';
}

/// Obsah qr pro připojení, formát v1 (ASCII, velká písmena kvůli alfanumerickému režimu qr):
///   CONNECTION1:<token>:<platnost_od>-<platnost_do>:<kod_zarizeni>:<otisk>:<host>:<port>
/// host: soukromá ipv4 adresa zobrazujícího zařízení v místní síti, port: tcp port (1024-65535).
/// Rozšíření o adresu je odchylka od zadání (qr jinak nenese způsob, jak zařízení najít), viz docs/protocol.md.
/// token: 128+ bitů z csprng v base32; platnost: epoch sekundy, 60-180 s;
/// kod_zarizeni: [A-Z0-9]{8,32}; otisk: sha-256 veřejného klíče v base32 (52 znaků).
class ConnectionPayload {
  const ConnectionPayload({
    required this.token,
    required this.validFrom,
    required this.validTo,
    required this.deviceCode,
    required this.fingerprint,
    required this.host,
    required this.port,
  });

  static const String prefix = 'CONNECTION1';
  static const int maxLength = 192;
  static const int minValiditySeconds = 60;
  static const int maxValiditySeconds = 180;
  static const int tokenBytes = 16; // 128 bitů

  final String token;
  final int validFrom;
  final int validTo;
  final String deviceCode;
  final String fingerprint;
  final String host;
  final int port;

  static final _tokenRe = RegExp(r'^[A-Z2-7]{26,64}$');
  static final _validityRe = RegExp(r'^(\d{10})-(\d{10})$');
  static final _deviceRe = RegExp(r'^[A-Z0-9]{8,32}$');
  static final _fingerprintRe = RegExp(r'^[A-Z2-7]{52}$');
  static final _hostRe = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$');

  /// Jen soukromé adresy místní sítě (10/8, 172.16/12, 192.168/16, 169.254/16), nikdy veřejný internet.
  static bool isPrivateIPv4(String host) {
    final m = _hostRe.firstMatch(host);
    if (m == null) return false;
    final o = [for (var i = 1; i <= 4; i++) int.parse(m.group(i)!)];
    if (o.any((x) => x > 255) || host.split('.').any((s) => s.length > 1 && s.startsWith('0'))) return false;
    return o[0] == 10 ||
        (o[0] == 172 && o[1] >= 16 && o[1] <= 31) ||
        (o[0] == 192 && o[1] == 168) ||
        (o[0] == 169 && o[1] == 254);
  }

  /// Nový obsah s náhodným tokenem z kryptografického generátoru.
  factory ConnectionPayload.generate({
    required String deviceCode,
    required String fingerprint,
    required String host,
    required int port,
    int validitySeconds = 120,
    DateTime? now,
    Random? random,
  }) {
    if (validitySeconds < minValiditySeconds || validitySeconds > maxValiditySeconds) {
      throw ArgumentError.value(validitySeconds, 'validitySeconds', 'musí být 60-180');
    }
    final rng = random ?? Random.secure();
    final token = base32Encode(List<int>.generate(tokenBytes, (_) => rng.nextInt(256)));
    final from = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch ~/ 1000;
    final p = ConnectionPayload(
      token: token,
      validFrom: from,
      validTo: from + validitySeconds,
      deviceCode: deviceCode,
      fingerprint: fingerprint,
      host: host,
      port: port,
    );
    // vlastní výstup musí vždy projít vlastním striktním parserem
    ConnectionPayload.parse(p.encode());
    return p;
  }

  String encode() => '$prefix:$token:$validFrom-$validTo:$deviceCode:$fingerprint:$host:$port';

  /// Striktní parser: odmítne prázdný, příliš dlouhý, neascii, jinak formátovaný nebo neúplný obsah.
  static ConnectionPayload parse(String raw) {
    if (raw.isEmpty) throw const PayloadFormatException(PayloadError.empty);
    if (raw.length > maxLength) throw const PayloadFormatException(PayloadError.tooLong);
    for (final c in raw.codeUnits) {
      if (c < 0x21 || c > 0x7E) throw const PayloadFormatException(PayloadError.notAscii);
    }
    final parts = raw.split(':');
    if (parts.length != 7) throw const PayloadFormatException(PayloadError.format);
    if (parts[0] != prefix) throw const PayloadFormatException(PayloadError.version);
    if (!_tokenRe.hasMatch(parts[1])) throw const PayloadFormatException(PayloadError.token);
    final v = _validityRe.firstMatch(parts[2]);
    if (v == null) throw const PayloadFormatException(PayloadError.validity);
    final from = int.parse(v.group(1)!), to = int.parse(v.group(2)!);
    final span = to - from;
    if (span < minValiditySeconds || span > maxValiditySeconds) {
      throw const PayloadFormatException(PayloadError.validity);
    }
    if (!_deviceRe.hasMatch(parts[3])) throw const PayloadFormatException(PayloadError.deviceCode);
    if (!_fingerprintRe.hasMatch(parts[4])) throw const PayloadFormatException(PayloadError.fingerprint);
    if (!isPrivateIPv4(parts[5])) throw const PayloadFormatException(PayloadError.endpoint);
    if (!RegExp(r'^[1-9]\d{3,4}$').hasMatch(parts[6])) throw const PayloadFormatException(PayloadError.endpoint);
    final port = int.parse(parts[6]);
    if (port < 1024 || port > 65535) throw const PayloadFormatException(PayloadError.endpoint);
    return ConnectionPayload(
      token: parts[1],
      validFrom: from,
      validTo: to,
      deviceCode: parts[3],
      fingerprint: parts[4],
      host: parts[5],
      port: port,
    );
  }

  /// Platnost v čase [now] (s malou tolerancí na rozdíl hodin obou zařízení).
  bool isValidAt(DateTime now, {int skewSeconds = 5}) {
    final s = now.toUtc().millisecondsSinceEpoch ~/ 1000;
    return s >= validFrom - skewSeconds && s <= validTo;
  }

  bool isExpiredAt(DateTime now) => (now.toUtc().millisecondsSinceEpoch ~/ 1000) > validTo;
}
