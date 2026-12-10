# feature plan

backlog a stav požadavků (verze 2.0.0-alpha.4). stavy: HOTOVO-OVĚŘENO (build i telefon) / NEOVĚŘENO (je v kódu a v ui, bez překladu a testu na telefonu) / ČÁSTEČNĚ / CHYBÍ / ODLOŽENO. nic z této verze není HOTOVO-OVĚŘENO: poslední build prošel před celkem 4 (schránka); všechno novější je jen napsané a staticky zkontrolované (závorky, klíče řetězců), což není překlad ani test.

## redesign 3.0.0 (aktuální směr, 8. 12. 2026; nahrazuje akcenty Granát / Ocel / Jantar a sklo z dřívějších bloků)
stav: build prošel (hlásí autor, jedna malá chyba čeká na log od autora a zatím se neřeší); na telefonu a tabletu NEOVĚŘENO
- témata Brand a Černobílé, tmavé i světlé, výchozí podle systému: v kódu. Černobílé světlé zatím není, jen výchozí světlé barvy Materialu bez zelené (TODO v Palette.kt). migrace Prefs schema 4 (téma, režim, odstranění voleb písma, zaoblení a hustoty)
- nástěnka (název, stavová karta 64 dp s pěti stavy + Připojování, mřížka 2x2 bez scrollu, kapsle 56 dp): v kódu, na 360x640 NEOVĚŘENO
- příchozí žádost (dolní panel, odpočet 60 s, oznámení s akcemi, celoobrazovková žádost, obrazovka zapnutá jen po dobu žádosti, nejdéle 70 s): v kódu, na zamčeném telefonu a Androidu 14+ NEOVĚŘENO
- Sdílení (seznam přenosů se stavy z historie a z přenosů této relace, filtry): v kódu
- Nastavení (Funkce, Vzhled, Zabezpečení, O aplikaci): v kódu. přepínač "sdílení poblíž" záměrně chybí, dokud funkce neexistuje
- tablet (lišta 64 dp, dva sloupce, panel max 560 dp), banner "Vzhled byl upraven": v kódu, NEOVĚŘENO
- čeká na schválení: smazání nepoužitých souborů a řetězců po redesignu (seznam v PROJECT_STATUS.md)
- nezahájeno: sdílení poblíž (viz níže), Černobílé světlé, silná hrana ze zadání má pod 3:1 (rozhodnutí autora, docs/contrast.md)

## fronta požadavků autora (8. 12. 2026, po celku 7), v pořadí důležitosti
- QR kódy tečkované s korekcí 30 % a skener jen s polem kamery: HOTOVO V KÓDU (celek 7), NEOVĚŘENO kamerou
- tmavý režim: nadpisy a některé texty v Nastavení nejsou vidět: PŘÍČINA NALEZENA (chyběl LocalContentColor, text bez barvy byl černý), OPRAVENO V KÓDU (celek 8), NEOVĚŘENO na zařízení
- tmavý režim: jemnější akcenty jako tečka u připojeného zařízení na nástěnce; barva tečky podle stavu (zelená připojeno, oranžová čeká, bílá výchozí, když se nehledá zařízení): V KÓDU (celek 8), NEOVĚŘENO na zařízení
- Černobílé téma: volba akcentu v Nastavení > Vzhled: žádný / podle stavu (např. zelená při připojení) / barva z palety: CHYBÍ, potřebuje rozhodnutí o paletě
- logo pro tmavý režim s jednoduchým nenápadným akcentem (tvar značky se nemění, jen barvy; launcher ikona a monochromatická ikona zůstávají podle originálu): V KÓDU (celek 10: šedé závorky, zelená příčka), NEOVĚŘENO na zařízení
- hudba: obrázek skladby u přehrávače. pc už obal posílá (media.art, docs/protocol-media-screen.md) a systémový přehrávač ho ukazuje; zbývá zjistit, kde ho autor v aplikaci nevidí: ČÁSTEČNĚ, ověřit čtením kódu, pc se nemění
- schránka Android -> pc automaticky: obráceně funguje. Android 10 a novější zakazuje čtení schránky na pozadí, takže plně automatické odeslání bez akce uživatele nejde bez omezení; možnosti: odeslání při návratu do aplikace, zkratka nebo dlaždice rychlého nastavení, klávesnice (IME), služba přístupnosti. CHYBÍ, potřebuje rozhodnutí autora o kompromisu
- sdílení přes hotspot (dlaždice dole na nástěnce): vybrat soubor, zapnout hotspot, zjistit zařízení poblíž a poslat žádost. totéž co plánované sdílení poblíž (Bluetooth + hotspot); potřebuje nový přímý protokol telefon-telefon, oprávnění Bluetooth a NEARBY_WIFI_DEVICES. NEZAHÁJENO, největší položka
- auto-connect: autor potvrdil, že funguje: HOTOVO-OVĚŘENO (autorem)

