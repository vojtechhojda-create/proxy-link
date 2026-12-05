import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:proxylink/pairing/pairing_messages.dart';
import 'package:proxylink/security/sensitive_action.dart';
import 'package:proxylink/share/qr_share.dart';
import 'package:proxylink/share/share_limits.dart';
import 'package:proxylink/share/share_service.dart';
import 'support/pairing_fakes.dart';

class MemSaver implements ReceivedSaver {
  final saved = <String, Uint8List>{};
  bool cancel = false;
  @override
  Future<String?> save(String fileName, Uint8List bytes) async {
    if (cancel) return null;
    saved[fileName] = bytes;
    return '/ulozeno/$fileName';
  }
}

Uint8List _bytes(int n) {
  final r = Random(1);
  return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
}

void main() {
  group('limity a čištění', () {
    test('název souboru: path traversal, řídicí znaky, vyhrazená jména', () {
      expect(ShareLimits.sanitizeFileName('../../etc/passwd'), 'passwd');
      expect(ShareLimits.sanitizeFileName(r'C:\Windows\system32\evil.txt'), 'evil.txt');
      expect(ShareLimits.sanitizeFileName('a\u0000b\u202Ec.txt'), 'a_b_c.txt');
      expect(ShareLimits.sanitizeFileName('...'), 'soubor');
      expect(ShareLimits.sanitizeFileName('CON.txt'), '_CON.txt');
      expect(ShareLimits.sanitizeFileName('x' * 300 + '.png').length, lessThanOrEqualTo(100));
      expect(ShareLimits.sanitizeFileName('x' * 300 + '.png').endsWith('.png'), isTrue);
    });
    test('zakázané přípony i skryté ve víc příponách', () {
      for (final n in ['a.exe', 'A.APK', 'x.exe.txt', 'script.sh', 'x.bat ']) {
        expect(ShareLimits.isBlockedName(n), isTrue, reason: n);
      }
      for (final n in ['foto.png', 'text.txt', 'bez_pripony', 'dokument.pdf']) {
        expect(ShareLimits.isBlockedName(n), isFalse, reason: n);
      }
    });
    test('odkazy: jen http a https', () {
      expect(ShareLimits.isAllowedUrl('https://example.com/a?b=1'), isTrue);
      expect(ShareLimits.isAllowedUrl('javascript:alert(1)'), isFalse);
      expect(ShareLimits.isAllowedUrl('file:///etc/passwd'), isFalse);
      expect(ShareLimits.isAllowedUrl('https://exa mple.com'), isFalse);
      expect(ShareLimits.isAllowedUrl('intent://x#Intent;end'), isFalse);
    });
  });

  group('qr sdílení', () {
    test('roundtrip a limity', () {
      final c = QrShareContent(false, 'Ahoj světe');
      final p = QrShareContent.tryParse(c.encode())!;
      expect(p.text, 'Ahoj světe');
      expect(p.isLink, isFalse);
      expect(QrShareContent.tryParse(QrShareContent(true, 'https://a.cz').encode())!.isLink, isTrue);
      expect(() => QrShareContent(false, 'x' * 161).encode(), throwsArgumentError);
    });
    test('odmítne cizí, poškozené a nebezpečné odkazy', () {
      expect(QrShareContent.tryParse('PLSHARE1:T:'), isNull);
      expect(QrShareContent.tryParse('PLSHARE2:T:AAAA'), isNull);
      expect(QrShareContent.tryParse('CONNECTION1:abc'), isNull);
      expect(QrShareContent.tryParse('PLSHARE1:T:***'), isNull);
      final js = QrShareContent(true, 'https://ok.cz').encode().replaceFirst(RegExp(r'[^:]+$'), 'amF2YXNjcmlwdDphbGVydCgxKQ'); // javascript:alert(1)
      expect(QrShareContent.tryParse(js), isNull);
    });
  });

  group('zprávy sdílení', () {
    final good = ShareOfferMessage(id: '0123456789abcdef', kind: ShareKind.file, name: 'a.png', mime: 'image/png', size: 10);
    test('roundtrip', () {
      final m = PairingMessage.decode(good.encode()) as ShareOfferMessage;
      expect(m.id, good.id);
      expect(m.kind, ShareKind.file);
      final c = PairingMessage.decode(ShareChunkMessage('0123456789abcdef', 3, Uint8List.fromList([1, 2, 3])).encode()) as ShareChunkMessage;
      expect(c.data, [1, 2, 3]);
      expect(c.seq, 3);
    });
    test('odmítne špatné id, mime, velikost, přebytečná pole a špatný base64', () {
      Uint8List j(String s) => Uint8List.fromList(s.codeUnits);
      expect(() => PairingMessage.decode(j('{"t":"share_offer","id":"XYZ","kind":"file","name":"a","mime":"image/png","size":1}')), throwsFormatException);
      expect(() => PairingMessage.decode(j('{"t":"share_offer","id":"0123456789abcdef","kind":"file","name":"a","mime":"IMAGE/PNG","size":1}')), throwsFormatException);
      expect(() => PairingMessage.decode(j('{"t":"share_offer","id":"0123456789abcdef","kind":"file","name":"a","mime":"image/png","size":99999999999}')), throwsFormatException);
      expect(() => PairingMessage.decode(j('{"t":"share_offer","id":"0123456789abcdef","kind":"file","name":"a","mime":"image/png","size":1,"x":1}')), throwsFormatException);
      expect(() => PairingMessage.decode(j('{"t":"share_chunk","id":"0123456789abcdef","seq":0,"d":"%%%"}')), throwsFormatException);
      expect(() => PairingMessage.decode(j('{"t":"share_end","id":"0123456789abcdef","chunks":1,"sha256":"abc"}')), throwsFormatException);
    });
  });

  group('ShareService (dva propojené odkazy)', () {
    late PipeLink a, b; // a = odesílatel, b = příjemce
    late MemSaver saver;
    late ShareService sender, receiver;
    var enabled = true;
    Future<bool> Function(SensitiveAction)? auth;

    ShareService make({Duration offer = const Duration(seconds: 5), Duration chunk = const Duration(seconds: 5)}) {
      final s = ShareService(
          saver: saver,
          isEnabled: () => enabled,
          authorize: (x) => auth == null ? Future.value(true) : auth!(x),
          offerTimeout: offer,
          chunkTimeout: chunk,
          resultTimeout: const Duration(seconds: 5));
      return s;
    }

    setUp(() {
      (a, b) = pipePair();
      saver = MemSaver();
      enabled = true;
      auth = null;
      sender = make();
      receiver = make();
      b.messages.listen((m) => receiver.handleMessage(b, m));
    });

    tearDown(() {
      sender.dispose();
      receiver.dispose();
    });

    test('text: přijmout', () async {
      final f = sender.send(a, ShareItem.text('ahoj'));
      await pumpEventQueue();
      expect(receiver.pending!.offer.text, 'ahoj');
      await receiver.decide(true);
      expect(await f, ShareOutcome.sent);
      expect(receiver.received.single.text, 'ahoj');
    });

    test('text: odmítnout', () async {
      final f = sender.send(a, ShareItem.text('ahoj'));
      await pumpEventQueue();
      await receiver.decide(false);
      expect(await f, ShareOutcome.declined);
      expect(receiver.received, isEmpty);
    });

    test('soubor: přenos po částech s ověřením a uložením', () async {
      final data = _bytes(100000);
      final f = sender.send(a, ShareItem.file('foto.png', 'image/png', data));
      await pumpEventQueue();
      expect(receiver.pending!.offer.size, 100000);
      await receiver.decide(true);
      expect(await f, ShareOutcome.sent);
      expect(saver.saved['foto.png'], data);
      expect(receiver.received.single.location, '/ulozeno/foto.png');
    });

    test('soubor: uživatel zruší dialog uložení, odesílatel dostane neúspěch', () async {
      saver.cancel = true;
      final f = sender.send(a, ShareItem.file('a.pdf', 'application/pdf', _bytes(1000)));
      await pumpEventQueue();
      await receiver.decide(true);
      expect(await f, ShareOutcome.failed);
      expect(receiver.received, isEmpty);
    });

    test('soubor: špatný kontrolní součet se neuloží', () async {
      final results = <ShareResultMessage>[];
      a.messages.listen((m) {
        if (m is ShareResultMessage) results.add(m);
      });
      const id = '0123456789abcdef';
      await a.send(ShareOfferMessage(id: id, kind: ShareKind.file, name: 'x.bin', mime: 'application/octet-stream', size: 10));
      await pumpEventQueue();
      await receiver.decide(true);
      await a.send(ShareChunkMessage(id, 0, _bytes(10)));
      await a.send(ShareEndMessage(id, 1, '0' * 64));
      await pumpEventQueue();
      expect(results.single.ok, isFalse);
      expect(saver.saved, isEmpty);
    });

    test('soubor: víc dat, než slibovala nabídka, ukončí přenos', () async {
      final results = <ShareResultMessage>[];
      a.messages.listen((m) {
        if (m is ShareResultMessage) results.add(m);
      });
      const id = '0123456789abcdef';
      await a.send(ShareOfferMessage(id: id, kind: ShareKind.file, name: 'x.bin', mime: 'application/octet-stream', size: 5));
      await pumpEventQueue();
      await receiver.decide(true);
      await a.send(ShareChunkMessage(id, 0, _bytes(50)));
      await pumpEventQueue();
      expect(results.single.ok, isFalse);
      expect(saver.saved, isEmpty);
    });

    test('nebezpečná přípona a velký soubor se odmítnou hned', () async {
      expect(await sender.send(a, ShareItem.file('evil.exe', 'application/octet-stream', _bytes(100))), ShareOutcome.declined);
      expect(receiver.pending, isNull);
      expect(await sender.send(a, ShareItem.file('big.bin', 'application/octet-stream', Uint8List(ShareLimits.maxFileBytes + 1))), ShareOutcome.tooLarge);
    });

    test('vypnuté sdílení u příjemce nabídku odmítne', () async {
      enabled = false;
      final other = ShareService(saver: saver, isEnabled: () => true);
      expect(await other.send(a, ShareItem.text('x')), ShareOutcome.declined);
      expect(receiver.pending, isNull);
      other.dispose();
    });

    test('u odesílatele vypnuté sdílení nic neodešle', () async {
      enabled = false;
      expect(await sender.send(a, ShareItem.text('x')), ShareOutcome.notAllowed);
    });

    test('druhá nabídka při čekající první se odmítne', () async {
      final f1 = sender.send(a, ShareItem.text('první'));
      await pumpEventQueue();
      final (a2, b2) = pipePair();
      b2.messages.listen((m) => receiver.handleMessage(b2, m));
      final r2 = await sender.send(a2, ShareItem.text('druhá'));
      expect(r2, ShareOutcome.declined);
      expect(receiver.pending!.offer.text, 'první');
      await receiver.decide(true);
      expect(await f1, ShareOutcome.sent);
    });

    test('nabídka bez odpovědi vyprší u odesílatele', () async {
      final s = make(offer: const Duration(milliseconds: 100));
      expect(await s.send(a, ShareItem.text('x')), ShareOutcome.timeout);
      s.dispose();
    });

    test('příjem se zastaví, když odesílatel přestane posílat', () async {
      final r = make(chunk: const Duration(milliseconds: 100));
      final (a3, b3) = pipePair();
      b3.messages.listen((m) => r.handleMessage(b3, m));
      const id = '0123456789abcdef';
      await a3.send(ShareOfferMessage(id: id, kind: ShareKind.file, name: 'x.bin', mime: 'application/octet-stream', size: 100));
      await pumpEventQueue();
      await r.decide(true);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      await a3.send(ShareChunkMessage(id, 0, _bytes(100)));
      await a3.send(ShareEndMessage(id, 1, '0' * 64));
      await pumpEventQueue();
      expect(saver.saved, isEmpty);
      r.dispose();
    });

    test('příjem souboru vyžaduje ověření, bez něj se odmítne', () async {
      auth = (a) async => false;
      final f = sender.send(a, ShareItem.file('a.pdf', 'application/pdf', _bytes(100)));
      await pumpEventQueue();
      await receiver.decide(true);
      expect(await f, ShareOutcome.declined);
      expect(saver.saved, isEmpty);
    });

    test('odkaz s nebezpečným schématem se neodešle', () async {
      expect(await sender.send(a, ShareItem.link('javascript:alert(1)')), ShareOutcome.notAllowed);
    });
  });
}
