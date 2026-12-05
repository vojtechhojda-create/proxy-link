import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' as cr;
import 'package:flutter_test/flutter_test.dart';
import 'package:proxylink/security/biometric.dart';
import 'package:proxylink/security/face.dart';
import 'package:proxylink/security/password_store.dart';
import 'package:proxylink/security/security_gate.dart';
import 'package:proxylink/security/security_settings.dart';
import 'package:proxylink/security/sensitive_action.dart';
import 'support/pairing_fakes.dart';

const _tiny = Argon2Params(memoryKiB: 8, iterations: 1, parallelism: 1);

/// Rychlé "kdf" jen pro testy brány (skutečný Argon2id se zkouší zvlášť s malými parametry).
Future<Uint8List> _fastKdf(String pw, Uint8List salt, Argon2Params p) async =>
    Uint8List.fromList(cr.sha256.convert([...utf8.encode(pw), ...salt]).bytes);

class FakeBio implements BiometricAuthenticator {
  FakeBio({this.available = true, this.results = const []});
  bool available;
  List<bool> results;
  int calls = 0;
  @override
  Future<bool> get isAvailable async => available;
  @override
  Future<bool> authenticate(String reason) async => calls < results.length ? results[calls++] : false;
}

class FakeFace implements FaceEmbedder {
  FakeFace(this.isAvailable);
  @override
  final bool isAvailable;
  @override
  Future<List<double>> embed(Uint8List image) async => [1, 0];
}

