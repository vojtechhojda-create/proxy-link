import 'dart:async';
import 'dart:typed_data';
import 'package:proxylink/pairing/device_identity.dart';
import 'package:proxylink/pairing/paired_device.dart';
import 'package:proxylink/pairing/pairing_messages.dart';
import 'package:proxylink/pairing/pairing_transport.dart';
import 'package:proxylink/pairing/token_vault.dart';
import 'package:proxylink/qr/connection_payload.dart';

/// POUZE PRO TESTY: paměťové úložiště a falešný transport. V aplikaci se nepoužívají.
class MemoryKv implements SecureKv {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}

class FakeLink implements PairingLink {
  FakeLink(this.peerPublicKey, this.peerFingerprint, {this.peerName, this.peerHost = '192.168.0.20', this.peerPort = 47631});
  @override
  final Uint8List peerPublicKey;
  @override
  final String peerFingerprint;
  @override
  final String? peerName;
  @override
  final String? peerHost;
  @override
  final int? peerPort;
  final in_ = StreamController<PairingMessage>.broadcast();
  final sent = <PairingMessage>[];
  bool closed = false;
  @override
  Stream<PairingMessage> get messages => in_.stream;
  @override
  Future<void> send(PairingMessage m) async => sent.add(m);
  @override
  Future<void> close() async => closed = true;
}

DeviceIdentity testIdentity() => DeviceIdentity(
      deviceCode: 'DEVTEST01',
      deviceName: 'test-telefon',
      publicKey: List<int>.filled(32, 7),
      privateKey: List<int>.filled(32, 1),
    );

class FakeTransport implements PairingTransport {
  final pairingsCtrl = StreamController<IncomingPairing>.broadcast();
  final knownCtrl = StreamController<PairingLink>.broadcast();
  Object? connectError;
  FakeLink? connectLink;
  void Function(FakeLink)? onConnected;
  FakeLink? reconnectLink; // null = nedosažitelné
  bool unavailable = false;
  bool noNetwork = false;
  PairingEndpoint endpoint = const PairingEndpoint('192.168.0.10', 47631);

  @override
  Future<PairingEndpoint> startListening(PairingTokenVault vault, bool Function(String) isKnownPeer) async {
    if (unavailable) throw const TransportUnavailable();
    if (noNetwork) throw const NoNetwork();
    return endpoint;
  }

  @override
  int? get listeningPort => endpoint.port;
  @override
  Stream<IncomingPairing> get incomingPairings => pairingsCtrl.stream;
  @override
  Stream<PairingLink> get incomingKnown => knownCtrl.stream;
  @override
  Future<void> stopListening() async {}

  @override
  Future<PairingLink> connect(ConnectionPayload target, {required String myDeviceName}) async {
    if (unavailable) throw const TransportUnavailable();
    if (connectError != null) throw connectError!;
    final l = connectLink!;
    onConnected?.call(l);
    return l;
  }

  @override
  Future<PairingLink?> reconnect(PairedDevice device) async => reconnectLink;
}

/// POUZE PRO TESTY: dvojice propojených odkazů. Zprávy procházejí encode/decode jako v síti.
class PipeLink implements PairingLink {
  PipeLink(this.peerFingerprint, {this.peerName});
  PipeLink? peer;
  final _in = StreamController<PairingMessage>();
  bool closed = false;
  @override
  final Uint8List peerPublicKey = Uint8List(32);
  @override
  final String peerFingerprint;
  @override
  final String? peerName;
  @override
  String? get peerHost => '192.168.0.2';
  @override
  int? get peerPort => 47631;
  @override
  Stream<PairingMessage> get messages => _in.stream;
  @override
  Future<void> send(PairingMessage m) async {
    if (closed) throw StateError('zavřeno');
    final p = peer!;
    if (!p._in.isClosed) p._in.add(PairingMessage.decode(m.encode()));
  }

  @override
  Future<void> close() async {
    closed = true;
    if (!_in.isClosed) await _in.close();
  }
}

(PipeLink, PipeLink) pipePair() {
  final a = PipeLink('A' * 52), b = PipeLink('B' * 52);
  a.peer = b;
  b.peer = a;
  return (a, b);
}