## v3 (směr, rozhodnutí autora: rozšiřovat android 2.2.3 po celcích)
- celek 1: ProxyActionButton, ProxySlideAction: napsáno, NEPŘELOŽENO (viz PROJECT_STATUS.md)
- celek 2: komponenty zapojeny (nástěnka, odeslání souboru, odpárování), kapsle navigace, okraje 16 dp, akcenty Granát / Ocel / Jantar, zobrazená verze 3.0.0: napsáno, NEPŘELOŽENO (viz PROJECT_STATUS.md)
- celek vzhled: ikony (24 vector drawable), konstanty, kapsle, skrytí sdílení, nová nástěnka, segmenty sdílení + náhledy, čtyři karty nastavení + stránka Funkce, spodní panel (komponenta + ukázka), docs/contrast.md: napsáno, NEPŘELOŽENO (viz PROJECT_STATUS.md)
- styl M3E (vlastní tvary a stisk), fonty (Inconsolata + Manrope), plochý povrch (FLAT_ONLY), karty 28 dp, příchozí žádost jako panel, Granát #D67579: napsáno, NEPŘELOŽENO (viz PROJECT_STATUS.md)
- odloženo: odstranění starých voleb Vzhledu a dlaždic akcí (po buildu), ShareConfirm jako panel, celek 3 (QR, připojení, zabezpečení)
- zbývá z požadavků v3 (nezahájeno): slider pro nebezpečný typ souboru (potřebuje klasifikaci typů), panel v toku příchozí žádosti a odeslání, QR s tokenem 128 bitů a hashem, náhledy sdílení, sdílení poblíž (BLE + LocalOnlyHotspot, šifrovaný kanál), režimy služby, kontrola aktualizací z GitHub Releases, marketplace, docs/android.md, docs/security.md
- sdílení poblíž (požadavek autora 8. 12. 2026): Bluetooth najde příjemce, vytvoří se dočasný hotspot (LocalOnlyHotspot), příjemce se připojí, po přenosu se vše odpojí a údaje sítě se zapomenou; šifrovaný kanál. STAV: ZATÍM NEEXISTUJE (nezahájeno). v Nastavení > Funkce proto zatím NENÍ přepínač (zadání: výchozí vypnuto, popis jednou větou; přepínač se přidá, až bude funkce skutečně fungovat). závislost: nový přímý protokol android-android (viz ANDROID-ANDROID níže), pc se nemění; potřebuje oprávnění Bluetooth (scan / advertise / connect) a NEARBY_WIFI_DEVICES, které manifest dnes nemá
- závislost na pc: žádná pro celek 1; QR a protokol v3 budou vyžadovat rozhodnutí o kompatibilitě s protokolem 2 na pc

## budoucí etapy (schváleno do plánu, neimplementováno)
- ANDROID-ANDROID (výslovně v plánu): trvalé párování telefon-telefon a tablet-telefon, auto-connect mezi nimi a přímé spojení bez pc. dnes existuje jen jednorázový přenos obrázku přes tiket (NFC / QR) a relé přes společné pc. potřebuje nový přímý protokol (server a klient v aplikaci, výměna klíčů při párování s potvrzením, typ zařízení v hello, tj. pole "dev" je od 2.2.3 připraveno). pc se tím nemění
- balík 2 (dashboard bez editačních prvků, plynule volná šířka i výška dlaždic a pořadí, jednotný sdílecí panel) a balík 3 (skutečný glass s rozmazáním obsahu za plochou, slider, switch, json schéma 2): čekají na schválení
- sdílení obrazu do pc: závisí na pc protějšku, který ho dnes nepodporuje

