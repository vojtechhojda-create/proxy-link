import 'package:flutter/painting.dart';

/// Záložní řetěz vzhledu podle zadání: 1 zaoblené rohy, 2 polozaoblené, 3 čtvercové,
/// 4 zaoblené čtverečky bez mezer. (Krok "větší moduly" je velikost vykreslení, ne styl.)
/// Hodnoty jsou poloměry v modulech: vnější okraj, vnitřní okraj prstence, jádro.
enum ProxyQrStyle {
  rounded(1.75, 0.75, 0.75, false),
  semiRounded(0.9, 0.35, 0.35, false),
  squareCorners(0, 0, 0, false),
  squircle(0, 0, 0, true);

  const ProxyQrStyle(this.outer, this.ring, this.core, this.squareDots);
  final double outer, ring, core;
  final bool squareDots;
}

enum ProxyQrCardTheme { light, dark }

/// Výchozí styl. Změřeno jen zástupným dekodérem (zxing-cpp), viz docs/qr_measurement.md.
/// Změň až podle výsledku test/qr_roundtrip_test.dart s dekodérem aplikace.
const ProxyQrStyle kQrStyleDefault = ProxyQrStyle.rounded;

/// Tmavou kartu nabídnout jen tehdy, když ji scanner aplikace prokazatelně přečte.
const bool kOfferDarkQrCard = false;

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// Ztmavená verze [c] (míchání s černou) s kontrastem >= [need] na [bg].
Color darkenForContrast(Color c, Color bg, {double need = 3.0}) {
  for (var k = 0; k <= 100; k++) {
    final d = Color.lerp(c, const Color(0xFF000000), k / 100)!;
    if (_contrast(d, bg) >= need) return d;
  }
  return const Color(0xFF000000);
}
