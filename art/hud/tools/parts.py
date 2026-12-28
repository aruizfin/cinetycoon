"""The HUD's stretchable parts (9-slice) and small fittings: buttons, the cash
ticket, cards, frames, the lit sign, bulbs. Each entry: function, picture size
in pixels, the camera's tilt, slice margins (left, top, right, bottom; None: a
picture that is never stretched). The parts are only as wide as their two ends
need, because Roblox stretches the strip between the margins."""
import math

from kit3d import *  # noqa: F401,F403

import props

# Buttons: painted tin keys. face, and how worn.
BUTTONS = {
    "go": "#35B62C",
    "gold": "#FFB81C",
    "stop": "#E0303A",
    "cream": "#FFEBC4",
    "dark": "#4A3A55",
    "off": "#8C8794",
}


def key(style, down=False):
    """A push button: a thick cap standing in a dark rim."""
    color = BUTTONS[style]
    w, h, r = 0.88, 1.36, 0.30
    paint = mat(color, rough=0.36, coat=0.12, shine=0.25, wear=0.38, bump=0.0, key=f"key-{style}")
    rim = mat("#2A1226", rough=0.6, wear=0.0, bump=0)
    lift = 0.10 if down else 0.46
    slab(rect_shape(w + 0.10, h + 0.10, r + 0.05), 0.12, rim, bevel=0.05, loc=(0, 0.06, 0), grid=150)
    slab(rect_shape(w, h, r), lift, paint, bevel=min(0.13, lift / 2), loc=(0, -lift / 2, 0), grid=170)


def ticket():
    """The cash counter: an admission ticket with a printed edge."""
    w, h = 1.4, 1.5
    paper = mat("#FFF1D0", rough=0.7, grain="paper", bump=0.05, wear=0.25)
    ink = mat("#D8232F", rough=0.8, wear=0, bump=0)
    slab(ticket_shape(w, h, 0.23, 0.12), 0.16, paper, bevel=0.035, grid=260)
    outer, inner = ticket_shape(w - 0.24, h - 0.24, 0.23, 0.07), ticket_shape(w - 0.34, h - 0.34, 0.23, 0.05)
    slab(outer, 0.012, ink, [list(reversed(inner))], bevel=0.003, loc=(0, -0.083, 0), grid=300)


def plaque():
    """A dark enamel plate with a brass rim: the stars, the clock."""
    w, h, r = 1.24, 1.4, 0.42
    g = brass("#FFC93A", 0.3)
    dark = mat("#2A0C26", rough=0.55, wear=0.0, bump=0.0, coat=0.0, shine=0.08)
    slab(rect_shape(w, h, r), 0.26, g, bevel=0.09, grid=220)
    slab(rect_shape(w - 0.20, h - 0.20, r - 0.09), 0.26, dark, bevel=0.05, loc=(0, -0.02, 0), grid=220)


def card(face="#FFF3D9", edge="#C99B5E", line="#EBCB95"):
    """A sheet of card stock with a printed line, for menu rows."""
    w, h, r = 0.82, 0.82, 0.20
    slab(rect_shape(w, h, r), 0.20, mat(face, rough=0.75, grain="paper", bump=0.03, wear=0.2, key=f"card{face}"), bevel=0.05, grid=240)
    outer, inner = rect_shape(w - 0.18, h - 0.18, r - 0.07), rect_shape(w - 0.23, h - 0.23, r - 0.09)
    slab(outer, 0.012, mat(line, rough=0.8, wear=0, bump=0), [list(reversed(inner))], bevel=0.003, loc=(0, -0.10, 0), grid=240)


def frame():
    """The menu's board: a red lacquered frame with a brass bead round a dark
    velvet back."""
    w, h, r = 1.56, 1.56, 0.42
    red = mat("#C8182A", rough=0.32, coat=0.25, shine=0.3, wear=0.35, bump=0.0)
    g = brass("#FFC93A", 0.28)
    back = mat("#33102B", rough=0.9, wear=0, bump=0.0, shine=0.05)
    hole = list(reversed(rect_shape(w - 0.44, h - 0.44, r - 0.18)))
    slab(rect_shape(w - 0.2, h - 0.2, r - 0.1), 0.06, back, bevel=0.01, loc=(0, 0.05, 0), grid=200)
    slab(rect_shape(w, h, r), 0.34, red, [hole], bevel=0.12, grid=300)
    bead_o, bead_i = rect_shape(w - 0.40, h - 0.40, r - 0.17), list(reversed(rect_shape(w - 0.54, h - 0.54, r - 0.24)))
    slab(bead_o, 0.20, g, [bead_i], bevel=0.04, loc=(0, -0.06, 0), grid=300)


