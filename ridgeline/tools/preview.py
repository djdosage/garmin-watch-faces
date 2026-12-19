"""Approximate render of RidgelineView's layout (same fractions), with fake data.
Not the real device render: fonts and icons are stand-ins. Usage: python3 -I preview.py out.png"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFont

D = 560                      # 280px device at 2x
WHITE, LT, DK, BLACK = (255, 255, 255), (170, 170, 170), (85, 85, 85), (0, 0, 0)
MIPBG = (24, 24, 24)

def font(bold, px):
    for name in (["DejaVuSansCondensed-Bold.ttf", "DejaVuSans-Bold.ttf"] if bold else ["DejaVuSansCondensed.ttf", "DejaVuSans.ttf"]):
        path = os.path.join("/usr/share/fonts/truetype/dejavu", name)
        if os.path.exists(path):
            return ImageFont.truetype(path, px)
    return ImageFont.load_default()

img = Image.new("RGB", (D, D), BLACK)
d = ImageDraw.Draw(img)
p = lambda f: f * D
SMALL = font(True, int(0.072 * D))
TINY = font(True, int(0.06 * D))

def text_w(t, f):
    b = d.textbbox((0, 0), t, font=f)
    return b[2] - b[0]

def draw_text(x, y, t, f, color=WHITE, anchor="lm"):
    d.text((x, y), t, font=f, fill=color, anchor=anchor)

def poly(x, y, s, pts, color):
    d.polygon([(x + a * s, y + b * s) for a, b in pts], fill=color)

BOLT = [(0.12, -0.5), (-0.3, 0.06), (-0.02, 0.06), (-0.12, 0.5), (0.3, -0.08), (0.02, -0.08)]

def icon(kind, x, y, s, color, frac=None):
    w = max(1, int(s / 8))
    if kind == "heart":
        r = s * 0.24
        for cx in (x - s * 0.22, x + s * 0.22):
            d.ellipse([cx - r, y - s * 0.12 - r, cx + r, y - s * 0.12 + r], fill=color)
        d.polygon([(x - s * 0.45, y - s * 0.04), (x + s * 0.45, y - s * 0.04), (x, y + s * 0.45)], fill=color)
    elif kind == "bolt":
        poly(x, y, s, BOLT, color)
    elif kind == "steps":
        for cx, cy in ((x - s * 0.18, y + s * 0.1), (x + s * 0.18, y - s * 0.1)):
            d.ellipse([cx - s * 0.13, cy - s * 0.27, cx + s * 0.13, cy + s * 0.27], fill=color)
    elif kind == "sun":
        r = s * 0.2
        d.ellipse([x - r, y - r, x + r, y + r], fill=color)
        for i in range(8):
            a = i * math.pi / 4
            d.line([(x + math.cos(a) * s * 0.3, y + math.sin(a) * s * 0.3), (x + math.cos(a) * s * 0.48, y + math.sin(a) * s * 0.48)], fill=color, width=w)
    elif kind == "sunrise":
        hy, r = y + s * 0.16, s * 0.24
        d.pieslice([x - r, hy - r, x + r, hy + r], 180, 360, fill=color)
        for k in range(1, 6):
            b = math.pi * k / 6
            d.line([(x + math.cos(b) * r * 1.35, hy - math.sin(b) * r * 1.35), (x + math.cos(b) * r * 1.9, hy - math.sin(b) * r * 1.9)], fill=color, width=w)
        d.line([(x - s * 0.5, hy), (x + s * 0.5, hy)], fill=color, width=w)
    elif kind == "battery":
        bw, bh = s * 0.82, s * 0.5
        bx, by = x - s * 0.46, y - bh / 2
        d.rectangle([bx, by, bx + bw, by + bh], outline=color, width=w)
        d.rectangle([bx + bw, y - s * 0.12, bx + bw + s * 0.1, y + s * 0.12], fill=color)
        if frac:
            ins = w + 2
            d.rectangle([bx + ins, by + ins, bx + ins + (bw - 2 * ins) * frac, by + bh - ins], fill=color)
    elif kind == "bodybattery":
        d.rounded_rectangle([x - s * 0.28, y - s * 0.4, x + s * 0.28, y + s * 0.48], radius=s * 0.1, outline=color, width=w)
        d.rectangle([x - s * 0.1, y - s * 0.5, x + s * 0.1, y - s * 0.4], fill=color)
        poly(x, y + s * 0.04, s * 0.55, BOLT, color)

def field(kind, txt, x, y, centered, maxw, txt2=None, frac=None):
    f = SMALL
    for f in (SMALL, TINY):
        s = f.size * 0.75
        gap = s / 4 + 2
        total = s + gap + text_w(txt, f) + ((gap + text_w(txt2, f)) if txt2 else 0)
        if total <= maxw:
            break
    cx = x - total / 2 if centered else x
    iy = y - s / 10
    if txt2:
        draw_text(cx, y, txt, f); cx += text_w(txt, f) + gap
        icon(kind, cx + s / 2, iy, s, WHITE, frac); cx += s + gap
        draw_text(cx, y, txt2, f)
    else:
        icon(kind, cx + s / 2, iy, s, WHITE, frac)
        draw_text(cx + s + gap, y, txt, f)

def arc(cx, cy, r, g_from, g_to, color, width):
    # Garmin degrees: CCW from 3 o'clock. PIL: clockwise from 3 o'clock.
    d.arc([cx - r, cy - r, cx + r, cy + r], -g_to, -g_from, fill=color, width=width)

def polyline(pts):
    d.line([(p(a), p(b)) for a, b in pts], fill=LT, width=2)

# rules
polyline([(0.194, 0.205), (0.272, 0.268), (0.728, 0.268), (0.806, 0.205)])
polyline([(0.13, 0.292), (0.57, 0.292), (0.625, 0.387), (0.90, 0.387)])
polyline([(0.13, 0.708), (0.40, 0.708), (0.45, 0.63), (0.78, 0.63)])
polyline([(0.17, 0.81), (0.24, 0.739), (0.76, 0.739), (0.83, 0.81)])
d.line([(p(0.5), p(0.15)), (p(0.5), p(0.245))], fill=LT, width=2)

# gauges: intensity 56/150 left, steps 3840/7500 right
c, r, pen = D / 2, p(0.425), int(p(0.024))
arc(c, c, r, 92, 136, DK, pen); arc(c, c, r, 136 - 44 * 56 / 150, 136, WHITE, pen)
arc(c, c, r, 44, 88, DK, pen); arc(c, c, r, 44, 44 + 44 * 3840 / 7500, WHITE, pen)
field("bolt", "56", p(0.37), p(0.197), True, p(0.23))
field("steps", "3840", p(0.63), p(0.197), True, p(0.23))

# upper row
field("sunrise", "7:12a", p(0.13), p(0.34), False, p(0.45), txt2="5:26p")
field("sun", "59°", p(0.765), p(0.34), True, p(0.24))

# time
size = int(0.165 * D / 0.72)
TF = font(True, size)
while text_w("2359", TF) > (0.49 - 0.02) * D:
    size -= 2; TF = font(True, size)
right, ty = p(0.575), p(0.505)
draw_text(right, ty, "19", TF, anchor="rm")
draw_text(right - text_w("19", TF) - p(0.02), ty, "11", TF, anchor="rm")
SF = font(True, int(0.07 * D))
bb = d.textbbox((0, 0), "1119", font=TF, anchor="lt")
ink_top = ty - (bb[3] - bb[1]) / 2
draw_text(right + p(0.018), ink_top, "59", SF, anchor="lt")

# ring: battery 30 days, ~80%
rx, ry, rr = p(0.835), p(0.53), p(0.11)
d.ellipse([rx - rr, ry - rr, rx + rr, ry + rr], outline=DK, width=int(p(0.014)))
arc(rx, ry, rr, 90 - 360 * 0.8, 90, WHITE, int(p(0.014)))
icon("battery", rx, ry - rr * 0.36, rr * 0.5, WHITE, 0.8)
draw_text(rx, ry + rr * 0.32, "30d", SMALL, anchor="mm")

# date + centre label (Body Battery)
draw_text(p(0.13), p(0.665), "Sat 19", SMALL)
field("bodybattery", "72", p(0.585), p(0.675), True, p(0.30))

# graphs: HR last 4h (8 bars), steps last 7 days
def chart(vals, x0, x1, zero):
    lo, hi = min(vals), max(vals)
    base = 0 if zero else lo - (hi - lo) * 0.35 - 1
    top, bottom = p(0.758), p(0.845)
    slot = (p(x1) - p(x0)) / len(vals)
    bw = max(2, slot * 0.55)
    for j, v in enumerate(vals):
        h = max(2, (v - base) / (hi - base) * (bottom - top))
        bx = p(x0) + slot * j + (slot - bw) / 2
        d.rectangle([bx, bottom - h, bx + bw, bottom], fill=WHITE)
chart([58, 61, 66, 92, 74, 63, 60, 68], 0.255, 0.405, False)
chart([9100, 12400, 6100, 10300, 7800, 11900, 3840], 0.595, 0.745, True)

field("heart", "68", p(0.5), p(0.905), True, p(0.30))

# round display mask + MIP-ish tint for realism
mask = Image.new("L", (D, D), 0)
ImageDraw.Draw(mask).ellipse([0, 0, D - 1, D - 1], fill=255)
out = Image.new("RGB", (D + 40, D + 40), (60, 60, 64))
tinted = Image.eval(img, lambda v: int(MIPBG[0] + v * (215 - MIPBG[0]) / 255))
out.paste(tinted, (20, 20), mask)
out.save(sys.argv[1])
print("saved", sys.argv[1])
