# Composes the game icon from the renders (render_pellicano.py, shots/launch.json):
# the Marquee Night background (plum to purple, gold rays), the Pellicano with
# a thick plum outline and a warm glow, the popcorn bucket and flying kernels.
#   python make_icon.py <renders dir> <out dir> [mix|face|popcorn]
# Writes icon_1024.png and icon_512.png (Roblox wants a square of at least
# 512 x 512) and icon_preview.jpg (the icon at 512, 150, 100 and 64 px on the
# app's dark and light backgrounds, rounded as the app shows it).
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from artlib import (FREDOKA, LUCKIEST, crop_alpha, fit, outlined, place, place_glow,
                    radial_bg, round_corners, sunburst)
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 1024
renders, out = sys.argv[1], sys.argv[2]
style = sys.argv[3] if len(sys.argv) > 3 else "mix"
os.makedirs(out, exist_ok=True)


def render(name):
    return Image.open(os.path.join(renders, name + ".png")).convert("RGBA")


def background():
    bg = radial_bg(S, S, (165, 72, 220), (30, 9, 58), cx=0.55, cy=0.40, power=0.85)
    bg.alpha_composite(sunburst(S, S, S * 0.55, S * 0.40, 18, (255, 214, 92), 36, twist=0.06))
    warm = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(warm).ellipse((S * 0.20, S * 0.02, S * 0.92, S * 0.70), fill=(255, 196, 120, 80))
    bg.alpha_composite(warm.filter(ImageFilter.GaussianBlur(100)))
    return bg


sheet = render("prop_kernels")
kernels = [crop_alpha(sheet.crop((i * sheet.width // 6 - 10, 0, i * sheet.width // 6 + sheet.width // 6 + 5, sheet.height))) for i in range(1, 5)]


def kernel_at(canvas, idx, cx, cy, size, rot=0):
    k = fit(kernels[idx % len(kernels)], size, size).rotate(rot, resample=Image.BICUBIC, expand=True)
    place(canvas, outlined(k, 8), cx, cy)


def face_layer(canvas, width, cx):
    face = outlined(fit(crop_alpha(render("final_face")), width, width), 18)
    fy = S * 0.06 + face.height / 2
    place_glow(canvas, face, S * cx, fy, 44, (255, 210, 110), 1.4)
    place(canvas, face, S * cx, fy)


def bucket_layer(canvas, width, cx, cy):
    b = outlined(fit(crop_alpha(render("final_bucket")), width, width), 16)
    place_glow(canvas, b, S * cx, S * cy, 30, (255, 210, 110), 1.0)
    place(canvas, b, S * cx, S * cy)


icon = background()
if style == "mix":  # the big face with the popcorn bucket in front of its chest
    face_layer(icon, 860, 0.45)
    bucket_layer(icon, 480, 0.76, 0.78)
    kernel_at(icon, 1, S * 0.14, S * 0.17, 112, 20)
    kernel_at(icon, 3, S * 0.31, S * 0.08, 84, -30)
    kernel_at(icon, 0, S * 0.07, S * 0.33, 74, 50)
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
icon.save(os.path.join(out, "icon_1024.png"))
icon.resize((512, 512), Image.LANCZOS).save(os.path.join(out, "icon_512.png"))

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
prev.save(os.path.join(out, "icon_preview.jpg"), quality=88)
print("icon", style, "->", out)
