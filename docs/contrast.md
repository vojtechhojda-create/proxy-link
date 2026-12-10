# Kontrast témat 3.0.0

Hodnoty jsou ze zadání "redesign UI 3.0.0" (SpojBuiltIn v `ui/theme/Spoj.kt`, schémata v `ui/theme/Palette.kt`). Kontrast je poměr jasů podle WCAG 2.1, spočítaný skriptem, ne měřený na zařízení. Cíle: text aspoň 4,5:1, prvky rozhraní aspoň 3:1.

| téma | text na pozadí | text na kartě | text 2 na kartě | popisek na primární | primární na pozadí | čekání na kartě | připojeno na kartě | chyba na kartě | silná hrana na kartě | zakázaný text na výplni |
|---|---|---|---|---|---|---|---|---|---|---|
| Brand tmavé | 16.98 | 14.05 | 5.78 | 6.54 | 7.79 | 8.79 | 8.42 | 5.31 | 1.94 | 1.94 |
| Brand světlé | 16.98 | 16.12 | 6.87 | 7.79 | 2.18 | 4.56 | 4.56 | 5.88 | 2.31 | 2.05 |
| Černobílé tmavé | 20.12 | 17.18 | 7.11 | 18.97 | 20.12 | 7.11 | 17.18 | 6.48 | 2.29 | 2.29 |

## Co z toho plyne
- Text, druhotný text a popisek na primární ploše vyhovují 4,5:1 ve všech třech tématech.
- Silná hrana ze zadání je pod 3:1 (Brand tmavé 1,94, Brand světlé 2,31, Černobílé tmavé viz tabulka). Je převzata přesně podle zadání jako volba autora, ne jako vyhovující hodnota. Hrana ovládacích prvků se tím hůř rozeznává; změna by byla rozhodnutím autora.
- Zakázaný text je záměrně tlumený (zakázaný prvek se z požadavků na kontrast vyjímá), proto je pod 3:1.
- Ve světlém Brandu je primární výplň #22C55E (jak chce zadání), ale pro zelené ikony a text se používá tmavší #139A43 (ikony) a #15803D (text akcentu), protože #22C55E na kartě #F3F4F6 nemá ani 3:1.
- Černobílé světlé zatím neexistuje: při světlém systémovém režimu se použijí výchozí světlé barvy Materialu bez zelené (TODO v `Palette.kt`). Jejich kontrast tu není počítán; odvozené tokeny hlídá `ThemeContrastTest` (text 4,5:1).

## Co tu není ověřeno
- Odvozené tokeny světlého Černobílého (deriveSpojColors) se počítají v aplikaci, jejich výsledné hodnoty nejsou spočítány mimo kód.
- Test `ThemeContrastTest` je napsaný, jeho spuštění autor zatím nehlásil.
- Vzhled na zařízení nebyl viděn.

## Texty v tmavém režimu (celek 9, část A)

Cíl: každý informativní text aspoň 4,5:1. Výsledky počítá skript, ne zařízení. Příčina dřívějších neviditelných textů byla v kódu, ne v hodnotách: text bez vlastní barvy byl černý (opraveno v ProxylinkTheme, LocalContentColor). V kódu nezůstal žádný text s barvou okraje nebo průhledností; pevné barvy mají jen starší tmavé panely (ProxyBottomPanel, vlastní tmavé pozadí).

