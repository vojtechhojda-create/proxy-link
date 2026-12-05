# android: oprávnění a služba na pozadí

Všechno nastavuje `tools/patch_android.py` po `flutter create` (idempotentně). minSdk 33.

## oprávnění a proč
| oprávnění | důvod |
|---|---|
| INTERNET | tcp sokety v místní síti (připojení, sdílení); čtení GitHubu jen po akci uživatele |
| CAMERA | čtení QR kódu |
| USE_BIOMETRIC | systémové ověření otiskem prstu |
| FOREGROUND_SERVICE | služba na pozadí po dobu připojení |
| FOREGROUND_SERVICE_CONNECTED_DEVICE | typ služby connectedDevice (android 14+) |
| CHANGE_NETWORK_STATE | android 14 vyžaduje pro typ connectedDevice aspoň jedno z vyjmenovaných oprávnění; tohle je nejméně citlivé |
| POST_NOTIFICATIONS | trvalé upozornění služby (android 13+) |

`allowBackup=false`: klíče jsou vázané na zařízení, záloha by je stejně nešla obnovit.

## služba na pozadí
- žádné trvalé běžení: služba běží jen, když je aspoň jedno aktivní spárované zařízení.
- základní režim "Jen když je připojeno": služba se spustí až po připojení v dané relaci (spárování nebo úspěšné odeslání) a po odpojení se vypne. po restartu aplikace sama nenaskočí.
- režim "Automaticky": spustí se při startu aplikace, pokud je zařízení spárované; zapíná ho jen uživatel.
- typ connectedDevice, upozornění s nízkou prioritou, texty v `res/values/proxylink_strings.xml`. zavření aplikace uživatelem službu ukončí.
- **výklad zadání (potvrď):** "auto-pair" jsem pochopil jako automatický start služby při spárovaném zařízení; "připojeno" jako stav po spárování nebo odeslání, protože mezi zařízeními neběží trvalé spojení.
- **neověřeno na zařízení:** zda foreground služba udrží živý Dart isolate se soketem, když je aplikace na pozadí. po smazání aktivity systém engine zruší, služba proto jen drží proces při přepnutí aplikace na pozadí.
- ikona upozornění je ikona aplikace; adaptivní ikona se v upozornění může zobrazit nevhodně (je potřeba monochromní ikona upozornění).
