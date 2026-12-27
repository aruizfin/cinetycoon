"""Draws ../preview.jpg: every rendered icon and every stretchable part with
its name, from the pages the game uploads. python preview.py [OUT.jpg]"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ICONS = os.path.normpath(os.path.join(HERE, "../../icons/atlas"))
SKIN = os.path.normpath(os.path.join(HERE, "../skin"))
FONTS = os.environ.get("HUD_FONTS", os.path.join(HERE, "fonts"))
BACK, NAME, HEAD = (58, 24, 50), (240, 220, 226), (255, 205, 96)
FIRST_PAGE = 6  # pages 1 to 5 hold the older flat icons
CELL, TILE, COLS = 256, 128, 11
PART, PART_COLS = 176, 8


def lettering(size):
    try:
        font = ImageFont.truetype(os.path.join(FONTS, "Fredoka.ttf"), size)
    except OSError:
        return ImageFont.load_default(size)
    font.set_variation_by_axes([600, 100])  # its weight and width
    return font


def main(out):
    small, big = lettering(15), lettering(30)
    index = json.load(open(os.path.join(ICONS, "index.json")))
    cells = {name: at for name, at in index.items() if at[0] >= FIRST_PAGE}
    pages = {n: Image.open(os.path.join(ICONS, f"icons-{n}.png")).convert("RGBA") for n in {at[0] for at in cells.values()}}
    parts = json.load(open(os.path.join(SKIN, "index.json")))
    skin = Image.open(os.path.join(SKIN, "skin.png")).convert("RGBA")

    pad, line = 20, 24
    rows, part_rows = -(-len(cells) // COLS), -(-len(parts) // PART_COLS)
    width = pad * 2 + COLS * TILE
    step = (width - 2 * pad) // PART_COLS
    height = pad + 44 + rows * (TILE + line) + 60 + part_rows * (PART + line) + pad
    sheet = Image.new("RGB", (width, height), BACK)
    draw = ImageDraw.Draw(sheet)

    def put(picture, name, x, y, w, h):
        scale = min(w / picture.width, h / picture.height, 1)
        picture = picture.resize((max(round(picture.width * scale), 1), max(round(picture.height * scale), 1)), Image.LANCZOS)
        sheet.paste(picture, (round(x + (w - picture.width) / 2), round(y + (h - picture.height) / 2)), picture)
        draw.text((x + w / 2, y + h + line / 2), name, fill=NAME, font=small, anchor="mm")

    y = pad
    draw.text((pad, y), f"{len(cells)} icons", fill=HEAD, font=big)
    y += 44
    for i, (name, (page, col, row)) in enumerate(sorted(cells.items(), key=lambda it: (it[1][0], it[1][2], it[1][1]))):
        picture = pages[page].crop((col * CELL, row * CELL, (col + 1) * CELL, (row + 1) * CELL))
        put(picture, name, pad + i % COLS * TILE, y + i // COLS * (TILE + line), TILE - 8, TILE)
    y += rows * (TILE + line) + 12
    draw.text((pad, y), f"{len(parts)} parts", fill=HEAD, font=big)
    y += 48
    for i, (name, part) in enumerate(sorted(parts.items())):
        px, py, w, h = part["rect"]
        put(skin.crop((px, py, px + w, py + h)), name, pad + i % PART_COLS * step, y + i // PART_COLS * (PART + line), step - 8, PART)
    sheet.save(out, quality=88)
    print(f"[preview] {out} {sheet.size}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.normpath(os.path.join(HERE, "../preview.jpg")))
