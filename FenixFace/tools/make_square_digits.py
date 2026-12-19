#!/usr/bin/env python3
"""Titan's square figures, as Connect IQ bitmap fonts (BMFont .fnt + 8-bit
grayscale .png).

No installed or bundled typeface has these shapes (the fēnix 9 "10:10"
reference face uses square figures with rounded corners throughout), so each
glyph is built from geometry measured off the reference: a centre line through
the strokes with its bends rounded, stroked at 8x size, its corners softened,
then scaled down with a high-quality filter.

Two styles of one family:
  time     the big time, designed at a 91 px cap: 19 px stroke, bends of 26 px
           outside and 7 inside, a 92 px wide figure. Spaced as Garmin's own
           face on the fēnix 9 (measured off a photo of it): proportional, an
           even gap of 0.15 of the cap between figures and 0.31 either side of
           the colon
  figures  the small values, the ring, the date and the bottom line: narrower
           and lighter (width and stroke given per font, as fractions of the
           cap), proportional, with a diagonal 7 and 4, a slanted flag on the 1,
           and the capitals the weekday names need. Any other character (a
           distance's "mi", say) comes from Barlow at the same cap height.

Called by tools/make_fonts.py for fonts whose weight is a dict {"square": ...}.
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

SS = 8              # supersampling
PAD = 2


class Style:
    def __init__(self, cap, width, stroke, gap, outer=None, tabular=None, kind="figures"):
        self.C = float(cap)
        self.W = float(width)
        self.S = float(stroke)
        self.gap = float(gap)
        self.outer = float(outer) if outer is not None else 0.30 * self.W
        self.tabular = tabular          # fixed advance, or None for proportional
        self.kind = kind


# The time (designed at a 91 px cap; the font may be built at another)
TIME = Style(cap=91, width=92, stroke=19, gap=0.15 * 91, outer=26, tabular=None, kind="time")
COLON_GAP = 0.31 * 91           # either side of the time's colon


def figures(cap, width=0.62, stroke=0.18, gap=0.16):
    """The small figures' style for a cap height, from fractions of the cap."""
    return Style(cap=cap, width=width * cap, stroke=stroke * cap, gap=gap * cap)


# ---------------------------------------------------------------- glyphs

