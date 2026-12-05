import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import '../qr/connection_payload.dart';
import 'device_identity.dart';
import 'noise/noise.dart';
import 'paired_device.dart';
import 'pairing_crypto.dart';
import 'pairing_messages.dart';
import 'pairing_transport.dart';
import 'token_vault.dart';

/// Rámce po tcp: 2 bajty délky (big endian) + data, max 65535 B (limit zprávy Noise).
class FramedConnection {
  FramedConnection(this.socket) {
    socket.listen(_onData, onError: (_) => _close(), onDone: _close, cancelOnError: true);
  }
  final Socket socket;
  final _frames = StreamController<Uint8List>();
  late final StreamIterator<Uint8List> _it = StreamIterator(_frames.stream);
  Uint8List _acc = Uint8List(0);
  bool _closed = false;

  String get remoteHost => socket.remoteAddress.address;

  void _onData(Uint8List d) {
    _acc = _acc.isEmpty ? d : Uint8List.fromList([..._acc, ...d]);
    while (_acc.length >= 2) {
      final len = (_acc[0] << 8) | _acc[1];
      if (_acc.length < 2 + len) break;
      if (!_frames.isClosed) _frames.add(Uint8List.fromList(_acc.sublist(2, 2 + len)));
      _acc = Uint8List.fromList(_acc.sublist(2 + len));
    }
  }

  void _close() {
    if (!_frames.isClosed) _frames.close();
  }

  /// Další rámec; při zavření spojení nebo vypršení času vyhodí výjimku.
  Future<Uint8List> next([Duration? timeout]) async {
    final f = timeout == null ? _it.moveNext() : _it.moveNext().timeout(timeout);
    if (!await f) throw const SocketException('spojení zavřeno');
    return _it.current;
  }

  Future<void> send(List<int> frame) async {
    if (frame.length > 0xFFFF) throw ArgumentError('rámec je příliš velký');
    socket.add([frame.length >> 8, frame.length & 0xFF, ...frame]);
    await socket.flush();
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _close();
    try {
      // socket.close() může čekat na zavření druhé strany; nesmí zablokovat volajícího
      await socket.close().timeout(const Duration(seconds: 1));
    } catch (_) {}
    socket.destroy();
  }
}

class LanLink implements PairingLink {
  LanLink(this._conn, this._session, {this.peerName, this.peerPort}) {
    _pump();
  }

  final FramedConnection _conn;
  final NoiseSession _session;
  final _ctrl = StreamController<PairingMessage>(); // jednoodběrový, pamatuje si zprávy do prvního odběratele

  @override
  final String? peerName;
  @override
  final int? peerPort;
  @override
  String? get peerHost => _conn.remoteHost;
  @override
  Uint8List get peerPublicKey => _session.remoteStatic;
  @override
  String get peerFingerprint => fingerprintOf(_session.remoteStatic);
  @override
  Stream<PairingMessage> get messages => _ctrl.stream;

  Future<void> _pump() async {
    try {
      while (true) {
        final frame = await _conn.next();
        final plain = await _session.recv.decrypt(const [], frame);
        _ctrl.add(PairingMessage.decode(plain));
      }
    } catch (_) {
      await close();
    }
  }

  @override
  Future<void> send(PairingMessage m) async =>
      _conn.send(await _session.send.encrypt(const [], m.encode()));

  @override
  Future<void> close() async {
    await _conn.close();
    // close() jednoodběrového proudu bez odběratele se nikdy nedokončí, proto bez await
    if (!_ctrl.isClosed) unawaited(_ctrl.close());
  }
}

/// Síťová vrstva v místní síti: tcp + Noise. Bez relay, bez cloudu.
/// První rámec klienta: 1 bajt typu (1 = párování XXpsk3, 2 = znovunavázání XX) + zpráva 1 handshaku.
class LanTransport implements PairingTransport {
  LanTransport({required this.identity, this.preferredPort = 47631});

  final DeviceIdentity identity;
  final int preferredPort;
  static const _step = Duration(seconds: 5);

  ServerSocket? _server;
  PairingTokenVault? _vault;
  bool Function(String)? _isKnown;
  final _pairings = StreamController<IncomingPairing>.broadcast();
  final _known = StreamController<PairingLink>.broadcast();

  @override
  Stream<IncomingPairing> get incomingPairings => _pairings.stream;
  @override
  Stream<PairingLink> get incomingKnown => _known.stream;
  @override
  int? get listeningPort => _server?.port;

  /// První soukromá ipv4 adresa (wi-fi, ethernet, hotspot). Bez ní není místní síť.
  static Future<String?> localIPv4() async {
    final ifs = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
    String? fallback;
    for (final i in ifs) {
      for (final a in i.addresses) {
        if (!ConnectionPayload.isPrivateIPv4(a.address)) continue;
        final n = i.name.toLowerCase();
        if (n.contains('wlan') || n.startsWith('en') || n.contains('wi-fi') || n.contains('ap')) return a.address;
        fallback ??= a.address;
      }
    }
    return fallback;
  }

