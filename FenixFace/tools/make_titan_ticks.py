#!/usr/bin/env python3
"""Titan's gauge and ring ticks, as one Connect IQ bitmap font.

Drawn on the watch as polygons, the ticks came out unequal: their corners land
on whole pixels, so a 3.4 px tick is 2, 3 or 4 px wide with stepped edges. Here
every tick is rendered at 8x with real anti-aliasing at its exact (sub-pixel)
position, and becomes one glyph; the face draws each glyph at the whole-pixel
corner this script records for it, in whatever colour it chooses (lit or
unlit). (The watch ignores glyph offsets this large, so the corners are a
table, titan/source/TitanTicks.mc, not part of the font.)

Each tick is its bar cut by the band it sits in, not squared off across its
own length: along the arc its ends follow two circles, along the flat run two
straight lines, so the ticks' ends together draw one smooth inner line and one
smooth outer line (the ring's ticks likewise end on two circles).

The gauge ticks are also spaced equally along their whole path (the arc, then
the flat run along the bay's edge), not by equal angles, which bunched them up
along the flat run. Each tick lies along its ray from the dial's centre, held
to the flat band where the arc would rise above it, and is cut along the bay's
lower edge and its chamfer, as before.

Writes ticks.fnt / ticks.png into the given folder and titan/source/TitanTicks.mc
(each tick's top-left corner, by gauge, and the rings'). Glyphs: U+0100 + 40 * g + i for gauge g (top
left, top right, bottom left, bottom right) tick i from the middle of the
dial's height outwards; U+0200 + j for the ring's tick j clockwise from 12;
U+0300 + j for the weather ring's.

Called by tools/make_fonts.py for Titan.
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SS = 8
C = 233.0                       # the dial's centre (466 px screen)

# ---- the gauges, in the top-left gauge's frame (466 px units)
TICK_IN, TICK_OUT = 218.0, 229.0        # a tick's radii on the dial's curve
BAND_IN, BAND_OUT = 171.0, 180.0        # the flat band, this far above the centre
TICK_W = 3.4
START = 161.5                           # the path starts here (degrees), below the bay's edge
PITCH = 1.9                             # spacing, as degrees on the arc's middle radius
LOW_SHIFT = 0.85                        # the bottom gauges start this much further round
EDGE_Y = 152.5                          # cut 3.5 px inside the bay's lower edge (y = 156)
CHAMFER = 112.8                         # and 3 px inside its chamfer (x - y = 117)
MIN_AREA = 20.0                         # a tick cut to less than ~60% of its 34 px² at either end is dropped
MAX_TICKS = 40

# ---- the bottom ring (the heart rate and seconds)
RING_X, RING_Y = 233.0, 342.0
RING_IN, RING_OUT, RING_W = 37.0, 42.5, 1.8
RING_TICKS = 60

# ---- the weather ring round the top middle slot (the rain ring): 60 ticks
# too, in the bigger ring, midway between the date and the time
WX_X, WX_Y = 233.0, 115.0
WX_IN, WX_OUT, WX_W = 45.0, 52.0, 2.2


def quad(cx, cy, a, r0, r1, w):
    t = math.radians(a)
    c, s = math.cos(t), math.sin(t)
    nx, ny = -s * w / 2, -c * w / 2
    x0, y0 = cx + r0 * c, cy - r0 * s
    x1, y1 = cx + r1 * c, cy - r1 * s
    return [(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)]


def clip(pts, a, b, k):
    """The part of a convex polygon where a * x + b * y <= k."""
    out = []
    n = len(pts)
    for i in range(n):
        p, q = pts[i], pts[(i + 1) % n]
        dp = a * p[0] + b * p[1] - k
        dq = a * q[0] + b * q[1] - k
        if dp <= 0:
            out.append(p)
        if (dp < 0 < dq) or (dp > 0 > dq):
            t = dp / (dp - dq)
            out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


def area(pts):
    return abs(sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(pts, pts[1:] + pts[:1]))) / 2


# ---- the gauge's band: one smooth centre line, 10 px thick all the way. The
# arc on the dial's curve turns into the flat run along the bay's edge through
# a rounded fillet (not a corner), and ticks and gaps are laid out by their
# length along that line, so what you see is even all round. Each tick still
# leans along its ray from the dial's centre.
MID_R = 223.5                           # the arc's centre line (ticks 218.5 to 228.5)
MID_Y = C - 175.5                       # the flat run's centre line (52.5 to 62.5)
HALF = 5.0
FILLET = 26.0                           # the turn's radius, on the centre line
TICK_LEN, GAP_LEN = 3.4, 4.0            # along the centre line


def _path():
    """The top-left centre line as a function of length s from its outer end,
    plus the length of each part: (point(s), total length)."""
    # the fillet: a circle FILLET round, inside the arc's circle and below the line
    fy = MID_Y + FILLET
    d = MID_R - FILLET
    fx = C - math.sqrt(d * d - (C - fy) ** 2)
    ta = math.degrees(math.atan2(C - fy, fx - C))          # where the fillet meets the arc (as seen from C)
    t1 = (C + MID_R * math.cos(math.radians(ta)), C - MID_R * math.sin(math.radians(ta)))
    t2 = (fx, MID_Y)                                         # and the line
    fa0 = math.degrees(math.atan2(fy - t1[1], t1[0] - fx))   # fillet angles as seen from its centre (y up)
    fa1 = 90.0                                               # (the fillet runs from fa0 down to fa1)
    arc_len = math.radians(START - ta) * MID_R
    fil_len = math.radians(fa0 - fa1) * FILLET

    def point(s):
        if s <= arc_len:
            a = math.radians(START - math.degrees(s / MID_R))
            return (C + MID_R * math.cos(a), C - MID_R * math.sin(a))
        s -= arc_len
        if s <= fil_len:
            a = math.radians(fa0 - math.degrees(s / FILLET))
            return (fx + FILLET * math.cos(a), fy - FILLET * math.sin(a))
        s -= fil_len
        return (t2[0] + s, MID_Y)

    return point, arc_len + fil_len + 200.0


def _ray_end(p, r):
    """The point r from the dial's centre on the ray through p."""
    a = math.atan2(C - p[1], p[0] - C)
    return (C + r * math.cos(a), C - r * math.sin(a))


