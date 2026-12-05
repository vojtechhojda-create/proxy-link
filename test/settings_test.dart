import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:proxylink/app_info.dart';
import 'package:proxylink/background/background_manager.dart';
import 'package:proxylink/design/tokens.dart';
import 'package:proxylink/pairing/paired_device.dart';
import 'package:proxylink/pairing/pairing_controller.dart';
import 'package:proxylink/settings/appearance_settings.dart';
import 'package:proxylink/settings/feature_settings.dart';
import 'package:proxylink/settings/marketplace_catalog.dart';
import 'package:proxylink/settings/update_checker.dart';
import 'support/pairing_fakes.dart';

String _release({String tag = 'v3.1.0', String? html, List<Map<String, String>>? assets}) => jsonEncode({
      'tag_name': tag,
      'html_url': html ?? '$kReleasesPagePrefix/tag/$tag',
      'assets': assets ??
          [
            {'name': 'ProxyLink-$tag.apk', 'browser_download_url': 'https://github.com/$kRepoOwner/$kRepoName/releases/download/$tag/ProxyLink-$tag.apk'},
            {'name': 'ProxyLink-$tag.apk.sha256', 'browser_download_url': 'https://github.com/$kRepoOwner/$kRepoName/releases/download/$tag/ProxyLink-$tag.apk.sha256'},
          ],
    });

class FakeService implements BackgroundService {
  FakeService({this.supported = true, this.startOk = true});
  @override
  final bool supported;
  final bool startOk;
  int starts = 0, stops = 0;
  @override
  Future<bool> start() async {
    starts++;
    return startOk;
  }

  @override
  Future<void> stop() async => stops++;
}

