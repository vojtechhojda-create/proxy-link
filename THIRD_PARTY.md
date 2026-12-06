# knihovny a zdroje třetích stran

Licence knihoven se zobrazují v aplikaci (O aplikaci > Zobrazit licence) z metadat balíčků. Zde jen seznam přímých závislostí; **jejich licence jsem neověřoval**, ověří se při prvním `flutter pub get` (`flutter pub deps` a licenční stránka aplikace).

| závislost | k čemu |
|---|---|
| flutter, flutter_localizations, intl | rozhraní a lokalizace |
| flutter_svg | vykreslení ikon |
| qr | generování matice QR |
| zxing2 | čtení QR (dekodér) |
| camera | obraz z kamery pro scanner |
| crypto, cryptography | sha-256, hmac, x25519, chacha20-poly1305, argon2id |
| flutter_secure_storage | klíče a nastavení v systémovém úložišti |
| file_picker | výběr souboru a dialog uložení |
| receive_sharing_intent | android Sdílet > ProxyLink |
| local_auth | systémové biometrické ověření |
| wakelock_plus | displej zůstane zapnutý, dokud panel čeká na odpověď |

- písma Sol Mono, Sol Regular (Sol Sans), Sol Display: SIL Open Font License 1.1 (`assets/fonts/OFL.txt`, kopie `docs/licenses/OFL-Sol.txt`). řádek s copyright má doplněného držitele (Vojtěch Hojda) a adresu jeho účtu na GitHubu; stejnou úpravu je potřeba udělat i v samotném repozitáři písem (`sol-fonts/OFL.txt`), kde zůstal `TODO`.
- ikony `assets/icons`, loga `assets/logos`: podklady autora.
- Noise: protokol je veřejná specifikace; testovací vektory z projektu cacophony (`test/vectors/noise_vectors.json`, zdroj uveden v souboru). licenci tohoto souboru jsem neověřoval.
- model obličeje: **žádný není přibalen.** před přibalením se musí ověřit licence vah (viz docs/security.md).
- licence samotného projektu: MIT (`LICENSE`, Copyright (c) 2026 Vojtěch Hojda). Písma Sol zůstávají pod OFL 1.1, což MIT nemění. Nejde o právní radu.
