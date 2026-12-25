# Shared 2D helpers for the launch art (icon + thumbnails): outlines, glows,
# the Marquee Night background, text in the game's fonts.
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops

PLUM = (30, 11, 51)        # #1E0B33 UI outline
GOLD = (255, 201, 60)      # #FFC93C
import os
FONTS = os.environ.get("LAUNCH_FONTS", os.path.join(os.path.dirname(__file__), "..", "..", "icons", "tools", "fonts"))
# Luckiest Guy (titles) and Fredoka (labels) from Google Fonts, as for the
# icons (art/icons/README.md); the folder is gitignored.
LUCKIEST = os.path.join(FONTS, "LuckiestGuy-Regular.ttf")
FREDOKA = os.path.join(FONTS, "Fredoka.ttf")

def crop_alpha(im, pad=0):
    bb = im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    x0, y0, x1, y1 = bb
    return im.crop((max(0, x0-pad), max(0, y0-pad), min(im.width, x1+pad), min(im.height, y1+pad)))

def sprites(sheet):
    # the props' sheet holds pieces side by side: split it at empty columns
    cols = (np.asarray(sheet.getchannel("A")) > 8).any(axis=0)
    out, start = [], None
    for x, on in enumerate(list(cols) + [False]):
        if on and start is None:
            start = x
        elif not on and start is not None:
            out.append(crop_alpha(sheet.crop((start, 0, x, sheet.height))))
            start = None
    return out


def dilate(alpha, r):
    # rounded dilation: blur then threshold (cheap and smooth)
    small = alpha.filter(ImageFilter.GaussianBlur(r * 0.5))
    return small.point(lambda a: 255 if a > 10 else int(a * 25.5))

def outlined(im, r, color=PLUM):
    """Return a new RGBA with a solid outline of radius r around im's alpha."""
    pad = r * 2
    base = Image.new("RGBA", (im.width + pad*2, im.height + pad*2), (0, 0, 0, 0))
    base.alpha_composite(im, (pad, pad))
    a = base.getchannel("A")
    grown = a.filter(ImageFilter.MaxFilter(3))
    # grow in steps of a max filter for crisp outline
    steps = max(1, r // 2)
    for _ in range(steps):
        grown = grown.filter(ImageFilter.MaxFilter(5))
    grown = grown.filter(ImageFilter.GaussianBlur(1.2))
    out = Image.new("RGBA", base.size, color + (0,))
    out.putalpha(grown)
    out.alpha_composite(base)
    return out

def glow(im, r, color, strength=1.0):
    a = im.getchannel("A").filter(ImageFilter.GaussianBlur(r))
    a = a.point(lambda v: min(255, int(v * strength)))
    g = Image.new("RGBA", im.size, color + (0,))
    g.putalpha(a)
    return g

def radial_bg(w, h, inner, outer, cx=0.5, cy=0.45, power=1.0):
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    dx = (x / w - cx) * (w / max(w, h))
    dy = (y / h - cy) * (h / max(w, h))
    d = np.sqrt(dx*dx + dy*dy) / 0.75
    t = np.clip(d, 0, 1) ** power
    inner = np.array(inner, np.float32); outer = np.array(outer, np.float32)
    rgb = inner[None, None, :] * (1 - t[..., None]) + outer[None, None, :] * t[..., None]
    return Image.fromarray(rgb.astype(np.uint8), "RGB").convert("RGBA")

def sunburst(w, h, cx, cy, n, color, alpha, twist=0.0):
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    R = math.hypot(w, h)
    for i in range(n):
        a0 = 2*math.pi*i/n + twist
        a1 = a0 + math.pi/n
        d.polygon([(cx, cy), (cx + R*math.cos(a0), cy + R*math.sin(a0)), (cx + R*math.cos(a1), cy + R*math.sin(a1))], fill=color + (alpha,))
    return layer

def bulb(d, x, y, r):
    # marquee bulb: gold rim, warm white core
    d.ellipse((x-r*1.0, y-r*1.0, x+r*1.0, y+r*1.0), fill=(176, 112, 20, 255))
    d.ellipse((x-r*0.82, y-r*0.82, x+r*0.82, y+r*0.82), fill=(255, 214, 92, 255))
    d.ellipse((x-r*0.5, y-r*0.55, x+r*0.4, y+r*0.35), fill=(255, 250, 226, 255))

def text_layer(size, text, font_path, font_size, fill, stroke, stroke_w, anchor="mm", pos=None, variation=None, shadow=None):
    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    f = ImageFont.truetype(font_path, font_size)
    if variation:
        try: f.set_variation_by_name(variation)
        except Exception: pass
    d = ImageDraw.Draw(layer)
    pos = pos or (size[0]//2, size[1]//2)
    if shadow:
        dx, dy, col = shadow
        d.text((pos[0]+dx, pos[1]+dy), text, font=f, fill=col, anchor=anchor, stroke_width=stroke_w, stroke_fill=col)
    d.text(pos, text, font=f, fill=fill, anchor=anchor, stroke_width=stroke_w, stroke_fill=stroke)
    return layer

def round_corners(im, r):
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, im.width-1, im.height-1), r, fill=255)
    out = im.copy(); out.putalpha(ImageChops.multiply(out.getchannel("A"), m))
    return out

