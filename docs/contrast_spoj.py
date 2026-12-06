#!/usr/bin/env python3
"""Contrast of the real color combinations of PROXYglass "Spoj" (built-in theme "brand", dark and light), with the translucency composited.
Model: sRGB alpha compositing (as the canvas does), Oklab for the mixes that the app does with Compose lerp(), the relative luminance formula of
the theme validator (CustomThemes.kt). What lies under a translucent surface is taken as: the plain background, the accent gradient at the
largest user intensity (0.15) over its whole run, and the logo outline (accent 5 %). NOT modeled: content under a panel, window blur of the
system, user colors. Run: python3 docs/contrast_spoj.py"""
import math

def h(c): return ((c >> 16) & 255, (c >> 8) & 255, c & 255)
def pack(t): return (round(max(0, min(255, t[0]))) << 16) | (round(max(0, min(255, t[1]))) << 8) | round(max(0, min(255, t[2])))
def over(fg, a, bg): f, b = h(fg), h(bg); return pack(tuple(b[i] + (f[i] - b[i]) * a for i in range(3)))
def lin(v): x = v / 255; return x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4
def unlin(x): x = max(0, min(1, x)); return 255 * (x * 12.92 if x <= .0031308 else 1.055 * x ** (1 / 2.4) - .055)
def lab(c):
    r, g, b = (lin(v) for v in h(c))
    l = (.4122214708 * r + .5363325363 * g + .0514459929 * b) ** (1 / 3); m = (.2119034982 * r + .6806995451 * g + .1073969566 * b) ** (1 / 3); s = (.0883024619 * r + .2817188376 * g + .6299787005 * b) ** (1 / 3)
    return (.2104542553 * l + .793617785 * m - .0040720468 * s, 1.9779984951 * l - 2.428592205 * m + .4505937099 * s, .0259040371 * l + .7827717662 * m - .808675766 * s)
def okmix(a, b, t):
    p, q = lab(a), lab(b); L, A, B = (p[i] + (q[i] - p[i]) * t for i in range(3))
    l = (L + .3963377774 * A + .2158037573 * B) ** 3; m = (L - .1055613458 * A - .0638541728 * B) ** 3; s = (L - .0894841775 * A - 1.291485548 * B) ** 3
    return pack((unlin(4.0767416621 * l - 3.3077115913 * m + .2309699292 * s), unlin(-1.2684380046 * l + 2.6097574011 * m - .3413193965 * s), unlin(-.0041960863 * l - .7034186147 * m + 1.707614701 * s)))
def lum(c):
    f = lambda v: (v / 255) / 12.92 if v / 255 <= .03928 else ((v / 255 + .055) / 1.055) ** 2.4
    r, g, b = h(c); return .2126 * f(r) + .7152 * f(g) + .0722 * f(b)
def cr(a, b): x, y = lum(a), lum(b); return (max(x, y) + .05) / (min(x, y) + .05)
def grad(bg, accent, f):
    st = [okmix(bg, accent, f), bg, okmix(bg, accent, f * .8)]
    return [over(st[s + 1], i / 10, st[s]) if False else pack(tuple(h(st[s])[k] + (h(st[s + 1])[k] - h(st[s])[k]) * i / 10 for k in range(3))) for s in (0, 1) for i in range(11)]

THEMES = {
 "dark": dict(bg=0x111827, card=0x1F2937, hi=0x293548, on=0xF9FAFB, sec=0xB6BDC9, primary=0x22C55E, onp=0x111827, outline=0x7586A0, dark=True),
 "light": dict(bg=0xF3F5F8, card=0xFFFFFF, hi=0xE5E9EF, on=0x111827, sec=0x4B5563, primary=0x15803D, onp=0xFFFFFF, outline=0x6B7280, dark=False),
}
GLASS = dict(opacity=.86, tint=.10, highlight=.6)   # the numbers of the built-in theme

