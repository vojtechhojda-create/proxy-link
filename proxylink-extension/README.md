# ProxyLink Browser Extension (Chrome & Zen Browser)

Rozšíření pro prohlížeče **Google Chrome** a **Zen Browser** (založený na Firefoxu), které umožňuje jedním kliknutím odesílat aktuální otevřenou záložku, libovolný odkaz či označený text z počítače přímo do připojeného mobilního telefonu.

Komunikuje výhradně s běžící desktopovou aplikací ProxyLink PC na lokální adrese `http://127.0.0.1:8766`.

---

## Instalace

### 1. Google Chrome (nebo Chromium / Brave / Edge)
1. Otevřete v prohlížeči adresu `chrome://extensions`.
2. V pravém horním rohu zapněte přepínač **Režim pro vývojáře** (Developer mode).
3. Vlevo nahoře klikněte na tlačítko **Načíst rozbalené** (Load unpacked).
4. Vyberte tuto složku: `C:\proxylink\proxylink-extension`.
5. Ikona ProxyLink se zobrazí v liště rozšíření.

### 2. Zen Browser (nebo Firefox)
1. Otevřete v Zen Browseru adresu `about:debugging#/runtime/this-firefox`.
2. Klikněte na tlačítko **Načíst dočasný doplněk...** (Load Temporary Add-on...).
3. Vyberte soubor `manifest.json` ve složce `C:\proxylink\proxylink-extension`.
4. Rozšíření je okamžitě aktivní.

---

## Použití

- **Kliknutí na ikonu ProxyLink v liště:** Otevře popup se stavem připojených telefonů a tlačítkem *Odeslat do mobilu*.
- **Klávesová zkratka:** Stiskněte <kbd>Alt</kbd> + <kbd>Shift</kbd> + <kbd>P</kbd> pro okamžité odeslání aktuální stránky bez otevírání popupu.
- **Pravé tlačítko myši (kontextové menu):**
  - Kliknutí kamkoliv na stránku: *Odeslat stránku do mobilu (ProxyLink)*
  - Kliknutí na odkaz: *Odeslat odkaz do mobilu (ProxyLink)*
  - Kliknutí na označený text: *Odeslat označený text (ProxyLink)*