def fit(im, max_w, max_h):
    s = min(max_w / im.width, max_h / im.height)
    return im.resize((max(1, int(im.width*s)), max(1, int(im.height*s))), Image.LANCZOS)

def place(canvas, im, cx, cy):
    canvas.alpha_composite(im, (int(cx - im.width/2), int(cy - im.height/2)))

def place_glow(canvas, im, cx, cy, r, color, strength=1.0):
    pad = int(r * 3)
    a = Image.new("L", (im.width + pad*2, im.height + pad*2), 0)
    a.paste(im.getchannel("A"), (pad, pad))
    small = a.resize((max(1, a.width//4), max(1, a.height//4)), Image.BILINEAR).filter(ImageFilter.GaussianBlur(r/4))
    a = small.resize(a.size, Image.BILINEAR).point(lambda v: min(255, int(v * strength)))
    g = Image.new("RGBA", a.size, color + (0,)); g.putalpha(a)
    x, y = int(cx - im.width/2) - pad, int(cy - im.height/2) - pad
    # alpha_composite needs non-negative dest; crop when needed
    sx, sy = max(0, -x), max(0, -y)
    g = g.crop((sx, sy, g.width, g.height))
    canvas.alpha_composite(g, (max(0, x), max(0, y)))


def sparkle(canvas, cx, cy, r, color=(255, 246, 214), glow_color=(255, 214, 120)):
    """A four-pointed twinkle with a soft glow, r = arm length in pixels."""
    pad = int(r * 1.6)
    q = 4  # the arms are thin: drawn at 4x and scaled down, so their edges are smooth
    lay = Image.new("RGBA", (pad * 2 * q, pad * 2 * q), color + (0,))
    d = ImageDraw.Draw(lay)
    c, a, w = pad * q, r * q, r * 0.16 * q
    d.polygon([(c, c - a), (c + w, c - w), (c + a, c), (c + w, c + w), (c, c + a), (c - w, c + w), (c - a, c), (c - w, c - w)], fill=color + (255,))
    lay = lay.resize((pad * 2, pad * 2), Image.LANCZOS)
    c = pad
    halo = Image.new("RGBA", lay.size, (0, 0, 0, 0))
    ImageDraw.Draw(halo).ellipse((c - r * 0.55, c - r * 0.55, c + r * 0.55, c + r * 0.55), fill=glow_color + (150,))
    halo = halo.filter(ImageFilter.GaussianBlur(r * 0.35))
    halo.alpha_composite(lay)
    canvas.alpha_composite(halo, (int(cx - pad), int(cy - pad)))


def beam(size, src, dst, w0, w1, color, alpha):
    """A soft cone of light from src (w0 wide) to dst (w1 wide), fading out
    along its length: the projector's light."""
    W, H = size
    q = 4  # drawn at quarter size, then scaled up: a wide blur is cheap there
    m = Image.new("L", (W // q, H // q), 0)
    (x0, y0), (x1, y1) = src, dst
    dx, dy = x1 - x0, y1 - y0
    n = math.hypot(dx, dy)
    px, py = -dy / n, dx / n
    pts = [(x0 + px * w0 / 2, y0 + py * w0 / 2), (x1 + px * w1 / 2, y1 + py * w1 / 2),
           (x1 - px * w1 / 2, y1 - py * w1 / 2), (x0 - px * w0 / 2, y0 - py * w0 / 2)]
    ImageDraw.Draw(m).polygon([(x / q, y / q) for x, y in pts], fill=255)
    yy, xx = np.mgrid[0:H // q, 0:W // q].astype(np.float32)
    t = np.clip(((xx * q - x0) * dx + (yy * q - y0) * dy) / (n * n), 0, 1)
    fade = (1 - t) ** 1.3
    a = (np.asarray(m, np.float32) / 255 * fade * alpha).astype(np.uint8)
    a = Image.fromarray(a, "L").filter(ImageFilter.GaussianBlur(10)).resize((W, H), Image.BILINEAR)
    lay = Image.new("RGBA", (W, H), color + (0,))
    lay.putalpha(a)
    return lay


def bokeh(size, spots, blur=8):
    """Out-of-focus marquee bulbs: spots = [(x, y, r, (r, g, b), alpha)]."""
    lay = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    for x, y, r, col, a in spots:
        d.ellipse((x - r, y - r, x + r, y + r), fill=col + (a,))
    return lay.filter(ImageFilter.GaussianBlur(blur))


def vignette(size, strength=110, color=(18, 4, 34)):
    W, H = size
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    d = np.sqrt(((xx / W - 0.5) * 2) ** 2 + ((yy / H - 0.5) * 2) ** 2) / math.sqrt(2)
    a = (np.clip((d - 0.55) / 0.45, 0, 1) ** 1.5 * strength).astype(np.uint8)
    lay = Image.new("RGBA", (W, H), color + (0,))
    lay.putalpha(Image.fromarray(a, "L"))
    return lay
