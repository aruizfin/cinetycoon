"""The HUD's props, one function each. x is right, z is up, the camera stands
in front (-Y), a little to the left and above. Shapes are chunky on purpose:
most of these are 40 to 90 pixels tall on a phone."""
import math
import random

from kit3d import *  # noqa: F401,F403
import kit3d as K

import bmesh
from mathutils import Vector

FONT_SIGN = "/tmp/fonts/LuckiestGuy-Regular.ttf"


# PARTS SHARED BY SEVERAL PROPS -----------------------------------------------------
def star_solid(r, depth, material, inner=0.52, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, points=5, bevel=0.05, back=0.35):
    """A star with a ridge down every arm, like the brass ones on a cinema
    front. Faces the camera."""
    bm = bmesh.new()
    front = bm.verts.new((0, -depth, 0))
    rear = bm.verts.new((0, depth * back, 0))
    ring = []
    for i in range(points * 2):
        a = math.radians(90) + math.pi * i / points
        rr = r if i % 2 == 0 else r * inner
        ring.append((rr * math.cos(a), rr * math.sin(a)))
    fr = [bm.verts.new((x, -depth * 0.12, z)) for x, z in ring]
    bk = [bm.verts.new((x, depth * 0.22, z)) for x, z in ring]
    n = len(ring)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front, fr[i], fr[j]))
        bm.faces.new((rear, bk[j], bk[i]))
        bm.faces.new((fr[i], bk[i], bk[j], fr[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = K._mesh("Star", bm)
    K._finish(ob, material, bevel, 4, smooth=False, angle=12)
    for p in ob.data.polygons:
        p.use_smooth = False
    return K._place(ob, loc, rot, None, parent)


def striped_cup(profile, stripes, mats, steps_per=8, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), square=0.0):
    """A turned cup with upright stripes. `square` > 0 pushes the round
    towards a rounded square."""
    steps = stripes * steps_per
    bm = bmesh.new()
    rows = []
    for r, z in profile:
        row = []
        for i in range(steps):
            a = 2 * math.pi * i / steps
            c, s = math.cos(a), math.sin(a)
            k = 1.0
            if square > 0:
                p = 2 + square * 6
                k = (abs(c) ** p + abs(s) ** p) ** (-1 / p)
            row.append(bm.verts.new((r * k * c, r * k * s, z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(steps):
            j = (i + 1) % steps
            f = bm.faces.new((a[i], a[j], b[j], b[i]))
            f.material_index = (i // steps_per) % 2
    f = bm.faces.new(list(reversed(rows[0])))
    ob = K._mesh("Cup", bm)
    for m in mats:
        ob.data.materials.append(m)
    for p in ob.data.polygons:
        p.use_smooth = True
    return K._place(ob, loc, rot, None, parent)


def coin(r, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), face="star"):
    """A brass coin that faces the camera."""
    g = empty(loc, rot, 1.0, parent)
    gold = mat("#FFCB22", rough=0.28, metal=0.3, wear=0.7, bump=0.03, coat=0.5)
    deep = mat("#F59A14", rough=0.38, metal=0.35, wear=0.2, bump=0.02)
    cyl(r, r * 0.30, gold, rot=(90, 0, 0), bevel=r * 0.07, parent=g)
    cyl(r * 0.80, r * 0.33, deep, rot=(90, 0, 0), bevel=r * 0.02, parent=g)
    if face == "star":
        star_solid(r * 0.62, r * 0.24, gold, loc=(0, -r * 0.13, 0), parent=g, bevel=r * 0.03)
    else:
        words(face, r * 1.35, gold, FONT_SIGN, thick=r * 0.09, bevel=r * 0.03, loc=(0, -r * 0.17, -r * 0.04), parent=g)
    return g


def bill(w, h, thick, parent=None, loc=(0, 0, 0), rot=(0, 0, 0)):
    """One stack of notes lying flat."""
    g = empty(loc, rot, 1.0, parent)
    green = mat("#46B64B", rough=0.7, wear=0.5, bump=0.12, grain="paper")
    light = mat("#D9F2B4", rough=0.7, wear=0.2, bump=0.08, grain="paper")
    box((w, h, thick), green, bevel=0.03, parent=g)
    box((w * 0.86, h * 0.72, 0.02), light, loc=(0, 0, thick / 2), bevel=0.008, parent=g)
    box((w * 0.80, h * 0.62, 0.03), green, loc=(0, 0, thick / 2), bevel=0.008, parent=g)
    cyl(h * 0.23, 0.05, light, loc=(0, 0, thick / 2 + 0.01), bevel=0.01, parent=g)
    return g


# MAIN MENU ------------------------------------------------------------------------
def build():
    """A tin toolbox with a hammer, a paint roller and a pencil in it."""
    blue = mat("#2A78D6", rough=0.32, coat=0.5, wear=0.75, bump=0.05)
    blue_in = mat("#0C2A5C", rough=0.8, wear=0.0)
    g = brass()
    w, d, h = 2.35, 1.25, 1.0
    # The tin: a tray with thick walls, so the tools stand IN it.
    box((w, d, h), blue, loc=(0, 0, h / 2), bevel=0.13, taper=(1.05, 1.08))
    box((w * 0.93, d * 0.80, 0.10), blue_in, loc=(0, 0, h - 0.03), bevel=0.02)
    for y, dy in ((-d * 0.52, 0.10), (d * 0.52, 0.10)):
        box((w * 1.09, dy, 0.17), blue, loc=(0, y, h), bevel=0.045)
    for x in (-w * 0.525, w * 0.525):
        box((0.12, d * 1.10, 0.17), blue, loc=(x, 0, h), bevel=0.045)
        # End plates that carry the handle.
        slab(rounded([(-d * 0.44, 0), (d * 0.44, 0), (0.17, 0.86), (-0.17, 0.86)], 0.14), 0.13, blue, bevel=0.04, loc=(x * 0.97, 0, h - 0.04), rot=(0, 0, 90))
        cyl(0.17, 0.12, g, loc=(x * 1.045, 0, h + 0.66), rot=(0, 90, 0), bevel=0.03)
    tube([(-w * 0.52, 0, h + 0.66), (w * 0.52, 0, h + 0.66)], 0.105, mat(WOOD_LIGHT, rough=0.5, grain="wood", bump=0.15), smooth=False)
    # Brass: corner caps and the latch.
    for x in (-1, 1):
        box((0.36, 0.10, 0.36), g, loc=(x * (w / 2 - 0.15), -d * 0.503, 0.18), bevel=0.05)
        box((0.10, 0.36, 0.36), g, loc=(x * (w / 2 + 0.005), -d * 0.5 + 0.17, 0.18), bevel=0.05)
    box((0.56, 0.12, 0.42), g, loc=(0, -d * 0.555, h - 0.12), bevel=0.07)
    cyl(0.075, 0.08, mat(INK, rough=0.5), loc=(0, -d * 0.62, h - 0.15), rot=(90, 0, 0), bevel=0.02)

    # Hammer, right, leaning out.
    hm = empty((0.60, 0.16, h - 0.25), (0, 17, 0))
    tube([(0, 0, 0), (0, 0, 1.25)], 0.125, mat(WOOD, rough=0.5, grain="wood", bump=0.15), hm, smooth=False)
    s = steel("#C7D2E0", 0.26)
    box((0.36, 0.34, 0.36), s, loc=(0.02, 0, 1.32), bevel=0.07, parent=hm)
    cyl(0.15, 0.34, s, loc=(0.32, 0, 1.32), rot=(0, 90, 0), bevel=0.03, parent=hm)
    cyl(0.255, 0.22, s, loc=(0.55, 0, 1.32), rot=(0, 90, 0), bevel=0.05, parent=hm)
    for y in (-0.095, 0.095):
        tube([(-0.12, y * 0.8, 1.36), (-0.42, y, 1.36), (-0.72, y * 1.5, 1.14)], 0.10, s, hm, taper=[1.25, 1.1, 0.5])

    # Paint roller, left, with a wet yellow sleeve.
    pr = empty((-0.62, 0.18, h - 0.2), (0, -14, 0))
    dark = steel("#8A97A8", 0.3)
    tube([(0, 0, 0), (0, 0, 0.50), (0.0, 0, 0.62), (0.46, 0, 0.72), (0.52, 0, 0.92), (0.46, 0, 1.12), (0.30, 0, 1.13)], 0.055, dark, pr)
    cyl(0.235, 0.98, mat("#FFC21F", rough=0.6, bump=0.4, grain="felt", wear=0.25), loc=(-0.14, 0, 1.13), rot=(0, 90, 0), bevel=0.06, parent=pr)
    cyl(0.12, 0.06, mat(CREAM, rough=0.6), loc=(-0.65, 0, 1.13), rot=(0, 90, 0), bevel=0.02, parent=pr)

    # A fat pencil in the middle, behind.
    pc = empty((0.02, 0.30, h - 0.1), (0, 3, 0))
    cyl(0.12, 0.86, mat("#FF8A1F", rough=0.4, coat=0.3, wear=0.3), loc=(0, 0, 0.43), parent=pc, steps=6, bevel=0.015)
    cyl(0.12, 0.24, mat("#FFDDA8", rough=0.7, wear=0), loc=(0, 0, 0.98), r2=0.035, parent=pc, steps=24, bevel=0)
    cyl(0.04, 0.09, mat(INK, rough=0.5, wear=0), loc=(0, 0, 1.12), r2=0.005, parent=pc, steps=16, bevel=0)


def bucket(arrow=True, seed=4):
    """A striped popcorn bucket; upgrades grow out of it."""
    rnd = random.Random(seed)
    red = mat(RED, rough=0.42, coat=0.25, wear=0.25, bump=0.04)
    cream = mat(CREAM, rough=0.5, coat=0.15, wear=0.1, bump=0.04)
    prof = [(0.74, 0), (0.76, 0.04), (1.05, 1.62), (1.06, 1.66), (1.0, 1.66), (0.97, 1.5)]
    striped_cup(prof, 14, (red, cream), 8)
    torus(1.055, 0.065, cream, loc=(0, 0, 1.66))
    torus(0.76, 0.045, red, loc=(0, 0, 0.04))
    popcorn_heap(0.86, 1.52, rnd, size=0.46, count=46, dome=0.62)
    for p in ((-0.98, -0.42, 1.73), (0.72, -0.83, 1.76), (-0.20, -1.12, 1.74)):
        kernel(rnd, 0.42, p)
    if arrow:
        green = mat("#3FC02F", rough=0.28, coat=0.6, wear=0.5, bump=0.03)
        slab(arrow_shape(1.34, 1.72, shaft=0.46, head=0.50, soft=0.09), 0.42, green, bevel=0.11, loc=(0.10, -0.08, 2.86), rot=(0, 5, 0))


def staff():
    """An usher: red pillbox hat, gold braid, bow tie."""
    skin = mat("#FFC896", rough=0.55, wear=0.0, bump=0.02)
    red = mat("#D11F31", rough=0.75, grain="felt", bump=0.25, wear=0.25)
    dark = mat("#8E1220", rough=0.8, grain="felt", bump=0.2, wear=0.1)
    g = brass("#FFC12E", 0.3)
    ink = mat("#2B1622", rough=0.4, wear=0.15, coat=0.3)
    # Shoulders.
    lathe([(0.0, -1.25), (1.05, -1.25), (1.10, -1.1), (1.02, -0.72), (0.72, -0.48), (0.36, -0.38), (0, -0.38)], red, scale=(1.12, 0.78, 1), bevel=0.02)
    for x in (-1, 1):
        cyl(0.36, 0.12, g, loc=(x * 0.90, -0.05, -0.60), rot=(0, x * 26, 0), bevel=0.04)
        for k in range(5):
            a = math.radians(-70 + k * 35 + (180 if x < 0 else 0))
            ball(0.075, g, loc=(x * 0.93 + 0.36 * math.cos(a), -0.05 + 0.36 * math.sin(a), -0.72))
    for z in (-0.80, -1.06):
        ball(0.085, g, loc=(0, -0.80 + (0.05 if z < -1 else 0.10), z))
    # Bow tie.
    for x in (-1, 1):
        slab(rounded([(0, -0.07), (x * 0.40, -0.21), (x * 0.40, 0.21), (0, 0.07)], 0.07), 0.16, ink, bevel=0.05, loc=(0, -0.62, -0.44))
    box((0.17, 0.2, 0.17), ink, loc=(0, -0.65, -0.44), bevel=0.05)
    # Head.
    lathe([(0, -0.42), (0.40, -0.42), (0.68, -0.30), (0.80, -0.05), (0.83, 0.25), (0.80, 0.55), (0.6, 0.75), (0, 0.8)], skin, bevel=0.05, scale=(1.04, 0.94, 1))
    hair = mat("#5A2E1B", rough=0.6, wear=0.2, bump=0.1)
    for x in (-1, 1):
        ball(0.20, skin, loc=(x * 0.86, 0.02, 0.10), scale=(0.7, 0.8, 1))
        ball(0.27, hair, loc=(x * 0.72, 0.10, 0.44), scale=(0.75, 1.2, 1.0))
    ball(0.75, hair, loc=(0, 0.24, 0.36), scale=(1.04, 0.86, 0.75))
    for x in (-1, 1):
        ball(0.135, ink, loc=(x * 0.29, -0.735, 0.17), scale=(0.82, 0.45, 1.2))
        ball(0.045, mat("#FFFFFF", rough=0.3, emit=0.6, wear=0), loc=(x * 0.29 - 0.045, -0.80, 0.24))
        ball(0.13, mat("#F58E77", rough=0.7, wear=0), loc=(x * 0.52, -0.60, -0.04), scale=(1, 0.35, 0.7))
    tube([(-0.22, -0.735, -0.06), (-0.12, -0.745, -0.145), (0, -0.75, -0.17), (0.12, -0.745, -0.145), (0.22, -0.735, -0.06)], 0.034, ink)
    # Hat, tipped over one ear.
    hat = empty((0.05, 0, 0.60), (0, 9, 0))
    lathe([(0, 0), (0.80, 0), (0.82, 0.05), (0.88, 0.60), (0.86, 0.66), (0, 0.70)], red, parent=hat, bevel=0.02)
    torus(0.815, 0.085, g, loc=(0, 0, 0.09), parent=hat)
    torus(0.865, 0.05, g, loc=(0, 0, 0.61), parent=hat)
    ball(0.12, g, loc=(0, 0, 0.72), parent=hat)
    star_solid(0.27, 0.13, g, loc=(-0.12, -0.87, 0.37), rot=(-6, 0, -8), parent=hat, bevel=0.02)


def shop():
    """A striped sweet-shop bag with a gold star and treats in it."""
    pink = mat("#B936C9", rough=0.55, wear=0.35, bump=0.08, grain="paper")
    cream = mat(PAPER, rough=0.6, wear=0.1, bump=0.08, grain="paper")
    w, d, h = 1.9, 1.05, 1.85
    bm = bmesh.new()
    # Bag body as upright strips, wider at the top, pinked edge.
    n = 7
    def strip(p0, p1, q0, q1, idx):
        f = bm.faces.new([bm.verts.new(v) for v in (p0, p1, q1, q0)])
        f.material_index = idx % 2
    t = 1.07
    for side in range(4):
        for i in range(n if side % 2 == 0 else 4):
            m = n if side % 2 == 0 else 4
            a, b = i / m - 0.5, (i + 1) / m - 0.5
            if side == 0:
                P = lambda u, z, k: (u * w * k, -d / 2 * k, z)
            elif side == 1:
                P = lambda u, z, k: (w / 2 * k, u * d * k, z)
            elif side == 2:
                P = lambda u, z, k: (-u * w * k, d / 2 * k, z)
            else:
                P = lambda u, z, k: (-w / 2 * k, -u * d * k, z)
            strip(P(a, 0, 1), P(b, 0, 1), P(a, h, t), P(b, h, t), i + side)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = K._mesh("Bag", bm)
    ob.data.materials.append(pink)
    ob.data.materials.append(cream)
    so = ob.modifiers.new("Solid", "SOLIDIFY")
    so.thickness = 0.06
    so.offset = 0
    b = ob.modifiers.new("Bevel", "BEVEL")
    b.width = 0.05
    b.segments = 3
    b.limit_method = "ANGLE"
    # Folded-over top band.
    band = mat("#FFC12E", rough=0.5, wear=0.4, bump=0.06, grain="paper")
    for y in (-1, 1):
        box((w * 1.11, 0.07, 0.24), band, loc=(0, y * d * 0.545, h - 0.06), bevel=0.03)
    for x in (-1, 1):
        box((0.07, d * 1.13, 0.24), band, loc=(x * w * 0.54, 0, h - 0.06), bevel=0.03)
    box((w * 1.0, d * 1.0, 0.06), mat("#5C1470", rough=0.9, wear=0), loc=(0, 0, h - 0.12), bevel=0.01)
    # Cord handle, front and back.
    cord = mat("#FFF0D2", rough=0.7, wear=0.2, bump=0.3, grain="felt")
    for y in (-0.44, 0.44):
        tube([(-0.36, y * 1.1, h - 0.05), (-0.34, y, h + 0.34), (-0.17, y * 0.9, h + 0.62), (0.17, y * 0.9, h + 0.62), (0.34, y, h + 0.34), (0.36, y * 1.1, h - 0.05)], 0.065, cord)
    # Star on the front.
    star_solid(0.66, 0.24, mat(GOLD, rough=0.28, metal=0.45, wear=0.6, coat=0.4), loc=(0, -d * 0.55, h * 0.45), rot=(0, 8, 0), bevel=0.05)
    # What's in it: a lollipop and a ticket.
    lp = empty((-0.52, 0.0, h - 0.2), (0, -17, 0))
    tube([(0, 0, 0), (0, 0, 0.75)], 0.05, cord, lp, smooth=False)
    cyl(0.38, 0.17, mat("#FF5A7E", rough=0.2, coat=0.7, wear=0.2), loc=(0, 0, 0.98), rot=(90, 0, 0), bevel=0.07, parent=lp)
    pts = [(0.31 * (k / 40) * math.cos(k * 0.42), -0.10, 0.98 + 0.31 * (k / 40) * math.sin(k * 0.42)) for k in range(41)]
    tube(pts, 0.035, mat("#FFF6E8", rough=0.3, wear=0), lp)
    tk = empty((0.60, 0.02, h + 0.42), (0, 24, 0))
    slab(ticket_shape(0.72, 1.12, 0.10, 0.08), 0.09, mat("#FFC43A", rough=0.6, bump=0.08, grain="paper", wear=0.4), bevel=0.02, loc=(0, 0, 0.05), parent=tk)
    slab(star_shape(0.22), 0.04, mat(RED, rough=0.5, wear=0.1), bevel=0.01, loc=(0, -0.055, 0.16), parent=tk)


def settings():
    """A film reel that is also a cog."""
    m = mat("#A9BBD3", rough=0.28, metal=0.45, wear=0.0, coat=0.4, bump=0.03)
    deep = mat("#2A3350", rough=0.6, metal=0.2, wear=0.0, bump=0.03)
    g = brass()
    teeth = 8
    out = []
    for i in range(teeth):
        a0 = 2 * math.pi * i / teeth
        span = 2 * math.pi / teeth
        for t, r in ((-0.31, 1.0), (-0.21, 1.30), (0.21, 1.30), (0.31, 1.0)):
            out.append((r * math.cos(a0 + t * span), r * math.sin(a0 + t * span)))
        for t in (0.40, 0.50, 0.60):
            out.append((math.cos(a0 + t * span), math.sin(a0 + t * span)))
    outline = rounded(out, 0.10, 4)
    holes = []
    for i in range(5):
        a = math.radians(90 + i * 72)
        holes.append(list(reversed(circle_shape(0.235, 32, (0.62 * math.cos(a), 0.62 * math.sin(a))))))
    slab(outline, 0.46, m, holes, bevel=0.07, loc=(0, 0, 0))
    cyl(0.98, 0.20, deep, loc=(0, 0.10, 0), rot=(90, 0, 0), bevel=0.02)
    cyl(0.29, 0.62, g, rot=(90, 0, 0), bevel=0.07)
    cyl(0.13, 0.66, mat(INK, rough=0.5), rot=(90, 0, 0), bevel=0.02)


def cash():
    """Two bundles of notes with a coin leaning on them."""
    bill(2.2, 1.15, 0.34, loc=(0.05, 0.25, 0.17), rot=(0, 0, -7))
    bill(2.2, 1.15, 0.34, loc=(-0.05, 0.22, 0.52), rot=(0, 0, 6))
    band = mat("#FFF3DC", rough=0.7, bump=0.08, grain="paper", wear=0.1)
    box((0.42, 1.20, 0.40), band, loc=(0.52, 0.16, 0.52), rot=(0, 0, 6), bevel=0.04)
    coin(0.66, loc=(-0.62, -0.55, 0.62), rot=(-14, 0, -10))


def star():
    star_solid(1.2, 0.52, mat("#FFC81A", rough=0.25, metal=0.25, wear=0.8, coat=0.6, bump=0.02), bevel=0.10)


def star_off():
    star_solid(1.2, 0.40, mat("#5B4668", rough=0.55, metal=0.1, wear=0.35, bump=0.04), bevel=0.10)


def clapper(open_deg=20):
    """The goal's clapperboard."""
    slate = mat("#2C3340", rough=0.6, wear=0.35, bump=0.05)
    cream = mat(CREAM, rough=0.55, wear=0.1)
    ink = mat("#1D1622", rough=0.5, wear=0.2)
    g = brass()
    w, h = 2.3, 1.55
    slab(rect_shape(w, h, 0.14), 0.26, slate, bevel=0.05, loc=(0, 0, 0))
    # Chalk lines.
    chalk = mat("#EDE6DA", rough=0.8, wear=0)
    for z in (0.22, -0.22):
        box((w * 0.86, 0.02, 0.045), chalk, loc=(0, -0.135, z), bevel=0.005)
    for x in (-0.33, 0.33):
        box((0.045, 0.02, 0.44), chalk, loc=(x, -0.135, -0.46), bevel=0.005)
    star_solid(0.20, 0.08, mat(GOLD, rough=0.3, metal=0.4), loc=(0, -0.13, -0.46), bevel=0.01)

    def stick(parent, z):
        box((w, 0.30, 0.36), cream, loc=(w / 2, 0, z), bevel=0.05, parent=parent)
        for k in range(4):
            x = 0.24 + k * 0.62
            lean = 0.16
            pts = [(x - 0.14 - lean, -0.185), (x + 0.16 - lean, -0.185), (x + 0.16 + lean, 0.185), (x - 0.14 + lean, 0.185)]
            pts = [(min(max(px, 0.0), w), pz) for px, pz in pts]
            slab(pts, 0.325, ink, bevel=0.012, loc=(0, 0, z), parent=parent)
    low = empty((-w / 2, 0, h / 2 + 0.16))
    stick(low, 0)
    up = empty((-w / 2 + 0.05, 0, h / 2 + 0.36), (0, -open_deg, 0))
    stick(up, 0.17)
    cyl(0.17, 0.40, g, loc=(-w / 2 + 0.18, 0, h / 2 + 0.36), rot=(90, 0, 0), bevel=0.04)


# SNACKS AND TICKETS -------------------------------------------------------------------
def tickets():
    """Two admission tickets, torn off the same roll."""
    red = mat("#D8232F", rough=0.6, wear=0, bump=0)
    for rot, loc, col in ((-16, (0.16, 0.12, 0.12), "#FF9E2C"), (10, (0, -0.10, 0), "#FFC93A")):
        g = empty(loc, (0, rot, 0))
        slab(ticket_shape(2.3, 1.16, 0.19, 0.10), 0.16, mat(col, rough=0.55, wear=0.5, bump=0.06, grain="paper", coat=0.15), bevel=0.05, parent=g)
        outer, inner = ticket_shape(2.02, 0.90, 0.19, 0.06), ticket_shape(1.90, 0.78, 0.19, 0.04)
        slab(outer, 0.03, red, [list(reversed(inner))], bevel=0.008, loc=(0, -0.082, 0), parent=g)
        star_solid(0.34, 0.13, red, loc=(0, -0.08, 0), parent=g, bevel=0.02)


def soda():
    """A paper cup with a lid and a bent straw."""
    blue, cream = mat("#2F86E8", rough=0.4, coat=0.3, wear=0.2), mat(CREAM, rough=0.5, wear=0.1)
    prof = [(0.60, 0), (0.62, 0.04), (0.86, 1.78), (0.84, 1.80)]
    lathe(prof, mat("#E3262F", rough=0.42, coat=0.3, wear=0.25))
    lathe([(0.685, 0.60), (0.80, 1.28)], cream, scale=(1.015, 1.015, 1), close=False)
    star_solid(0.30, 0.12, mat(GOLD, rough=0.3, metal=0.3, coat=0.4), loc=(-0.22, -0.73, 0.94), rot=(-8, 0, -16), bevel=0.02)
    white = mat("#FFFDF6", rough=0.3, coat=0.5, wear=0.2)
    lathe([(0.90, 1.76), (0.95, 1.80), (0.95, 1.90), (0.86, 1.94), (0.80, 2.02), (0.72, 2.06), (0, 2.06)], white, bevel=0.02)
    tube([(0.12, 0, 1.9), (0.14, 0, 2.75), (0.20, 0, 2.92), (0.62, -0.05, 3.16)], 0.115, blue)
    for i in range(5):
        k = i / 5
        torus(0.115, 0.022, white, loc=(0.125 + 0.012 * k, 0, 2.15 + 0.13 * i))


PROPS = {
    "tickets": (tickets, {"azimuth": -18, "elevation": 12}),
    "popcorn": (lambda: bucket(arrow=False, seed=9), {"azimuth": -16, "elevation": 20}),
    "soda": (soda, {"azimuth": -20, "elevation": 14}),
    "build": (build, {}),
    "upgrades": (bucket, {"azimuth": -16, "elevation": 16}),
    "staff": (staff, {"azimuth": -20, "elevation": 8}),
    "shop": (shop, {"azimuth": -26, "elevation": 14}),
    "settings": (settings, {"azimuth": -26, "elevation": 14}),
    "cash": (cash, {"azimuth": -20, "elevation": 34}),
    "star": (star, {"azimuth": -14, "elevation": 10}),
    "star_off": (star_off, {"azimuth": -14, "elevation": 10}),
    "clapper": (clapper, {"azimuth": -20, "elevation": 12}),
}
