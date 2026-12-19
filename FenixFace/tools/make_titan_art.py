#!/usr/bin/env python3
"""Titan's background: everything on the face that never changes (the dial's
ground, the two bays, the raised weather box, the ring's well), rendered once
here at 4x and drawn by the face as one bitmap.

Why a bitmap: the fēnix 9 Pro draws 16-bit colour, so a dark gradient drawn
on the watch gets only a handful of grey steps and shows bands, and its lines
can't be soft. Here the gradients are smooth, every edge is a machined
chamfer (a bright highlight just inside, a dark line just outside, a soft
drop shadow under the bays), and the result is dithered to the screen's
16-bit colour so the gradients stay smooth on the watch.

The geometry is the one measured off the reference (store/fenix/reference-466.png)
in 466 px screen units; titan/source/TitanView.mc draws the ticks, values and
time on top at the same positions.

    python3 tools/make_titan_art.py      # writes titan/resources/drawables/art.png
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "titan", "resources", "drawables", "art.png")

SIZE = 466
SS = 4
N = SIZE * SS

# ---- geometry (466 px units)
TOP_BAY = [(-20, 50), (167, 50), (181, 64), (285, 64), (299, 50), (486, 50), (486, 156),
           (306, 156), (288, 138), (178, 138), (160, 156), (-20, 156)]
LOW_BAY = [(x, 466 - y) for x, y in TOP_BAY]
BOX = (180, 64, 286, 138)               # the top bay's raised middle box
RING = (233, 340, 55)                   # the heart-rate ring's well
BAY_R = 231.0       # the bays end on this circle, just outside the gauges' ticks (229)
WEATHER_RING = (233, 101, 41.0)         # round the weather (icon over temperature)
RING_LINE = 1.6
RING_INK = (0x55, 0x51, 0x4B)

# ---- colours. As on Garmin's own face: one dark ground, a little lighter at the
# top (where the light falls), near black from the time down; the bays are the
# only surfaces, the bottom one in shadow.
# Dark, as on Garmin's own face on the watch: an AMOLED shows dark greys much
# lighter than they are, so the cells are near-black and only their fine
# edges draw them (measured against a photo of Garmin's face on the f9)
GROUND = [(0, (0x03, 0x03, 0x04)), (466, (0x00, 0x00, 0x00))]
TOP_FILL = ((0x08, 0x09, 0x0B), (0x0B, 0x0C, 0x0E))
BOX_FILL = ((0x0A, 0x0B, 0x0D), (0x0D, 0x0F, 0x11))
LOW_FILL = ((0x09, 0x08, 0x08), (0x06, 0x06, 0x05))
# edge highlights: fine and quiet, a few shades above the cell they edge
TOP_UP, TOP_DOWN, LIT = (0x3C, 0x3A, 0x36), (0x44, 0x41, 0x3C), (0x54, 0x51, 0x4B)
LOW_UP, LOW_DOWN = (0x31, 0x2F, 0x2B), (0x39, 0x36, 0x33)


def S(v):
    return v * SS


def poly(points):
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).polygon([(S(x), S(y)) for x, y in points], fill=255)
    return m


def rect(x0, y0, x1, y1):
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).rectangle([S(x0), S(y0), S(x1) - 1, S(y1) - 1], fill=255)
    return m


def disc(cx, cy, r):
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).ellipse([S(cx - r), S(cy - r), S(cx + r), S(cy + r)], fill=255)
    return m


def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def vgrad(stops):
    """A full-size image whose rows follow the (y, colour) stops (466 units)."""
    col = Image.new("RGB", (1, N))
    px = col.load()
    for yy in range(N):
        y = yy / SS
        if y <= stops[0][0]:
            c = stops[0][1]
        elif y >= stops[-1][0]:
            c = stops[-1][1]
        else:
            for (y0, c0), (y1, c1) in zip(stops, stops[1:]):
                if y0 <= y <= y1:
                    t = (y - y0) / (y1 - y0)
                    t = t * t * (3 - 2 * t)          # eased, so the ends meet smoothly
                    c = mix(c0, c1, t)
                    break
        px[0, yy] = c
    return col.resize((N, N), Image.NEAREST)


def solid(c):
    return Image.new("RGB", (N, N), c)


def scaled(mask, k):
    return mask.point(lambda v: int(v * k))


def soft(mask, px):
    return mask.filter(ImageFilter.GaussianBlur(px * SS))


def lay(base, colour, mask, k=1.0):
    """Paint colour over base through mask at strength k."""
    return Image.composite(solid(colour), base, scaled(mask, k) if k != 1.0 else mask)


def band(mask, dx, dy, w):
    """The part of the shape within w px of its edges that face (-dx, -dy):
    dy=1 gives the upper edges, dy=-1 the lower ones."""
    moved = ImageChops.offset(mask, int(round(dx * w * SS)), int(round(dy * w * SS)))
    return ImageChops.subtract(mask, moved)


def outline_out(mask, w):
    """A band w px wide just outside the shape."""
    k = int(round(w * SS)) * 2 + 1
    return ImageChops.subtract(mask.filter(ImageFilter.MaxFilter(k)), mask)


def bay(base, mask, fill, y0, y1, up, down, depth):
    """A bay: drop shadow, shaded fill, a dark line round it, chamfered edges
    (up: the highlight on edges facing up, down: on edges facing down)."""
    shadow = ImageChops.subtract(soft(ImageChops.offset(mask, 0, S(3)), 3), mask)
    base = lay(base, (0, 0, 0), shadow, 0.75 * depth)
    base = Image.composite(vgrad([(y0, fill[0]), (y1, fill[1])]), base, mask)
    # a faint sheen under the top edge, as if the surface curved over into it
    sheen = ImageChops.multiply(soft(band(mask, 0, 1, 7), 3), mask)
    base = lay(base, mix(fill[1], (0xFF, 0xFF, 0xFF), 0.04), sheen, 0.15)
    base = lay(base, (0x04, 0x05, 0x06), soft(outline_out(mask, 1.5), 0.4), 0.95)
    base = lay(base, up, soft(band(mask, 0, 1, 1.2), 0.35))
    base = lay(base, down, soft(band(mask, 0, -1, 1.2), 0.35))
    # the curved outer ends: a faint edge, so they read as part of the same machined part
    k = int(round(1.0 * SS)) * 2 + 1
    rim = ImageChops.subtract(mask, mask.filter(ImageFilter.MinFilter(k)))
    base = lay(base, mix(up, down, 0.5), soft(rim, 0.35), 0.55)
    return base


def main():
    # ---- the ground: one smooth fall from dark grey at the top to near black
    img = vgrad(GROUND)
    inside = disc(233, 233, BAY_R)

    # ---- the top section: nothing behind it (the date, the top values and the
    # gauges sit straight on black, as on Garmin's face), only a thin ring
    # round the weather in the middle
    wx, wy, wr = WEATHER_RING
    ring = ImageChops.subtract(disc(wx, wy, wr + RING_LINE / 2), disc(wx, wy, wr - RING_LINE / 2))
    img = lay(img, RING_INK, ring)

    # ---- the bottom bay, in shadow under the time
    low = ImageChops.multiply(poly(LOW_BAY), inside)
    img = bay(img, low, LOW_FILL, 310, 416, LOW_UP, LOW_DOWN, 0.8)

    # ---- the ring's well: a dark groove, then black; its lower inside wall catches the light
    cx, cy, r = RING
    well = disc(cx, cy, r)
    img = lay(img, (0x04, 0x04, 0x04), soft(outline_out(well, 2.0), 0.5), 0.9)
    img = Image.composite(solid((0, 0, 0)), img, well)
    rim = ImageChops.multiply(band(well, 0, -1, 1.4), disc(cx, cy + 0.5, r))
    img = lay(img, (0x32, 0x30, 0x2C), soft(rim, 0.4), 0.7)
    inner = ImageChops.subtract(disc(cx, cy, r - 1.2), disc(cx, cy, r - 2.6))
    img = lay(img, (0x1B, 0x19, 0x17), soft(inner, 0.4), 0.8)

    # ---- down to size, a gentle vignette, black outside the dial
    img = img.resize((SIZE, SIZE), Image.LANCZOS)
    vig = Image.new("L", (SIZE, SIZE), 0)
    vp = vig.load()
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x + 0.5 - 233, y + 0.5 - 233)
            t = min(1.0, max(0.0, (d - 160) / 73.0))
            vp[x, y] = int(255 * (1.0 - 0.38 * t * t))
    img = ImageChops.multiply(img, Image.merge("RGB", (vig, vig, vig)))
    dial = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(dial).ellipse([0, 0, SIZE - 1, SIZE - 1], fill=255)
    img = Image.composite(img, solid((0, 0, 0)).resize((SIZE, SIZE)), dial)

    # ---- dither to the screen's 16-bit colour (5-6-5), so gradients keep their smoothness
    bayer = [[0, 32, 8, 40, 2, 34, 10, 42], [48, 16, 56, 24, 50, 18, 58, 26],
             [12, 44, 4, 36, 14, 46, 6, 38], [60, 28, 52, 20, 62, 30, 54, 22],
             [3, 35, 11, 43, 1, 33, 9, 41], [51, 19, 59, 27, 49, 17, 57, 25],
             [15, 47, 7, 39, 13, 45, 5, 37], [63, 31, 55, 23, 61, 29, 53, 21]]
    px = img.load()
    for y in range(SIZE):
        for x in range(SIZE):
            t = (bayer[y % 8][x % 8] + 0.5) / 64.0
            r_, g_, b_ = px[x, y]
            out = []
            for v, levels in ((r_, 31), (g_, 63), (b_, 31)):
                q = min(levels, int(v * levels / 255.0 + t))
                out.append(round(q * 255 / levels))
            px[x, y] = tuple(out)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
