"""Packs the finished pictures for Roblox (1024 px pages, see ../README.md):

  python pack.py icons FINISHED_DIR   the new icon pages, 4 x 4 cells of 256 px
                                      (art/icons/atlas/icons-6.png to -9.png)
                                      and their lines in art/icons/atlas/index.json
  python pack.py skin PARTS_DIR       the stretchable parts on one page
                                      (art/hud/skin/skin.png and index.json)

index.json is what the game's code is tested against (tests/IconAtlas.spec,
tests/Skin.spec)."""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

HERE = os.path.dirname(os.path.abspath(__file__))
ICONS = os.path.normpath(os.path.join(HERE, "../../icons/atlas"))
SKIN = os.path.normpath(os.path.join(HERE, "../skin"))
PAGE, CELL, GRID = 1024, 256, 4
FIRST_PAGE = 6  # pages 1 to 5 hold the older flat icons
CLEAR = 6  # px kept empty round an icon in its cell, so small sizes don't bleed
PLUM = (30, 6, 34)  # what see-through pixels are made of: no light rims when Roblox shrinks a picture

# The game's name for each icon, and the prop that draws it (same name if None).
PAGES = [
    [
        ("build", None), ("upgrades", None), ("staff", None), ("shop", None),
        ("gear", "settings"), ("cash", None), ("coin", None), ("star", None),
        ("star_off", None), ("check", None), ("close", None), ("arrow", None),
        ("lock", None), ("sparkle", None), ("up", None), ("question", None),
    ],
    [
        ("ticket", "tickets"), ("popcorn", None), ("soda", None), ("hotdog", None),
        ("nachos", None), ("wings", None), ("register", None), ("broom", None),
        ("cutlery", "scoop"), ("award", None), ("photo", None), ("clapper", None),
        ("moon", None), ("speaker", None), ("note", None), ("now_showing", None),
    ],
    [
        ("bell", None), ("seat", None), ("screen", None), ("bricks", None),
        ("tiles", None), ("lamp", None), ("plant", None), ("palette", None),
        ("pin", None), ("box", None), ("undo", None), ("turnLeft", None),
        ("turnRight", None), ("room", None), ("stairs", None), ("projector", None),
    ],
    [
        ("seat_row", None), ("poster", None), ("delete", None), ("fill_room", None),
        ("roof", None), ("roof_hide", None), ("view", None), ("view_free", None),
        ("turn_left", None), ("turn_right", None), ("floor_up", None), ("floor_down", None),
        ("sidewalk", None), ("bulb", None), ("run", None), ("camera", None),
    ],
]


def clean(im):
    """See-through pixels get the outline's plum, never black or white."""
    a = np.array(im.convert("RGBA"))
    a[a[..., 3] == 0] = (*PLUM, 0)
    return Image.fromarray(a, "RGBA")


