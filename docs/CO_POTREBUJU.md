# co potřebuju od autora (LAB, ikony, rozhodnutí) a co v aplikaci chybí

## A. dokument LAB (vzhled)
pošli ho jako soubor (md, pdf nebo obrázky). pokud už máš starší `LAB_UI_PODKLADY.md`, stačí ho poslat a u každé části napsat, jestli platí i pro v3. paleta platí jen podle `proxylink_theme_palette.xlsx`.

co v něm hledám, konkrétně:
1. **animace stavů**: fajfka při úspěchu a křížek při chybě. jaký styl (kreslení tahu, zvětšení, prolnutí, jiný), délka v ms, křivka, jednorázově nebo opakovaně. má animaci mít i varování a informace? co se zobrazí při „omezeném pohybu" (statický snímek, nebo prolnutí). dnes je jen obecné zvětšení a prolnutí za 220 ms.
2. **časování**: jednotné hodnoty (krátká, střední, dlouhá animace v ms a křivky), přechody mezi obrazovkami, stisk tlačítka, přepínač.
3. **tlačítka**: stavy (normální, stisknuté, zakázané, fokus), tloušťka obrysu, vnitřní odsazení, ikona vlevo nebo vpravo, šířky. dnes obrys 1,5 dp a poloměr 14 dp.
4. **typografie**: velikosti a řádkování pro Sol Sans, Sol Display a Sol Mono. kdy se používá Mono (např. otisk, kód zařízení). existuje jen řez Regular: čím se má zvýraznit text místo tučného písma?
5. **mezery a mřížka**: dnes 4, 8, 12, 16, 24, 32 dp. stíny a zvýšení: žádné?
6. **hlavní navigace**: v zadání v3 není. dnes mám tři karty Připojení, Sdílení, Nastavení (vypnuté sdílení se skryje). chceš „nástěnku"? vzhled aktivní karty a ikony.
7. **obrazovka QR a scanner**: rozložení, vzhled rámečku scanneru (rohy, barva, animace), okraj karty QR.
8. **přepínače, seznamy, prázdné stavy, chybová hlášení, dialog hesla**.
9. **pravidla dostupnosti**: minimální velikost textu, chování při zvětšeném písmu.

dokud LAB nemám, nechám obecné animace a ostatní hodnoty tak, jak jsou.

## B. ikony
schváleno a hotovo: `ic_warning` je mezi ostatními v `assets/icons/`.

potřebuju od tebe:
1. **ikona aplikace (launcher)**: kterou variantu použít jako výchozí (Brand, Granát, Ocel, Jantar)? adaptivní ikona potřebuje popředí a pozadí: je pozadí plná barva `#111A2E`? souhlasíš s použitím `app_icon_mono.svg` jako systémové tematické ikony? barva launcheru se podle motivu v aplikaci měnit nedá.
2. **ikona upozornění služby** (lišta stavu): jednobarevný znak na průhledném pozadí. stačí `app_icon_mono.svg`, nebo chceš samostatný znak?
3. **šipka doprava**: dnes je to `ic_back` převrácená. chceš samostatnou `ic_arrow_right` (a ve stejném stylu tah 2, kulatá zakončení)?
4. **ikona „vypršelo"**: dnes `ic_update` (kruhové šipky). chceš vlastní (např. hodiny)?
5. **další ikony, které mi chybí**: kopírovat, smazat (data obličeje), zámek. dnes jsou ta tlačítka jen textová. pokud je chceš, dodej je ve stejném stylu (viewBox 24, tah 2); jinak je nechám bez ikon.
6. **ikony pro ostatní platformy** (windows .ico, macOS .icns, iOS) až budou ty platformy na řadě.
7. **licence ikon a log**: patří pod MIT spolu s kódem, nebo si je chceš nechat (např. jen pro projekt ProxyLink)? dnes nejsou nikde samostatně licencovány.

## C. nedostatky aplikace (co chybí nebo je neověřené)
- **nic z Dart kódu nebylo přeložené ani spuštěné.** první běh buildu bude s největší pravděpodobností červený a bude potřeba opravit chyby.
- na telefonu nic neběželo; na githubu nic není.
- sdílení: používá se první připojené zařízení (chybí výběr zařízení), chybí ukazatel průběhu přenosu.
- potvrzení nového zařízení při párování zatím neběží přes spodní panel (jen nabídky sdílení).
- po změně sítě se spárované zařízení nenajde (chybí hledání zařízení v síti).
- chybí iOS share extension.
- **ověření obličejem**: odloženo (model s ověřenou licencí a snímání z kamery). aplikace obličej nenabízí.
- **pluginy (fáze 9)**: odloženo na tvůj pokyn.
- neověřeno: dekodér QR aplikace (tmavá QR karta je skrytá), Kotlin služba na pozadí, popisek „ProxyLink (v3.0.0)" v seznamu sdílení, vzhled a chování spodního panelu na zařízení (viz `docs/panel.md`).
- Noise je vlastní implementace protokolu (python reference prošla oficiálními vektory, Dart verze neověřena, nic neauditováno).

## D. rozhodnutí, která zůstala otevřená
- `APP_ORG` (applicationId), výchozí `online.vhojda`; po prvním vydání se nemění.
- Secrets pro podpis (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`), viz `docs/GITHUB_TUTORIAL.md`.
- licence projektu je MIT (zvolil jsem na tvůj pokyn, není to právní rada). jinou volbu stačí vyměnit v souboru `LICENSE`.
- `sol-fonts/OFL.txt` v repozitáři písem má pořád `TODO`; stejnou úpravu copyright řádku udělej i tam.
