"""More of the HUD's props: signs and arrows, food, the workers' tools, build
mode's tabs. Same rules as props.py."""
import math
import random

from kit3d import *  # noqa: F401,F403
import kit3d as K
from props import FONT_SIGN, bill, coin, star_solid, striped_cup, bucket

import bmesh
import bpy
from mathutils import Vector

FONT_ROUND = font("Fredoka.ttf")


def gold_paint():
    return mat("#FFC81A", rough=0.26, metal=0.25, wear=0.7, coat=0.5, bump=0.02)


def blue_paint():
    return mat("#2F86E8", rough=0.3, wear=0.6, coat=0.45, bump=0.02)


def velvet():
    return mat("#D01C2E", rough=0.8, grain="felt", bump=0.22, wear=0.3)


def smooth_profile(points, steps=6):
    """Catmull-Rom through a lathe's points."""
    out = []
    n = len(points)
    for i in range(n - 1):
        p0, p1, p2, p3 = (Vector(points[max(0, min(n - 1, k))]) for k in (i - 1, i, i + 1, i + 2))
        for j in range(steps):
            t = j / steps
            q = 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t**3)
            out.append((max(0.0, q.x), q.y))
    out.append(tuple(points[-1]))
    return out


# SIGNS ---------------------------------------------------------------------------------
def check():
    pts = rounded([(-1.15, 0.12), (-0.74, 0.52), (-0.32, 0.08), (0.78, 1.10), (1.18, 0.68), (-0.32, -0.80)], 0.13)
    slab(pts, 0.46, mat("#43C433", rough=0.28, coat=0.5, wear=0.55, bump=0.02), bevel=0.15)


def cross():
    a, b = 0.27, 1.12
    pts = rounded([(-a, -b), (a, -b), (a, -a), (b, -a), (b, a), (a, a), (a, b), (-a, b), (-a, a), (-b, a), (-b, -a), (-a, -a)], 0.12)
    slab(pts, 0.42, mat("#FFF4E0", rough=0.35, coat=0.3, wear=0.2, bump=0.01), bevel=0.14, rot=(0, 45, 0))


def arrow():
    slab(arrow_shape(1.9, 2.3, shaft=0.44, head=0.50, soft=0.12), 0.56, gold_paint(), bevel=0.17, rot=(0, 180, 0))


def _bent(points, width, head, material, thick=0.46, flip=False):
    """A curved arrow: a thick band along `points` that ends in a head."""
    pts = [Vector((-x if flip else x, z)) for x, z in points]
    left, right = [], []
    n = len(pts)
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        s = Vector((-d.y, d.x)) * width / 2
        left.append(p + s)
        right.append(p - s)
    d = (pts[-1] - pts[-2]).normalized()
    s = Vector((-d.y, d.x))
    tip = pts[-1] + d * head * 0.92
    ring = left + [pts[-1] + s * head * 0.62, tip, pts[-1] - s * head * 0.62] + list(reversed(right))
    # Round the tail and the head's corners only: the band is smooth already.
    k = len(left)
    out = []
    for i, p in enumerate(ring):
        if i in (0, len(ring) - 1) or k <= i <= k + 2:
            a, b = ring[i - 1], ring[(i + 1) % len(ring)]
            da, db = a - p, b - p
            cut = 0.10
            q, e = p + da.normalized() * min(cut, da.length * 0.45), p + db.normalized() * min(cut, db.length * 0.45)
            for t in (0, 0.25, 0.5, 0.75, 1):
                out.append(tuple((1 - t) ** 2 * q + 2 * t * (1 - t) * p + t * t * e))
        else:
            out.append(tuple(p))
    slab(out, thick, material, bevel=0.14)


def turn(left):
    arc = [(0.86 * math.cos(math.radians(a)), 0.86 * math.sin(math.radians(a))) for a in range(-52, 201, 7)]
    if not left:
        _bent(arc, 0.40, 0.84, blue_paint(), flip=True)
    else:
        _bent(arc, 0.40, 0.84, blue_paint())


def undo():
    band = [(-0.75, -0.72), (0.10, -0.72)]
    band += [(0.30 + 0.62 * math.cos(math.radians(a)), -0.10 + 0.62 * math.sin(math.radians(a))) for a in range(-80, 81, 8)]
    band += [(0.10, 0.52), (-0.38, 0.52)]
    _bent(band, 0.40, 0.88, blue_paint())


def sparkle():
    pts = []
    for i in range(48):
        a = 2 * math.pi * i / 48
        r = 1.2 * (abs(math.cos(a)) ** 0.62 + abs(math.sin(a)) ** 0.62) ** (-1 / 0.62)
        r = max(r, 0.30)
        pts.append((r * math.cos(a), r * math.sin(a)))
    slab(pts, 0.5, mat("#FFE27A", rough=0.25, coat=0.6, wear=0.3, emit=0.15), bevel=0.22)
    slab([(x * 0.34 + 0.86, z * 0.34 + 0.74) for x, z in pts], 0.24, mat("#FFF6D8", rough=0.25, coat=0.6, wear=0.2, emit=0.2), bevel=0.10)


def question():
    words("?", 2.9, mat("#E3262F", rough=0.3, coat=0.5, wear=0.4), FONT_SIGN, thick=0.24, bevel=0.07)


def lock():
    g = gold_paint()
    s = steel("#C3CEDC", 0.26)
    tube([(-0.48, 0, 0.35), (-0.48, 0, 0.92), (-0.34, 0, 1.24), (0, 0, 1.38), (0.34, 0, 1.24), (0.48, 0, 0.92), (0.48, 0, 0.35)], 0.17, s)
    slab(rect_shape(1.72, 1.36, 0.34), 0.86, g, bevel=0.20, loc=(0, 0, -0.18))
    ink = mat(INK, rough=0.5, wear=0)
    slab(circle_shape(0.20, 32, (0, -0.02)), 0.08, ink, bevel=0.02, loc=(0, -0.42, 0))
    slab(rounded([(-0.09, -0.02), (0.09, -0.02), (0.14, -0.50), (-0.14, -0.50)], 0.04), 0.08, ink, bevel=0.02, loc=(0, -0.42, 0))


def pin():
    """A plot of grass with a red pin in it: land."""
    grass = mat("#58B947", rough=0.85, wear=0.35, grain="felt", bump=0.4)
    soil = mat("#9A5A34", rough=0.9, wear=0.3, bump=0.2)
    box((2.3, 2.3, 0.40), soil, loc=(0, 0, 0.20), bevel=0.08)
    box((2.34, 2.34, 0.26), grass, loc=(0, 0, 0.46), bevel=0.10)
    red = mat("#E3262F", rough=0.25, coat=0.6, wear=0.35)
    lathe([(0, 0.55), (0.10, 0.72), (0.34, 1.20), (0.66, 1.72), (0.80, 2.14), (0.74, 2.52), (0.50, 2.82), (0.2, 2.93), (0, 2.95)], red, close=False)
    slab(circle_shape(0.34), 0.20, mat("#FFF6E4", rough=0.4, wear=0), bevel=0.07, loc=(-0.31, -0.66, 2.18), rot=(-4, 0, -24))


# MONEY -----------------------------------------------------------------------------------
def one_coin():
    coin(1.0)


def award():
    """A golden popcorn statue on a dark base: the cinema awards."""
    rnd = random.Random(3)
    g = gold_paint()
    dark = mat("#3A1838", rough=0.35, coat=0.4, wear=0.4)
    cyl(0.82, 0.30, dark, loc=(0, 0, 0.15), bevel=0.05)
    cyl(0.66, 0.26, dark, loc=(0, 0, 0.43), bevel=0.05)
    slab(rect_shape(0.62, 0.20, 0.04), 0.06, g, bevel=0.02, loc=(0, -0.80, 0.16))
    striped_cup([(0.42, 0), (0.43, 0.03), (0.64, 1.02), (0.60, 1.02)], 12, (g, mat("#FFE79A", rough=0.28, metal=0.2, coat=0.5)), 8, loc=(0, 0, 0.56))
    torus(0.64, 0.05, g, loc=(0, 0, 1.58))
    from kit3d import popcorn_heap

    popcorn_heap(0.52, 1.50, rnd, size=0.32, count=26, dome=0.40)
    for x in (-1, 1):
        tube([(x * 0.52, 0, 0.86), (x * 0.92, 0, 0.98), (x * 1.0, 0, 1.30), (x * 0.66, 0, 1.44)], 0.075, g)
    star_solid(0.40, 0.18, g, loc=(0, -0.05, 2.36), bevel=0.02)