void main() {
  test('verze v app_info.dart odpovídá pubspec.yaml', () {
    final m = RegExp(r'^version:\s*(\d+\.\d+\.\d+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(m!.group(1), kAppVersion);
  });

  group('porovnání verzí', () {
    test('pořadí a neplatné tvary', () {
      expect(compareVersions('3.0.1', '3.0.0'), 1);
      expect(compareVersions('3.0.0', '3.0.0'), 0);
      expect(compareVersions('2.9.9', '3.0.0'), -1);
      expect(compareVersions('3.10.0', '3.9.0'), 1);
      expect(compareVersions('3.0', '3.0.0'), isNull);
      expect(compareVersions('3.0.0-beta', '3.0.0'), isNull);
    });
  });

  group('UpdateChecker', () {
    UpdateChecker checker(Map<String, String> bodies, {Object? error}) => UpdateChecker(get: (uri, {int maxBytes = 262144}) async {
          if (error != null) throw error;
          final b = bodies[uri.toString()] ?? bodies['*'];
          if (b == null) throw const FormatException('404');
          return b;
        });

    test('novější verze s kontrolním součtem', () async {
      final sha = 'a' * 64;
      final r = await checker({
        kReleasesApi: _release(),
        '*': '$sha  ProxyLink-v3.1.0.apk\n',
      }).check();
      expect(r, isA<UpdateAvailable>());
      final u = r as UpdateAvailable;
      expect(u.version, '3.1.0');
      expect(u.sha256, sha);
      expect(u.apkUrl, endsWith('ProxyLink-v3.1.0.apk'));
    });

    test('stejná nebo starší verze = aktuální', () async {
      expect(await checker({kReleasesApi: _release(tag: 'v3.0.0')}).check(), isA<UpToDate>());
      expect(await checker({kReleasesApi: _release(tag: 'v2.0.0')}).check(), isA<UpToDate>());
    });

    test('chybějící kontrolní součet se nehlásí jako ověřený', () async {
      final r = await checker({kReleasesApi: _release(assets: [
        {'name': 'ProxyLink-v3.1.0.apk', 'browser_download_url': 'https://github.com/x/y/releases/download/v3.1.0/ProxyLink-v3.1.0.apk'}
      ])}).check();
      expect((r as UpdateAvailable).sha256, isNull);
    });

    test('špatný tvar značky, cizí odkaz a poškozená odpověď = selhání', () async {
      expect(await checker({kReleasesApi: _release(tag: 'v3.1')}).check(), isA<UpdateFailed>());
      expect(await checker({kReleasesApi: _release(tag: 'latest')}).check(), isA<UpdateFailed>());
      expect(await checker({kReleasesApi: _release(html: 'https://evil.example/releases/v3.1.0')}).check(), isA<UpdateFailed>());
      expect(await checker({kReleasesApi: 'nejson'}).check(), isA<UpdateFailed>());
      expect(await checker({kReleasesApi: '[]'}).check(), isA<UpdateFailed>());
    });

    test('odkazy na soubory mimo github se ignorují', () async {
      final r = await checker({kReleasesApi: _release(assets: [
        {'name': 'ProxyLink-v3.1.0.apk', 'browser_download_url': 'https://evil.example/a.apk'}
      ])}).check();
      expect((r as UpdateAvailable).apkUrl, isNull);
    });

    test('chyba sítě je selhání, ne úspěch', () async {
      expect(await checker({}, error: const SocketException('x')).check(), isA<UpdateFailed>());
    });
  });

  group('katalog Marketplace', () {
    String cat(List<Map<String, Object?>> items) => jsonEncode({'schema': 1, 'items': items});
    Map<String, Object?> item({String id = 'demo', String url = 'https://github.com/a/b'}) =>
        {'id': id, 'name': 'Demo', 'description': 'Popis', 'version': '1.0.0', 'url': url};

    test('platný a prázdný katalog', () {
      expect(parseCatalog(cat([item()])).single.name, 'Demo');
      expect(parseCatalog(cat([])), isEmpty);
    });
    test('odmítne špatné schéma, odkazy, duplicity, limity', () {
      expect(() => parseCatalog(jsonEncode({'schema': 2, 'items': []})), throwsFormatException);
      expect(() => parseCatalog('[]'), throwsFormatException);
      expect(() => parseCatalog(cat([item(url: 'http://github.com/a/b')])), throwsFormatException);
      expect(() => parseCatalog(cat([item(url: 'https://evil.example/x')])), throwsFormatException);
      expect(() => parseCatalog(cat([item(), item()])), throwsFormatException);
      expect(() => parseCatalog(cat([item(id: 'Velké')])), throwsFormatException);
      expect(() => parseCatalog(cat(List.generate(51, (i) => item(id: 'p$i')))), throwsFormatException);
      expect(() => parseCatalog('x' * 100001), throwsFormatException);
    });
    test('řídicí znaky v textu se odstraní', () {
      final e = parseCatalog(cat([{...item(), 'name': 'A\u202EB\u0000C'}])).single;
      expect(e.name, 'ABC');
    });
    test('vzorový katalog v repozitáři je platný', () {
      expect(parseCatalog(File('marketplace/catalog.json').readAsStringSync()), isEmpty);
    });
  });

  group('nastavení se ukládá', () {
    test('funkce: výchozí hodnoty a uložení', () async {
      final kv = MemoryKv();
      final f = FeatureSettings(kv);
      await f.load();
      expect(f.sharingEnabled, isTrue);
      expect(f.marketplaceEnabled, isFalse);
      expect(f.autoUpdateCheck, isFalse); // síť jen po akci uživatele
      expect(f.backgroundMode, BackgroundMode.whileConnected);
      await f.setSharing(false);
      await f.setMarketplace(true);
      await f.setAutoUpdateCheck(true);
      await f.setBackgroundMode(BackgroundMode.auto);
      final g = FeatureSettings(kv);
      await g.load();
      expect((g.sharingEnabled, g.marketplaceEnabled, g.autoUpdateCheck, g.backgroundMode), (false, true, true, BackgroundMode.auto));
    });
    test('vzhled: motiv', () async {
      final kv = MemoryKv();
      final a = AppearanceSettings(kv);
      await a.load();
      expect(a.accent, ProxyAccent.brand);
      await a.setAccent(ProxyAccent.granat);
      final b = AppearanceSettings(kv);
      await b.load();
      expect(b.accent, ProxyAccent.granat);
    });
  });

  group('BackgroundManager', () {
    late MemoryKv kv;
    late FakeTransport tr;
    late PairingController pc;
    late FeatureSettings features;
    late FakeService svc;
    late BackgroundManager bm;

    Future<void> _init({FakeService? service}) async {
      kv = MemoryKv();
      tr = FakeTransport();
      pc = PairingController(identity: testIdentity(), transport: tr, store: PairedDeviceStore(kv), settings: PairingSettings(kv));
      features = FeatureSettings(kv);
      await features.load();
      svc = service ?? FakeService();
      bm = BackgroundManager(service: svc, features: features, pairing: pc);
      addTearDown(() {
        bm.dispose();
        pc.dispose();
      });
    }

    Future<void> addDevice() async {
      await PairedDeviceStore(kv).save([const PairedDevice(id: 'X', name: 'Telefon', publicKey: 'AA')]);
      await pc.load();
      await pumpEventQueue();
    }

    test('bez spárovaného zařízení služba neběží', () async {
      await _init();
      await bm.start();
      expect(svc.starts, 0);
      expect(bm.running, isFalse);
    });

    test('základní režim: spárované zařízení samo službu nespustí, až po připojení', () async {
      await _init();
      await addDevice();
      expect(svc.starts, 0);
      bm.engage();
      await pumpEventQueue();
      expect(bm.running, isTrue);
      expect(svc.starts, 1);
    });

    test('po odpojení se služba vypne a základní režim se vrátí do výchozího stavu', () async {
      await _init();
      await addDevice();
      bm.engage();
      await pumpEventQueue();
      await PairedDeviceStore(kv).save([]);
      await pc.load();
      await pumpEventQueue();
      expect(bm.running, isFalse);
      expect(svc.stops, 1);
      await addDevice(); // nové zařízení samo službu nespustí
      expect(bm.running, isFalse);
    });

    test('režim auto: služba se spustí hned při spárovaném zařízení', () async {
      await _init();
      await features.setBackgroundMode(BackgroundMode.auto);
      await addDevice();
      await bm.start();
      await pumpEventQueue();
      expect(bm.running, isTrue);
    });

    test('nepodporovaná platforma nebo selhání spuštění se nehlásí jako běh', () async {
      await _init(service: FakeService(supported: false));
      await addDevice();
      bm.engage();
      await pumpEventQueue();
      expect(bm.running, isFalse);
      expect(svc.starts, 0);
    });

    test('selhání spuštění služby: running zůstává false', () async {
      await _init(service: FakeService(startOk: false));
      await addDevice();
      bm.engage();
      await pumpEventQueue();
      expect(svc.starts, 1);
      expect(bm.running, isFalse);
    });
  });
}