def sign():
    """The menu's title: a cinema front's letter board, lit from behind."""
    w, h, r = 1.64, 1.7, 0.36
    red = mat("#C8182A", rough=0.32, coat=0.25, shine=0.3, wear=0.35, bump=0.0)
    g = brass("#FFC93A", 0.28)
    lit = mat("#FFF4DA", rough=0.6, wear=0, bump=0, emit=0.42)
    hole = list(reversed(rect_shape(w - 0.56, h - 0.56, r - 0.22)))
    slab(rect_shape(w - 0.3, h - 0.3, r - 0.1), 0.10, lit, bevel=0.01, loc=(0, 0.02, 0), grid=220)
    slab(rect_shape(w, h, r), 0.40, red, [hole], bevel=0.12, grid=320)
    bead_o, bead_i = rect_shape(w - 0.52, h - 0.52, r - 0.21), list(reversed(rect_shape(w - 0.66, h - 0.66, r - 0.27)))
    slab(bead_o, 0.24, g, [bead_i], bevel=0.04, loc=(0, -0.07, 0), grid=320)
    rail = mat("#C9B99A", rough=0.5, wear=0, bump=0)
    for z in (-0.24, 0.24):
        box((w - 0.66, 0.03, 0.028), rail, loc=(0, -0.05, z), bevel=0.004)


def dab():
    """A dab of paint for the paint box: white, the game gives it its colour."""
    white = mat("#FFFFFF", rough=0.22, wear=0.0, bump=0.0, coat=0.5, shine=0.35)
    rim = mat("#2A1226", rough=0.6, wear=0, bump=0)
    cyl(0.70, 0.12, rim, loc=(0, 0.07, 0), rot=(90, 0, 0), bevel=0.05)
    lathe([(0.63, 0), (0.64, 0.10), (0.60, 0.22), (0.48, 0.31), (0.26, 0.355), (0, 0.365)], white, rot=(90, 0, 0), bevel=0)


# Enamel tags: prices, "2X", a reward. Small, so plain.
CHIPS = {"go": "#35B62C", "gold": "#FFB81C", "stop": "#E0303A", "dark": "#4A2342", "off": "#8C8794", "cream": "#FFEBC4"}


def chip(style):
    w, h, r = 0.66, 0.62, 0.19
    enamel = mat(CHIPS[style], rough=0.35, coat=0.15, shine=0.25, wear=0.35, bump=0, key=f"chip-{style}")
    rim = mat("#2A1226", rough=0.6, wear=0, bump=0)
    slab(rect_shape(w + 0.07, h + 0.07, r + 0.035), 0.10, rim, bevel=0.03, loc=(0, 0.05, 0), grid=140)
    slab(rect_shape(w, h, r), 0.18, enamel, bevel=0.075, loc=(0, -0.09, 0), grid=150)


def fill(color):
    """What a measure is filled with: a bead of enamel."""
    w, h = 0.66, 0.50
    slab(rect_shape(w, h, h / 2), 0.20, mat(color, rough=0.3, coat=0.3, shine=0.3, wear=0.2, bump=0), bevel=0.095, grid=170)


BUBBLE_RIMS = {"": "#3A1430", "_no": "#D8232F"}


def bubble(rim, tail=False):
    """A speech bubble cut from card: what a guest asks for. The tail is a
    piece of its own, so the bubble can be any width."""
    edge = mat(rim, rough=0.6, wear=0.0, bump=0)
    face = mat("#FFFFFF", rough=0.75, wear=0.0, bump=0)  # white: it stands out from the paper of a card
    if tail:
        out = rounded([(-0.36, 0.24), (0.36, 0.24), (0.02, -0.30)], 0.10)
        inn = rounded([(-0.29, 0.34), (0.29, 0.34), (0.015, -0.175)], 0.07)
        slab(out, 0.12, edge, bevel=0.03, loc=(0, 0.03, 0), grid=150)
        slab(inn, 0.16, face, bevel=0.05, loc=(0, -0.03, 0), grid=150)
        return
    w, h, r = 1.0, 1.0, 0.34
    slab(rect_shape(w + 0.17, h + 0.17, r + 0.08), 0.12, edge, bevel=0.04, loc=(0, 0.05, 0), grid=170)
    slab(rect_shape(w, h, r), 0.18, face, bevel=0.07, loc=(0, -0.04, 0), grid=170)


def knob():
    """The handle of a volume slider: an ivory cap in a brass ring."""
    g = brass("#FFC93A", 0.28)
    ivory = mat("#FFF3DC", rough=0.35, wear=0.1, bump=0, coat=0.3)
    cyl(0.44, 0.16, g, loc=(0, 0.04, 0), rot=(90, 0, 0), bevel=0.06)
    lathe([(0.33, 0), (0.33, 0.14), (0.27, 0.25), (0.14, 0.30), (0, 0.31)], ivory, rot=(90, 0, 0), bevel=0)


