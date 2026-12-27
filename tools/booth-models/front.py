"""The grand entrance: 32 x 2 studs with a 24-stud way in, a lit canopy that
leans out over the sidewalk, and a tall CINEMA sign on top (about 25 high).

The game writes the cinema's name and the film on the canopy's front, and
puts the posters in the two cases.
"""
from kit import *
from snack import bucket

BODY, TRIM, GLOW, FACE, BULBS = "Front_Body", "Front_Trim", "Front_Glow", "Front_Face", ("Front_BulbsA", "Front_BulbsB")
HALF, WAY = 16.0, 12.0  # half the front, half the way in
LOW, HIGH = 9.7, 13.5  # the canopy, bottom and top
OUT = -5.4  # how far it leans out
TALL = 15.4  # the towers


def canopy_outline(k=0.0, back=-0.9):
    """The canopy from above, pushed out by `k`: a straight front and two slanted sides."""
    y = OUT - k
    return [(-HALF - 0.3 - k, back), (-HALF - 0.3 - k, -2.3 - k * 0.4), (-WAY + 0.7 - k * 0.4, y), (WAY - 0.7 + k * 0.4, y), (HALF + 0.3 + k, -2.3 - k * 0.4), (HALF + 0.3 + k, back)]


def tower(sx):
    w = HALF - WAY
    x = sx * (WAY + w / 2)
    yf = -1.5  # it stands a little proud of the walls and the roof beside it
    box("tower", (w - 0.2, 2.4, TALL - 0.6), (x, -0.3, TALL / 2), "velvet", BODY, no="bt")
    box("towerFoot", (w + 0.1, 2.75, 0.9), (x, -0.3, 0.45), "plum", TRIM, 0.08, no="b")
    path = [(x - w / 2 + 0.12, yf), (x + w / 2 - 0.12, yf)]
    ribs("towerRibs", path, 0.9, 3.0, BODY, "velvet", 0.6, 0.18)
    ribs("towerRibs", path, HIGH - 0.4, TALL - 0.5, BODY, "velvet", 0.6, 0.18)
    # Fluted on the lobby's side too.
    ribs("towerRibs", [(x + w / 2 - 0.12, 0.9), (x - w / 2 + 0.12, 0.9)], 3.1, 9.2, BODY, "velvet", 0.6, 0.16)
    for z in (0.98, 3.06, 9.24):
        box("towerBand", (w + 0.12, 2.72, 0.24), (x, -0.3, z), "gold", TRIM, 0.05)
    box("towerCap", (w + 0.2, 2.8, 0.36), (x, -0.3, TALL - 0.1), "gold", TRIM, 0.08)
    # A bucket of popcorn on top, to be seen from down the street.
    lathe("plinth", [(1.36, 0), (1.36, 0.2), (1.16, 0.34), (0, 0.34)], 12, "gold", TRIM, (x, -0.3, TALL + 0.06), smooth=30)
    bucket((x, -0.3, TALL + 0.38), TRIM, (0, 5 * sx, 0), 1.6, stripes=7, lumps=24, seed=4 + sx)
    # The poster's case; the poster itself is drawn by the game.
    f = yf - 0.12
    pw, ph, pz = 3.0, 5.2, 6.15
    for dx, dz, bw, bh in ((0, ph / 2, pw + 0.5, 0.42), (0, -ph / 2, pw + 0.5, 0.42), (-pw / 2, 0, 0.42, ph - 0.42), (pw / 2, 0, 0.42, ph - 0.42)):
        box("caseFrame", (bw, 0.42, bh), (x + dx, f, pz + dz), "gold", TRIM, 0.07, no="k")
    box("caseBack", (pw - 0.1, 0.12, ph - 0.1), (x, f + 0.06, pz), "velvetDark", TRIM, no="k")
    path = [(x + a * pw / 2, 0, pz + b * ph / 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    bulbs("caseBulbs", [(p.x, f - 0.2, p.z) for p in walk(path, 1.3, True, True)], 0.17, BULBS)


def canopy():
    prism("canopy", canopy_outline(), LOW + 0.1, HIGH - 0.1, "velvet", BODY, caps="t")
    for z in (LOW, HIGH - 0.42):
        ring("canopyRim", canopy_outline(0.22, -0.88), canopy_outline(-0.12, -1.15), z, z + 0.42, "gold", TRIM, 0.2)
    # Its lit underside, with three rows of bulbs in it.
    prism("under", [(x * 0.955, -1.1 + (y + 1.1) * 0.86) for x, y in canopy_outline()], LOW - 0.06, LOW + 0.05, "butter", TRIM, caps="b")
    spots = [((-WAY + 1.6 + i * (2 * WAY - 3.2) / 9, y, LOW - 0.05), (0, 0, -1)) for y in (-2.0, -3.9) for i in range(10)]
    bulbs("underBulbs", spots, 0.24, BULBS)
    # Three lit faces: the wide one is written on by the game.
    mid, tall = (LOW + HIGH) / 2, HIGH - LOW - 1.16
    front = canopy_outline()
    wide = front[3][0] - front[2][0]
    box("nameBack", (wide - 0.7, 0.12, tall), (0, OUT - 0.02, mid), "face", FACE, no="k")
    for sx in (-1, 1):
        a, b = Vector((sx * front[3][0], OUT)), Vector((sx * front[4][0], front[4][1]))
        d = b - a
        yaw = math.degrees(math.atan2(d.y, d.x)) if sx > 0 else math.degrees(math.atan2(-d.y, -d.x))
        m = (a + b) / 2
        with Group((m.x, m.y, mid), (0, 0, yaw)):
            box("sideFace", (d.length - 0.8, 0.12, tall), (0, -0.02, 0), "face", FACE, no="k")
            for dx, r in ((0, 0.86), (-1.35, 0.46), (1.35, 0.46)):
                plate("sideStar", star(r), 0.06, "velvet", TRIM, (dx, -0.1, -0.04 * r), back=False)
    edge = [Vector((x, y, 0)) for x, y in canopy_outline(0.24)[1:-1]]
    marks = walk(edge, 1.24)
    for z in (LOW + 0.21, HIGH - 0.21):
        places = []
        for i, p in enumerate(marks):
            q, r = marks[max(i - 1, 0)], marks[min(i + 1, len(marks) - 1)]
            d = (r - q).normalized()
            places.append(((p.x, p.y, z), (d.y, -d.x, 0)))
        bulbs("edgeBulbs", places, 0.2, BULBS)
    # The beam over the way in, seen from the lobby.
    box("beam", (2 * WAY, 1.7, TALL - LOW - 1.7), (0, 0.05, (LOW + TALL - 1.7) / 2), "velvet", BODY)
    box("beamBand", (2 * WAY - 0.02, 1.95, 0.24), (0, 0.05, LOW + 0.08), "gold", TRIM, 0.05)
    for i in range(5):
        plate("beamStar", star(0.8 if i == 2 else 0.6), 0.08, "gold", TRIM, ((i - 2) * 4.2, 0.92, LOW + 2.1), (0, 0, 180), back=False)


def deco(w, h, k=0.0):
    """A stepped top, as on an old picture palace; `k` pulls it in."""
    a, b, c = w / 2 - k, w / 2 * 0.66 - k, w / 2 * 0.32 - k * 0.6
    s1, s2, s3 = h - 2.2 - k, h - 1.1 - k, h - k
    return [(-a, k), (a, k), (a, s1), (b, s1), (b, s2), (c, s2), (c, s3), (-c, s3), (-c, s2), (-b, s2), (-b, s1), (-a, s1)]


def tall_sign():
    w, h, y, z = 4.4, 11.6, -3.3, HIGH - 0.05
    with Group((0, y, z)):
        plate("fin", deco(w, h), 1.5, "velvet", BODY, bevel=0.07)
        for back in (0, 180):
            with Group(rot=(0, 0, back)):
                plate("finRim", deco(w, h, 0.14), 0.1, "gold", TRIM, (0, -0.79, 0), bevel=0.04, back=False)
                plate("finFace", deco(w, h, 0.62), 0.05, "velvetDark", TRIM, (0, -0.86, 0), back=False)
                for i, c in enumerate("CINEMA"):
                    words("letter", c, 1.72, "warm", GLOW, (0, -0.9, 7.62 - i * 1.3), width=2.2)
        plate("finStar", star(1.05, 0.5), 2.0, "bulb", BULBS[0], (0, 0, 9.35), bevel=0.04)
        line = [(x, 0, zz) for x, zz in deco(w, h, 0.38)]
        bulbs("finBulbs", [(p.x, -0.84, p.z) for p in walk(line, 1.02, True, True)], 0.17, BULBS)


def build():
    tower(-1)
    tower(1)
    canopy()
    tall_sign()