  @override
  Future<PairingEndpoint> startListening(PairingTokenVault vault, bool Function(String) isKnownPeer) async {
    _vault = vault;
    _isKnown = isKnownPeer;
    final ip = await localIPv4();
    if (ip == null) throw const NoNetwork();
    if (_server == null) {
      try {
        _server = await ServerSocket.bind(InternetAddress.anyIPv4, preferredPort);
      } on SocketException {
        _server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
      }
      _server!.listen((s) => unawaited(_handle(s)));
    }
    return PairingEndpoint(ip, _server!.port);
  }

  @override
  Future<void> stopListening() async {
    final s = _server;
    _server = null;
    await s?.close();
  }

  // ---- responder ----

  Future<void> _handle(Socket socket) async {
    final conn = FramedConnection(socket);
    try {
      final first = await conn.next(_step);
      if (first.length < 2) throw const FormatException('rámec');
      final type = first[0];
      final m1 = first.sublist(1);
      if (type == 1) {
        await _acceptPairing(conn, m1);
      } else if (type == 2) {
        await _acceptKnown(conn, m1);
      } else {
        throw const FormatException('typ');
      }
    } catch (_) {
      await conn.close(); // nic se neodpovídá, nic se neprozrazuje
    }
  }

  Future<void> _acceptPairing(FramedConnection conn, Uint8List m1) async {
    final vault = _vault;
    final psk = vault?.psk;
    if (vault == null || psk == null) throw const FormatException('qr není aktivní');
    final pskCopy = Uint8List.fromList(psk); // vault ho při zneplatnění přepíše nulami
    if (vault.slowdown > Duration.zero) await Future<void>.delayed(vault.slowdown);
    final hs = await NoiseHandshake.create(initiator: false, staticPrivate: identity.privateKey, psk: pskCopy);
    try {
      await hs.read(m1);
      await conn.send(await hs.write());
      final payload = await hs.read(await conn.next(_step));
      final hello = PairingMessage.decode(payload);
      if (hello is! HelloMessage) throw const NoiseException('hello');
      final session = hs.finish();
      final link = LanLink(conn, session, peerName: hello.name, peerPort: hello.port == 0 ? null : hello.port);
      await link.send(HelloMessage(identity.deviceName, listeningPort ?? 0));
      _pairings.add(IncomingPairing(link, hello.name));
    } on NoiseException {
      vault.recordFailure(); // špatný token nebo poškozená zpráva
      rethrow;
    } finally {
      pskCopy.fillRange(0, pskCopy.length, 0);
    }
  }

  Future<void> _acceptKnown(FramedConnection conn, Uint8List m1) async {
    final hs = await NoiseHandshake.create(initiator: false, staticPrivate: identity.privateKey);
    await hs.read(m1);
    await conn.send(await hs.write());
    await hs.read(await conn.next(_step));
    final session = hs.finish();
    if (!(_isKnown?.call(fingerprintOf(session.remoteStatic)) ?? false)) throw const NoiseException('neznámé zařízení');
    _known.add(LanLink(conn, session));
  }

  // ---- iniciátor ----

  Future<FramedConnection> _open(String host, int port) async {
    if (!ConnectionPayload.isPrivateIPv4(host)) throw const PeerUnreachable();
    try {
      return FramedConnection(await Socket.connect(host, port, timeout: _step));
    } on SocketException {
      throw const PeerUnreachable();
    } on TimeoutException {
      throw const PeerUnreachable();
    }
  }

  @override
  Future<PairingLink> connect(ConnectionPayload target, {required String myDeviceName}) async {
    final conn = await _open(target.host, target.port);
    try {
      final psk = derivePairingPsk(target.token);
      final hs = await NoiseHandshake.create(initiator: true, staticPrivate: identity.privateKey, psk: psk);
      await conn.send([1, ...await hs.write()]);
      await hs.read(await conn.next(_step));
      if (fingerprintOf(hs.remoteStatic!) != target.fingerprint) {
        throw const FingerprintMismatch(); // zpráva 3 (důkaz znalosti tokenu) se vůbec neodešle
      }
      await conn.send(await hs.write(HelloMessage(myDeviceName, listeningPort ?? 0).encode()));
      final session = hs.finish();
      final hello = PairingMessage.decode(await session.recv.decrypt(const [], await conn.next(_step)));
      if (hello is! HelloMessage) throw const NoiseException('hello');
      psk.fillRange(0, psk.length, 0);
      return LanLink(conn, session, peerName: sanitizeDeviceName(hello.name), peerPort: hello.port == 0 ? null : hello.port);
    } catch (e) {
      await conn.close();
      if (e is TimeoutException || e is SocketException) throw const PeerUnreachable();
      rethrow;
    }
  }

  @override
  Future<PairingLink?> reconnect(PairedDevice device) async {
    final host = device.host, port = device.port;
    if (host == null || port == null) return null;
    FramedConnection? conn;
    try {
      conn = await _open(host, port);
      final hs = await NoiseHandshake.create(initiator: true, staticPrivate: identity.privateKey);
      await conn.send([2, ...await hs.write()]);
      await hs.read(await conn.next(_step));
      if (fingerprintOf(hs.remoteStatic!) != device.id) {
        await conn.close();
        return null;
      }
      await conn.send(await hs.write());
      return LanLink(conn, hs.finish(), peerName: device.name, peerPort: port);
    } catch (_) {
      await conn?.close();
      return null;
    }
  }
}
