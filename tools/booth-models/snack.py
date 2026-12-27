"""The snack bar: 8 x 6 studs, about 9.6 high.

A curved counter in front (y -3 to -1.15) striped like a popcorn bag, with a
lit candy case; a lane for two workers; and a back bar with the popcorn
machine and the soda fountain under the sign. The soda fountain, the hot dog
stand, the nacho warmer and the wing warmer are pieces of their own: the
game shows each when it is on the menu.
"""
from kit import *
from ticket import TOP, column, counter, marquee_sign, outline_path

FRONT, BACK = -3.0, -1.15
BODY, PROPS, GLASS, GLOW, FACE = "Snack_Body", "Snack_Props", "Snack_Glass", "Snack_Glow", "Snack_Face"
BULBS = ("Snack_BulbsA", "Snack_BulbsB")
SODA, HOTDOG, NACHOS, WINGS = "Snack_Soda", "Snack_HotDog", "Snack_Nachos", "Snack_Wings"
BAR = 3.2  # the back bar's top


def bucket(loc, piece, rot=(0, 0, 0), scale=1.0, stripes=8, lumps=26, seed=3, mark=True):
    """A striped popcorn bucket, piled high. About 1.8 wide and 2.6 tall."""
    with Group(loc, rot, scale):
        r0, r1, h = 0.62, 0.9, 1.75
        n = stripes * 2
        for k, m in ((0, "red"), (1, "white")):
            bm = bmesh.new()
            for i in range(k, n, 2):
                a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
                bm.faces.new([bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for a, r, z in ((a0, r0, 0), (a1, r0, 0), (a1, r1, h), (a0, r1, h))])
            add("stripe", bm, m, piece, 60, keep=True)
        lathe("rim", [(r1 - 0.02, h - 0.06), (r1 + 0.07, h - 0.02), (r1 + 0.05, h + 0.07), (r1 - 0.1, h + 0.04)], n, "white", piece)
        heap("heap", 1.9, 1.9, 1.0, lumps, 0.28, piece, (0, 0, h - 0.04), seed, square=False)
        if mark:
            plate("mark", star(0.38), 0.12, "gold", piece, (0, -0.84, 0.95), (-9, 0, 0), bevel=0.03, back=False)


def cup(loc, piece, h=0.62, r=0.24, colour="red", straw=False):
    x, y, z = loc
    lathe("cup", [(r * 0.72, 0), (r * 0.82, h * 0.34)], 8, colour, piece, loc)
    lathe("cupBand", [(r * 0.82, h * 0.34), (r * 0.92, h * 0.68)], 8, "white", piece, loc)
    lathe("cup", [(r * 0.92, h * 0.68), (r, h)], 8, colour, piece, loc)
    lathe("lid", [(r * 1.08, h - 0.01), (r * 1.08, h + 0.06), (r * 0.8, h + 0.1), (0, h + 0.1)], 8, "white", piece, loc)
    if straw:
        tube("straw", [(x + 0.04, y, z + h + 0.05), (x + 0.12, y, z + h + 0.5)], 0.04, 5, "white", piece)


