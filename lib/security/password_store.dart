import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import '../pairing/paired_device.dart';
import '../pairing/pairing_crypto.dart';

/// Parametry Argon2id. Výchozí hodnoty odpovídají minimu doporučení OWASP (19 MiB, 2 průchody, 1 vlákno).
/// Ukládají se spolu s hashem, takže je jde později zvýšit bez ztráty starých hesel.
/// Rychlost na zařízeních se nezměřila; čistý dart je pomalejší než nativní kód.
class Argon2Params {
  const Argon2Params({this.memoryKiB = 19456, this.iterations = 2, this.parallelism = 1});
  final int memoryKiB, iterations, parallelism;
}

typedef Kdf = Future<Uint8List> Function(String password, Uint8List salt, Argon2Params params);

Future<Uint8List> argon2idDirect(String password, Uint8List salt, Argon2Params p) async {
  final algo = Argon2id(memory: p.memoryKiB, iterations: p.iterations, parallelism: p.parallelism, hashLength: 32);
  final key = await algo.deriveKeyFromPassword(password: password, nonce: salt);
  return Uint8List.fromList(await key.extractBytes());
}

class _KdfArgs {
  const _KdfArgs(this.password, this.salt, this.params);
  final String password;
  final Uint8List salt;
  final Argon2Params params;
}

Future<Uint8List> _kdfJob(_KdfArgs a) => argon2idDirect(a.password, a.salt, a.params);

/// Výchozí: výpočet mimo hlavní vlákno.
Future<Uint8List> argon2idInIsolate(String password, Uint8List salt, Argon2Params p) =>
    compute(_kdfJob, _KdfArgs(password, salt, p));

sealed class PasswordCheck {
  const PasswordCheck();
}

final class PasswordOk extends PasswordCheck {
  const PasswordOk();
}

final class PasswordWrong extends PasswordCheck {
  const PasswordWrong(this.failures);
  final int failures;
}

final class PasswordLocked extends PasswordCheck {
  const PasswordLocked(this.remaining);
  final Duration remaining;
}

/// Heslo: ukládá se jen odvozený hash (Argon2id, náhodná sůl) v bezpečném úložišti.
/// Po 5 chybných pokusech se ověřování zamkne a prodleva se zdvojnásobuje (30 s ... max 1 h).
class PasswordStore {
  PasswordStore(this._kv, {this.params = const Argon2Params(), Kdf? kdf, DateTime Function()? clock})
      : _kdf = kdf ?? argon2idInIsolate,
        _clock = clock ?? DateTime.now;

  final SecureKv _kv;
  final Argon2Params params;
  final Kdf _kdf;
  final DateTime Function() _clock;

  static const _kRecord = 'password_v1';
  static const _kAttempts = 'password_attempts_v1';
  static const minLength = 8;
  static const maxLength = 128;
  static const freeAttempts = 5;

  Future<bool> get isSet async => (await _kv.read(_kRecord)) != null;

  bool isAcceptable(String pw) => pw.length >= minLength && pw.length <= maxLength;

  Future<void> setPassword(String password) async {
    if (!isAcceptable(password)) throw ArgumentError('heslo musí mít $minLength-$maxLength znaků');
    final rng = Random.secure();
    final salt = Uint8List.fromList(List<int>.generate(16, (_) => rng.nextInt(256)));
    final hash = await _kdf(password, salt, params);
    await _kv.write(
        _kRecord,
        jsonEncode({
          'v': 1,
          'm': params.memoryKiB,
          't': params.iterations,
          'p': params.parallelism,
          'salt': base64.encode(salt),
          'hash': base64.encode(hash),
        }));
    await _kv.delete(_kAttempts);
  }

  Future<PasswordCheck> verify(String password) async {
    final raw = await _kv.read(_kRecord);
    if (raw == null) return const PasswordWrong(0);
    final now = _clock().millisecondsSinceEpoch;
    final att = await _attempts();
    if (att.lockUntil > now) return PasswordLocked(Duration(milliseconds: att.lockUntil - now));
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final p = Argon2Params(memoryKiB: j['m'] as int, iterations: j['t'] as int, parallelism: j['p'] as int);
    final expected = base64.decode(j['hash'] as String);
    final got = await _kdf(password, Uint8List.fromList(base64.decode(j['salt'] as String)), p);
    if (constantTimeEquals(expected, got)) {
      await _kv.delete(_kAttempts);
      return const PasswordOk();
    }
    final fails = att.fails + 1;
    var lockUntil = 0;
    if (fails >= freeAttempts) {
      final shift = min(max(fails - freeAttempts, 0), 7);
      final secs = min(30 * (1 << shift), 3600);
      lockUntil = now + secs * 1000;
    }
    await _kv.write(_kAttempts, jsonEncode({'fails': fails, 'lockUntil': lockUntil}));
    return PasswordWrong(fails);
  }

  Future<void> clear() async {
    await _kv.delete(_kRecord);
    await _kv.delete(_kAttempts);
  }

  Future<({int fails, int lockUntil})> _attempts() async {
    final raw = await _kv.read(_kAttempts);
    if (raw == null) return (fails: 0, lockUntil: 0);
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return (fails: j['fails'] as int, lockUntil: j['lockUntil'] as int);
    } catch (_) {
      return (fails: 0, lockUntil: 0);
    }
  }
}
