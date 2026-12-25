# Composes the game icon from the renders (render_pellicano.py, shots/launch.json):
# the Marquee Night background (plum to purple, gold rays, the projector's
# beam, out-of-focus marquee bulbs), the Pellicano with a thick plum outline
# and its aura (projector light outside, gold inside, as a Legendary glows in
# the game), the striped popcorn bucket, flying popcorn and a few twinkles.
#   python make_icon.py <renders dir> <out dir> [mix|friendly|face|popcorn] [name]
# "mix" is made for the v01 model's renders (shots/launch.json), "friendly" for
# the v02 model's (shots/launch-v02.json). Writes <name>_1024.png and
# <name>_512.png (Roblox wants a square of at least 512 x 512) and
# <name>_preview.jpg (the icon at 512, 150, 100 and 64 px on the app's dark and
# light backgrounds, rounded as the app shows it); name is "icon" if left out.
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from artlib import (FREDOKA, LUCKIEST, beam, bokeh, crop_alpha, fit, outlined, place,
                    place_glow, radial_bg, round_corners, sparkle, sprites, sunburst, vignette)
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 1024
renders, out = sys.argv[1], sys.argv[2]
style = sys.argv[3] if len(sys.argv) > 3 else "mix"
name = sys.argv[4] if len(sys.argv) > 4 else "icon"
os.makedirs(out, exist_ok=True)


def render(name):
    return Image.open(os.path.join(renders, name + ".png")).convert("RGBA")


def background():
    bg = radial_bg(S, S, (165, 72, 220), (30, 9, 58), cx=0.55, cy=0.40, power=0.85)
    bg.alpha_composite(sunburst(S, S, S * 0.55, S * 0.40, 18, (255, 214, 92), 36, twist=0.06))
    warm = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(warm).ellipse((S * 0.20, S * 0.02, S * 0.92, S * 0.70), fill=(255, 196, 120, 80))
    bg.alpha_composite(warm.filter(ImageFilter.GaussianBlur(100)))
    # the projector's light, from the top-left corner onto the star
    bg.alpha_composite(beam((S, S), (-60, -80), (S * 0.56, S * 0.40), 70, 560, (205, 232, 255), 90))
    bg.alpha_composite(bokeh((S, S), [
        (S * 0.93, S * 0.08, 30, (255, 214, 92), 120), (S * 0.97, S * 0.30, 22, (255, 120, 190), 100),
        (S * 0.90, S * 0.46, 16, (150, 210, 255), 90), (S * 0.04, S * 0.60, 24, (255, 214, 92), 90),
        (S * 0.08, S * 0.95, 32, (255, 120, 190), 90), (S * 0.44, S * 0.98, 22, (150, 210, 255), 80)], blur=9))
    return bg


# prop_kernels: cream, butter, caramel, candy pink, cream, caramel
kernels = sprites(render("prop_kernels"))


def kernel_at(canvas, idx, cx, cy, size, rot=0):
    k = fit(kernels[idx % len(kernels)], size, size).rotate(rot, resample=Image.BICUBIC, expand=True)
    place(canvas, outlined(k, 8), cx, cy)


def face_layer(canvas, width, cx):
    face = outlined(fit(crop_alpha(render("final_face")), width, width), 18)
    fy = S * 0.06 + face.height / 2
    place_glow(canvas, face, S * cx, fy, 96, (140, 205, 255), 1.05)  # projector light
    place_glow(canvas, face, S * cx, fy, 44, (255, 210, 110), 1.4)
    place(canvas, face, S * cx, fy)


def bust_layer(canvas, span, left, top):
    # The bird runs off the icon's edges here, so it is placed by the render's
    # frame (span wide, its corner at left, top), not by its outline. A margin
    # round the icon keeps the outline and the glows from following the edge.
    margin = 200
    big = Image.new("RGBA", (S + 2 * margin, S + 2 * margin), (0, 0, 0, 0))
    big.paste(render("final_face").resize((span, span), Image.LANCZOS), (left + margin, top + margin))
    bust = outlined(big, 18)
    place_glow(canvas, bust, S / 2, S / 2, 96, (140, 205, 255), 1.05)  # projector light
    place_glow(canvas, bust, S / 2, S / 2, 44, (255, 210, 110), 1.4)
    cut = (bust.width - S) // 2
    place(canvas, bust.crop((cut, cut, cut + S, cut + S)), S / 2, S / 2)