void main() {
  group('PasswordStore (skutečný Argon2id, malé parametry)', () {
    late MemoryKv kv;
    var now = DateTime.utc(2026, 12, 4, 12);
    late PasswordStore store;
    setUp(() {
      kv = MemoryKv();
      now = DateTime.utc(2026, 12, 4, 12);
      store = PasswordStore(kv, params: _tiny, kdf: argon2idDirect, clock: () => now);
    });

    test('správné a špatné heslo, v úložišti není heslo v čitelné podobě', () async {
      expect(await store.isSet, isFalse);
      await store.setPassword('tajne-heslo-123');
      expect(await store.isSet, isTrue);
      expect(await store.verify('tajne-heslo-123'), isA<PasswordOk>());
      expect(await store.verify('jine-heslo-123'), isA<PasswordWrong>());
      expect(kv.data.values.any((v) => v.contains('tajne-heslo-123')), isFalse);
      final rec = jsonDecode(kv.data['password_v1']!) as Map<String, dynamic>;
      expect(rec['m'], 8);
      expect(base64.decode(rec['salt'] as String).length, 16);
    });

    test('stejné heslo má pokaždé jinou sůl a hash', () async {
      await store.setPassword('tajne-heslo-123');
      final a = kv.data['password_v1'];
      await store.setPassword('tajne-heslo-123');
      expect(kv.data['password_v1'], isNot(a));
    });

    test('příliš krátké nebo dlouhé heslo se odmítne', () async {
      expect(() => store.setPassword('1234567'), throwsArgumentError);
      expect(() => store.setPassword('x' * 129), throwsArgumentError);
    });

    test('po 5 chybách se ověřování zamkne a po čase odemkne', () async {
      await store.setPassword('tajne-heslo-123');
      for (var i = 0; i < 5; i++) {
        expect(await store.verify('spatne-heslo-$i'), isA<PasswordWrong>());
      }
      expect(await store.verify('tajne-heslo-123'), isA<PasswordLocked>());
      now = now.add(const Duration(seconds: 31));
      expect(await store.verify('tajne-heslo-123'), isA<PasswordOk>());
      // úspěch vynuluje počítadlo
      expect(await store.verify('spatne-1'), isA<PasswordWrong>());
      expect((await store.verify('spatne-2')), isA<PasswordWrong>());
    });

    test('clear smaže heslo i počítadlo', () async {
      await store.setPassword('tajne-heslo-123');
      await store.clear();
      expect(await store.isSet, isFalse);
      expect(kv.data, isEmpty);
    });
  });

  group('obličej: logika bez modelu', () {
    test('kosinová podobnost', () {
      expect(FaceMatcher.cosine([1, 0], [1, 0]), closeTo(1, 1e-9));
      expect(FaceMatcher.cosine([1, 0], [0, 1]), closeTo(0, 1e-9));
      expect(FaceMatcher.cosine([1, 0], [-1, 0]), closeTo(-1, 1e-9));
      expect(FaceMatcher.cosine([1, 0], [1, 0, 0]), -1);
      expect(FaceMatcher.cosine([0, 0], [1, 0]), -1);
    });
    test('práh a ověření všech úhlů', () {
      final t = FaceTemplate({
        FaceAngle.front: [1, 0],
        FaceAngle.right: [0, 1],
        FaceAngle.left: [1, 1],
      });
      expect(FaceMatcher.matches(t, FaceAngle.front, [0.99, 0.05]), isTrue);
      expect(FaceMatcher.matches(t, FaceAngle.front, [0, 1]), isFalse);
      expect(FaceMatcher.verifyAll(t, {FaceAngle.front: [1, 0], FaceAngle.right: [0, 1]}), isTrue);
      expect(FaceMatcher.verifyAll(t, {FaceAngle.front: [1, 0], FaceAngle.right: [1, 0]}), isFalse);
      expect(FaceMatcher.verifyAll(t, {}), isFalse);
    });
    test('náhodné pořadí obsahuje všechny úhly', () {
      for (var i = 0; i < 20; i++) {
        expect(FaceMatcher.randomOrder().toSet(), FaceAngle.values.toSet());
      }
    });
    test('šablona se ukládá a načítá, poškozená se ignoruje', () async {
      final kv = MemoryKv();
      final st = FaceStore(kv);
      expect(await st.hasData, isFalse);
      await st.save(FaceTemplate({for (final a in FaceAngle.values) a: [0.5, 0.5]}));
      expect((await st.load())!.embeddings.length, 3);
      await kv.write('face_template_v1', '{rozbité');
      expect(await st.load(), isNull);
      await st.delete();
      expect(await st.hasData, isFalse);
    });
    test('bez modelu je obličej nedostupný', () async {
      expect(const UnavailableFaceEmbedder().isAvailable, isFalse);
      expect(() => const UnavailableFaceEmbedder().embed(Uint8List(1)), throwsStateError);
    });
  });

  group('SecurityGate', () {
    late MemoryKv kv;
    late SecuritySettings settings;
    late PasswordStore pw;
    final prompts = <PasswordPromptInfo>[];
    List<String?> answers = [];

    SecurityGate gate({FakeBio? bio, bool face = false}) => SecurityGate(
          settings: settings,
          password: pw,
          biometric: bio ?? FakeBio(available: false),
          face: FakeFace(face),
          prompt: (info) async {
            prompts.add(info);
            return answers.isEmpty ? null : answers.removeAt(0);
          },
        );

    setUp(() async {
      kv = MemoryKv();
      settings = SecuritySettings(kv);
      pw = PasswordStore(kv, params: _tiny, kdf: _fastKdf);
      prompts.clear();
      answers = [];
      await pw.setPassword('tajne-heslo-123');
    });

    test('ověření vypnuto: vždy projde a nic se neptá', () async {
      expect(await gate().authorize(SensitiveAction.unpair), isTrue);
      expect(prompts, isEmpty);
    });

    test('heslo: správné projde, špatné třikrát neprojde, zrušení neprojde', () async {
      await settings.setRequireAuth(true);
      answers = ['tajne-heslo-123'];
      expect(await gate().authorize(SensitiveAction.unpair), isTrue);
      answers = ['a', 'b', 'c'];
      final g = gate();
      expect(await g.authorize(SensitiveAction.unpair), isFalse);
      expect(g.lastDenied, 'wrong');
      answers = [null];
      final g2 = gate();
      expect(await g2.authorize(SensitiveAction.unpair), isFalse);
      expect(g2.lastDenied, 'cancelled');
    });

    test('bez nastaveného hesla se zapnuté ověření nedá splnit', () async {
      await pw.clear();
      await settings.setRequireAuth(true);
      final g = gate();
      expect(await g.authorize(SensitiveAction.acceptDevice), isFalse);
      expect(g.lastDenied, 'no_password');
    });

    test('otisk prstu: úspěch projde bez hesla; po třech neúspěších se nabídne heslo', () async {
      await settings.setRequireAuth(true);
      await settings.setMethod(AuthMethod.fingerprint);
      expect(await gate(bio: FakeBio(results: [true])).authorize(SensitiveAction.acceptFile), isTrue);
      expect(prompts, isEmpty);
      answers = ['tajne-heslo-123'];
      final bio = FakeBio(results: [false, false, false]);
      expect(await gate(bio: bio).authorize(SensitiveAction.acceptFile), isTrue);
      expect(bio.calls, 3);
      expect(prompts.length, 1);
    });

    test('nedostupný otisk prstu přejde na heslo', () async {
      await settings.setRequireAuth(true);
      await settings.setMethod(AuthMethod.fingerprint);
      answers = ['tajne-heslo-123'];
      expect(await gate(bio: FakeBio(available: false)).authorize(SensitiveAction.acceptFile), isTrue);
    });

    test('obličej samotný nestačí pro kritické akce: použije se otisk', () async {
      await settings.setRequireAuth(true);
      await settings.setMethod(AuthMethod.face);
      final bio = FakeBio(results: [true]);
      expect(await gate(bio: bio, face: true).authorize(SensitiveAction.unpair), isTrue);
      expect(bio.calls, 1);
    });

    test('obličej bez modelu přejde na heslo i u běžných akcí', () async {
      await settings.setRequireAuth(true);
      await settings.setMethod(AuthMethod.face);
      answers = ['tajne-heslo-123'];
      expect(await gate(face: false).authorize(SensitiveAction.acceptDevice), isTrue);
    });

    test('kritické akce jsou odpárování, změna zabezpečení a smazání obličeje', () {
      expect(SensitiveAction.values.where((a) => a.isCritical).toSet(),
          {SensitiveAction.unpair, SensitiveAction.changeSecurity, SensitiveAction.deleteFaceData});
    });
  });
}
