# protokol připojení (v1) - návrh a stav

stav: implementováno v dartu (lib/pairing/noise, lan_transport), NEPŘELOŽENO ani nespuštěno v dartu. logika Noise je ověřena referencí v pythonu proti oficiálním vektorům.

## handshake
`Noise_XXpsk3_25519_ChaChaPoly_SHA256`. responder = zařízení, které zobrazuje qr. iniciátor = skenující.
- psk = HKDF-SHA256(token), prázdná sůl, info `proxylink/v1/pairing-psk`, 32 B (`lib/pairing/pairing_crypto.dart`).
- qr nese otisk (sha-256 veřejného klíče responderu, base32).
- tok: zpráva 1 (e) -> zpráva 2 (e, ee, s, es) -> iniciátor spočítá otisk přijatého klíče a **porovná s qr; při neshodě přeruší a zprávu 3 neposílá** -> zpráva 3 (s, se, psk) s názvem skenujícího zařízení v šifrovaném payloadu.
- po zprávě 3 je kanál šifrovaný oběma směry. teprve potom responder ukáže potvrzení s názvem a po "Přijmout" obě strany uloží klíče protistrany.

## ověřeno referenčním skriptem (`scripts/noise_prototype.py`, spuštěno, knihovna noiseprotocol)
| případ | výsledek |
|---|---|
| správný token a otisk | spárováno, název zařízení přenesen šifrovaně |
| špatný token | responder odmítne zprávu 3 (neplatný tag) |
| podvržený klíč | iniciátor přeruší po zprávě 2, zpráva 3 se neodešle |
| upravená zpráva 3 | odmítnuto |
| přehrání zprávy 3 do nové relace | odmítnuto |
psk z tokenu `AAAAAAAAAAAAAAAAAAAAAAAAAA` je `a7dc2238...3d5d`; Dart test `test/pairing_test.dart` kontroluje stejnou hodnotu.

Tohle ověřuje **návrh**, ne kód aplikace. Knihovna pro Dart/flutter není vybrána.

## zprávy v kanálu (`pairing_messages.dart`)
`decision {accepted}`, `unpair`, `unpair_ack`. json, max 256 B, jen známé typy a pole, nic jiného se nepřijme.

## odchylky od zadání a otevřené body
1. **hash tokenu:** zadání chce na zobrazujícím zařízení ukládat jen hash. token je zároveň psk, responder tedy musí mít jeho odvozeninu v paměti po dobu platnosti qr (max 180 s). na disk ani do logu se nic neukládá, po použití, vypršení nebo zámku se psk přepíše nulami. ověření důkazu znalosti dělá tag handshaku, ne porovnání hashů. souhlasíš?
2. **atomické použití:** `PairingTokenVault.tryConsume()` je synchronní, v jednom isolate ho nemohou použít dvě souběžné žádosti. transport s více isolaty by to musel řešit jinak.
3. **limit pokusů:** 5 chybných pokusů zneplatní qr, prodleva 250 ms * 2^(n-1). hodnoty jsou návrh.
4. **výchozí stav spínače "Povolit další zařízení": vypnuto.**
5. **noise knihovna** a **síťová vrstva** (mdns, adresa v qr, síť bez společné wi-fi) nejsou rozhodnuté. do té doby je transport `UnavailableTransport` a aplikace hlásí nedostupnost.
6. **název protistrany:** skenující ho posílá v šifrované zprávě 3; zobrazující ho po vyčištění ukáže v potvrzení. skenující zatím ukládá kód zařízení (název responderu protokol neposílá).


## rozhodnutí z fáze 3b (autor je nechal na mně, potvrď nebo změň)
1. **síť:** jen místní síť (wi-fi, ethernet, hotspot jednoho ze zařízení), tcp. **žádný relay, žádný cloud.** bez společné sítě připojení nejde. řešení: zapnout hotspot na jednom zařízení.
2. **adresa v qr:** formát je `CONNECTION1:<token>:<od>-<do>:<kod>:<otisk>:<host>:<port>`. host smí být jen soukromá ipv4 (10/8, 172.16/12, 192.168/16, 169.254/16), takže qr nemůže přimět aplikaci připojit se na internet. žádné mdns.
3. **noise:** vlastní implementace publikovaného protokolu (`lib/pairing/noise/noise.dart`) nad primitivy z balíčků `cryptography` a `crypto`, protože v prostředí nejde sestavit rust `snow`. struktura je 1:1 s `tools/noise_ref.py`, která souhlasí s oficiálními vektory (XXpsk3 i XX, handshake hash i transportní zprávy). **není auditována.** za rozhraním `PairingTransport` ji lze vyměnit za prověřenou knihovnu.
4. **opětovné připojení** spárovaných zařízení: `Noise_XX` bez tokenu na poslední známé adrese. responder pustí jen otisk, který zná. adresa se po změně sítě může změnit a protistrana pak není dosažitelná (odpojení se označí jako čekající). automatické hledání zařízení v síti zatím není.
5. rámcování: 2 bajty délky + data; první rámec klienta nese bajt typu (1 = párování, 2 = znovunavázání) a zprávu 1 handshaku.
6. spojení čeká nejvýše 5 s na každý krok. chybný token zvýší počítadlo (zpomalení a zámek po 5 pokusech), přerušení po neshodě otisku počítadlo nezvyšuje.
7. oprávnění androidu: `INTERNET` (tcp sokety v místní síti), `CAMERA` (čtení qr). nic dalšího.
