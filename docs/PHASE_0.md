# proxylink v3.0.0 - fáze 0: plán a architektura (revize po volbě flutteru)

stav: návrh. žádný produkční kód, nic nespuštěno kromě kontrol podkladů a výpočtu kontrastu.

## 0. podklady

| podklad | stav |
|---|---|
| ikony `ic_*.svg` (23) | přiloženo, `ic_warning` chybí (nakreslím ve fázi 1) |
| loga, `app_icon_*`, `app_icon_mono`, `logo_mark_*` | přiloženo |
| qr ukázky (8) | přiloženo (jen vzhled, obsah nepoužiju) |
| paleta xlsx | přiložena dvakrát, soubory jsou shodné (md5) |
| fonty Sol | přiloženo `sol-fonts-repo.zip`: **jen preview ttf** (Sans, Mono, Display, Serif), jen řez Regular, bez Bold/Italic. readme: Sans schválen, Mono/Display/Serif čekají na schválení. oficiální build (woff2) běží až v actions, v zipu není |
| licence OFL 1.1 | `OFL.txt` je, ale řádek copyright má `TODO: add repository URL` - doplní autor |
| LAB (vzhled) | **chybí** (`assets/lab/` je prázdná). animace a detaily z LAB navrhnu až po dodání |

kontrola češtiny: ve všech čtyřech preview fontech jsou přítomny všechny české znaky s diakritikou (kontrola cmap). kvalita kreslení a hintingu neověřena.

## a) struktura repozitáře (revize: flutter)

```
proxy-link/
  lib/
    design/       # tokeny, motivy, tlačítko, ikony, stavy
    l10n/         # arb (česky), všechny texty přes zdroje
    (další moduly přibudou po fázích: qr, pairing, share, security, settings)
  assets/         # ikony, loga, fonty, paleta
  android/ ios/ windows/ macos/   # vzniknou příkazem flutter create
  test/  scripts/  docs/  .github/workflows/
  PROJECT_STATUS.md  README.md
```

rozhraní pro pluginy a hub: jen interface v `lib/extension/` (bez implementace).

## b) technologie (revize: flutter, android první)

**rozhodnutí autora: flutter, jedna kódová báze pro android, ios, windows a macOS. vývoj začíná androidem** (minSdk 33), ostatní platformy se přidají až bude android hotový a každá projde vlastním ověřením.

co flutter přináší a co je riziko (nic z toho jsem zde neověřil, v prostředí není flutter sdk):

| oblast | postup | riziko / otevřené |
|---|---|---|
| ui, motivy, písma | jeden strom, `ThemeExtension` pro akcent, písma Sol z assets | sol je jen preview řez Regular |
| klíče | `flutter_secure_storage` (android keystore, ios/macOS keychain, windows credential manager) | ověřit podporu a chování na každé platformě |
| qr scanner | kamera + zxing dekodér; `mobile_scanner` na androidu stojí na ml kit (závislost na google službách), na desktopu nefunguje | "jeden scanner pro všechno" ve flutteru není samozřejmost, vyhodnotím ve fázi 2 |
| kamera na pc | pluginy pro windows/macOS jsou slabší | pc bez kamery = jen generování qr |
| noise | v dartu není prověřená kompletní implementace, kandidát: rust `snow` přes ffi | přidává rust toolchain do buildu, **rozhodnutí před fází 3** |
| model obličeje | `tflite_flutter` (android, ios), desktop experimentální; alternativa onnx | rozhodnout ve fázi 5 podle licence modelu |
| ios | share **extension** (nativní swift), oprávnění lokální sítě a bonjour v `Info.plist`, face id přes systém | build i podpis vyžadují macOS runner a apple developer účet |
| velikost, build | flutter desktop ~20-40 MB, actions OK (android na ubuntu, windows, macOS runner) | ios podpis jen přes Secrets |

co na pc a ios nebude jako na androidu: žádný foreground service ani auto-pair, žádný systémový "sdílet" cíl (pc: výběr souboru / drag and drop, ios: share extension později), otisk jen kde je systémové api, jinak nenabízet, kamera nemusí být.

## c) protokol a datové toky

**qr obsah** (ascii): `connection1:<token>:<od>-<do>:<kod_zarizeni>:<otisk>`
- `connection1` = prefix s verzí formátu. token 128+ bitů z csprng, base32 (bez znaků mimo ascii), platnost 60-180 s, otisk = sha-256 veřejného klíče (base32). parser striktní: přesný počet polí, povolené znaky, maximální délka, `od < do`, `do-od` v mezích.
- **mezera:** v qr není adresa zařízení. navrhuji, aby se příjemce našel přes mdns podle `kod_zarizeni` (viz transport). volitelně šesté pole `host:port` jako nápověda - otázka níže.

**párování (noise).** `Noise_XXpsk3_25519_ChaChaPoly_SHA256`, psk = token. zobrazující zařízení je responder, skenující initiator.
1. skener přečte qr, ověří platnost, najde zařízení v lokální síti.
2. handshake: responder pošle svůj statický klíč, skener spočítá sha-256 a **porovná s otiskem z qr, při neshodě přeruší**. token jako psk zajistí, že handshake dokončí jen ten, kdo qr viděl.
3. v zašifrovaném kanálu skener pošle název zařízení. zobrazující zařízení ukáže potvrzení s názvem. teprve po "potvrdit" obě strany uloží statické klíče protistrany. do té doby se nic neukládá.
4. token se na responderu drží jen jako hash, porovnání v konstantním čase, spotřeba atomicky (compare-and-set), po použití / vypršení nové qr. limit chybných pokusů, po překročení qr zneplatnit a zpomalit.
5. opakované připojení spárovaných zařízení: noise s již známými klíči, bez tokenu.

