# FEATURE_PLAN: dlouhodobé požadavky a jejich stav

stav = napsáno (kód existuje) / ověřeno (spuštěno) / chybí. **Dart kód zatím nikde není ověřen** (v prostředí není flutter).

| fáze | požadavek | stav |
|---|---|---|
| 0 | plán, architektura, model hrozeb | napsáno (docs/PHASE_0.md, docs/protocol.md), otevřené otázky viz PROJECT_STATUS |
| 1 | design systém: tokeny, 4 motivy, písma Sol, tlačítko, ikony, stavy, kontrast | napsáno; kontrast spočten skriptem (ověřeno); animace podle LAB chybí (je obecná animace s reduce motion) |
| 2 | QR generátor a scanner, ověření dekódováním | napsáno; změřeno zástupným dekodérem (zxing-cpp), dekodér aplikace neověřen |
| 3 | připojení: jednorázový token, Noise, potvrzení, odpojení, "Povolit další zařízení" | napsáno; Noise reference ověřena oficiálními vektory (python), Dart neověřen |
| 4 | sdílení: náhled, přijmout/odmítnout, share target, limity, QR sdílení | napsáno |
| 5 | zabezpečení: heslo Argon2id, otisk prstu, ověření akcí | napsáno |
| 5 | ověření obličejem | **chybí** (model s ověřenou licencí a snímání; je jen logika) |
| 6 | nastavení (Funkce, Vzhled, Zabezpečení, O aplikaci), aktualizace, Marketplace (jen čtení) | napsáno |
| 7 | android integrace: služba na pozadí (dva režimy), minimální oprávnění, share target | napsáno (kotlin v tools/patch_android.py), na zařízení neověřeno |
| UI | spodní panel (pop-up) se stavy a widget testy | napsáno, neověřeno (docs/panel.md, seznam NEOVĚŘENO) |
| 8 | GitHub Actions, podepsané vydání, README, licence | workflow napsán a prošel actionlintem, nespuštěn; LICENSE: MIT (zvolil jsem na pokyn autora, lze změnit) |
| 9 | pluginy | záměrně nezačato (jen připravené místo; čeká na výslovný pokyn) |
