"""Draws art/icons/preview.jpg: every icon in the atlas, in atlas order, on
the Marquee Night purple, with its name under it.

Usage, from the repo root (after pack.py):
    python3 art/icons/tools/preview.py art/icons/atlas art/icons/preview.jpg

Fonts: Luckiest Guy (title) and Fredoka (names) from Google Fonts in
art/icons/tools/fonts/: LuckiestGuy-Regular.ttf, and FredokaOne-Regular.ttf
or the newer variable Fredoka.ttf (drawn SemiBold); without either the names
use Luckiest Guy.
"""

import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

CELL = 256  # atlas cell
COLUMNS = 10
BOX = 114  # one icon's box
GAP = 10
ICON = 88
MARGIN = 14
TITLE = 50
BACK = (36, 21, 84)
BOX_TOP = (78, 42, 150)
BOX_BOTTOM = (58, 31, 118)
INK = (30, 11, 51)
GOLD = (255, 210, 63)

FONTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fonts")


def title_font(size):
    return ImageFont.truetype(os.path.join(FONTS, "LuckiestGuy-Regular.ttf"), size)


def name_font(size):
    one = os.path.join(FONTS, "FredokaOne-Regular.ttf")
    if os.path.exists(one):
        return ImageFont.truetype(one, size)
    variable = os.path.join(FONTS, "Fredoka.ttf")
    if os.path.exists(variable):
        face = ImageFont.truetype(variable, size)
        face.set_variation_by_name("SemiBold")
        return face
    return title_font(size)


def box_image():
    """The rounded purple box with a plum outline, as one RGBA image."""
    face = Image.new("RGBA", (BOX, BOX))
    pixels = face.load()
    for y in range(BOX):
        t = y / (BOX - 1)
        colour = tuple(round(a + (b - a) * t) for a, b in zip(BOX_TOP, BOX_BOTTOM)) + (255,)
        for x in range(BOX):
            pixels[x, y] = colour
    mask = Image.new("L", (BOX, BOX), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, BOX - 1, BOX - 1), radius=16, fill=255)
    out = Image.new("RGBA", (BOX, BOX), (0, 0, 0, 0))
    out.paste(face, (0, 0), mask)
    ImageDraw.Draw(out).rounded_rectangle((0, 0, BOX - 1, BOX - 1), radius=16, outline=INK, width=3)
    return out


def main(atlas_dir, out_path):
    with open(os.path.join(atlas_dir, "index.json")) as f:
        index = json.load(f)
    order = sorted(index, key=lambda name: (index[name][0], index[name][2], index[name][1]))
    pages = {}
    rows = (len(order) + COLUMNS - 1) // COLUMNS
    width = MARGIN * 2 + COLUMNS * BOX + (COLUMNS - 1) * GAP
    height = TITLE + MARGIN + rows * BOX + (rows - 1) * GAP + MARGIN
    sheet = Image.new("RGBA", (width, height), BACK + (255,))
    draw = ImageDraw.Draw(sheet)
    title = f"CINEMA TYCOON ICONS ({len(order)}), ART/ICONS/ATLAS"
    draw.text((MARGIN, 10), title, font=title_font(30), fill=GOLD, stroke_width=3, stroke_fill=INK)
    names = name_font(13)
    box = box_image()
    for i, name in enumerate(order):
        page, col, row = index[name]
        if page not in pages:
            pages[page] = Image.open(os.path.join(atlas_dir, f"cinetycoon-icons-{page}.png")).convert("RGBA")
        icon = pages[page].crop((col * CELL, row * CELL, (col + 1) * CELL, (row + 1) * CELL))
        icon = icon.resize((ICON, ICON), Image.LANCZOS)
        x = MARGIN + (i % COLUMNS) * (BOX + GAP)
        y = TITLE + MARGIN + (i // COLUMNS) * (BOX + GAP)
        sheet.alpha_composite(box, (x, y))
        sheet.alpha_composite(icon, (x + (BOX - ICON) // 2, y + 4))
        draw.text((x + BOX / 2, y + BOX - 12), name, font=names, fill=(255, 255, 255), anchor="mm")
    sheet.convert("RGB").save(out_path, quality=88)
    print(f"{len(order)} icons in {out_path}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
