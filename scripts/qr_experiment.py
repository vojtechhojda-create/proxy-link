#!/usr/bin/env python3
"""
Měření čitelnosti vzhledu qr (fáze 2). Geometrie odpovídá lib/qr/proxy_qr_painter.dart.

Závislosti: pip install segno zxing-cpp cairosvg pillow numpy opencv-python-headless
Použití:    python scripts/qr_experiment.py   (zapíše docs/qr_measurement.md a ukázky do build/qr_samples/)

POZOR: dekódery jsou zxing-cpp (c++ port zxing) a opencv. Aplikace používá dart port zxing2,
který tu není k dispozici. Výsledky jsou tedy zástupné a musí se zopakovat testem
test/qr_roundtrip_test.dart s dekodérem aplikace.
"""
import io, os, pathlib, secrets, base64, hashlib, time
import numpy as np, segno, zxingcpp, cairosvg, cv2
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
BG_APP = "#111A2E"
LIGHT_CARD = {"dots": "#111A2E", "card": "#E8EEF9", "core": "#E8EEF9"}
DARK_CARD = {"dots": "#E8EEF9", "card": "#16223A", "core": "#E8EEF9"}
ACCENT = {"brand": "#22C55E", "granat": "#CC4A4F", "ocel": "#5C86C9", "jantar": "#E0913A"}

VARIANTS = {  # pořadí = záložní řetěz ze zadání
    "1 kulaté tečky, zaoblené rohy": dict(dot="circle", R=(1.75, 0.75, 0.75)),
    "2 kulaté tečky, polozaoblené rohy": dict(dot="circle", R=(0.9, 0.35, 0.35)),
    "3 kulaté tečky, čtvercové rohy": dict(dot="circle", R=(0.0, 0.0, 0.0)),
    "4 zaoblené čtverečky bez mezer, čtvercové rohy": dict(dot="squircle", R=(0.0, 0.0, 0.0)),
}


def lum(h):
    h = h.lstrip("#"); c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def contrast(a, b):
    x, y = sorted([lum(a), lum(b)], reverse=True)
    return (x + 0.05) / (y + 0.05)


def darken_until(accent, bg, need=3.0):
    """Ztmavená verze akcentu s kontrastem >= need na bg (míchání s černou)."""
    r, g, b = [int(accent[i:i + 2], 16) for i in (1, 3, 5)]
    for k in range(0, 101):
        f = 1 - k / 100
        c = "#%02X%02X%02X" % (round(r * f), round(g * f), round(b * f))
        if contrast(c, bg) >= need:
            return c
    return "#000000"


def sample_payload():
    """Ukázkový obsah ve tvaru formátu v1 (náhodný, NENÍ to reálný token)."""
    tok = base64.b32encode(secrets.token_bytes(16)).decode().rstrip("=")
    fp = base64.b32encode(hashlib.sha256(secrets.token_bytes(32)).digest()).decode().rstrip("=")
    t0 = int(time.time())
    return f"CONNECTION1:{tok}:{t0}-{t0 + 120}:{secrets.token_hex(4).upper()}:{fp}:192.168.100.200:47631"


def rrect(x, y, w, h, r):
    r = min(r, w / 2, h / 2)
    if r <= 0:
        return f"M{x} {y}h{w}v{h}h{-w}Z"
    return (f"M{x + r} {y}h{w - 2 * r}a{r} {r} 0 0 1 {r} {r}v{h - 2 * r}a{r} {r} 0 0 1 {-r} {r}"
            f"h{-(w - 2 * r)}a{r} {r} 0 0 1 {-r} {-r}v{-(h - 2 * r)}a{r} {r} 0 0 1 {r} {-r}Z")


LOGO = ('<g fill="none" stroke="{c}" stroke-width="5.5" stroke-linecap="round" stroke-linejoin="round">'
        '<path d="M45 39.75H38A10.25 10.25 0 0 0 38 60.25H45"/>'
        '<path d="M55 39.75H62A10.25 10.25 0 0 1 62 60.25H55"/>'
        '<path d="M42.25 50H57.75"/></g>')


def build_svg(matrix, accent, variant, theme):
    n = len(matrix); Q = 4; M = 2          # quiet zone karty, okraj kolem karty
    total = n + 2 * Q + 2 * M
    col = LIGHT_CARD if theme == "light" else DARK_CARD
    logo_c = accent if theme == "light" else darken_until(accent, col["core"])
    R1, R2, R3 = variant["R"]
    o = Q + M
    finders = [(0, 0), (n - 7, 0), (0, n - 7)]
    logo_pos = (n - 7, n - 7)

    def in_sq(x, y, pos):
        return pos[0] <= x < pos[0] + 7 and pos[1] <= y < pos[1] + 7

    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {total} {total}">',
             f'<rect width="{total}" height="{total}" fill="{BG_APP}"/>',
             f'<rect x="{M}" y="{M}" width="{total - 2 * M}" height="{total - 2 * M}" rx="2" fill="{col["card"]}"/>']
    dots = []
    for y in range(n):
        for x in range(n):
            if not matrix[y][x]:
                continue
            if any(in_sq(x, y, p) for p in finders + [logo_pos]):
                continue
            if variant["dot"] == "circle":
                dots.append(f'<circle cx="{o + x + .5}" cy="{o + y + .5}" r=".5"/>')
            else:
                dots.append(f'<rect x="{o + x}" y="{o + y}" width="1" height="1" rx=".3"/>')
    parts.append(f'<g fill="{col["dots"]}">' + "".join(dots) + "</g>")

    def finder(px, py, with_logo):
        X, Y = o + px, o + py
        ring = rrect(X, Y, 7, 7, R1) + rrect(X + 1, Y + 1, 5, 5, R2)
        s = f'<path d="{ring}" fill="{col["dots"]}" fill-rule="evenodd"/>'
        core = rrect(X + 2, Y + 2, 3, 3, R3)
        if with_logo:
            s += f'<path d="{core}" fill="{col["core"]}"/>'
            k = 2.7 / 50
            s += (f'<g transform="translate({X + 3.5} {Y + 3.5}) scale({k}) translate(-50 -50)">'
                  + LOGO.format(c=logo_c) + "</g>")
        else:
            s += f'<path d="{core}" fill="{col["dots"]}"/>'
        return s

    for p in finders:
        parts.append(finder(*p, False))
    parts.append(finder(*logo_pos, True))
    parts.append("</svg>")
    return "\n".join(parts), total, logo_c, col


