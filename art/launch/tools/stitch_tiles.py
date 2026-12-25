# Joins two Studio captures into one 1920 x 1080 picture. Studio's viewport is
# smaller than full HD (1913 x 745 captures on Andres's laptop), so a 16:9 crop
# of one capture has to be scaled up about 1.45x. Instead, take two captures
# from the SAME eye, the camera pitched up and down by `pitch` degrees with a
# narrower vertical FOV `ft` (the Studio kit's LA.tile does this), and this
# script maps both into one camera with vertical FOV `fo` (a homography per
# tile, since only the pitch differs) and blends them across a feathered seam.
# Works for still subjects: anything that moved between the two captures shows
# twice or fades in the seam band, so put the seam (`seam`, a fraction of the
# height) where nothing moves. The upper tile covers rows down to about 72% of
# the height and the lower one from about 28%, so the seam band must sit in
# between.
#   python stitch_tiles.py up.jpg down.jpg out.jpg [pitch ft fo seam ramp_px]
#   defaults: pitch 7.5, ft 38.5, fo 50, seam 0.5, ramp 120
import math
import sys

import numpy as np
from PIL import Image

up, down, out = sys.argv[1:4]
p = float(sys.argv[4]) if len(sys.argv) > 4 else 7.5
ft = float(sys.argv[5]) if len(sys.argv) > 5 else 38.5
fo = float(sys.argv[6]) if len(sys.argv) > 6 else 50.0
seam = float(sys.argv[7]) if len(sys.argv) > 7 else 0.5
ramp = float(sys.argv[8]) if len(sys.argv) > 8 else 120
W, H = 1920, 1080


def K(w, h, fov):
    f = (h / 2) / math.tan(math.radians(fov) / 2)
    return np.array([[f, 0, w / 2], [0, f, h / 2], [0, 0, 1.0]])


def warp(im, pitch_deg):
    w, h = im.size
    d = math.radians(pitch_deg)
    # tile axes in the output camera (x right, y down, z ahead): a tile
    # pitched up looks toward -y
    R = np.array([[1, 0, 0], [0, math.cos(d), -math.sin(d)], [0, math.sin(d), math.cos(d)]])
    Hm = K(w, h, ft) @ R.T @ np.linalg.inv(K(W, H, fo))
    Hm = Hm / Hm[2, 2]
    coeffs = tuple(Hm.flatten()[:8])
    img = im.transform((W, H), Image.PERSPECTIVE, coeffs, Image.BICUBIC)
    mask = Image.new("L", im.size, 255).transform((W, H), Image.PERSPECTIVE, coeffs, Image.BILINEAR)
    return np.asarray(img, np.float32), np.asarray(mask, np.float32) / 255


a, ma = warp(Image.open(up).convert("RGB"), p)
b, mb = warp(Image.open(down).convert("RGB"), -p)
y = np.arange(H, dtype=np.float32)[:, None]
wa = np.clip((seam * H + ramp / 2 - y) / ramp, 0, 1) * np.ones((1, W), np.float32)
wa = np.where(mb < 0.99, 1.0, np.where(ma < 0.99, 0.0, wa))
res = a * wa[..., None] + b * (1 - wa[..., None])
uncovered = int(((ma < 0.5) & (mb < 0.5)).sum())
Image.fromarray(np.clip(res, 0, 255).astype(np.uint8)).save(out, quality=93)
print("stitched", out, "uncovered px:", uncovered)
