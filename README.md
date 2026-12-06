# ProxyLink 3.0.0

Why not connect it securely? When we can.

autor: Vojtěch Hojda. stav: fáze 0-8 napsané (bez ověření obličejem a bez pluginů), nepřeloženo ani nespuštěno. android první. přehled: `FEATURE_PLAN.md`.

## nahrání na GitHub

postup krok za krokem: `docs/GITHUB_TUTORIAL.md`.

## build bez lokálního flutteru (GitHub Actions)

workflow `.github/workflows/build.yml` při každém pushi: ověří referenci Noise, vytvoří složku `android/` (`flutter create`, `tools/patch_android.py`: minSdk 33, oprávnění, share target, služba na pozadí; viz `docs/android.md`), spustí `flutter analyze`, `flutter test` a `flutter build apk --debug` a nahraje debug APK jako artefakt. pc a ios joby jsou jen kontrola překladu (`continue-on-error`).

před prvním vydáním nastav v repozitáři Settings > Secrets and variables > Actions:
- Variable `APP_ORG` (výchozí `online.vhojda`, z tvé domény): reverzní doména pro applicationId. po vydání se nemění.
- Secrets `KEYSTORE_BASE64` (`base64 -w0 release.jks`), `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`. keystore nikdy nenahrávej do repozitáře.
- vydání: tag `v3.0.0` vytvoří release s podepsaným APK a souborem `.sha256`.

## první spuštění (lokálně)

složka obsahuje jen ručně napsané soubory (`lib/`, `assets/`, `test/`, `pubspec.yaml`). platformní složky vzniknou takto:

```
flutter create --project-name proxylink --org <tvoje.org> --platforms=android,ios,windows,macos .
python tools/patch_android.py   # minSdk 33, oprávnění, share target, FlutterFragmentActivity
```

pak zkontroluj `git diff` (flutter create nesmí přepsat `lib/main.dart` ani `pubspec.yaml`) a spusť:

```
flutter pub get
flutter gen-l10n
flutter test
flutter run
```

## oprávnění kamery (po flutter create)

- android: oprávnění doplní `tools/patch_android.py` (INTERNET pro sokety v místní síti, CAMERA pro čtení QR, USE_BIOMETRIC pro otisk prstu).
- ios: do `ios/Runner/Info.plist` přidej `NSCameraUsageDescription` (text vysvětlí čtení QR kódu).

## struktura

viz `docs/PHASE_0.md`. kontrast tokenů: `python scripts/contrast.py` zapíše `docs/contrast.md`. měření čitelnosti qr: `python scripts/qr_experiment.py` zapíše `docs/qr_measurement.md`.

## licence

kód: MIT (`LICENSE`). písma Sol: SIL OFL 1.1. třetí strany: `THIRD_PARTY.md`.

písma Sol: SIL OFL 1.1 (`assets/fonts/OFL.txt`). zatím jde o preview řezy.
ikony a loga: podklady autora (zatím bez samostatné licence, viz `docs/CO_POTREBUJU.md`). licence knihoven: `THIRD_PARTY.md`.
