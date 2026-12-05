import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'design/proxy_theme.dart';
import 'design/tokens.dart';
import 'home_shell.dart';
import 'l10n/app_localizations.dart';
import 'panel/panel_controller.dart';
import 'panel/panel_scope.dart';
import 'panel/proxy_bottom_panel.dart';
import 'services.dart';
import 'share/share_intent.dart';
import 'share/share_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // obsah (a panel) sahá pod systémové lišty; barvy lišt průhledné
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
  ));
  // Zpět má při zobrazeném panelu přednost: registrace PŘED runApp (observery se volají v pořadí registrace)
  final panel = ProxyPanelController();
  WidgetsBinding.instance.addObserver(ProxyPanelBackObserver(panel));
  // licence písem Sol (SIL OFL 1.1) se zobrazí v O aplikaci > Licence
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
        ['Sol Mono, Sol Regular (Sol Sans), Sol Display'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  runApp(ProxyLinkApp(panel: panel));
}

class ProxyLinkApp extends StatefulWidget {
  const ProxyLinkApp({super.key, required this.panel});
  final ProxyPanelController panel;
  @override
  State<ProxyLinkApp> createState() => _ProxyLinkAppState();
}

class _ProxyLinkAppState extends State<ProxyLinkApp> {
  late final Future<AppServices> _services = AppServices.create(navigatorKey);

  @override
  void initState() {
    super.initState();
    // Sdílet > "ProxyLink (v3.0.0)": obsah se jen předá obrazovce Sdílení, nic se neodešle samo
    _services.then((_) => ShareIntentService().start((s) {
          navigatorKey.currentState?.push(MaterialPageRoute<void>(builder: (_) => ShareScreen(initial: s)));
        }));
  }

  static const _delegates = <LocalizationsDelegate<dynamic>>[
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppServices>(
      future: _services,
      builder: (context, snap) {
        if (!snap.hasData) {
          return MaterialApp(
            theme: buildProxyTheme(kDefaultAccent),
            locale: const Locale('cs'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: _delegates,
            home: Scaffold(
              body: Center(
                child: snap.hasError
                    ? Builder(builder: (c) => Text(AppLocalizations.of(c).startupError))
                    : const SizedBox.shrink(),
              ),
            ),
          );
        }
        final services = snap.data!;
        return ProxyPanelScope(
          controller: widget.panel,
          child: Services(
          services: services,
          child: ListenableBuilder(
            listenable: services.appearance,
            builder: (context, _) => MaterialApp(
              navigatorKey: navigatorKey,
              theme: buildProxyTheme(services.appearance.accent),
              locale: const Locale('cs'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: _delegates,
              builder: (context, child) => ProxyBottomPanelHost(
                controller: widget.panel,
                child: ShareOfferHost(panel: widget.panel, child: child!),
              ),
              home: const HomeShell(),
            ),
          ),
        ));
      },
    );
  }
}