# FOOD ------------------------------------------------------------------------------------
def hotdog():
    bun = mat("#E9A552", rough=0.6, wear=0.25, bump=0.06)
    meat = mat("#C8402B", rough=0.28, coat=0.5, wear=0.3)
    g = empty((0, 0, 0), (0, -20, 0))
    ball(1.0, bun, loc=(0, 0.42, -0.10), scale=(1.34, 0.42, 0.52), parent=g)
    ball(1.0, bun, loc=(0, -0.40, -0.22), scale=(1.34, 0.42, 0.46), parent=g)
    tube([(-1.46, 0, 0.20), (-0.8, 0, 0.12), (0, 0, 0.09), (0.8, 0, 0.12), (1.46, 0, 0.20)], 0.36, meat, g)
    for x in (-1.46, 1.46):
        ball(0.36, meat, loc=(x, 0, 0.20), parent=g)
    zig = [(-1.28 + i * 0.232, -0.13 + (0.16 if i % 2 else -0.16), 0.45 + 0.05 * abs(i - 5.5) / 5.5) for i in range(12)]
    tube(zig, 0.085, mat("#FFD21F", rough=0.25, coat=0.6, wear=0), g)


def nachos():
    rnd = random.Random(5)
    red, cream = mat(RED, rough=0.45, coat=0.2, wear=0.2), mat(CREAM, rough=0.5, wear=0.1)
    striped_cup([(0.66, 0), (0.68, 0.03), (1.06, 0.84), (1.0, 0.84), (0.96, 0.70)], 14, (red, cream), 8, loc=(0, 0, 0))
    chip = mat("#F7B53A", rough=0.6, wear=0.45, bump=0.25)
    cheese = mat("#FF9D14", rough=0.22, coat=0.7, wear=0.0)
    spots = [(-0.52, 0.20, 1.10, -24), (0.50, 0.22, 1.12, 22), (0.0, 0.34, 1.34, 4), (-0.24, -0.16, 1.10, 14), (0.34, -0.24, 1.02, -12), (-0.66, -0.24, 0.92, -40), (0.72, -0.20, 0.94, 36)]
    for x, y, z, r in spots:
        t = rounded([(-0.52, -0.40), (0.52, -0.40), (0, 0.62)], 0.10)
        slab(t, 0.13, chip, bevel=0.05, loc=(x, y, z), rot=(rnd.uniform(-16, 6), r, rnd.uniform(-14, 14)))
    lathe([(0, 0.95), (0.62, 0.92), (0.80, 0.84), (0.80, 0.74), (0, 0.70)], cheese, scale=(1.08, 1.0, 1))
    for x, y, h in ((-0.30, -0.98, 0.34), (0.16, -1.02, 0.48), (0.58, -0.84, 0.26)):
        tube([(x, y * 0.80, 0.90), (x, y * 0.97, 0.80), (x, y * 0.97, 0.80 - h)], 0.115, cheese)
    for x, y, z in ((-0.05, -0.62, 1.02), (0.55, -0.42, 1.06), (-0.55, -0.50, 1.0)):
        torus(0.105, 0.05, mat("#3F9A3A", rough=0.4, coat=0.3, wear=0.1), loc=(x, y, z), rot=(28, 0, 0))


def wings():
    crust = mat("#D06A1E", rough=0.42, coat=0.35, wear=0.45, bump=0.9)
    bone = mat("#FFF4E0", rough=0.45, wear=0.1)

    def leg(loc, rot, flip):
        g = empty(loc, rot)
        prof = smooth_profile([(0, -0.55), (0.22, -0.54), (0.30, -0.36), (0.44, -0.04), (0.64, 0.34), (0.68, 0.66), (0.52, 0.96), (0.26, 1.10), (0, 1.13)])
        ob = lathe(prof, crust, parent=g, scale=(1, 0.86, 1))
        for v in ob.data.vertices:
            v.co += v.co.normalized() * K.mnoise.noise(v.co * 4.0) * 0.07
        cyl(0.125, 0.62, bone, loc=(0, 0, -0.78), parent=g, bevel=0.02)
        for x in (-0.12, 0.12):
            ball(0.165, bone, loc=(x, 0, -1.12), parent=g)

    leg((0.38, 0.20, 0.05), (0, 34, 0), 1)
    leg((-0.34, -0.22, 0), (0, -30, 0), -1)


# THE WORKERS' TOOLS ------------------------------------------------------------------------
def register():
    red = mat("#D8232F", rough=0.32, coat=0.4, wear=0.55)
    dark = mat("#7E1020", rough=0.4, wear=0.3)
    cream = mat(CREAM, rough=0.5, wear=0.2)
    g = brass()
    box((2.3, 1.6, 0.58), red, loc=(0, 0, 0.29), bevel=0.09)
    box((1.9, 0.10, 0.34), dark, loc=(0, -0.80, 0.28), bevel=0.05)
    box((0.62, 0.14, 0.12), g, loc=(0, -0.86, 0.28), bevel=0.05)
    # The sloped keyboard.
    bm = bmesh.new()
    a = [(-0.98, -0.66, 0.56), (0.98, -0.66, 0.56), (0.98, 0.66, 0.56), (-0.98, 0.66, 0.56)]
    b = [(-0.92, -0.50, 0.76), (0.92, -0.50, 0.76), (0.86, 0.58, 1.58), (-0.86, 0.58, 1.58)]
    va, vb = [bm.verts.new(v) for v in a], [bm.verts.new(v) for v in b]
    bm.faces.new(list(reversed(va)))
    bm.faces.new(vb)
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((va[i], va[j], vb[j], vb[i]))
    ob = K._mesh("Slope", bm)
    K._finish(ob, red, 0.08)
    lean = math.degrees(math.atan2(0.82, 1.08))
    keys = empty((0, 0.02, 1.16), (lean, 0, 0))
    for r in range(3):
        for c in range(4):
            col = gold_paint() if (r, c) == (0, 3) else cream
            cyl(0.145, 0.20, col, loc=(-0.57 + c * 0.38, -0.36 + r * 0.36, 0.08), parent=keys, bevel=0.05, steps=32)
    # The window with the price flag.
    box((1.46, 0.36, 0.80), red, loc=(0, 0.52, 1.92), bevel=0.12)
    box((1.16, 0.10, 0.50), mat("#2A1226", rough=0.3, coat=0.5, wear=0), loc=(0, 0.33, 1.94), bevel=0.04)
    words("$$$", 0.50, mat("#8CFF6A", rough=0.4, wear=0, emit=1.2), FONT_ROUND, thick=0.02, bevel=0.012, loc=(0, 0.25, 1.93))
    tube([(1.16, 0.10, 0.9), (1.42, 0.05, 1.0), (1.46, 0.0, 1.55)], 0.07, g)
    ball(0.16, mat(INK, rough=0.3, coat=0.4), loc=(1.46, 0, 1.68))