def popcorn_machine(loc):
    """The hero: a red machine with a full glass box, a kettle and its name in lights. 2.55 x 1.75 x 3.7."""
    with Group(loc):
        box("pmBase", (2.5, 1.7, 0.7), (0, 0, 0.35), "red", PROPS, 0.07, no="b")
        box("pmTrim", (2.62, 1.82, 0.12), (0, 0, 0.74), "gold", PROPS, 0.03)
        box("pmDrawer", (1.5, 0.08, 0.36), (0, -0.87, 0.36), "gold", PROPS, 0.03, no="k")
        box("pmDrawerIn", (1.3, 0.05, 0.2), (0, -0.91, 0.36), "red", PROPS, no="k")
        for sx in (-1, 1):
            for sy in (-1, 1):
                box("pmPost", (0.15, 0.15, 1.9), (sx * 1.12, sy * 0.72, 1.7), "gold", PROPS, no="bt")
        box("pmBack", (2.12, 0.05, 1.82), (0, 0.74, 1.71), "warm", GLOW, no="bkt")
        box("pmBackOut", (2.12, 0.03, 1.82), (0, 0.79, 1.71), "red", PROPS, no="bt")
        box("pmGlass", (2.1, 0.04, 1.8), (0, -0.74, 1.7), "glass", GLASS, no="bt")
        for sx in (-1, 1):
            box("pmGlass", (0.04, 1.3, 1.8), (sx * 1.13, 0, 1.7), "glass", GLASS, no="bt")
        heap("pmHeap", 2.08, 1.32, 1.0, 34, 0.2, PROPS, (0, 0, 0.8), 5)
        cyl("pmRod", 0.05, 0.4, 5, "steelDark", PROPS, (0.28, 0.05, 2.5), bottom=False)
        lathe("kettle", [(0, -0.34), (0.3, -0.34), (0.43, -0.2), (0.44, 0.12), (0.52, 0.17), (0.42, 0.24), (0.14, 0.28), (0, 0.28)], 12, "steel", PROPS, (0.28, 0.05, 2.12), (0, 16, 0))
        tube("kettleArm", [(0.62, 0.05, 2.2), (0.9, 0.05, 2.3), (0.94, 0.05, 2.12)], 0.05, 4, "ink", PROPS)
        # A barrel roof with its name on a lit face.
        def barrel(w, low, r, rz, lift):
            return [(-w, low), (w, low), (w, lift)] + [(r * math.cos(math.radians(180 * i / 8)), lift + 0.04 + rz * math.sin(math.radians(180 * i / 8))) for i in range(9)] + [(-w, lift)]
        plate("pmRoof", barrel(1.32, 0.0, 1.18, 0.62, 0.34), 1.8, "red", PROPS, (0, 0, 2.62), bevel=0.06)
        box("pmRoofTrim", (2.74, 1.9, 0.13), (0, 0, 2.69), "gold", PROPS, 0.04)
        plate("pmFace", barrel(1.08, 0.18, 0.99, 0.46, 0.38), 0.03, "face", FACE, (0, -0.92, 2.62), back=False)
        words("pmWord", "POPCORN", 0.5, "velvet", PROPS, (0, -0.945, 3.1), width=1.7)


def soda_fountain(loc, piece=SODA):
    """A round-shouldered mint fountain: a lit name, four taps, two cups. 2.2 x 1.5 x 3.1."""
    with Group(loc):
        box("sfFoot", (2.2, 1.46, 0.3), (0, 0, 0.15), "steelDark", piece, 0.05, no="b")
        box("sfTray", (1.96, 0.7, 0.06), (0, -0.36, 0.33), "ink", piece, no="b")
        for i in range(6):
            box("sfGrid", (0.07, 0.6, 0.03), (-0.75 + i * 0.3, -0.36, 0.37), "steel", piece, no="b")
        side = [(0.72, 0.3), (0.72, 2.8), (0.52, 3.06), (-0.3, 3.06), (-0.62, 2.82), (-0.66, 1.8), (-0.5, 1.64), (0.12, 1.58), (0.12, 0.3)]
        bm = bmesh.new()
        a = [bm.verts.new((-1.05, y, z)) for y, z in side]
        b = [bm.verts.new((1.05, y, z)) for y, z in side]
        bm.faces.new(a)
        bm.faces.new(list(reversed(b)))
        for i in range(len(side)):
            j = (i + 1) % len(side)
            bm.faces.new((a[i], b[i], b[j], a[j]))
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.09, segments=1, affect="EDGES", profile=0.5)
        add("sfBody", bm, "mint", piece, 50)
        box("sfSplash", (1.84, 0.03, 1.16), (0, 0.1, 0.94), "steel", piece, no="kbt")
        plate("sfRim", round_rect(1.94, 0.86, 0.2, seg=3), 0.08, "gold", piece, (0, -0.67, 2.32), (-2.5, 0, 0), bevel=0.03, back=False)
        plate("sfFace", round_rect(1.76, 0.68, 0.14, seg=3), 0.03, "face", FACE, (0, -0.72, 2.32), (-2.5, 0, 0), back=False)
        words("sfWord", "SODA", 0.56, "velvet", piece, (0, -0.745, 2.32), (-2.5, 0, 0), width=1.44)
        for i, c in enumerate(("red", "orange", "green", "purple")):
            x = -0.74 + i * 0.494
            cyl("tap", 0.09, 0.26, 6, "steel", piece, (x, -0.36, 1.5))
            box("lever", (0.32, 0.12, 0.42), (x, -0.7, 1.62), c, piece, 0.04, rot=(8, 0, 0))
        cup((-0.74, -0.38, 0.39), piece, 0.68)
        cup((0.25, -0.38, 0.39), piece, 0.68, colour="blue")