def badge():
    """The red "look here" button on a menu object."""
    red = mat("#F0303C", rough=0.25, coat=0.6, wear=0.3, bump=0.0)
    white = mat("#FFFFFF", rough=0.4, wear=0, bump=0, emit=0.2)
    cyl(0.74, 0.14, white, loc=(0, 0.05, 0), rot=(90, 0, 0), bevel=0.05)
    lathe([(0.62, 0), (0.62, 0.10), (0.56, 0.22), (0.40, 0.30), (0, 0.34)], red, loc=(0, 0, 0), rot=(90, 0, 0), bevel=0)
    slab(rounded([(-0.105, 0.42), (0.105, 0.42), (0.065, -0.06), (-0.065, -0.06)], 0.05), 0.12, white, bevel=0.03, loc=(0, -0.36, 0))
    slab(circle_shape(0.105, 32, (0, -0.26)), 0.12, white, bevel=0.03, loc=(0, -0.36, 0))


def bulb(on=True):
    """One marquee bulb in its brass cup."""
    g = brass("#E9A92C", 0.35)
    cyl(0.62, 0.20, g, loc=(0, 0.05, 0), rot=(90, 0, 0), bevel=0.06)
    glass = mat("#FFE07A", rough=0.15, wear=0, bump=0, coat=0.8, emit=1.1) if on else mat("#8D5A3A", rough=0.18, wear=0, bump=0, coat=0.8)
    ball(0.47, glass, loc=(0, -0.16, 0))
    if on:
        ball(0.24, mat("#FFFFFF", rough=0.3, wear=0, bump=0, emit=3.0), loc=(-0.05, -0.46, 0.06), scale=(1, 0.4, 1))


def bar():
    """An empty measure: a dark slot in a brass frame."""
    w, h = 0.92, 0.72
    g = brass("#FFC93A", 0.3)
    slot = mat("#240A20", rough=0.7, wear=0, bump=0, shine=0.05)
    slab(rect_shape(w, h, h / 2), 0.24, g, [list(reversed(rect_shape(w - 0.22, h - 0.22, (h - 0.22) / 2)))], bevel=0.05, grid=300)
    slab(rect_shape(w - 0.16, h - 0.16, (h - 0.16) / 2), 0.05, slot, bevel=0.01, loc=(0, 0.06, 0), grid=300)


KEY, CARD = (50, 46, 50, 66), (44, 40, 44, 50)
PARTS = {
    **{f"key_{s}": (lambda s=s: key(s), (116, 184), 26, KEY) for s in BUTTONS},
    **{f"key_{s}_down": (lambda s=s: key(s, True), (116, 184), 26, KEY) for s in BUTTONS},
    "ticket": (ticket, (164, 176), 16, (74, 86, 74, 86)),
    "plaque": (plaque, (148, 164), 16, (66, 70, 66, 70)),
    "card": (card, (106, 106), 16, CARD),
    "card_gold": (lambda: card("#FFDF7E", "#B06A10", "#E59A1E"), (106, 106), 16, CARD),
    "card_dim": (lambda: card("#C9BBB4", "#8A7A78", "#A89A96"), (106, 106), 16, CARD),
    "frame": (frame, (180, 180), 14, (82, 82, 82, 82)),
    "sign": (sign, (188, 196), 16, (86, 96, 86, 96)),
    "bar": (bar, (112, 92), 14, (48, 45, 48, 45)),
    "fill_go": (lambda: fill("#3DBE34"), (80, 64), 14, (36, 31, 36, 31)),
    "fill_gold": (lambda: fill("#FFBE22"), (80, 64), 14, (36, 31, 36, 31)),
    **{f"chip_{s}": (lambda s=s: chip(s), (88, 90), 18, (38, 38, 38, 44)) for s in CHIPS},
    **{f"bubble{n}": (lambda c=c: bubble(c), (136, 136), 12, (62, 62, 62, 62)) for n, c in BUBBLE_RIMS.items()},
    **{f"tail{n}": (lambda c=c: bubble(c, True), (88, 72), 12, None) for n, c in BUBBLE_RIMS.items()},
    "dab": (dab, (160, 168), 18, None),
    "knob": (knob, (104, 108), 14, None),
    "badge": (badge, (168, 168), 14, None),
    "bulb_on": (lambda: bulb(True), (136, 136), 12, None),
    "bulb_off": (lambda: bulb(False), (136, 136), 12, None),
}