def broom():
    wood = mat(WOOD_LIGHT, rough=0.5, grain="wood", bump=0.15)
    straw = mat("#F6B73C", rough=0.75, wear=0.5, bump=0.3)
    red = mat("#D8232F", rough=0.5, wear=0.35)
    g = empty((0, 0, 0), (0, 32, 0))
    tube([(0, 0, 0.45), (0, 0, 2.75)], 0.125, wood, g, smooth=False)
    ball(0.135, wood, loc=(0, 0, 2.75), parent=g)
    lathe([(0.20, 0.62), (0.30, 0.52), (0.42, 0.24), (0.42, 0.10)], red, parent=g, scale=(1.2, 0.7, 1), bevel=0.03)
    rnd = random.Random(8)
    for i in range(46):
        u = (i + 0.5) / 46 * 2 - 1
        y = rnd.uniform(-0.16, 0.16)
        top = (u * 0.44, y, 0.14)
        mid = (u * 0.70, y * 1.5, -0.40)
        end = (u * 1.04 + rnd.uniform(-0.03, 0.03), y * 1.7, -1.02 - 0.12 * (1 - u * u) + rnd.uniform(-0.05, 0.05))
        tube([top, mid, end], 0.075, straw, g, taper=[0.9, 1.1, 0.8])
    for z in (-0.02, -0.22):
        k = 0.50 + (-z) * 0.55
        torus(1.0, 0.045, red, loc=(0, 0, z), scale=(k, 0.27, 1), parent=g)


def scoop():
    """A popcorn scoop, heaped: the snack worker."""
    rnd = random.Random(12)
    s = mat("#DCE4EE", rough=0.3, metal=0.25, wear=0.4, coat=0.4, bump=0.02)
    g = empty((0, 0, 0), (0, -28, 0))
    # A scoop that opens towards us: half a bucket.
    outer = lathe([(0, -0.62), (0.50, -0.58), (0.80, -0.34), (0.96, 0.10), (1.02, 0.40)], s, parent=g, scale=(1.0, 0.80, 1), close=False)
    so = outer.modifiers.new("Solid", "SOLIDIFY")
    so.thickness = 0.09
    torus(1.02, 0.06, s, loc=(0, 0, 0.40), scale=(1.0, 0.80, 1), parent=g)
    for p in popcorn_heap(0.9, 0.12, rnd, size=0.46, count=30, dome=0.66, parent=g, rx=0.86, ry=0.66):
        pass
    tube([(0.86, 0.06, -0.10), (1.22, 0.06, -0.22), (1.42, 0.06, -0.30)], 0.12, s, g)
    tube([(1.36, 0.06, -0.28), (2.22, 0.06, -0.60)], 0.19, mat("#D8232F", rough=0.35, coat=0.4, wear=0.4), g, smooth=False)
    ball(0.20, mat("#D8232F", rough=0.35, coat=0.4, wear=0.4), loc=(2.22, 0.06, -0.60), parent=g)


# BUILD MODE ----------------------------------------------------------------------------------
def bell():
    g = gold_paint()
    lathe([(1.02, 0.30), (1.04, 0.36), (0.98, 0.62), (0.78, 0.96), (0.46, 1.18), (0.16, 1.25), (0, 1.26)], g, bevel=0.02)
    cyl(0.10, 0.22, g, loc=(0, 0, 1.34), bevel=0.03)
    ball(0.17, g, loc=(0, 0, 1.52))
    cyl(1.22, 0.30, mat("#7A2436", rough=0.4, coat=0.4, wear=0.5), loc=(0, 0, 0.15), bevel=0.09)


def _seat(loc=(0, 0, 0), parent=None, arms=(-1, 1)):
    v = velvet()
    dark = mat("#3A1830", rough=0.5, wear=0.4, coat=0.2)
    g = empty(loc, parent=parent)
    slab(rounded([(-0.52, 0), (0.52, 0), (0.56, 1.24), (0.34, 1.52), (-0.34, 1.52), (-0.56, 1.24)], 0.20), 0.36, v, bevel=0.15, loc=(0, 0.36, 0.40), rot=(-8, 0, 0), parent=g)
    slab(rounded([(-0.36, 0.16), (0.36, 0.16), (0.40, 1.10), (0.20, 1.30), (-0.20, 1.30), (-0.40, 1.10)], 0.14), 0.14, mat("#E8404C", rough=0.8, grain="felt", bump=0.2, wear=0.3), bevel=0.06, loc=(0, 0.14, 0.42), rot=(-8, 0, 0), parent=g)
    box((1.02, 0.96, 0.34), v, loc=(0, -0.16, 0.52), bevel=0.14, parent=g)
    box((0.86, 0.80, 0.30), dark, loc=(0, -0.06, 0.20), bevel=0.05, parent=g)
    for x in arms:
        box((0.24, 1.10, 0.20), dark, loc=(x * 0.68, -0.14, 0.92), bevel=0.08, parent=g)
        box((0.18, 0.86, 0.86), dark, loc=(x * 0.68, -0.02, 0.44), bevel=0.06, parent=g)
        cyl(0.10, 0.06, mat(INK, rough=0.6, wear=0), loc=(x * 0.68, -0.48, 1.02), parent=g, bevel=0.01, steps=32)
    return g


def seat():
    _seat()


def seat_row():
    for i in range(3):
        _seat((i * 1.36, 0, 0), arms=(-1, 1) if i == 0 else (1,))


def screen():
    v = velvet()
    g = gold_paint()
    lit = mat("#8FE3FF", rough=0.4, wear=0, bump=0, emit=0.55)
    box((2.7, 0.14, 1.7), mat("#1C1230", rough=0.6), loc=(0, 0.10, 1.02), bevel=0.05)
    box((2.3, 0.08, 1.40), lit, loc=(0, 0.02, 1.02), bevel=0.02)
    slab(rounded([(-0.34, -0.42), (-0.34, 0.42), (0.44, 0)], 0.10), 0.12, mat("#FFFFFF", rough=0.4, wear=0, emit=0.4), bevel=0.04, loc=(0, -0.08, 1.02))

    def curtain(side):
        n = 5
        for i in range(n):
            x = side * (1.52 - i * 0.17)
            w = 0.135
            top, mid, low = (x, -0.14, 1.96), (x + side * i * 0.055, -0.20, 0.90), (x + side * i * 0.02, -0.18, 0.06)
            tube([top, mid, low], w, v)
        tube([(side * 1.70, -0.30, 0.82), (side * 1.20, -0.36, 0.86)], 0.07, g)

    curtain(-1)
    curtain(1)
    for i in range(7):
        ball(0.27, v, loc=(-1.32 + i * 0.44, -0.18, 1.94), scale=(1.0, 0.6, 0.95))
    tube([(-1.74, -0.10, 2.10), (1.74, -0.10, 2.10)], 0.085, g, smooth=False)
    for x in (-1.78, 1.78):
        ball(0.15, g, loc=(x, -0.10, 2.10))


def bricks():
    rnd = random.Random(2)
    mortar = mat("#F2D9BE", rough=0.9, wear=0.1)
    box((2.44, 0.62, 1.86), mortar, loc=(0, 0.02, 0.96), bevel=0.04)
    tones = ["#D4482F", "#C23B28", "#E05A3A"]
    for r in range(4):
        y0 = 0.27 + r * 0.46
        shift = 0 if r % 2 == 0 else 0.42
        edges = [-1.26, *[x for x in (-0.84 + shift + k * 0.84 for k in range(4)) if -1.2 < x < 1.2], 1.26]
        for a, b in zip(edges, edges[1:]):
            if b - a < 0.2:
                continue
            box((b - a - 0.07, 0.80, 0.39), mat(rnd.choice(tones), rough=0.75, wear=0.45, bump=0.25), loc=((a + b) / 2, rnd.uniform(-0.03, 0.03), y0), bevel=0.055)


def tiles():
    a, b = mat("#FFF0D2", rough=0.3, coat=0.4, wear=0.3), mat("#D8232F", rough=0.3, coat=0.4, wear=0.3)
    base = mat("#5B2A3A", rough=0.7, wear=0.3)
    box((2.5, 2.5, 0.34), base, loc=(0, 0, 0.10), bevel=0.07)
    for i in range(3):
        for j in range(3):
            box((0.79, 0.79, 0.20), a if (i + j) % 2 == 0 else b, loc=(-0.82 + i * 0.82, -0.82 + j * 0.82, 0.34), bevel=0.05)


