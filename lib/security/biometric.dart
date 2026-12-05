import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Systémové biometrické ověření (android BiometricPrompt). Aplikace nevolí konkrétní biometrii:
/// použije se to, co má zařízení zapsané (typicky otisk prstu).
abstract interface class BiometricAuthenticator {
  Future<bool> get isAvailable;
  Future<bool> authenticate(String reason);
}

class LocalAuthBiometric implements BiometricAuthenticator {
  LocalAuthBiometric([LocalAuthentication? la]) : _la = la ?? LocalAuthentication();
  final LocalAuthentication _la;

  @override
  Future<bool> get isAvailable async {
    try {
      if (!await _la.isDeviceSupported() || !await _la.canCheckBiometrics) return false;
      return (await _la.getAvailableBiometrics()).isNotEmpty;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _la.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
    } on PlatformException {
      return false;
    }
  }
}

/// Pro platformy bez biometrie: nic se nenabízí.
class NoBiometric implements BiometricAuthenticator {
  const NoBiometric();
  @override
  Future<bool> get isAvailable async => false;
  @override
  Future<bool> authenticate(String reason) async => false;
}
