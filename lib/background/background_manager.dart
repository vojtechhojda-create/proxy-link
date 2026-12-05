import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../pairing/pairing_controller.dart';
import '../settings/feature_settings.dart';

/// Foreground služba androidu (typ connectedDevice, trvalé upozornění). Text upozornění je v android zdrojích
/// řetězců (res/values), ne v kódu.
abstract interface class BackgroundService {
  bool get supported;
  Future<bool> start();
  Future<void> stop();
}

class MethodChannelBackgroundService implements BackgroundService {
  static const _ch = MethodChannel('proxylink/background');

  @override
  bool get supported => Platform.isAndroid;

  @override
  Future<bool> start() async {
    try {
      return (await _ch.invokeMethod<bool>('start')) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _ch.invokeMethod<void>('stop');
    } on PlatformException {/* nic */} on MissingPluginException {/* nic */}
  }
}

/// Žádné trvalé běžení na pozadí. Pravidla:
/// - služba běží jen, když je spárované aktivní zařízení,
/// - základní režim (whileConnected): služba se spustí až po připojení v této relaci ([engage]) a po odpojení se vypne,
/// - režim auto (jen když ho uživatel zapne): spustí se sama, když je zařízení spárované,
/// - když se služba nepodaří spustit, stav se nezaměňuje za úspěch ([running] je false).
class BackgroundManager extends ChangeNotifier {
  BackgroundManager({required this.service, required this.features, required this.pairing}) {
    features.addListener(_sync);
    pairing.addListener(_onPairing);
  }

  final BackgroundService service;
  final FeatureSettings features;
  final PairingController pairing;

  bool _engaged = false;
  bool _running = false;
  bool _syncing = false;
  PairingPhase _lastPhase = PairingPhase.idle;

  bool get running => _running;

  /// Připojení proběhlo (spárování nebo úspěšné odeslání na připojené zařízení).
  void engage() {
    _engaged = true;
    _sync();
  }

  void _onPairing() {
    if (pairing.phase == PairingPhase.paired && _lastPhase != PairingPhase.paired) _engaged = true;
    _lastPhase = pairing.phase;
    _sync();
  }

  bool get _shouldRun {
    if (!service.supported || pairing.activeDevices.isEmpty) return false;
    return features.backgroundMode == BackgroundMode.auto || _engaged;
  }

  Future<void> _sync() async {
    if (_syncing) return;
    _syncing = true;
    try {
      if (pairing.activeDevices.isEmpty) _engaged = false; // po odpojení se základní režim vrací do výchozího stavu
      final want = _shouldRun;
      if (want && !_running) {
        _running = await service.start();
        notifyListeners();
      } else if (!want && _running) {
        await service.stop();
        _running = false;
        notifyListeners();
      }
    } finally {
      _syncing = false;
    }
  }

  /// Volat při startu aplikace (režim auto spustí službu hned, pokud je zařízení spárované).
  Future<void> start() => _sync();

  @override
  void dispose() {
    features.removeListener(_sync);
    pairing.removeListener(_onPairing);
    super.dispose();
  }
}
