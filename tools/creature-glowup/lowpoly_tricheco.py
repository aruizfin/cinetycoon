"""Game-ready Glu Glu Tricheco v01 (Legendary, [Release]).

A big soft walrus whose tusks are bendy straws, each one down into a mega slushie (docs/creatures/WAVE-4.md).

One skinned body mesh on the creature bone set (Root, Hips, Spine, Neck, Head, Mouth, LeftArm, RightArm, LeftLeg,
RightLeg, Tail, as src/shared/Logic/CreatureSpec) at the pivots of its concept skeleton (glowup.py, build_tricheco),
plus rigid props in a second FBX for the served moment:
  CupsFull   the two mega slushies, full under domed lids (its left blue raspberry, its right cherry): shown at rest
  CupsEmpty  the same two cups sucked flat and crumpled: swapped in when GLU GLU! drains them
  Freeze     BRAIN FREEZE: an ice cap over the top of the head with squeezed-shut eyes and strained brows, ice
             crystals out of the crown, icicles on the moustache and chattering teeth; shown during the freeze, it
             follows the Head bone (a RigidConstraint to the Head bone, or set its CFrame from the bone each frame)
The props are not skinned: three plain meshes, so the importer has no shared-skeleton guesswork to do.

The body is one smooth plush shape (metaballs frozen into a mesh, mirrored, reduced to the budget) with smooth
weights; flippers, bristles and straws are rigid parts joined into the same mesh (the straws bend from Head at the
mouth to Root in the cups, so they stretch with the head and the cups stay put). The 1024 texture is painted by this
script (numpy) from the same world-space maps the UVs use, so paint and UVs always agree.

Built on lowpoly_pellicano.py (same folder): Atlas, Builder, bm_ball, M, make_material, join_parts, skin, export axes.
Headless:  run-blender-own.ps1 -Script lowpoly_tricheco.py -Job '{...}'   (job.json next to this file)
job.json: {"version": "v01", "out": <dir>, "export": true, "render": true, "engine": "cycles" | "workbench",
           "res": 1000, "samples": 40, "threads": 3, "body_tris": 1800, "seed": 64,
           "views": ["card", "34", "front", "side", "back34", "face"],
           "poses": ["glu", "mid"], "pose_views": ["card", "34", "front", "face"]}
  pose "glu" = the BRAIN FREEZE key pose with the props swapped; "mid" = the key halfway there the long way round
  (arms out to the side). The specs' freeze_pose gives both as Luau Bone.Transforms in the bones' own axes.
Renders on the CPU at below-normal priority, so other work keeps the GPU. Refuses to overwrite a saved .blend.
"""
import bpy, bmesh, math, os, sys, json, time, random
import numpy as np
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import lowpoly_pellicano as LP

D2R = math.pi / 180.0
NAME = "Tricheco"

# ------------------------------------------------------------------ skeleton (Blender: x = its LEFT, -y = front, z = up)
# The concept skeleton (glowup.py build_tricheco: skeleton(c, hips, spine, neck, head, mouth, arm, leg, tail)).
# Roblox = (-x, z, y) with the Z-forward / Y-up export, as the Pellicano and Stellina.
BONES = [
    ("Root", None, (0.0, 0.0, 0.0)),
    ("Hips", "Root", (0.0, 0.3, 1.6)),
    ("Spine", "Hips", (0.0, 0.3, 3.0)),
    ("Neck", "Spine", (0.0, -0.1, 4.7)),
    ("Head", "Neck", (0.0, -0.45, 5.4)),
    ("Mouth", "Head", (0.0, -1.6, 4.8)),
    ("LeftArm", "Spine", (1.72, -0.25, 3.9)),
    ("RightArm", "Spine", (-1.72, -0.25, 3.9)),
    ("LeftLeg", "Hips", (1.4, -0.5, 0.3)),
    ("RightLeg", "Hips", (-1.4, -0.5, 0.3)),
    ("Tail", "Hips", (0.0, 1.8, 0.6)),
]
BONE_LEN = 0.4
PIV = {n: Vector(p) for n, _, p in BONES}

# ------------------------------------------------------------------ body plan (the concept's beauty-pass blobs)
# (name, centre, visible radii); names ending in L are mirrored to R
BLOBS = [
    ("body", (0.0, 0.3, 2.55), (2.0, 1.75, 2.6)),
    ("seat", (0.0, 0.3, 0.78), (1.7, 1.5, 0.78)),
    ("belly", (0.0, -0.62, 2.3), (1.4, 1.0, 1.85)),
    ("shoulderL", (1.12, 0.42, 3.6), (1.0, 0.95, 0.85)),
    ("rollL", (1.2, 0.3, 1.5), (0.75, 0.75, 0.5)),
    ("backroll", (0.0, 1.4, 2.0), (1.3, 0.6, 0.55)),
    ("head", (0.0, -0.45, 5.8), (1.42, 1.3, 1.2)),       # 1.1x the concept head, as the livelier pass: reads on a phone
    ("padL", (0.5, -1.55, 5.25), (0.64, 0.54, 0.53)),
    ("nose", (0.0, -1.66, 5.7), (0.44, 0.33, 0.23)),
    ("chin", (0.0, -1.42, 4.55), (0.52, 0.42, 0.27)),
]
MB_T, MB_S = 0.6, 3.0
MB_K = math.sqrt(1.0 - (MB_T / MB_S) ** (1.0 / 3.0))   # a lone element shows this share of its size
INFL = 0.9            # overlapping elements add up; shrink a little so the union keeps the concept's size
MB_RES = 0.06

# front flippers: a bent arm (shoulder -> elbow -> paddle), rigid on its arm bone. At rest the paddles hug the cups;
# one turn about the shoulder lays them on its temples with the elbows out for the BRAIN FREEZE (with straight arms
# the paddles beside the head read as floppy ears, as in the concept's first render, WAVE-4.md)
UPPER, FORE = 1.05, 1.25                  # shoulder to elbow, elbow to paddle centre
PAD_REST = Vector((2.08, -1.95, 2.85))    # paddle centre against its left cup at rest (mirrored for the right)
PAD_TEMPLE = Vector((1.55, -0.7, 5.85))   # paddle centre on its left temple in the freeze
ELBOW_REST = Vector((-0.2, 0.6, 1.0))     # which way the elbow points at rest: up and back, close to the body
ELBOW_TEMPLE = Vector((1.0, -0.6, -0.2))  # and in the freeze: out to the side, a little forward
PALM_TEMPLE = 0.65                        # how much the one rigid paddle favours lying on the temple over the cup
PADDLE = (0.17, 0.43, 0.66)
# the bendy straws (concept path), mouth corner down into the cup
STRAW_P = [(0.36, -1.75, 4.95), (0.4, -1.98, 4.45), (0.5, -2.12, 4.0), (0.8, -2.3, 3.7), (1.12, -2.42, 3.52),
           (1.27, -2.45, 3.15), (1.3, -2.45, 2.2)]
STRAW_R, STRAW_SIDES = 0.12, 6
STRAW_UV_LEN = 3.6    # studs of straw the stripe region covers
STRAW_PERIOD = 0.32   # studs per stripe turn
# the mega slushies
CUP_X, CUP_Y, CUP_H = 1.3, -2.45, 2.7
CUP_R0, CUP_R1 = 0.5, 0.74
CUP_SEG = 14
DOME = [(0.76, 0.0), (0.69, 0.26), (0.42, 0.49), (0.13, 0.56)]
CAP_OFF = 0.045       # the ice cap stands this far off the head