def hotdog_stand(loc, piece=HOTDOG):
    """Four hot dogs with mustard on a slanted steel tray. 1.9 x 1.15 x 1.2."""
    with Group(loc):
        side = [(-0.55, 0), (0.55, 0), (0.55, 0.86), (0.42, 0.94), (-0.47, 0.46), (-0.55, 0.4)]
        for sx in (-1, 1):
            plate("hdSide", side, 0.14, "red", piece, (sx * 0.9, 0, 0), (0, 0, 90), bevel=0.03)
        box("hdFront", (1.7, 0.1, 0.4), (0, -0.48, 0.2), "red", piece, no="bk")
        box("hdBack", (1.7, 0.1, 0.86), (0, 0.48, 0.43), "red", piece, no="b")
        tilt = math.degrees(math.atan2(0.46, 0.94))
        with Group((0, -0.02, 0.6), (tilt, 0, 0)):
            box("hdTray", (1.68, 1.06, 0.06), (0, 0, 0), "steel", piece, no="b")
            for i in range(4):
                x = -0.615 + i * 0.41
                lathe("bun", [(0, -0.44), (0.12, -0.39), (0.18, -0.24), (0.18, 0.24), (0.12, 0.39), (0, 0.44)], 8, "bun", piece, (x, 0, 0.13), (90, 0, 0), 60, (1, 0.8, 1))
                lathe("sausage", [(0, -0.52), (0.07, -0.48), (0.1, -0.38), (0.1, 0.38), (0.07, 0.48), (0, 0.52)], 6, "sausage", piece, (x, 0, 0.235), (90, 0, 0), 60)
                zig = [(x + (0.05 if k % 2 else -0.05), -0.36 + k * 0.12, 0.335) for k in range(7)]
                tube("mustard", zig, 0.028, 3, "cheese", piece)
        plate("hdSign", round_rect(1.36, 0.36, 0.1, seg=2), 0.05, "face", piece, (0, -0.56, 0.21), back=False)
        words("hdWord", "HOT DOGS", 0.27, "velvet", piece, (0, -0.592, 0.21), width=1.18, res=1)


def warmer(loc, piece, word, roof, tray, fill):
    """A little glass cabinet with a lit shelf: nachos or wings. 1.24 x 1.1 x 1.75."""
    with Group(loc):
        box("wBase", (1.24, 1.05, 0.34), (0, 0, 0.17), roof, piece, 0.05, no="b")
        box("wShelf", (1.12, 0.92, 0.05), (0, 0, 0.36), "steel", piece, no="b")
        for sx in (-1, 1):
            for sy in (-1, 1):
                box("wPost", (0.08, 0.08, 0.92), (sx * 0.56, sy * 0.46, 0.8), "gold", piece, no="bt")
        box("wBack", (1.06, 0.04, 0.9), (0, 0.46, 0.8), "face", piece, no="bt")
        box("wRoof", (1.32, 1.12, 0.44), (0, 0, 1.46), roof, piece, 0.07)
        plate("wFace", round_rect(1.12, 0.3, 0.08, seg=2), 0.05, "face", piece, (0, -0.565, 1.46), back=False)
        words("wWord", word, 0.26, "velvet", piece, (0, -0.6, 1.46), width=0.98, res=1)
        box("wTray", (0.98, 0.7, 0.1), (0, -0.04, 0.43), tray, piece, no="b")
        fill(piece)


