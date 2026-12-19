#!/usr/bin/env python3
"""Build the faces' icon fonts from Google's Material Symbols (Rounded).

Material Symbols (Apache License 2.0, licenses/MaterialSymbols-Apache-2.0.txt)
is a professionally drawn icon set. Each icon is rendered from the variable
font at 8x size, its hairline overlap seams closed, then scaled down with a
high-quality filter into a Connect IQ bitmap font (BMFont .fnt + 8-bit
grayscale .png). As a font, an icon takes whatever colour the face sets before
drawing it, so per-element colours keep working.

Two fonts per screen size:
  icons    every icon in a BOX px square (the flame's core is its own glyph,
           drawn on top in yellow), plus the battery outline and its fills
  battery  the battery outline and fills again, larger, for the face's bottom

Battery fills: glyphs U+0100 + n (n = 0..20) fill the battery's interior to
n * 5 %, with a clear gap inside the outline; the face draws the outline in
one colour and the fill in the level colour on top.

Every glyph has the same square box (line height and advance), so
drawText(x, y, font, ch, CENTER | VCENTER) centres the icon on (x, y).

    python3 tools/make_icon_font.py                     # every face that uses it
    python3 tools/make_icon_font.py --face ridgeline    # one face
    python3 tools/make_icon_font.py --preview out.png   # a large sheet of every icon

Also called by tools/make_fonts.py for the faces in FACES below.
"""
import argparse
import os
import subprocess
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MATERIAL = os.path.join(ROOT, "tools", "fonts", "material", "MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf")
SS = 8              # supersampling
# Icon boxes in px on the 454 px screen: the shared module picks one from the
# size a face asks for (Icons.font)
SIZES = [("Icons", "icons", 30), ("IconsM", "icons_m", 26), ("IconsS", "icons_s", 22)]
BATTERY_BOX = 40    # the larger battery (Crest's bottom line)
FACES = ["alpine", "ridge", "summit", "massif", "meridian", "crest", "titan"]
BATTERY_FACES = FACES   # every face draws the large filled battery
# Faces outside tools/make_fonts.py (system text fonts) that use only the icon
# fonts, with their screen sizes. This script writes their fonts.xml too.
ICONS_ONLY = {"ridgeline": [260, 280, 466]}
# Box sizes (px on the 454 px screen) for a face whose icons sit beside
# system-font numbers and are sized to match them, filed under the same
# IconsS / IconsM / Icons ids as SIZES
OWN_BOXES = {"ridgeline": (24, 32, 39)}
FILLS = 21          # battery fill steps: 0, 5, ... 100 %

# Material settings: Medium weight, the small optical size (sturdier strokes),
# and a slightly lower grade, as Google advises for light icons on a dark ground
WEIGHT = 500
OPSZ = 24
GRADE = -25


def _codepoints():
    cps = {}
    with open(MATERIAL.replace(".ttf", ".codepoints"), encoding="utf-8") as f:
        for line in f:
            name, cp = line.split()
            cps[name] = int(cp, 16)
    return cps


CPS = None
_FONTS = {}


def _font(size, fill):
    key = (size, fill)
    if key not in _FONTS:
        f = ImageFont.truetype(MATERIAL, size)
        vals = []
        for a in f.get_variation_axes():
            name = a["name"].decode() if isinstance(a["name"], bytes) else str(a["name"])
            vals.append({"fill": fill, "grade": GRADE, "optical size": OPSZ, "weight": WEIGHT}.get(name.lower(), a["default"]))
        f.set_variation_by_axes(vals)
        _FONTS[key] = f
    return _FONTS[key]


