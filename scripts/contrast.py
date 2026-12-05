#!/usr/bin/env python3
"""Spočítá WCAG kontrasty tokenů a zapíše docs/contrast.md. Použití: python scripts/contrast.py"""
import pathlib

BG = {"bg": "#111A2E", "surface": "#16223A", "surface-2": "#1B2A47"}
ACC = {"brand": ("#22C55E", "#22C55E"), "granat": ("#CC4A4F", "#D87579"),
       "ocel": ("#5C86C9", "#6C92CE"), "jantar": ("#E0913A", "#E0913A")}

def lum(h):
    h = h.lstrip("#"); c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]

def ratio(a, b):
    x, y = sorted([lum(a), lum(b)], reverse=True)
    return (x + 0.05) / (y + 0.05)

rows, ok = [], True
def row(name, fg, need):
    global ok
    vals = [ratio(fg, b) for b in BG.values()]
    good = all(v >= need for v in vals); ok &= good
    rows.append(f"| {name} | {fg} | {need} | " + " / ".join(f"{v:.2f}".replace('.', ',') for v in vals) + f" | {'ano' if good else 'NE'} |")

for n, (a, t) in ACC.items():
    row(f"{n} accent", a, 3.0); row(f"{n} accent-text", t, 4.5)
row("text", "#E8EEF9", 4.5); row("text-muted", "#8FA0BF", 4.5)

out = ["# kontrast (wcag 2.x)", "", "pozadí: " + ", ".join(f"{k} {v}" for k, v in BG.items()), "",
       "| token | barva | min | bg / surface / surface-2 | splněno |", "|---|---|---|---|---|", *rows, "",
       f"výsledek: {'všechny kombinace splňují limity' if ok else 'některá kombinace limit nesplňuje'}"]
p = pathlib.Path(__file__).resolve().parent.parent / "docs" / "contrast.md"
p.write_text("\n".join(out) + "\n", encoding="utf-8"); print("\n".join(out))
