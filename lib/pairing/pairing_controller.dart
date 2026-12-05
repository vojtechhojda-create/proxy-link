import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../qr/connection_payload.dart';
import '../qr/connection_qr_controller.dart';
import 'device_identity.dart';
import 'paired_device.dart';
import 'pairing_messages.dart';
import 'pairing_transport.dart';
import 'token_vault.dart';
import '../security/sensitive_action.dart';

enum PairingPhase { idle, showingQr, awaitingConfirmation, connecting, awaitingPeer, paired, failed }

enum PairingFailure { none, blocked, unavailable, noNetwork, unreachable, fingerprint, locked, expired, rejected, timeout, invalid }

/// Tok připojení: zobrazující zařízení ukáže qr, skenující se připojí, zobrazující zařízení
/// ukáže potvrzení s názvem skenujícího a párování se dokončí až po potvrzení.
/// Nic nesimuluje: bez síťové vrstvy ([UnavailableTransport]) skončí ve stavu failed/unavailable.
class PairingController extends ChangeNotifier {
  PairingController({
    required this.identity,
    required this.transport,
    required this.store,
    required this.settings,
    DateTime Function()? clock,
    this.peerTimeout = const Duration(seconds: 30),
    this.authorizer,
  }) : _clock = clock ?? DateTime.now {
    vault = PairingTokenVault(clock: _clock)..onLocked = _onVaultLocked;
  }

  final DeviceIdentity identity;
  final PairingTransport transport;
  final PairedDeviceStore store;
  final PairingSettings settings;
  final DateTime Function() _clock;
  final Duration peerTimeout;

  /// Ověření důležitých akcí (SecurityGate); null = bez ověření.
  final Future<bool> Function(SensitiveAction)? authorizer;
  late final PairingTokenVault vault;

  PairingPhase phase = PairingPhase.idle;
  PairingFailure failure = PairingFailure.none;
  String? peerName;
  List<PairedDevice> devices = const [];

  ConnectionQrController? _qr;
  StreamSubscription<IncomingPairing>? _incoming;
  StreamSubscription<PairingLink>? _knownSub;
  PairingLink? _pending;

  /// Háček pro zprávy od spárovaných zařízení jiné než odpárování (sdílení, fáze 4).
  void Function(PairingLink link, PairingMessage message)? onKnownMessage;

  ConnectionQrController? get qr => _qr;
  List<PairedDevice> get activeDevices => devices.where((d) => d.state == PairedState.active).toList();
  bool get hasPendingUnpair => devices.any((d) => d.state == PairedState.pendingUnpair);

  Future<void> load() async {
    devices = await store.load();
    notifyListeners();
  }

  /// Je jedno zařízení spárované a spínač "Povolit další zařízení" vypnutý, párování se odmítá (na obou stranách).
  Future<bool> _allowed() async => activeDevices.isEmpty || await settings.allowAdditional();

  // ---- zobrazující zařízení ----

  bool _isKnownPeer(String fingerprint) => devices.any((d) => d.id == fingerprint);

  /// Začne poslouchat v místní síti (jednou) a vrátí adresu pro qr.
  Future<PairingEndpoint> _listen() async {
    final ep = await transport.startListening(vault, _isKnownPeer);
    _knownSub ??= transport.incomingKnown.listen(_onKnownLink);
    return ep;
  }

  PairingFailure _failureOf(Object e) => switch (e) {
        TransportUnavailable() => PairingFailure.unavailable,
        NoNetwork() => PairingFailure.noNetwork,
        PeerUnreachable() => PairingFailure.unreachable,
        FingerprintMismatch() => PairingFailure.fingerprint,
        _ => PairingFailure.invalid,
      };

  /// Spustí příjem od spárovaných zařízení (např. odpárování), když qr nezobrazujeme.
  Future<void> listenForPeers() async {
    try {
      await _listen();
    } catch (_) {/* bez sítě se znovu zkusí při dalším použití */}
  }