**knihovnu pro noise musím ještě vybrat a ověřit** (údržba, licence, jvm kompatibilita). nic si nevymýšlím: pokud není vhodná, vrátím se s alternativou (např. jiné prověřené schéma) před fází 3.

**odpojení:** odpárování smaže klíče a stav na obou stranách, když je druhé zařízení dosažitelné; jinak stav "čeká na odpárování" a dokončí se při dalším setkání.

**sdílení** (po spárování): zpráva typu text / odkaz / soubor / obrázek přes šifrovaný kanál. příjemce vidí náhled a **přijmout / odmítnout**. až po přijetí se uloží přes systémové úložiště. limity typu a velikosti, čištění názvu souboru (path traversal), nic se neotvírá automaticky, schránka se nečte potichu.

**sdílení přes qr (bez připojení):** navrhuji jen text a odkaz do malého limitu (kolem 300 B, přesný limit určí měření dekódování při korekci H), žádné soubory. pozor: takové qr **není šifrované** - kdo ho vidí, přečte obsah. otázka níže.

**transport:** lokální síť, tcp, objevení přes mdns/dns-sd (`_proxylink._tcp`, instance = `kod_zarizeni`). mdns jen když je aplikace v popředí / režim to dovolí.

**bez společné sítě:** bez relay nebo mobilních dat to nejde. možnosti: (1) zapnout hotspot na jednom zařízení a připojit druhé, (2) wi-fi direct (android-android, pc ne), (3) bluetooth (omezený přenos), (4) relay server. **nic z toho nevolím, je to otázka pro autora.** relay by porušil "žádný cloud".

## d) model hrozeb (stručně)

| hrozba | opatření |
|---|---|
| odposlech / vyfocení qr | token krátce platný, jednorázový, psk v noise; bez potvrzení na zobrazujícím zařízení se nic nespáruje |
| opakované použití tokenu | atomická spotřeba, hash na responderu |
| hrubá síla | 128+ bitů, limit pokusů, zneplatnění qr |
| podvržené zařízení | kontrola otisku klíče z qr, potvrzení s názvem, klíče se ukládají až po potvrzení |
| osoba u zobrazeného qr | potvrzení na zobrazujícím zařízení, režim "povolit další zařízení" vypnutelný |
| qr pro sdílení čte kdokoli | omezit na malý obsah, upozornit uživatele |
| nahrávka / fotka obličeje | vlastní ověření obličejem to **neřeší spolehlivě**, nejcitlivější akce vyžadují otisk nebo heslo, v ui to poctivě říct |
| škodlivý soubor / název | limity, sanitizace, žádné automatické otevření, opatrný náhled |

## e) otevřené otázky a předpoklady

otázky pro autora:
1. **noise ve flutteru:** rust `snow` přes ffi (doporučuji), nebo jiná prověřená knihovna? bez rozhodnutí do fáze 3 nezačnu.
2. **chybějící síť:** která varianta (hotspot, wi-fi direct, bluetooth), případně relay? bez rozhodnutí řešit jen společnou lokální síť.
3. **adresa v qr:** přidat volitelné pole `host:port`, nebo spoléhat jen na mdns?
4. **sdílení qr kódem:** jen text a odkaz do ~300 B, bez šifrování - souhlasíš?
5. **ios a macOS:** máš apple developer účet (podpis)? bez něj půjdou buildy jen nepodepsané. minimální verze iOS?
6. **fonty:** řez Regular stačí (bez tučného), nebo počkat na další řezy? kdo doplní copyright řádek v `OFL.txt`?
7. **LAB** dokument: dodej před fází 1.

předpoklady: minSdk 33 (android 13+), ui česky přes zdroje řetězců, slogan anglicky, žádné pluginy do fáze 9, aplikace hosti jen lokální data, žádný cloud ani telemetrie.

## kontrast (spočteno skriptem, wcag 2.x, vlastní výpočet z hex hodnot)

| motiv | accent (min 3:1) bg / surface / surface-2 | accent-text (min 4,5:1) bg / surface / surface-2 |
|---|---|---|
| brand | 7,61 / 6,96 / 6,27 | 7,61 / 6,96 / 6,27 |
| granát | 3,85 / 3,52 / 3,17 | 5,57 / 5,09 / 4,59 |
| ocel | 4,71 / 4,31 / 3,89 | 5,48 / 5,02 / 4,52 |
| jantar | 6,84 / 6,25 / 5,64 | 6,84 / 6,25 / 5,64 |

text `#E8EEF9`: 14,89 / 13,62 / 12,27. text-muted `#8FA0BF`: 6,56 / 6,00 / 5,41. všechny hodnoty splňují limity, bez úpravy odstínů. nejtěsnější: ocel accent-text na surface-2 (4,52) a granát accent na surface-2 (3,17).