def icons(src):
    index_path = os.path.join(ICONS, "index.json")
    index = json.load(open(index_path))
    names = {n for page in PAGES for n, _ in page} | {"hammer"}  # "hammer" is "build" now
    index = {k: v for k, v in index.items() if v[0] < FIRST_PAGE and k not in names}
    room = CELL - 2 * CLEAR
    for number, page in enumerate(PAGES, FIRST_PAGE):
        sheet = Image.new("RGBA", (PAGE, PAGE), (*PLUM, 0))
        for i, (name, prop) in enumerate(page):
            im = Image.open(os.path.join(src, (prop or name) + ".png")).convert("RGBA")
            im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 3 else 0).getbbox())
            f = room / max(im.size)
            im = im.resize((max(1, round(im.width * f)), max(1, round(im.height * f))), Image.LANCZOS)
            col, row = i % GRID, i // GRID
            sheet.paste(im, (col * CELL + (CELL - im.width) // 2, row * CELL + (CELL - im.height) // 2))
            index[name] = [number, col, row]
        clean(sheet).save(os.path.join(ICONS, f"icons-{number}.png"))
    rows = sorted(index.items(), key=lambda e: (e[1][0], e[1][2], e[1][1]))
    with open(index_path, "w") as f:
        f.write("{\n" + ",\n".join(f'  "{k}": {json.dumps(v)}' for k, v in rows) + "\n}\n")
    print(f"{len(index)} icons")


# Parts with a soft shadow under them: (how dark, how soft, how far down), in px.
SHADOW = (0.42, 5.0, 4)
NO_SHADOW = ("bar", "fill_", "tail", "bulb_")
# Small fittings are drawn big and stored small.
SHRINK = {"badge": 0.62, "bulb_on": 0.47, "bulb_off": 0.47, "knob": 0.9, "dab": 0.8}
GAP = 8  # px between parts on the page


def soften(im, dark, soft, down):
    pad = int(np.ceil(soft * 2)) + 1
    big = Image.new("RGBA", (im.width + 2 * pad, im.height + 2 * pad + down), (*PLUM, 0))
    mask = Image.new("L", big.size, 0)
    mask.paste(im.getchannel("A").point(lambda v: int(v * dark)), (pad, pad + down))
    big.putalpha(mask.filter(ImageFilter.GaussianBlur(soft)))
    big.alpha_composite(im, (pad, pad))
    return big, (pad, pad, pad, pad + down)


def skin(src):
    import parts

    os.makedirs(SKIN, exist_ok=True)
    made = {}
    for name, (_, _, _, slices) in parts.PARTS.items():
        im = Image.open(os.path.join(src, name + ".png")).convert("RGBA")
        # A pressed key is cut like the same key standing up, so it only sinks.
        shape = Image.open(os.path.join(src, name.removesuffix("_down") + ".png")).convert("RGBA")
        solid = ndimage.binary_opening(np.asarray(shape)[..., 3] > 110, iterations=1)
        ys, xs = np.where(solid)
        l, t, r, b = int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1
        body = im.crop((l, t, r, b))
        pads = (0, 0, 0, 0)
        if not name.startswith(NO_SHADOW):
            body, pads = soften(body, *SHADOW)
        cut = None
        if slices:
            cut = [slices[0] - l + pads[0], slices[1] - t + pads[1], slices[2] - (im.width - r) + pads[2], slices[3] - (im.height - b) + pads[3]]
        f = SHRINK.get(name)
        if f:
            body = body.resize((round(body.width * f), round(body.height * f)), Image.LANCZOS)
            pads = tuple(round(p * f) for p in pads)
        made[name] = (body, pads, cut)
    # A soft light behind what is open or won.
    yy, xx = np.mgrid[0:128, 0:128]
    d = np.clip(1 - np.hypot(xx - 63.5, yy - 63.5) / 63.5, 0, 1)
    glow = np.zeros((128, 128, 4), np.uint8)
    glow[..., :3] = (255, 214, 110)
    glow[..., 3] = (255 * (d * d * (3 - 2 * d)) * 0.9).astype(np.uint8)
    made["glow"] = (Image.fromarray(glow, "RGBA"), (0, 0, 0, 0), None)

    sheet = Image.new("RGBA", (PAGE, PAGE), (*PLUM, 0))
    index, x, y, tall = {}, GAP, GAP, 0
    for name in sorted(made, key=lambda n: (-made[n][0].height, n)):
        im, pads, cut = made[name]
        if x + im.width + GAP > PAGE:
            x, y, tall = GAP, y + tall + GAP, 0
        if y + im.height + GAP > PAGE:
            raise SystemExit(f"no room for {name}")
        sheet.paste(im, (x, y))
        index[name] = {"rect": [x, y, im.width, im.height], "pad": list(pads), "slice": cut}
        x += im.width + GAP
        tall = max(tall, im.height)
    clean(sheet).save(os.path.join(SKIN, "skin.png"))
    with open(os.path.join(SKIN, "index.json"), "w") as f:
        f.write("{\n" + ",\n".join(f'  "{k}": {json.dumps(index[k])}' for k in sorted(index)) + "\n}\n")
    print(f"{len(index)} parts, {y + tall} of {PAGE} px used")
    for k in sorted(index):
        e = index[k]
        r, p, c = e["rect"], e["pad"], e["slice"]
        cut = f", slice = {{ {c[0]}, {c[1]}, {c[2]}, {c[3]} }}" if c else ""
        print(f"\t{k} = {{ rect = {{ {r[0]}, {r[1]}, {r[2]}, {r[3]} }}, pad = {{ {p[0]}, {p[1]}, {p[2]}, {p[3]} }}{cut} }},")


if __name__ == "__main__":
    {"icons": icons, "skin": skin}[sys.argv[1]](sys.argv[2])
