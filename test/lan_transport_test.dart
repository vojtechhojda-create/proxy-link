import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:proxylink/pairing/device_identity.dart';
import 'package:proxylink/pairing/lan_transport.dart';
import 'package:proxylink/pairing/noise/noise.dart';
import 'package:proxylink/pairing/paired_device.dart';
import 'package:proxylink/pairing/pairing_messages.dart';
import 'package:proxylink/pairing/pairing_transport.dart';
import 'package:proxylink/pairing/token_vault.dart';
import 'package:proxylink/qr/connection_payload.dart';

/// Integrační test se skutečnými tcp sockety a Noise mezi dvěma instancemi v jednom procesu.
/// Potřebuje soukromou ipv4 adresu (wi-fi, ethernet); bez ní se přeskočí.
Future<DeviceIdentity> _identity(String code, String name) async {
  final priv = await noiseNewPrivateKey();
  return DeviceIdentity(deviceCode: code, deviceName: name, publicKey: await noisePublicKey(priv), privateKey: priv);
}

void main() {
  late DeviceIdentity ia, ib;
  late LanTransport a, b;
  late PairingTokenVault vault;
  PairingEndpoint? ep;
  var known = <String>{};

  setUp(() async {
    ia = await _identity('AAAAAAA1', 'Telefon A');
    ib = await _identity('BBBBBBB1', 'Telefon B');
    a = LanTransport(identity: ia, preferredPort: 0);
    b = LanTransport(identity: ib, preferredPort: 0);
    vault = PairingTokenVault();
    known = <String>{};
    try {
      ep = await a.startListening(vault, known.contains);
    } on NoNetwork {
      ep = null;
    }
  });

  tearDown(() async {
    await a.stopListening();
    await b.stopListening();
  });

  ConnectionPayload payload({String? fingerprint, String? token}) {
    final p = ConnectionPayload.generate(
        deviceCode: ia.deviceCode, fingerprint: fingerprint ?? ia.fingerprint, host: ep!.host, port: ep!.port);
    vault.issue(p);
    return token == null
        ? p
        : ConnectionPayload(
            token: token,
            validFrom: p.validFrom,
            validTo: p.validTo,
            deviceCode: p.deviceCode,
            fingerprint: p.fingerprint,
            host: p.host,
            port: p.port);
  }

  test('párování: handshake, výměna názvů a zpráva po šifrovaném kanálu', () async {
    if (ep == null) return markTestSkipped('žádná soukromá ipv4 adresa');
    final p = payload();
    final incoming = a.incomingPairings.first.timeout(const Duration(seconds: 10));
    final linkB = await b.connect(p, myDeviceName: 'Telefon B').timeout(const Duration(seconds: 10));
    final inc = await incoming;
    expect(inc.peerName, 'Telefon B');
    expect(inc.link.peerFingerprint, ib.fingerprint);
    expect(linkB.peerFingerprint, ia.fingerprint);
    expect(linkB.peerName, 'Telefon A');

    await inc.link.send(const DecisionMessage(true));
    final m = await linkB.messages.first.timeout(const Duration(seconds: 5));
    expect(m, isA<DecisionMessage>());
    expect((m as DecisionMessage).accepted, isTrue);
    await linkB.close().timeout(const Duration(seconds: 5));
    await inc.link.close().timeout(const Duration(seconds: 5));
  });

  test('špatný token: spojení se odmítne a vault zaznamená chybu', () async {
    if (ep == null) return markTestSkipped('žádná soukromá ipv4 adresa');
    final p = payload(token: 'A' * 26);
    await expectLater(b.connect(p, myDeviceName: 'Telefon B'), throwsA(isA<PeerUnreachable>()));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(vault.failures, 1);
  });

  test('podvržený klíč: iniciátor přeruší před zprávou 3 a vault chybu nezaznamená', () async {
    if (ep == null) return markTestSkipped('žádná soukromá ipv4 adresa');
    final p = payload(fingerprint: 'B' * 52);
    await expectLater(b.connect(p, myDeviceName: 'Telefon B'), throwsA(isA<FingerprintMismatch>()));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(vault.failures, 0);
  });

  test('opětovné připojení: známé zařízení projde, neznámé ne', () async {
    if (ep == null) return markTestSkipped('žádná soukromá ipv4 adresa');
    final dev = PairedDevice(id: ia.fingerprint, name: 'A', publicKey: '', host: ep!.host, port: ep!.port);

    final seen = <PairingLink>[];
    final sub = a.incomingKnown.listen(seen.add);
    final unknownLink = await b.reconnect(dev).timeout(const Duration(seconds: 10)); // B zatím není ve známých u A
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(seen, isEmpty);
    await unknownLink?.close().timeout(const Duration(seconds: 5));

    known.add(ib.fingerprint);
    final link = await b.reconnect(dev).timeout(const Duration(seconds: 10));
    expect(link, isNotNull);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(seen.length, 1);
    await link!.send(const UnpairMessage());
    final m = await seen.single.messages.first.timeout(const Duration(seconds: 5));
    expect(m, isA<UnpairMessage>());
    await sub.cancel();
    await link.close().timeout(const Duration(seconds: 5));
  });

  test('reconnect s jiným otiskem než uloženým vrátí null', () async {
    if (ep == null) return markTestSkipped('žádná soukromá ipv4 adresa');
    final dev = PairedDevice(id: 'C' * 52, name: 'A', publicKey: '', host: ep!.host, port: ep!.port);
    expect(await b.reconnect(dev), isNull);
  });

  test('reconnect na nedostupnou adresu vrátí null', () async {
    final dev = PairedDevice(id: 'X', name: 'A', publicKey: '', host: '192.168.254.254', port: 9);
    expect(await b.reconnect(dev).timeout(const Duration(seconds: 10)), isNull);
  }, timeout: const Timeout(Duration(seconds: 20)));
}