# ------------------------------------------------------------------ texture layout (pixels, top-left origin)
PROJ = {"xmin": -2.75, "xmax": 2.75, "zmin": -0.15, "zmax": 7.25}      # body_front / body_back: planar (x, z)
FACE = {"xmin": -1.4, "xmax": 1.4, "zmin": 4.25, "zmax": 7.05}         # the sharper face square
SWATCHES = [
    ("SKIN", "#B47B5E"), ("SKIN_DARK", "#93593F"), ("BELLY", "#D39E80"), ("PAD", "#EDC6A8"), ("NOSE", "#6E3E2E"),
    ("DOT", "#7A4A36"), ("BRISTLE", "#FFF6E4"), ("FLIPPER", "#8A5039"), ("STRAW_RED", "#E8213C"),
    ("STRAW_WHITE", "#FAFAF7"), ("CUP_WHITE", "#F7F5EF"), ("CHERRY", "#E8213C"), ("BLUE", "#2E7DE0"), ("RIM", "#F4F1EA"),
    ("TOOTH", "#FFFDF5"), ("MOUTH", "#3A1A14"), ("ICE", "#BFE6FF"), ("ICE_DEEP", "#6FC3F0"), ("SNOW", "#FFFFFF"),
    ("EYE", "#24130E"), ("CHEVRON", "#1B2A48"), ("STRAIN", "#3D6FA3"), ("BROW", "#6B3A28"), ("WHITE", "#FFFFFF"),
]
STRIPS = [
    ("FLIP", [(0.0, "#7E4631"), (1.0, "#A46A4E")]),
    ("LID_BLUE", [(0.0, "#2F8FE6"), (0.3, "#5DB6FF"), (0.62, "#BFE3FF"), (1.0, "#F2FAFF")]),
    ("LID_CHERRY", [(0.0, "#E3283E"), (0.3, "#FF5A6B"), (0.62, "#FFC3CA"), (1.0, "#FFF4F5")]),
    ("LID_EMPTY", [(0.0, "#CFE6F5"), (1.0, "#F7FBFF")]),
    ("ICE", [(0.0, "#62B6EA"), (0.45, "#A8DBFA"), (1.0, "#F4FCFF")]),
    ("CRYSTAL", [(0.0, "#73C6F7"), (0.6, "#C8ECFF"), (1.0, "#FFFFFF")]),
]
LAYOUT = {
    "size": 1024,
    "names": [n for n, _ in SWATCHES],
    "swatch": {"x": 0, "y": 0, "cell": 32, "cols": 32},
    "strips": {"x": 0, "y": 40, "w": 32, "h": 512, "margin": 6, "list": [{"name": n} for n, _ in STRIPS]},
    "straw": {"x": 200, "y": 40, "w": 64, "h": 512},
    "cupL": {"x": 272, "y": 40, "w": 224, "h": 160},
    "cupR": {"x": 272, "y": 208, "w": 224, "h": 160},
    "teeth": {"x": 272, "y": 376, "w": 224, "h": 64},
    "face": {"x": 504, "y": 40, "w": 512, "h": 512},
    "body_front": {"x": 8, "y": 560, "w": 448, "h": 456},
    "body_back": {"x": 464, "y": 560, "w": 448, "h": 456},
}
PAD_PX = 6
# pinkish brown, a step darker than the concept's flat #C98B6B so it reads as a walrus (not a peach sea lion) under
# bright light; darker at the bottom, lighter on the crown
BODY_STOPS = [(-0.1, "#7F4A36"), (1.0, "#90583F"), (2.4, "#A36A50"), (4.0, "#B27A5E"), (5.6, "#BB8466"), (7.1, "#C18B6C")]
C = dict(SWATCHES)
C.update({"FOLD": "#74412F", "BLUSH": "#E8857A", "SKIN_LIGHT": "#C99075", "NOSTRIL": "#2A140E", "NOSE_HI": "#A2654E"})

EYES = [(0.6, 6.16), (-0.6, 6.16)]
EYE_R = (0.16, 0.2)
PADS = [(0.5, 5.25), (-0.5, 5.25)]
PAD_R = (0.64, 0.54, 0.53)
DOTS = [(0.25, 0.25), (0.55, 0.2), (0.82, 0.1), (0.35, -0.05), (0.65, -0.12), (0.2, -0.3), (0.5, -0.35), (0.78, -0.3)]


def smoothstep(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def mir(v, s):
    return Vector((v[0] * s, v[1], v[2]))


def blob_list():
    out = []
    for name, c, r in BLOBS:
        out.append((name, Vector(c), r))
        if name.endswith("L"):
            out.append((name[:-1] + "R", Vector((-c[0], c[1], c[2])), r))
    return out


def dot_points(s):
    """The concept's whisker dots on the pad (on_ellipsoid of a direction), as (x, z) on the face."""
    pts = []
    for ax, az in DOTS:
        d = Vector((ax * s, -1.0, az)).normalized()
        pts.append((PADS[0][0] * s + PAD_R[0] * d.x, PADS[0][1] + PAD_R[2] * d.z))
    return pts


# ================================================================== the texture (numpy, sRGB values)
def hexrgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], dtype=np.float32)


