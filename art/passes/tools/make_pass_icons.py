# Composes the gamepass icons (D-059) from the Blender layers that
# render_passes.py writes, in the game icon's look (art/launch): the Marquee
# Night background (plum to purple, gold rays, out-of-focus marquee bulbs), the
# 3D pieces with a thick plum outline and a warm glow, twinkles, and a gold
# rim just inside Roblox's round crop.
#   python make_pass_icons.py <renders dir> <out dir>
# Writes double_cash.png and star_paint.png to <out dir> (512 x 512: Roblox
# takes a pass icon of 512 x 512 at most and shows it cut to a circle), and
# pass_icons_preview.jpg to <renders dir> (each icon round, at 512, 150, 100
# and 64 px, on dark and light backgrounds). Needs the launch art helpers
# (art/launch/tools/artlib.py) and the fonts they use.
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "launch", "tools"))
import numpy as np  # noqa: E402
from artlib import (FREDOKA, LUCKIEST, bokeh, crop_alpha, fit, outlined, place,  # noqa: E402
                    place_glow, radial_bg, sparkle, sunburst, vignette)
from PIL import Image, ImageDraw, ImageFilter, ImageFont  # noqa: E402

S = 1024  # drawn at twice the size, then scaled to 512
SAFE = 0.46  # everything that matters stays inside this share of the width from the centre
renders, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)


def layer(name):
    return Image.open(os.path.join(renders, name + ".png")).convert("RGBA")


def sprites(sheet):
    """Splits a sheet of pieces side by side at its empty columns."""
    cols = (np.asarray(sheet.getchannel("A")) > 8).any(axis=0)
    found, start = [], None
    for x, on in enumerate(list(cols) + [False]):
        if on and start is None:
            start = x
        elif not on and start is not None:
            found.append(crop_alpha(sheet.crop((start, 0, x, sheet.height))))
            start = None
    return found


def background(cy=0.42):
    bg = radial_bg(S, S, (165, 72, 220), (30, 9, 58), cx=0.5, cy=cy, power=0.85)
    bg.alpha_composite(sunburst(S, S, S * 0.5, S * cy, 18, (255, 214, 92), 34, twist=0.06))
    warm = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(warm).ellipse((S * 0.18, S * 0.10, S * 0.82, S * 0.74), fill=(255, 196, 120, 70))
    bg.alpha_composite(warm.filter(ImageFilter.GaussianBlur(100)))
    bg.alpha_composite(bokeh((S, S), [
        (S * 0.80, S * 0.17, 26, (255, 214, 92), 120), (S * 0.88, S * 0.62, 20, (255, 120, 190), 100),
        (S * 0.16, S * 0.70, 22, (150, 210, 255), 90), (S * 0.20, S * 0.24, 18, (255, 120, 190), 90),
        (S * 0.66, S * 0.88, 24, (255, 214, 92), 90), (S * 0.36, S * 0.90, 16, (150, 210, 255), 80)], blur=9))
    bg.alpha_composite(vignette((S, S), 120))
    return bg


def rim(canvas):
    """A gold rim with a plum edge just inside Roblox's round crop."""
    r = S * 0.488
    ring = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(ring)
    c = S / 2
    d.ellipse((c - r, c - r, c + r, c + r), outline=(30, 11, 51, 255), width=22)
    d.ellipse((c - r + 6, c - r + 6, c + r - 6, c + r - 6), outline=(255, 201, 60, 255), width=10)
    d.ellipse((c - r + 8, c - r + 8, c + r - 8, c + r - 8), outline=(255, 240, 170, 255), width=3)
    canvas.alpha_composite(ring)


def rotated(im, degrees):
    return im.rotate(degrees, resample=Image.BICUBIC, expand=True)


def reach(im, cx, cy):
    """How far from the icon's centre the piece's solid pixels reach, as a
    share of the width (for the round crop)."""
    a = np.asarray(im.getchannel("A")) > 128
    ys, xs = np.nonzero(a)
    x0, y0 = cx - im.width / 2, cy - im.height / 2
    d = np.sqrt((xs + x0 - S / 2) ** 2 + (ys + y0 - S / 2) ** 2)
    return float(d.max()) / S


reaches = {}


def inside(im, cx, cy, outline, limit=SAFE):
    """im scaled down until, outlined and placed at (cx, cy), it stays
    inside the safe circle."""
    while True:
        piece = outlined(im, outline) if outline else im
        if reach(piece, cx, cy) <= limit or im.width < 40:
            return im
        im = im.resize((int(im.width * 0.97), int(im.height * 0.97)), Image.LANCZOS)


def put(canvas, name, im, cx, cy, outline, glow=None):
    im = inside(im, cx, cy, outline)
    piece = outlined(im, outline) if outline else im
    if glow:
        place_glow(canvas, piece, cx, cy, glow[0], glow[1], glow[2])
    place(canvas, piece, cx, cy)
    reaches[name] = round(reach(piece, cx, cy), 3)
    return piece


def finish(icon, name):
    rim(icon)
    flat = icon.convert("RGB")
    flat.resize((512, 512), Image.LANCZOS).save(os.path.join(out, name + ".png"))
    return flat


