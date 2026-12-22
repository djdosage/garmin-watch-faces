#!/usr/bin/env python3
"""Mockup: Ride as one half-screen field (420 x 299) under Garmin's Map field.

Slots are the Edge 850's "2 Fields D" layout: 420 x 299 at y 0 and y 301.
The map is only a drawing; the field uses the real fonts and icons.

    python3 tools/dev/ride_half_mockup.py      -> docs/mockups/ride-half*.png
"""
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(ROOT, "tools"))
import make_fonts as mf          # noqa: E402
import make_icon_font as mif     # noqa: E402
from make_ride_fonts import BARLOW, crank  # noqa: E402

S = 2                            # drawn at 2x so the sheet stays sharp
W, H, HALF = 420, 600, 299
PZ_INK = ["#5A646E", "#007AE6", "#14A03C", "#B98A00", "#EB6E00", "#DC1E1E", "#8C32C8"]
HZ_INK = ["#5A646E", "#007AE6", "#14A03C", "#EB6E00", "#DC1E1E"]
INK, GREY, LINE = "#101214", "#4A535C", "#AEB4BA"
_fonts = {}


def font(px, weight=700):
    k = (round(px * S), weight)
    if k not in _fonts:
        _fonts[k] = mf.load_font(BARLOW, weight, k[0])
    return _fonts[k]


def text(d, x, base, s, px, col, anchor="ls", weight=700):
    d.text((x * S, base * S), s, font=font(px, weight), fill=col, anchor=anchor)


def width(s, px):
    return font(px).getlength(s) / S


def icon(img, name, x, y, px, col):
    fn = crank if name == "crank" else (lambda p: mif.symbol(name, p))
    m = mif.down(fn(px * S), px * S)
    img.paste(Image.new("RGB", m.size, col), (round(x * S), round(y * S)), m)


PAD, SIDE = 9, 46                # every number starts at PAD; icons and units share the right column


def left(d, x, base, s, px, col):
    """Text whose ink (not its side bearing) starts at x; returns its right edge."""
    off = font(px).getbbox(s, anchor="ls")[0] / S
    text(d, x - off, base, s, px, col)
    return x - off + width(s, px)


def big(img, d, box, val, unit, ic, ic_col, ink, grey, zone=None):
    """A live number from the left edge, with icon / zone / unit stacked in the right column."""
    x, y, w, h = box
    px = 108
    while width(val, px) > w - SIDE - PAD - 3:
        px -= 1
    top = y + (h - 75) / 2
    left(d, x + PAD, top + 75, val, px, ink)      # one baseline for number and unit
    cx = x + w - SIDE / 2 - 3
    icon(img, ic, cx - 16, top - 2, 32, ic_col)
    if zone:
        text(d, cx, top + 52, zone, 26, ink, "ms")
    text(d, cx, top + 75, unit, 24, grey, "ms")


def field(v, icons="right"):
    img = Image.new("RGB", (W * S, HALF * S), "#FFFFFF")
    d = ImageDraw.Draw(img)
    R1, R2 = 98, 51                          # 2 x 98 + 2 x 51 + a hairline = 299
    c = W // 2
    pz, hz = v["pz"], v["hz"]
    pc, hc = PZ_INK[pz - 1], HZ_INK[hz - 1]
    big(img, d, (0, 0, c, R1), v["speed"], "mph", "speed", "#008CB4", INK, GREY)
    big(img, d, (c, 0, c, R1), v["power"], "W", "bolt", pc, pc, GREY, f"Z{pz}")
    big(img, d, (0, R1, c, R1), v["hr"], "bpm", "favorite", hc, hc, GREY, f"Z{hz}")
    big(img, d, (c, R1, c, R1), v["cad"], "rpm", "crank", "#7850DC", INK, GREY)
    y = R1 * 2 + 1
    cells = [(0, y, v["dist"], "mi", "arrow_range", "#149664"), (c, y, v["climb"], "ft", "elevation", "#B45A1E"),
             (0, y + R2, v["clock"], "", "schedule", GREY), (c, y + R2, v["time"], "", "timer", "#DC7800")]
    room = c - PAD - SIDE
    px = 54                                  # one size for all four, room for the comma
    while max(width(t, px) + (width(u, 26) + 4 if u else 0) for _, _, t, u, _, _ in cells) > room:
        px -= 1
    for x, yy, t, u, ic, col in cells:
        base = yy + (R2 + px * .714) / 2
        if icons == "right":
            nx, ix = x + PAD, x + c - SIDE / 2 - 3 - 15
        else:
            nx, ix = x + PAD + 37, x + PAD - 2
        end = left(d, nx, base, t, px, INK)
        if u:
            text(d, end + 4, base, u, 26, GREY)
        icon(img, ic, ix, yy + (R2 - 30) / 2, 30, col)
    for yy in (R1, R1 * 2, y + R2):
        d.rectangle([0, yy * S - 1, W * S, yy * S], fill=LINE)
    d.rectangle([c * S - 1, 0, c * S, HALF * S], fill=LINE)
    return img


