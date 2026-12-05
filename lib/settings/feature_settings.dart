import 'package:flutter/foundation.dart';
import '../pairing/paired_device.dart';

/// Režim služby na pozadí (android).
/// whileConnected (základní): služba běží jen po připojení a vypne se po odpojení.
/// auto: spustí se sama při startu aplikace, pokud je zařízení spárované (jen když to uživatel povolí).
enum BackgroundMode { whileConnected, auto }

/// Zapínání a vypínání funkcí (Nastavení > Funkce). Vypnutá funkce se nikde nenabízí a nepřijímá se.
class FeatureSettings extends ChangeNotifier {
  FeatureSettings(this._kv);
  final SecureKv _kv;
  static const _kSharing = 'feature_sharing_v1';
  static const _kMarketplace = 'feature_marketplace_v1';
  static const _kAutoUpdate = 'feature_auto_update_check_v1';
  static const _kBackground = 'feature_background_mode_v1';

  bool _sharing = true, _marketplace = false, _autoUpdate = false;
  BackgroundMode _background = BackgroundMode.whileConnected;

  bool get sharingEnabled => _sharing;
  bool get marketplaceEnabled => _marketplace;

  /// Síťový dotaz na aktualizace se spouští jen po akci uživatele, nebo když to výslovně zapne.
  bool get autoUpdateCheck => _autoUpdate;
  BackgroundMode get backgroundMode => _background;

  Future<void> load() async {
    _sharing = (await _kv.read(_kSharing)) != 'false';
    _marketplace = (await _kv.read(_kMarketplace)) == 'true';
    _autoUpdate = (await _kv.read(_kAutoUpdate)) == 'true';
    final b = await _kv.read(_kBackground);
    _background = BackgroundMode.values.firstWhere((e) => e.name == b, orElse: () => BackgroundMode.whileConnected);
    notifyListeners();
  }

  Future<void> _setBool(String key, bool v, void Function() apply) async {
    apply();
    await _kv.write(key, v ? 'true' : 'false');
    notifyListeners();
  }

  Future<void> setSharing(bool v) => _setBool(_kSharing, v, () => _sharing = v);
  Future<void> setMarketplace(bool v) => _setBool(_kMarketplace, v, () => _marketplace = v);
  Future<void> setAutoUpdateCheck(bool v) => _setBool(_kAutoUpdate, v, () => _autoUpdate = v);

  Future<void> setBackgroundMode(BackgroundMode m) async {
    _background = m;
    await _kv.write(_kBackground, m.name);
    notifyListeners();
  }
}
