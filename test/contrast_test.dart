import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proxylink/design/tokens.dart';

double _ratio(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  const surfaces = [ProxyColors.bg, ProxyColors.surface, ProxyColors.surface2];

  for (final entry in kAccentTokens.entries) {
    for (final s in surfaces) {
      test('${entry.key.name}: accent >= 3:1 na $s', () {
        expect(_ratio(entry.value.accent, s), greaterThanOrEqualTo(3.0));
      });
      test('${entry.key.name}: accentText >= 4.5:1 na $s', () {
        expect(_ratio(entry.value.accentText, s), greaterThanOrEqualTo(4.5));
      });
    }
  }

  test('text a text-muted mají čitelný kontrast', () {
    for (final s in surfaces) {
      expect(_ratio(ProxyColors.text, s), greaterThanOrEqualTo(4.5));
      expect(_ratio(ProxyColors.textMuted, s), greaterThanOrEqualTo(4.5));
    }
  });
}