for name, t in THEMES.items():
    d = t["dark"]; white, black = 0xFFFFFF, 0
    acc_light = okmix(t["primary"], white, .18) if d else okmix(t["primary"], black, .15)
    acc_press = okmix(t["primary"], black, .17 if d else .20)
    beneath = [("bg", t["bg"])] + [("gradient", x) for x in grad(t["bg"], t["primary"], .15)] + [("logo line", over(t["primary"], .05, t["bg"]))]
    sheen = (.07 if d else .30) * GLASS["highlight"]; shade = .10 if d else .05
    rows = []
    def add(label, fg, bgs, need): rows.append((label, min(cr(fg, b) for b in bgs), need, min(bgs, key=lambda b: cr(fg, b))))
    def card_fill(under, alpha=GLASS["opacity"], tint=GLASS["tint"] * .5): return over(okmix(t["card"], t["primary"], tint), alpha, under)
    cards = []
    for _, u in beneath:
        c0 = card_fill(u); cards += [c0, over(white, sheen, c0), over(black, shade, c0)]
        cards.append(card_fill(u, .80, GLASS["tint"] * .3))                       # stand-in glass
        cards.append(over(t["card"], .34, c0))                                    # glass inside glass
    cards.append(t["card"])                                                       # no effects: the solid card
    floating = [over(okmix(t["card"], t["primary"], GLASS["tint"] * .5), min(.97, GLASS["opacity"] + .14), u) for _, u in beneath]
    add("card: primary text", t["on"], cards, 4.5); add("card: secondary text", t["sec"], cards, 4.5)
    add("card: link / accent text (light accent)", acc_light, cards, 4.5)
    add("floating level (dialog, sheet): primary text", t["on"], floating, 4.5); add("floating level: secondary text", t["sec"], floating, 4.5)
    add("screen background: primary text", t["on"], [b for _, b in beneath], 4.5); add("screen background: secondary text", t["sec"], [b for _, b in beneath], 4.5)
    # buttons
    add("primary button: text on accent", t["onp"], [t["primary"]], 4.5); add("primary button pressed: text on pressed accent", t["onp"], [acc_press], 4.5)
    add("primary button: accent vs the card around it (3:1)", t["primary"], cards, 3.0)
    dis = [over(t["sec"], .16, c) for c in cards]
    add("disabled button: text on its fill (informational, a disabled control is exempt)", t["sec"], dis, 3.0)
    sec_fill = [over(t["on"], .06, c) for c in cards]; sec_press = [over(t["on"], .12, c) for c in cards]
    add("secondary button: text", t["on"], sec_fill + sec_press, 4.5); add("secondary button: border (outline) vs card", t["outline"], cards, 3.0)
    add("secondary button: border (outline) vs screen background", t["outline"], [b for _, b in beneath], 3.0)
    # filters
    f_off = [over(t["on"], .05, c) for c in cards]; f_on = [over(t["primary"], .16, t["card"])]
    add("filter unselected: text", t["sec"], f_off, 4.5); add("filter selected: text", t["on"], f_on, 4.5)
    add("filter selected: accent border vs card (3:1)", t["primary"], cards, 3.0); add("filter selected: bridge vs chip fill (3:1)", t["primary"], f_on, 3.0)
    add("filter unselected vs selected: the edge (accent) vs the unselected edge is told by the bridge and weight as well", t["primary"], [over(t["on"], .16, c) for c in cards], 1.0)
    # navigation (opaque, the background color)
    nav = [t["bg"]]
    add("navigation: inactive icon and label", t["sec"], nav, 4.5); add("navigation: active label", t["on"], nav, 4.5)
    add("navigation: active icon (accent, 3:1)", t["primary"], nav, 3.0); add("navigation: active bridge (accent, 3:1)", t["primary"], nav, 3.0)
    # switch
    track_off = okmix(t["hi"], t["on"], .06) if d else t["hi"]
    add("switch off: knob vs track (3:1)", t["sec"], [track_off], 3.0); add("switch off: edge (outline) vs card (3:1)", t["outline"], cards, 3.0)
    add("switch on: knob vs accent track (3:1)", t["onp"], [t["primary"]], 3.0); add("switch on: accent track vs card (3:1)", t["primary"], cards, 3.0)
    # field
    field = [over(t["bg"], .6, c) for c in cards]
    add("text field: text", t["on"], field, 4.5); add("text field: border (outline) vs its surroundings (3:1)", t["outline"], cards, 3.0)
    add("keyboard focus ring (light accent) vs card (3:1)", acc_light, cards, 3.0)
    print(f"\n=== brand {name}: accent {t['primary']:06X}, light accent {acc_light:06X}, pressed accent {acc_press:06X}")
    bad = 0
    for label, r, need, w in rows:
        ok = r >= need; bad += (not ok)
        print(f"{'ok  ' if ok else 'FAIL'} {r:5.2f}:1 (need {need:g})  {label}")
    print("failures:", bad)