def symbol(name, px, fill=1, scale=1.0, dx=0.0, dy=0.0):
    """A Material symbol at SS times px, centred in its square (dx, dy in
    fractions of the box), with its overlap seams closed."""
    global CPS
    if CPS is None:
        CPS = _codepoints()
    S = px * SS
    img = Image.new("L", (S, S), 0)
    font = _font(max(1, round(S * scale)), fill)
    ImageDraw.Draw(img).text((S / 2 + dx * S, S / 2 + dy * S), chr(CPS[name]), font=font, fill=255, anchor="mm")
    # the variable font builds filled shapes from overlapping pieces; at this
    # size their joins leave hairline seams, which a small closing removes
    return img.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))


def holes(img):
    """The enclosed empty parts of a shape (the inside of a battery, the core of a flame)."""
    b = img.point(lambda v: 255 if v > 127 else 0)
    ImageDraw.floodfill(b, (0, 0), 128)
    return b.point(lambda v: 255 if v == 0 else 0)


def shrink(img, px_amount):
    """Erode a shape by px_amount final pixels."""
    k = max(3, int(round(px_amount * SS)) * 2 + 1)
    return img.filter(ImageFilter.MinFilter(k))


def down(img, px):
    return img.resize((px, px), Image.LANCZOS)


# ---------------------------------------------------------------- the icons

