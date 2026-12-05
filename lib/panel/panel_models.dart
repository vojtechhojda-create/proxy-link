import 'package:flutter/widgets.dart';

/// Stavy spodního panelu (pop-upu).
enum ProxyPanelKind { request, warning, failed, success, expired }

/// Jak skončila interakce s panelem.
/// accepted / rejected: tlačítka (křížek a tlačítko Zpět u žádosti = rejected),
/// dismissed: zavřeno u stavu bez volby (nebo nahrazeno novým panelem),
/// expired: žádost vypršela dřív, než uživatel odpověděl.
enum ProxyPanelResult { accepted, rejected, dismissed, expired }

/// Vizuální doplněk pod záhlavím. JEN VIZUÁL: nic nerozpoznává.
/// arrowRight: animovaná šipka doprava, arrowLeft: zrcadlení šipky doprava (žádná samostatná animace),
/// scanning: animované skenování. Při omezeném pohybu se zobrazí statický snímek.
enum ProxyPanelVisual { none, arrowRight, arrowLeft, scanning }

class ProxyPanelData {
  const ProxyPanelData({
    required this.kind,
    required this.title,
    this.message,
    this.preview,
    this.visual = ProxyPanelVisual.none,
    required this.closeLabel,
    this.acceptLabel,
    this.denyLabel,
    this.expiresIn,
    this.expired,
  }) : assert(kind != ProxyPanelKind.request || (acceptLabel != null && denyLabel != null), 'žádost potřebuje obě tlačítka');

  final ProxyPanelKind kind;
  final String title;
  final String? message;

  /// Náhled žádosti (např. obrázek nebo ikona a údaje). Dodává volající.
  final Widget? preview;
  final ProxyPanelVisual visual;

  /// Popisek křížku pro čtečku a tlačítka zavření (u žádosti křížek = zamítnout).
  final String closeLabel;
  final String? acceptLabel;
  final String? denyLabel;

  /// Doba, po které žádost vyprší. Po vypršení se panel změní na stav [expired].
  final Duration? expiresIn;

  /// Podoba panelu po vypršení (povinná, když je nastaveno [expiresIn]).
  final ProxyPanelData? expired;

  bool get isRequest => kind == ProxyPanelKind.request;
}
