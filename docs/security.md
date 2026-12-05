# zabezpečení a sdílení: rozhodnutí a stav (fáze 4 a 5)

stav: napsáno, **nepřeloženo ani nespuštěno** (v prostředí není flutter ani dart).

## sdílení (fáze 4)
- zprávy: `share_offer` (text a odkaz nesou obsah, soubor jen metadata a náhled), `share_decision`, `share_chunk`, `share_end`, `share_result`, `share_cancel`. vše přes šifrovaný kanál Noise.
- limity: soubor max 25 MiB, text max 8192 znaků, náhled max 40 kB, část 32 KiB. jedna nabídka naráz, další se odmítne.
- příjem: nic se neotevírá automaticky, schránka se nečte (kopírování jen na tlačítko), název souboru se čistí (path traversal, řídicí a obousměrné znaky, vyhrazená jména windows), spustitelné a skriptové přípony se odmítnou (i skryté ve víc příponách), soubor se ukládá až po ověření velikosti a sha-256 přes systémový dialog uložení.
- náhled z nedůvěryhodných dat: jen png, max 40 kB, dekódování se zmenšením, při chybě náhradní ikona. náhled vytváří odesílatel ze svého obrázku.
- QR sdílení: jen text a odkaz do 160 B, formát `PLSHARE1:<T|U>:<base64url>`. **QR není šifrované.** odkaz jen http a https.
- android Sdílet > "ProxyLink (v3.0.0)": intent filtry s tímto popiskem přidává `tools/patch_android.py` (text/plain a */*). nic se neodešle samo, obsah se předá obrazovce Sdílení. popisek v seznamu cílů je neověřený.
- vypnutí: Nastavení > Funkce > Sdílení (příjem se odmítá, odesílání se nenabízí).
- zatím chybí: výběr cílového zařízení (použije se první připojené), průběh přenosu v UI, ios share extension.

## zabezpečení (fáze 5)
- heslo: Argon2id (19 MiB, 2 průchody, 1 vlákno = minimum OWASP), náhodná sůl 16 B, uložen jen hash a parametry v bezpečném úložišti. po 5 chybách zámek 30 s, dál zdvojnásobování (max 1 h). rychlost na zařízeních jsem neměřil.
- heslo je vždy záloha. zapnout „Ověřit při důležitých akcích“ jde jen s nastaveným heslem.
- otisk prstu: systémové biometrické ověření (`local_auth`, android BiometricPrompt). aplikace nevolí typ biometrie, použije se to, co má zařízení zapsané. na desktopu jen pokud je dostupná.
- důležité akce (návrh, schval): přijetí zařízení a přijetí souboru (běžné), odpárování, změna zabezpečení a smazání dat obličeje (kritické; obličej samotný nestačí, použije se otisk nebo heslo).
- **obličej: NENÍ hotový.** je napsaná logika (kosinová podobnost, práh, náhodné pořadí úhlů, uložení embeddingů, mazání), ale není model a není snímání z kamery. model (MobileFaceNet nebo podobný) se nesmí přibalit, dokud není ověřená licence vah; tu jsem neověřil a nemohu ji stáhnout. aplikace obličej proto nenabízí a říká proč.
- práh 0,65 je opatrný odhad, nic jsem neměřil (žádné FAR/FRR).
- navržený text pro uživatele (ke schválení): „Ověření obličejem provádí aplikace sama. Nenahrazuje systémový zámek a nemusí odolat fotografii nebo videu.“
- data obličeje: jen v zařízení, bez odesílání, jdou smazat v Nastavení > Zabezpečení.

## co zůstává
- fáze 6 (nastavení kompletně, O aplikaci, aktualizace, Marketplace), fáze 7 (režim služby), obličej, hlavní navigace, animace (čeká na LAB).