## přímé spojení telefon-telefon: NÁVRH (spoj5, fáze 2, bod 3), NEIMPLEMENTOVÁNO, čeká na schválení
vychází z toho, co v kódu je (NfcShare: tiket, TLS s připnutým otiskem, jednorázový token, rámce 4 B délka + JSON, hash; Discovery: mdns `_proxylink._tcp`; hello pole "dev"). pc protokol, pc kód a jednorázový přenos obrázku se nemění
- identita: každé zařízení má trvalý klíč EC P-256 v Android Keystore (jiný než krátkodobý klíč nabídky) a jeho otisk SHA-256 je id zařízení
- párování (jednou): A ukáže stávající tiket (NFC / QR, 90 s, jednorázový token); B se připojí přes TLS, připne otisk z tiketu a pošle hello s tokenem, jménem, typem ("dev") a svým otiskem; A odpoví svým otiskem. oba ukážou 6místný kód z SHA-256(otisk A + otisk B + token); přenos se spáruje, až když uživatel potvrdí na obou telefonech. potom oba uloží otisk, jméno a typ protějšku
- autentizace při dalším připojení: vzájemné TLS s připnutými otisky obou stran (klíč relace vzniká znovu v každém spojení, takže je pro každý přenos jiný); cizí otisk = spojení se zahodí před jakýmikoli daty. odchylka od zadání: žádný sdílený tajný klíč ani vlastní AES-GCM nad TLS (byl by to druhý šifrovací systém)
- hledání: mdns se značkou typu telefon, jen při zapnutém příjmu v okolí; auto-connect až později
- přenos: znovu použít rámce, nabídku, souhlas příjemce a SHA-256 z NfcShare; obecný soubor místo jen obrázku
- zapomenutí zařízení smaže uložený otisk
- omezení: síť s izolací klientů; kód z 6 číslic jen potvrzuje, že obě strany vidí totéž, hlavní ochrana je připnutý otisk a jednorázový token
- UI: až po schválení; nové texty musí jít do values i values-cs
rozhodnutí: (1) vzájemné TLS s připnutými otisky místo sdíleného klíče, (2) mdns server jen při aplikaci v popředí, (3) 6místný kód místo druhého QR: SCHVÁLENO autorem (výchozí volby návrhu)
stav: celek 1 (identita, uložení, kód) a celek 2 (párování přes QR a kód, vzájemné TLS, stránka telefony) napsány; protokol párování ověřen na JVM, android část nepřeložena; zbývá celek 3 (opětovné připojení a přenos souborů); viz PROJECT_STATUS.md

## základ pro vlastní Quick Share (spoj5, fáze 2): audit kódu, ŽÁDNÁ změna kódu
požadavky zadání proti tomu, co už je v `core/NfcShare.kt` (jednorázový přenos obrázku telefon-telefon; ověřeno čtením kódu, ne během):
- lokální P2P bez cloudu a serveru: HOTOVO V KÓDU (krátký TLS server v lokální síti nebo hotspotu odesílatele, TTL 90 s); Wi-Fi Direct a Bluetooth objevování: CHYBÍ, záměrně odloženo (komentář v NfcShare: žádné další oprávnění ani párovací dialog)
- ověření před přenosem: HOTOVO V KÓDU (jednorázový token v tiketu z NFC nebo QR; příjemce musí přenos při každém přijetí potvrdit)
- šifrování: HOTOVO V KÓDU na úrovni TLS (AEAD, nová klíčová dvojice jen pro jednu nabídku, otisk certifikátu v tiketu, klient ho připíná); vlastní vrstva AES-GCM nad TLS: NEPŘIDÁNA (byl by to paralelní systém a změna protokolu)
- jiný klíč = nepřijmout a smazat: HOTOVO V KÓDU (neshodný otisk nebo token spojení zahodí před odesláním dat; ověřit testem)
- SHA-256 po dokončení: HOTOVO V KÓDU (hash na obou stranách, potvrzení)
- žádné automatické přijímání od cizích: HOTOVO V KÓDU (rozhodnutí příjemce, DECISION_MS 70 s)
- CHYBÍ / vyžaduje nový protokol: trvalé párování telefon-telefon s výměnou klíčů (viz budoucí etapy ANDROID-ANDROID), jiné typy než obrázek, krátký číselný kód jako druhá cesta
stav: bez implementace; další krok, až bude výslovně zadán, je přímý protokol telefon-telefon (potřebuje rozhodnutí o výměně klíčů)

