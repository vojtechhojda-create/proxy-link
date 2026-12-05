import 'package:flutter/foundation.dart';
import '../design/tokens.dart';
import '../pairing/paired_device.dart';

/// Nastavení > Vzhled: jen motiv (čtyři motivy, mění se jen akcent).
class AppearanceSettings extends ChangeNotifier {
  AppearanceSettings(this._kv);
  final SecureKv _kv;
  static const _key = 'appearance_theme_v1';

  ProxyAccent _accent = ProxyAccent.brand;
  ProxyAccent get accent => _accent;

  Future<void> load() async {
    final v = await _kv.read(_key);
    _accent = ProxyAccent.values.firstWhere((e) => e.name == v, orElse: () => ProxyAccent.brand);
    notifyListeners();
  }

  Future<void> setAccent(ProxyAccent a) async {
    _accent = a;
    await _kv.write(_key, a.name);
    notifyListeners();
  }
}
