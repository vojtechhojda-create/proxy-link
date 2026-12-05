import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proxylink/design/proxy_button.dart';
import 'package:proxylink/design/proxy_icon.dart';
import 'package:proxylink/design/proxy_status.dart';
import 'package:proxylink/design/proxy_theme.dart';
import 'package:proxylink/design/tokens.dart';
import 'package:proxylink/l10n/app_localizations.dart';
import 'package:proxylink/panel/panel_controller.dart';
import 'package:proxylink/panel/panel_models.dart';
import 'package:proxylink/panel/panel_samples.dart';
import 'package:proxylink/panel/panel_visuals.dart';
import 'package:proxylink/panel/proxy_bottom_panel.dart';

class FakeKeepAwake implements KeepAwake {
  int enables = 0, disables = 0;
  bool on = false;
  @override
  Future<void> enable() async {
    enables++;
    on = true;
  }

  @override
  Future<void> disable() async {
    disables++;
    on = false;
  }
}

const _surface = ValueKey('panel-surface');

ProxyPanelData _expired() => const ProxyPanelData(kind: ProxyPanelKind.expired, title: 'Vypršelo', message: 'Platnost vypršela.', closeLabel: 'Zavřít');

ProxyPanelData _request({ProxyPanelVisual visual = ProxyPanelVisual.none, Widget? preview, Duration? expiresIn}) => ProxyPanelData(
      kind: ProxyPanelKind.request,
      title: 'Příchozí žádost',
      message: 'Zařízení chce sdílet soubor.',
      preview: preview,
      visual: visual,
      closeLabel: 'Zamítnout',
      acceptLabel: 'Přijmout',
      denyLabel: 'Zamítnout',
      expiresIn: expiresIn,
      expired: expiresIn == null ? null : _expired(),
    );

ProxyPanelData _state(ProxyPanelKind k, String title) =>
    ProxyPanelData(kind: k, title: title, message: 'Zpráva $title', closeLabel: 'Zavřít');

class Harness {
  Harness(this.controller, this.keepAwake);
  final ProxyPanelController controller;
  final FakeKeepAwake keepAwake;
  int taps = 0;
}

