# nastavení 3.0.0: seznam ke schválení

stav: NÁVRH, nic z toho není provedeno. zdroj: Prefs.kt, SettingsSections.kt, Link.kt (hello a caps), PROJECT_STATUS.md.
pravidlo návrhu: z uložených klíčů a z protokolu se nic nemaže, pc a transport se nemění. mění se jen to, co uživatel vidí.

## A. zůstává v nastavení (čtyři sekce ze zadání)

funkce
- automatické přijetí od spárovaných: Prefs.autoAccept (klíč autoaccept), čte Link.kt. AKTUÁLNÍ VÝCHOZÍ JE ZAPNUTO, zadání chce vypnuto
- limit velikosti souboru: Prefs.autoAcceptMaxMb (acceptmax), čte Link.kt; dnes platí jen pro automatické přijetí
- sdílení poblíž: v kódu NEEXISTUJE (viz otázka 2)

vzhled
- téma Brand / Černobílé: Prefs.palette (klíč theme), migrace schema 4 už hotová
- režim tmavý / světlý / podle systému: Prefs.themeMode (thememode)

zabezpečení
- biometrie před odesláním: authSend (auth_send), výchozí vypnuto, sedí
- před přijetím od neznámého: authReceiveUnknown (auth_recv_unknown), výchozí zapnuto, sedí
- před změnou zabezpečení: authSecurity (auth_security), výchozí zapnuto, sedí
- otisk zařízení: dnes AppSignaturePanel
- ověření SHA-256: dnes HashTool (HashSection.kt)

o aplikaci
- verze (AppVersion.DISPLAY), licence (nový text LICENSE), text o zabezpečení a soukromí (řetězce sec_short_1 až 4)

## B. používá protokol nebo migrace: klíč i kód ZŮSTÁVAJÍ, jen zmizí z nastavení nebo dostane jiné místo

- name (klíč name): pole "name" v hello, používají PhoneLink, Notifier, NfcShare. uživatel ho nemůže přejmenovat, pokud zmizí jediná položka, která ho mění
- id a spárovaná zařízení (s_<id>, p_<id>, preferred): důvěra, pole "id" v hello. seznam zařízení je jediné místo, kde se zařízení zapomíná
- caps, v, app, min: Capabilities (hello), UI se jich netýká
- clipsend, clipreceive, clipon, cliphist, clipmax, clipdays, clippause: schránka (Link.kt, ClipSendActivity, Widgets); autosync -> clipsend + clipreceive je migrace 1 -> 2
- imgq: kvalita obrázků (Link.kt, NfcShare), normalizace je v migraci
- audiostream (PcAudio), musicctl (NowPlaying, hello caps), screenfps (ScreenShare): používá protokol
- phonepeers: PhoneLink, PhonePeers
- autoconnect, boot, userdisc, openrecv, notifhide: chování aplikace, čte Link.kt, BootReceiver, Notifier
- thememode, theme: migrace 2 -> 3 a 3 -> 4
- font, monofont, textscale, uidensity, elemsize, shape: migrace 3 -> 4 je maže (už provedeno v kódu), proto se přestávají číst; UI je dál ukazuje do přepisu

## C. návrh na odstranění z UI (stránky a položky mimo čtyři sekce)

- stránka Funkce se seznamem stránek (FeaturesSection) a přepínač zobrazení karty Sdílení (Features.shareEnabled; Sdílení je podle zadání vždy hlavní karta)
- Vzhled: všechny staré palety, výběr písma, mono písma, zaoblení, hustota, velikost prvků a textu, pozadí a sklo (bgType, bgColors, bgAnimate, bgIntensity, glassQuality), import vlastních motivů (customThemes, CustomThemes.kt), výměna launcher ikon (AddonsSection)
- stránka Připojení a párování (seznam zařízení, spojení, přenosy, schránka)  [viz otázka 3]
- stránka Oznámení a widgety (notifHideContent, WidgetsPanel)  [viz otázka 3]
- stránka Telefony (PhonesScreen): párování telefon-telefon zůstává dostupné z dlaždice Jednorázový kód
- stránky Hudba a Obrazovka (RemoteSections): texty slibují ovládání hudby a sdílení obrazovky, zadání zakazuje UI o živém sdílení obrazovky
- stránka Jazyk (LanguageSection): Android 13 má jazyk aplikace v systému (localeConfig je v manifestu)
- ukázkový panel (PanelDemoPanel), Diagnostika, testy zabezpečení (SecurityTestPanel), seznam oprávnění, startScreen, briefStatus, quickPanel, haptics
- nepoužité soubory: NotConnectedScreen.kt, DashboardTiles.kt, DashboardCards.kt, DashboardLayoutFiles.kt, DashboardLayout (dashboard_layout), části DashboardParts.kt

## otázky k rozhodnutí

1. výchozí hodnota automatického přijetí: dnes zapnuto, zadání vypnuto. nová instalace dostane vypnuto; stávajícím uživatelům hodnotu zachovat (návrh), nebo jim ji vypnout?
2. "sdílení poblíž (výchozí vypnuto)": nic takového v aplikaci není. navrhuji přepínač nezobrazit, dokud nemá funkci (zadání zakazuje falešné přepínače), nebo ho napojit na příjem NFC a telefon-telefon (NfcReceiveHost, PhoneLinkHost). co chceš?
3. zadání dává čtyři sekce "a nic dalšího", ale seznam zařízení (zapomenutí zařízení), jméno zařízení a schránka nemají jiné místo. navrhuji je schovat do sekce Zabezpečení (zařízení, jméno) a Funkce (schránka zapnuto / vypnuto). schválit, nebo je opravdu odstranit z UI?
4. limit velikosti souboru: ponechat jako limit automatického přijetí, nebo nový tvrdý limit pro každý přenos (protokol má MAX_FILE a pc to musí znát)?
5. jazyk: odstranit stránku Jazyk a odkázat na systémové nastavení jazyka aplikace?