  Future<void> startShowing() async {
    if (!await _allowed()) return _fail(PairingFailure.blocked);
    _stopShowing();
    final PairingEndpoint ep;
    try {
      ep = await _listen();
    } catch (e) {
      return _fail(_failureOf(e));
    }
    final qr = ConnectionQrController(
        deviceCode: identity.deviceCode,
        fingerprint: identity.fingerprint,
        host: ep.host,
        port: ep.port,
        clock: _clock);
    _qr = qr;
    vault.issue(qr.payload);
    qr.addListener(_onQrChanged);
    _incoming = transport.incomingPairings.listen(_onIncoming, onError: _onIncomingError);
    failure = PairingFailure.none;
    phase = PairingPhase.showingQr;
    notifyListeners();
  }

  void _onQrChanged() {
    if (_qr == null) return;
    vault.issue(_qr!.payload); // po vypršení nebo po použití hned nový obsah
    notifyListeners();
  }

  void _onIncomingError(Object e) {
    _stopShowing();
    _fail(_failureOf(e));
  }

  void _onVaultLocked() => scheduleMicrotask(checkLock);

  void _onKnownLink(PairingLink link) {
    link.messages.listen((m) async {
      if (m is UnpairMessage) {
        try {
          await link.send(const UnpairAckMessage());
        } catch (_) {}
        await handlePeerUnpair(link.peerFingerprint);
        await link.close();
      } else {
        onKnownMessage?.call(link, m);
      }
    }, onError: (_) {});
  }

  /// Zneplatnění po překročení limitu chybných pokusů (volá transport přes vault.recordFailure()).
  void checkLock() {
    if (phase == PairingPhase.showingQr && vault.state == VaultState.locked) {
      _qr?.regenerate(); // nový obsah qr, starý je zneplatněn
      failure = PairingFailure.locked;
      notifyListeners();
    }
  }

  Future<void> _onIncoming(IncomingPairing inc) async {
    // kontrola fáze a spotřeba tokenu proběhnou synchronně, takže druhá souběžná žádost už neprojde
    if (phase != PairingPhase.showingQr || !vault.tryConsume()) {
      unawaited(inc.link.close());
      return;
    }
    _pending = inc.link;
    peerName = sanitizeDeviceName(inc.peerName);
    phase = PairingPhase.awaitingConfirmation;
    _qr?.regenerate(); // starý obsah qr je mrtvý
    notifyListeners();
    if (!await _allowed()) {
      await decide(false);
      _fail(PairingFailure.blocked);
    }
  }

  /// Potvrzení (nebo odmítnutí) skenujícího zařízení.
  Future<void> decide(bool accept) async {
    final link = _pending;
    if (link == null || phase != PairingPhase.awaitingConfirmation) return;
    _pending = null;
    var ok = accept;
    if (ok && authorizer != null) ok = await authorizer!(SensitiveAction.acceptDevice);
    try {
      await link.send(DecisionMessage(accept));
    } catch (_) {
      ok = false;
    }
    if (ok) {
      await _remember(PairedDevice(
        id: link.peerFingerprint,
        name: peerName ?? link.peerFingerprint.substring(0, 8),
        publicKey: base64.encode(link.peerPublicKey),
        host: link.peerHost,
        port: link.peerPort,
      ));
      _stopShowing();
      phase = PairingPhase.paired;
    } else {
      phase = PairingPhase.showingQr;
    }
    unawaited(link.close());
    notifyListeners();
  }

  // ---- skenující zařízení ----

