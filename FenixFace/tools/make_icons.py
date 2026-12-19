#!/usr/bin/env python3
"""Draw each face's icon: the on-watch launcher icon and the store icon.

    python3 tools/make_icons.py

Writes <face>/resources/drawables/launcher_icon.png (65 px, the size most
supported watches use; the compiler rescales for the rest) and
store/<face>/icon.png (512 px). Drawn at 8x and downsampled for smooth edges.
"""
import os

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SS = 8  # supersampling


def draw_icon(size, accent, motif):
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pad = S * 0.02
    d.ellipse([pad, pad, S - pad, S - pad], fill=(0, 0, 0, 255))

    # Arc along the top edge, like the battery arc on the face
    w = S * 0.07
    box = [pad + w, pad + w, S - pad - w, S - pad - w]
    d.arc(box, start=200, end=340, fill=(34, 39, 45, 255), width=int(w))
    d.arc(box, start=200, end=300, fill=accent, width=int(w))

    white = (245, 246, 247, 255)
    if motif == "alpine":
        # Two peaks, the front one with a snow cap
        d.polygon([(S * .14, S * .74), (S * .40, S * .36), (S * .62, S * .74)], fill=tuple(int(c * .55) for c in accent[:3]) + (255,))
        d.polygon([(S * .34, S * .74), (S * .60, S * .30), (S * .86, S * .74)], fill=accent)
        d.polygon([(S * .60, S * .30), (S * .53, S * .42), (S * .57, S * .40), (S * .60, S * .44),
                   (S * .63, S * .40), (S * .67, S * .42)], fill=white)
    elif motif == "summit":
        # Stacked bars, like the time block between two gauges
        for i, (x0, x1) in enumerate([(S * .30, S * .70), (S * .30, S * .70)]):
            y0 = S * (.34 + i * .20)
            d.rounded_rectangle([x0, y0, x1, y0 + S * .14], radius=S * .03, fill=white if i == 0 else accent)
        for gx in (S * .20, S * .80):
            for k in range(5):
                y0 = S * (.66 - k * .07)
                d.rounded_rectangle([gx - S * .025, y0, gx + S * .025, y0 + S * .045], radius=S * .01,
                                    fill=accent if k < 3 else (34, 39, 45, 255))
    elif motif == "strata":
        # Bands stepping out to the widest, like the sliced dial
        for i, half in enumerate((.17, .25, .31)):
            y0 = S * (.30 + i * .105)
            d.rounded_rectangle([S * (.5 - half), y0, S * (.5 + half), y0 + S * .07], radius=S * .02,
                                fill=accent if i == 2 else (58, 66, 75, 255))
        d.rounded_rectangle([S * .17, S * .63, S * .83, S * .78], radius=S * .04, fill=white)
    elif motif == "massif":
        # Two heavy blocks either side of a split bar: the wide time
        d.rounded_rectangle([S * .17, S * .36, S * .46, S * .72], radius=S * .04, fill=white)
        d.rounded_rectangle([S * .54, S * .36, S * .83, S * .72], radius=S * .04, fill=accent)
        d.rounded_rectangle([S * .488, S * .40, S * .512, S * .52], radius=S * .01, fill=(90, 98, 108, 255))
        d.rounded_rectangle([S * .488, S * .56, S * .512, S * .68], radius=S * .01, fill=(90, 98, 108, 255))
    elif motif == "meridian":
        # Hour and minute hands over a hub
        import math
        cx = cy = S * .5 + S * .04
        for ang, length, width, col in ((305, .21, .075, white), (60, .30, .055, white)):
            a = math.radians(ang)
            ex, ey = cx + S * length * math.sin(a), cy - S * length * math.cos(a)
            d.line([(cx, cy), (ex, ey)], fill=col, width=int(S * width))
            r = S * width / 2
            d.ellipse([ex - r, ey - r, ex + r, ey + r], fill=col)
        d.ellipse([cx - S * .06, cy - S * .06, cx + S * .06, cy + S * .06], fill=accent)
        d.ellipse([cx - S * .025, cy - S * .025, cx + S * .025, cy + S * .025], fill=(0, 0, 0, 255))
    elif motif == "crest":
        # The two-tone time: hours in the accent, minutes white, a colon between
        d.rounded_rectangle([S * .15, S * .40, S * .45, S * .70], radius=S * .045, fill=accent)
        d.rounded_rectangle([S * .55, S * .40, S * .85, S * .70], radius=S * .045, fill=white)
        for cy in (.49, .61):
            r = S * .028
            d.ellipse([S * .5 - r, S * cy - r, S * .5 + r, S * cy + r], fill=white)
    else:
        # A ridge line over a horizon
        lw = int(S * .055)
        pts = [(S * .16, S * .66), (S * .32, S * .44), (S * .44, S * .56), (S * .60, S * .32), (S * .84, S * .66)]
        d.line(pts, fill=accent, width=lw, joint="curve")
        for p in (pts[0], pts[-1]):
            d.ellipse([p[0] - lw / 2, p[1] - lw / 2, p[0] + lw / 2, p[1] + lw / 2], fill=accent)
        d.line([(S * .18, S * .76), (S * .82, S * .76)], fill=white, width=int(S * .035))
    return img.resize((size, size), Image.LANCZOS)


FACES = {
    "alpine": (143, 181, 163, 255),   # sage
    "ridge": (127, 184, 224, 255),    # glacier
    "summit": (181, 224, 97, 255),    # lime
    "massif": (181, 224, 97, 255),
    "meridian": (181, 224, 97, 255),
    "crest": (181, 224, 97, 255),
}


def main():
    for face, accent in FACES.items():
        launcher = draw_icon(65, accent, face)
        launcher.save(os.path.join(ROOT, face, "resources", "drawables", "launcher_icon.png"))
        os.makedirs(os.path.join(ROOT, "store", face), exist_ok=True)
        draw_icon(512, accent, face).save(os.path.join(ROOT, "store", face, "icon.png"))
        print(f"{face}: launcher 65px, store 512px")


if __name__ == "__main__":
    main()