| téma | co | text | pozadí | poměr | vyhovuje |
|---|---|---|---|---|---|
| Brand tmavé | nadpis a text (váha 500) | #F9FAFB | pozadí #111827 | 16.98 | ano |
| Brand tmavé | popisek, vysvětlivka | #9CA3AF | pozadí #111827 | 6.99 | ano |
| Brand tmavé | text akcentu (aktivní položka) | #4ADE80 | pozadí #111827 | 10.18 | ano |
| Brand tmavé | čekání (jantarová) | #FBBF24 | pozadí #111827 | 10.63 | ano |
| Brand tmavé | chyba | #F87171 | pozadí #111827 | 6.41 | ano |
| Brand tmavé | nadpis a text (váha 500) | #F9FAFB | karta #1F2937 | 14.05 | ano |
| Brand tmavé | popisek, vysvětlivka | #9CA3AF | karta #1F2937 | 5.78 | ano |
| Brand tmavé | text akcentu (aktivní položka) | #4ADE80 | karta #1F2937 | 8.42 | ano |
| Brand tmavé | čekání (jantarová) | #FBBF24 | karta #1F2937 | 8.79 | ano |
| Brand tmavé | chyba | #F87171 | karta #1F2937 | 5.31 | ano |
| Brand tmavé | zakázaný text | #6B7280 | karta #1F2937 | 3.04 | ne (zakázaný prvek, vyjmuto) |
| Brand tmavé | zakázaný text | #6B7280 | pozadí #111827 | 3.67 | ne (zakázaný prvek, vyjmuto) |
| Brand tmavé | popisek na primárním tlačítku | #052E16 | primární #22C55E | 6.54 | ano |
| Brand tmavé | starý panel: text | #F2F5FA | panel #151D2E | 15.41 | ano |
| Brand tmavé | starý panel: popisek | #B7C2D6 | panel #151D2E | 9.38 | ano |
| Černobílé tmavé | nadpis a text | #FAFAFA | pozadí #000000 | 20.12 | ano |
| Černobílé tmavé | popisek, vysvětlivka | #A3A3A3 | pozadí #000000 | 8.33 | ano |
| Černobílé tmavé | chyba | #F87171 | pozadí #000000 | 7.59 | ano |
| Černobílé tmavé | nadpis a text | #FAFAFA | karta #171717 | 17.18 | ano |
| Černobílé tmavé | popisek, vysvětlivka | #A3A3A3 | karta #171717 | 7.11 | ano |
| Černobílé tmavé | chyba | #F87171 | karta #171717 | 6.48 | ano |
| Černobílé tmavé | zakázaný text | #6B7280 | karta #171717 | 3.71 | ne (zakázaný prvek, vyjmuto) |
| Černobílé tmavé | popisek na primárním tlačítku | #0A0A0A | primární #FAFAFA | 18.97 | ano |

Váhy písma jsou jen 400 a 500 (styly v Type.kt, tlačítka a posuvníky). Zakázaný text je #6B7280 jen u zakázaných prvků a nenese informaci, kterou uživatel potřebuje.

## Akcent Černobílého tématu (celek 9, část C)

Barvy z nabídky akcentu proti pozadím obou režimů. "ano" = aspoň 4,5:1 (text), "graf. ano" = aspoň 3:1 (tečka, ikona, lišta), "ne" = pod 3:1. Červená v nabídce není. Světlé Černobílé zatím neexistuje (výchozí světlé barvy Materialu), čísla pro světlý režim jsou proto jen orientační.

| barva | tmavé pozadí | tmavá karta | světlé pozadí (výchozí Material) | světlá karta (výchozí Material) |
|---|---|---|---|---|
| zelená #22C55E | 9.22 (ano) | 7.87 (ano) | 2.22 (ne) | 1.98 (ne) |
| oranžová #F59E0B | 9.78 (ano) | 8.35 (ano) | 2.09 (ne) | 1.87 (ne) |
| modrá #3B82F6 | 5.71 (ano) | 4.87 (ano) | 3.59 (graf. ano) | 3.2 (graf. ano) |
| fialová #A855F7 | 5.31 (ano) | 4.53 (ano) | 3.86 (graf. ano) | 3.44 (graf. ano) |
| šedá (nepřipojeno) #6B7280 | 4.34 (graf. ano) | 3.71 (graf. ano) | 4.72 (ano) | 4.21 (graf. ano) |

Co z toho plyne: v tmavém režimu vyhovují všechny čtyři barvy jako text i jako grafika; šedá #6B7280 jen jako grafika (tečka), ne jako text (4,34 a 3,71). Ve světlém režimu vyhovují jako grafika (tečka, lišta) jen modrá a fialová; zelená a oranžová nemají ani 3:1, takže tečka a lišta by byly špatně vidět, a jako text aktivní položky navigace nevyhovuje ve světlém režimu žádná barva z nabídky. Rozhodnutí, zda pro světlý režim použít tmavší varianty, je na autorovi (zadání jmenuje pevné hodnoty).