  Future<void> scan(ConnectionPayload target) async {
    if (!await _allowed()) return _fail(PairingFailure.blocked);
    if (!target.isValidAt(_clock())) return _fail(PairingFailure.expired);
    _stopShowing();
    failure = PairingFailure.none;
    phase = PairingPhase.connecting;
    notifyListeners();
    final PairingLink link;
    try {
      await _listen(); // naslouchání nutné, aby druhá strana znala náš port pro pozdější připojení
      link = await transport.connect(target, myDeviceName: identity.deviceName);
    } catch (e) {
      return _fail(_failureOf(e));
    }
    if (link.peerFingerprint != target.fingerprint) {
      unawaited(link.close());
      return _fail(PairingFailure.fingerprint);
    }
    phase = PairingPhase.awaitingPeer;
    notifyListeners();
    try {
      final m = await link.messages.first.timeout(peerTimeout);
      if (m is DecisionMessage && m.accepted) {
        await _remember(PairedDevice(
          id: link.peerFingerprint,
          name: sanitizeDeviceName(link.peerName) ?? target.deviceCode,
          publicKey: base64.encode(link.peerPublicKey),
          host: link.peerHost,
          port: link.peerPort,
        ));
        phase = PairingPhase.paired;
        notifyListeners();
      } else {
        _fail(PairingFailure.rejected);
      }
    } on TimeoutException {
      _fail(PairingFailure.timeout);
    } catch (_) {
      _fail(PairingFailure.invalid);
    } finally {
      unawaited(link.close());
    }
  }

  // ---- odpojení ----

  /// Odpárování smaže klíče a stav na obou stranách, když je druhé zařízení dosažitelné;
  /// jinak se zařízení označí jako čekající a dokončí se při dalším pokusu.
  Future<void> unpair(String id) async {
    final i = devices.indexWhere((d) => d.id == id);
    if (i < 0) return;
    if (authorizer != null && !await authorizer!(SensitiveAction.unpair)) return;
    final d = devices[i];
    if (await _tryUnpairPeer(d)) {
      await _save(devices.where((x) => x.id != id).toList());
    } else {
      await _save([for (final x in devices) x.id == id ? x.copyWith(state: PairedState.pendingUnpair) : x]);
    }
  }

  /// Spojení s už spárovaným zařízením (např. pro sdílení). null = nedosažitelné.
  Future<PairingLink?> openLink(PairedDevice d) => transport.reconnect(d).catchError((_) => null);

  Future<void> retryPendingUnpairs() async {
    for (final d in devices.where((d) => d.state == PairedState.pendingUnpair).toList()) {
      if (await _tryUnpairPeer(d)) await _save(devices.where((x) => x.id != d.id).toList());
    }
  }

  /// Druhá strana odpárovala (zpráva přišla po opětovném navázání): smaž klíče a stav u sebe.
  Future<void> handlePeerUnpair(String id) => _save(devices.where((x) => x.id != id).toList());

  Future<bool> _tryUnpairPeer(PairedDevice d) async {
    PairingLink? link;
    try {
      link = await transport.reconnect(d);
      if (link == null) return false;
      await link.send(const UnpairMessage());
      final m = await link.messages.first.timeout(const Duration(seconds: 5));
      return m is UnpairAckMessage;
    } catch (_) {
      return false;
    } finally {
      if (link != null) unawaited(link.close());
    }
  }

  // ---- společné ----

  Future<void> _remember(PairedDevice d) =>
      _save([...devices.where((x) => x.id != d.id), d]);

  Future<void> _save(List<PairedDevice> list) async {
    devices = list;
    await store.save(list);
    notifyListeners();
  }

  void _fail(PairingFailure f) {
    failure = f;
    phase = PairingPhase.failed;
    notifyListeners();
  }

  void reset() {
    _stopShowing();
    failure = PairingFailure.none;
    phase = PairingPhase.idle;
    notifyListeners();
  }

  void _stopShowing() {
    _incoming?.cancel();
    _incoming = null;
    _qr?.removeListener(_onQrChanged);
    _qr?.dispose();
    _qr = null;
    vault.invalidate();
  }

  @override
  void dispose() {
    _stopShowing();
    _knownSub?.cancel();
    unawaited(transport.stopListening());
    final p = _pending;
    if (p != null) unawaited(p.close());
    super.dispose();
  }
}
