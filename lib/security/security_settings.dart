import 'package:flutter/foundation.dart';
import '../pairing/paired_device.dart';

enum AuthMethod { face, password, fingerprint }

/// Nastavení > Zabezpečení (hodnoty). "Povolit další zařízení" drží PairingSettings.
class SecuritySettings extends ChangeNotifier {
  SecuritySettings(this._kv);
  final SecureKv _kv;
  static const _kRequire = 'security_require_auth_v1';
  static const _kMethod = 'security_method_v1';

  bool _require = false;
  AuthMethod _method = AuthMethod.password;
  bool get requireAuth => _require;
  AuthMethod get method => _method;

  Future<void> load() async {
    _require = (await _kv.read(_kRequire)) == 'true';
    final m = await _kv.read(_kMethod);
    _method = AuthMethod.values.firstWhere((e) => e.name == m, orElse: () => AuthMethod.password);
    notifyListeners();
  }

  Future<void> setRequireAuth(bool v) async {
    _require = v;
    await _kv.write(_kRequire, v ? 'true' : 'false');
    notifyListeners();
  }

  Future<void> setMethod(AuthMethod m) async {
    _method = m;
    await _kv.write(_kMethod, m.name);
    notifyListeners();
  }
}