def gauge(low):
    """One gauge's ticks in the top-left frame, from its outer end inwards:
    (mask, x, y) each."""
    point, total = _path()
    # the band as one polygon: the centre line offset HALF either side along
    # its normal, carried on a little past the outer end down the dial's curve
    centre = []
    a0 = math.radians(START)
    for k in (8, 6, 4, 2):
        centre.append((C + MID_R * math.cos(a0 + math.radians(k)), C - MID_R * math.sin(a0 + math.radians(k))))
    centre += [point(t / 2.0) for t in range(int(total * 2))]
    outer, inner = [], []
    for i, p in enumerate(centre):
        q0 = centre[max(i - 1, 0)]
        q1 = centre[min(i + 1, len(centre) - 1)]
        dx, dy = q1[0] - q0[0], q1[1] - q0[1]
        n = math.hypot(dx, dy)
        nx, ny = dy / n, -dx / n                 # left of the direction of travel: away from the centre
        outer.append((p[0] + nx * HALF, p[1] + ny * HALF))
        inner.append((p[0] - nx * HALF, p[1] - ny * HALF))
    band_poly = outer + inner[::-1]

    def band(img, x0, y0):
        m = Image.new("L", img.size, 0)
        ImageDraw.Draw(m).polygon([((x - x0) * SS, (y - y0) * SS) for x, y in band_poly], fill=255)
        return ImageChops.multiply(img, m)

    def lean(sv):
        """sin of the angle between the tick's axis (its ray) and the centre line there."""
        p0, p1 = point(sv - 0.25), point(sv + 0.25)
        tx, ty = p1[0] - p0[0], p1[1] - p0[1]
        tn = math.hypot(tx, ty)
        p = point(sv)
        ax, ay = p[0] - C, p[1] - C
        an = math.hypot(ax, ay)
        return abs(tx * ay - ty * ax) / (tn * an)

    # Every tick is a bar exactly TICK_LEN wide (measured square across it),
    # along its ray, and the gap between neighbours is GAP_LEN, also square
    # across: along the centre line that is (TICK_LEN + GAP_LEN) / sin(lean)
    # from one tick to the next, wider where the ticks lean
    sv = math.radians(LOW_SHIFT) * MID_R if low else 0.0
    ticks = []
    for k in range(200):
        if sv > total - 10:
            break
        p = point(sv)
        a = math.degrees(math.atan2(C - p[1], p[0] - C))
        # the bar's centre line passes through p: a ray from the dial's centre
        r = math.hypot(p[0] - C, p[1] - C)
        bar = quad(C, C, a, r - 45.0, r + 30.0, TICK_LEN)
        q = clip(clip(bar, 0.0, 1.0, EDGE_Y), 1.0, -1.0, CHAMFER)
        # from this tick's centre to the next one's
        step = (TICK_LEN + GAP_LEN) / lean(sv)
        sv += (TICK_LEN + GAP_LEN) / lean(sv + step / 2)
        gl = glyph(q, band) if len(q) >= 3 else None
        if gl is None or gl[3] < MIN_AREA:
            if ticks:
                break
            continue
        ticks.append(gl[:3])
    return ticks