def _leaf(length, width, material, bend, parent, rot, loc=(0, 0, 0)):
    bm = bmesh.new()
    rows, cols = 14, 6
    grid = []
    for i in range(rows + 1):
        t = i / rows
        w = width * (math.sin(math.pi * min(1, t * 0.92 + 0.06)) ** 0.8)
        row = []
        for j in range(cols + 1):
            u = j / cols * 2 - 1
            z = length * t * (1 - 0.25 * bend * t)
            y = -bend * length * 0.55 * t * t + 0.16 * width * abs(u) ** 1.5
            row.append(bm.verts.new((u * w / 2, y, z)))
        grid.append(row)
    for i in range(rows):
        for j in range(cols):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    ob = K._mesh("Leaf", bm)
    K._finish(ob, material)
    so = ob.modifiers.new("Solid", "SOLIDIFY")
    so.thickness = 0.07
    b = ob.modifiers.new("Bevel", "BEVEL")
    b.width = 0.02
    return K._place(ob, loc, rot, None, parent)


def plant():
    pot = mat("#D8232F", rough=0.4, coat=0.3, wear=0.45)
    lathe([(0.52, 0), (0.54, 0.04), (0.72, 0.84), (0.72, 0.86)], pot, bevel=0.02)
    lathe([(0.80, 0.80), (0.82, 0.84), (0.82, 1.02), (0.78, 1.05), (0, 1.0)], pot, bevel=0.03)
    cyl(0.70, 0.06, mat("#5A3422", rough=0.95, wear=0), loc=(0, 0, 1.03), bevel=0.01)
    tones = [mat("#3FAE45", rough=0.4, coat=0.2, wear=0.3), mat("#2F8F3E", rough=0.4, coat=0.2, wear=0.3), mat("#62C554", rough=0.4, coat=0.2, wear=0.3)]
    for i in range(9):
        a = i * 137.5
        ring = 0 if i < 4 else 1
        _leaf(1.75 if ring == 0 else 1.5, 0.56, tones[i % 3], 0.55 if ring == 0 else 1.05, None, (18 if ring == 0 else 34, 0, a), (0, 0, 1.0))


def palette():
    wood = mat("#DE9F58", rough=0.5, grain="wood", bump=0.12, wear=0.35)
    pts = []
    for i in range(60):
        a = 2 * math.pi * i / 60
        r = 1.0 + 0.10 * math.cos(2 * a) - 0.16 * math.exp(-(((math.degrees(a) - 318) / 16) ** 2))
        pts.append((1.28 * r * math.cos(a), 1.02 * r * math.sin(a)))
    slab(pts, 0.24, wood, [list(reversed(circle_shape(0.20, 28, (0.58, -0.46))))], bevel=0.09)
    for (x, z), c in zip(((-0.86, -0.12), (-0.62, 0.52), (0.02, 0.70), (0.66, 0.44), (-0.34, -0.56)), ("#E3262F", "#FFC81A", "#4DBB3A", "#2F86E8", "#B936C9")):
        ball(0.27, mat(c, rough=0.16, coat=0.9, wear=0.1), loc=(x, -0.13, z), scale=(1.0, 0.5, 0.92))
    br = empty((0.62, -0.32, 0.02), (0, 48, 0))
    tube([(0, 0, -1.1), (0, 0, 0.62)], 0.085, mat("#2F86E8", rough=0.3, coat=0.4), br, smooth=False)
    cyl(0.115, 0.30, steel(), loc=(0, 0, 0.72), parent=br, bevel=0.02)
    lathe([(0.11, 0.84), (0.17, 1.02), (0.14, 1.22), (0.03, 1.46), (0, 1.48)], mat("#E3262F", rough=0.35, coat=0.5, wear=0.1), parent=br)


def cardboard():
    kraft = mat("#D29A5C", rough=0.85, grain="paper", bump=0.10, wear=0.35)
    box((1.9, 1.5, 1.3), kraft, loc=(0, 0, 0.65), bevel=0.05)
    tape = mat("#F4D9A6", rough=0.4, wear=0.1)
    box((0.36, 1.54, 0.03), tape, loc=(0, 0, 1.30), bevel=0.008)
    box((0.36, 0.03, 0.46), tape, loc=(0, -0.76, 1.09), bevel=0.008)
    star_solid(0.26, 0.05, mat("#8E5524", rough=0.9, wear=0), loc=(-0.56, -0.74, 0.42), bevel=0.01)


def lamp():
    g = gold_paint()
    shade = mat("#E3262F", rough=0.6, wear=0.3, emit=0.10)
    glow = mat("#FFE9A0", rough=0.4, wear=0, emit=2.2)
    cyl(0.60, 0.16, g, loc=(0, 0, 0.08), bevel=0.05)
    tube([(0, 0, 0.10), (0, 0, 1.7)], 0.085, g, smooth=False)
    ball(0.17, g, loc=(0, 0, 0.62))
    lathe([(1.02, 1.30), (0.56, 2.24)], shade, close=False).modifiers.new("Solid", "SOLIDIFY").thickness = 0.06
    torus(1.02, 0.05, g, loc=(0, 0, 1.30))
    torus(0.56, 0.05, g, loc=(0, 0, 2.24))
    ball(0.42, glow, loc=(0, 0, 1.52))


def now_showing():
    """A letter board on two posts, with bulbs: naming the cinema, films."""
    red = mat("#C8182A", rough=0.32, coat=0.4, wear=0.45)
    g = gold_paint()
    lit = mat("#FFF4DA", rough=0.6, wear=0, bump=0, emit=0.35)
    for x in (-0.86, 0.86):
        cyl(0.11, 1.0, g, loc=(x, 0.05, 0.42), bevel=0.02)
        cyl(0.26, 0.12, g, loc=(x, 0.05, 0.0), bevel=0.04)
    slab(rect_shape(2.7, 1.62, 0.26), 0.42, red, bevel=0.12, loc=(0, 0, 1.62))
    slab(rect_shape(2.10, 1.02, 0.10), 0.10, lit, bevel=0.02, loc=(0, -0.20, 1.62))
    words("NOW", 0.86, mat("#241018", rough=0.6, wear=0), font("Oswald.ttf"), thick=0.03, bevel=0.006, loc=(0, -0.27, 1.63), spacing=1.06)
    bulb = mat("#FFE07A", rough=0.2, wear=0, emit=1.4)
    for i in range(8):
        x = -1.13 + i * 2.26 / 7
        for z in (0.95, 2.29):
            ball(0.085, bulb, loc=(x, -0.22, z))
    for z in (1.29, 1.62, 1.95):
        for x in (-1.21, 1.21):
            ball(0.085, bulb, loc=(x, -0.22, z))


def poster():
    g = gold_paint()
    slab(rect_shape(1.62, 2.30, 0.10), 0.20, g, bevel=0.06)
    slab(rect_shape(1.34, 2.02, 0.03), 0.06, mat("#2B4FB0", rough=0.5, wear=0), bevel=0.01, loc=(0, -0.10, 0))
    slab(circle_shape(0.52), 0.03, mat("#FFC81A", rough=0.5, wear=0), bevel=0.008, loc=(0, -0.13, 0.24))
    star_solid(0.40, 0.12, mat("#E3262F", rough=0.4, coat=0.3), loc=(0, -0.15, 0.24), bevel=0.02)
    for z, w in ((-0.52, 1.0), (-0.74, 0.7)):
        slab(rect_shape(w, 0.13, 0.05), 0.04, mat("#FFF4E0", rough=0.5, wear=0), bevel=0.01, loc=(0, -0.13, z))


