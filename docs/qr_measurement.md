# měření čitelnosti qr (fáze 2)

ukázkový obsah: 144 znaků, verze qr 10, 57x57 modulů, korekce H, režim: alphanumeric.
obsah je náhodný (není to reálný token). dekódery: zxing-cpp ? a opencv 5.0.0.
**dekodér aplikace (dart zxing2) tu nebyl k dispozici, výsledky jsou zástupné.**

px/modul: 8, 10, 12, 14, 16, 20, 24, 28, 32. rozmazání: žádné a gauss sigma = 0,15 × px/modul.
buňka = kolik z 18 pokusů (9 velikostí × 2 rozmazání) dekodér přečetl správně (shodný text).

| varianta | karta | motiv | zxing-cpp | opencv | nejmenší px/modul čitelný oběma bez rozmazání i s ním |
|---|---|---|---|---|---|
| 1 kulaté tečky, zaoblené rohy | light | brand | 18/18 | 2/18 | žádná |
| 1 kulaté tečky, zaoblené rohy | light | granat | 18/18 | 2/18 | žádná |
| 1 kulaté tečky, zaoblené rohy | light | ocel | 18/18 | 2/18 | žádná |
| 1 kulaté tečky, zaoblené rohy | light | jantar | 18/18 | 2/18 | žádná |
| 1 kulaté tečky, zaoblené rohy | dark | brand | 18/18 | 0/18 | žádná |
| 1 kulaté tečky, zaoblené rohy | dark | granat | 18/18 | 0/18 | žádná |
| 1 kulaté tečky, zaoblené rohy | dark | ocel | 18/18 | 0/18 | žádná |
| 1 kulaté tečky, zaoblené rohy | dark | jantar | 18/18 | 0/18 | žádná |
| 2 kulaté tečky, polozaoblené rohy | light | brand | 18/18 | 18/18 | 8 |
| 2 kulaté tečky, polozaoblené rohy | light | granat | 18/18 | 18/18 | 8 |
| 2 kulaté tečky, polozaoblené rohy | light | ocel | 18/18 | 18/18 | 8 |
| 2 kulaté tečky, polozaoblené rohy | light | jantar | 18/18 | 18/18 | 8 |
| 2 kulaté tečky, polozaoblené rohy | dark | brand | 18/18 | 0/18 | žádná |
| 2 kulaté tečky, polozaoblené rohy | dark | granat | 18/18 | 0/18 | žádná |
| 2 kulaté tečky, polozaoblené rohy | dark | ocel | 18/18 | 0/18 | žádná |
| 2 kulaté tečky, polozaoblené rohy | dark | jantar | 18/18 | 0/18 | žádná |
| 3 kulaté tečky, čtvercové rohy | light | brand | 18/18 | 18/18 | 8 |
| 3 kulaté tečky, čtvercové rohy | light | granat | 18/18 | 18/18 | 8 |
| 3 kulaté tečky, čtvercové rohy | light | ocel | 18/18 | 18/18 | 8 |
| 3 kulaté tečky, čtvercové rohy | light | jantar | 18/18 | 18/18 | 8 |
| 3 kulaté tečky, čtvercové rohy | dark | brand | 18/18 | 0/18 | žádná |
| 3 kulaté tečky, čtvercové rohy | dark | granat | 18/18 | 0/18 | žádná |
| 3 kulaté tečky, čtvercové rohy | dark | ocel | 18/18 | 0/18 | žádná |
| 3 kulaté tečky, čtvercové rohy | dark | jantar | 18/18 | 0/18 | žádná |
| 4 zaoblené čtverečky bez mezer, čtvercové rohy | light | brand | 18/18 | 18/18 | 8 |
| 4 zaoblené čtverečky bez mezer, čtvercové rohy | light | granat | 18/18 | 18/18 | 8 |
| 4 zaoblené čtverečky bez mezer, čtvercové rohy | light | ocel | 18/18 | 18/18 | 8 |
| 4 zaoblené čtverečky bez mezer, čtvercové rohy | light | jantar | 18/18 | 18/18 | 8 |
| 4 zaoblené čtverečky bez mezer, čtvercové rohy | dark | brand | 18/18 | 0/18 | žádná |
| 4 zaoblené čtverečky bez mezer, čtvercové rohy | dark | granat | 18/18 | 0/18 | žádná |
| 4 zaoblené čtverečky bez mezer, čtvercové rohy | dark | ocel | 18/18 | 0/18 | žádná |
| 4 zaoblené čtverečky bez mezer, čtvercové rohy | dark | jantar | 18/18 | 0/18 | žádná |

## kontrast loga na světlém jádru

| motiv | světlá karta: logo v akcentu | tmavá karta: ztmavený akcent (hex) | kontrast |
|---|---|---|---|
| brand | 1,96:1 | #1B9C4A | 3,06:1 |
| granat | 3,87:1 | #CC4A4F | 3,87:1 |
| ocel | 3,16:1 | #5C86C9 | 3,16:1 |
| jantar | 2,18:1 | #BC7A31 | 3,02:1 |

poznámka: na světlé kartě má logo v akcentu na světlém jádru nízký kontrast (brand, jantar pod 3:1), zadání tam požadavek neklade, ale doporučuji použít i tam ztmavenou verzi akcentu. rozhodne autor.