def body_battery(px):
    # Garmin's Body Battery figure: a round head over a rounded torso, with
    # Material's lightning bolt cut out of the chest
    S = px * SS
    u = S / 32.0
    img = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(img)
    d.ellipse([12.0 * u, 2.4 * u, 20.0 * u, 10.4 * u], fill=255)
    d.rounded_rectangle([6.4 * u, 12.0 * u, 25.6 * u, 29.4 * u], radius=6.0 * u, fill=255)
    bolt = symbol("bolt", px, scale=0.44, dy=0.165)
    halo = bolt.filter(ImageFilter.MaxFilter(SS // 2 * 2 + 1))
    return ImageChops.subtract(img, halo)


def flame(px):
    return symbol("local_fire_department", px)


def flame_core(px):
    # the flame's inner tongue: the part of the shape not joined to its outline
    shape = symbol("local_fire_department", px).point(lambda v: 255 if v > 127 else 0)
    box = shape.getbbox()
    if box is None:
        return shape
    x0, y0, x1, y1 = box
    seed = None
    for x in range(x0, x1):          # the outline's topmost pixel (the flame's tip)
        if shape.getpixel((x, y0)) == 255:
            seed = (x, y0)
            break
    marked = shape.copy()
    ImageDraw.floodfill(marked, seed, 128)
    return marked.point(lambda v: 255 if v == 255 else 0)


def _split_cloud(px):
    """partly_cloudy_day as (sun, cloud): the cloud is its own piece of the
    shape (lower left), so the two can be drawn in different colours."""
    shape = symbol("partly_cloudy_day", px).point(lambda v: 255 if v > 127 else 0)
    S = shape.size[0]
    marked = shape.copy()
    ImageDraw.floodfill(marked, (int(S * 0.3), int(S * 0.7)), 128)
    cloud = marked.point(lambda v: 255 if v == 128 else 0)
    return ImageChops.subtract(shape, cloud), cloud


def _rain(px):
    """Material's rainy has short stubby drops that read as snow at watch
    size, so: its cloud, lifted a little, over three long slanted streaks.
    Returned as (cloud, streaks) so the streaks can be drawn blue."""
    S = px * SS
    cloud = symbol("cloud", px, scale=0.82, dy=-0.17)
    streaks = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(streaks)
    for x in (0.29, 0.50, 0.71):
        d.line([(S * (x + 0.07), S * 0.64), (S * (x - 0.07), S * 0.97)], fill=255, width=int(S * 0.085))
    return cloud, ImageChops.subtract(streaks, cloud)


def _cut_below(img):
    """(top, bottom) of a shape split at the first empty row under its top
    piece: weather_snowy's cloud and its flakes."""
    w, h = img.size
    px = img.load()
    seen = False
    cut = h
    for y in range(h):
        empty = all(px[x, y] < 64 for x in range(w))
        if not empty:
            seen = True
        elif seen:
            cut = y
            break
    top = img.copy()
    ImageDraw.Draw(top).rectangle([0, cut, w, h], fill=0)
    return top, ImageChops.subtract(img, top)


def _snow(px):
    return _cut_below(symbol("weather_snowy", px))


def battery_outline(px):
    return symbol("battery_android_0", px, fill=0)


def battery_fill(px, n):
    inside = shrink(holes(battery_outline(px)), 1.0)
    box = inside.getbbox()
    if box is None or n == 0:
        return Image.new("L", (px * SS, px * SS), 0)
    x0, y0, x1, y1 = box
    cut = Image.new("L", inside.size, 0)
    ImageDraw.Draw(cut).rectangle([x0, y0, x0 + (x1 - x0) * n / (FILLS - 1), y1], fill=255)
    return ImageChops.multiply(inside, cut)


# Glyph characters, as the face refers to them
ICONS = [
    ("A", lambda p: symbol("favorite", p)),
    ("B", flame),
    ("C", flame_core),
    ("D", lambda p: symbol("notifications", p)),
    ("E", lambda p: symbol("footprint", p)),
    ("F", lambda p: symbol("stairs_2", p)),
    ("G", body_battery),
    ("H", lambda p: symbol("vital_signs", p)),
    ("I", lambda p: symbol("bluetooth", p)),
    ("J", lambda p: symbol("bluetooth_disabled", p)),
    ("K", lambda p: symbol("wb_twilight", p)),
    ("L", lambda p: symbol("clear_day", p)),
    ("M", lambda p: _split_cloud(p)[0]),
    ("g", lambda p: _split_cloud(p)[1]),
    ("N", lambda p: symbol("cloud", p)),
    ("S", lambda p: _rain(p)[0]),
    ("h", lambda p: _rain(p)[1]),
    ("T", lambda p: _snow(p)[0]),
    ("i", lambda p: _snow(p)[1]),
    ("U", lambda p: symbol("thunderstorm", p)),
    ("V", lambda p: symbol("air", p)),
    ("W", lambda p: symbol("foggy", p)),
    ("X", lambda p: symbol("location_on", p)),
    ("Y", lambda p: symbol("bolt", p)),
    ("Z", lambda p: symbol("directions_run", p)),
    ("a", lambda p: symbol("pedal_bike", p)),
    ("b", lambda p: symbol("landscape", p)),
    ("c", lambda p: symbol("calendar_month", p)),
    ("d", lambda p: symbol("trending_up", p)),
    ("e", lambda p: symbol("hourglass_bottom", p)),
]


def battery_glyphs(px):
    out = [(ord("f"), down(battery_outline(px), px)),
           # Crest's large bell, with the notification count drawn inside it
           (ord("D"), down(symbol("notifications", px, scale=1.22), px))]
    for n in range(FILLS):
        out.append((0x100 + n, down(battery_fill(px, n), px)))
    return out


def icon_glyphs(px):
    return [(ord(ch), down(fn(px), px)) for ch, fn in ICONS] + battery_glyphs(px)


PAD = 2


def write_font(out_dir, name, px, glyphs):
    width = 256 if px < 40 else 512
    per_row = (width - PAD) // (px + PAD)
    rows = (len(glyphs) + per_row - 1) // per_row
    height = PAD + rows * (px + PAD)
    sheet = Image.new("L", (width, height), 0)
    lines = [
        f'info face="{name}" size={px} bold=0 italic=0 charset="" unicode=1 '
        f'stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing={PAD},{PAD} outline=0',
        f"common lineHeight={px} base={px} scaleW={width} scaleH={height} pages=1 packed=0 "
        f"alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0",
        f'page id=0 file="{name}.png"',
        f"chars count={len(glyphs)}",
    ]
    for i, (cid, im) in enumerate(glyphs):
        x = PAD + (i % per_row) * (px + PAD)
        y = PAD + (i // per_row) * (px + PAD)
        sheet.paste(im, (x, y))
        lines.append(f"char id={cid} x={x} y={y} width={px} height={px} xoffset=0 yoffset=0 "
                     f"xadvance={px} page=0 chnl=15")
    sheet.save(os.path.join(out_dir, name + ".png"))
    with open(os.path.join(out_dir, name + ".fnt"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    return sheet


def size_for(screen, box=30):
    return max(12, round(box * screen / 454))


def battery_size_for(screen):
    return max(18, round(BATTERY_BOX * screen / 454))


_CACHE = {}


def build_all(out_dir, screen, face):
    """A face's icon fonts for one screen size; returns their fonts.xml entries and a report."""
    entries = []
    sizes = []
    boxes = OWN_BOXES.get(face)
    for i, (font_id, file_name, box) in enumerate(SIZES):
        if boxes:
            box = boxes[len(SIZES) - 1 - i]   # SIZES runs large to small
        px = size_for(screen, box)
        if ("i", px) not in _CACHE:
            _CACHE[("i", px)] = icon_glyphs(px)
        write_font(out_dir, file_name, px, _CACHE[("i", px)])
        entries.append(f'    <font id="{font_id}" filename="{file_name}.fnt" antialias="true"/>')
        sizes.append(str(px))
    note = "icons " + "/".join(sizes) + "px"
    if face in BATTERY_FACES:
        bp = battery_size_for(screen)
        if ("b", bp) not in _CACHE:
            _CACHE[("b", bp)] = battery_glyphs(bp)
        write_font(out_dir, "battery", bp, _CACHE[("b", bp)])
        entries.append('    <font id="Battery" filename="battery.fnt" antialias="true"/>')
        note += f", battery {bp}px"
    return entries, note


def screen_sizes():
    out = subprocess.run([sys.executable, "-I", os.path.join(ROOT, "tools", "devices.py"), "--sizes"],
                         capture_output=True, text=True, check=True).stdout
    return [int(s) for s in out.split()]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--preview", help="write a sheet of every icon to this PNG")
    ap.add_argument("--px", type=int, default=60, help="icon size for --preview")
    ap.add_argument("--face", choices=FACES + sorted(ICONS_ONLY), help="only this face (default: all)")
    args = ap.parse_args()
    if args.preview:
        glyphs = icon_glyphs(args.px)
        cols = 10
        rows = (len(glyphs) + cols - 1) // cols
        sheet = Image.new("L", (cols * (args.px + 8), rows * (args.px + 8)), 0)
        for i, (_, im) in enumerate(glyphs):
            sheet.paste(im, ((i % cols) * (args.px + 8) + 4, (i // cols) * (args.px + 8) + 4))
        sheet.save(args.preview)
        return
    for face, screens in ICONS_ONLY.items():
        if args.face and face != args.face:
            continue
        for screen in screens:
            out_dir = os.path.join(ROOT, face, f"resources-round-{screen}x{screen}", "fonts")
            os.makedirs(out_dir, exist_ok=True)
            entries, note = build_all(out_dir, screen, face)
            with open(os.path.join(out_dir, "fonts.xml"), "w", encoding="utf-8") as f:
                f.write("<!-- Generated by tools/make_icon_font.py -->\n<fonts>\n" + "\n".join(entries) + "\n</fonts>\n")
            print(f"{face} {screen}px: {note}")
    for face in FACES:
        if args.face and face != args.face:
            continue
        for screen in screen_sizes():
            folder = "resources" if screen == 454 else f"resources-round-{screen}x{screen}"
            out_dir = os.path.join(ROOT, face, folder, "fonts")
            os.makedirs(out_dir, exist_ok=True)
            build_all(out_dir, screen, face)
        print(f"{face}: icon fonts for {len(screen_sizes())} screen sizes")


if __name__ == "__main__":
    main()