def nachos(loc):
    def fill(piece):
        rnd = random.Random(2)
        for i in range(17):
            a = i * 2.4
            q = math.sqrt((i + 0.5) / 17)
            x, y = q * math.cos(a) * 0.4, q * math.sin(a) * 0.27
            z = 0.5 + 0.34 * (1 - q * q)
            plate("chip", [(-0.17, -0.1), (0.17, -0.1), (0, 0.19)], 0.035, "chip", piece, (x, y - 0.03, z), (rnd.uniform(-60, 60), rnd.uniform(-180, 180), rnd.uniform(-90, 90)))
        ball("cheese", 0.17, 8, 5, "cheese", piece, (0, -0.06, 0.86), (1.3, 1.1, 0.55))
        for x, y in ((-0.22, -0.2), (0.24, -0.14), (0.05, -0.32)):
            ball("cheese", 0.09, 6, 4, "cheese", piece, (x, y, 0.69), (1.2, 1.2, 0.6))
    warmer(loc, NACHOS, "NACHOS", "orange", "red", fill)


def wings(loc):
    def fill(piece):
        spots = [(-0.3, -0.18, 0.55, 20), (0.02, -0.22, 0.55, -30), (0.3, -0.16, 0.55, 60), (-0.16, 0.08, 0.57, 100), (0.2, 0.1, 0.57, 150), (0.0, -0.06, 0.74, 10)]
        for x, y, z, a in spots:
            with Group((x, y - 0.02, z), (0, 0, a)):
                lathe("wing", [(0, -0.2), (0.1, -0.16), (0.14, -0.02), (0.1, 0.12), (0.045, 0.2)], 7, "wing", piece, rot=(0, 90, 0))
                lathe("bone", [(0.035, 0.18), (0.035, 0.3), (0.06, 0.34), (0, 0.38)], 5, "cream", piece, rot=(0, 90, 0))
    warmer(loc, WINGS, "WINGS", "purple", "white", fill)


def candy_case(x0, x1, y, z0, z1, deep):
    """The lit case in the counter's front: two shelves of candy boxes behind glass."""
    w, cx, mid = x1 - x0, (x0 + x1) / 2, (z0 + z1) / 2
    box("ccLight", (w, 0.04, z1 - z0), (cx, y + deep, mid), "warm", GLOW, no="kbt")
    box("ccFloor", (w, deep, 0.06), (cx, y + deep / 2, z0 + 0.03), "cream", PROPS, no="bk")
    box("ccRoof", (w, deep, 0.06), (cx, y + deep / 2, z1 - 0.03), "velvetDark", PROPS, no="tk")
    box("ccShelf", (w, 0.5, 0.05), (cx, y + deep - 0.3, mid), "white", PROPS, no="k")
    tones = ["red", "blue", "orange", "green", "purple", "mint", "pink"]
    for row, (z, yy) in enumerate(((z0 + 0.06, y + 0.42), (mid + 0.025, y + deep - 0.34))):
        n = int(w / 0.46)
        for i in range(n):
            x = x0 + (i + 0.5) * w / n
            c = tones[(i * 3 + row * 4) % len(tones)]
            box("candy", (0.34, 0.16, 0.56), (x, yy, z + 0.28), c, PROPS, no="bk", rot=(-6, 0, 0))
            plate("candyMark", star(0.12, 0.55, 4) if (i + row) % 2 else round_rect(0.22, 0.12, 0.05, seg=1), 0.02, "white", PROPS, (x, yy - 0.1, z + 0.34), (-6, 0, 0), back=False)
    box("ccGlass", (w, 0.03, z1 - z0), (cx, y + 0.02, mid), "glass", GLASS, no="kbt")
    for sx, sz, px, pz in ((w + 0.26, 0.15, cx, z0), (w + 0.26, 0.15, cx, z1), (0.15, z1 - z0 - 0.15, x0 - 0.05, mid), (0.15, z1 - z0 - 0.15, x1 + 0.05, mid)):
        box("ccFrame", (sx, 0.2, sz), (px, y, pz), "gold", PROPS, 0.03, no="k")