def bucket_layer(canvas, width, cx, cy):
    b = outlined(fit(crop_alpha(render("final_bucket")), width, width), 16)
    place_glow(canvas, b, S * cx, S * cy, 30, (255, 210, 110), 1.0)
    place(canvas, b, S * cx, S * cy)


icon = background()
if style == "mix":  # the big face with the popcorn bucket in front of its chest
    face_layer(icon, 860, 0.45)
    bucket_layer(icon, 490, 0.76, 0.752)
    kernel_at(icon, 2, S * 0.14, S * 0.17, 118, 20)  # caramel
    kernel_at(icon, 3, S * 0.31, S * 0.075, 92, -30)  # candy pink
    kernel_at(icon, 1, S * 0.07, S * 0.33, 80, 50)  # butter
    for x, y, r in ((0.87, 0.12, 30), (0.93, 0.55, 38), (0.23, 0.26, 22), (0.58, 0.93, 18)):
        sparkle(icon, S * x, S * y, r)
    icon.alpha_composite(vignette((S, S), 90))
elif style == "friendly":  # the same mix with v02's face, seen from a little higher: both eyes clear of the clapper
    bust_layer(icon, 1520, -206, -252)
    bucket_layer(icon, 445, 0.78, 0.78)
    kernel_at(icon, 2, S * 0.12, S * 0.14, 118, 20)
    kernel_at(icon, 3, S * 0.30, S * 0.065, 92, -30)
    kernel_at(icon, 1, S * 0.055, S * 0.31, 80, 50)
    for x, y, r in ((0.90, 0.10, 30), (0.945, 0.50, 36), (0.40, 0.94, 20)):
        sparkle(icon, S * x, S * y, r)
    icon.alpha_composite(vignette((S, S), 90))
elif style == "face":
    face_layer(icon, 900, 0.47)
    kernel_at(icon, 1, S * 0.15, S * 0.17, 120, 20)
    kernel_at(icon, 3, S * 0.32, S * 0.08, 86, -30)
    kernel_at(icon, 0, S * 0.07, S * 0.33, 78, 50)
else:  # popcorn: the whole bird beside the bucket
    pel = outlined(fit(crop_alpha(render("final_hero_pel")), 940, 940), 16)
    place_glow(icon, pel, S * 0.58, S * 0.52, 44, (255, 210, 110), 1.3)
    place(icon, pel, S * 0.58, S * 0.52)
    bucket_layer(icon, 430, 0.24, 0.77)
    kernel_at(icon, 0, S * 0.10, S * 0.47, 100, 10)
    kernel_at(icon, 2, S * 0.20, S * 0.33, 84, -20)
    kernel_at(icon, 1, S * 0.08, S * 0.23, 72, 40)

icon = icon.convert("RGB")
icon.save(os.path.join(out, name + "_1024.png"))
icon.resize((512, 512), Image.LANCZOS).save(os.path.join(out, name + "_512.png"))

prev = Image.new("RGB", (1150, 600), (17, 18, 22))
d = ImageDraw.Draw(prev)
big = round_corners(icon.resize((512, 512), Image.LANCZOS).convert("RGBA"), 60)
prev.paste(big, (30, 60), big)
d.text((30, 14), "ICON (" + style.upper() + ")", font=ImageFont.truetype(LUCKIEST, 34), fill=(255, 201, 60))
d.rectangle((590, 330, 1130, 580), fill=(242, 244, 245))
label = ImageFont.truetype(FREDOKA, 22)
for row, y in ((0, 80), (1, 350)):
    for j, size in enumerate((150, 100, 64)):
        small = round_corners(icon.resize((size, size), Image.LANCZOS).convert("RGBA"), int(size * 0.12))
        prev.paste(small, (610 + j * 180, y), small)
d.text((610, 250), "150, 100 and 64 px", font=label, fill=(220, 220, 230))
d.text((610, 520), "150, 100 and 64 px", font=label, fill=(60, 60, 70))
prev.save(os.path.join(out, name + "_preview.jpg"), quality=88)
print(name, style, "->", out)
