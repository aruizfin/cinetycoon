"""The HUD's stretchable parts (9-slice) and small fittings: buttons, the cash
ticket, cards, frames, the lit sign, bulbs. Each entry: function, pixel size,
slice margins (left, top, right, bottom), tilt."""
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
    "blue": "#2E86E0",
}


def key(style, down=False):
    """A push button: a thick cap standing in a dark rim."""
    color = BUTTONS[style]
    w, h, r = 2.36, 1.36, 0.30
    paint = mat(color, rough=0.36, coat=0.12, shine=0.25, wear=0.38, bump=0.0, key=f"key-{style}")
    rim = mat("#2A1226", rough=0.6, wear=0.0, bump=0)
    lift = 0.10 if down else 0.46
    slab(rect_shape(w + 0.10, h + 0.10, r + 0.05), 0.12, rim, bevel=0.05, loc=(0, 0.06, 0), grid=180)
    slab(rect_shape(w, h, r), lift, paint, bevel=min(0.13, lift / 2), loc=(0, -lift / 2, 0), grid=220)


def ticket():
    """The cash counter: an admission ticket with a printed edge."""
    w, h = 4.4, 1.5
    paper = mat("#FFF1D0", rough=0.7, grain="paper", bump=0.05, wear=0.25)
    ink = mat("#D8232F", rough=0.8, wear=0, bump=0)
    slab(ticket_shape(w, h, 0.23, 0.12), 0.16, paper, bevel=0.035, grid=420)
    outer, inner = ticket_shape(w - 0.24, h - 0.24, 0.23, 0.07), ticket_shape(w - 0.34, h - 0.34, 0.23, 0.05)
    slab(outer, 0.012, ink, [list(reversed(inner))], bevel=0.003, loc=(0, -0.083, 0), grid=420)


def plaque():
    """A dark enamel plate with a brass rim: the stars, the clock."""
    w, h, r = 2.4, 1.4, 0.42
    g = brass("#FFC93A", 0.3)
    dark = mat("#2A0C26", rough=0.55, wear=0.0, bump=0.0, coat=0.0, shine=0.08)
    slab(rect_shape(w, h, r), 0.26, g, bevel=0.09, grid=220)
    slab(rect_shape(w - 0.20, h - 0.20, r - 0.09), 0.26, dark, bevel=0.05, loc=(0, -0.02, 0), grid=220)


def card(face="#FFF3D9", edge="#C99B5E", line="#EBCB95"):
    """A sheet of card stock with a printed line, for menu rows."""
    w, h, r = 2.4, 1.6, 0.20
    slab(rect_shape(w, h, r), 0.20, mat(face, rough=0.75, grain="paper", bump=0.03, wear=0.2, key=f"card{face}"), bevel=0.05, grid=240)
    outer, inner = rect_shape(w - 0.18, h - 0.18, r - 0.07), rect_shape(w - 0.23, h - 0.23, r - 0.09)
    slab(outer, 0.012, mat(line, rough=0.8, wear=0, bump=0), [list(reversed(inner))], bevel=0.003, loc=(0, -0.10, 0), grid=240)


def frame():
    """The menu's board: a red lacquered frame with a brass bead round a dark
    velvet back."""
    w, h, r = 3.0, 3.0, 0.42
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
    w, h, r = 3.4, 1.7, 0.36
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


def cross_shape(size, arm):
    a, b = arm / 2, size / 2
    corners = [(-a, -b), (a, -b), (a, -a), (b, -a), (b, a), (a, a), (a, b), (-a, b), (-a, a), (-b, a), (-b, -a), (-a, -a)]
    return rounded(corners, arm * 0.42)


def close():
    """The red X."""
    red = mat("#E3262F", rough=0.34, coat=0.12, shine=0.25, wear=0.4, bump=0.0)
    rim = mat("#2A1226", rough=0.6, wear=0, bump=0)
    white = mat("#FFF6E6", rough=0.4, wear=0.1, bump=0, coat=0.2)
    slab(rect_shape(1.62, 1.62, 0.46), 0.12, rim, bevel=0.05, loc=(0, 0.06, 0))
    slab(rect_shape(1.52, 1.52, 0.42), 0.46, red, bevel=0.14, loc=(0, -0.23, 0))
    slab(cross_shape(0.94, 0.25), 0.16, white, bevel=0.07, loc=(0, -0.50, 0), rot=(0, 45, 0))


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
    w, h = 2.6, 0.72
    g = brass("#FFC93A", 0.3)
    slot = mat("#240A20", rough=0.7, wear=0, bump=0, shine=0.05)
    slab(rect_shape(w, h, h / 2), 0.24, g, [list(reversed(rect_shape(w - 0.22, h - 0.22, (h - 0.22) / 2)))], bevel=0.05, grid=300)
    slab(rect_shape(w - 0.16, h - 0.16, (h - 0.16) / 2), 0.05, slot, bevel=0.01, loc=(0, 0.06, 0), grid=300)


PARTS = {
    **{f"key_{s}": (lambda s=s: key(s), (264, 184), 26) for s in BUTTONS},
    **{f"key_{s}_down": (lambda s=s: key(s, True), (264, 184), 26) for s in BUTTONS},
    "ticket": (ticket, (464, 176), 16),
    "plaque": (plaque, (264, 164), 16),
    "card": (card, (264, 184), 16),
    "card_gold": (lambda: card("#FFDF7E", "#B06A10", "#E59A1E"), (264, 184), 16),
    "card_dim": (lambda: card("#C9BBB4", "#8A7A78", "#A89A96"), (264, 184), 16),
    "frame": (frame, (320, 320), 14),
    "sign": (sign, (360, 196), 16),
    "close": (close, (184, 196), 26),
    "badge": (badge, (168, 168), 14),
    "bulb_on": (lambda: bulb(True), (136, 136), 12),
    "bulb_off": (lambda: bulb(False), (136, 136), 12),
    "bar": (bar, (280, 92), 14),
}
