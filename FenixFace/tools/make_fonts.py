#!/usr/bin/env python3
"""Generate the faces' Connect IQ bitmap fonts (BMFont text .fnt + grayscale .png).

Renders anti-aliased glyphs from Barlow Semi Condensed (Google Fonts, SIL OFL;
the static files BarlowSemiCondensed-Light/Regular/Medium/SemiBold/Bold/
ExtraBold.ttf in one folder) for every supported screen size, scaled from the
454 px design. 454 px goes in <face>/resources/fonts, other sizes in
<face>/resources-round-NxN/fonts (picked up by monkey.jungle). A variable font
file (e.g. Inter[opsz,wght].ttf) works too.

    pip install Pillow
    python3 tools/make_fonts.py path/to/barlow-folder               # all faces
    python3 tools/make_fonts.py path/to/barlow-folder --face ridge

Each font's line box is the cap height plus equal room above and below for
descenders, so TEXT_JUSTIFY_VCENTER centres digits exactly and commas aren't clipped.
"""
import argparse
import math
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_icon_font  # noqa: E402  (the icon font is built with the text fonts)
import make_square_digits  # noqa: E402  (Titan's square figures)
import make_titan_ticks  # noqa: E402  (Titan's ticks)

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

DIGITS = "0123456789"
TEXT = DIGITS + "ABCDEFGHIJKLMNOPQRSTUVWXYZ" + "abcdefghijklmnopqrstuvwxyz" + "%°:/,.-+ "

# A font the engine loads but the face never draws with: a few tiny digits
STAND_IN = ("Minutes", "minutes", 400, 12, DIGITS, 8)

# Sizes in px on the 454 px screen: (font id, file, weight, size, characters, minimum px)
# A 7th value makes the font outlined: the line thickness in px on the 454 px screen (0 = solid).
# An 8th value widens the glyphs by that factor (1.12 = 12% wider), for digits that
# need to fill more width than the semi-condensed design does.
FACES = {
    "alpine": [("Hours", "hours", 800, 150, DIGITS, 44), ("Minutes", "minutes", 300, 150, DIGITS, 44),
               ("Data", "data", 600, 36, TEXT, 17), ("Small", "small", 700, 28, TEXT, 14)],
    # Ridge draws the whole time ("03:44") in one medium weight; Minutes is only kept
    # because the shared engine loads it.
    "ridge": [("Hours", "hours", 500, 118, DIGITS + ":", 38), ("Minutes", "minutes", 500, 118, DIGITS, 38),
              ("Data", "data", 600, 36, TEXT, 17), ("Small", "small", 700, 28, TEXT, 14)],
    # Summit stacks hours over minutes, both big and bold. "Hours" holds the outlined
    # digits and "Minutes" the solid ones; the face picks either for each line.
    # "Thin" is the light digits of one time style, loaded only when it's chosen.
    "summit": [("Hours", "hours", 700, 120, DIGITS, 44, 4.5), ("Minutes", "minutes", 700, 120, DIGITS, 44),
               ("Data", "data", 600, 34, TEXT, 16), ("Small", "small", 500, 24, TEXT, 13),
               ("Thin", "thin", 300, 120, DIGITS, 44)],
    # The round-dial faces. The shared engine always loads Hours and Minutes, so a
    # face that needs only one big font (or none) gets a tiny stand-in for the rest.
    # Massif: very large bold digits, widened 12% so two pairs fill the dial's width.
    "massif": [("Hours", "hours", 700, 148, DIGITS, 56, 0, 1.12), STAND_IN,
               ("Data", "data", 600, 36, TEXT, 17), ("Small", "small", 700, 28, TEXT, 14),
               ("Tiny", "tiny", 700, 21, TEXT, 11)],
    # Meridian tells the time with hands: no big digits at all.
    "meridian": [("Hours", "hours", 400, 12, DIGITS, 8), STAND_IN,
                 ("Data", "data", 600, 36, TEXT, 17), ("Small", "small", 700, 28, TEXT, 14),
                 ("Tiny", "tiny", 700, 21, TEXT, 11)],
    # Crest: a large one-line time in semibold; gauge values in semibold,
    # the readouts beside the time and the heart rate a size down ("Minutes"),
    # labels in small capitals.
    "crest": [("Hours", "hours", 600, 130, DIGITS + ":", 48), ("Minutes", "minutes", 700, 32, TEXT, 16),
              ("Data", "data", 600, 38, TEXT, 17), ("Small", "small", 700, 28, TEXT, 14),
              ("Tiny", "tiny", 700, 20, TEXT, 11)],
    # Titan, matched to Garmin's Iron Grid face: the time in Michroma (the free
    # Microgramma, closest to Garmin's time font; tools/fonts/michroma, SIL OFL)
    # made as heavy as Garmin's, the text in Garmin's own Bionic, all sized by
    # CAP height here (the reference's on the 466 px screen:
    # values 20 px, date 22, the weather ring's value 26, the bottom line 15), each
    # with its width and stroke as fractions of the cap.
    "titan": [("Hours", "hours", {"time_ttf": "michroma/Michroma-Regular.ttf", "embolden": 0.05}, 80.4, DIGITS + ":", 40), STAND_IN,
              # the values, date, ring and bottom line in Garmin's own Bionic, as on
              # Garmin's faces (the font file the Connect IQ SDK installs)
              ("Data", "data", {"ttf": "Bionic_Bold"}, 19.5, TEXT, 12),
              ("Small", "small", {"ttf": "Bionic_Bold"}, 14.6, TEXT, 9),
              ("Tiny", "tiny", 700, 20, TEXT, 11),
              ("Date", "date", {"ttf": "Bionic_Bold"}, 21.4, TEXT, 12),
              ("Ring", "ring", {"ttf": "Bionic_Bold"}, 25.5, TEXT, 16),
              # AM / PM, small under the minutes (11 px cap)
              ("Ampm", "ampm", {"ttf": "Bionic_Bold"}, 10.7, "AMP", 8)],
}