def awning(x0, x1, y0, y1, z0, z1, stripes):
    """Stripes that slope down to the front, each with a round end."""
    w = (x1 - x0) / stripes
    for k, (m, piece) in enumerate((("velvet", BODY), ("white", PROPS))):
        bm = bmesh.new()
        for i in range(k, stripes, 2):
            a, b = x0 + i * w, x0 + (i + 1) * w
            top = [bm.verts.new(p) for p in ((a, y0, z0), (b, y0, z0), (b, y1, z1), (a, y1, z1))]
            low = [bm.verts.new(p) for p in ((a, y0 + 0.02, z0 - 0.08), (b, y0 + 0.02, z0 - 0.08), (b, y1, z1 - 0.08), (a, y1, z1 - 0.08))]
            bm.faces.new(top)
            bm.faces.new(list(reversed(low)))
            if i == 0:
                bm.faces.new((top[0], top[3], low[3], low[0]))
            if i == stripes - 1:
                bm.faces.new((top[2], top[1], low[1], low[2]))
            c, r = (a + b) / 2, w / 2
            curve = [(b, z0), (a, z0)] + [(c - r * math.cos(math.radians(180 * s / 5)), z0 - 0.12 - r * 0.8 * math.sin(math.radians(180 * s / 5))) for s in range(6)]
            for y, flip in ((y0, False), (y0 + 0.06, True)):
                vs = [bm.verts.new((x, y, z)) for x, z in curve]
                bm.faces.new(list(reversed(vs)) if flip else vs)
        me = bpy.data.meshes.new("awning")
        bm.normal_update()
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new("awning", me)
        bpy.context.scene.collection.objects.link(ob)
        me.materials.append(mat(m))
        ob["piece"] = piece
        PIECES.append(ob)


def back_poster(y, z):
    """A popcorn poster on the back of the wall, for whoever walks round it."""
    w, h = 5.2, 4.5
    with Group((0, y, z), (0, 0, 180)):
        for dx, dz, bw, bh in ((0, h / 2, w + 0.3, 0.3), (0, -h / 2, w + 0.3, 0.3), (-w / 2, 0, 0.3, h - 0.3), (w / 2, 0, 0.3, h - 0.3)):
            box("posterFrame", (bw, 0.2, bh), (dx, -0.04, dz), "gold", PROPS, 0.05, no="k")
        box("posterRed", (w - 0.1, 0.06, h - 0.1), (0, -0.01, 0), "velvet", PROPS, no="k")
        # The sun behind it: rays of two yellows.
        bm = bmesh.new()
        n = 20
        for i in range(n):
            a0, a1 = 2 * math.pi * (i + 0.5) / n, 2 * math.pi * (i + 1.5) / n
            f = bm.faces.new([bm.verts.new(p) for p in ((0, -0.06, 0.42), (1.72 * math.cos(a0), -0.06, 0.42 + 1.72 * math.sin(a0)), (1.72 * math.cos(a1), -0.06, 0.42 + 1.72 * math.sin(a1)))])
            f.material_index = i % 2
        add("posterSun", bm, ["gold", "butter"], PROPS, 0, keep=True)
        # A bucket of popcorn, flat.
        bm = bmesh.new()
        low, high, z0, z1 = 0.62, 0.92, -0.95, 0.72
        for i in range(7):
            a, b = i / 7 * 2 - 1, (i + 1) / 7 * 2 - 1
            f = bm.faces.new([bm.verts.new(p) for p in ((a * low, -0.1, z0), (b * low, -0.1, z0), (b * high, -0.1, z1), (a * high, -0.1, z1))])
            f.material_index = i % 2
        add("posterBucket", bm, ["red", "white"], PROPS, 0, keep=True)
        puffs = [(-0.66, 0.86, 0.34, "corn4"), (0.68, 0.88, 0.33, "corn3"), (0.02, 0.86, 0.38, "corn5"), (-0.34, 1.22, 0.36, "corn5"), (0.36, 1.24, 0.35, "corn4"), (0.0, 1.55, 0.33, "corn3")]
        for i, (x, zz, r, tone) in enumerate(puffs):
            plate("posterPuff", [(r * (1 if k % 2 else 0.86) * math.cos(math.pi * k / 5 + i), r * (1 if k % 2 else 0.86) * math.sin(math.pi * k / 5 + i)) for k in range(10)], 0.05, tone, PROPS, (x, -0.13 - i * 0.004, zz), back=False)
        words("posterWord", "FRESH POPCORN", 0.62, "butter", PROPS, (0, -0.06, -1.68), width=4.5, res=1)


