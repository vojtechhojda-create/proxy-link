# spodní panel (pop-up)

stav: napsáno jako samostatný widget se zkušebními stavy a widget testy. **Nic z toho jsem nespustil** (v prostředí není flutter) a nic nebylo ověřeno na telefonu.

## soubory
- `lib/panel/proxy_bottom_panel.dart`: `ProxyBottomPanelSurface` (vzhled, použitelný samostatně) a `ProxyBottomPanelHost` (vyjetí, vkládá se do `MaterialApp.builder`)
- `lib/panel/panel_controller.dart`: `ProxyPanelController` (`show()` vrací výsledek), `KeepAwake`, `ProxyPanelBackObserver`
- `lib/panel/panel_models.dart`, `panel_visuals.dart` (šipka, skenování), `panel_samples.dart` (zkušební stavy + náhled), `panel_scope.dart`
- `test/panel_test.dart`

## tvar a barvy (podle zadání)
- pozadí `#000000` (výjimka vůči `#111A2E`), bez okraje a stínu, sahá na levý, pravý i spodní okraj a pod systémovou lištu; spodní rohy rovné, horní 24 dp (`kPanelTopRadius`, odhad, ke schválení).
- výška aspoň 40 % displeje; delší obsah panel prodlouží (písmo se nezmenšuje). strop 90 % výšky, nad ním se obsah posouvá. **výchozí 40 % vs. vzor ~45 % rozhodneš ty.**
- obsah má odsazení podle safe area (`viewPadding`), pozadí ne. aplikace musí kreslit pod systémové lišty: `main()` volá `SystemUiMode.edgeToEdge` a průhledné lišty.
- záhlaví: křížek vlevo (u žádosti Zamítnout, jinak Zavřít), nadpis uprostřed.
- tlačítka Přijmout a Zamítnout jsou široká a mají stejný styl jako ostatní (`ProxyButton`); žádné není předvybrané a fokus po zobrazení jde na záhlaví, ne na tlačítko.
- stavy: žádost, varování, neprošlo, prošlo, vypršelo. rozlišují se ikonou (trojúhelník, křížek, fajfka, kruhové šipky `update`) a textem.
- animace jen vizuál: šipka doprava (ikona `back` převrácená, posun), skenování (rámeček a čára). šipka doleva je zrcadlení šipky doprava. při omezeném pohybu statický snímek. nic nerozpoznává. nová ikona se nekreslila.

## chování
- **bez zatemnění.** panel je jen položka ve `Stack` nad obsahem, žádná bariéra: dotyky mimo panel jdou dál na obsah pod ním, dotyky na panel panel zachytí. testováno widget testem (neověřeno na telefonu).
- vyjetí zespoda 220 ms (povoleno 150-250 ms, mimo rozsah selže assert); při omezeném pohybu jen prolnutí bez posunu.
- displej se nevypíná, dokud se čeká na odpověď na žádost (`wakelock_plus`, příznak okna); po odpovědi, zavření, vypršení i nahrazení se uvolní. jiné stavy displej neudržují.
- žádost může vypršet (`expiresIn`): výsledek `expired`, panel se změní na stav "vypršelo" a zůstane, dokud ho uživatel nezavře.
- systémové Zpět zavře panel jako Zamítnout. `ProxyPanelBackObserver` se registruje v `main()` před `runApp`, takže má přednost před zavíráním obrazovek.
- nový panel nahradí předchozí (ten skončí jako `dismissed`).
- dostupnost: panel pojmenuje trasu (`scopesRoute`, `namesRoute`), nadpis je hlavička a živá oblast, křížek má popisek, vizuály se čtečce neohlašují.
- v aplikaci se zatím používá pro příchozí nabídky sdílení (`ShareOfferHost`). potvrzení nového zařízení při párování zůstává na obrazovce Připojení. v ladicím sestavení je v Nastavení položka "Zkušební stavy panelu" (v release není).

## NEOVĚŘENO (nešlo ověřit, nic z toho jsem nezkoušel)
- zda panel opravdu splyne s okrajem OLED displeje a sahá pod lištu gest i pod tlačítka (edge-to-edge, `viewPadding` na reálných zařízeních a ve výřezech)
- gesta a tlačítka systémové navigace, předpověď zpětného gesta androidu
- že Zpět při zobrazeném panelu opravdu panel zavře dřív než obrazovku (pořadí observerů)
- že dotyky mimo panel procházejí i na zařízení (ověřeno jen widget testem, který se ještě nespustil)
- udržení displeje zapnutého (`wakelock_plus`) a jeho uvolnění
- fokus do panelu a čtečka (TalkBack): `autofocus` na záhlaví je v testu, na zařízení neověřen
- plynulost vyjetí a prolnutí, omezení pohybu v systému
- čtečka: popisky a živá oblast
- widget testy nebyly spuštěny, mohou obsahovat chyby

## schválená rozhodnutí (2026-12-05)
- horní rohy 24 dp a výška 40 %: schváleno
- popisek "Zamítnout" v panelu, "Odmítnout" ve zbytku aplikace: schváleno beze změny
- po vypršení zůstává panel "Vypršelo" zobrazený, dokud ho uživatel nezavře, a u stavů bez volby je kromě křížku tlačítko Zavřít: beru jako schválené (nezpochybněno)
- nový balíček `wakelock_plus` pro udržení displeje: nezpochybněno
