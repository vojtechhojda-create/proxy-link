# jak nahrát projekt na GitHub a spustit build

repozitář: `vojtechhojda-create/proxy-link`. postup počítá s windows. nikdy nenahrávej hesla, tokeny, keystore (`.jks`) ani `key.properties`.

## 0. co potřebuješ
- účet na github.com s přístupem k repozitáři (musíš mít právo zápisu).
- nainstalovaný Git for Windows (git-scm.com). obsahuje přihlášení přes prohlížeč (Git Credential Manager).
- rozbalený zip `proxylink-v3-android-first.zip` (uvnitř složka `proxy-link`).

## 1. naklonuj repozitář a vytvoř pracovní větev
```
cd C:\\projekty
git clone https://github.com/vojtechhojda-create/proxy-link.git
cd proxy-link
git switch -c v3-android-first
```
nikdy neprac přímo na `main` a nic nemerguj automaticky. větev `v3-android-first` je jen pracovní.

## 2. vyčisti starý obsah (jen pokud v repozitáři něco je)
v3 je nová aplikace od nuly, starý kód se nepřebírá. v repozitáři ale mohou být tvoje starší soubory.
- podívej se, co tam je: `dir` (a `git log --oneline -5`). nic nemaž, dokud si nejsi jistý.
- chceš-li čistý stav jen na této větvi (historie na `main` zůstane): `git rm -r -q .` a potom smaž zbylé složky ručně. složka `.git` zůstává. tohle nemaže nic na `main`.
- neprovádět `git push --force`, nepřepisuj historii.

## 3. zkopíruj nové soubory (včetně skrytých)
skryté soubory (`.github`, `.gitignore`) se v Průzkumníku snadno přehlédnou. nejjistější je robocopy:
```
robocopy C:\\cesta\\k\\rozbalenemu\\proxy-link . /E /XD .git
```
(`/E` zkopíruje i podsložky, `/XD .git` přeskočí složku `.git`). robocopy vrací kódy 0-7 jako úspěch, to je normální.

## 4. zkontroluj, co se nahraje
```
git status
```
- musí tam být `.github/workflows/build.yml`, `.gitignore`, `pubspec.yaml`, `lib/`, `test/`, `assets/`, `tools/` atd.
- NESMÍ tam být žádný `.jks`, `.keystore`, `key.properties`, `.env`. (`.gitignore` je vyřazuje, ale ověř to.)
- složky `android/`, `ios/` apod. tam být nemají, vznikají při buildu.

## 5. commit a odeslání
commit zpráva musí začínat `v3.0.0 - ` a nesmí obsahovat slovo „spoj" ani slova, která ho obsahují. piš „připojení", „párování".
```
git add -A
git commit -m "v3.0.0 - první verze aplikace pro android (připojení, sdílení, zabezpečení)"
git push -u origin v3-android-first
```
při prvním pushi tě Windows vyzve k přihlášení přes prohlížeč. token nikam nepiš do souborů.

kdybys nechtěl příkazy: GitHub Desktop (desktop.github.com) umí totéž (Clone, Branch, Commit, Push). přes web (Add file > Upload files) to **nedoporučuji**: limit je 100 souborů najednou a skryté složky se tam špatně nahrávají.

## 6. spuštění buildu
1. na github.com otevři repozitář > záložka **Actions**. pokud je vypnuté, klikni na „I understand my workflows, go ahead and enable them" (nebo Settings > Actions > General > Allow all actions).
2. workflow **build** se spustí sám po pushi. otevři ho. vidíš joby:
   - `reference-checks` (rychlé kontroly, mělo by být zelené),
   - `android` (hlavní: analyze, testy, debug APK),
   - `desktop-ios` (jen pokus o překlad pro windows, macOS a ios; zelená tady neznamená, že to funguje).
3. po doběhnutí sjeď na **Artifacts** (dole na stránce běhu):
   - `proxylink-debug-apk`: stáhni, rozbal a nainstaluj APK do telefonu (povol instalaci z neznámých zdrojů pro prohlížeč nebo správce souborů),
   - `logs`: `analyze.log`, `test.log`, `build.log`.
4. APK se postaví i při neúspěšných testech, aby šlo aplikaci zkusit.

**první běh pravděpodobně spadne**: kód nikdy neprošel překladačem. otevři červený krok, zkopíruj log a pošli mi ho (nebo pošli `logs`). opravím a pushneš znovu.

## 7. po úspěšném buildu: vydání s podepsaným APK
1. vytvoř keystore (jednou, uschovej ho a **zálohuj**; bez něj nejde aplikaci aktualizovat):
```
keytool -genkeypair -v -keystore release.jks -alias proxylink -keyalg RSA -keysize 4096 -validity 10000
```
2. převeď na base64 (PowerShell):
```
[Convert]::ToBase64String([IO.File]::ReadAllBytes("release.jks")) | Set-Clipboard
```
3. na GitHubu: Settings > Secrets and variables > Actions:
   - **Secrets**: `KEYSTORE_BASE64` (vložená schránka), `KEYSTORE_PASSWORD`, `KEY_ALIAS` (`proxylink`), `KEY_PASSWORD`.
   - **Variables**: `APP_ORG` (reverzní doména pro applicationId, výchozí `online.vhojda`; po vydání už neměň).
4. značka musí odpovídat verzi v `pubspec.yaml` (`version: 3.0.0+1` → značka `v3.0.0`):
```
git tag v3.0.0
git push origin v3.0.0
```
5. workflow postaví a podepíše APK a vytvoří release `v3.0.0` se soubory `ProxyLink-v3.0.0.apk` a `.sha256`. aplikace z nich při kontrole aktualizací čte verzi a kontrolní součet.

## 8. po prvním zeleném běhu
- commitni `pubspec.lock` (vznikne při `flutter pub get`; do repozitáře patří, aby buildy byly opakovatelné).
- slučování do `main` děláš ručně přes Pull Request, až budeš chtít.

## časté potíže
| příznak | co zkontrolovat |
|---|---|
| workflow se nespustí | Actions jsou vypnuté (viz krok 6.1); soubor musí být přesně v `.github/workflows/` |
| `Permission denied` u `ci_prepare.sh` | volá se přes `bash`, mělo by být v pořádku; pokud ne, pošli log |
| `flutter analyze` hlásí chyby | pošli `analyze.log`, opravím |
| testy padají | pošli `test.log` |
| `Resource not accessible by integration` při vydání | Settings > Actions > General > Workflow permissions: povol „Read and write", nebo vydání spouštěj z větve ve vlastním repozitáři |
| chybí Secrets pro podpis | krok 7.3 |
| `git push` odmítnut (403) | nemáš právo zápisu do repozitáře, nebo jsi přihlášený jiným účtem |