def projector():
    body = mat("#4A5670", rough=0.35, coat=0.3, wear=0.6)
    dark = mat("#262C3E", rough=0.5, wear=0.3)
    g = gold_paint()
    box((1.7, 0.86, 1.0), body, loc=(0, 0, 0.52), bevel=0.12)
    box((1.9, 1.0, 0.16), dark, loc=(0, 0, 0.0), bevel=0.05)
    for x, z, r in ((-0.50, 1.52, 0.60), (0.62, 1.40, 0.50)):
        holes = [list(reversed(circle_shape(r * 0.20, 20, (r * 0.56 * math.cos(math.radians(a)), r * 0.56 * math.sin(math.radians(a)))))) for a in range(90, 450, 72)]
        slab(circle_shape(r), 0.26, mat("#D8232F", rough=0.35, coat=0.4, wear=0.5), holes, bevel=0.06, loc=(x, 0, z))
        cyl(r * 0.88, 0.12, dark, loc=(x, 0.02, z), rot=(90, 0, 0), bevel=0.02)
        cyl(r * 0.18, 0.36, g, loc=(x, 0, z), rot=(90, 0, 0), bevel=0.03)
    cyl(0.32, 0.46, dark, loc=(-1.02, 0, 0.60), rot=(0, 90, 0), bevel=0.05)
    cyl(0.38, 0.12, g, loc=(-1.24, 0, 0.60), rot=(0, 90, 0), bevel=0.04)
    ball(0.26, mat("#FFF3B8", rough=0.2, wear=0, emit=1.6), loc=(-1.24, 0, 0.60), scale=(0.5, 1, 1))
    star_solid(0.20, 0.08, g, loc=(0.42, -0.44, 0.52), bevel=0.01)


def room():
    """Two walls, a floor and a door: a whole room at once."""
    wall = mat("#FFE3B8", rough=0.6, wear=0.3)
    red = mat("#D8232F", rough=0.5, wear=0.35)
    wood = mat(WOOD_LIGHT, rough=0.5, grain="wood", bump=0.12)
    box((2.4, 2.4, 0.18), wood, loc=(0, 0, 0.09), bevel=0.05)
    box((2.4, 0.18, 1.6), wall, loc=(0, 1.11, 0.96), bevel=0.05)
    box((0.18, 2.4, 1.6), wall, loc=(1.11, 0, 0.96), bevel=0.05)
    box((2.44, 0.26, 0.18), red, loc=(0, 1.11, 1.80), bevel=0.05)
    box((0.26, 2.40, 0.18), red, loc=(1.10, -0.02, 1.785), bevel=0.05)
    box((0.80, 0.10, 1.20), red, loc=(-0.36, 0.99, 0.78), bevel=0.04)
    ball(0.075, gold_paint(), loc=(-0.10, 0.90, 0.76))
    box((0.12, 0.84, 0.62), mat("#8FE3FF", rough=0.2, wear=0, emit=0.4), loc=(1.0, -0.05, 1.10), bevel=0.02)
    for dy, dz, sy, sz in ((-0.05, 1.44, 0.98, 0.10), (-0.05, 0.76, 0.98, 0.10), (-0.50, 1.10, 0.10, 0.76), (0.40, 1.10, 0.10, 0.76), (-0.05, 1.10, 0.07, 0.68)):
        box((0.12, sy, sz), mat("#FFF8EA", rough=0.4), loc=(0.97, dy, dz), bevel=0.02)
    _seat((-0.30, -0.10, 0.18)).scale = (0.62, 0.62, 0.62)


def stairs():
    wood = mat(WOOD_LIGHT, rough=0.5, grain="wood", bump=0.12)
    red = velvet()
    g = gold_paint()
    n = 5
    for i in range(n):
        h = 0.36 * (i + 1)
        y = i * 0.42
        box((1.7, 0.44, h), wood, loc=(0, y, h / 2), bevel=0.035)
        box((0.96, 0.46, 0.05), red, loc=(0, y - 0.01, h + 0.02), bevel=0.015)
        box((0.96, 0.05, 0.36), red, loc=(0, y - 0.225, h - 0.17), bevel=0.015)
    for x in (-0.80, 0.80):
        for i in (0, 2, 4):
            cyl(0.06, 0.80, g, loc=(x, i * 0.42, 0.36 * (i + 1) + 0.40), bevel=0.01, steps=24)
        tube([(x, -0.06, 1.12), (x, 1.74, 2.64)], 0.075, g, smooth=False)
        ball(0.12, g, loc=(x, -0.06, 1.12))


# BUILD TOOLS (asked for by the building work, D-099) -------------------------------------------
def trash():
    """A dustbin with its lid up: delete."""
    red = mat("#E3262F", rough=0.35, coat=0.4, wear=0.5)
    dark = mat("#8E1220", rough=0.5, wear=0.2)
    lathe([(0.62, 0), (0.65, 0.04), (0.84, 1.50), (0.82, 1.52)], red, bevel=0.02)
    for a in range(0, 360, 30):
        r = math.radians(a)
        tube([(0.665 * math.cos(r), 0.665 * math.sin(r), 0.14), (0.835 * math.cos(r), 0.835 * math.sin(r), 1.38)], 0.042, dark, smooth=False)
    cyl(0.80, 0.05, mat(INK, rough=0.8, wear=0), loc=(0, 0, 1.52), bevel=0.01)
    torus(0.86, 0.07, red, loc=(0, 0, 1.50))
    lid = empty((0.30, 0.10, 1.98), (0, 24, 0))
    lathe([(0.94, 0), (0.95, 0.10), (0.80, 0.24), (0.3, 0.32), (0, 0.33)], red, parent=lid, bevel=0.02)
    tube([(-0.26, 0, 0.28), (-0.22, 0, 0.50), (0.22, 0, 0.50), (0.26, 0, 0.28)], 0.07, dark, lid)


def camera():
    """A film camera: free view."""
    body = mat("#2F86E8", rough=0.32, coat=0.4, wear=0.6)
    dark = mat("#232A40", rough=0.45, wear=0.3)
    g = gold_paint()
    box((1.7, 0.90, 1.06), body, loc=(0.1, 0, 0), bevel=0.14)
    for x, r in ((-0.30, 0.46), (0.62, 0.46)):
        cyl(r, 0.42, dark, loc=(x, 0, 0.92), rot=(90, 0, 0), bevel=0.06)
        cyl(r * 0.36, 0.50, g, loc=(x, 0, 0.92), rot=(90, 0, 0), bevel=0.04)
    lathe([(0.26, 0), (0.30, 0.34), (0.50, 0.66), (0.50, 0.72), (0.40, 0.70)], dark, loc=(-0.72, 0, 0), rot=(0, -90, 0), bevel=0.02)
    ball(0.34, mat("#BFEFFF", rough=0.1, coat=1.0, wear=0, emit=0.3), loc=(-1.32, 0, 0), scale=(0.35, 1, 1))
    ball(0.10, mat("#FF3B3B", rough=0.3, wear=0, emit=1.2), loc=(0.70, -0.46, 0.30))