def _shapes(ch, st):
    """The glyph as primitives in px at the style's cap, and its design width.
    ("path", points, closed): a stroked centre line; a point may carry its own
    bend radius as a third value (0 for a plain corner). ("line", a, b): a
    straight stroke. ("box", x0, y0, x1, y1, r): a filled rounded box.
    ("ring", x0, y0, x1, y1, stroke): an outlined rounded box."""
    C, W, S = st.C, st.W, st.S
    h = S / 2
    L, R, T, B, M = h, W - h, h, C - h, C / 2
    sq = h * 0.45                     # a "square" corner, just softened
    time = st.kind == "time"
    wide = W * 1.32                   # M and W
    Rw = wide - h

    if ch in "0O":
        return [("path", [(L, T), (R, T), (R, B), (L, B)], True)], W
    if ch == "1":
        if time:
            return [("box", 18.0, 0.0, 37.0, C, 0), ("box", 0.0, 11.0, 19.0, 30.7, 0)], 37.0
        xs = W * 0.30
        return [("box", xs, 0, xs + S, C, 0), ("line", (xs + h * 0.6, h * 0.8), (h * 0.5, C * 0.30))], xs + S
    # 2 to 9 follow Garmin's Bionic (the fēnix's own figures): a hooked 2 with
    # a diagonal, a 5 with square corners where its top and bowl meet the
    # upright, a diagonal 4 and 7, open-ended 6 and 9
    if ch == "2":
        # the diagonal lands on a flat base whose bottom-left corner is square
        return [("path", [(L, T + C * 0.17), (L, T), (R, T), (R, C * 0.43), (L, B, 0), (W, B)], False),
                ("box", 0, C - S, W * 0.45, C, 0)], W
    if ch == "3":
        return [("path", [(0, T), (R, T), (R, B), (0, B)], False), ("path", [(W * 0.30, M), (R, M)], False)], W
    if ch == "4":
        xs = W * (0.60 if time else 0.66)
        bar = C * 0.64
        return [("box", xs, 0, xs + S, C, 0), ("box", 0, bar, W, bar + S, 0),
                ("line", (xs + h * 0.4, h * 0.6), (h, bar + h * 0.6))], W
    if ch == "5":
        # the bowl runs down the right, along the bottom and hooks back up at the left
        return [("path", [(W, T), (L, T, sq), (L, C * 0.47, sq), (R, C * 0.47), (R, B), (L, B), (L, C * 0.74)], False)], W
    if ch == "S":
        return [("path", [(W, T), (L, T), (L, M), (R, M), (R, B), (0, B)], False)], W
    if ch == "6":
        return [("path", [(W * 0.92, T), (L, T), (L, B), (R, B), (R, C * 0.47), (L, C * 0.47)], False)], W
    if ch == "7":
        return [("path", [(0, T), (R, T, sq), (W * 0.34, C + h)], False)], W
    if ch == "8":
        return [("path", [(L, T), (R, T), (R, M), (L, M)], True), ("path", [(L, M), (R, M), (R, B), (L, B)], True)], W
    if ch == "9":
        return [("path", [(W * 0.08, B), (R, B), (R, T), (L, T), (L, C * 0.53), (R, C * 0.53)], False)], W
    if ch == ":":
        if time:
            return [("box", 0, 15.0, 18.0, 34.7, 4.0), ("box", 0, 56.0, 18.0, 75.7, 4.0)], 18.0
        return [("box", 0, C * 0.30 - h, S, C * 0.30 + h, sq), ("box", 0, C - S, S, C, sq)], S
    # ---- the small figures' other characters
    if ch == "%":
        w = max(W * 1.25, C * 0.80)
        k = S * 0.72
        return [("ring", 0, 0, w * 0.40, C * 0.40, k), ("ring", w * 0.60, C * 0.60, w, C, k),
                ("line", (w * 0.12, C + h), (w * 0.88, -h))], w
    if ch == "°":
        d = C * 0.42
        return [("ring", 0, 0, d, d, S * 0.72)], d
    if ch == "-":
        return [("box", 0, M - h, W * 0.62, M + h, sq)], W * 0.62
    if ch in ".,":
        return [("box", 0, C - S, S, C, sq)], S
    if ch == "/":
        return [("line", (h, C + h), (W * 0.62 - h, -h))], W * 0.62
    if ch == "+":
        return [("box", 0, M - h, W, M + h, 0), ("box", W / 2 - h, M - W / 2, W / 2 + h, M + W / 2, 0)], W
    if ch == "A":
        return [("path", [(L, C), (L, T), (R, T), (R, C)], False), ("path", [(L, C * 0.56), (R, C * 0.56)], False)], W
    if ch == "D":
        return [("path", [(L, T, sq), (R, T), (R, B), (L, B, sq)], True)], W
    if ch == "E":
        return [("path", [(W * 0.92, T), (L, T, sq), (L, B, sq), (W * 0.92, B)], False),
                ("path", [(L, M), (W * 0.80, M)], False)], W * 0.92
    if ch == "F":
        return [("path", [(W * 0.90, T), (L, T, sq), (L, C)], False), ("path", [(L, M), (W * 0.78, M)], False)], W * 0.90
    if ch == "H":
        return [("path", [(L, 0), (L, C)], False), ("path", [(R, 0), (R, C)], False),
                ("path", [(L, M), (R, M)], False)], W
    if ch == "I":
        return [("box", 0, 0, S, C, 0)], S
    if ch == "M":
        return [("path", [(L, C), (L, T), (Rw, T), (Rw, C)], False), ("path", [(wide / 2, T), (wide / 2, C)], False)], wide
    if ch == "N":
        return [("box", 0, 0, S, C, 0), ("box", W - S, 0, W, C, 0), ("line", (h, -h * 0.2), (W - h, C + h * 0.2))], W
    if ch == "P":
        return [("path", [(L, C), (L, T, sq), (R, T), (R, C * 0.55), (L, C * 0.55, sq)], False)], W
    if ch == "R":
        return [("path", [(L, C), (L, T, sq), (R, T), (R, C * 0.55), (L, C * 0.55, sq)], False),
                ("line", (W * 0.42, C * 0.55), (R + h * 0.3, C + h))], W
    if ch == "T":
        return [("path", [(0, T), (W, T)], False), ("path", [(W / 2, 0), (W / 2, C)], False)], W
    if ch == "U":
        return [("path", [(L, 0), (L, B), (R, B), (R, 0)], False)], W
    if ch == "W":
        return [("path", [(L, 0), (L, B), (Rw, B), (Rw, 0)], False), ("path", [(wide / 2, C * 0.32), (wide / 2, B)], False)], wide
    return None, 0.0