def ring_band_of(cx, cy, r_in, r_out):
    """A ring's band: between the circles r_in and r_out round (cx, cy)."""
    def band(img, x0, y0):
        m = Image.new("L", img.size, 0)
        d = ImageDraw.Draw(m)
        d.ellipse([(cx - r_out - x0) * SS, (cy - r_out - y0) * SS,
                   (cx + r_out - x0) * SS, (cy + r_out - y0) * SS], fill=255)
        d.ellipse([(cx - r_in - x0) * SS, (cy - r_in - y0) * SS,
                   (cx + r_in - x0) * SS, (cy + r_in - y0) * SS], fill=0)
        return ImageChops.multiply(img, m)
    return band


ring_band = ring_band_of(RING_X, RING_Y, RING_IN, RING_OUT)
wx_band = ring_band_of(WX_X, WX_Y, WX_IN, WX_OUT)


def glyph(poly, band):
    """A polygon, trimmed by band, rendered anti-aliased: (mask, x, y, area)
    with (x, y) its top-left pixel, or None if nothing is left."""
    xs = [p[0] for p in poly]
    ys = [p[1] for p in poly]
    x0, y0 = int(math.floor(min(xs))), int(math.floor(min(ys)))
    x1, y1 = int(math.ceil(max(xs))), int(math.ceil(max(ys)))
    w, h = x1 - x0 + 1, y1 - y0 + 1
    big = Image.new("L", (w * SS, h * SS), 0)
    ImageDraw.Draw(big).polygon([((x - x0) * SS, (y - y0) * SS) for x, y in poly], fill=255)
    big = band(big, x0, y0)
    small = big.resize((w, h), Image.BOX)        # an exact area average: true coverage
    box = small.getbbox()
    if box is None:
        return None
    cov = sum(small.getdata()) / 255.0
    return small.crop(box), x0 + box[0], y0 + box[1], cov