# Faces built for only some screens (Titan: the fēnix 9 Pro 51mm's 466 px)
ONLY_SIZES = {"titan": [466]}

# Static font files are picked by weight from the folder given on the command line
WEIGHT_NAMES = {300: "Light", 400: "Regular", 500: "Medium", 600: "SemiBold", 700: "Bold", 800: "ExtraBold"}

PAD = 2

# Garmin's fonts, as the Connect IQ SDK Manager installs them
SDK_FONTS = os.path.expanduser("~/Library/Application Support/Garmin/ConnectIQ/Fonts")


def screen_sizes():
    out = subprocess.run([sys.executable, "-I", os.path.join(ROOT, "tools", "devices.py"), "--sizes"],
                         capture_output=True, text=True, check=True).stdout
    return [int(s) for s in out.split()]


def load_font(path, weight, size):
    if os.path.isdir(path):
        # nearest available weight, e.g. "...-SemiBold.ttf"
        for w in sorted(WEIGHT_NAMES, key=lambda w: abs(w - weight)):
            hits = [f for f in os.listdir(path) if f.endswith(f"-{WEIGHT_NAMES[w]}.ttf")]
            if hits:
                return ImageFont.truetype(os.path.join(path, hits[0]), size)
        raise SystemExit(f"no font file for weight {weight} in {path}")
    font = ImageFont.truetype(path, size)
    try:
        axes = font.get_variation_axes()
    except Exception:
        return font  # static font: use as-is
    values = []
    for axis in axes:
        name = axis["name"]
        name = (name.decode() if isinstance(name, bytes) else str(name)).lower()
        if "weight" in name:
            v = weight
        elif "optical" in name:
            v = size
        else:
            v = axis["default"]
        values.append(max(axis["minimum"], min(axis["maximum"], v)))
    font.set_variation_by_axes(values)
    return font