def _rounded(points, closed, r):
    """The path with its corners replaced by circular arcs (90-degree bends;
    a point's own third value overrides r, and 0 leaves a plain corner)."""
    n = len(points)
    out = []
    for i in range(n):
        p = points[i]
        rr = p[2] if len(p) > 2 else r
        p = (p[0], p[1])
        if (not closed and (i == 0 or i == n - 1)) or rr <= 0:
            out.append(p)
            continue
        a = points[i - 1]
        c = points[(i + 1) % n]
        ux, uy = p[0] - a[0], p[1] - a[1]
        lu = math.hypot(ux, uy)
        ux, uy = ux / lu, uy / lu
        vx, vy = c[0] - p[0], c[1] - p[1]
        lv = math.hypot(vx, vy)
        vx, vy = vx / lv, vy / lv
        if abs(ux * vx + uy * vy) > 0.05:      # not a right angle: leave it plain
            out.append(p)
            continue
        rr = min(rr, lu / 2 if (i > 0 or closed) else lu, lv / 2)
        s0 = (p[0] - ux * rr, p[1] - uy * rr)
        e0 = (p[0] + vx * rr, p[1] + vy * rr)
        o = (s0[0] + vx * rr, s0[1] + vy * rr)
        a0 = math.atan2(s0[1] - o[1], s0[0] - o[0])
        a1 = math.atan2(e0[1] - o[1], e0[0] - o[0])
        d = a1 - a0
        while d > math.pi:
            d -= 2 * math.pi
        while d < -math.pi:
            d += 2 * math.pi
        for k in range(25):
            t = a0 + d * k / 24
            out.append((o[0] + rr * math.cos(t), o[1] + rr * math.sin(t)))
    if closed:
        out.append(out[0])
    return out


def _mask(shapes, width, st, scale):
    """The glyph's mask at SS times the final size; returns it with its padding."""
    k = scale * SS
    pad = 4 * SS
    img = Image.new("L", (int(math.ceil(width * k)) + 2 * pad, int(math.ceil(st.C * k)) + 2 * pad), 0)
    d = ImageDraw.Draw(img)

    def P(x, y):
        return (pad + x * k, pad + y * k)

    sw = int(round(st.S * k))
    bend = st.outer - st.S / 2
    for sh in shapes:
        kind = sh[0]
        if kind == "box":
            _, x0, y0, x1, y1, r = sh
            d.rounded_rectangle([*P(x0, y0), *P(x1, y1)], radius=r * k, fill=255)
        elif kind == "ring":
            _, x0, y0, x1, y1, w = sh
            r = min(x1 - x0, y1 - y0) * 0.32
            d.rounded_rectangle([*P(x0, y0), *P(x1, y1)], radius=r * k, fill=255)
            if x1 - x0 > 2 * w and y1 - y0 > 2 * w:
                d.rounded_rectangle([*P(x0 + w, y0 + w), *P(x1 - w, y1 - w)], radius=max(0.0, r - w) * k, fill=0)
        elif kind == "line":
            _, a, b = sh
            d.line([P(*a), P(*b)], fill=255, width=sw)
        else:
            _, pts, closed = sh
            path = [P(x, y) for x, y in _rounded(pts, closed, bend)]
            d.line(path, fill=255, width=sw, joint="curve")
    # only the cap's rows: diagonal strokes end flat on the baseline and cap line
    clip = Image.new("L", img.size, 0)
    ImageDraw.Draw(clip).rectangle([0, pad, img.size[0], pad + st.C * k - 1], fill=255)
    img = Image.composite(img, clip, clip)
    # soften every corner a little (stroke ends are otherwise razor-square)
    soft = max(0.3, 0.0176 * st.C * scale)
    img = img.filter(ImageFilter.GaussianBlur(soft * SS)).point(lambda v: 255 if v >= 128 else 0)
    return img, pad


def _fallback(font, ch, cap_px):
    """A character this family doesn't draw, from Barlow: (mask, xoffset, top
    relative to the cap line, advance), or None for a space."""
    l, t, r, b = font.getbbox(ch, anchor="ls")
    if r <= l or b <= t:
        return None
    m = Image.new("L", (r - l, b - t), 0)
    ImageDraw.Draw(m).text((-l, -t), ch, font=font, fill=255, anchor="ls")
    return m, l, cap_px + t, font.getlength(ch)


