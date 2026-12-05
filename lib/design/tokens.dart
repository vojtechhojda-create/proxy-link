import 'package:flutter/material.dart';

/// Tmavý základ, stejný ve všech motivech.
abstract final class ProxyColors {
  static const bg = Color(0xFF111A2E);
  static const surface = Color(0xFF16223A);
  static const surface2 = Color(0xFF1B2A47);
  static const line = Color(0xFF22304D);
  static const text = Color(0xFFE8EEF9);
  static const textMuted = Color(0xFF8FA0BF);
}

enum ProxyAccent { brand, granat, ocel, jantar }

const ProxyAccent kDefaultAccent = ProxyAccent.brand;

/// accent: ikony, obrysy, stavové značky (min. 3:1).
/// accentText: malý text a odkazy (min. 4,5:1).
class AccentTokens {
  const AccentTokens(this.accent, this.accentText);
  final Color accent;
  final Color accentText;
}

const Map<ProxyAccent, AccentTokens> kAccentTokens = {
  ProxyAccent.brand: AccentTokens(Color(0xFF22C55E), Color(0xFF22C55E)),
  ProxyAccent.granat: AccentTokens(Color(0xFFCC4A4F), Color(0xFFD87579)),
  ProxyAccent.ocel: AccentTokens(Color(0xFF5C86C9), Color(0xFF6C92CE)),
  ProxyAccent.jantar: AccentTokens(Color(0xFFE0913A), Color(0xFFE0913A)),
};

/// Jednotný poloměr rohů pro celou aplikaci (karty, tlačítka, qr karta).
/// Hodnota 14 dp je návrh, LAB ji může změnit na jediném místě.
abstract final class ProxyRadius {
  static const double r = 14;
}

abstract final class ProxySpace {
  static const double s4 = 4, s8 = 8, s12 = 12, s16 = 16, s24 = 24, s32 = 32;
}

/// Minimální dotykový cíl.
const double kMinTouch = 48;