Future<Harness> _pump(WidgetTester tester, {Size size = const Size(400, 800), EdgeInsets padding = EdgeInsets.zero}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = FakeViewPadding(left: padding.left, top: padding.top, right: padding.right, bottom: padding.bottom);
  tester.view.viewPadding = FakeViewPadding(left: padding.left, top: padding.top, right: padding.right, bottom: padding.bottom);
  addTearDown(tester.view.reset);
  final ka = FakeKeepAwake();
  final c = ProxyPanelController(keepAwake: ka);
  addTearDown(c.dispose);
  final h = Harness(c, ka);
  await tester.pumpWidget(MaterialApp(
    theme: buildProxyTheme(ProxyAccent.brand),
    builder: (context, child) => ProxyBottomPanelHost(controller: c, child: child!),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: GestureDetector(key: const ValueKey('under'), onTap: () => h.taps++, child: const SizedBox(width: 200, height: 100, child: ColoredBox(color: Colors.grey))),
      ),
    ),
  ));
  return h;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('tvar a pozadí', () {
    testWidgets('navazuje na levý, pravý i spodní okraj, horní rohy 24, spodní rovné, černé pozadí', (tester) async {
      final h = await _pump(tester);
      h.controller.show(_state(ProxyPanelKind.success, 'Prošlo'));
      await _settle(tester);
      final r = tester.getRect(find.byKey(_surface));
      expect(r.left, 0);
      expect(r.right, 400);
      expect(r.bottom, 800);
      final deco = tester.widget<DecoratedBox>(find.byKey(_surface)).decoration as BoxDecoration;
      expect(deco.color, const Color(0xFF000000));
      expect(deco.borderRadius, const BorderRadius.vertical(top: Radius.circular(24)));
      expect(deco.border, isNull); // bez okraje
      expect(deco.boxShadow, isNull);
    });

    testWidgets('výška je aspoň 40 % displeje, delší obsah panel prodlouží (max 90 %), písmo se nemění', (tester) async {
      final h = await _pump(tester);
      h.controller.show(_state(ProxyPanelKind.success, 'Prošlo'));
      await _settle(tester);
      expect(tester.getRect(find.byKey(_surface)).height, greaterThanOrEqualTo(320));
      final fontBefore = tester.widget<Text>(find.byKey(const ValueKey('panel-message'))).style?.fontSize;

      h.controller.show(_request(preview: const SizedBox(width: 100, height: 400)));
      await _settle(tester);
      final tall = tester.getRect(find.byKey(_surface)).height;
      expect(tall, greaterThan(320));
      expect(tall, lessThanOrEqualTo(720));
      expect(tester.widget<Text>(find.byKey(const ValueKey('panel-message'))).style?.fontSize, fontBefore);
    });

    testWidgets('pozadí sahá pod systémovou lištu, obsah respektuje safe area', (tester) async {
      final h = await _pump(tester, padding: const EdgeInsets.only(left: 20, right: 20, bottom: 48));
      h.controller.show(_request());
      await _settle(tester);
      final r = tester.getRect(find.byKey(_surface));
      expect(r.bottom, 800); // pozadí až k okraji
      final deny = tester.getRect(find.widgetWithText(ProxyButton, 'Zamítnout'));
      expect(deny.bottom, lessThanOrEqualTo(800 - 48)); // tlačítko nad lištou gest
      expect(deny.right, lessThanOrEqualTo(400 - 20));
      expect(tester.getRect(find.widgetWithText(ProxyButton, 'Přijmout')).left, greaterThanOrEqualTo(20));
    });
  });

  group('chování', () {
    testWidgets('bez zatemnění: dotyk mimo panel jde na obsah pod ním, dotyk na panel ne', (tester) async {
      final h = await _pump(tester);
      h.controller.show(_request());
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('under')));
      expect(h.taps, 1);
      await tester.tap(find.byKey(const ValueKey('panel-message')));
      expect(h.taps, 1);
      expect(find.byType(ModalBarrier).evaluate().where((e) => (e.widget as ModalBarrier).color != null && (e.widget as ModalBarrier).color != Colors.transparent), isEmpty);
    });

    testWidgets('vyjetí zespoda trvá výchozích 220 ms (150-250 ms povoleno)', (tester) async {
      final h = await _pump(tester);
      h.controller.show(_state(ProxyPanelKind.success, 'Prošlo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      final mid = tester.getRect(find.byKey(_surface)).top;
      await tester.pump(const Duration(milliseconds: 200));
      final end = tester.getRect(find.byKey(_surface)).top;
      expect(mid, greaterThan(end)); // ještě sjíždí dolů, než se dojede
      expect(end, lessThan(800 * 0.7));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.getRect(find.byKey(_surface)).top, end);
      expect(() => ProxyBottomPanelHost(controller: h.controller, duration: const Duration(milliseconds: 100), child: const SizedBox()), throwsAssertionError);
      expect(() => ProxyBottomPanelHost(controller: h.controller, duration: const Duration(milliseconds: 300), child: const SizedBox()), throwsAssertionError);
    });

    testWidgets('omezený pohyb: bez posunu, jen prolnutí', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final h = await _pump(tester);
      h.controller.show(_state(ProxyPanelKind.success, 'Prošlo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      expect(find.ancestor(of: find.byKey(_surface), matching: find.byType(SlideTransition)), findsNothing);
      expect(find.ancestor(of: find.byKey(_surface), matching: find.byType(FadeTransition)), findsWidgets);
      final top = tester.getRect(find.byKey(_surface)).top;
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(find.byKey(_surface)).top, top); // poloha se nemění
    });

    testWidgets('displej se nevypíná při čekání na odpověď a po zavření se příznak uvolní', (tester) async {
      final h = await _pump(tester);
      final f = h.controller.show(_request());
      await _settle(tester);
      expect(h.keepAwake.on, isTrue);
      h.controller.accept();
      expect(await f, ProxyPanelResult.accepted);
      await _settle(tester);
      expect(h.keepAwake.on, isFalse);
      expect(h.keepAwake.enables, 1);
      expect(h.keepAwake.disables, 1);
      // stav bez čekání na odpověď displej neudržuje
      h.controller.show(_state(ProxyPanelKind.warning, 'Varování'));
      await _settle(tester);
      expect(h.keepAwake.enables, 1);
    });

    testWidgets('žádost přijatá, zamítnutá tlačítky, křížkem i systémovým Zpět', (tester) async {
      final h = await _pump(tester);
      var f = h.controller.show(_request());
      await _settle(tester);
      await tester.tap(find.widgetWithText(ProxyButton, 'Přijmout'));
      expect(await f, ProxyPanelResult.accepted);
      await _settle(tester);

      f = h.controller.show(_request());
      await _settle(tester);
      await tester.tap(find.widgetWithText(ProxyButton, 'Zamítnout'));
      expect(await f, ProxyPanelResult.rejected);
      await _settle(tester);

      f = h.controller.show(_request());
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('panel-close')));
      expect(await f, ProxyPanelResult.rejected); // křížek u žádosti = Zamítnout
      await _settle(tester);

      f = h.controller.show(_request());
      await _settle(tester);
      expect(h.controller.handleBack(), isTrue); // Zpět = Zamítnout
      expect(await f, ProxyPanelResult.rejected);
      await _settle(tester);
      expect(h.controller.handleBack(), isFalse); // panel skrytý, Zpět zpracuje aplikace
      expect(find.byKey(_surface), findsNothing);
    });

    testWidgets('nový panel nahradí předchozí (ten skončí jako dismissed)', (tester) async {
      final h = await _pump(tester);
      final a = h.controller.show(_request());
      await _settle(tester);
      final b = h.controller.show(_state(ProxyPanelKind.failed, 'Neprošlo'));
      expect(await a, ProxyPanelResult.dismissed);
      await _settle(tester);
      expect(find.text('Neprošlo'), findsOneWidget);
      h.controller.close();
      expect(await b, ProxyPanelResult.dismissed);
    });
  });

  group('stavy', () {
    testWidgets('žádost: náhled, zpráva, Přijmout a Zamítnout stejného stylu, žádné není předvybrané', (tester) async {
      final h = await _pump(tester);
      h.controller.show(_request(preview: const SizedBox(key: ValueKey('preview'), width: 40, height: 40)));
      await _settle(tester);
      expect(find.text('Příchozí žádost'), findsOneWidget);
      expect(find.byKey(const ValueKey('preview')), findsOneWidget);
      expect(find.text('Zařízení chce sdílet soubor.'), findsOneWidget);
      final accept = tester.widget<ProxyButton>(find.widgetWithText(ProxyButton, 'Přijmout'));
      final deny = tester.widget<ProxyButton>(find.widgetWithText(ProxyButton, 'Zamítnout'));
      expect(accept.width, deny.width); // stejný styl i šířka, jen text a ikona
      // fokus je v panelu (na nadpisu), ne na tlačítku Zamítnout ani Přijmout
      final focused = FocusManager.instance.primaryFocus;
      expect(focused, isNotNull);
      expect(focused!.context!.widget.key, const ValueKey('panel-focus'));
    });

    for (final (kind, title, check) in <(ProxyPanelKind, String, bool Function(Widget))>[
      (ProxyPanelKind.warning, 'Varování', (w) => w is ProxyStatusIcon && w.status == ProxyStatus.warning),
      (ProxyPanelKind.failed, 'Neprošlo', (w) => w is ProxyStatusIcon && w.status == ProxyStatus.error),
      (ProxyPanelKind.success, 'Prošlo', (w) => w is ProxyStatusIcon && w.status == ProxyStatus.success),
      (ProxyPanelKind.expired, 'Vypršelo', (w) => w is ProxyIcon && w.name == 'update'),
    ]) {
      testWidgets('stav ${kind.name}: vlastní ikona (tvar), nadpis, zpráva a zavření křížkem i tlačítkem', (tester) async {
        final h = await _pump(tester);
        var f = h.controller.show(_state(kind, title));
        await _settle(tester);
        expect(find.text(title), findsOneWidget);
        expect(find.text('Zpráva $title'), findsOneWidget);
        expect(find.byWidgetPredicate(check), findsOneWidget);
        expect(find.widgetWithText(ProxyButton, 'Přijmout'), findsNothing);
        await tester.tap(find.byKey(const ValueKey('panel-close')));
        expect(await f, ProxyPanelResult.dismissed);
        await _settle(tester);
        expect(find.byKey(_surface), findsNothing);

        f = h.controller.show(_state(kind, title));
        await _settle(tester);
        await tester.tap(find.widgetWithText(ProxyButton, 'Zavřít'));
        expect(await f, ProxyPanelResult.dismissed);
      });
    }

    testWidgets('žádost vyprší: výsledek expired, panel se změní na "vypršelo" a displej se uvolní', (tester) async {
      final h = await _pump(tester);
      final f = h.controller.show(_request(expiresIn: const Duration(seconds: 5)));
      await _settle(tester);
      expect(h.keepAwake.on, isTrue);
      await tester.pump(const Duration(seconds: 5));
      expect(await f, ProxyPanelResult.expired);
      await tester.pump();
      expect(find.text('Vypršelo'), findsOneWidget);
      expect(find.widgetWithText(ProxyButton, 'Přijmout'), findsNothing);
      expect(h.keepAwake.on, isFalse);
      await tester.tap(find.byKey(const ValueKey('panel-close')));
      await _settle(tester);
      expect(find.byKey(_surface), findsNothing);
    });

    testWidgets('odpověď před vypršením časovač zruší', (tester) async {
      final h = await _pump(tester);
      final f = h.controller.show(_request(expiresIn: const Duration(seconds: 5)));
      await _settle(tester);
      h.controller.accept();
      expect(await f, ProxyPanelResult.accepted);
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('Vypršelo'), findsNothing);
    });
  });

  group('dostupnost', () {
    testWidgets('popisky pro čtečku: panel pojmenuje trasu, nadpis je hlavička s živou oblastí, křížek má popisek', (tester) async {
      final handle = tester.ensureSemantics();
      final h = await _pump(tester);
      h.controller.show(_request());
      await _settle(tester);
      expect(tester.getSemantics(find.byKey(const ValueKey('panel-title'))), containsSemantics(label: 'Příchozí žádost', isHeader: true, isLiveRegion: true));
      expect(find.bySemanticsLabel('Zamítnout'), findsWidgets);
      expect(find.bySemanticsLabel('Přijmout'), findsWidgets);
      handle.dispose();
    });
  });

  group('vizuály (jen vizuál, nic nerozpoznávají)', () {
    testWidgets('šipka doprava se animuje, doleva je zrcadlení, skenování se kreslí', (tester) async {
      final h = await _pump(tester);
      h.controller.show(_request(visual: ProxyPanelVisual.arrowRight));
      await _settle(tester);
      expect(find.byKey(const ValueKey('mirrored-arrow')), findsNothing);
      expect(tester.hasRunningAnimations, isTrue);

      h.controller.show(_request(visual: ProxyPanelVisual.arrowLeft));
      await _settle(tester);
      expect(find.byKey(const ValueKey('mirrored-arrow')), findsOneWidget);

      h.controller.show(_request(visual: ProxyPanelVisual.scanning));
      await _settle(tester);
      expect(find.descendant(of: find.byType(ProxyPanelVisualView), matching: find.byType(CustomPaint)), findsWidgets);
    });

    testWidgets('omezený pohyb: statický snímek, žádná běžící animace', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final h = await _pump(tester);
      for (final v in [ProxyPanelVisual.arrowRight, ProxyPanelVisual.arrowLeft, ProxyPanelVisual.scanning]) {
        h.controller.show(_request(visual: v));
        await _settle(tester);
        expect(tester.hasRunningAnimations, isFalse, reason: v.name);
      }
    });

    testWidgets('vizuál se čtečce neohlašuje (dekorativní)', (tester) async {
      final handle = tester.ensureSemantics();
      final h = await _pump(tester);
      h.controller.show(_request(visual: ProxyPanelVisual.scanning));
      await _settle(tester);
      expect(find.descendant(of: find.byType(ProxyPanelVisualView), matching: find.byType(ExcludeSemantics)), findsWidgets);
      handle.dispose();
    });
  });

  testWidgets('zkušební stavy pokrývají všech pět stavů i obě šipky a skenování', (tester) async {
    final l = await AppLocalizations.delegate.load(const Locale('cs'));
    final samples = proxyPanelSamples(l).map((e) => e.$2).toList();
    expect(samples.map((s) => s.kind).toSet(), ProxyPanelKind.values.toSet());
    expect(samples.map((s) => s.visual).toSet(), ProxyPanelVisual.values.toSet());
    for (final s in samples.where((s) => s.isRequest)) {
      expect(s.expired, isNotNull);
      expect(s.closeLabel, l.panelDeny); // křížek u žádosti = Zamítnout
    }
  });
}
