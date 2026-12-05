import 'dart:typed_data';
import '../qr/connection_payload.dart';
import 'pairing_crypto.dart';

enum VaultState { empty, active, used, expired, locked }

/// Jednorázový token na zobrazujícím zařízení.
/// - na disk ani do logu se nic neukládá; v paměti je jen odvozené psk, nejdéle po dobu platnosti qr,
///   po použití / vypršení / zámku se přepíše nulami,
/// - [tryConsume] je synchronní (bez await mezi kontrolou a změnou stavu), takže dvě souběžné
///   žádosti v jednom isolate nemohou token použít obě,
/// - po [maxFailures] chybných pokusech se qr zneplatní, předtím se každý další pokus zpomaluje
///   ([slowdown], dodržuje ho transportní vrstva).
/// Poznámka: zadání chce "uložit jen hash tokenu"; protože token slouží jako psk handshaku, musí
/// responder jeho odvozeninu v RAM mít. Důkaz znalosti ověřuje AEAD tag handshaku (konstantní čas v knihovně).
class PairingTokenVault {
  PairingTokenVault({this.maxFailures = 5, DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final int maxFailures;

  /// Zavolá se, když se qr zneplatní limitem chybných pokusů.
  void Function()? onLocked;
  final DateTime Function() _clock;
  Uint8List? _psk;
  int _validTo = 0;
  int _failures = 0;
  VaultState _state = VaultState.empty;

  VaultState get state {
    _expireIfNeeded();
    return _state;
  }

  int get failures => _failures;

  /// Prodleva před dalším pokusem po chybných pokusech (250 ms, 500 ms, 1 s, ...).
  Duration get slowdown => _failures == 0 ? Duration.zero : Duration(milliseconds: 250 * (1 << (_failures - 1)));

  void issue(ConnectionPayload p) {
    _wipe();
    _psk = derivePairingPsk(p.token);
    _validTo = p.validTo;
    _failures = 0;
    _state = VaultState.active;
  }

  /// psk pro handshake; null, pokud token není aktivní.
  Uint8List? get psk {
    _expireIfNeeded();
    return _state == VaultState.active ? _psk : null;
  }

  /// Atomicky spotřebuje token po úspěšném handshaku. true jen jednou.
  bool tryConsume() {
    _expireIfNeeded();
    if (_state != VaultState.active) return false;
    _state = VaultState.used;
    _wipe();
    return true;
  }

  /// Zaznamená chybný pokus. Vrací true, pokud se tím qr zneplatnilo (limit překročen).
  bool recordFailure() {
    _expireIfNeeded();
    if (_state != VaultState.active) return _state == VaultState.locked;
    _failures++;
    if (_failures >= maxFailures) {
      _state = VaultState.locked;
      _wipe();
      onLocked?.call();
      return true;
    }
    return false;
  }

  void invalidate() {
    _wipe();
    _state = VaultState.empty;
  }

  void _expireIfNeeded() {
    if (_state == VaultState.active && _clock().toUtc().millisecondsSinceEpoch ~/ 1000 > _validTo) {
      _state = VaultState.expired;
      _wipe();
    }
  }

  void _wipe() {
    final p = _psk;
    if (p != null) p.fillRange(0, p.length, 0);
    _psk = null;
  }
}
