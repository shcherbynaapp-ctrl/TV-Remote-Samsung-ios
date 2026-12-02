#!/usr/bin/env python3
"""Makes the framed App Store screenshots (iPhone 6.9", 1320x2868).

For every App Store language in appstore/screenshots/headlines.json it takes
the raw simulator screens of that language's app UI, puts each one into the
green screen of appstore/screenshots/template-iphone.png and writes the
headline above the phone: first line white, second line in a cyan-to-magenta
gradient, both with a soft neon glow.

The app screen keeps its proportions: it is scaled to the height of the green
area, centred, and the few pixels left at the sides are filled by repeating
the screen's own edge columns (dark background), so nothing is stretched or cut.

Usage: compose_screenshots.py RAW_DIR OUT_DIR [locale ...]
  RAW_DIR/<ui language>/<n>_<scene>.png   raw screens from the simulator
  OUT_DIR/<locale>/<n>.png               result
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
SIZE = (1320, 2868)
BG = (5, 6, 10)            # #05060A
CYAN = (0, 229, 255)       # #00E5FF
MAGENTA = (255, 43, 214)   # #FF2BD6

INTER = "/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf"
NOTO = "/usr/share/fonts/truetype/noto/NotoSans{}-Bold.ttf"
CJK = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
# script -> (font file, index inside a .ttc, right-to-left)
FONTS = {
    "latin": (INTER, 0, False),
    "cjk-jp": (CJK, 0, False), "cjk-kr": (CJK, 1, False), "cjk-sc": (CJK, 2, False), "cjk-tc": (CJK, 3, False),
    "arabic": (NOTO.format("Arabic"), 0, True), "hebrew": (NOTO.format("Hebrew"), 0, True),
    "thai": (NOTO.format("Thai"), 0, False), "devanagari": (NOTO.format("Devanagari"), 0, False),
    "bengali": (NOTO.format("Bengali"), 0, False), "gujarati": (NOTO.format("Gujarati"), 0, False),
    "kannada": (NOTO.format("Kannada"), 0, False), "malayalam": (NOTO.format("Malayalam"), 0, False),
    "gurmukhi": (NOTO.format("Gurmukhi"), 0, False), "tamil": (NOTO.format("Tamil"), 0, False),
    "telugu": (NOTO.format("Telugu"), 0, False),
    # Ubuntu's Noto Sans Oriya places some vowel signs wrongly; Lohit Odia shapes them right.
    "oriya": ("/usr/share/fonts/truetype/lohit-oriya/Lohit-Odia.ttf", 0, False),
}
_glyphs = {}


def has_glyph(path, index, ch):
    if (path, index) not in _glyphs:
        from fontTools.ttLib import TTFont
        _glyphs[(path, index)] = set(TTFont(path, fontNumber=index).getBestCmap())
    return ord(ch) in _glyphs[(path, index)]


def pieces(line, script):
    """Splits a line into runs that use the script's font or Inter (for Latin words
    like "iPhone" inside other scripts). Spaces and punctuation stay with the run
    before them."""
    path, index, _ = FONTS[script]
    out = []
    for ch in line:
        own = has_glyph(path, index, ch) if script != "latin" else True
        if not ch.isalnum() and out:
            out[-1][1] += ch
            continue
        if out and out[-1][0] == own:
            out[-1][1] += ch
        else:
            out.append([own, ch])
    return out


def draw_line(text, script, size):
    """Renders one headline line as a white mask (L image) at the given font size."""
    path, index, rtl = FONTS[script]
    runs = []
    for own, chunk in pieces(text, script):
        font = ImageFont.truetype(path if own else INTER, size, index=index if own else 0)
        direction = "rtl" if (rtl and own) else "ltr"
        box = font.getbbox(chunk, direction=direction)
        runs.append((chunk, font, direction, box))
    if rtl:
        runs.reverse()
    ascent = max(f.getmetrics()[0] for _, f, _, _ in runs)
    descent = max(f.getmetrics()[1] for _, f, _, _ in runs)
    width = sum(b[2] for _, _, _, b in runs)
    pad = size // 2
    img = Image.new("L", (int(width) + 2 * pad, ascent + descent + 2 * pad), 0)
    d = ImageDraw.Draw(img)
    x = pad
    for chunk, font, direction, box in runs:
        d.text((x, pad + ascent - font.getmetrics()[0]), chunk, font=font, fill=255, direction=direction)
        x += box[2]
    bbox = img.getbbox()
    return img.crop(bbox) if bbox else img


def headline(canvas, title, script, area_bottom):
    """Draws the 1–2 line headline centred in the band above the phone."""
    W = canvas.width
    lines = title.split("|")
    max_w, max_h = W * 0.86, area_bottom * 0.62
    size = 128
    while True:
        masks = [draw_line(l, script, size) for l in lines]
        gap = int(size * 0.28)
        total = sum(m.height for m in masks) + gap * (len(masks) - 1)
        if (max(m.width for m in masks) <= max_w and total <= max_h) or size <= 56:
            break
        size -= 4
    y = int((area_bottom - total) / 2 + area_bottom * 0.04)
    layer = Image.new("RGB", canvas.size, (0, 0, 0))
    alpha = Image.new("L", canvas.size, 0)
    for i, m in enumerate(masks):
        x = (W - m.width) // 2
        if i == 0:
            fill = Image.new("RGB", m.size, (255, 255, 255))
        else:
            t = np.linspace(0, 1, m.width)[None, :, None]
            grad = (np.array(CYAN) * (1 - t) + np.array(MAGENTA) * t).repeat(m.height, axis=0)
            fill = Image.fromarray(grad.astype("uint8"), "RGB")
        layer.paste(fill, (x, y), m)
        alpha.paste(m, (x, y), m)
        y += m.height + gap
    # Neon glow: a blurred copy of the coloured text under the sharp text.
    glow = Image.composite(layer, Image.new("RGB", canvas.size, (0, 0, 0)), alpha).filter(ImageFilter.GaussianBlur(18))
    canvas.paste(ImageChops.add(canvas, ImageChops.multiply(glow, Image.new("RGB", canvas.size, (150, 150, 150)))))
    canvas.paste(layer, (0, 0), alpha)


class Frame:
    def __init__(self, template_path):
        W, H = SIZE
        t = Image.open(template_path).convert("RGB")
        t = t.resize((W, round(t.height * W / t.width)), Image.LANCZOS)
        if t.height >= H:
            t = t.crop((0, t.height - H, W, t.height))
        else:
            c = Image.new("RGB", SIZE, BG)
            c.paste(t, (0, H - t.height))
            t = c
        a = np.asarray(t).astype(int)
        green = (a[:, :, 1] > 170) & (a[:, :, 0] < 120) & (a[:, :, 2] < 120)
        ys, xs = np.where(green)
        self.box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
        # Grow the mask a little so no green fringe is left at the rounded corners.
        self.mask = Image.fromarray((green * 255).astype("uint8")).filter(ImageFilter.MaxFilter(5)) \
            .filter(ImageFilter.GaussianBlur(1))
        # Paint the green out of the template itself too, so any leftover edge pixel is dark.
        a = np.asarray(t).copy()
        a[green] = BG
        self.bg = Image.fromarray(a)

    def screen(self, ui):
        x0, y0, x1, y1 = self.box
        w, h = x1 - x0, y1 - y0
        k = h / ui.height
        sw = round(ui.width * k)
        if sw > w:          # wider than the hole: fit the width instead (never crop, never stretch)
            k = w / ui.width
            sw, sh = w, round(ui.height * k)
        else:
            sh = h
        scaled = np.asarray(ui.convert("RGB").resize((sw, sh), Image.LANCZOS))
        left = (w - sw) // 2
        top = (h - sh) // 2
        # Repeat the edge pixels outward to fill the small leftover margin.
        out = np.pad(scaled, ((top, h - sh - top), (left, w - sw - left), (0, 0)), mode="edge")
        return Image.fromarray(out)

    def compose(self, ui, title, script):
        out = self.bg.copy()
        layer = Image.new("RGB", SIZE, BG)
        layer.paste(self.screen(ui), self.box[:2])
        out = Image.composite(layer, out, self.mask)
        # The phone's top edge (its neon rim) is where the headline band ends.
        col = np.asarray(out.convert("L"))[:, SIZE[0] // 2]
        rim = int(np.argmax(col > 70))
        headline(out, title, script, min(rim, self.box[1]) - 20)
        return out


def main():
    raw, dest = sys.argv[1], sys.argv[2]
    only = set(sys.argv[3:])
    cfg = json.load(open(os.path.join(ROOT, "appstore", "screenshots", "headlines.json"), encoding="utf-8"))
    frame = Frame(os.path.join(ROOT, "appstore", "screenshots", "template-iphone.png"))
    scenes = cfg["scenes"]
    made = 0
    for s in cfg["sets"]:
        code = s["codes"][0]
        if only and code not in only:
            continue
        os.makedirs(os.path.join(dest, code), exist_ok=True)
        for n, (scene, title) in enumerate(zip(scenes, s["titles"]), 1):
            src = os.path.join(raw, s["ui"], f"{n}_{scene}.png")
            if not os.path.exists(src):
                src = os.path.join(raw, "en", f"{n}_{scene}.png")
            img = frame.compose(Image.open(src), title, s["font"])
            img.save(os.path.join(dest, code, f"{n}.png"), optimize=True)
            made += 1
        print(f"✓ {code}")
    print(f"{made} screenshots in {dest}")


if __name__ == "__main__":
    main()