def build():
    x0, x1 = -2.8, 0.5  # the candy case
    shape = counter(8.0, FRONT, BACK, 0.75, BODY, PROPS)
    yf = (FRONT + BACK) / 2 - (BACK - FRONT - 0.25) / 2
    out = shape(0)
    prism("bodyHigh", out, 2.72, 3.12, "velvet", BODY, caps="")
    prism("bodyLow", out, 0.3, 0.98, "velvet", BODY, caps="")
    left, right = outline_path(shape, BACK, x0 - 0.12, x1 + 0.12)
    for path in (left, right):
        # The wall behind the ribs, then a stripe of paint and a stripe of cream in turn.
        bm = bmesh.new()
        lo = [bm.verts.new((x, y, 0.98)) for x, y in path]
        hi = [bm.verts.new((x, y, 2.72)) for x, y in path]
        for i in range(len(path) - 1):
            bm.faces.new((lo[i], lo[i + 1], hi[i + 1], hi[i]))
        add("bodyWall", bm, "velvet", BODY, 40)
        ribs("ribsA", path, 0.54, 2.86, BODY, "velvet", 0.44, 0.14, every=2)
        ribs("ribsB", path, 0.54, 2.86, PROPS, "white", 0.44, 0.14, every=2, first=1)
    box("bodyBack", (7.4, 0.08, 2.5), (0, BACK - 0.16, 1.85), "velvet", BODY, no="bt")
    candy_case(x0, x1, yf, 0.98, 2.72, 1.2)

    # The back bar and the wall behind it.
    box("barBody", (7.5, 1.5, 2.8), (0, 2.12, 1.6), "velvet", BODY, no="bk")
    box("barKick", (7.3, 1.4, 0.4), (0, 2.1, 0.2), "plum", PROPS, no="btk")
    box("barTop", (7.8, 1.74, 0.28), (0, 2.08, BAR - 0.14), "marble", PROPS, 0.07, 2, no="kb")
    for i in range(4):
        x = -2.7 + i * 1.8
        box("door", (1.56, 0.1, 2.0), (x, 1.34, 1.6), "white", PROPS, 0.04, no="k")
        box("handle", (0.6, 0.1, 0.1), (x, 1.26, 2.34), "gold", PROPS, 0.03)
    box("wall", (7.7, 0.24, 7.0), (0, 2.86, 3.5), "cream", PROPS, 0.04, no="b")
    for i in range(3):
        box("wallStripe", (7.74, 0.27, 0.12), (0, 2.86, 0.7 + i * 0.3), "velvet", PROPS, no="bt")
    back_poster(2.98, 4.1)
    for sx in (-1, 1):
        column(sx * 3.74, 2.62, BAR, 6.8, PROPS, 0.16)

    popcorn_machine((-2.52, 1.98, BAR))
    bucket((-2.52, 1.98, BAR + 3.52), PROPS, (0, -5, 0), 1.05, lumps=30)
    marquee_sign(1.42, 2.36, 6.75, 5.2, 1.6, BODY, PROPS, FACE, BULBS, 0.6)
    awning(-1.14, 3.96, 0.98, 2.76, 6.14, 6.84, 8)
    # A shelf over the middle of the bar: buckets and cups.
    box("shelf", (2.4, 0.62, 0.1), (0.12, 2.46, 5.22), "gold", PROPS, 0.03, no="k")
    for i, x in enumerate((-0.74, -0.2)):
        bucket((x, 2.42, 5.27), PROPS, scale=0.3, stripes=5, lumps=7, seed=i, mark=False)
    for x, c in ((0.38, "red"), (0.88, "blue")):
        for i in range(2):
            cup((x, 2.42, 5.27 + i * 0.16), PROPS, 0.52, 0.2, c)
    # Ready on the counter: the big combo.
    bucket((3.08, -2.16, TOP), PROPS, scale=0.5, stripes=6, lumps=16, seed=9)
    cup((2.42, -2.32, TOP), PROPS, 0.84, 0.3, "blue", True)

    soda_fountain((2.56, 2.0, BAR))
    hotdog_stand((-2.45, -2.1, TOP))
    nachos((-0.55, 1.95, BAR))
    wings((0.78, 1.95, BAR))