# --- 2x Cash: a popcorn bucket heaped with gold coins, a big gold 2X ----------
def double_cash():
    icon = background(0.40)
    coins = sprites(layer("cash_coins"))
    put(icon, "coin_a", rotated(fit(coins[2], 150, 150), 18), S * 0.25, S * 0.25, 8, (24, (255, 210, 110), 1.0))
    put(icon, "coin_b", rotated(fit(coins[0], 118, 118), -22), S * 0.84, S * 0.40, 8, (20, (255, 210, 110), 1.0))
    bucket = crop_alpha(layer("cash_bucket"))
    put(icon, "bucket", fit(bucket, 600, 600), S * 0.57, S * 0.49, 15, (40, (255, 210, 110), 1.2))
    tx, ty = S * 0.37, S * 0.70
    two = inside(rotated(fit(crop_alpha(layer("cash_2x")), 520, 520), 8), tx, ty, 18, SAFE - 0.012)
    shadow = Image.new("RGBA", two.size, (30, 11, 51, 0))
    shadow.putalpha(two.getchannel("A").filter(ImageFilter.GaussianBlur(6)))
    place(icon, outlined(shadow, 18), tx + 10, ty + 14)
    put(icon, "2X", two, tx, ty, 18, (30, (255, 226, 140), 0.9))
    for x, y, r in ((0.16, 0.45, 26), (0.78, 0.17, 34), (0.86, 0.66, 22), (0.48, 0.13, 18)):
        sparkle(icon, S * x, S * y, r)
    return finish(icon, "double_cash")


# --- Star Paint: a palette of the four Star finishes and a gold star ----------
def star_paint():
    icon = background(0.44)
    raw = layer("paint_palette")
    with open(os.path.join(renders, "layers.json")) as f:
        blobs = json.load(f)["palette_blobs"]
    bb = raw.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    pal = raw.crop(bb)
    cx, cy = S * 0.49, S * 0.57
    scaled = inside(fit(pal, 860, 860), cx, cy, 15)
    k = scaled.width / pal.width

    def at(name):  # where a finish's dollop lands on the icon
        u, v = blobs[name]
        return (cx - scaled.width / 2 + (u * raw.width - bb[0]) * k,
                cy - scaled.height / 2 + (v * raw.height - bb[1]) * k)

    # each glowing finish lights the board round it
    halo = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(halo)
    for name, colour, r in (("neon", (255, 60, 170), 120), ("hologram", (90, 230, 255), 110)):
        x, y = at(name)
        d.ellipse((x - r, y - r, x + r, y + r), fill=colour + (150,))
    put(icon, "palette", scaled, cx, cy, 15, (40, (255, 210, 110), 1.0))
    icon.alpha_composite(halo.filter(ImageFilter.GaussianBlur(46)))
    star = rotated(fit(crop_alpha(layer("paint_star")), 270, 270), -10)
    put(icon, "star", star, S * 0.70, S * 0.27, 12, (46, (255, 214, 92), 1.5))
    for x, y, r in ((0.22, 0.22, 34), (0.56, 0.12, 20), (0.86, 0.50, 24), (0.17, 0.62, 18)):
        sparkle(icon, S * x, S * y, r)
    return finish(icon, "star_paint")


icons = {"2x Cash": double_cash(), "Star Paint": star_paint()}
print("reach (share of the width from the centre; the crop is 0.5):", reaches)
too_far = {k: v for k, v in reaches.items() if v > SAFE}
if too_far:
    print("WARNING: past the safe circle:", too_far)


def disc(im, size):
    small = im.resize((size, size), Image.LANCZOS).convert("RGBA")
    m = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(m).ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
    small.putalpha(m.resize((size, size), Image.LANCZOS))
    return small


prev = Image.new("RGB", (1560, 760), (17, 18, 22))
d = ImageDraw.Draw(prev)
title = ImageFont.truetype(LUCKIEST, 34)
label = ImageFont.truetype(FREDOKA, 22)
d.rectangle((0, 600, 1560, 760), fill=(242, 244, 245))
for i, (name, im) in enumerate(icons.items()):
    x0 = 30 + i * 770
    d.text((x0, 14), name.upper(), font=title, fill=(255, 201, 60))
    big = disc(im, 512)
    prev.paste(big, (x0, 64), big)
    for j, size in enumerate((150, 100, 64)):
        small = disc(im, size)
        prev.paste(small, (x0 + 540, 64 + j * 175), small)
        small = disc(im, size)
        prev.paste(small, (x0 + 540 + j * 0, 612 + 0), small) if size == 64 else None
    d.text((x0 + 540, 560), "150, 100, 64 px", font=label, fill=(220, 220, 230))
    for j, size in enumerate((120, 64)):
        small = disc(im, size)
        prev.paste(small, (x0 + 30 + j * 160, 620), small)
    d.text((x0 + 260, 660), "on a light page", font=label, fill=(60, 60, 70))
prev.save(os.path.join(renders, "pass_icons_preview.jpg"), quality=90)  # beside the renders, not the PNGs
print("icons ->", out)