## stav v2.2.3 (android, vizuální vrstva PROXYglass Spoj, částečně, jen napsáno)
tokeny, písma Manrope a JetBrains Mono, paleta brand dark, tlačítka, filtry, přepínač, pole, spodní navigace, karty, logo na pozadí; O aplikaci zachována přes LegacyLook. nedokončeno: terciární a destruktivní tlačítko, ikonové dlaždice, karta zařízení, propojená dvojice, dolní listy, přechody, průběh. nic neověřeno buildem ani na zařízení; kontrasty spočítané

## stav v2.2.3 (android, balík 2C, jen napsáno; čistá logika otestována lokálně, zbytek nepřeložen)
json schéma 2 motivů (motion, glass_frame, glass_button, controls, gradient; schéma 1 a vestavěné motivy beze změny), rozdělení skla na glass_frame (SURFACE a FLOATING) a glass_button (INTERACTIVE) s děděním, dílčí kontrola čitelnosti přechodu a skla (není to záruka čitelnosti celé aplikace), import (nahrazující, po potvrzení) a export rozložení dashboardu ve stávajícím formátu v1 s přísnou validací. čočka v JSON, PROXYkey, PROXYbridge, aktualizátor, balík 3 nezačaty. build a zařízení neověřeny

## stav v2.2.3 (android, balík 2B.3, jen napsáno)
jemný čočkový efekt (bez chromatické aberace) ve stávajícím Glass.kt přes jeden AGSL shader (api 33): tlačítka, kulička přepínače a sliderů při stisku; jen u skutečného skla, jinak fallback bez čočky; spodní navigace zůstává neprůhledná. Backdrop / Haze nepřidány: žádná dohledaná verze Backdrop necílí na Compose 1.7 (nejstarší doložená 1.10), upgrade toolchainu je odložen na tvůj souhlas. nic neověřeno buildem ani na zařízení

## stav v2.2.3 (android, balík 2B.2, jen napsáno)
dotažení vzhledu: filtry Share zalomené do řádků, spodní navigace neprůhledná podle motivu (výjimka z voleb glass), systémové lišty podle motivu aplikace, podstránky nastavení bez horního pásu (kompaktní šipka + název v obsahu), pružná odezva přepínače a slideru (respektuje vypnuté animace). čočkový efekt: k dalšímu posouzení, není implementován ani vypuštěn; renderer beze změny (vlastní Glass.kt), Backdrop / Haze: minimální požadavky na Compose a Kotlin neověřeny, upgrade se neprovedl. nic neověřeno buildem ani na zařízení

## stav v2.2.3 (android, balík 2B.1, jen napsáno)
jednotný liquid glass ve třech úrovních (karty, tlačítka, pole, lišty, navigace, dialogy, sheet), skutečný blur pozadí a pro spodní lištu i obsahu pod ní, systémový blur oken u dialogů, přiznaná náhrada a vypnutí, nastavení v řádcích (název vlevo, ovladač vpravo, vysvětlení za "i"). částečné: Připojení a párování, Zabezpečení a Oznámení si nechaly staré členění a poznámky. nic neověřeno buildem ani na zařízení. dál: 2C json schéma 2 (včetně sekcí glass_button a glass_frame), PROXYkey až po předání 2B.1

## stav v2.2.3 (android, balík 2B, jen napsáno)
sklo (skutečné rozmazání pozadí za plochou, průsvitná náhrada, vypnuto) na hlavičce a dlaždicích dashboardu, jemný gradient s velmi pomalou volitelnou proměnou, odezva na stisk (zvětšení v mezích mezer, jeden ripple), velký slider a sladěný switch. částečné: sklo jen na dashboardu, ne na dialozích a navigaci. nic neověřeno buildem ani na zařízení. dál: 2C json schéma 2

## stav v2.2.3 (android, balík 2A, jen napsáno)
dashboard s hlavičkou zařízení a dlaždicemi, plynule volná šířka a výška, pořadí a viditelnost dlaždic s editorem v nastavení, jednotný sdílecí krok (obsah, cíl, potvrzení, průběh) přes ShareConfirm, telefon poblíž jen pro jeden obrázek. nic neověřeno buildem ani na zařízení. pilot glass (2B) a json schéma 2 (2C) čekají

## stav v2.2.3 (android, balík 1, jen napsáno)
nastavení v 6 sekcích, jazyk podle systému / čeština / English, test připojení jen na tlačítko, ikony telefon / tablet / pc, vědomé přepnutí zařízení; podrobnosti v PROJECT_STATUS.md. nic z toho není ověřeno buildem ani na zařízení