def build(out_dir, name, cap_px, chars="0123456789:", style="time", fallback=None):
    """Write <name>.png / <name>.fnt for a cap height of cap_px. style is
    "time" or a figures() Style for a cap of 1.0 (fractions); fallback is a
    Barlow ImageFont at the matching size, for characters not drawn here.
    Returns the cap height."""
    st = TIME if style == "time" else Style(cap=100, width=style.W * 100, stroke=style.S * 100,
                                            gap=style.gap * 100)
    scale = cap_px / st.C
    glyphs = []          # (char, mask, xoffset, top, advance)
    for ch in chars:
        if ch == " ":
            glyphs.append((ch, None, 0, 0, round(0.36 * cap_px)))
            continue
        shapes, width = _shapes(ch, st)
        if shapes is None:
            if fallback is None:
                continue
            fb = _fallback(fallback, ch, cap_px)
            if fb is None:
                continue
            m, xo, top, adv = fb
            glyphs.append((ch, m, max(xo, 0), top, round(adv)))
            continue
        big, pad = _mask(shapes, width, st, scale)
        small = big.resize((big.size[0] // SS, big.size[1] // SS), Image.LANCZOS)
        box = small.point(lambda v: 255 if v > 24 else 0).getbbox()
        if box is None:
            continue
        p = pad // SS
        x0, y0, x1, y1 = box
        if st.kind == "time":
            if ch == ":":
                # the colon stands COLON_GAP clear of the figures either side
                lead = round((COLON_GAP - st.gap) * scale)
                adv = round((COLON_GAP - st.gap + width + COLON_GAP) * scale)
            else:
                lead = 0
                adv = round((width + st.gap) * scale)
        else:
            adv = round((width + st.gap) * scale)
            # proportional figures carry part of the gap before them, so
            # centred text centres on its ink (a quarter of it, measured on the watch)
            lead = round(st.gap * scale / 4)
        glyphs.append((ch, small.crop(box), max(x0 - p, 0) + lead, y0 - p, adv))

    # line box: the cap plus equal room above and below for any descender, so
    # TEXT_JUSTIFY_VCENTER centres the figures exactly
    cap = round(cap_px)
    desc = max([g[3] + g[1].size[1] - cap for g in glyphs if g[1] is not None] + [0])
    line = cap + 2 * desc

    width = 1024
    x = y = PAD
    row_h = 0
    placed = []
    for g in glyphs:
        w, hh = g[1].size if g[1] is not None else (0, 0)
        if x + w + PAD > width:
            x, y, row_h = PAD, y + row_h + PAD, 0
        placed.append((g, x, y))
        x += w + PAD
        row_h = max(row_h, hh)
    sheet = Image.new("L", (width, y + row_h + PAD), 0)
    for (ch, im, xo, top, adv), gx, gy in placed:
        if im is not None:
            sheet.paste(im, (gx, gy))
    sheet.save(os.path.join(out_dir, name + ".png"))

    lines = [
        f'info face="{name}" size={cap} bold=1 italic=0 charset="" unicode=1 '
        f'stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing={PAD},{PAD} outline=0',
        f"common lineHeight={line} base={cap + desc} scaleW={width} scaleH={sheet.size[1]} pages=1 packed=0 "
        f"alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0",
        f'page id=0 file="{name}.png"',
        f"chars count={len(placed)}",
    ]
    for (ch, im, xo, top, adv), gx, gy in placed:
        w, hh = im.size if im is not None else (0, 0)
        lines.append(f"char id={ord(ch)} x={gx} y={gy} width={w} height={hh} "
                     f"xoffset={xo} yoffset={max(desc + top, 0)} xadvance={adv} page=0 chnl=15")
    with open(os.path.join(out_dir, name + ".fnt"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    return cap


def preview(path, cap=60):
    """A sheet of both styles, large, for checking the shapes."""
    import tempfile
    rows = [("time", "0123456789:", TIME), ("figures", "0123456789%°-.:/ ADEFHIMNOPRSTUW", figures(1.0, 0.62, 0.18))]
    out = Image.new("L", (1400, 30 + len(rows) * (cap + 40)), 0)
    y = 20
    with tempfile.TemporaryDirectory() as tmp:
        for name, chars, st in rows:
            build(tmp, "p", cap, chars, "time" if st is TIME else st)
            sheet = Image.open(os.path.join(tmp, "p.png"))
            glyph = {}
            for ln in open(os.path.join(tmp, "p.fnt")):
                if ln.startswith("char "):
                    g = {kk: int(v) for kk, v in (kv.split("=") for kv in ln.split()[1:])}
                    glyph[chr(g["id"])] = g
            x = 20
            for ch in chars:
                g = glyph.get(ch)
                if g is None:
                    continue
                im = sheet.crop((g["x"], g["y"], g["x"] + g["width"], g["y"] + g["height"]))
                out.paste(im, (x + g["xoffset"], y + g["yoffset"]))
                x += g["xadvance"]
            y += cap + 40
    out.save(path)


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1 and sys.argv[1] == "--preview":
        preview(sys.argv[2] if len(sys.argv) > 2 else "square_preview.png")
    else:
        out = sys.argv[1] if len(sys.argv) > 1 else "."
        build(out, "hours", 91)
        print("wrote", os.path.join(out, "hours.png"))


# ---------------------------------------------------------------- the time from a real font

def build_from_ttf(out_dir, name, cap_px, chars, ttf, embolden=0.05):
    """The time from a real typeface (Michroma, the free Microgramma: the
    extended square face closest to Garmin's own time font on the fēnix),
    made as heavy as Garmin's: drawn at (1 - 2 * embolden) of the cap, then
    thickened by embolden x cap on every edge, so the figures fill the cap with
    strokes about 0.21 of it. Spaced as Garmin's face is (TIME.gap between
    figures, COLON_GAP either side of the colon, both as fractions of a 91 px
    cap), measured on the figures' ink. Returns the cap."""
    from PIL import ImageFont
    k = cap_px / TIME.C
    gap = TIME.gap * k
    colon_gap = COLON_GAP * k
    body = cap_px * (1 - 2 * embolden) * SS
    probe = ImageFont.truetype(ttf, 1000)
    l, t, r, b = probe.getbbox("0", anchor="ls")
    font = ImageFont.truetype(ttf, max(1, round(1000 * body / (b - t))))
    grow = int(round(embolden * cap_px * SS))
    cap_ss = cap_px * SS
    glyphs = []
    for ch in chars:
        bl, bt, br, bb = font.getbbox(ch, anchor="ls", stroke_width=grow)
        pad = 4 * SS
        w, h = br - bl + 2 * pad, bb - bt + 2 * pad
        big = Image.new("L", (w, h), 0)
        ImageDraw.Draw(big).text((pad - bl, pad - bt), ch, font=font, fill=255, anchor="ls",
                                 stroke_width=grow, stroke_fill=255)
        # the baseline sits `grow` below the drawn glyph's base: the cap runs
        # from the baseline + grow up cap_ss
        base_y = pad - bt + grow
        top_y = base_y - cap_ss
        # pad the canvas to whole final pixels from the cap line, then reduce
        off = top_y % SS
        canvas = Image.new("L", (w + SS, h + SS), 0)
        canvas.paste(big, (0, SS - off if off else 0))
        top_y += (SS - off) if off else 0
        small = canvas.resize((canvas.size[0] // SS, canvas.size[1] // SS), Image.LANCZOS)
        box = small.point(lambda v: 255 if v > 24 else 0).getbbox()
        if box is None:
            continue
        x0, y0, x1, y1 = box
        ink_w = x1 - x0
        top = y0 - top_y // SS
        if ch == ":":
            lead, adv = round(colon_gap - gap), round(colon_gap - gap + ink_w + colon_gap)
        else:
            lead, adv = 0, round(ink_w + gap)
        glyphs.append((ch, small.crop(box), lead, top, adv))
    return _write(out_dir, name, cap_px, glyphs)


def _write(out_dir, name, cap_px, glyphs):
    """A BMFont .fnt / .png from (char, mask, xoffset, top below the cap line, advance)."""
    cap = round(cap_px)
    desc = max([g[3] + g[1].size[1] - cap for g in glyphs] + [0])
    over = max([-g[3] for g in glyphs] + [0])
    room = max(desc, over)
    line = cap + 2 * room
    width = 1024
    x = y = PAD
    row_h = 0
    placed = []
    for g in glyphs:
        w, hh = g[1].size
        if x + w + PAD > width:
            x, y, row_h = PAD, y + row_h + PAD, 0
        placed.append((g, x, y))
        x += w + PAD
        row_h = max(row_h, hh)
    sheet = Image.new("L", (width, y + row_h + PAD), 0)
    for (ch, im, xo, top, adv), gx, gy in placed:
        sheet.paste(im, (gx, gy))
    sheet.save(os.path.join(out_dir, name + ".png"))
    lines = [
        f'info face="{name}" size={cap} bold=1 italic=0 charset="" unicode=1 '
        f'stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing={PAD},{PAD} outline=0',
        f"common lineHeight={line} base={cap + room} scaleW={width} scaleH={sheet.size[1]} pages=1 packed=0 "
        f"alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0",
        f'page id=0 file="{name}.png"',
        f"chars count={len(placed)}",
    ]
    for (ch, im, xo, top, adv), gx, gy in placed:
        lines.append(f"char id={ord(ch)} x={gx} y={gy} width={im.size[0]} height={im.size[1]} "
                     f"xoffset={xo} yoffset={room + top} xadvance={adv} page=0 chnl=15")
    with open(os.path.join(out_dir, name + ".fnt"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    return cap
