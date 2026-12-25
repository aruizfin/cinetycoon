# Composes the thumbnails from fresh in-game shots (Studio, HUD hidden) and the
# Pellicano render: a 16:9 crop scaled to 1920 x 1080, a light grade, a few
# words about gameplay at the top in Luckiest Guy, an optional gold burst.
# Nothing that matters goes in the bottom 18% (Roblox's player count).
#   python make_thumbs.py <thumbs.json> <shots dir> <renders dir> <out dir>
# thumbs.json: a list of {name, shot (file in shots dir), crop [x0, y0, x1, y1]
# or null (largest centred 16:9), title [lines], title_pos "top-left" |
# "top-centre" | "top-right", title_size, burst {text, x, y, r} (fractions of the frame),
# hero (true: blur the shot and put the Pellicano render over it; or an object
# that changes some of HERO's values below)}.
# Writes <name>.jpg (quality lowered until under 3 MB) and thumbs_preview.jpg.
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from artlib import (FREDOKA, LUCKIEST, PLUM, crop_alpha, fit, outlined, place, place_glow,
                    sprites, sunburst, text_layer)
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

W, H = 1920, 1080
# How a hero thumbnail is put together: the render's size and centre, the
# shot's blur, the wash over the shot (colour and strength 0 to 1), the rays
# behind the hero (colour and alpha), popcorn flying round it ({i: which piece
# of prop_kernels, at, size, rot}), and whether the dark shade under the
# title goes behind the hero (so its face stays bright) or over everything.
HERO = {"size": 980, "at": [0.69, 0.52], "blur": 6, "wash": [40, 12, 70, 0.28],
        "rays": [255, 214, 92, 40], "rays_at": [0.70, 0.48], "glow": 1.4, "popcorn": [],
        "shade_behind": False}
spec_path, shots_dir, renders_dir, out = sys.argv[1:5]
os.makedirs(out, exist_ok=True)
with open(spec_path) as f:
    thumbs = json.load(f)


