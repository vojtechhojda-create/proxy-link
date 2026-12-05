import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:proxylink/qr/base32.dart';
import 'package:proxylink/qr/connection_payload.dart';

final _fp = 'A' * 52;
const _dev = 'DEVTEST01';

ConnectionPayload _gen({DateTime? now, int validity = 120, Random? rng, String host = '192.168.0.10', int port = 47631}) =>
    ConnectionPayload.generate(
        deviceCode: _dev,
        fingerprint: _fp,
        host: host,
        port: port,
        now: now ?? DateTime.utc(2026, 12, 4, 12),
        validitySeconds: validity,
        random: rng);

void expectError(String raw, PayloadError e) => expect(
      () => ConnectionPayload.parse(raw),
      throwsA(isA<PayloadFormatException>().having((x) => x.error, 'error', e)),
    );

void main() {
  test('base32: RFC 4648 vektory bez výplně', () {
    expect(base32Encode([]), '');
    expect(base32Encode('f'.codeUnits), 'MY');
    expect(base32Encode('fo'.codeUnits), 'MZXQ');
    expect(base32Encode('foobar'.codeUnits), 'MZXW6YTBOI');
  });

  test('token má 128 bitů (26 znaků base32) a jsou unikátní', () {
    final seen = <String>{};
    for (var i = 0; i < 2000; i++) {
      final t = _gen().token;
      expect(t.length, 26);
      seen.add(t);
    }
    expect(seen.length, 2000);
  });

  test('generate -> encode -> parse je shodné', () {
    final p = _gen();
    final q = ConnectionPayload.parse(p.encode());
    expect(q.token, p.token);
    expect(q.validTo - q.validFrom, 120);
    expect(q.deviceCode, _dev);
    expect(q.fingerprint, _fp);
    expect(q.host, '192.168.0.10');
    expect(q.port, 47631);
    expect(p.encode().length, lessThanOrEqualTo(ConnectionPayload.maxLength));
  });

  test('platnost: v okně ano, po vypršení ne', () {
    final now = DateTime.utc(2026, 12, 4, 12);
    final p = _gen(now: now);
    expect(p.isValidAt(now), isTrue);
    expect(p.isValidAt(now.add(const Duration(seconds: 120))), isTrue);
    expect(p.isValidAt(now.add(const Duration(seconds: 121))), isFalse);
    expect(p.isExpiredAt(now.add(const Duration(seconds: 121))), isTrue);
    expect(p.isValidAt(now.subtract(const Duration(seconds: 30))), isFalse);
  });

  test('generate odmítne platnost mimo 60-180 s', () {
    expect(() => _gen(validity: 59), throwsArgumentError);
    expect(() => _gen(validity: 181), throwsArgumentError);
    expect(_gen(validity: 60).validTo - _gen(validity: 60).validFrom, 60);
    expect(_gen(validity: 180).validTo - _gen(validity: 180).validFrom, 180);
  });

  test('jen soukromé ipv4 adresy', () {
    for (final ok in ['10.0.0.1', '172.16.5.5', '172.31.255.1', '192.168.1.1', '169.254.3.4']) {
      expect(ConnectionPayload.isPrivateIPv4(ok), isTrue, reason: ok);
    }
    for (final bad in ['8.8.8.8', '172.32.0.1', '172.15.0.1', '192.169.0.1', '127.0.0.1', '1.2.3', '192.168.1.256', '192.168.01.1', 'example.com', '::1']) {
      expect(ConnectionPayload.isPrivateIPv4(bad), isFalse, reason: bad);
    }
  });

  group('striktní parser odmítá', () {
    final good = _gen().encode();
    final parts = good.split(':');
    String withPart(int i, String v) => [for (var k = 0; k < parts.length; k++) k == i ? v : parts[k]].join(':');

    test('prázdný, příliš dlouhý, neascii, mezery', () {
      expectError('', PayloadError.empty);
      expectError('${good}A' * 2, PayloadError.tooLong);
      expectError(good.replaceFirst('DEVTEST01', 'DEVTEŠT01'), PayloadError.notAscii);
      expectError('$good ', PayloadError.notAscii);
      expectError('$good\n', PayloadError.notAscii);
    });
    test('špatný počet polí', () {
      expectError(parts.sublist(0, 6).join(':'), PayloadError.format);
      expectError('$good:X', PayloadError.format);
    });
    test('jiný prefix / verzi, malá písmena', () {
      expectError(good.replaceFirst('CONNECTION1', 'CONNECTION2'), PayloadError.version);
      expectError(good.replaceFirst('CONNECTION1', 'connection1'), PayloadError.version);
    });
    test('token: krátký, znaky mimo base32', () {
      expectError(withPart(1, parts[1].substring(0, 25)), PayloadError.token);
      expectError(withPart(1, '1${parts[1].substring(1)}'), PayloadError.token);
    });
    test('platnost: formát, pořadí, délka', () {
      expectError(withPart(2, '123-456'), PayloadError.validity);
      expectError(withPart(2, '1800000200-1800000100'), PayloadError.validity);
      expectError(withPart(2, '1800000000-1800000059'), PayloadError.validity);
      expectError(withPart(2, '1800000000-1800000181'), PayloadError.validity);
    });
    test('kód zařízení a otisk', () {
      expectError(withPart(3, 'short'), PayloadError.deviceCode);
      expectError(withPart(3, 'dev-test1'), PayloadError.deviceCode);
      expectError(withPart(4, 'A' * 51), PayloadError.fingerprint);
      expectError(withPart(4, '1' * 52), PayloadError.fingerprint);
    });
    test('adresa: veřejná, neplatná, port mimo rozsah', () {
      expectError(withPart(5, '8.8.8.8'), PayloadError.endpoint);
      expectError(withPart(5, 'EXAMPLE.COM'), PayloadError.endpoint);
      expectError(withPart(6, '80'), PayloadError.endpoint);
      expectError(withPart(6, '65536'), PayloadError.endpoint);
      expectError(withPart(6, '01234'), PayloadError.endpoint);
      expectError(withPart(6, 'ABC'), PayloadError.endpoint);
    });
  });
}
