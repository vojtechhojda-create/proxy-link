import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:proxylink/pairing/paired_device.dart';
import 'package:proxylink/pairing/pairing_controller.dart';
import 'package:proxylink/pairing/pairing_crypto.dart';
import 'package:proxylink/pairing/pairing_messages.dart';
import 'package:proxylink/pairing/pairing_transport.dart';
import 'package:proxylink/pairing/token_vault.dart';
import 'package:proxylink/qr/connection_payload.dart';
import 'support/pairing_fakes.dart';

final _now = DateTime.utc(2026, 12, 4, 12);
final _peerKey = Uint8List.fromList(List<int>.filled(32, 9));
final _peerFp = fingerprintOf(_peerKey);

ConnectionPayload _payload({DateTime? now, int validity = 120}) => ConnectionPayload.generate(
    deviceCode: 'PEERDEV01', fingerprint: _peerFp, host: '192.168.0.20', port: 47631, now: now ?? _now, validitySeconds: validity);

void main() {
  group('kryptografické pomůcky', () {
    test('psk = HKDF-SHA256(token), shodné s referenčním výpočtem v pythonu', () {
      final hex = derivePairingPsk('A' * 26).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      expect(hex, 'a7dc223887c2c6728ee3763514a72a082e395fa8afeb29e5cd7b6879bf913d5d');
    });
    test('otisk má 52 znaků a konstantní porovnání funguje', () {
      expect(_peerFp.length, 52);
      expect(constantTimeEquals([1, 2, 3], [1, 2, 3]), isTrue);
      expect(constantTimeEquals([1, 2, 3], [1, 2, 4]), isFalse);
      expect(constantTimeEquals([1, 2], [1, 2, 3]), isFalse);
    });
  });

  group('PairingTokenVault', () {
    test('token jde spotřebovat jen jednou a psk se vynuluje', () {
      final v = PairingTokenVault(clock: () => _now)..issue(_payload());
      final psk = v.psk!;
      expect(psk.any((b) => b != 0), isTrue);
      expect(v.tryConsume(), isTrue);
      expect(v.tryConsume(), isFalse);
      expect(v.psk, isNull);
      expect(psk.every((b) => b == 0), isTrue);
      expect(v.state, VaultState.used);
    });
    test('po vypršení je neplatný', () {
      var t = _now;
      final v = PairingTokenVault(clock: () => t)..issue(_payload());
      t = _now.add(const Duration(seconds: 121));
      expect(v.tryConsume(), isFalse);
      expect(v.state, VaultState.expired);
    });
    test('limit chybných pokusů zneplatní qr, prodleva roste', () {
      final v = PairingTokenVault(maxFailures: 3, clock: () => _now)..issue(_payload());
      expect(v.slowdown, Duration.zero);
      expect(v.recordFailure(), isFalse);
      expect(v.slowdown, const Duration(milliseconds: 250));
      expect(v.recordFailure(), isFalse);
      expect(v.slowdown, const Duration(milliseconds: 500));
      expect(v.recordFailure(), isTrue);
      expect(v.state, VaultState.locked);
      expect(v.psk, isNull);
      expect(v.tryConsume(), isFalse);
    });
    test('nové issue vynuluje stav', () {
      final v = PairingTokenVault(maxFailures: 1, clock: () => _now)..issue(_payload());
      v.recordFailure();
      v.issue(_payload());
      expect(v.state, VaultState.active);
      expect(v.failures, 0);
    });
  });

  group('zprávy', () {
    test('roundtrip', () {
      expect((PairingMessage.decode(const DecisionMessage(true).encode()) as DecisionMessage).accepted, isTrue);
      expect(PairingMessage.decode(const UnpairMessage().encode()), isA<UnpairMessage>());
      expect(PairingMessage.decode(const UnpairAckMessage().encode()), isA<UnpairAckMessage>());
    });
    test('odmítá cizí, neúplné, přebytečné a příliš dlouhé', () {
      Uint8List b(Object o) => Uint8List.fromList(utf8.encode(jsonEncode(o)));
      expect(() => PairingMessage.decode(b({'t': 'x'})), throwsFormatException);
      expect(() => PairingMessage.decode(b({'t': 'decision'})), throwsFormatException);
      expect(() => PairingMessage.decode(b({'t': 'decision', 'accepted': 'ano'})), throwsFormatException);
      expect(() => PairingMessage.decode(b({'t': 'unpair', 'x': 1})), throwsFormatException);
      expect(() => PairingMessage.decode(Uint8List(0)), throwsFormatException);
      expect(() => PairingMessage.decode(Uint8List(300)), throwsFormatException);
      expect(() => PairingMessage.decode(Uint8List.fromList([0xFF, 0xFE])), throwsFormatException);
    });
    test('název zařízení se čistí', () {
      expect(sanitizeDeviceName('  Telefon\u0000\n  '), 'Telefon');
      expect(sanitizeDeviceName('a\u202Eb'), 'ab');
      expect(sanitizeDeviceName('   '), isNull);
      expect(sanitizeDeviceName('x' * 100)!.length, 40);
      expect(sanitizeDeviceName(null), isNull);
    });
  });

  group('PairingController', () {
    late FakeTransport tr;
    late MemoryKv kv;
    late PairingController c;

    setUp(() {
      tr = FakeTransport();
      kv = MemoryKv();
      c = PairingController(
          identity: testIdentity(),
          transport: tr,
          store: PairedDeviceStore(kv),
          settings: PairingSettings(kv),
          clock: () => _now,
          peerTimeout: const Duration(milliseconds: 300));
      addTearDown(c.dispose);
    });

    Future<void> preload() async {
      await PairedDeviceStore(kv).save([PairedDevice(id: _peerFp, name: 'Starý', publicKey: 'AAAA')]);
      await c.load();
    }

    test('bez síťové vrstvy poctivě selže, qr se nezobrazí', () async {
      tr.unavailable = true;
      await c.startShowing();
      expect(c.phase, PairingPhase.failed);
      expect(c.failure, PairingFailure.unavailable);
      expect(c.qr, isNull);
    });

    test('bez místní sítě selže s vlastním důvodem', () async {
      tr.noNetwork = true;
      await c.startShowing();
      expect(c.failure, PairingFailure.noNetwork);
      tr.connectLink = FakeLink(_peerKey, _peerFp);
      await c.scan(_payload());
      expect(c.failure, PairingFailure.noNetwork);
    });

    test('nedostupné druhé zařízení', () async {
      tr.connectError = const PeerUnreachable();
      await c.scan(_payload());
      expect(c.failure, PairingFailure.unreachable);
    });

    test('QR nese adresu z transportu', () async {
      await c.startShowing();
      expect(c.qr!.payload.host, '192.168.0.10');
      expect(c.qr!.payload.port, 47631);
    });

    test('zobrazující: potvrzení dokončí párování a uloží zařízení', () async {
      await c.startShowing();
      expect(c.phase, PairingPhase.showingQr);
      final link = FakeLink(_peerKey, _peerFp);
      tr.pairingsCtrl.add(IncomingPairing(link, ' Telefon Vojty\n'));
      await pumpEventQueue();
      expect(c.phase, PairingPhase.awaitingConfirmation);
      expect(c.peerName, 'Telefon Vojty');
      expect(c.devices, isEmpty); // před potvrzením se nic neukládá
      await c.decide(true);
      expect(c.phase, PairingPhase.paired);
      expect(c.devices.single.id, _peerFp);
      expect(c.devices.single.host, '192.168.0.20');
      expect(c.devices.single.port, 47631);
      expect(link.sent.single, isA<DecisionMessage>());
      expect((await PairedDeviceStore(kv).load()).single.name, 'Telefon Vojty');
    });

    test('zobrazující: odmítnutí nic neuloží a vrátí se k qr', () async {
      await c.startShowing();
      final link = FakeLink(_peerKey, _peerFp);
      tr.pairingsCtrl.add(IncomingPairing(link, 'Cizí'));
      await pumpEventQueue();
      await c.decide(false);
      expect(c.phase, PairingPhase.showingQr);
      expect(c.devices, isEmpty);
      expect(link.closed, isTrue);
    });

    test('druhá souběžná žádost se zahodí', () async {
      await c.startShowing();
      final a = FakeLink(_peerKey, _peerFp), b = FakeLink(_peerKey, _peerFp);
      tr.pairingsCtrl.add(IncomingPairing(a, 'A'));
      tr.pairingsCtrl.add(IncomingPairing(b, 'B'));
      await pumpEventQueue();
      expect(c.peerName, 'A');
      expect(b.closed, isTrue);
      expect(a.closed, isFalse);
    });

    test('spárované zařízení + vypnutý spínač: qr se nezobrazí a skenování se odmítne', () async {
      await preload();
      await c.startShowing();
      expect(c.failure, PairingFailure.blocked);
      tr.connectLink = FakeLink(_peerKey, _peerFp);
      await c.scan(_payload());
      expect(c.failure, PairingFailure.blocked);
    });

    test('se zapnutým spínačem je další zařízení povoleno', () async {
      await preload();
      await PairingSettings(kv).setAllowAdditional(true);
      await c.startShowing();
      expect(c.phase, PairingPhase.showingQr);
    });

    test('skenující: potvrzení protistrany dokončí párování', () async {
      final link = FakeLink(_peerKey, _peerFp);
      tr.connectLink = link;
      tr.onConnected = (l) => Future.delayed(const Duration(milliseconds: 20), () => l.in_.add(const DecisionMessage(true)));
      await c.scan(_payload());
      expect(c.phase, PairingPhase.paired);
      expect(c.devices.single.id, _peerFp);
    });

    test('skenující: odmítnutí protistrany a vypršení čekání', () async {
      tr.connectLink = FakeLink(_peerKey, _peerFp);
      tr.onConnected = (l) => Future.delayed(const Duration(milliseconds: 20), () => l.in_.add(const DecisionMessage(false)));
      await c.scan(_payload());
      expect(c.failure, PairingFailure.rejected);
      tr.onConnected = null;
      await c.scan(_payload());
      expect(c.failure, PairingFailure.timeout);
      expect(c.devices, isEmpty);
    });

    test('skenující: neshoda otisku, prošlý qr a nedostupná síť nic neuloží', () async {
      tr.connectError = const FingerprintMismatch();
      await c.scan(_payload());
      expect(c.failure, PairingFailure.fingerprint);
      tr.connectError = null;
      tr.connectLink = FakeLink(Uint8List(32), 'JINYOTISK');
      await c.scan(_payload());
      expect(c.failure, PairingFailure.fingerprint);
      await c.scan(_payload(now: _now.subtract(const Duration(minutes: 10))));
      expect(c.failure, PairingFailure.expired);
      tr.unavailable = true;
      await c.scan(_payload());
      expect(c.failure, PairingFailure.unavailable);
      expect(c.devices, isEmpty);
    });

    test('odpojení dosažitelného zařízení smaže klíče i stav', () async {
      await preload();
      final link = FakeLink(_peerKey, _peerFp);
      tr.reconnectLink = link;
      final f = c.unpair(_peerFp);
      await pumpEventQueue();
      link.in_.add(const UnpairAckMessage());
      await f;
      expect(c.devices, isEmpty);
      expect(link.sent.single, isA<UnpairMessage>());
      expect(await PairedDeviceStore(kv).load(), isEmpty);
    });

    test('odpárování od druhé strany smaže zařízení a odpoví potvrzením', () async {
      await preload();
      await c.listenForPeers();
      final link = FakeLink(_peerKey, _peerFp);
      tr.knownCtrl.add(link);
      await pumpEventQueue();
      link.in_.add(const UnpairMessage());
      await pumpEventQueue();
      expect(c.devices, isEmpty);
      expect(link.sent.single, isA<UnpairAckMessage>());
    });

    test('odpojení nedosažitelného zařízení se označí jako čekající', () async {
      await preload();
      tr.reconnectLink = null;
      await c.unpair(_peerFp);
      expect(c.devices.single.state, PairedState.pendingUnpair);
      expect(c.activeDevices, isEmpty);
      expect(c.hasPendingUnpair, isTrue);
    });
  });
}
