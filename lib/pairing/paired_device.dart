import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum PairedState { active, pendingUnpair }

class PairedDevice {
  const PairedDevice({
    required this.id,
    required this.name,
    required this.publicKey,
    this.state = PairedState.active,
    this.host,
    this.port,
  });

  /// id = otisk veřejného klíče protistrany
  final String id;
  final String name;
  final String publicKey; // base64
  final PairedState state;

  /// Poslední známá adresa protistrany v místní síti (může zastarat, např. po změně DHCP).
  final String? host;
  final int? port;

  PairedDevice copyWith({PairedState? state, String? host, int? port}) => PairedDevice(
      id: id,
      name: name,
      publicKey: publicKey,
      state: state ?? this.state,
      host: host ?? this.host,
      port: port ?? this.port);

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'publicKey': publicKey, 'state': state.name, 'host': host, 'port': port};

  factory PairedDevice.fromJson(Map<String, dynamic> j) => PairedDevice(
        id: j['id'] as String,
        name: j['name'] as String,
        publicKey: j['publicKey'] as String,
        state: PairedState.values.firstWhere((s) => s.name == j['state'], orElse: () => PairedState.active),
        host: j['host'] as String?,
        port: j['port'] as int?,
      );
}

/// Úložiště klíč-hodnota za klíči systému (android keystore, ios/macOS keychain, windows credential manager).
abstract interface class SecureKv {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureKv implements SecureKv {
  const FlutterSecureKv([this._s = const FlutterSecureStorage()]);
  final FlutterSecureStorage _s;
  @override
  Future<String?> read(String key) => _s.read(key: key);
  @override
  Future<void> write(String key, String value) => _s.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _s.delete(key: key);
}

class PairedDeviceStore {
  PairedDeviceStore(this._kv);
  final SecureKv _kv;
  static const _key = 'paired_devices_v1';

  Future<List<PairedDevice>> load() async {
    final raw = await _kv.read(_key);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).map((e) => PairedDevice.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return []; // poškozená data se nesmí stát důvodem pádu
    }
  }

  Future<void> save(List<PairedDevice> devices) =>
      _kv.write(_key, jsonEncode(devices.map((d) => d.toJson()).toList()));
}

/// Spínač "Povolit další zařízení". Výchozí hodnota je VYPNUTO (opatrnější).
class PairingSettings {
  PairingSettings(this._kv);
  final SecureKv _kv;
  static const _key = 'allow_additional_devices';

  Future<bool> allowAdditional() async => (await _kv.read(_key)) == 'true';
  Future<void> setAllowAdditional(bool v) => _kv.write(_key, v ? 'true' : 'false');
}
