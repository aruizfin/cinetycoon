"""Packs 240 x 240 icon PNGs into the atlas pages (1024 x 1024, 4 x 4 cells
of 256 px, each icon in the middle of its cell) as art/icons/atlas/index.json
places them: name -> [page, column, row].

Usage, from the repo root (after export.js):
    python3 art/icons/tools/pack.py /tmp/icons-png art/icons/atlas
"""

import json
import os
import sys

from PIL import Image

CELL = 256
ICON = 240


def main(png_dir, atlas_dir):
    with open(os.path.join(atlas_dir, "index.json")) as f:
        index = json.load(f)
    pages = {}
    for name, (page, col, row) in sorted(index.items()):
        sheet = pages.setdefault(page, Image.new("RGBA", (CELL * 4, CELL * 4), (0, 0, 0, 0)))
        icon = Image.open(os.path.join(png_dir, f"{name}.png")).convert("RGBA")
        if icon.size != (ICON, ICON):
            icon = icon.resize((ICON, ICON), Image.LANCZOS)
        pad = (CELL - ICON) // 2
        sheet.alpha_composite(icon, (col * CELL + pad, row * CELL + pad))
    for page, sheet in sorted(pages.items()):
        sheet.save(os.path.join(atlas_dir, f"cinetycoon-icons-{page}.png"), optimize=True)
    print(f"{len(index)} icons on {len(pages)} pages")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
