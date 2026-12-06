# PROJECT_STATUS

## rozhodnutí autora (2026-12-05)
- schváleno: ic_warning (přesunuta do assets/icons), poloměr 14 dp, panel 24 dp a 40 %, "Zamítnout" v panelu, velká písmena v QR, popisek "ProxyLink (v3.0.0)"
- odloženo ("zatím ok"): ověření obličejem, fáze 9 pluginy
- deleguje: LICENSE (hotovo: MIT) a copyright v OFL.txt (hotovo)
- čeká se na: dokument LAB a ikony, viz docs/CO_POTREBUJU.md

## aktuální úkol
proxylink v3.0.0: spodní panel (pop-up) napsán včetně zkušebních stavů a widget testů; fáze 0-8 jako dřív. NEPŘELOŽENO ani nespuštěno v dartu.

## změněné soubory (poslední celek: spodní panel)
- lib/panel/ (modely, řadič, vizuály, panel a hostitel, vzorky, scope), test/panel_test.dart, docs/panel.md
- lib/share/share_screen.dart (nabídky sdílení přes panel), lib/main.dart (edge-to-edge, pozorovatel Zpět, hostitel panelu), lib/settings/settings_screen.dart (ladicí náhled), lib/l10n/app_cs.arb, pubspec.yaml (wakelock_plus)

## předchozí celek: fáze 6, 7, navigace
- lib/settings/: settings_screen, features_screen, appearance_screen, about_screen, marketplace_screen, feature_settings, appearance_settings, update_checker, marketplace_catalog, net_fetch
- lib/background/background_manager.dart; tools/patch_android.py (kotlin MainActivity + ConnectionService, manifest, strings)
- lib/home_shell.dart (navigace Připojení / Sdílení / Nastavení), lib/main.dart, lib/services.dart, lib/app_info.dart
- lib/design/proxy_status.dart (animace s reduce motion), lib/l10n/app_cs.arb, pubspec.yaml
- test/settings_test.dart, marketplace/catalog.json, FEATURE_PLAN.md, THIRD_PARTY.md, docs/android.md, README.md
- smazáno: lib/qr/qr_dev_screen.dart a pairing_bootstrap.dart (nahrazeny skutečnými obrazovkami)

## dokončeno a ověřeno (spuštěno)
- tools/check_noise_vector.py (Noise XXpsk3 i XX shodné s oficiálními vektory), scripts/qr_experiment.py, scripts/contrast.py
- tools/patch_android.py na maketě flutter create: opakované spuštění beze změny, manifest a strings jsou platné xml
- statická kontrola: žádné nefunkční importy, všechny texty z arb existují

## NEOVĚŘENO u panelu
OLED splynutí, pod lištou gest/tlačítek, gesta, zatemnění (žádné; průchod dotyků jen widget test), keep-awake, fokus a čtečka, pořadí tlačítka Zpět. podrobně docs/panel.md.

## nehotovo
- ověření obličejem: chybí model s ověřenou licencí a snímání (UI to hlásí, obličej nenabízí)
- fáze 9 pluginy: záměrně nezačato (čeká na výslovný pokyn)
- LAB (animace fajfky a křížku podle LAB) a launcher ikony; licence ikon a log (viz docs/CO_POTREBUJU.md)
- výběr cílového zařízení při sdílení, průběh přenosu v UI, ios share extension, automatické hledání zařízení v síti

## poslední ověření
- NEspuštěno: flutter analyze, flutter test, build, telefon (v prostředí není flutter ani dart)
- github: nic nenahráno, k zápisu nemám přístup

## další krok
- ty: nahraj do pracovní větve, spusť workflow build, pošli chyby; nastav APP_ORG a Secrets před vydáním
- pak: oprava chyb překladu a testů, ověření na zařízení
