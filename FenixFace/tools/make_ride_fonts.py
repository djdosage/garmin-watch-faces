#!/usr/bin/env python3
"""Fonts and icons for the Ride data field (Edge 850, 420 x 600).

Text fonts are Barlow Semi Condensed, rendered like the faces' fonts
(tools/make_fonts.py). Icons come from Material Symbols (tools/make_icon_font.py),
plus a cadence crank drawn in the same style (Garmin's own cadence symbol).

    python3 tools/make_ride_fonts.py

Writes ride/resources/fonts/ and ride/resources/drawables/launcher_icon.png.
"""
import math
import os
import re
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_fonts as mf          # noqa: E402
import make_icon_font as mif     # noqa: E402

ROOT = os.path.join(HERE, "..")
BARLOW = os.path.join(HERE, "fonts", "barlow")
OUT = os.path.join(ROOT, "ride", "resources", "fonts")

DIGITS = "0123456789"
NUM = DIGITS + ".,:-"
TEXT = mf.TEXT

# (font id, file, weight, px, characters): px on the Edge 850's 420 x 600 screen
FONTS = [
    ("Big", "big", 700, 84, NUM),            # live numbers, full screen
    ("Mid", "mid", 700, 60, NUM),            # live numbers over the map; ride totals
    ("Top", "top", 700, 38, NUM + "%"),      # clock, riding time, distance to go, arrival
    ("Nav", "nav", 700, 30, TEXT),           # the same, smaller, over the map
    ("Unit", "unit", 700, 26, TEXT),         # units, the bars' labels, small facts
    ("Small", "small", 700, 20, TEXT),       # the same over the map; graph labels
    ("Tiny", "tiny", 700, 17, TEXT),         # the bars' labels in a strip
    ("Live", "live", 700, 98, NUM),          # half screen: power, heart rate, cadence
    ("Speed", "speed", 700, 92, NUM),        # half screen: speed
    ("Fact", "fact", 700, 47, NUM),          # half screen: distance, climb, clock, riding time
]

# The half-screen numbers are set tighter than the typeface, so the widest usual
# values (34.4 mph, 444 W, 5:44:44) fit their cells without changing size:
# px taken off each advance, as a fraction of the font's px
TIGHT = {"live": (0.02, 0.07), "speed": (0.02, 0.07), "fact": (0.02, 0.06)}   # digits, .,:


def tighten(name, px):
    digit, point = TIGHT[name]
    path = os.path.join(OUT, name + ".fnt")
    with open(path, encoding="utf-8") as f:
        lines = f.read().split("\n")
    for i, line in enumerate(lines):
        m = re.match(r"char id=(\d+)\b", line)
        if m:
            cut = round(px * (digit if chr(int(m[1])) in DIGITS else point))
            lines[i] = re.sub(r"xadvance=(-?\d+)", lambda a: f"xadvance={int(a[1]) - cut}", line)
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))


def crank(px):
    """Garmin's cadence symbol: a chainring with its crank arm and pedal (drawn 8x)."""
    S = px * mif.SS
    img = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(img)
    cx, cy, R, t = S * 0.40, S * 0.36, S * 0.30, S * 0.09
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=255)
    d.ellipse([cx - R + t, cy - R + t, cx + R - t, cy + R - t], fill=0)
    r = S * 0.085
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    ex, ey, w = S * 0.62, S * 0.80, S * 0.11
    d.line([(cx, cy), (ex, ey)], fill=255, width=int(w))
    d.ellipse([ex - w / 2, ey - w / 2, ex + w / 2, ey + w / 2], fill=255)
    d.rounded_rectangle([ex - S * 0.06, ey - S * 0.02, ex + S * 0.30, ey + S * 0.10], radius=S * 0.06, fill=255)
    for k in range(12):      # chainring teeth
        a = k * math.pi / 6
        x, y, q = cx + (R + S * 0.025) * math.cos(a), cy + (R + S * 0.025) * math.sin(a), S * 0.035
        d.ellipse([x - q, y - q, x + q, y + q], fill=255)
    return img


# Glyph characters, as RideView.mc refers to them
ICONS = [
    ("A", lambda p: mif.symbol("speed", p)),
    ("B", lambda p: mif.symbol("bolt", p)),
    ("C", lambda p: mif.symbol("favorite", p)),
    ("D", crank),
    ("E", lambda p: mif.symbol("arrow_range", p)),
    ("F", lambda p: mif.symbol("elevation", p)),
    ("G", lambda p: mif.symbol("schedule", p)),
    ("H", lambda p: mif.symbol("timer", p)),
    ("I", lambda p: mif.symbol("flag", p)),
    ("J", mif.battery_outline),
]


def icon_glyphs(px):
    out = [(ord(ch), mif.down(fn(px), px)) for ch, fn in ICONS]
    for n in range(mif.FILLS):          # battery fills: U+0100 + n = n * 5 %
        out.append((0x100 + n, mif.down(mif.battery_fill(px, n), px)))
    return out


def launcher_icon(path, px=56):
    m = mif.down(mif.symbol("pedal_bike", px), px)
    img = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    img.paste(Image.new("RGBA", (px, px), (64, 200, 224, 255)), (0, 0), m)
    img.save(path)


def main():
    os.makedirs(OUT, exist_ok=True)
    entries, report = [], []
    for font_id, name, weight, px, chars in FONTS:
        cap = mf.build(OUT, name, mf.load_font(BARLOW, weight, px), px, chars)
        if name in TIGHT:
            tighten(name, px)
        entries.append(f'    <font id="{font_id}" filename="{name}.fnt" antialias="true"/>')
        report.append(f"{name} {px}px/{cap}")
    for font_id, name, px in (("Icons", "icons", 32), ("IconsS", "icons_s", 26)):
        mif.write_font(OUT, name, px, icon_glyphs(px))
        entries.append(f'    <font id="{font_id}" filename="{name}.fnt" antialias="true"/>')
        report.append(f"{name} {px}px")
    with open(os.path.join(OUT, "fonts.xml"), "w", encoding="utf-8") as f:
        f.write("<!-- Generated by tools/make_ride_fonts.py -->\n<fonts>\n" + "\n".join(entries) + "\n</fonts>\n")
    draw_dir = os.path.join(ROOT, "ride", "resources", "drawables")
    os.makedirs(draw_dir, exist_ok=True)
    launcher_icon(os.path.join(draw_dir, "launcher_icon.png"))
    print("ride: " + ", ".join(report))


if __name__ == "__main__":
    main()