def raster(svg, total, ppm):
    png = cairosvg.svg2png(bytestring=svg.encode(), output_width=int(total * ppm))
    return np.array(Image.open(io.BytesIO(png)).convert("L"))


def dec_zxing(img):
    r = zxingcpp.read_barcodes(img, formats=zxingcpp.BarcodeFormat.QRCode, try_rotate=False)
    return r[0].text if r else None


def dec_cv(img):
    try:
        t, _, _ = cv2.QRCodeDetector().detectAndDecode(img)
        return t or None
    except cv2.error:
        return None


def main():
    payload = sample_payload()
    qr = segno.make(payload, error="h", boost_error=False)
    matrix = [list(map(bool, row)) for row in qr.matrix]
    n = len(matrix)
    sizes = [8, 10, 12, 14, 16, 20, 24, 28, 32]
    out_dir = ROOT / "build" / "qr_samples"; out_dir.mkdir(parents=True, exist_ok=True)
    lines = [f"# měření čitelnosti qr (fáze 2)", "",
             f"ukázkový obsah: {len(payload)} znaků, verze qr {qr.version}, {n}x{n} modulů, korekce H, režim: {qr.mode}.",
             "obsah je náhodný (není to reálný token). dekódery: zxing-cpp {} a opencv {}.".format(
                 getattr(zxingcpp, "__version__", "?"), cv2.__version__),
             "**dekodér aplikace (dart zxing2) tu nebyl k dispozici, výsledky jsou zástupné.**", "",
             "px/modul: " + ", ".join(map(str, sizes)) + ". rozmazání: žádné a gauss sigma = 0,15 × px/modul.",
             "buňka = kolik z 18 pokusů (9 velikostí × 2 rozmazání) dekodér přečetl správně (shodný text).", "",
             "| varianta | karta | motiv | zxing-cpp | opencv | nejmenší px/modul čitelný oběma bez rozmazání i s ním |",
             "|---|---|---|---|---|---|"]
    summary = {}
    for vname, v in VARIANTS.items():
        for theme in ("light", "dark"):
            for acc, hexc in ACCENT.items():
                svg, total, logo_c, col = build_svg(matrix, hexc, v, theme)
                if acc == "brand":
                    (out_dir / f"qr_{vname[0]}_{theme}.svg").write_text(svg, encoding="utf-8")
                zx = cv = 0; both_ok = []
                for ppm in sizes:
                    base = raster(svg, total, ppm)
                    ok_both = True
                    for blur in (0.0, 0.15):
                        img = base if blur == 0 else cv2.GaussianBlur(base, (0, 0), blur * ppm)
                        a = dec_zxing(img) == payload
                        b = dec_cv(img) == payload
                        zx += a; cv += b; ok_both &= (a and b)
                    both_ok.append((ppm, ok_both))
                # nejmenší velikost, od které vše výše čte
                min_ok = None
                for i, (ppm, ok) in enumerate(both_ok):
                    if all(o for _, o in both_ok[i:]):
                        min_ok = ppm; break
                lines.append(f"| {vname} | {theme} | {acc} | {zx}/18 | {cv}/18 | {min_ok if min_ok else 'žádná'} |")
                summary[(vname, theme, acc)] = (zx, cv)
    lines += ["", "## kontrast loga na světlém jádru", "",
              "| motiv | světlá karta: logo v akcentu | tmavá karta: ztmavený akcent (hex) | kontrast |", "|---|---|---|---|"]
    for acc, hexc in ACCENT.items():
        dk = darken_until(hexc, "#E8EEF9")
        lines.append(f"| {acc} | {contrast(hexc, '#E8EEF9'):.2f}:1 | {dk} | {contrast(dk, '#E8EEF9'):.2f}:1 |".replace(".", ","))
    lines += ["", "poznámka: na světlé kartě má logo v akcentu na světlém jádru nízký kontrast (brand, jantar pod 3:1), zadání "
              "tam požadavek neklade, ale doporučuji použít i tam ztmavenou verzi akcentu. rozhodne autor.", ""]
    (ROOT / "docs").mkdir(exist_ok=True)
    (ROOT / "docs" / "qr_measurement.md").write_text("\n".join(lines), encoding="utf-8")
    print("\n".join(lines))


if __name__ == "__main__":
    main()