def build(out_dir, screen=466):
    glyphs = []         # (codepoint, mask, x, y)
    counts = []
    for g in range(4):
        flip_x, flip_y = g in (1, 3), g >= 2
        ticks = gauge(flip_y)[:MAX_TICKS]
        counts.append(len(ticks))
        for i, (im, gx, gy) in enumerate(ticks):
            # rendered in the top-left frame, then mirrored whole pixels for the others
            if flip_x:
                im = im.transpose(Image.FLIP_LEFT_RIGHT)
                gx = 466 - gx - im.size[0]
            if flip_y:
                im = im.transpose(Image.FLIP_TOP_BOTTOM)
                gy = 466 - gy - im.size[1]
            glyphs.append((0x100 + 40 * g + i, im, gx, gy))
    for j in range(RING_TICKS):
        pts = quad(RING_X, RING_Y, 90.0 - 6.0 * j, RING_IN - 6.0, RING_OUT + 6.0, RING_W)
        im, gx, gy, _ = glyph(pts, ring_band)
        glyphs.append((0x200 + j, im, gx, gy))
    for j in range(RING_TICKS):
        pts = quad(WX_X, WX_Y, 90.0 - 6.0 * j, WX_IN - 6.0, WX_OUT + 6.0, WX_W)
        im, gx, gy, _ = glyph(pts, wx_band)
        glyphs.append((0x300 + j, im, gx, gy))

    pad = 2
    width = 512
    x = y = pad
    row_h = 0
    placed = []
    for g in glyphs:
        w, h = g[1].size
        if x + w + pad > width:
            x, y, row_h = pad, y + row_h + pad, 0
        placed.append((g, x, y))
        x += w + pad
        row_h = max(row_h, h)
    sheet = Image.new("L", (width, y + row_h + pad), 0)
    for (cp, im, gx0, gy0), sx, sy in placed:
        sheet.paste(im, (sx, sy))
    sheet.save(os.path.join(out_dir, "ticks.png"))
    tall = max(g[1].size[1] for g in glyphs)
    lines = [
        f'info face="ticks" size={tall} bold=0 italic=0 charset="" unicode=1 '
        f'stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing={pad},{pad} outline=0',
        f"common lineHeight={tall} base={tall} scaleW={width} scaleH={sheet.size[1]} pages=1 packed=0 "
        f"alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0",
        'page id=0 file="ticks.png"',
        f"chars count={len(placed)}",
    ]
    for (cp, im, gx0, gy0), sx, sy in placed:
        lines.append(f"char id={cp} x={sx} y={sy} width={im.size[0]} height={im.size[1]} "
                     f"xoffset=0 yoffset=0 xadvance={im.size[0]} page=0 chnl=15")
    with open(os.path.join(out_dir, "ticks.fnt"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")

    def xy(lo, hi):
        flat = []
        for cp, im, gx0, gy0 in glyphs:
            if lo <= cp < hi:
                flat += [gx0, gy0]
        return "[" + ", ".join(str(v) for v in flat) + "] as Array<Number>"
    src = os.path.join(ROOT, "titan", "source", "TitanTicks.mc")
    with open(src, "w", encoding="utf-8") as f:
        f.write("// Generated by tools/make_titan_ticks.py: where each tick glyph of the Ticks\n"
                "// font goes (its top-left corner, x then y), for the gauges (top left, top\n"
                "// right, bottom left, bottom right; from the middle of the dial's height\n"
                "// outwards), the ring and the weather ring (each clockwise from 12 o'clock).\n"
                "import Toybox.Lang;\n\n"
                "const TITAN_GAUGE_XY = [\n" + ",\n".join(
                    "    " + xy(0x100 + 40 * g, 0x100 + 40 * g + 40) for g in range(4)) +
                "\n] as Array<Array<Number>>;\n"
                f"const TITAN_RING_XY = {xy(0x200, 0x300)};\n"
                f"const TITAN_WX_XY = {xy(0x300, 0x400)};\n")
    return '    <font id="Ticks" filename="ticks.fnt" antialias="true"/>', f"ticks {counts}+{RING_TICKS}+{RING_TICKS}"


if __name__ == "__main__":
    import sys
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "titan", "resources-round-466x466", "fonts")
    print(build(out)[1])
