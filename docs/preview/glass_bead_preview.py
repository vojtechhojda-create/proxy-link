#!/usr/bin/env python3
"""CPU SIMULATION of the glass bead (the AGSL lens of Glass.kt, same formulas) on the slider track of StepSlider, next to the solid bead.
It is NOT a screenshot of the app and proves nothing about the speed or look on a device: it only shows what the shader math does to the track.
Run: python3 docs/preview/glass_bead_preview.py  (writes glass_bead_preview.png next to it)"""
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import map_coordinates
D = 4            # px per dp
def hexrgb(h): return np.array([(h >> 16) & 255, (h >> 8) & 255, h & 255], float)
BG, CARD, VAR, ON, PRIMARY, OUTLINE = (hexrgb(x) for x in (0x111827, 0x1F2937, 0x293548, 0xF9FAFB, 0x22C55E, 0x7586A0))
W, TH = 300 * D, 32 * D      # the track, 300 x 32 dp
M = 14 * D                   # the card around the track (the glass bead swells beyond the track while held)
H = TH + 2 * M
SS = 3                      # supersampling of the drawing

def track(cx, ticks=True, labels_gap=True):
    im = Image.new("RGB", (W * SS, H * SS), tuple(int(v) for v in CARD)); d = ImageDraw.Draw(im)
    r = TH * SS / 2; y0 = M * SS; y1 = (M + TH) * SS - 1
    d.rounded_rectangle([0, y0, W * SS - 1, y1], radius=r, fill=tuple(int(v) for v in VAR), outline=tuple(int(v) for v in OUTLINE), width=int(1.5 * D * SS))
    d.rounded_rectangle([0, y0, cx * SS + r, y1], radius=r, fill=tuple(int(v) for v in PRIMARY))
    d.rounded_rectangle([0, y0, W * SS - 1, y1], radius=r, outline=tuple(int(v) for v in OUTLINE), width=int(1.5 * D * SS))
    last = 6
    for k in range(last + 1):
        x = (r / SS + (W - TH) * k / last) * SS
        col = (0x11, 0x18, 0x27) if x / SS < cx else (0xB6, 0xBD, 0xC9)
        d.ellipse([x - 2 * D * SS, y0 + r - 2 * D * SS, x + 2 * D * SS, y0 + r + 2 * D * SS], fill=col)
    return np.asarray(im.resize((W, H), Image.LANCZOS), float)

def lens(img, c, R, amount, height, magnify):
    """The AGSL of Glass.kt: magnify toward the center, and near the rim take the picture from further OUT."""
    ys, xs = np.mgrid[0:H, 0:W].astype(float)
    dx, dy = xs - c[0], ys - c[1]
    dist = np.hypot(dx, dy) - R               # circle: signed distance
    depth = -dist
    inside = depth > 0
    u = np.clip(depth / R, 0, 1)
    f = 1 - magnify * u * u
    bx, by = c[0] + dx * f, c[1] + dy * f
    t = np.where(depth >= height, 0.0, 1 - depth / height)
    norm = np.maximum(np.hypot(dx, dy), 1e-6)
    ux, uy = bx + dx / norm * amount * t * t, by + dy / norm * amount * t * t
    ux, uy = np.clip(ux, .5, W - .5), np.clip(uy, .5, H - .5)
    out = img.copy()
    for ch in range(3):
        out[..., ch] = np.where(inside, map_coordinates(img[..., ch], [uy, ux], order=1, mode="nearest"), img[..., ch])
    return out, inside

def bead(cx, glass, held=False):
    img = track(cx)
    R0 = (TH - 8 * D) / 2; R = R0 * (1.45 if held else 1.0) if glass else R0; c = (cx, H / 2)
    ys, xs = np.mgrid[0:H, 0:W].astype(float)
    dist = np.hypot(xs - c[0], ys - c[1])
    out = img.copy()
    if glass:
        lensed, inside = lens(img, c, R, R * 0.32, R * 0.55, 0.30)
        tint = 0.14
        glassy = lensed * (1 - tint) + ON * tint
        m = (dist <= R)[..., None]
        out = np.where(m, glassy, out)
        # the rim of light, brighter at the upper left
        ring = (dist > R - 1.5 * D) & (dist <= R)
        ang = ((xs - c[0]) + (ys - c[1])) / (2 * R)
        a = np.clip(0.5 - ang * 0.5, 0.25, 0.75)[..., None]
        out = np.where(ring[..., None], out * (1 - a) + 255 * a, out)
    else:
        out = np.where((dist <= R)[..., None], ON, out)
    ringbg = (dist > R) & (dist <= R + 2 * D) if glass else (dist > R - 2 * D) & (dist <= R)
    out = np.where(ringbg[..., None], BG * 0.9 + out * 0.1, out)
    if not glass: out = np.where((dist <= R - 2 * D)[..., None], ON, out)
    return np.clip(out, 0, 255).astype(np.uint8)

rows = []
for cx_dp in (16 + 62, 16 + 140):          # two knob positions (dp from the left of the track, center)
    cx = cx_dp * D
    gap = np.full((H, 8 * D, 3), 17, np.uint8)
    rows.append(np.concatenate([bead(cx, False), gap, bead(cx, True, False), gap, bead(cx, True, True)], axis=1))   # solid | glass at rest | glass held
canvas = np.concatenate(rows)
Image.fromarray(canvas).save(__file__.replace("glass_bead_preview.py", "glass_bead_preview.png"))
print("written", canvas.shape)