def fake_map():
    """A stand-in for Garmin's Map field, 420 x 299."""
    q = 4
    img = Image.new("RGB", (W * q, HALF * q), "#F3EFE4")
    d = ImageDraw.Draw(img)
    P = lambda pts: [(x * q, y * q) for x, y in pts]

    def road(pts, w, col, edge=None):
        for ww, cc in ([(w + 3, edge)] if edge else []) + [(w, col)]:
            d.line(P(pts), fill=cc, width=int(ww * q), joint="curve")
            for x, y in P(pts):
                r = ww * q / 2
                d.ellipse([x - r, y - r, x + r, y + r], fill=cc)

    d.polygon(P([(0, 0), (150, 0), (128, 60), (96, 104), (40, 118), (0, 110)]), fill="#CBE3B4")
    d.polygon(P([(300, 180), (420, 150), (420, 299), (280, 299)]), fill="#CBE3B4")
    d.polygon(P([(330, 0), (420, 0), (420, 96), (384, 84), (352, 46)]), fill="#A9D3EE")
    for pts in ([(0, 160), (110, 150), (205, 168), (420, 120)], [(60, 299), (78, 210), (70, 118)],
                [(140, 299), (150, 230), (145, 150)], [(0, 232), (150, 230), (212, 236)],
                [(275, 0), (268, 70), (300, 146)], [(180, 0), (196, 60), (268, 70), (340, 110)],
                [(300, 146), (330, 220), (322, 299)], [(212, 236), (330, 220), (420, 236)]):
        road(pts, 5, "#FFFFFF", "#C9C3B4")
    road([(0, 60), (90, 84), (196, 60), (310, 20), (420, 10)], 8, "#FFD97A", "#D3A640")
    road([(212, 299), (212, 236), (205, 168), (196, 60), (180, 0)], 5, "#FFFFFF", "#C9C3B4")
    road([(212, 299), (212, 236), (205, 168), (196, 60), (268, 70), (275, 0)], 7, "#D61FA6")
    x, y = 211, 222
    d.polygon(P([(x, y - 21), (x + 16, y + 17), (x, y + 8), (x - 16, y + 17)]), fill="#101214", outline="#FFFFFF", width=3 * q // 2)
    return img.resize((W * S, HALF * S), Image.LANCZOS)


def screen(v, icons):
    img = Image.new("RGB", (W * S, H * S), LINE)
    img.paste(fake_map(), (0, 0))
    img.paste(field(v, icons), (0, 301 * S))
    return img


STEADY = dict(speed="20.1", power="287", pz=3, hr="152", hz=3, cad="88", dist="26.5", climb="1,237", clock="2:57", time="1:34:12")
HARD = dict(speed="11.4", power="408", pz=5, hr="178", hz=5, cad="104", dist="102.8", climb="10,846", clock="12:48", time="5:42:36")


def main():
    out = os.path.join(ROOT, "docs", "mockups")
    os.makedirs(out, exist_ok=True)
    shots = [("B1  Icons in one right column", STEADY, "right"), ("B1  Longest numbers", HARD, "right"),
             ("B2  Bottom icons on the left", STEADY, "left")]
    m, top = 36, 58
    sheet = Image.new("RGB", ((W * 3 + m * 4) * S, (H + top + m) * S), "#23272B")
    d = ImageDraw.Draw(sheet)
    for i, (name, v, icons) in enumerate(shots):
        x = m + i * (W + m)
        im = screen(v, icons)
        sheet.paste(im, (x * S, top * S))
        text(d, x, 40, name, 26, "#FFFFFF", weight=600)
        if i == 0:
            im.resize((W, H), Image.LANCZOS).save(os.path.join(out, "ride-half-screen.png"))
    sheet.save(os.path.join(out, "ride-half.png"))


if __name__ == "__main__":
    main()
