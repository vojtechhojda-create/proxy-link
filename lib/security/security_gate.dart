import 'biometric.dart';
import 'face.dart';
import 'password_store.dart';
import 'security_settings.dart';
import 'sensitive_action.dart';

/// Co se zobrazí v dialogu hesla.
class PasswordPromptInfo {
  const PasswordPromptInfo({required this.attempt, this.wrong = false, this.lockedFor});
  final int attempt;
  final bool wrong;
  final Duration? lockedFor;
}

typedef PasswordPrompt = Future<String?> Function(PasswordPromptInfo info);

/// Rozhoduje, zda se akce provede. Pravidla:
/// - ověřuje se jen při zapnutém "Ověřit při důležitých akcích",
/// - heslo je vždy záloha (po neúspěchu biometrie, při nedostupné biometrii nebo obličeji),
/// - kritické akce (odpárování, změna zabezpečení, smazání dat obličeje) nepustí obličej samotný,
/// - bez nastaveného hesla se zapnuté ověření nedá splnit, akce se zamítne (heslo se musí nastavit dřív).
class SecurityGate {
  SecurityGate({
    required this.settings,
    required this.password,
    required this.biometric,
    required this.face,
    required this.prompt,
    this.biometricTries = 3,
    this.passwordTries = 3,
  });

  final SecuritySettings settings;
  final PasswordStore password;
  final BiometricAuthenticator biometric;
  final FaceEmbedder face;
  final PasswordPrompt prompt;
  final int biometricTries, passwordTries;

  /// Důvod posledního zamítnutí pro UI (zamknuto, bez hesla, zrušeno).
  String? lastDenied;

  Future<bool> authorize(SensitiveAction action, {String reason = 'Potvrďte akci'}) async {
    lastDenied = null;
    if (!settings.requireAuth) return true;
    var method = settings.method;
    final bioOk = await biometric.isAvailable;
    if (method == AuthMethod.face && (action.isCritical || !face.isAvailable)) {
      method = bioOk ? AuthMethod.fingerprint : AuthMethod.password;
    }
    if (method == AuthMethod.fingerprint && !bioOk) method = AuthMethod.password;

    if (method == AuthMethod.fingerprint) {
      for (var i = 0; i < biometricTries; i++) {
        if (await biometric.authenticate(reason)) return true;
      }
    }
    return _byPassword();
  }

  Future<bool> _byPassword() async {
    if (!await password.isSet) {
      lastDenied = 'no_password';
      return false;
    }
    var wrong = false;
    for (var attempt = 1; attempt <= passwordTries; attempt++) {
      final pw = await prompt(PasswordPromptInfo(attempt: attempt, wrong: wrong));
      if (pw == null) {
        lastDenied = 'cancelled';
        return false;
      }
      final r = await password.verify(pw);
      switch (r) {
        case PasswordOk():
          return true;
        case PasswordLocked(:final remaining):
          lastDenied = 'locked';
          await prompt(PasswordPromptInfo(attempt: attempt, lockedFor: remaining));
          return false;
        case PasswordWrong():
          wrong = true;
      }
    }
    lastDenied = 'wrong';
    return false;
  }
}
