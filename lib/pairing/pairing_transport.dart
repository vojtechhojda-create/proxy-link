import 'dart:typed_data';
import '../qr/connection_payload.dart';
import 'paired_device.dart';
import 'pairing_messages.dart';
import 'token_vault.dart';

class FingerprintMismatch implements Exception {
  const FingerprintMismatch();
}

/// Síťová vrstva není k dispozici (nebo není implementována na této platformě).
class TransportUnavailable implements Exception {
  const TransportUnavailable();
}

/// Zařízení není v místní síti (žádná soukromá ipv4 adresa).
class NoNetwork implements Exception {
  const NoNetwork();
}

/// Druhé zařízení se nepodařilo zastihnout na adrese z qr.
class PeerUnreachable implements Exception {
  const PeerUnreachable();
}

class PairingEndpoint {
  const PairingEndpoint(this.host, this.port);
  final String host;
  final int port;
}

/// Šifrovaný kanál po úspěšném handshaku (Noise).
/// [messages] je jednoodběrový proud, který si zprávy do prvního odběratele pamatuje.
abstract interface class PairingLink {
  Uint8List get peerPublicKey;
  String get peerFingerprint;
  String? get peerName;
  String? get peerHost;
  int? get peerPort;
  Stream<PairingMessage> get messages;
  Future<void> send(PairingMessage m);
  Future<void> close();
}

class IncomingPairing {
  const IncomingPairing(this.link, this.peerName);
  final PairingLink link;

  /// Název skenujícího zařízení z ŠIFROVANÉ zprávy 3 (nedůvěryhodný text, použij sanitizeDeviceName).
  final String? peerName;
}

/// Jediné místo, které se dotýká sítě a šifrování.
/// - handshake Noise_XXpsk3_25519_ChaChaPoly_SHA256, psk z [PairingTokenVault.psk] (viz docs/protocol.md),
/// - iniciátor ověří otisk po zprávě 2 a při neshodě vyhodí [FingerprintMismatch] dřív, než pošle zprávu 3,
/// - responder při selhání handshaku zavolá vault.recordFailure() a před dalším pokusem počká vault.slowdown,
/// - [incomingPairings] vydá spojení až po úspěšném handshaku; spotřebování tokenu dělá volající (vault.tryConsume).
abstract interface class PairingTransport {
  /// Začne poslouchat (opakované volání jen vymění vault a funkci pro poznání známých zařízení)
  /// a vrátí adresu pro qr.
  Future<PairingEndpoint> startListening(PairingTokenVault vault, bool Function(String fingerprint) isKnownPeer);
  int? get listeningPort;
  Stream<IncomingPairing> get incomingPairings;

  /// Spojení od už spárovaného zařízení (handshake bez tokenu, klíč protistrany je ve spárovaných).
  Stream<PairingLink> get incomingKnown;
  Future<void> stopListening();

  Future<PairingLink> connect(ConnectionPayload target, {required String myDeviceName});

  /// Znovunavázání s už spárovaným zařízením na poslední známé adrese. null = nedosažitelné.
  Future<PairingLink?> reconnect(PairedDevice device);
}

/// Pro platformy bez síťové vrstvy: aplikace poctivě hlásí nedostupnost a nic nesimuluje.
class UnavailableTransport implements PairingTransport {
  const UnavailableTransport();
  @override
  Future<PairingEndpoint> startListening(PairingTokenVault vault, bool Function(String) isKnownPeer) =>
      Future.error(const TransportUnavailable());
  @override
  int? get listeningPort => null;
  @override
  Stream<IncomingPairing> get incomingPairings => const Stream.empty();
  @override
  Stream<PairingLink> get incomingKnown => const Stream.empty();
  @override
  Future<void> stopListening() async {}
  @override
  Future<PairingLink> connect(ConnectionPayload target, {required String myDeviceName}) =>
      Future.error(const TransportUnavailable());
  @override
  Future<PairingLink?> reconnect(PairedDevice device) => Future.error(const TransportUnavailable());
}