def photo_camera():
    """A photo camera, for a star on the red carpet: cream and red, a big
    lens, and its flash going off."""
    cream = mat(CREAM, rough=0.34, coat=0.45, wear=0.4)
    red = mat(RED, rough=0.55, wear=0.35, bump=0.35, grain="felt")
    dark = mat("#232A40", rough=0.4, coat=0.3, wear=0.3)
    ring = steel("#DCE4EE", 0.24)
    g = gold_paint()
    slab(rect_shape(2.5, 1.66, 0.34), 0.86, cream, bevel=0.15)
    slab(rect_shape(2.52, 0.86, 0.06), 0.88, red, bevel=0.10, loc=(0, 0, -0.13))
    # The viewfinder's hump, the shutter, and the wheel that winds the film.
    slab([(-0.62, 0), (0.62, 0), (0.44, 0.42), (-0.44, 0.42)], 0.72, cream, bevel=0.10, loc=(0, 0, 0.76))
    cyl(0.23, 0.22, g, loc=(-0.88, 0, 0.92), bevel=0.05)
    cyl(0.22, 0.16, dark, loc=(0.90, 0, 0.88), bevel=0.04)
    # The lens: a steel collar, a dark barrel, and glass deep enough not to
    # look like an eye.
    for r, h, y, material in ((0.72, 0.24, -0.50, ring), (0.62, 0.40, -0.66, dark), (0.52, 0.12, -0.88, g)):
        cyl(r, h, material, loc=(0, y, -0.10), rot=(90, 0, 0), bevel=0.05)
    ball(0.45, mat("#123C86", rough=0.08, coat=1.0, wear=0, emit=0.10), loc=(0, -0.88, -0.10), scale=(1, 0.42, 1))
    torus(0.27, 0.035, mat("#3FA2F5", rough=0.15, coat=0.8, wear=0, emit=0.5), loc=(0, -1.03, -0.10), rot=(90, 0, 0))
    shine = mat("#FFFFFF", rough=0.2, wear=0, emit=1.4)
    ball(0.12, shine, loc=(-0.17, -1.05, 0.09), rot=(0, -35, 0), scale=(1.5, 0.3, 0.8))
    ball(0.05, shine, loc=(0.17, -1.05, -0.27), scale=(1, 0.4, 1))
    # The flash.
    slab(rect_shape(0.52, 0.30, 0.07), 0.16, ring, bevel=0.05, loc=(0, -0.36, 0.95))
    slab(rect_shape(0.40, 0.19, 0.05), 0.10, mat("#FFF7D0", rough=0.3, wear=0, emit=2.2), bevel=0.03, loc=(0, -0.43, 0.95))


def photo():
    """A star's photo, framed and hung: it wears its sunglasses."""
    gold = gold_paint()
    dark = mat(INK, rough=0.25, coat=0.6, wear=0)
    slab(rect_shape(2.36, 2.20, 0.12), 0.34, gold, holes=(rect_shape(1.90, 1.74, 0.05),), bevel=0.11)
    slab(rect_shape(2.10, 1.94, 0.05), 0.10, mat(PAPER, rough=0.6, wear=0.1), bevel=0.02, loc=(0, 0.02, 0))
    slab(rect_shape(1.66, 1.50, 0.04), 0.05, mat("#2F7FE0", rough=0.5, wear=0, emit=0.12), bevel=0.02, loc=(0, -0.05, 0))
    slab(star_shape(0.74, 0.55, soft=0.10), 0.26, mat("#FFD02E", rough=0.3, coat=0.5, wear=0.5, emit=0.10), bevel=0.10, loc=(0, -0.18, -0.04))
    for x in (-0.20, 0.20):
        slab(rounded([(-0.17, 0.10), (0.17, 0.10), (0.12, -0.12), (-0.12, -0.12)], 0.05), 0.09, dark, bevel=0.03, loc=(x, -0.36, 0.06))
    box((0.16, 0.06, 0.06), dark, loc=(0, -0.36, 0.13), bevel=0.02)
    # The string it hangs by, and its nail.
    tube([(-0.62, 0.04, 1.06), (0, 0.04, 1.62), (0.62, 0.04, 1.06)], 0.055, mat("#8A5A2E", rough=0.7, wear=0.2), smooth=False)
    ball(0.13, brass(), loc=(0, -0.02, 1.62))


def roof():
    """A little house top with red tiles."""
    red = mat("#D8232F", rough=0.45, coat=0.2, wear=0.5)
    deep = mat("#A8141F", rough=0.5, wear=0.4)
    wall = mat("#FFE7C2", rough=0.6, wear=0.3)
    slab([(-0.86, 0), (0.86, 0), (0.86, 0.66), (0, 1.40), (-0.86, 0.66)], 1.60, wall, bevel=0.03)
    slope = math.degrees(math.atan2(0.74, 0.86))
    for side in (-1, 1):
        g = empty((0, 0, 1.52), (0, side * slope, 0))
        for r in range(4):
            for c in range(5):
                box((0.40, 0.42, 0.15), red if (r + c) % 2 else deep, loc=(side * (0.20 + r * 0.34), -0.84 + c * 0.42, 0.06 - r * 0.012), rot=(0, side * 7, 0), bevel=0.05, parent=g)
    tube([(0, -1.08, 1.62), (0, 1.08, 1.62)], 0.12, red, smooth=False)
    box((0.46, 0.10, 0.62), mat("#2F86E8", rough=0.4), loc=(0, -0.82, 0.40), bevel=0.04)


def up():
    """You can afford to train this person."""
    slab(arrow_shape(1.9, 2.2, shaft=0.46, head=0.54, soft=0.12), 0.56, mat("#3FC02F", rough=0.28, coat=0.5, wear=0.6, bump=0.02), bevel=0.17)


def _paint_roller(parent):
    dark = steel("#8A97A8", 0.3)
    cyl(0.24, 1.0, mat("#FFC21F", rough=0.6, bump=0.4, grain="felt", wear=0.25), rot=(0, 90, 0), bevel=0.06, parent=parent)
    tube([(0.52, 0, 0), (0.68, 0, 0), (0.70, 0, 0.30), (0.10, 0, 0.42), (0, 0, 0.60)], 0.06, dark, parent)
    tube([(0, 0, 0.58), (0, 0, 1.42)], 0.125, mat("#D8232F", rough=0.35, coat=0.4, wear=0.4), parent, smooth=False)
    ball(0.13, mat("#D8232F", rough=0.35, coat=0.4, wear=0.4), loc=(0, 0, 1.42), parent=parent)


def fill_room():
    """A whole room, floor to be painted in one go."""
    wall = mat("#FFE3B8", rough=0.6, wear=0.3)
    red = mat("#D8232F", rough=0.5, wear=0.35)
    box((2.6, 2.6, 0.16), mat("#C99A66", rough=0.7, wear=0.2), loc=(0, 0, 0.08), bevel=0.04)
    box((2.36, 1.50, 0.06), mat("#FFC21F", rough=0.35, coat=0.4, wear=0), loc=(0, 0.42, 0.185), bevel=0.025)
    for x, y, sx, sy in ((0, 1.24, 2.6, 0.18), (1.24, 0, 0.18, 2.6), (-1.24, 0, 0.18, 2.6)):
        box((sx, sy, 0.62), wall, loc=(x, y, 0.40), bevel=0.04)
        box((sx + 0.04, sy + 0.06, 0.12), red, loc=(x, y - (0 if y else 0.03), 0.72 if y else 0.708), bevel=0.04)
    r = empty((0.0, -0.36, 0.46), (-52, 0, 0), 1.18)
    _paint_roller(r)


def roof_hide():
    """The roof, with an eye on it: show or hide."""
    roof()
    e = empty((-0.12, -1.50, 0.60), (-10, 0, -18), 1.0)
    lid = mat("#FFF6E4", rough=0.35, coat=0.4, wear=0.1)
    pts = [(0.98 * math.cos(math.radians(a)) , 0.60 * math.sin(math.radians(a)) * (1 - 0.25 * abs(math.cos(math.radians(a))) ** 3)) for a in range(0, 360, 8)]
    slab([(x * 1.12, z * 1.16) for x, z in pts], 0.16, mat(INK, rough=0.4, wear=0), bevel=0.06, loc=(0, 0.05, 0), parent=e)
    slab(pts, 0.22, lid, bevel=0.09, parent=e)
    ball(0.40, mat("#2F86E8", rough=0.2, coat=0.8, wear=0), loc=(0, -0.08, 0), scale=(1, 0.35, 1), parent=e)
    ball(0.21, mat(INK, rough=0.2, coat=0.8, wear=0), loc=(0, -0.17, 0), scale=(1, 0.35, 1), parent=e)
    ball(0.085, mat("#FFFFFF", rough=0.2, wear=0, emit=0.8), loc=(-0.12, -0.25, 0.13), scale=(1, 0.5, 1), parent=e)


