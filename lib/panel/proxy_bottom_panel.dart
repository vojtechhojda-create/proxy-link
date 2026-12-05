import 'package:flutter/material.dart';
import '../design/proxy_button.dart';
import '../design/proxy_icon.dart';
import '../design/proxy_status.dart';
import '../design/tokens.dart';
import 'panel_controller.dart';
import 'panel_models.dart';
import 'panel_visuals.dart';

/// Barva panelu je výjimka vůči tmavému základu #111A2E: čistě černá (splyne s okrajem OLED displeje).
const Color kPanelBackground = Color(0xFF000000);

/// Poloměr horních rohů panelu (odhad podle vzoru, ke schválení). Spodní rohy jsou rovné.
const double kPanelTopRadius = 24;

/// Podíl výšky displeje, který panel zabírá minimálně. Delší obsah panel prodlouží, písmo se nezmenšuje.
const double kPanelMinHeightFraction = 0.4;

/// Povolený rozsah doby vyjetí (výchozí 220 ms).
const Duration kPanelMinDuration = Duration(milliseconds: 150);
const Duration kPanelMaxDuration = Duration(milliseconds: 250);

/// Vzhled panelu bez animace a bez řadiče (použitelný samostatně a v testech).
/// Pozadí sahá na levý, pravý i spodní okraj (i pod systémovou lištu); obsah respektuje safe area.
class ProxyBottomPanelSurface extends StatelessWidget {
  const ProxyBottomPanelSurface({
    super.key,
    required this.data,
    required this.onAccept,
    required this.onDeny,
    required this.onClose,
  });

  final ProxyPanelData data;
  final VoidCallback onAccept, onDeny, onClose;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.viewPaddingOf(context);
    final tt = Theme.of(context).textTheme;

    final header = Row(children: [
      Semantics(
        container: true,
        button: true,
        label: data.closeLabel,
        excludeSemantics: true,
        onTap: onClose,
        child: InkResponse(
          key: const ValueKey('panel-close'),
          onTap: onClose,
          radius: 28,
          child: const SizedBox(width: kMinTouch, height: kMinTouch, child: Center(child: ProxyIcon('close', color: ProxyColors.text))),
        ),
      ),
      Expanded(
        child: Center(
          child: Semantics(
            container: true,
            header: true,
            liveRegion: true,
            child: Text(data.title, key: const ValueKey('panel-title'), style: tt.titleMedium, textAlign: TextAlign.center),
          ),
        ),
      ),
      const SizedBox(width: kMinTouch), // vyvážení křížku, aby byl nadpis opravdu uprostřed
    ]);

    Widget statusIcon() => switch (data.kind) {
          ProxyPanelKind.warning => const ProxyStatusIcon(ProxyStatus.warning, size: 56),
          ProxyPanelKind.failed => const ProxyStatusIcon(ProxyStatus.error, size: 56),
          ProxyPanelKind.success => const ProxyStatusIcon(ProxyStatus.success, size: 56),
          ProxyPanelKind.expired => const ProxyIcon('update', size: 56),
          ProxyPanelKind.request => const SizedBox.shrink(),
        };

    final body = <Widget>[
      if (data.visual != ProxyPanelVisual.none) ProxyPanelVisualView(visual: data.visual),
      if (!data.isRequest) ...[
        const SizedBox(height: ProxySpace.s8),
        Center(child: statusIcon()),
        const SizedBox(height: ProxySpace.s12),
      ],
      if (data.preview != null) ...[
        Center(child: data.preview!),
        const SizedBox(height: ProxySpace.s12),
      ],
      if (data.message != null)
        Text(data.message!,
            key: const ValueKey('panel-message'),
            style: tt.bodyLarge,
            textAlign: data.isRequest ? TextAlign.start : TextAlign.center),
      const SizedBox(height: ProxySpace.s24),
      if (data.isRequest)
        // žádné tlačítko není předvybrané ani zvýrazněné jako výchozí; obě mají stejný styl
        Row(children: [
          Expanded(child: ProxyButton(label: data.acceptLabel!, icon: 'accept', width: double.infinity, onPressed: onAccept)),
          const SizedBox(width: ProxySpace.s12),
          Expanded(child: ProxyButton(label: data.denyLabel!, icon: 'reject', width: double.infinity, onPressed: onDeny)),
        ])
      else
        ProxyButton(label: data.closeLabel, width: double.infinity, onPressed: onClose),
    ];

    return Semantics(
      container: true,
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: data.title,
      child: FocusScope(
        autofocus: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: size.height * kPanelMinHeightFraction, maxHeight: size.height * 0.9),
          child: DecoratedBox(
            key: const ValueKey('panel-surface'),
            decoration: const BoxDecoration(
              color: kPanelBackground,
              borderRadius: BorderRadius.vertical(top: Radius.circular(kPanelTopRadius)),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                // obsah v safe area (výřezy, zaoblené rohy, lišta gest), pozadí panelu ne
                padding: EdgeInsets.fromLTRB(
                    pad.left + ProxySpace.s16, ProxySpace.s8, pad.right + ProxySpace.s16, pad.bottom + ProxySpace.s16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // fokus po zobrazení do panelu (na nadpis), ne na žádné tlačítko
                    Focus(key: const ValueKey('panel-focus'), autofocus: true, child: header),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Spodní panel: vyjede zespoda (výchozí 220 ms), bez zatemnění pozadí. Dotyky mimo panel jdou dál
/// na obsah pod ním (panel je jen položka v Stacku, žádná bariéra). Při omezeném pohybu jen prolnutí.
/// Vkládá se nad celý obsah aplikace (MaterialApp.builder).
class ProxyBottomPanelHost extends StatefulWidget {
  const ProxyBottomPanelHost({
    super.key,
    required this.controller,
    required this.child,
    this.duration = const Duration(milliseconds: 220),
  }) : assert(duration >= kPanelMinDuration && duration <= kPanelMaxDuration, 'doba vyjetí 150-250 ms');

  final ProxyPanelController controller;
  final Widget child;
  final Duration duration;

  @override
  State<ProxyBottomPanelHost> createState() => _ProxyBottomPanelHostState();
}

class _ProxyBottomPanelHostState extends State<ProxyBottomPanelHost> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: widget.duration);
  ProxyPanelData? _shown;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChange);
    _a.addStatusListener((s) {
      if (s == AnimationStatus.dismissed && widget.controller.current == null && _shown != null) {
        setState(() => _shown = null);
      }
    });
    _onChange();
  }

  @override
  void didUpdateWidget(ProxyBottomPanelHost old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onChange);
      widget.controller.addListener(_onChange);
      _onChange();
    }
  }

  void _onChange() {
    final cur = widget.controller.current;
    if (cur != null) {
      setState(() => _shown = cur);
      if (_a.status != AnimationStatus.completed && _a.status != AnimationStatus.forward) _a.forward();
    } else if (_shown != null) {
      _a.reverse();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final data = _shown;
    Widget? panel;
    if (data != null) {
      final surface = ProxyBottomPanelSurface(
        data: data,
        onAccept: widget.controller.accept,
        onDeny: widget.controller.reject,
        onClose: widget.controller.close,
      );
      final fade = FadeTransition(opacity: _a, child: surface);
      panel = reduce
          ? fade
          : SlideTransition(
              position: Tween(begin: const Offset(0, 1), end: Offset.zero)
                  .animate(CurvedAnimation(parent: _a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
              child: fade,
            );
    }
    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        widget.child,
        if (panel != null) Positioned(left: 0, right: 0, bottom: 0, child: panel),
      ],
    );
  }
}