def build(out_dir, name, font, size, chars, outline=0.0, stretch=1.0):
    """outline > 0 draws only the glyphs' contour, as a line that many px thick
    centred on the edge of the solid glyph (so it sits where the solid one would)."""
    stroke = outline / 2.0
    glyphs = []
    masks = {}
    for ch in chars:
        if stroke > 0:
            # FreeType strokes the contour; the mask is the line alone, cropped to its ink
            core, (ox, oy) = font.getmask2(ch, mode="L", stroke_width=stroke, anchor="ls")
            mask = Image.frombytes("L", core.size, bytes(core))
            box = mask.getbbox()
            if box is None:
                glyphs.append((ch, 0, 0, 0, 0, font.getlength(ch)))
                continue
            masks[ch] = mask.crop(box)
            glyphs.append((ch, ox + box[0], oy + box[1], box[2] - box[0], box[3] - box[1], font.getlength(ch)))
            continue
        l, t, r, b = font.getbbox(ch, anchor="ls")  # relative to the baseline
        if stretch != 1.0 and r > l and b > t:
            # render the glyph on its own, then widen it
            tmp = Image.new("L", (r - l, b - t), 0)
            ImageDraw.Draw(tmp).text((-l, -t), ch, font=font, fill=255, anchor="ls")
            w2 = max(1, round((r - l) * stretch))
            masks[ch] = tmp.resize((w2, b - t), Image.LANCZOS)
            glyphs.append((ch, round(l * stretch), t, w2, b - t, font.getlength(ch) * stretch))
            continue
        glyphs.append((ch, l, t, max(r - l, 0), max(b - t, 0), font.getlength(ch)))

    cap = max(-t for ch, l, t, w, h, adv in glyphs if ch.strip())
    # Room for descenders (comma, p, g...), added both below AND above the caps so
    # TEXT_JUSTIFY_VCENTER still centres the digits exactly. Without it the watch
    # clips everything below the baseline: "8,432" shows as "8.432".
    desc = max([t + h for ch, l, t, w, h, adv in glyphs if ch.strip()] + [0])
    if stroke > 0:
        # Line box from the solid glyphs plus the same room for the line above and
        # below, so outlined and solid digits centre on exactly the same spot
        solid = [font.getbbox(ch, anchor="ls") for ch in chars if ch.strip()]
        cap = max(-t for l, t, r, b in solid)
        desc = max([b for l, t, r, b in solid] + [0]) + math.ceil(stroke)
    line = cap + 2 * desc
    # Outlined glyphs are wider by the line on each side; space them out by the
    # same amount so neighbouring outlines ("10") don't run into each other
    pad = round(stroke)

    width = 1024 if size > 60 else 256
    x = y = PAD
    row_h = 0
    placed = []
    for g in glyphs:
        w, h = g[3], g[4]
        if x + w + PAD > width:
            x, y, row_h = PAD, y + row_h + PAD, 0
        placed.append((g, x, y))
        x += w + PAD
        row_h = max(row_h, h)
    height = y + row_h + PAD

    # 8-bit grayscale, white glyphs on black: the format Garmin's resource compiler
    # reads anti-aliasing from (an RGBA image with the edges only in alpha gets
    # flattened to 1-bit, jagged glyphs on the watch).
    img = Image.new("L", (width, height), 0)
    draw = ImageDraw.Draw(img)
    for (ch, l, t, w, h, adv), gx, gy in placed:
        if ch in masks:
            img.paste(masks[ch], (gx, gy))
        elif w and h:
            draw.text((gx - l, gy - t), ch, font=font, fill=255, anchor="ls")
    img.save(os.path.join(out_dir, name + ".png"))

    lines = [
        f'info face="{name}" size={size} bold=0 italic=0 charset="" unicode=1 '
        f'stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing={PAD},{PAD} outline=0',
        f"common lineHeight={line} base={cap + desc} scaleW={width} scaleH={height} pages=1 packed=0 "
        f"alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0",
        f'page id=0 file="{name}.png"',
        f"chars count={len(placed)}",
    ]
    for (ch, l, t, w, h, adv), gx, gy in placed:
        lines.append(
            f"char id={ord(ch)} x={gx} y={gy} width={w} height={h} "
            f"xoffset={max(l + pad, 0)} yoffset={desc + cap + t} xadvance={round(adv) + 2 * pad} page=0 chnl=15"
        )
    with open(os.path.join(out_dir, name + ".fnt"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    return cap


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("ttf", help="folder of Barlow Semi Condensed static .ttf files (or a variable .ttf)")
    ap.add_argument("--face", choices=sorted(FACES), help="only this face (default: all)")
    args = ap.parse_args()

    sizes = screen_sizes()
    for face in ([args.face] if args.face else sorted(FACES)):
        for screen in ONLY_SIZES.get(face, sizes):
            folder = "resources" if screen == 454 else f"resources-round-{screen}x{screen}"
            out_dir = os.path.join(ROOT, face, folder, "fonts")
            os.makedirs(out_dir, exist_ok=True)
            entries = []
            report = []
            for font_id, file_name, weight, base_size, chars, minimum, *rest in FACES[face]:
                px = max(minimum, round(base_size * screen / 454))
                # outlines scale with the glyphs but never get thinner than 2 px
                outline = max(2.0, rest[0] * px / base_size) if rest and rest[0] else 0.0
                stretch = rest[1] if len(rest) > 1 else 1.0
                if isinstance(weight, dict) and "time_ttf" in weight:
                    # the big time from a real typeface, made as heavy as Garmin's and spaced as theirs
                    cap = make_square_digits.build_from_ttf(out_dir, file_name, px, chars,
                                                            os.path.join(ROOT, "tools", "fonts", weight["time_ttf"]),
                                                            weight.get("embolden", 0.05))
                elif isinstance(weight, dict) and "ttf" in weight:
                    # a Garmin font from the SDK, sized by its cap height (px is the cap)
                    path = os.path.join(SDK_FONTS, weight["ttf"] + ".ttf")
                    em = ImageFont.truetype(path, 1000)
                    cap_per_em = -em.getbbox("0", anchor="ls")[1] / 1000.0
                    size = round(px / cap_per_em)
                    cap = build(out_dir, file_name, ImageFont.truetype(path, size), size, chars, 0.0,
                                weight.get("stretch", 1.0))
                elif isinstance(weight, dict):
                    if weight["square"] == "time":
                        cap = make_square_digits.build(out_dir, file_name, px, chars)
                    else:
                        # characters the family doesn't draw come from Barlow at the same cap
                        style = make_square_digits.figures(1.0, weight["width"], weight["stroke"])
                        fb = load_font(args.ttf, 600, round(px / 0.7))
                        cap = make_square_digits.build(out_dir, file_name, px, chars, style, fb)
                else:
                    cap = build(out_dir, file_name, load_font(args.ttf, weight, px), px, chars, outline, stretch)
                entries.append(f'    <font id="{font_id}" filename="{file_name}.fnt" antialias="true"/>')
                report.append(f"{file_name} {px}px/{cap}")
            if face == "titan":
                # the gauge and ring ticks, each a glyph drawn in place (tools/make_titan_ticks.py)
                entry, note = make_titan_ticks.build(out_dir, screen)
                entries.append(entry)
                report.append(note)
            if face in make_icon_font.FACES:
                # the icon fonts, from Material Symbols (tools/make_icon_font.py)
                more, note = make_icon_font.build_all(out_dir, screen, face)
                entries += more
                report.append(note)
            with open(os.path.join(out_dir, "fonts.xml"), "w", encoding="utf-8") as f:
                f.write("<!-- Generated by tools/make_fonts.py -->\n<fonts>\n" + "\n".join(entries) + "\n</fonts>\n")
            print(f"{face:7s} {screen}px: " + ", ".join(report))


if __name__ == "__main__":
    main()