def view():
    """The camera, locked: back to the fixed view."""
    camera()
    g = empty((0.62, -0.86, -0.42), (0, 0, -12), 0.56)
    gold = gold_paint()
    tube([(-0.48, 0, 0.35), (-0.48, 0, 0.92), (-0.34, 0, 1.24), (0, 0, 1.38), (0.34, 0, 1.24), (0.48, 0, 0.92), (0.48, 0, 0.35)], 0.18, steel("#E1E8F1", 0.26), g)
    slab(rect_shape(1.72, 1.36, 0.34), 0.86, gold, bevel=0.20, loc=(0, 0, -0.18), parent=g)
    slab(rect_shape(0.24, 0.62, 0.11), 0.10, mat(INK, rough=0.5, wear=0), bevel=0.03, loc=(0, -0.42, -0.18), parent=g)


def orbit(points_deg, r, width, head, material, z=0.0, flip=False, thick=0.30, parent=None):
    """A curved arrow lying flat, like a turntable's."""
    before = set(bpy.data.objects)
    arc = [(r * math.cos(math.radians(a)), r * math.sin(math.radians(a))) for a in points_deg]
    _bent(arc, width, head, material, thick=thick, flip=flip)
    for ob in set(bpy.data.objects) - before:
        if ob.parent is None:
            ob.rotation_euler = (math.radians(-90), 0, 0)
            ob.location = (0, 0, z)
            if parent is not None:
                ob.parent = parent


def view_free():
    """The camera on a turntable arrow: turn it as you like."""
    camera()
    orbit(range(200, 351, 6), 1.62, 0.40, 0.86, gold_paint(), z=-0.86)
    orbit(range(20, 171, 6), 1.62, 0.40, 0.86, gold_paint(), z=-0.86)


def turn_view(right):
    """Turn the camera a quarter: a gold arrow lying round a small house."""
    orbit(range(-64, 211, 7), 1.30, 0.50, 1.02, gold_paint(), flip=right, thick=0.34)
    box((0.86, 0.86, 0.62), mat("#FFE7C2", rough=0.6, wear=0.3), loc=(0, 0, 0.22), bevel=0.06)
    box((1.04, 1.04, 0.20), mat("#D8232F", rough=0.45, coat=0.2, wear=0.5), loc=(0, 0, 0.60), bevel=0.07)


def _storeys(top):
    cream, red = mat("#FFE7C2", rough=0.6, wear=0.3), mat("#D8232F", rough=0.45, coat=0.2, wear=0.5)
    dim = mat("#C9A98E", rough=0.7, wear=0.3)
    lit = mat("#FFD75A", rough=0.4, wear=0, emit=0.9)
    dark = mat("#5B4668", rough=0.4, wear=0)
    for i in range(2):
        on = (i == 1) == top
        z = 0.42 + i * 0.94
        box((1.9, 1.3, 0.76), cream if on else dim, loc=(0, 0, z), bevel=0.06)
        box((2.06, 1.46, 0.18), red, loc=(0, 0, z + 0.46), bevel=0.06)
        for x in (-0.58, 0, 0.58):
            box((0.36, 0.08, 0.40), lit if on else dark, loc=(x, -0.65, z - 0.02), bevel=0.03)
        for y in (-0.28, 0.28):
            box((0.08, 0.34, 0.40), lit if on else dark, loc=(-0.95, y, z - 0.02), bevel=0.03)


def floor_move(up_):
    _storeys(up_)
    slab(arrow_shape(1.18, 1.42, shaft=0.46, head=0.54, soft=0.09), 0.42, blue_paint(), bevel=0.13, loc=(0.96, -1.0, 0.92), rot=(0, 0 if up_ else 180, 0))


def sidewalk():
    """The strip in front of the cinema: kerb, slabs and a street lamp."""
    stone, stone2 = mat("#C9BFCF", rough=0.85, wear=0.3, bump=0.15, shine=0.2), mat("#A99FB4", rough=0.85, wear=0.3, bump=0.15, shine=0.2)
    road = mat("#4B4458", rough=0.9, wear=0.2, bump=0.2)
    box((2.7, 0.86, 0.22), road, loc=(0, -0.94, 0.11), bevel=0.04)
    for x in (-0.86, 0.10, 1.06):
        box((0.44, 0.10, 0.03), mat("#FFD75A", rough=0.6, wear=0), loc=(x, -1.02, 0.235), bevel=0.005)
    box((2.7, 0.24, 0.44), mat("#FFF0D2", rough=0.7, wear=0.4), loc=(0, -0.42, 0.22), bevel=0.05)
    for i in range(3):
        for j in range(2):
            box((0.86, 0.80, 0.40), stone if (i + j) % 2 else stone2, loc=(-0.90 + i * 0.90, 0.12 + j * 0.84, 0.20), bevel=0.045)
    pole = mat("#3A2A48", rough=0.4, coat=0.3, wear=0.5)
    p = empty((0.72, 0.34, 0.40))
    cyl(0.20, 0.18, pole, loc=(0, 0, 0.09), parent=p, bevel=0.04)
    tube([(0, 0, 0.1), (0, 0, 1.86)], 0.085, pole, p, smooth=False)
    ball(0.34, mat("#FFE9A0", rough=0.3, wear=0, emit=1.5), loc=(0, 0, 2.14), parent=p)
    cyl(0.30, 0.10, pole, loc=(0, 0, 1.86), parent=p, bevel=0.03)
    cyl(0.22, 0.12, pole, loc=(0, 0, 2.46), parent=p, bevel=0.04)


# SETTINGS, AWAY ------------------------------------------------------------------------------------
def speaker():
    red = mat("#E3262F", rough=0.32, coat=0.4, wear=0.5)
    cream = mat(CREAM, rough=0.4, wear=0.3)
    g = empty((0, 0, 0), (0, -14, 0))
    lathe([(0.26, 0), (0.30, 0.50), (0.48, 1.00), (0.86, 1.46), (0.90, 1.50), (0.80, 1.46)], red, loc=(0.62, 0, 0), rot=(0, -90, 0), parent=g, bevel=0.02)
    torus(0.88, 0.075, cream, loc=(-0.88, 0, 0), rot=(0, 90, 0), parent=g)
    cyl(0.30, 0.62, cream, loc=(0.86, 0, 0), rot=(0, 90, 0), parent=g, bevel=0.08)
    ball(0.30, cream, loc=(-0.34, 0, 0), parent=g)
    tube([(0.62, 0, -0.18), (0.66, -0.06, -0.62), (0.94, -0.06, -0.72), (0.98, 0, -0.24)], 0.09, red, g)
    for i, r in enumerate((0.52, 0.86)):
        arc = [(-1.14 - r * math.cos(math.radians(a)), 0, r * math.sin(math.radians(a))) for a in range(-38, 39, 8)]
        tube(arc, 0.085, gold_paint(), g)


def note():
    m = mat("#2F86E8", rough=0.28, coat=0.5, wear=0.55)
    for x, z in ((-0.72, -0.86), (0.72, -0.62)):
        ball(0.40, m, loc=(x, 0, z), scale=(1.12, 0.62, 0.84), rot=(0, -20, 0))
        tube([(x + 0.33, 0, z + 0.06), (x + 0.33, 0, z + 1.86)], 0.10, m, smooth=False)
    slab(rounded([(-0.49, 0.74), (1.15, 1.02), (1.15, 1.48), (-0.49, 1.20)], 0.06), 0.30, m, bevel=0.09)


