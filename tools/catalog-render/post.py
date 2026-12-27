"""catalog-render/post: turns the item renders into card pictures.

    python3 -I tools/catalog-render/post.py <raw dir> <items.json> <art/cards dir> [new-page]

Each render (render.mjs: <id>.png, transparent, any size) is cropped to the
item, scaled into the middle 232 px of a 256 px cell and given the icon
set's dark plum outline (art/icons), so a card picture reads like an icon at
a glance. The cells are packed 4 x 4 into 1024 px pages
(atlas/cinetycoon-cards-N.png), the same layout as the icon atlas, and
atlas/index.json says where each item is and where its picture sits in its
cell: {"id": [page, col, row, x, y, w, h]}, the box in px from the cell's
top-left corner. A card shows only that box (Logic/CardPictures), so a wide
picture such as a row of seats fills the card's width instead of a square.

The index only grows: an item keeps its cell for good (an uploaded page
keeps its id until it changes), and new items take the next free cells, in
the catalog's order. A page that changes is uploaded again (a new id in
Logic/CardPictures.PAGES); with "new-page" the new items start a page of
their own instead, so the pages already uploaded stay as they are. Render
only what is new: a page none of whose items is in <raw dir> is left alone,
and on one that changes the other items keep the pictures they had. Prints the Logic/CardPictures.CELLS lines of every item (a redrawn
picture can change its box). Also writes preview.jpg, every picture on a
card colour, for a quick look. Needs Pillow.
"""

import json
import os
import sys

from PIL import Image, ImageFilter

CELL = 256
GRID = 4
FIT = 232  # px of the cell the item fills, its outline included
OUTLINE = 4  # px of dark plum round the silhouette
PLUM = (30, 11, 51, 255)  # art/icons: OUT = "#1E0B33"
CARD = (250, 244, 228)  # Theme.Colors.cardTop, roughly: the preview's background


SHADOW = 60  # the renders' ground shadow is at most this opaque: it goes


def picture(path):
    image = Image.open(path).convert("RGBA")
    # Drop the soft ground shadow: the icon set has none, and the outline
    # should hug the item.
    alpha = image.getchannel("A").point(lambda a: a if a > SHADOW else 0)
    image.putalpha(alpha)
    box = alpha.getbbox()
    if box is None:
        raise SystemExit(f"{path}: nothing drawn")
    image = image.crop(box)
    inner = FIT - 2 * OUTLINE
    scale = inner / max(image.width, image.height)
    size = (max(1, round(image.width * scale)), max(1, round(image.height * scale)))
    image = image.resize(size, Image.LANCZOS)
    canvas = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    at = ((CELL - size[0]) // 2, (CELL - size[1]) // 2)
    canvas.alpha_composite(image, at)
    alpha = canvas.getchannel("A").point(lambda a: 255 if a > SHADOW else 0)
    grown = alpha.filter(ImageFilter.MaxFilter(2 * OUTLINE + 1))
    outline = Image.new("RGBA", (CELL, CELL), PLUM)
    outline.putalpha(grown.filter(ImageFilter.GaussianBlur(0.6)))
    outline.alpha_composite(canvas)
    return outline


def box(sheet, col, row):
    """The picture's box in its cell: everything drawn, its soft edge too."""
    cell = sheet.crop((col * CELL, row * CELL, (col + 1) * CELL, (row + 1) * CELL))
    found = cell.getchannel("A").getbbox()
    if found is None:
        raise SystemExit(f"cell {col},{row}: nothing drawn")
    x0, y0, x1, y1 = found
    return (x0, y0, x1 - x0, y1 - y0)


def main():
    raw, items_path, out = sys.argv[1], sys.argv[2], sys.argv[3]
    atlas = os.path.join(out, "atlas")
    os.makedirs(atlas, exist_ok=True)
    index_path = os.path.join(atlas, "index.json")
    index = {}
    if os.path.exists(index_path):
        with open(index_path) as f:
            # page, column, row (then the box, worked out again below)
            index = {k: tuple(v[:3]) for k, v in json.load(f).items()}
    with open(items_path) as f:
        ids = [item["id"] for item in json.load(f)]
    drawn = set(index.values())  # the cells that have a picture already
    used = set(drawn)
    slot = 0
    if "new-page" in sys.argv[4:]:
        slot = max((cell[0] for cell in used), default=0) * GRID * GRID
    added = []
    for item_id in ids:
        if item_id in index:
            continue
        added.append(item_id)
        while True:
            page, rest = divmod(slot, GRID * GRID)
            cell = (page + 1, rest % GRID, rest // GRID)
            slot += 1
            if cell not in used:
                break
        index[item_id] = cell
        used.add(cell)
    pages = {}
    for page in sorted({cell[0] for cell in index.values()}):
        here = [(item_id, cell) for item_id, cell in index.items() if cell[0] == page]
        renders = {i: os.path.join(raw, i + ".png") for i, _ in here}
        missing = [i for i, path in renders.items() if not os.path.exists(path)]
        file = os.path.join(atlas, f"cinetycoon-cards-{page}.png")
        if len(missing) == len(here) and os.path.exists(file):
            pages[page] = Image.open(file).convert("RGBA")  # nothing new on it: its file stays
            continue
        before = Image.open(file).convert("RGBA") if os.path.exists(file) else None
        lost = [i for i in missing if before is None or index[i] not in drawn]
        if lost:
            raise SystemExit("no render for " + ", ".join(lost))
        sheet = Image.new("RGBA", (CELL * GRID, CELL * GRID), (0, 0, 0, 0))
        for item_id, (_, col, row) in here:
            at = (col * CELL, row * CELL)
            if item_id in missing:
                sheet.paste(before.crop((*at, at[0] + CELL, at[1] + CELL)), at)  # as it was
            else:
                sheet.alpha_composite(picture(renders[item_id]), at)
        sheet.save(file, optimize=True)
        pages[page] = sheet
    # Page by page, row by row, like the pictures read.
    ordered = dict(sorted(index.items(), key=lambda kv: (kv[1][0], kv[1][2], kv[1][1])))
    boxes = {k: box(pages[page], col, row) for k, (page, col, row) in ordered.items()}
    with open(index_path, "w") as f:
        json.dump({k: list(v) + list(boxes[k]) for k, v in ordered.items()}, f, indent=1)
        f.write("\n")
    # Every picture in catalog order on the card colour.
    cols = 10
    rows = (len(ids) + cols - 1) // cols
    preview = Image.new("RGB", (cols * 128, rows * 128), CARD)
    for n, item_id in enumerate(ids):
        page, col, row = index[item_id]
        tile = pages[page].crop((col * CELL, row * CELL, (col + 1) * CELL, (row + 1) * CELL))
        tile = tile.resize((120, 120), Image.LANCZOS)
        preview.paste(tile, ((n % cols) * 128 + 4, (n // cols) * 128 + 4), tile)
    preview.save(os.path.join(out, "preview.jpg"), quality=88)
    print(f"{len(index)} pictures on {len(pages)} pages in {atlas}")
    # Logic/CardPictures.CELLS, every item (the unit tests check CELLS
    # against index.json); the new ones are last on the list.
    if added:
        print("new: " + ", ".join(added))
    for item_id, (page, col, row) in ordered.items():
        x, y, w, h = boxes[item_id]
        print(f"\t{item_id} = cell({page}, {col}, {row}, {x}, {y}, {w}, {h}),")


if __name__ == "__main__":
    main()
