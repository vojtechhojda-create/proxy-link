import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:proxylink/pairing/noise/noise.dart';

Uint8List _h(String s) => Uint8List.fromList([for (var i = 0; i < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)]);
String _x(List<int> b) => b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();

void main() {
  // oficiální vektory z https://github.com/centromere/cacophony
  final vectors = (jsonDecode(File('test/vectors/noise_vectors.json').readAsStringSync())['vectors'] as List)
      .cast<Map<String, dynamic>>();

  for (final v in vectors) {
    test('oficiální vektor ${v['protocol_name']}', () async {
      final psks = v['init_psks'] as List?;
      final psk = psks == null || psks.isEmpty ? null : _h(psks[0] as String);
      final i = await NoiseHandshake.create(
          initiator: true,
          staticPrivate: _h(v['init_static']),
          psk: psk,
          prologue: _h(v['init_prologue']),
          ephemeralPrivate: _h(v['init_ephemeral']));
      final r = await NoiseHandshake.create(
          initiator: false,
          staticPrivate: _h(v['resp_static']),
          psk: psk,
          prologue: _h(v['resp_prologue']),
          ephemeralPrivate: _h(v['resp_ephemeral']));
      final m = (v['messages'] as List).cast<Map<String, dynamic>>();
      for (var k = 0; k < 3; k++) {
        final (w, rd) = k.isEven ? (i, r) : (r, i);
        final ct = await w.write(_h(m[k]['payload']));
        expect(_x(ct), m[k]['ciphertext'], reason: 'zpráva $k');
        expect(_x(await rd.read(ct)), m[k]['payload']);
      }
      expect(_x(i.handshakeHash), v['handshake_hash']);
      expect(_x(r.handshakeHash), v['handshake_hash']);
      final si = i.finish(), sr = r.finish();
      for (var k = 3; k < m.length; k++) {
        final (s, rcv) = k.isEven ? (si, sr) : (sr, si);
        final ct = await s.send.encrypt(const [], _h(m[k]['payload']));
        expect(_x(ct), m[k]['ciphertext'], reason: 'transportní zpráva $k');
        expect(_x(await rcv.recv.decrypt(const [], ct)), m[k]['payload']);
      }
    });
  }

  group('XXpsk3 s náhodnými klíči', () {
    Future<(NoiseHandshake, NoiseHandshake)> pair(List<int> pi, List<int> pr) async => (
          await NoiseHandshake.create(initiator: true, staticPrivate: await noiseNewPrivateKey(), psk: pi),
          await NoiseHandshake.create(initiator: false, staticPrivate: await noiseNewPrivateKey(), psk: pr),
        );

    test('shodné psk: kanál funguje oběma směry', () async {
      final psk = Uint8List.fromList(List.generate(32, (i) => i));
      final (i, r) = await pair(psk, psk);
      await r.read(await i.write());
      await i.read(await r.write());
      await r.read(await i.write(utf8.encode('Telefon')));
      final si = i.finish(), sr = r.finish();
      expect(await sr.recv.decrypt(const [], await si.send.encrypt(const [], utf8.encode('ahoj'))), utf8.encode('ahoj'));
      expect(await si.recv.decrypt(const [], await sr.send.encrypt(const [], utf8.encode('zpět'))), utf8.encode('zpět'));
    });

    test('jiné psk: responder odmítne zprávu 3', () async {
      final (i, r) = await pair(Uint8List(32), Uint8List.fromList(List.filled(32, 1)));
      await r.read(await i.write());
      await i.read(await r.write());
      final m3 = await i.write(utf8.encode('x'));
      expect(() => r.read(m3), throwsA(isA<NoiseException>()));
    });

    test('upravená zpráva 3 a zprávy mimo pořadí se odmítnou', () async {
      final psk = Uint8List(32);
      final (i, r) = await pair(psk, psk);
      await r.read(await i.write());
      await i.read(await r.write());
      final m3 = Uint8List.fromList(await i.write(utf8.encode('x')));
      m3[m3.length - 1] ^= 1;
      expect(() => r.read(m3), throwsA(isA<NoiseException>()));
      expect(() => i.write(), throwsA(isA<NoiseException>()));
    });

    test('krátké zprávy neshodí aplikaci výjimkou mimo NoiseException', () async {
      final (_, r) = await pair(Uint8List(32), Uint8List(32));
      expect(() => r.read(Uint8List(10)), throwsA(isA<NoiseException>()));
    });
  });
}