def crop169(im, crop):
    # crop: [x0, y0, x1, y1] in the shot's pixels (widened or heightened to
    # exactly 16:9 around its centre), or None for the largest centred 16:9.
    w, h = im.size
    if crop:
        x0, y0, x1, y1 = crop
        cx, cy, cw, ch = (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0
        if cw / ch > 16 / 9:
            ch = cw * 9 / 16
        else:
            cw = ch * 16 / 9
        x0, y0 = int(round(cx - cw / 2)), int(round(cy - ch / 2))
        x1, y1 = x0 + int(round(cw)), y0 + int(round(ch))
    elif w / h > 16 / 9:
        cw = int(h * 16 / 9); x0, y0, x1, y1 = (w - cw) // 2, 0, (w - cw) // 2 + cw, h
    else:
        ch = int(w * 9 / 16); x0, y0, x1, y1 = 0, (h - ch) // 2, w, (h - ch) // 2 + ch
    return im.crop((x0, y0, x1, y1)).resize((W, H), Image.LANCZOS), W / (x1 - x0)


def grade(im, upscale):
    # Studio's viewport is smaller than 1920 x 1080, so most shots are scaled
    # up: a light unsharp mask brings back the edges the scaling softens.
    if upscale > 1.05:
        im = im.filter(ImageFilter.UnsharpMask(radius=1.2, percent=int(min(90, 50 * upscale)), threshold=2))
    im = ImageEnhance.Contrast(im).enhance(1.06)
    im = ImageEnhance.Color(im).enhance(1.10)
    return im


def render(name):
    return Image.open(os.path.join(renders_dir, name + ".png")).convert("RGBA")


def hero(frame, h):
    frame = frame.filter(ImageFilter.GaussianBlur(h["blur"]))
    r, g, b, strength = h["wash"]
    frame = Image.blend(frame, Image.new("RGBA", (W, H), (r, g, b, 255)), strength)
    r, g, b, alpha = h["rays"]
    frame.alpha_composite(sunburst(W, H, W * h["rays_at"][0], H * h["rays_at"][1], 22, (r, g, b), alpha, 0.05))
    if h["shade_behind"]:
        top_shade(frame)
    pel = outlined(fit(crop_alpha(render("final_hero_pel")), h["size"], h["size"]), 16)
    x, y = W * h["at"][0], H * h["at"][1]
    place_glow(frame, pel, x, y, 50, (255, 210, 110), h["glow"])
    place(frame, pel, x, y)
    if h["popcorn"]:
        pieces = sprites(render("prop_kernels"))
        for p in h["popcorn"]:
            k = fit(pieces[p["i"] % len(pieces)], p["size"], p["size"]).rotate(p.get("rot", 0), resample=Image.BICUBIC, expand=True)
            place(frame, outlined(k, 8), W * p["at"][0], H * p["at"][1])
    return frame


def top_shade(canvas, h=380, a=150):
    ramp = Image.new("L", (1, h))
    for y in range(h):
        ramp.putpixel((0, y), int(a * (1 - y / h) ** 1.6))
    band = Image.new("RGBA", (W, h), (20, 6, 40, 255))
    band.putalpha(ramp.resize((W, h)))
    canvas.alpha_composite(band, (0, 0))


def burst(canvas, cx, cy, r, text, size, points=14):
    lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    for inset, colour in ((0, PLUM + (255,)), (16, (255, 201, 60, 255))):
        pts = []
        for i in range(points * 2):
            a = math.pi * i / points - math.pi / 2
            rr = (r - inset) if i % 2 == 0 else (r - inset) * 0.74
            pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
        d.polygon(pts, fill=colour)
    canvas.alpha_composite(lay.rotate(8, center=(cx, cy), resample=Image.BICUBIC))
    canvas.alpha_composite(text_layer((W, H), text, LUCKIEST, size, (255, 255, 255), PLUM, 12, anchor="mm", pos=(cx, cy + size * 0.06)))


def titles(canvas, lines, pos, size):
    y = 50
    for k, line in enumerate(lines):
        s = size if k == 0 else int(size * 0.82)
        fill = (255, 255, 255) if k == 0 else (255, 201, 60)
        if pos == "top-centre":
            lay = text_layer((W, H), line, LUCKIEST, s, fill, PLUM, 14, anchor="ma", pos=(W // 2, y), shadow=(0, 10, (30, 11, 51, 200)))
        elif pos == "top-right":
            lay = text_layer((W, H), line, LUCKIEST, s, fill, PLUM, 14, anchor="ra", pos=(W - 80, y), shadow=(0, 10, (30, 11, 51, 200)))
        else:
            lay = text_layer((W, H), line, LUCKIEST, s, fill, PLUM, 14, anchor="la", pos=(80, y), shadow=(0, 10, (30, 11, 51, 200)))
        canvas.alpha_composite(lay)
        y += int(s * 1.05)


made = []
for t in thumbs:
    shot = Image.open(os.path.join(shots_dir, t["shot"])).convert("RGB")
    frame, upscale = crop169(shot, t.get("crop"))
    frame = grade(frame, upscale).convert("RGBA")
    look = None
    if t.get("hero"):
        look = HERO | (t["hero"] if isinstance(t["hero"], dict) else {})
        frame = hero(frame, look)
    if t.get("title"):
        if not (look and look["shade_behind"]):
            top_shade(frame)
        titles(frame, t["title"], t.get("title_pos", "top-left"), t.get("title_size", 118))
    if t.get("burst"):
        b = t["burst"]
        burst(frame, W * b["x"], H * b["y"], b.get("r", 150), b["text"], b.get("size", 120))
    rgb = frame.convert("RGB")
    path = os.path.join(out, t["name"] + ".jpg")
    for q in (92, 88, 84, 80):
        rgb.save(path, quality=q)
        if os.path.getsize(path) < 3 * 1024 * 1024:
            break
    made.append((t["name"], rgb))
    print(t["name"], os.path.getsize(path) // 1024, "KB")

cols = 2
rows = (len(made) + cols - 1) // cols
prev = Image.new("RGB", (cols * 960 + 20, rows * 580 + 20), (17, 18, 22))
d = ImageDraw.Draw(prev)
label = ImageFont.truetype(FREDOKA, 28)
for i, (name, im) in enumerate(made):
    x, y = 20 + (i % cols) * 960, 50 + (i // cols) * 580
    prev.paste(im.resize((920, 518), Image.LANCZOS), (x, y))
    d.text((x, y - 38), name, font=label, fill=(255, 255, 255))
prev.save(os.path.join(out, "thumbs_preview.jpg"), quality=88)
