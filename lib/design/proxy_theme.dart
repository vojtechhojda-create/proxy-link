import 'package:flutter/material.dart';
import 'tokens.dart';

/// Přístup k tokenům aktuálního motivu: ProxyTheme.of(context).accent
class ProxyTheme extends ThemeExtension<ProxyTheme> {
  const ProxyTheme({required this.kind, required this.accent, required this.accentText});
  final ProxyAccent kind;
  final Color accent;
  final Color accentText;

  static ProxyTheme of(BuildContext context) => Theme.of(context).extension<ProxyTheme>()!;

  @override
  ProxyTheme copyWith({ProxyAccent? kind, Color? accent, Color? accentText}) =>
      ProxyTheme(kind: kind ?? this.kind, accent: accent ?? this.accent, accentText: accentText ?? this.accentText);

  @override
  ProxyTheme lerp(ThemeExtension<ProxyTheme>? other, double t) => this;
}

// Sol existuje jen v řezu Regular: všude FontWeight.w400, aby se nevytvářel falešný tučný řez.
TextStyle _s(String family, double size, Color color, {double? height}) => TextStyle(
      fontFamily: family,
      fontSize: size,
      fontWeight: FontWeight.w400,
      height: height,
      color: color,
    );

ThemeData buildProxyTheme(ProxyAccent kind) {
  final t = kAccentTokens[kind]!;
  const sans = 'Sol Sans';
  const display = 'Sol Display';
  final scheme = ColorScheme.dark(
    primary: t.accent,
    onPrimary: ProxyColors.bg,
    secondary: t.accent,
    onSecondary: ProxyColors.bg,
    surface: ProxyColors.surface,
    onSurface: ProxyColors.text,
    surfaceContainerHighest: ProxyColors.surface2,
    outline: ProxyColors.line,
    error: t.accent,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: ProxyColors.bg,
    fontFamily: sans,
    textTheme: TextTheme(
      displayLarge: _s(display, 40, ProxyColors.text, height: 1.1),
      headlineMedium: _s(display, 28, ProxyColors.text, height: 1.2),
      titleLarge: _s(display, 22, ProxyColors.text, height: 1.25),
      titleMedium: _s(sans, 18, ProxyColors.text),
      bodyLarge: _s(sans, 16, ProxyColors.text, height: 1.4),
      bodyMedium: _s(sans, 14, ProxyColors.text, height: 1.4),
      bodySmall: _s(sans, 12, ProxyColors.textMuted, height: 1.4),
      labelLarge: _s(sans, 16, ProxyColors.text),
    ),
    dividerColor: ProxyColors.line,
    extensions: [ProxyTheme(kind: kind, accent: t.accent, accentText: t.accentText)],
  );
}