def smooth01(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def ramp(T, stops):
    ts = [t for t, _ in stops]
    cols = np.stack([hexrgb(c) for _, c in stops])
    return np.stack([np.interp(T, ts, cols[:, k]) for k in range(3)], axis=-1).astype(np.float32)


def ell_dist(X, Z, cx, cz, rx, rz, rot=0.0):
    dx, dz = X - cx, Z - cz
    if rot:
        c, s = math.cos(rot), math.sin(rot)
        dx, dz = c * dx + s * dz, -s * dx + c * dz
    return (np.sqrt((dx / rx) ** 2 + (dz / rz) ** 2) - 1.0) * min(rx, rz)


def seg_dist(X, Z, a, b):
    ax, az = a
    vx, vz = b[0] - ax, b[1] - az
    t = np.clip(((X - ax) * vx + (Z - az) * vz) / (vx * vx + vz * vz + 1e-12), 0.0, 1.0)
    return np.hypot(X - ax - t * vx, Z - az - t * vz)


def poly_dist(X, Z, pts):
    d = None
    for a, b in zip(pts, pts[1:]):
        e = seg_dist(X, Z, a, b)
        d = e if d is None else np.minimum(d, e)
    return d


def fill(col, dist, colour, alpha=1.0, soft=0.01):
    """Blend colour where dist < 0 (a signed distance in the same units as soft), with a soft edge."""
    m = np.clip(0.5 - dist / max(soft, 1e-6), 0.0, 1.0) * alpha
    col[...] = col * (1.0 - m[..., None]) + hexrgb(colour) * m[..., None]


def arc_pts(cx, cz, rx, rz, a0, a1, n=14):
    return [(cx + rx * math.cos(a0 + (a1 - a0) * k / (n - 1)), cz + rz * math.sin(a0 + (a1 - a0) * k / (n - 1)))
            for k in range(n)]


def body_field(X, Z, front, px):
    """Colour of the body at world (x, z), seen from the front (front=True) or from behind."""
    col = ramp(Z, BODY_STOPS)
    aX = np.abs(X)
    if front:
        fill(col, ell_dist(X, Z, 0.0, 2.35, 1.3, 1.72), C["BELLY"], 0.9, soft=0.45)
        for z0 in (1.6, 2.35, 3.1):        # soft skin folds over the belly
            d = np.abs(Z - (z0 - 0.1 * (X / 1.2) ** 2)) - 0.028
            fill(col, d, C["FOLD"], 0.18 * smooth01(1.15, 0.7, aX), soft=0.06)
        neck_fade = smooth01(0.5, 0.85, aX) * smooth01(2.3, 1.8, aX)
    else:
        for z0 in (1.7, 2.7):              # two soft folds on the back
            d = np.abs(Z - (z0 - 0.06 * (X / 1.6) ** 2)) - 0.03
            fill(col, d, C["FOLD"], 0.12 * smooth01(1.9, 1.3, aX), soft=0.08)
        neck_fade = smooth01(2.3, 1.8, aX)
    for z0 in (4.05, 4.52):                # the neck folds of the concept
        fill(col, np.abs(Z - z0) - 0.035, C["FOLD"], 0.38 * neck_fade, soft=0.06)
    if not front:
        return col
    # ---- the face: whisker pads, nose, dots, eyes, brows, blush
    for (cx, cz) in PADS:
        fill(col, ell_dist(X, Z, cx, cz, PAD_R[0] + 0.03, PAD_R[2] + 0.03), C["PAD"], 1.0, soft=0.07)
    fill(col, ell_dist(X, Z, 0.0, 4.5, 0.44, 0.22), C["SKIN_LIGHT"], 0.55, soft=0.12)    # chin
    fill(col, ell_dist(X, Z, 0.0, 5.69, 0.34, 0.19), C["NOSE"], 1.0, soft=px * 1.5)
    fill(col, ell_dist(X, Z, -0.07, 5.76, 0.11, 0.045), C["NOSE_HI"], 0.7, soft=0.02)
    for s in (1, -1):
        fill(col, ell_dist(X, Z, 0.13 * s, 5.66, 0.065, 0.04, rot=-25 * D2R * s), C["NOSTRIL"], 1.0, soft=px * 1.2)
        for (dx, dz) in dot_points(s):
            fill(col, np.hypot(X - dx, Z - dz) - 0.042, C["DOT"], 1.0, soft=px * 1.2)
        fill(col, ell_dist(X, Z, 0.98 * s, 5.72, 0.25, 0.13), C["BLUSH"], 0.35, soft=0.12)
    for (ex, ez) in EYES:
        fill(col, ell_dist(X, Z, ex, ez, EYE_R[0], EYE_R[1]), C["EYE"], 1.0, soft=px * 1.3)
        fill(col, np.hypot(X - (ex - 0.045), Z - (ez + 0.07)) - 0.056, C["WHITE"], 1.0, soft=px * 1.2)
        fill(col, np.hypot(X - (ex + 0.05), Z - (ez - 0.08)) - 0.026, C["WHITE"], 0.75, soft=px * 1.2)
        brow = arc_pts(ex, ez + 0.17, 0.25, 0.17, 40 * D2R, 140 * D2R)
        fill(col, poly_dist(X, Z, brow) - 0.03, C["BROW"], 1.0, soft=px * 1.4)
    return col


def straw_field(U, V):
    s = V * STRAW_UV_LEN
    ph = np.mod(U + s / STRAW_PERIOD, 1.0)
    e = np.where(ph < 0.5, np.minimum(ph, 0.5 - ph), -np.minimum(ph - 0.5, 1.0 - ph))
    m = np.clip(0.5 + e / 0.03, 0.0, 1.0)
    w, r = hexrgb(C["STRAW_WHITE"]), hexrgb(C["STRAW_RED"])
    return (w * (1.0 - m[..., None]) + r * m[..., None]).astype(np.float32)


def cup_field(U, V, band_hex):
    col = np.empty(U.shape + (3,), np.float32)
    col[...] = hexrgb(C["CUP_WHITE"])
    du = 1.0 / 224.0
    inband = np.minimum(V - 0.205, 0.8 - V)        # > 0 inside the band
    fill(col, -inband, band_hex, 1.0, soft=0.006)
    edge = np.minimum(np.abs(V - 0.205), np.abs(V - 0.8)) - 0.004
    fill(col, edge, "#000000", 0.18, soft=0.006)
    # a white snowflake on the front (u = 0.5 faces -Y), drawn in studs
    circ = 2 * math.pi * 0.62
    wu, wv = (U - 0.5) * circ, (V - 0.5) * CUP_H
    d = None
    for k in range(6):
        a = k * math.pi / 3 + math.pi / 2
        tip = (0.33 * math.cos(a), 0.33 * math.sin(a))
        segs = [((0.0, 0.0), tip)]
        for sgn in (1, -1):
            b = (0.2 * math.cos(a), 0.2 * math.sin(a))
            segs.append((b, (b[0] + 0.1 * math.cos(a + sgn * 0.8), b[1] + 0.1 * math.sin(a + sgn * 0.8))))
        for p, q in segs:
            e = seg_dist(wu, wv, p, q)
            d = e if d is None else np.minimum(d, e)
    fill(col, d - 0.032, C["WHITE"], 1.0, soft=0.012)
    fill(col, np.abs(U - 0.36) - 0.025, C["WHITE"], 0.3, soft=0.02)     # a gloss stripe
    return col


def teeth_field(U, V):
    col = np.empty(U.shape + (3,), np.float32)
    col[...] = hexrgb(C["MOUTH"])
    inner = np.minimum(np.minimum(U - 0.05, 0.95 - U) * 0.92, np.minimum(V - 0.16, 0.84 - V) * 0.26)
    fill(col, -inner, C["TOOTH"], 1.0, soft=0.004)
    for k in range(1, 7):
        fill(col, np.abs(U - (0.05 + 0.9 * k / 7.0)) * 0.92 - 0.006, C["MOUTH"], 1.0, soft=0.004)
    fill(col, np.abs(V - 0.5) * 0.26 - 0.008, C["MOUTH"], 1.0, soft=0.004)
    return col


def paint_atlas(path):
    S = LAYOUT["size"]
    A = np.empty((S, S, 4), np.float32)
    A[..., :3] = 0.5
    A[..., 3] = 1.0
    sw = LAYOUT["swatch"]
    for i, (n, h) in enumerate(SWATCHES):
        x = sw["x"] + (i % sw["cols"]) * sw["cell"]
        y = sw["y"] + (i // sw["cols"]) * sw["cell"]
        A[y:y + sw["cell"], x:x + sw["cell"], :3] = hexrgb(h)
    st = LAYOUT["strips"]
    ys = np.arange(st["y"], st["y"] + st["h"])
    f = np.clip((st["y"] + st["h"] - 1 - st["margin"] - ys) / float(st["h"] - 1 - 2 * st["margin"]), 0.0, 1.0)
    for k, (n, stops) in enumerate(STRIPS):
        x = st["x"] + k * st["w"]
        A[st["y"]:st["y"] + st["h"], x:x + st["w"], :3] = ramp(f, stops)[:, None, :]

    def region(key, fn):
        R = LAYOUT[key]
        x0, y0, w, h = R["x"], R["y"], R["w"], R["h"]
        xs = np.arange(max(0, x0 - PAD_PX), min(S, x0 + w + PAD_PX))
        ys = np.arange(max(0, y0 - PAD_PX), min(S, y0 + h + PAD_PX))
        PX, PY = np.meshgrid(xs + 0.5, ys + 0.5)
        U = (PX - x0) / w
        V = 1.0 - (PY - y0) / h
        A[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1, :3] = np.clip(fn(U, V, w, h), 0.0, 1.0)

    def body(front, rect, mirror):
        def fn(U, V, w, h):
            uu = 1.0 - U if mirror else U
            X = rect["xmin"] + uu * (rect["xmax"] - rect["xmin"])
            Z = rect["zmin"] + V * (rect["zmax"] - rect["zmin"])
            return body_field(X, Z, front, (rect["xmax"] - rect["xmin"]) / w)
        return fn

    region("body_front", body(True, PROJ, False))
    region("body_back", body(False, PROJ, True))
    region("face", body(True, FACE, False))
    region("straw", lambda U, V, w, h: straw_field(U, V))
    region("cupL", lambda U, V, w, h: cup_field(U, V, C["BLUE"]))
    region("cupR", lambda U, V, w, h: cup_field(U, V, C["CHERRY"]))
    region("teeth", lambda U, V, w, h: teeth_field(U, V))
    img = bpy.data.images.new("TrichecoAtlasPaint", S, S, alpha=True)
    img.pixels.foreach_set(np.ascontiguousarray(np.flipud(A)).ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return path


# ================================================================== geometry helpers
def paint_uvs(me, atlas, spec):
    kind = spec[0]
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    if kind == "keep":
        return
    co = [v.co.copy() for v in me.vertices]
    for p in me.polygons:
        for li in p.loop_indices:
            c = co[me.loops[li].vertex_index]
            if kind == "solid":
                t = atlas.swatch(spec[1])
            elif kind == "grad":       # a strip by local height
                t = atlas.grad(spec[1], (c.z - spec[2]) / (spec[3] - spec[2]))
            else:
                raise ValueError(kind)
            uv.data[li].uv = t


class Builder(LP.Builder):
    """lowpoly_pellicano's Builder with this creature's UV kinds (solid, grad, keep)."""

    def part(self, name, bone, bm, paint, W, bevel=None, smooth=True):
        me = bpy.data.meshes.new(self.prefix + name)
        bm.normal_update()
        bm.to_mesh(me)
        bm.free()
        if smooth:
            me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        paint_uvs(me, self.atlas, paint)
        me.transform(W)
        me.update()
        ob = bpy.data.objects.new(self.prefix + name, me)
        self.coll.objects.link(ob)
        vg = ob.vertex_groups.new(name=bone)
        vg.add(list(range(len(me.vertices))), 1.0, "REPLACE")
        ob["bone"] = bone
        self.parts.append(ob)
        return ob


def frame(z_axis, x_hint, origin):
    z = Vector(z_axis).normalized()
    x = (Vector(x_hint) - z * Vector(x_hint).dot(z)).normalized()
    y = z.cross(x)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = Vector(origin)
    return m


def bm_tube_r(pts, radii, sides, atlas=None, uv=None, caps=True):
    """A tube along world points with a radius per point (parallel-transported rings). uv: None (paint later) or a
    function (u_around, s_along) -> UV, written as the "keep" UVs; s is the arc length."""
    pts = [Vector(p) for p in pts]
    n = len(pts)
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap") if uv else None
    s = [0.0]
    for i in range(1, n):
        s.append(s[-1] + (pts[i] - pts[i - 1]).length)
    d0 = (pts[1] - pts[0]).normalized()
    prev = d0.orthogonal().normalized()
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        u = (prev - d * prev.dot(d)).normalized()
        w = d.cross(u)
        prev = u
        rings.append([bm.verts.new(p + (u * math.cos(2 * math.pi * k / sides) + w * math.sin(2 * math.pi * k / sides)) * radii[i])
                      for k in range(sides)])
    for i in range(n - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            if uv:
                for lp, (uu, ss) in zip(f.loops, ((k / sides, s[i]), ((k + 1) / sides, s[i]),
                                                   ((k + 1) / sides, s[i + 1]), (k / sides, s[i + 1]))):
                    lp[uvl].uv = uv(uu, ss)
    if caps:
        for ring in (rings[0], rings[-1]):
            f = bm.faces.new(ring)
            if uv:
                for lp in f.loops:
                    lp[uvl].uv = uv(0.5, 0.0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm, s


def bm_lathe_uv(profile, seg, uv, warp=None, bottom=True, top=False):
    """Rings of (r, z) from the base up; column 0 faces -Y. uv(u, i, z) -> UV with u = 0.5 at the front (the seam at
    the back). warp(r, z, a) -> r crumples it."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    rings = []
    for r, z in profile:
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg - math.pi / 2
            rr = warp(r, z, a) if warp else r
            ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(seg):
            k2 = (k + 1) % seg
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            ua = ((k / seg) + 0.5) % 1.0
            ub = ua + 1.0 / seg
            for lp, (uu, ii) in zip(f.loops, ((ua, i), (ub, i), (ub, i + 1), (ua, i + 1))):
                lp[uvl].uv = uv(uu, ii, profile[ii][1])
    for flag, ring, idx in ((bottom, rings[0], 0), (top, rings[-1], len(rings) - 1)):
        if flag:
            f = bm.faces.new(ring)
            for lp in f.loops:
                lp[uvl].uv = uv(None, idx, profile[idx][1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def bm_torus(R, r, seg, rseg):
    bm = bmesh.new()
    rings = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        c = Vector((math.cos(a), math.sin(a), 0.0))
        rings.append([bm.verts.new(c * (R + r * math.cos(2 * math.pi * j / rseg)) + Vector((0, 0, r * math.sin(2 * math.pi * j / rseg))))
                      for j in range(rseg)])
    for i in range(seg):
        i2 = (i + 1) % seg
        for j in range(rseg):
            j2 = (j + 1) % rseg
            bm.faces.new((rings[i][j], rings[i2][j], rings[i2][j2], rings[i][j2]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def catmull(P, n_per):
    P = [Vector(p) for p in P]
    out = []
    for i in range(len(P) - 1):
        p0, p1, p2, p3 = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
        for k in range(n_per):
            t = k / n_per
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t))
    out.append(P[-1])
    return out


# ================================================================== the plush body
def blob_mesh(coll):
    mb = bpy.data.metaballs.new(NAME + "_mb")
    mb.resolution = MB_RES
    mb.render_resolution = MB_RES
    mb.threshold = MB_T
    for name, c, r in blob_list():
        el = mb.elements.new()
        el.type = "ELLIPSOID"
        el.co = tuple(c)
        el.radius = 1.0
        el.stiffness = MB_S
        el.size_x, el.size_y, el.size_z = (r[0] / MB_K * INFL, r[1] / MB_K * INFL, r[2] / MB_K * INFL)
    tmp = bpy.data.objects.new(NAME + "_mb_tmp", mb)
    coll.objects.link(tmp)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp, do_unlink=True)
    bpy.data.metaballs.remove(mb)
    symmetrize(me)
    return me


def symmetrize(me):
    """Keep the x >= 0 half and mirror it, so the reduction (with X symmetry) and the weights come out mirrored."""
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5,
                           plane_co=(0.0, 0.0, 0.0), plane_no=(1.0, 0.0, 0.0), clear_inner=True)
    for v in bm.verts:
        if abs(v.co.x) < 1e-4:
            v.co.x = 0.0
    ret = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])
    for e in ret["geom"]:
        if isinstance(e, bmesh.types.BMVert):
            e.co.x = -e.co.x
    bmesh.ops.reverse_faces(bm, faces=[e for e in ret["geom"] if isinstance(e, bmesh.types.BMFace)])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()


def folds(bm):
    bm.faces.ensure_lookup_table()
    bad = []
    for f in bm.faces:
        nb = Vector()
        for e in f.edges:
            for g in e.link_faces:
                if g is not f:
                    nb += g.normal
        if nb.length > 1e-9 and f.normal.dot(nb.normalized()) < 0.2:
            bad.append(f)
    return bad


def decimate(coll, me, target, log=None):
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    ob = bpy.data.objects.new(NAME + "_dec_tmp", me)
    coll.objects.link(ob)
    md = ob.modifiers.new("Decimate", "DECIMATE")
    md.decimate_type = "COLLAPSE"
    md.ratio = min(1.0, target / float(tris))
    md.use_collapse_triangulate = True
    md.use_symmetry = True
    md.symmetry_axis = "X"
    bpy.context.view_layer.update()
    me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.meshes.remove(me)
    bm = bmesh.new()
    bm.from_mesh(me2)
    for v in bm.verts:                    # it sits flat on its rump
        if v.co.z < 0.0:
            v.co.z = 0.0
    bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    first = len(folds(bm))
    for it in range(6):
        bad = folds(bm)
        if not bad:
            break
        vs = list({v for f in bad for v in f.verts})
        bmesh.ops.smooth_vert(bm, verts=vs, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True,
                              mirror_clip_x=True)
        bm.normal_update()
    last = len(folds(bm))
    if log:
        log.write("decimate: %d folded faces after the reduction, %d after relaxing\n" % (first, last))
    bm.to_mesh(me2)
    bm.free()
    return me2, tris


def body_uvs(me, atlas):
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    co = [v.co.copy() for v in me.vertices]
    nface = 0
    P, F = PROJ, FACE
    for p in me.polygons:
        vs = [co[i] for i in p.vertices]
        front = p.normal.y < 0.0
        in_face = front and all(F["xmin"] <= c.x <= F["xmax"] and F["zmin"] <= c.z <= F["zmax"] for c in vs)
        nface += in_face
        for li in p.loop_indices:
            c = co[me.loops[li].vertex_index]
            if in_face:
                t = atlas.region("face", (c.x - F["xmin"]) / (F["xmax"] - F["xmin"]),
                                 (c.z - F["zmin"]) / (F["zmax"] - F["zmin"]))
            else:
                u = (c.x - P["xmin"]) / (P["xmax"] - P["xmin"])
                v = (c.z - P["zmin"]) / (P["zmax"] - P["zmin"])
                t = atlas.region("body_front", u, v) if front else atlas.region("body_back", 1.0 - u, v)
            uv.data[li].uv = t
    return nface


def ell_member(p, c, r):
    """1 well inside the ellipsoid, 0 outside, smooth across its skin."""
    k = math.sqrt(((p.x - c[0]) / r[0]) ** 2 + ((p.y - c[1]) / r[1]) ** 2 + ((p.z - c[2]) / r[2]) ** 2)
    return smoothstep(1.15, 0.85, k)


def body_weights(c):
    p = Vector(c)
    a1 = smoothstep(1.9, 2.7, p.z)        # Hips -> Spine
    a2 = smoothstep(4.15, 4.7, p.z)       # Spine -> Neck
    a3 = smoothstep(4.85, 5.35, p.z)      # Neck -> Head
    w = {"Hips": 1.0 - a1, "Spine": a1 * (1.0 - a2), "Neck": a2 * (1.0 - a3), "Head": a2 * a3}

    def take(bone, m):
        nonlocal w
        if m > 0.0:
            w = {k: v * (1.0 - m) for k, v in w.items()}
            w[bone] = w.get(bone, 0.0) + m

    # the muzzle and nose are rigid on Head, the chin on Mouth (the jaw), the back of the seat on Tail
    take("Head", max(ell_member(p, (0.5, -1.5, 5.25), (0.88, 0.78, 0.74)),
                     ell_member(p, (-0.5, -1.5, 5.25), (0.88, 0.78, 0.74)),
                     ell_member(p, (0.0, -1.58, 5.72), (0.62, 0.56, 0.42))))
    take("Mouth", ell_member(p, (0.0, -1.38, 4.5), (0.74, 0.62, 0.43)))
    take("Tail", smoothstep(1.15, 1.8, p.y) * smoothstep(1.8, 0.9, p.z))
    top = sorted(((v, k) for k, v in w.items() if v > 0.02), reverse=True)[:4]
    s = sum(v for v, _ in top)
    return {k: v / s for v, k in top}


BVH = None
MISSES = []           # surface lookups that fell off the silhouette (logged)


def init_bvh(me):
    global BVH
    BVH = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons])


def front_y(x, z):
    hit = BVH.ray_cast(Vector((x, -20.0, z)), Vector((0.0, 1.0, 0.0)))
    return None if hit[0] is None else hit[0].y


def surf(x, z, push=0.0):
    """Point on the front surface pushed out along its normal, and the normal."""
    hit = BVH.ray_cast(Vector((x, -20.0, z)), Vector((0.0, 1.0, 0.0)))
    if hit[0] is None:        # off the silhouette: the nearest surface point instead
        loc, nrm, idx, dist = BVH.find_nearest(Vector((x, -1.0, z)))
        hit = (loc, nrm)
        MISSES.append((round(x, 2), round(z, 2)))
    n = hit[1].normalized()
    if n.y > 0:
        n = -n
    return hit[0] + n * push, n


def build_body(b, coll, target, log):
    me = blob_mesh(coll)
    me, raw = decimate(coll, me, target, log)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    nface = body_uvs(me, b.atlas)
    me.update()
    ob = bpy.data.objects.new(b.prefix + "body", me)
    coll.objects.link(ob)
    groups = {}
    for v in me.vertices:
        for bone, wt in body_weights(v.co).items():
            if bone not in groups:
                groups[bone] = ob.vertex_groups.new(name=bone)
            groups[bone].add([v.index], wt, "REPLACE")
    b.parts.append(ob)
    log.write("body: %d metaball tris reduced to %d (%d on the face square)\n"
              % (raw, sum(len(p.vertices) - 2 for p in me.polygons), nface))
    return ob


# ================================================================== parts on the body mesh
def fmt(v):
    return "(%.2f, %.2f, %.2f)" % tuple(v)


def arm_plan(s):
    """Shoulder, elbow and paddle centre at rest, and the shoulder turn R for the freeze pose. R is exact: it maps the
    rest chord (shoulder to paddle) and elbow direction onto the freeze ones."""
    S = PIV[("Left" if s > 0 else "Right") + "Arm"]
    P0, P1 = mir(PAD_REST, s), mir(PAD_TEMPLE, s)
    c = (P0 - S).length
    c0, c1 = (P0 - S).normalized(), (P1 - S).normalized()

    def perp(hint, ax):
        return (hint - ax * hint.dot(ax)).normalized()
    e0, e1 = perp(mir(ELBOW_REST, s), c0), perp(mir(ELBOW_TEMPLE, s), c1)
    a = (UPPER ** 2 - FORE ** 2 + c * c) / (2.0 * c)
    h = math.sqrt(max(0.0, UPPER ** 2 - a * a))
    E0 = S + c0 * a + e0 * h
    F0 = Matrix((c0, e0, c0.cross(e0))).transposed()
    F1 = Matrix((c1, e1, c1.cross(e1))).transposed()
    return S, E0, P0, F1 @ F0.transposed()


def build_flippers(b, log):
    head_c = Vector((0.0, -0.45, 5.8))
    for s, n in ((1, "Left"), (-1, "Right")):
        S, E0, P0, R = arm_plan(s)
        u = (E0 - S).normalized()
        f = (P0 - E0).normalized()
        pts = catmull([S - u * 0.35, S, E0, P0 - f * 0.3], 2)
        L = [0.0]
        for i in range(1, len(pts)):
            L.append(L[-1] + (pts[i] - pts[i - 1]).length)
        bm, _ = bm_tube_r(pts, [0.42 - 0.17 * (l / L[-1]) for l in L], 8)
        b.part("arm" + n, n + "Arm", bm, ("solid", "SKIN"), Matrix.Identity(4))
        # one rigid paddle: its palm splits the difference between the cup (rest) and the temple (freeze)
        n_rest = Vector((CUP_X * s - P0.x, CUP_Y - P0.y, 0.0)).normalized()
        P1 = S + R @ (P0 - S)
        n_frz = (head_c - P1).normalized()
        nn = n_rest * (1.0 - PALM_TEMPLE) + (R.transposed() @ n_frz) * PALM_TEMPLE
        nn = (nn - f * nn.dot(f)).normalized()
        b.part("paddle" + n, n + "Arm", LP.bm_ball(PADDLE, 10, 7), ("grad", "FLIP", -PADDLE[2], PADDLE[2]),
               frame(f, nn, P0))
        log.write("arm %s: elbow at rest %s, in the freeze %s; paddle in the freeze %s; palm to cup %.2f, to temple %.2f\n"
                  % (n, fmt(E0), fmt(S + R @ (E0 - S)), fmt(P1), n_rest.dot(nn), n_frz.dot(R @ nn)))
        b.part("flipper" + n, n + "Leg", LP.bm_ball((0.8, 0.45, 0.14), 12, 6), ("grad", "FLIP", -0.14, 0.14),
               LP.M((1.45 * s, -0.75, 0.14), (0, 0, -32 * s)))


def build_bristles(b):
    for s in (1, -1):
        for i, (ax, az) in enumerate(((0.15, -0.5), (0.45, -0.55), (0.75, -0.45), (0.95, -0.3))):
            d = Vector((ax * s, -0.8, az)).normalized()
            x, z = PADS[0][0] * s + PAD_R[0] * d.x, PADS[0][1] + PAD_R[2] * d.z
            p, nrm = surf(x, z, -0.03)
            e = p + Vector((0.04 * s * (i + 1), -0.14, -0.36))
            bm, _ = bm_tube_r([p, p.lerp(e, 0.5) + Vector((0, -0.03, 0)), e], [0.05, 0.04, 0.018], 5)
            b.part("bristle%d_%d" % (s + 1, i), "Head", bm, ("solid", "BRISTLE"), Matrix.Identity(4))


def straw_path(s):
    P = [mir(p, s) for p in STRAW_P]
    path = catmull(P, 8)
    L = [0.0]
    for i in range(1, len(path)):
        L.append(L[-1] + (path[i] - path[i - 1]).length)
    # the bendy part: from the third control point to the fifth
    i2 = 2 * 8
    i4 = 4 * 8
    z0, z1 = L[i2] - 0.04, L[i4]
    out, radii, svals = [], [], []
    t = 0.0
    total = L[-1]
    while t <= total + 1e-6:
        out.append(t)
        t += 0.05 if z0 - 0.05 <= t <= z1 else 0.24
    if out[-1] < total - 1e-4:
        out.append(total)
    pts = []
    for t in out:
        j = max(0, min(len(L) - 2, next((k for k in range(len(L) - 1) if L[k + 1] >= t), len(L) - 2)))
        f = (t - L[j]) / max(1e-9, L[j + 1] - L[j])
        pts.append(path[j].lerp(path[j + 1], f))
        ridge = 0.0
        if z0 <= t <= z1:
            ridge = max(0.0, math.cos(2 * math.pi * (t - z0) / 0.1)) ** 2
        radii.append(STRAW_R * (1.0 + 0.17 * ridge))
        svals.append(t)
    return pts, radii, svals, total


def build_straws(b):
    for s, n in ((1, "L"), (-1, "R")):
        pts, radii, svals, total = straw_path(s)
        uvf = lambda uu, ss: b.atlas.region("straw", uu, ss / STRAW_UV_LEN)
        bm, _ = bm_tube_r(pts, radii, STRAW_SIDES, uv=uvf)
        ob = b.part("straw" + n, "Head", bm, ("keep",), Matrix.Identity(4))
        # the top (in the mouth) on Head, the bottom (in the cup) on Root, bending through the middle
        ob.vertex_groups.clear()
        gh, gr = ob.vertex_groups.new(name="Head"), ob.vertex_groups.new(name="Root")
        nring = len(pts)
        for i in range(nring):
            wr = smoothstep(0.35 * total, 0.72 * total, svals[i])
            idx = list(range(i * STRAW_SIDES, (i + 1) * STRAW_SIDES))
            if wr < 0.999:
                gh.add(idx, 1.0 - wr, "REPLACE")
            if wr > 0.001:
                gr.add(idx, wr, "REPLACE")
        ob["bone"] = "multi"


# ================================================================== props
def crumple(H, seed, crush, lobes=4):
    rr = random.Random(seed)
    p1, p2 = rr.uniform(0, 2 * math.pi), rr.uniform(0, 2 * math.pi)

    def warp(r, z, a):
        zn = min(1.0, max(0.0, z / H))
        w = math.sin(math.pi * zn) ** 1.2
        g = 0.5 + 0.35 * math.cos(lobes * a + 5.0 * zn + p1) + 0.15 * math.cos(5 * a - 7.0 * zn + p2)
        return r * (1.0 - crush * w * g)
    return warp


def build_cup(b, s, full):
    key = "cupL" if s > 0 else "cupR"
    lid = ("LID_BLUE" if s > 0 else "LID_CHERRY") if full else "LID_EMPTY"
    base = Vector((CUP_X * s, CUP_Y, 0.0))
    rings = 3 if full else 7
    prof = [(CUP_R0 + (CUP_R1 - CUP_R0) * k / (rings - 1), CUP_H * k / (rings - 1)) for k in range(rings)]
    white = b.atlas.swatch("CUP_WHITE")
    uvw = lambda uu, ii, z: white if uu is None else b.atlas.region(key, uu, z / CUP_H)
    warp = None if full else crumple(CUP_H, 7 + s, 0.66)
    tag = ("full" if full else "empty") + ("L" if s > 0 else "R")
    # the crumpled cups are flat-shaded so their dents read
    b.part("cup_" + tag, "Root", bm_lathe_uv(prof, CUP_SEG, uvw, warp=warp), ("keep",), Matrix.Translation(base),
           smooth=full)
    b.part("rim_" + tag, "Root", bm_torus(0.75, 0.045, CUP_SEG, 3), ("solid", "RIM"),
           Matrix.Translation(base + Vector((0, 0, CUP_H))))
    dome = [(r, z) for r, z in DOME]
    uvd = lambda uu, ii, z: b.atlas.grad(lid, z / DOME[-1][1])
    b.part("lid_" + tag, "Root", bm_lathe_uv(dome, CUP_SEG, uvd, bottom=False), ("keep",),
           Matrix.Translation(base + Vector((0, 0, CUP_H + 0.02))))


def cap_edge(x, y):
    th = math.atan2(x, -(y + 0.45))          # 0 at the front of the head, +-pi at the back
    front = 5.93 - 0.07 * math.exp(-((abs(x) - 0.62) / 0.22) ** 2)   # a dip under each eye
    t = abs(th)
    if t <= math.pi / 2:
        e = front + (5.62 - front) * smoothstep(0.35, 1.0, t / (math.pi / 2))
    else:
        e = 5.62 + (5.5 - 5.62) * smoothstep(0.0, 1.0, (t - math.pi / 2) / (math.pi / 2))
    return e + 0.07 * math.sin(7 * th) + 0.04 * math.sin(13 * th + 1.0)   # an uneven, drippy frost line


def build_freeze(b, body_me, rng):
    # ---- the ice cap: the head's own faces above the frost line, pushed out
    bm = bmesh.new()
    bm.from_mesh(body_me)
    bm.normal_update()
    nb = bmesh.new()
    vmap = {}
    for f in bm.faces:
        if f.calc_center_median().z < 5.3 or not all(v.co.z > cap_edge(v.co.x, v.co.y) for v in f.verts):
            continue
        vs = []
        for v in f.verts:
            if v.index not in vmap:
                vmap[v.index] = nb.verts.new(v.co + v.normal * CAP_OFF)
            vs.append(vmap[v.index])
        nb.faces.new(vs)
    bm.free()
    b.part("icecap", "Head", nb, ("grad", "ICE", 5.45, 7.1), Matrix.Identity(4))
    # ---- squeezed-shut eyes "> <" and strained brows, on the cap
    push = CAP_OFF + 0.035
    for s in (1, -1):
        ex, ez = EYES[0][0] * s, EYES[0][1]
        tip = (ex - 0.13 * s, ez)
        for arm in ((ex + 0.13 * s, ez + 0.15), (ex + 0.13 * s, ez - 0.15)):
            p0, _ = surf(arm[0], arm[1], push)
            p1, _ = surf(tip[0], tip[1], push)
            bm2, _ = bm_tube_r([p0, p1], [0.045, 0.045], 5)
            b.part("squeeze%d_%d" % (s + 1, int(arm[1] > ez)), "Head", bm2, ("solid", "CHEVRON"), Matrix.Identity(4))
        p0, _ = surf(0.3 * s, 6.43, push)
        p1, _ = surf(0.76 * s, 6.58, push)
        bm2, _ = bm_tube_r([p0, p0.lerp(p1, 0.5) + Vector((0, -0.02, 0.03)), p1], [0.05, 0.055, 0.04], 5)
        b.part("strain%d" % (s + 1), "Head", bm2, ("solid", "STRAIN"), Matrix.Identity(4))
    # ---- ice crystals out of the crown
    hc = Vector((0.0, -0.45, 5.85))
    for k in range(8):
        a = 2 * math.pi * k / 8 + rng.uniform(-0.3, 0.3)
        up = rng.uniform(0.62, 0.95)
        d = Vector((math.cos(a) * math.sqrt(1 - up * up), math.sin(a) * math.sqrt(1 - up * up), up))
        hit = BVH.ray_cast(hc, d, 5.0)
        if hit[0] is None:
            continue
        nrm = hit[1].normalized()
        if nrm.dot(d) < 0:
            nrm = -nrm
        axis = (nrm + Vector((rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), 0.25))).normalized()
        ln = rng.uniform(0.5, 0.78) * (1.0 if k % 2 == 0 else 0.75)
        rad = rng.uniform(0.085, 0.115) * (1.0 if k % 2 == 0 else 0.8)
        cbm = bmesh.new()
        ring0 = [cbm.verts.new((rad * math.cos(j * math.pi / 3), rad * math.sin(j * math.pi / 3), -0.06)) for j in range(6)]
        ring1 = [cbm.verts.new((rad * math.cos(j * math.pi / 3), rad * math.sin(j * math.pi / 3), ln * 0.68)) for j in range(6)]
        tipv = cbm.verts.new((0.0, 0.0, ln))
        for j in range(6):
            j2 = (j + 1) % 6
            cbm.faces.new((ring0[j], ring0[j2], ring1[j2], ring1[j]))
            cbm.faces.new((ring1[j], ring1[j2], tipv))
        bmesh.ops.recalc_face_normals(cbm, faces=cbm.faces[:])
        W = frame(axis, axis.orthogonal(), hit[0] + nrm * (CAP_OFF - 0.02))
        b.part("crystal%d" % k, "Head", cbm, ("grad", "CRYSTAL", -0.06, ln), W)
    # ---- icicles on the moustache
    for k, (x, ln) in enumerate(((-0.8, 0.42), (-0.32, 0.5), (0.32, 0.46), (0.8, 0.4))):
        p, nrm = surf(x, 4.9, -0.02)
        ibm = bmesh.new()
        ring = [ibm.verts.new((0.075 * math.cos(j * math.pi / 3), 0.075 * math.sin(j * math.pi / 3), 0.0)) for j in range(6)]
        tipv = ibm.verts.new((0.0, -0.04, -ln))
        for j in range(6):
            ibm.faces.new((ring[(j + 1) % 6], ring[j], tipv))
        bmesh.ops.recalc_face_normals(ibm, faces=ibm.faces[:])
        b.part("icicle%d" % k, "Head", ibm, ("grad", "ICE", -ln, 0.0), Matrix.Translation(p))
    # ---- chattering teeth: a strip that follows the face between the pads and the chin
    tbm = bmesh.new()
    uvl = tbm.loops.layers.uv.new("UVMap")
    xs = [-0.46 + 0.92 * i / 6 for i in range(7)]
    zs = (4.56, 4.84)
    grid = [[tbm.verts.new(surf(x, z, 0.035)[0]) for x in xs] for z in zs]
    for i in range(6):
        f = tbm.faces.new((grid[0][i], grid[0][i + 1], grid[1][i + 1], grid[1][i]))
        for lp, (ii, jj) in zip(f.loops, ((i, 0), (i + 1, 0), (i + 1, 1), (i, 1))):
            lp[uvl].uv = b.atlas.region("teeth", ii / 6.0, float(jj))
    bmesh.ops.recalc_face_normals(tbm, faces=tbm.faces[:])
    for f in tbm.faces:                       # face forward (-Y)
        if f.normal.y > 0:
            f.normal_flip()
    b.part("teeth", "Head", tbm, ("keep",), Matrix.Identity(4))


# ================================================================== rig, assembly
def make_rig(scene, coll, name=NAME + "_Rig"):
    arm = bpy.data.armatures.new(name)
    rig = bpy.data.objects.new(name, arm)
    coll.objects.link(rig)
    vl = bpy.context.view_layer
    for o in vl.objects:
        o.select_set(False)
    vl.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    ebs = {}
    for bname, parent, head in BONES:
        eb = arm.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(head) + Vector((0, 0, BONE_LEN))
        eb.roll = math.pi      # bone frame = identity in Roblox space after the Z-forward / Y-up export
        eb.use_connect = False
        if parent:
            eb.parent = ebs[parent]
        ebs[bname] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    arm.display_type = "STICK"
    rig.show_in_front = True
    return rig


def new_scene(name, version):
    sc = bpy.context.scene
    for o in list(sc.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    sc.name = name
    sc.unit_settings.system = "NONE"
    coll = bpy.data.collections.new(NAME + "_" + version)
    sc.collection.children.link(coll)
    return sc, coll


def join(parts, name, mat):
    ob = LP.join_parts(parts, name=name)
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    return ob


def build_all(sc, coll, atlas, atlas_png, job, log):
    rng = random.Random(job.get("seed", 64))
    b = Builder(sc, coll, atlas, prefix="TW_")
    body = build_body(b, coll, job.get("body_tris", 1800), log)
    body_me = body.data.copy()            # the cap is cut from the head before the parts are joined in
    init_bvh(body.data)
    build_flippers(b, log)
    build_bristles(b)
    build_straws(b)
    mat = LP.make_material(atlas_png, name=NAME + "_Atlas")
    props = {}
    for pname, fn in (("CupsFull", lambda pb: [build_cup(pb, s, True) for s in (1, -1)]),
                      ("CupsEmpty", lambda pb: [build_cup(pb, s, False) for s in (1, -1)]),
                      ("Freeze", lambda pb: build_freeze(pb, body_me, rng))):
        pb = Builder(sc, coll, atlas, prefix="TP_")
        fn(pb)
        ob = join(pb.parts, pname, mat)
        ob.vertex_groups.clear()
        props[pname] = ob
    bpy.data.meshes.remove(body_me)
    if MISSES:
        log.write("surface lookups off the silhouette (used the nearest point): %s\n" % MISSES)
    whole = join(b.parts, NAME, mat)
    rig = make_rig(sc, coll)
    LP.skin(whole, rig)
    return whole, rig, mat, props


# ================================================================== checks and numbers
def rbx(v):
    return [round(-v[0], 3) + 0.0, round(v[2], 3) + 0.0, round(v[1], 3) + 0.0]


TO_RBX = Matrix(((-1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, 1.0, 0.0)))   # Blender -> Roblox axes (a proper rotation)


def rbx_turn(R):
    """A Blender rotation in Roblox terms: in model axes, and in the bone's own axes if the bone comes in turned
    180 degrees about Y (as the Pellicano's bones did in the 2026-12-24 Studio import test), as Luau."""
    axis, ang = (TO_RBX @ R @ TO_RBX.transposed()).to_quaternion().to_axis_angle()
    if ang > math.pi:
        axis, ang = -axis, 2 * math.pi - ang
    model = [round(c, 3) + 0.0 for c in axis]
    bone = [round(-axis.x, 3) + 0.0, round(axis.y, 3) + 0.0, round(-axis.z, 3) + 0.0]
    deg = round(math.degrees(ang), 1)
    return {"model_axis": model, "deg": deg, "bone_axis": bone,
            "luau": "CFrame.fromAxisAngle(Vector3.new(%g, %g, %g), math.rad(%g))" % (bone[0], bone[1], bone[2], deg)}


def freeze_pose():
    out = {n: rbx_turn(arm_plan(s)[3]) for s, n in ((1, "LeftArm"), (-1, "RightArm"))}
    for n in ("LeftArm", "RightArm"):
        a = out[n]
        # The short way (what a tween or the animation editor takes) sweeps the paddle through its face (checked
        # by sweeping it against the body: 0.3 inside at 70%). The long way, out to the side, stays 0.3+ clear.
        # A key halfway along the long way makes every step go round the outside.
        mid = round(-(360.0 - a["deg"]) / 2.0, 1)
        a["mid_key_deg"] = mid
        a["mid_key_luau"] = "CFrame.fromAxisAngle(Vector3.new(%g, %g, %g), math.rad(%g))" % (
            a["bone_axis"][0], a["bone_axis"][1], a["bone_axis"][2], mid)
    out["Head"] = rbx_turn(HEAD_JOLT)
    out["note"] = ("Bone.Transform of the BRAIN FREEZE key pose. luau is in the bone's own axes, turned 180 degrees "
                   "about Y from the model's; model_axis is the same turn in model axes. Animate each arm through "
                   "mid_key_luau (arms out to the side) or the paddles pass through the face")
    return out


def tris_of(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def bounds(obs):
    co = [ob.matrix_world @ v.co for ob in obs for v in ob.data.vertices]
    lo = Vector((min(c.x for c in co), min(c.y for c in co), min(c.z for c in co)))
    hi = Vector((max(c.x for c in co), max(c.y for c in co), max(c.z for c in co)))
    return lo, hi


def specs(body, rig, props):
    me = body.data
    vg = {g.index: g.name for g in body.vertex_groups}
    infl, counts = 0, {}
    for v in me.vertices:
        gs = [g for g in v.groups if g.weight > 1e-4]
        infl = max(infl, len(gs))
        for g in gs:
            counts[vg[g.group]] = counts.get(vg[g.group], 0) + 1
    lo, hi = bounds([body])
    alo, ahi = bounds([body, props["CupsFull"]])
    mouth_y = front_y(0.0, 4.72)
    att = {"BeakTip": {"blender": [0.0, round(mouth_y - 0.05, 3), 4.72], "parent": "Mouth",
                       "note": "front of the mouth, between the straws"},
           "AboveHead": {"blender": [0.0, -0.45, round(hi.z + 0.9, 3)], "parent": "Head"},
           "ChestFx": {"blender": [0.0, round(front_y(0.0, 3.0) - 0.35, 3), 3.0], "parent": "Spine"},
           "SlushL": {"blender": [CUP_X, CUP_Y, round(CUP_H + 0.6, 3)], "parent": "Root",
                      "note": "top of its left cup (blue raspberry), for the slurp and the crumple puff"},
           "SlushR": {"blender": [-CUP_X, CUP_Y, round(CUP_H + 0.6, 3)], "parent": "Root",
                      "note": "top of its right cup (cherry)"}}
    for a in att.values():
        a["roblox"] = r = rbx(a["blender"])
        p = rbx(PIV[a["parent"]])
        # Position under its bone if the bones come in turned 180 degrees about Y (the Pellicano's import test)
        a["position_under_bone"] = [round(p[0] - r[0], 3) + 0.0, round(r[1] - p[1], 3) + 0.0, round(p[2] - r[2], 3) + 0.0]
    t_body = tris_of(body)
    t = {k: tris_of(o) for k, o in props.items()}
    return {
        "tris": {"body": t_body, **t, "at_rest": t_body + t["CupsFull"],
                 "served": t_body + t["CupsEmpty"] + t["Freeze"], "all_meshes": t_body + sum(t.values())},
        "verts": len(me.vertices),
        "height": round(hi.z - lo.z, 3), "floor": round(lo.z, 3),
        "width_body": round(hi.x - lo.x, 3), "depth_body": round(hi.y - lo.y, 3),
        "width_with_cups": round(ahi.x - alo.x, 3), "depth_with_cups": round(ahi.y - alo.y, 3),
        "front_y_with_cups": round(alo.y, 3),
        "max_influences": infl, "weighted_vertices": counts,
        "bones": [{"name": bn.name, "parent": bn.parent.name if bn.parent else None,
                   "blender": [round(c, 3) for c in bn.head_local], "roblox": rbx(bn.head_local)} for bn in rig.data.bones],
        "attachments": att,
        "freeze_follows": {"bone": "Head", "pivot_roblox": rbx(PIV["Head"]),
                           "how": "RigidConstraint: Attachment0 = the Head Bone, Attachment1 = an Attachment in Freeze "
                                  "set to the Head bone's WorldCFrame at rest (or set Freeze.CFrame from "
                                  "Head.TransformedWorldCFrame each frame)"},
        "freeze_pose": freeze_pose(),
        "materials": len(me.materials), "uv_layers": [u.name for u in me.uv_layers],
    }


# ================================================================== renders (CPU, low priority)
THREADS = 3
ENGINE = "cycles"
VIEW_TRANSFORM = ("Standard", "None", -0.35)
VIEWS = {"card": ((0.4, -1.0, 0.25), 28.0), "34": ((0.95, -0.8, 0.3), 28.0), "front": ((0.0, -1.0, 0.12), 28.0),
         "side": ((1.0, 0.0, 0.1), 30.0), "back34": ((-0.8, 0.9, 0.35), 28.0),
         "face": ((0.3, -1.0, 0.15), 13.0, (0.0, -1.2, 5.45))}     # a close-up of the face
TARGET = Vector((0.0, -0.9, 3.3))


def setup_render(sc, res, samples):
    if ENGINE == "workbench":
        sc.render.engine = "BLENDER_WORKBENCH"
        sc.render.resolution_x = res
        sc.render.resolution_y = res
        sc.render.film_transparent = True
        sc.render.image_settings.file_format = "PNG"
        sc.render.image_settings.color_mode = "RGBA"
        sh = sc.display.shading
        sh.light = "STUDIO"
        sh.color_type = "TEXTURE"
        sh.show_specular_highlight = True
    else:
        LP.setup_render(sc, res, samples)
        sc.cycles.device = "CPU"
        sc.render.threads_mode = "FIXED"
        sc.render.threads = THREADS
        try:
            sc.cycles.denoiser = "OPENIMAGEDENOISE"
        except Exception:
            pass
    sc.view_settings.view_transform = VIEW_TRANSFORM[0]
    sc.view_settings.look = VIEW_TRANSFORM[1]
    sc.view_settings.exposure = VIEW_TRANSFORM[2]
    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = 85
    cam = bpy.data.objects.new("PreviewCam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def render_views(sc, cam, out, tag, names):
    files = []
    for vname in names:
        d, dist = VIEWS[vname][0], VIEWS[vname][1]
        tgt = Vector(VIEWS[vname][2]) if len(VIEWS[vname]) > 2 else TARGET
        d = Vector(d).normalized()
        cam.location = tgt + d * dist
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        fp = os.path.join(out, "%s_%s_%s.png" % (NAME, tag, vname))
        sc.render.filepath = fp
        bpy.ops.render.render(write_still=True)
        files.append(fp)
    return files


def low_priority():
    try:
        import ctypes
        k32 = ctypes.windll.kernel32
        k32.GetCurrentProcess.restype = ctypes.c_void_p
        k32.SetPriorityClass.argtypes = (ctypes.c_void_p, ctypes.c_uint32)
        return bool(k32.SetPriorityClass(k32.GetCurrentProcess(), 0x00004000))   # BELOW_NORMAL
    except Exception:
        return False


def turn_bone(rig, name, R):
    """Turn a bone about its own head (armature space)."""
    bpy.context.view_layer.update()
    pb = rig.pose.bones[name]
    h = pb.head.copy()
    pb.matrix = Matrix.Translation(h) @ R.to_4x4() @ Matrix.Translation(-h) @ pb.matrix
    bpy.context.view_layer.update()


HEAD_JOLT = Matrix.Rotation(-6 * D2R, 3, "X")   # BRAIN FREEZE: the head jolts back 6 degrees


def pose_glu(rig, props):
    """The served moment, BRAIN FREEZE: paddles on the temples, head jolted back, the cups swapped for the crumpled
    ones and the ice cap on, following the head."""
    for s, n in ((1, "LeftArm"), (-1, "RightArm")):
        turn_bone(rig, n, arm_plan(s)[3])
    turn_bone(rig, "Head", HEAD_JOLT)
    head = rig.pose.bones["Head"]
    props["Freeze"].matrix_world = rig.matrix_world @ head.matrix @ rig.data.bones["Head"].matrix_local.inverted()
    props["CupsFull"].hide_render = True
    props["CupsEmpty"].hide_render = False
    props["Freeze"].hide_render = False


def pose_mid(rig):
    """The key halfway to the BRAIN FREEZE the long way round: both arms out to the side (see freeze_pose)."""
    for s, n in ((1, "LeftArm"), (-1, "RightArm")):
        axis, ang = arm_plan(s)[3].to_quaternion().to_axis_angle()
        if ang > math.pi:
            axis, ang = -axis, 2 * math.pi - ang
        turn_bone(rig, n, Matrix.Rotation(-(2 * math.pi - ang) / 2, 3, axis))


def reset(rig, props):
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    props["Freeze"].matrix_world = Matrix.Identity(4)
    props["CupsFull"].hide_render = False
    props["CupsEmpty"].hide_render = True
    props["Freeze"].hide_render = True


def export_props(props, path):
    vl = bpy.context.view_layer
    for o in vl.objects:
        o.select_set(False)
    for o in props.values():
        o.select_set(True)
    vl.objects.active = props["CupsFull"]
    bpy.ops.export_scene.fbx(
        filepath=path, use_selection=True, object_types={"MESH"},
        global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="Z", axis_up="Y", bake_space_transform=False,
        use_mesh_modifiers=True, mesh_smooth_type="FACE", use_tspace=False,
        bake_anim=False, path_mode="COPY", embed_textures=True)


def main():
    global THREADS, ENGINE
    job = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
    out = job["out"]
    os.makedirs(out, exist_ok=True)
    ver = job.get("version", "v01")
    THREADS = int(job.get("threads", 3))
    ENGINE = job.get("engine", "cycles")
    log = open(os.path.join(out, "_log_gameready_%s.txt" % ver), "w", encoding="utf-8", buffering=1)
    log.write("priority below normal: %s\n" % low_priority())
    t0 = time.time()
    try:
        blend = os.path.join(out, "%s_%s.blend" % (NAME, ver))
        if os.path.exists(blend):
            raise RuntimeError("refusing to overwrite " + blend)
        sc, coll = new_scene("%s_%s" % (NAME, ver), ver)
        atlas_png = paint_atlas(os.path.join(out, "%s_Atlas_%s.png" % (NAME, ver)))
        json.dump(LAYOUT, open(os.path.join(out, "tricheco_atlas_%s.json" % ver), "w"), indent=1)
        log.write("atlas %s (%.1f s)\n" % (atlas_png, time.time() - t0))
        atlas = LP.Atlas(LAYOUT)
        body, rig, mat, props = build_all(sc, coll, atlas, atlas_png, job, log)
        st = specs(body, rig, props)
        json.dump(st, open(os.path.join(out, "specs_%s.json" % ver), "w"), indent=1)
        log.write("specs %s\nbuilt in %.1f s\n" % (json.dumps(st), time.time() - t0))
        if job.get("export", True):
            fbx = os.path.join(out, "Creature_%s_%s.fbx" % (NAME, ver))
            LP.export_fbx(body, rig, fbx)
            pfbx = os.path.join(out, "%s_Props_%s.fbx" % (NAME, ver))
            export_props(props, pfbx)
            log.write("fbx %s %d bytes; props %s %d bytes\n" % (fbx, os.path.getsize(fbx), pfbx, os.path.getsize(pfbx)))
        reset(rig, props)
        bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
        log.write("blend %s\n" % blend)
        if job.get("render", True):
            cam = setup_render(sc, job.get("res", 1000), job.get("samples", 40))
            files = render_views(sc, cam, out, ver, job.get("views", ["card", "34", "front", "side", "back34"]))
            log.write("renders %s (%.1f s)\n" % (files, time.time() - t0))
            for pname in job.get("poses", ["glu"]):
                reset(rig, props)
                if pname == "glu":
                    pose_glu(rig, props)
                elif pname == "mid":
                    pose_mid(rig)
                files = render_views(sc, cam, out, ver + "_" + pname, job.get("pose_views", ["card"]))
                log.write("pose %s %s\n" % (pname, files))
            reset(rig, props)
        log.write("done in %.1f s\n" % (time.time() - t0))
    except Exception:
        import traceback
        log.write(traceback.format_exc())
        raise


if __name__ == "__main__" and bpy.app.background:
    main()