## stav v2.2.2 (android) / 2.2.1 (pc), starší
stavy: HOTOVO-OVĚŘENO / NEOVĚŘENO (v kódu, bez překladu a testu na telefonu) / ČÁSTEČNĚ / ODLOŽENO. NIC z androidu není HOTOVO-OVĚŘENO: kód se od úprav nikdy nepřeložil. na pc je ověřen jen tsc a selftest (linux)
- HOTOVO-OVĚŘENO (pc, selftest na linuxu): párování, host, soubory, relay, schránka, hello s v / app / caps / min, stavy kompatibility zařízení
- NEOVĚŘENO (nově v kódu pc): volitelná capability "echo" v hello (caps), echo.request / echo.response beze změny dat, ověření SHA-256 hashe, ochrana proti přehrání jednorázového nonce, 10s timeout, zrušení echo.cancel, rate limit 30 s na zařízení, limit velikosti 1 KB; nové logo (1024x1024); moderní horizontální layout PC aplikace (860x590 px) s přepínáním QR kódů přes záložky, přetahováním souborů z Windows Exploreru (drag & drop), Windows taskbar progress barem; Windows integrace jako sdílení (kontextová nabídka Windows Exploreru "Odeslat přes ProxyLink" v HKCU Classes shell, složka SendTo "Odeslat do", AppUserModelId dev.proxylink.pc, registrace protokolu proxylink://, second-instance předávání odkazů a souborů, Windows toast notifikace, autostart při startu systému); loopback HTTP bridge pro rozšíření na 127.0.0.1:8766; WebExtension pro prohlížeče Chrome a Zen Browser v proxylink-extension/ (popup, kontextové menu, klávesová zkratka Alt+Shift+P)
- HOTOVO V KÓDU MOBILU (2c, neověřeno; dřív ČEKÁ NA MOBIL): mobilní protějšek pro test zabezpečení "echo" (vygenerování náhodného testovacího souboru do 1 KB, jednorázový nonce, odeslání echo.request, ověření identity, TLS spojení, nonce a hashe z echo.response, hlášení "vyžaduje aktualizaci pc" bez oznámené capability echo v hello)
- NEOVĚŘENO (android, v2.3 části 2c + 2d + slider, jen napsáno): test zabezpečení spojení přes pc capability "echo" (automatický po připojení, tlačítko, zrušení, výsledky zabezpečeno / zařízení není ověřené / spojení se nepodařilo ověřit / vyžaduje aktualizaci pc); ověření BiometricPrompt před odesláním (výchozí vypnuto), před přijetím od neznámého odesílatele (zapnuto) a před změnou zabezpečení (zapnuto); odeslání obrázku telefon-telefon přes nfc (HCE tiket) nebo qr (vstup je karta "Telefon–telefon" na nástěnce, ne na kartě sdílení), přenos přes místní tls, příjem s potvrzením; StepSlider jako stupnice s kuličkou
- NEOVĚŘENO (android, v2.3 část 2a, jen napsáno): nastavení bez podstránek (zařízení, připojení, přenosy vč. schránky, vzhled, oznámení vč. widgetů a dlaždice, soukromí vč. nástroje sha-256, diagnostika, o aplikaci), 2 motivy brand a navyOrange tmavé i světlé s přepínačem tmavý / světlý / podle systému, migrace starých motivů (Prefs schema 3), jednotný AppSwitch a StepSlider, zkrácené "o aplikaci"; 2b hotová v kódu (neověřeno): sekce doplňky, import json motivů se striktní validací a kontrolou kontrastu, seznam, náhled, smazání, docs/theme-schema.md + ukázka; zbývá 2c test zabezpečení a biometrie, 2d nfc obrázek
- NEOVĚŘENO (android, starší): písmo a velikost textu, zaoblení, hustota, velikost prvků, panel rychlých akcí, stavy StateNote, interaktivní oznámení se zrušením a timeoutem, soukromí oznámení, sdílení a přímé cíle, widgety, ruční sha-256, zámek spojení, kontrola podpisu aplikace, verze a kompatibilita v aplikaci
- ČÁSTEČNĚ: kontrola podpisu (mechanismus hotový, referenční otisk prázdný = nic neblokuje); kompaktní mezery (jen hustota a StateNote); launcher ikony (vlastní jen brand a navy orange, což od 2a pokrývá oba motivy)
- ODLOŽENO (potřebuje protokol 3, transport nebo rozhodnutí): přenos obrazovky (nfc telefon-telefon je od 2d v kódu pro obrázky, neověřeno), pozastavení a obnovení přenosů, zpráva pro zrušení přenosu, stažení čekající žádosti na pc, jemné úpravy ikon
- zablokováno uživatelem: veřejný sha-256 otisk release certifikátu; android build a windows build k ověření

## stav podle oblastí (starší, do verze alpha.4)
- HOTOVO-OVĚŘENO (jen uživatelem hlášené, starší): schránka (odeslání a příjem, rychlá); build po opravě setPreferredDevice
- NEOVĚŘENO, v kódu a v ui: widgety (akce soubor/fotka/schránka, stav připojení, schránka, barvy podle palety); přenosy: náhled sdíleného obrázku, obrázek v oznámení, uložený název při shodě, otevření po přijetí; dlaždice rychlého nastavení; reconnect známých zařízení; podstránky nastavení + cs/en; migrace Prefs; hlavní přepínač schránky se skrytím tlačítek; limity a expirace historie schránky; limit auto-příjmu; Capabilities (preference vs schopnosti pc); kvalita obrázků; skener qr s potvrzením a zavřením po připojení; nfc obrazovka (štítky, stavy, timeout, potvrzení); ikona podle palety; 6 palet + systémové barvy; výběr písma; animace a ohraničení panelů; potvrzovací okno sdílení androidu s nfc/qr a přímé cíle pro spárovaná pc; o aplikaci: zabezpečení a soukromí, licence písem; allowBackup vypnuto
- ČÁSTEČNĚ: nastavení jako celek (chybí výjimky na zařízení, volba jazyka, texty oznámení a zbytku aplikace cs/en, reset s výběrem rozsahu, licence knihoven); oznámení a ovládání (bez vlastních voleb druhů oznámení, záměrně); ikony launcheru (jen brand a navyOrange, ostatní palety používají brand a nastavení to říká); přenosy (kvalita, limit, náhledy po přijetí a při sdílení ano; náhled před přijetím ne)
- CHYBÍ: náhled příchozího obrázku před přijetím (vyžaduje miniaturu v pc protokolu), volby při shodě názvu přepsat / zeptat se, volby vlastní a vždy se zeptat, odstranění metadat u originálu, heic; cílová zařízení schránky; licence knihoven; README
- ODLOŽENO / BLOKOVÁNO (potřebuje návrh, souhlas nebo změnu pc, pc se nemění): [nfc telefon-telefon: od 2d v kódu pro obrázky (HCE tiket + místní tls, konstanta NFC_PHONE_TO_PHONE zapnuta, neověřeno)]; qr kód telefonu pro opačný směr (čtečka v pc); pole "caps" v hello pc; živé sdílení obrazovky (níže); kontrola prvního párování přes mdns na straně pc

## podrobnosti k blokům a odložené body
- vzhled: implementováno v kódu, neověřeno buildem ani na telefonu: animace, ohraničení panelů, palety graphite / forest / plum / paper (paper je světlá), výběr písma (space grotesk + inter výchozí, inter, ibm plex sans, atkinson hyperlegible, systémové) s náhledem a uložením. verze a kompatibilita (pc 2.2.1, hotovo a pc selftest prošel; windows exe a android build neověřeny): pc posílá v / app / caps / min, čte údaje telefonu, odmítá příliš staré telefony a nic neposílá zařízení bez potřebné funkce, UI pc ukazuje verze a "requires a mobile update"; mobil oznamuje pc protokol, verzi a schopnosti, čte a zobrazuje, co pc oznámí, a nepouští funkce bez potvrzení (hotovo v kódu mobilu, neověřeno buildem); závislost na pc: pc musí posílat app / caps / min a číst údaje mobilu, zobrazení "vyžaduje aktualizaci mobilu" je na straně pc, odloženo; vzhled: 10 motivů (6 tmavých, 4 světlé) s náhledem, písmo (výběr, velikost textu, mono zvlášť), vzhled rozhraní (zaoblení, hustota, velikost prvků) v podkategoriích, hotovo v kódu a neověřeno buildem; jemné úpravy ikon neimplementovány; nfc telefon-telefon: odloženo, chybí transport mezi telefony bez změny pc; widgety (soubor / fotka / schránka, stav připojení) existují, ověřeno zapojení a pravdivý výsledek souboru; hotovo v kódu (neověřeno): systémové sdílení (oprava share-target na aliasech, pravdivý výsledek odeslání, důvod neaktivního tlačítka); kontrola release podpisu: mechanismus hotový v kódu (AppIdentity, blokace ve společné vrstvě), referenční otisk v res/values/release_cert.xml je prázdný a do doplnění se nic neblokuje; verze 2.2.2 / 5 nastavena, neověřeno buildem; ruční sha-256 souboru, ikona zabezpečení spojení s podrobnostmi a omezeními na nástěnce; interaktivní oznámení (spojení s odpojením, žádost přijmout / odmítnout, průběh se zrušením, soukromí na zamčené obrazovce), zrušení přenosu a timeout žádosti bez odpovědi; nepodporuje protokol: pozastavení a obnovení; kompaktní stránka vzhledu se skupinami, panel rychlých akcí na nástěnce (soubor / fotka / schránka, "další": nfc a sdílení obrazovky jako informace), pravdivé stavy přenosů, odstraněn mezikrok po připojení; volba zaoblení (hranatější / výchozí / zaoblené) přes theme, obnovit výchozí vzhled, kontrast loga paper 5,8:1. zbývá: ikony launcheru pro nové palety (dnes fallback na brand), splash/windowBackground ve světlé paletě (themes.xml je tmavé, při startu může krátce svítit tmavé pozadí), stávající palety brand a navyOrange mají slabý kontrast okrajů (outline ~1,5:1, doporučeno 3:1; nezměněno kvůli zachování vzhledu)
- sdílení v systémové nabídce: implementováno v kódu (neověřeno), viz PROJECT_STATUS.md: potvrzovací obrazovka s obsahem a cílem, přímé cíle pro spárovaná pc a zařízení přes pc, odstranění zkratky při zapomenutí, stav cíle na kartě sdílení. zbývá: ověřit na telefonu (pořadí zkratek, přenos po zavření aktivity). nfc ze sdílení (blok 5): implementováno jako volba v okně sdílení (neověřeno)
- obrazovka po připojení: implementováno v kódu (neověřeno), skener i nfc obrazovka se po skutečném připojení zavřou; zachování sdíleného obsahu řešit v bloku sdílení
- nfc ze sdílení: ShareActivity už má obrazovku s volbou cíle (ShareConfirmScreen), nfc by se nabídlo právě tam jako alternativa k připojení, až bude jasné řešení rozporu telefon-telefon u nfc obrazovky. nfc dál jen zahajuje párování, soubory přes pc
- o aplikaci: zabezpečení a soukromí; nutné ověřit v kódu (Link.kt tls, pin otisku certifikátu, hmac párování, žádný cloud) a body k ověření uvést v předání; nepoužít slovo end-to-end
- závislost na pc: pole "caps" v hello je od pc 2.2.1 hotové (pc ho posílá a čte); zbývá qr čtečka v pc a přímé spojení telefon-telefon
- NÁHLED OBRÁZKU PŘI PŘÍJMU PŘES NFC: nfc nepřenáší soubory (jen zahajuje párování, soubory jdou přes pc), takže příchozí obrázek dostane náhled v dialogu příchozí žádosti a v seznamu až po funkci "náhledy" z bodu 5. nic se nesimuluje; stav: plánováno
- o aplikaci / zabezpečení a soukromí: implementováno v kódu (neověřeno), viz PROJECT_STATUS.md
- widgety (tři akce, stav připojení, motivy) navážou samostatným úkolem AŽ PO nfc obrazovce

## další samostatný blok: nfc obrazovka (vzhled hotový v kódu, neověřeno; texty podle skutečné funkce, telefon-telefon BLOKOVÁNO)
pořadí: po ověření aktuálního celku nejdřív doladit nfc obrazovku, potom widgety.
požadovaný vzhled:
- uprostřed obsahové plochy výrazná jednoduchá nfc ikona
- pod ní hlavní text "přiložte telefony k sobě"
- menší doplnění "přibližte zadní strany telefonů k sobě"
- barvy podle aktuální palety, bez nové hlavní karty
- případná animace jemná a respektující vypnuté systémové animace
- dostupné zrušení a alternativa (zadání v tomto místě končí; předpokládám alternativu qr kód, k potvrzení)
omezení k vyřešení před implementací: existující NfcScreen čte štítek (reader mode) a nfc jen zahajuje párování; "přiložení telefonů k sobě" (telefon-telefon) vyžaduje u druhého telefonu emulaci karty (hce) nebo android beam, který android 13 nemá. to je v bodě 6 BLOKOVÁNO jako nový transport a potřebuje souhlas; vzhled obrazovky lze udělat hned, funkčnost telefon-telefon ne. nic se nesmí tvářit funkčně, dokud to neumí.
stav: vzhled hotový podle zadání v NfcScreen.kt (ikona, hlavní a vedlejší text, paleta, jemná animace respektující systémové nastavení, zrušit + qr). rozpor textu a funkce viz PROJECT_STATUS.md, zatím vysvětleno poznámkou na obrazovce. nfc a qr jsou dostupné i v okně sdílení androidu (implementováno, neověřeno). přepnutí textů na "přiložte telefony k sobě" je jedna konstanta NFC_PHONE_TO_PHONE, až bude spojení telefon-telefon existovat. widgety navazují až po ověření této obrazovky

## lokální živé sdílení obrazovky telefon -> telefon

stav: plánováno, zatím neimplementovat. žádný kód, závislost, oprávnění ani změna transportu.

účel: uživatel v reálném čase zobrazí obrazovku svého telefonu na druhém spárovaném telefonu. nejde o posílání screenshotů.

první rozsah:
- android -> android, obraz bez zvuku, pouze sledování bez vzdáleného ovládání
- lokální síť, bez cloudu, backendu a relay serveru
- jeden odesílatel, jeden příjemce
- žádné automatické nahrávání ani ukládání obrazu
- bez změn pc aplikace a pc protokolu

plánovaný průchod:
1. detail spárovaného a připojeného zařízení
2. "sdílet obrazovku"
3. příjemce výslovně přijme nabídku sledování
4. odesílatel udělí systémový souhlas se zachytáváním
5. teprve po obou souhlasech začne přenos obrazu
6. kterákoli strana může relaci ukončit

pořadí dialogů ověřit při návrhu podle pravidel androidu. před oběma souhlasy se nepřenáší žádný obraz.

plánované ovládání: samostatná obrazovka sledování, celý displej, správný poměr stran, reakce na otočení, kvalita úsporná / vyvážená / vysoká, viditelný stav relace, ukončení dostupné na obou stranách, srozumitelné chyby (odmítnutí, ztráta spojení, ukončení zachytávání systémem).

neslibuje se rozlišení, fps, latence ani kodek; určí se z návrhu a měření.

začlenění do ui:
- bez čtvrté hlavní karty (zůstává nástěnka / sdílení / nastavení)
- vstup v detailu připojeného zařízení, případně volitelná rychlá akce
- nová podstránka nastavení "sdílení obrazovky": povolit funkci (výchozí vypnuto), výchozí kvalita, zobrazovat rychlou akci, povolená spárovaná zařízení
- vypnutá funkce nezobrazuje rychlé akce ani panely mimo nastavení
- výběr důvěryhodného zařízení nenahrazuje souhlas s konkrétní relací
- do současného ui se nepřidává nic, co by slibovalo nehotovou funkci

podmínky implementace:
- veřejná android API, MediaProjection; ověřit požadavky foreground služby a souhlasů pro podporované verze
- android 13 zůstává minimum; novější možnosti podmínit verzí systému
- neobcházet chráněný obsah, systémová omezení ani odmítnutý souhlas; žádný root ani accessibility jako obejití
- obraz se neukládá do logů, diagnostiky ani historie
- identita protistrany přes existující párování; stejná síť není důvěra
- při odpojení nebo ukončení uvolnit zdroje a zastavit zachytávání
- podporu vyjednat přes capabilities, starší klienti zůstanou funkční
- před implementací ověřit, zda stávající mobilní transport a zabezpečení stačí; případné rozšíření navrhnout zvlášť, bez zásahu do pc
- nabídka se zobrazí jen u protistrany, která funkci podporuje

## mimo rozsah
cloud, reklamy, telemetrie, billing, placené funkce, google play. (přenos zvuku PC -> telefon byl později výslovně schválen uživatelem a je jen Windows, s povolením na PC i v telefonu: docs/protocol-media-screen.md) pc kód a pc protokol se nemění.
