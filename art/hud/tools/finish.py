"""Gives a render the thin plum outline and soft shadow that the key art's
creatures have, so a prop reads on any background. python finish.py IN OUT"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

PLUM = (52, 14, 44)


def outline(im, width, color=PLUM, shadow=0.0, drop=0.0, glow=None):
    """width, drop in pixels of `im`; shadow 0..1."""
    im = im.convert("RGBA")
    a = np.asarray(im.getchannel("A")).astype(np.float32) / 255
    # Distance-like growth: repeated soft maxima keep the rim round.
    from scipy import ndimage

    d = ndimage.distance_transform_edt(a < 0.5)
    rim = np.clip(width + 0.5 - d, 0, 1)
    base = Image.new("RGBA", im.size, (*color, 0))
    base.putalpha(Image.fromarray((np.maximum(rim, a) * 255).astype(np.uint8)))
    if shadow > 0:
        sh = Image.new("RGBA", im.size, (30, 6, 34, 0))
        m = Image.fromarray((np.maximum(rim, a) * 255 * shadow).astype(np.uint8)).filter(ImageFilter.GaussianBlur(width * 1.1))
        m2 = Image.new("L", im.size, 0)
        m2.paste(m, (0, int(drop)))
        sh.putalpha(m2)
        sh.alpha_composite(base)
        base = sh
    base.alpha_composite(im)
    return base


if __name__ == "__main__":
    src, dst = sys.argv[1:3]
    os.makedirs(dst, exist_ok=True)
    for n in sys.argv[3:] or [f[:-4] for f in os.listdir(src) if f.endswith(".png")]:
        im = Image.open(os.path.join(src, n + ".png")).convert("RGBA")
        size = im.width
        pad = int(size * 0.05)
        big = Image.new("RGBA", (size + 2 * pad, size + 2 * pad))
        big.paste(im, (pad, pad))
        out = outline(big, size * 0.017, shadow=0.45, drop=size * 0.018)
        out.resize((size, size), Image.LANCZOS).save(os.path.join(dst, n + ".png"))