def moon():
    """Night-time takings: a moon asleep on a coin."""
    m = mat("#FFD85A", rough=0.4, coat=0.2, wear=0.4, bump=0.12)
    out = [(math.cos(math.radians(a)), math.sin(math.radians(a))) for a in range(52, 309, 6)]
    end, start = Vector(out[-1]), Vector(out[0])
    c = Vector((0.52, 0.0))
    r = (start - c).length
    a0, a1 = math.atan2(end.y - c.y, end.x - c.x), math.atan2(start.y - c.y, start.x - c.x)
    a0, a1 = a0 % (2 * math.pi), a1 % (2 * math.pi)
    inner = [(c.x + r * math.cos(a0 + (a1 - a0) * k / 40), c.y + r * math.sin(a0 + (a1 - a0) * k / 40)) for k in range(1, 40)]
    slab([(x * 1.2, z * 1.2) for x, z in out + inner], 0.5, m, bevel=0.20)
    ink = mat(INK, rough=0.4, wear=0)
    tube([(-0.62, -0.26, 0.20), (-0.50, -0.27, 0.12), (-0.36, -0.26, 0.20)], 0.036, ink)
    tube([(-0.52, -0.25, -0.18), (-0.42, -0.26, -0.24), (-0.30, -0.25, -0.18)], 0.036, ink)
    star_solid(0.30, 0.12, mat("#FFF3C4", rough=0.3, coat=0.4), loc=(0.62, 0, 0.42), bevel=0.02)
    star_solid(0.19, 0.08, mat("#FFF3C4", rough=0.3, coat=0.4), loc=(0.92, 0, -0.16), bevel=0.02)


def bulb():
    """A light bulb: the LIGHTS setting."""
    glass = mat("#FFDf6E", rough=0.15, coat=0.9, wear=0, bump=0, emit=0.55)
    lathe(smooth_profile([(0.0, 2.32), (0.34, 2.26), (0.72, 1.96), (0.86, 1.52), (0.74, 1.08), (0.46, 0.72), (0.38, 0.42)][::-1]), glass, close=False)
    s = steel("#C3CEDC", 0.26)
    for i in range(3):
        torus(0.36, 0.085, s, loc=(0, 0, 0.36 - i * 0.16), rot=(0, 6, 0))
    cyl(0.34, 0.50, s, loc=(0, 0, 0.18), bevel=0.05)
    ball(0.20, mat(INK, rough=0.4, wear=0), loc=(0, 0, -0.10), scale=(1, 1, 0.6))
    ball(0.20, mat("#FFFFFF", rough=0.2, wear=0, emit=0.9), loc=(-0.30, -0.66, 1.84), scale=(0.7, 0.3, 1.1), rot=(0, 24, 0))


def run():
    """A sneaker with wings of speed: RUN."""
    red = mat("#E3262F", rough=0.35, coat=0.4, wear=0.4)
    white = mat("#FFF8EC", rough=0.4, coat=0.3, wear=0.2)
    pts = smooth_loop([(-0.98, 0.96), (-0.30, 1.02), (-0.10, 0.62), (0.46, 0.36), (1.02, 0.18), (1.28, -0.10), (1.22, -0.34), (-1.02, -0.34), (-1.12, 0.2)])
    slab(pts, 0.86, red, bevel=0.26)
    slab(rect_shape(2.52, 0.34, 0.17), 1.0, white, bevel=0.14, loc=(0.08, 0, -0.44))
    slab(smooth_loop([(0.72, 0.30), (1.10, 0.10), (1.26, -0.10), (1.22, -0.32), (0.66, -0.32)]), 0.92, white, bevel=0.22)
    for i in range(3):
        tube([(-0.02 + i * 0.24, -0.46, 0.56 - i * 0.13), (0.16 + i * 0.24, -0.40, 0.74 - i * 0.15)], 0.065, white)
    slab(star_shape(0.27), 0.10, gold_paint(), bevel=0.04, loc=(-0.58, -0.46, 0.22))
    for i, (z, w) in enumerate(((0.62, 0.62), (0.16, 0.86), (-0.30, 0.56))):
        slab(rect_shape(w, 0.17, 0.085), 0.17, blue_paint(), bevel=0.07, loc=(-1.42 - w / 2, 0, z))


def smooth_loop(points, steps=8):
    pts = [Vector(p) for p in points]
    n = len(pts)
    out = []
    for i in range(n):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        for j in range(steps):
            t = j / steps
            q = 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t**3)
            out.append((q.x, q.y))
    return out


FRONT = {"azimuth": -14, "elevation": 10}
MORE = {
    "check": (check, FRONT),
    "close": (cross, {"azimuth": -8, "elevation": 8}),
    "arrow": (arrow, {"azimuth": -10, "elevation": 8}),
    "turnLeft": (lambda: turn(True), {"azimuth": -8, "elevation": 10}),
    "turnRight": (lambda: turn(False), {"azimuth": -8, "elevation": 10}),
    "undo": (undo, {"azimuth": -8, "elevation": 10}),
    "sparkle": (sparkle, FRONT),
    "question": (question, FRONT),
    "lock": (lock, {"azimuth": -20, "elevation": 12}),
    "pin": (pin, {"azimuth": -28, "elevation": 26}),
    "coin": (one_coin, {"azimuth": -20, "elevation": 12}),
    "award": (award, {"azimuth": -16, "elevation": 12}),
    "hotdog": (hotdog, {"azimuth": -16, "elevation": 34}),
    "nachos": (nachos, {"azimuth": -16, "elevation": 20}),
    "wings": (wings, {"azimuth": -14, "elevation": 14}),
    "register": (register, {"azimuth": -26, "elevation": 22}),
    "broom": (broom, {"azimuth": -14, "elevation": 12}),
    "scoop": (scoop, {"azimuth": -12, "elevation": 24}),
    "bell": (bell, {"azimuth": -20, "elevation": 18}),
    "seat": (seat, {"azimuth": -28, "elevation": 20}),
    "seat_row": (seat_row, {"azimuth": -34, "elevation": 22}),
    "screen": (screen, {"azimuth": -16, "elevation": 8}),
    "bricks": (bricks, {"azimuth": -28, "elevation": 20}),
    "tiles": (tiles, {"azimuth": -36, "elevation": 38}),
    "plant": (plant, {"azimuth": -16, "elevation": 14}),
    "palette": (palette, {"azimuth": -14, "elevation": 14}),
    "box": (cardboard, {"azimuth": -30, "elevation": 26}),
    "lamp": (lamp, {"azimuth": -16, "elevation": 4}),
    "now_showing": (now_showing, {"azimuth": -18, "elevation": 10}),
    "poster": (poster, {"azimuth": -24, "elevation": 10}),
    "projector": (projector, {"azimuth": -26, "elevation": 14}),
    "room": (room, {"azimuth": -40, "elevation": 34}),
    "stairs": (stairs, {"azimuth": -34, "elevation": 24}),
    "delete": (trash, {"azimuth": -16, "elevation": 20}),
    "camera": (photo_camera, {"azimuth": -20, "elevation": 14}),
    "photo": (photo, {"azimuth": -18, "elevation": 8}),
    "roof": (roof, {"azimuth": -30, "elevation": 22}),
    "roof_hide": (roof_hide, {"azimuth": -30, "elevation": 20}),
    "view": (view, {"azimuth": -28, "elevation": 14}),
    "view_free": (view_free, {"azimuth": -24, "elevation": 24}),
    "turn_left": (lambda: turn_view(False), {"azimuth": 0, "elevation": 44}),
    "turn_right": (lambda: turn_view(True), {"azimuth": 0, "elevation": 44}),
    "floor_up": (lambda: floor_move(True), {"azimuth": -26, "elevation": 18}),
    "floor_down": (lambda: floor_move(False), {"azimuth": -26, "elevation": 18}),
    "fill_room": (fill_room, {"azimuth": -20, "elevation": 42}),
    "sidewalk": (sidewalk, {"azimuth": -30, "elevation": 26}),
    "up": (up, FRONT),
    "speaker": (speaker, {"azimuth": -20, "elevation": 12}),
    "note": (note, FRONT),
    "moon": (moon, FRONT),
    "bulb": (bulb, {"azimuth": -14, "elevation": 8}),
    "run": (run, {"azimuth": -20, "elevation": 14}),
}
