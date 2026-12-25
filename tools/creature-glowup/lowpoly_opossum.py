"""Game-ready Bu Bu Opossum v01 (Rare, [Release]).

A worried little opossum hugging a striped popcorn box, its tail a curl of ADMIT ONE tickets. BU!: the scary bit
gets it, and it plays dead (wave 2, D-050).

One skinned mesh on the creature bone set at the pivots of its concept skeleton (glowup.py build_opossum, game pose,
which scales the whole figure by 1.12 to clear the 4-stud Rare minimum; so does this script):
  Mouth   the front of the long snout and the pink nose, for nibbling popcorn
  Tail    the ticket curl: six straight tickets with gaps, as on the card, ADMIT ONE on every other one
The body is one plush shape (metaballs frozen into a mesh, mirrored, reduced to the budget) with a ring of scruffy
tufts on its outline and smooth weights; ears, arms, hands, legs, feet, popcorn box, popcorn, tickets and the sweat
drop are parts joined into the same mesh. The 1024 texture is painted by this script (numpy, lowpoly_rare.py) from
rays at the body itself: the grey crown over the white face and the pale belly use the concept's own 3D masks.
A second texture on the same UVs, Opossum_Dead_Atlas, is the BU! face: X eyes, no brows, the tongue out (swap it in
for the play-dead moment). The body's weights come from the plush shape's own field (lowpoly_rare.blob_shares),
then are blurred over the mesh, so the head can turn on a creature with no neck without tearing its jowls.

Headless:  run-blender-own.ps1 -Script lowpoly_opossum.py -Job '{...}'   (job.json next to this file)
job.json: {"version": "v01", "out": <dir>, "export": true, "render": true, "engine": "cycles" | "workbench",
           "res": 800, "samples": 24, "threads": 3, "body_tris": 1500,
           "views": ["card", "34", "front", "side", "back34"], "poses": ["bu", "munch"]}
Renders on the CPU at below-normal priority. Refuses to overwrite a saved .blend.
"""
import bpy, bmesh, math, os, sys, json, time, random
import numpy as np
from mathutils import Vector, Matrix, Euler

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import lowpoly_pellicano as LP
import lowpoly_rare as R
from lowpoly_rare import (M, fill, blend, hexrgb, smooth01, ramp, ell_dist, poly_dist, seg_dist, ang_deg, ell_k_np,
                          fur, smoothstep, ell_member, ell_k, take, norm_top)

D2R = math.pi / 180.0
NAME = "Opossum"
MODEL = "BuBuOpossum"
S = 1.12              # the concept's c.scale_pivot("root", 1.12)

# ------------------------------------------------------------------ skeleton, in concept units (x S at the end)
# concept: skeleton(c, hips=(0,0,1.05), spine=(0,0,1.5), neck=(0,-0.2,2.6), head=(0,-0.3,2.85), mouth=(0,-1.45,2.65),
# arm=(0.62,-0.45,2.3), leg=(0.42,0.05,0.9), tail=(0,0.8,1.0)). Blender: x = its LEFT, -y = front. Roblox = (-x, z, y).
BONES_C = [
    ("Root", None, (0.0, 0.0, 0.0)),
    ("Hips", "Root", (0.0, 0.0, 1.05)),
    ("Spine", "Hips", (0.0, 0.0, 1.5)),
    ("Neck", "Spine", (0.0, -0.2, 2.6)),
    ("Head", "Neck", (0.0, -0.3, 2.85)),
    ("Mouth", "Head", (0.0, -1.45, 2.65)),
    ("LeftArm", "Spine", (0.62, -0.45, 2.3)),
    ("RightArm", "Spine", (-0.62, -0.45, 2.3)),
    ("LeftLeg", "Hips", (0.42, 0.05, 0.9)),
    ("RightLeg", "Hips", (-0.42, 0.05, 0.9)),
    ("Tail", "Hips", (0.0, 0.8, 1.0)),
]
BONES = [(n, p, tuple(round(c * S, 4) for c in h)) for n, p, h in BONES_C]
BONE_LEN = 0.4

# ------------------------------------------------------------------ body plan (the p12 sculpt as metaballs)
HC, HR = (0.0, -0.4, 2.95), (0.78, 0.74, 0.68)
BODY_C, BODY_R = (0.0, 0.05, 1.5), (0.96, 0.86, 1.1)
OB_D = (0.0, -1.0, -0.08)          # the pale belly faces this way from the body centre
CROWN_D = (0.0, 0.45, 0.89)        # the grey crown over the white face, from the head centre
SN_C, SN_R = (0.0, -1.2, 2.8), (0.42, 0.88, 0.37)    # the snout zone (head paint and weights)


def tuft_blobs():
    out = []
    for i in range(12):
        t = 2 * math.pi * (i + 0.3) / 12
        if math.sin(t) > 0.72 or math.sin(t) < -0.78 or math.cos(t) < -0.05:
            continue      # not under the head, not under the seat; the x >= 0 half (mirrored)
        d = Vector((math.cos(t), 0.18, 1.1 * math.sin(t))).normalized()
        rr = 1.0 / math.sqrt((d.x / BODY_R[0]) ** 2 + (d.y / BODY_R[1]) ** 2 + (d.z / BODY_R[2]) ** 2)
        c = Vector(BODY_C) + d * (rr - 0.06)
        out.append(("tuft%dL" % i, tuple(c), (0.16, 0.16, 0.16)))
    return out


BLOBS = [
    ("body", BODY_C, BODY_R),
    ("belly", (0.0, -0.3, 1.38), (0.66, 0.5, 0.74)),
    ("head", HC, HR),
    ("snout", (0.0, -1.12, 2.82), (0.31, 0.6, 0.26), (9.7, 0.0, 0.0)),     # long and tapered, tilted down
    ("snouttip", (0.0, -1.7, 2.71), (0.17, 0.27, 0.16), (9.7, 0.0, 0.0)),
    ("cheekL", (0.433, -0.772, 2.734), (0.22, 0.22, 0.22)),
    ("jowlL", (0.524, -0.523, 2.642), (0.2, 0.2, 0.2)),
] + tuft_blobs()

# ------------------------------------------------------------------ texture
SWATCHES = [
    ("FUR", "#A19AB2"), ("FUR_DARK", "#8E87A0"), ("BELLY", "#E4DEEC"), ("FACE", "#FFF9F2"), ("EAR", "#2B2430"),
    ("EARIN", "#8C6A7E"), ("FURL", "#ECE7F3"), ("PINK", "#FFB0C4"), ("PAD", "#FFC9D6"), ("NOSE", "#FF7FA3"),
    ("LIMB", "#4A4352"), ("TICKET", "#E8213C"), ("TINK", "#FFF4DE"), ("BOXRED", "#E8213C"), ("BOXWHITE", "#FFF8EE"),
    ("POP_CREAM", "#FFF8EA"), ("POP_BUTTER", "#FFEA8C"), ("POP_CARAMEL", "#F7A843"), ("POP_PINK", "#FF94CC"),
    ("POP_BLUE", "#86D4FF"), ("SWEAT", "#9ED8FF"), ("MOUTH", "#3A2A33"), ("WHITE", "#FFFFFF"), ("BLUSH", "#FF8FAE"),
    ("TICKET_DARK", "#B5142B"),
]
C = dict(SWATCHES)
STRIPS = [
    ("FURG", [(0.0, "#8F88A1"), (1.0, "#A8A1B9")]),
    ("LIMBG", [(0.0, "#3E3846"), (1.0, "#544C5E")]),
]
PROJ = {"xmin": -1.25, "xmax": 1.25, "zmin": 0.35, "zmax": 3.75}
FACE = {"xmin": -0.9, "xmax": 0.9, "zmin": 2.2, "zmax": 3.75}
LAYOUT = {
    "size": 1024,
    "names": [n for n, _ in SWATCHES],
    "swatch": {"x": 0, "y": 0, "cell": 32, "cols": 32},
    "strips": {"x": 0, "y": 40, "w": 32, "h": 440, "margin": 6, "list": [{"name": n} for n, _ in STRIPS]},
    "box": {"x": 72, "y": 40, "w": 240, "h": 120},
    "popbed": {"x": 72, "y": 168, "w": 112, "h": 112},
    "ear_front": {"x": 192, "y": 168, "w": 96, "h": 156},
    "ear_back": {"x": 296, "y": 168, "w": 96, "h": 156},
    "face": {"x": 400, "y": 40, "w": 520, "h": 448},
    "body_front": {"x": 8, "y": 496, "w": 336, "h": 457},
    "body_back": {"x": 352, "y": 496, "w": 336, "h": 457},
    "ticket_text": {"x": 700, "y": 496, "w": 200, "h": 144},
    "ticket_plain": {"x": 700, "y": 648, "w": 200, "h": 144},
}
BODY_STOPS = [(0.3, "#8C859E"), (1.0, "#968FA8"), (2.0, "#A19AB2"), (3.0, "#A7A0B8"), (3.8, "#ADA6BE")]
EYES = [(0.3, 3.12), (-0.3, 3.12)]
EYE_Y = {}            # the face surface y at each eye centre (set at build time)
STYLE = {"face": "normal"}    # "dead": the BU! face texture (X eyes, tongue out), same UVs
DEAD_PNG = [None]


def body_field(X, Y, Z, front, hit, px):
    f = fur(X, Z, seed=5, streak=3.5, freq=9.0)
    body = ramp(Z, BODY_STOPS)
    body *= (1.0 + 0.075 * f)[..., None]
    kh = np.minimum(ell_k_np(X, Y, Z, HC, (0.86, 0.82, 0.75)), ell_k_np(X, Y, Z, SN_C, SN_R))
    kh = np.minimum(kh, ell_k_np(np.abs(X), Y, Z, (0.5, -0.62, 2.68), (0.32, 0.3, 0.27)))     # the white cheeks and jowls
    head = smooth01(1.05, 0.95, kh)
    headcol = np.empty(X.shape + (3,), np.float32)
    headcol[...] = hexrgb(C["FACE"])
    crown = smooth01(58.0, 46.0, ang_deg(X, Y, Z, HC, CROWN_D))
    crowncol = ramp(Z, BODY_STOPS) * (1.0 + 0.075 * f)[..., None]
    headcol = headcol * (1.0 - crown[..., None]) + crowncol * crown[..., None]
    if front:
        belly = smooth01(46.0, 35.0, ang_deg(X, Y, Z, BODY_C, OB_D))
        blend(body, belly, C["BELLY"])
    col = body * (1.0 - head[..., None]) + headcol * head[..., None]
    if not front:
        return col
    on_face = head * smooth01(-0.75, -0.95, Y)
    on_tip = head * smooth01(-1.45, -1.65, Y)              # the front of the snout
    if STYLE["face"] == "dead":
        # BU!: it plays dead. X eyes (as on its card), no brows, the mouth open and the tongue lolling out
        for s, (ex, ez) in zip((1, -1), EYES):
            near = smooth01(0.2, 0.1, np.abs(Y - EYE_Y.get(s, -1.05))) * on_face
            for a, b in (((-0.13, 0.13), (0.13, -0.13)), ((-0.13, -0.13), (0.13, 0.13))):
                fill(col, seg_dist(X, Z, (ex + a[0], ez + a[1]), (ex + b[0], ez + b[1])) - 0.045, C["EAR"], near,
                     soft=px * 1.3)
            fill(col, ell_dist(X, Z, 0.47 * s, 2.8, 0.13, 0.085), C["BLUSH"], 0.6 * on_face, soft=0.05)
            for (dx, dz) in ((0.11, 2.75), (0.15, 2.71), (0.12, 2.67)):
                fill(col, np.hypot(X - dx * s, Z - dz) - 0.014, C["MOUTH"], 0.8 * on_tip, soft=px)
        fill(col, ell_dist(X, Z, 0.0, 2.535, 0.1, 0.055), C["MOUTH"], on_tip, soft=px * 1.2)
        tongue = seg_dist(X, Z, (0.025, 2.52), (0.13, 2.41))
        fill(col, tongue - 0.055, "#FF6F93", on_tip, soft=px * 1.2)
        fill(col, seg_dist(X, Z, (0.04, 2.5), (0.115, 2.43)) - 0.008, "#D8466C", 0.7 * on_tip, soft=px)
        return col
    for s, (ex, ez) in zip((1, -1), EYES):
        near = smooth01(0.2, 0.1, np.abs(Y - EYE_Y.get(s, -1.05))) * on_face    # not on the snout in front
        de = ell_dist(X, Z, ex, ez, 0.235, 0.25)
        fill(col, de, C["WHITE"], near, soft=px * 1.3)
        icx, icz = ex - 0.06, ez + 0.01          # both glance to its right, nervously
        di = np.hypot(X - icx, Z - icz)
        fill(col, di - 0.185, "#7A4A2A", near * (de < 0.004), soft=px * 1.2)
        fill(col, di - 0.185 * (1.0 - 0.0), "#4A2A18", near * smooth01(0.0, 0.04, di - 0.145) * (de < 0.004), soft=px)
        fill(col, di - 0.105, "#1A0F0A", near * (de < 0.004), soft=px * 1.2)
        fill(col, np.hypot(X - (icx - 0.06), Z - (icz + 0.075)) - 0.058, C["WHITE"], near, soft=px * 1.2)
        fill(col, np.hypot(X - (icx + 0.065), Z - (icz - 0.07)) - 0.026, C["WHITE"], 0.85 * near, soft=px * 1.2)
        fill(col, np.abs(de) - 0.013, C["MOUTH"], 0.55 * near, soft=px * 1.2)
        # worried brows: the inner ends up
        th = -22 * D2R * s
        bc = (0.3 * s, 3.43)
        a = (bc[0] - 0.15 * math.cos(th), bc[1] - 0.15 * math.sin(th))
        b = (bc[0] + 0.15 * math.cos(th), bc[1] + 0.15 * math.sin(th))
        fill(col, seg_dist(X, Z, a, b) - 0.032, C["EAR"], on_face, soft=px * 1.3)
        fill(col, ell_dist(X, Z, 0.47 * s, 2.8, 0.13, 0.085), C["BLUSH"], 0.6 * on_face, soft=0.05)
        for (dx, dz) in ((0.11, 2.75), (0.15, 2.71), (0.12, 2.67)):         # whisker dots on the snout
            fill(col, np.hypot(X - dx * s, Z - dz) - 0.014, C["MOUTH"], 0.8 * head * smooth01(-1.5, -1.7, Y), soft=px)
    mouth = [(x, 2.53 + 0.03 * (1.0 - (x / 0.09) ** 2)) for x in np.linspace(-0.09, 0.09, 9)]   # a little worried frown
    fill(col, poly_dist(X, Z, mouth) - 0.014, C["MOUTH"], head * smooth01(-1.5, -1.7, Y), soft=px)
    return col


def box_field(U, V, w, h):
    col = np.empty(U.shape + (3,), np.float32)
    col[...] = hexrgb(C["BOXWHITE"])
    ph = np.mod(U * 6.0, 1.0)                       # six red stripes round the box, one per lathe column pair
    m = (ph >= 0.5).astype(np.float32)
    edge = np.minimum(np.abs(ph - 0.5), np.minimum(ph, 1.0 - ph))
    blend(col, m * 1.0, C["BOXRED"])
    fill(col, edge * 6.0 * 0.62 * 2 * math.pi * 0.35 - 0.004, "#000000", 0.12, soft=0.006)
    fill(col, (V - 0.93) * -1.0, C["BOXWHITE"], 1.0, soft=0.01)     # a white rim band at the top
    fill(col, np.abs(V - 0.925) - 0.006, "#C9C2B8", 0.6, soft=0.006)
    return col


def popbed_field(U, V, w, h):
    X, Y = (U - 0.5) * 0.8, (V - 0.5) * 0.8
    col = np.empty(U.shape + (3,), np.float32)
    col[...] = hexrgb(C["POP_CREAM"])
    n = R.vnoise(X, Y, 14.0, 3)
    blend(col, smooth01(0.55, 0.75, n), C["POP_BUTTER"])
    n2 = R.vnoise(X + 3.1, Y, 9.0, 8)
    blend(col, smooth01(0.72, 0.82, n2) * 0.8, C["POP_CARAMEL"])
    col *= (0.9 + 0.12 * R.vnoise(X, Y, 30.0, 4))[..., None]
    return col


def ear_field(back):
    def fn(U, V, w, h):
        X, Z = (U - 0.5) * 0.518, (V - 0.5) * 0.85
        col = np.empty(U.shape + (3,), np.float32)
        col[...] = hexrgb(C["EAR"])
        if not back:
            fill(col, ell_dist(X, Z, 0.0, -0.03, 0.17, 0.28), C["EARIN"], 1.0, soft=0.03)
        fill(col, ell_dist(X, Z, 0.0, 0.36, 0.17, 0.13), C["FURL"], 1.0, soft=0.05)
        return col
    return fn


def ticket_field(text):
    def fn(U, V, w, h):
        X, Y = (U - 0.5) * TICKET_L, (V - 0.5) * TICKET_W
        px = TICKET_L / w
        col = np.empty(U.shape + (3,), np.float32)
        col[...] = hexrgb(C["TICKET"])
        inner = np.maximum(np.abs(X) - (TICKET_L / 2 - 0.035), np.abs(Y) - (TICKET_W / 2 - 0.035))
        fill(col, np.abs(inner) - 0.006, C["TINK"], 0.75, soft=px)        # a thin cream border
        if text:
            m = R.text_mask(X, Y, ["ADMIT", "ONE"], 0.0, 0.0, 0.0145, px)
            blend(col, m, C["TINK"])
        else:
            fill(col, np.hypot(X, Y) - 0.06, C["TINK"], 0.85, soft=px)    # a star-ish dot: a punched hole
            fill(col, np.hypot(X, Y) - 0.035, C["TICKET_DARK"], 1.0, soft=px)
        return col
    return fn


def paint(path, surface):
    regions = {
        "body_front": R.body_region(surface, PROJ, True, body_field),
        "body_back": R.body_region(surface, PROJ, False, body_field, mirror=True),
        "face": R.body_region(surface, FACE, True, body_field),
        "box": box_field,
        "popbed": popbed_field,
        "ear_front": ear_field(False),
        "ear_back": ear_field(True),
        "ticket_text": ticket_field(True),
        "ticket_plain": ticket_field(False),
    }
    return R.paint_atlas(path, LAYOUT, SWATCHES, STRIPS, regions, NAME + "AtlasPaint")


# ------------------------------------------------------------------ weights (concept units)
HEAD_SHARE = R.blob_shares(BLOBS, {"head": "head", "snout": "head", "snouttip": "head", "cheekL": "head",
                                   "jowlL": "head"})


def body_weights(c):
    p = Vector(c)
    a1 = smoothstep(1.15, 1.75, p.z)                     # Hips -> Spine
    a2 = smoothstep(2.2, 2.5, p.z)                       # Spine -> Neck
    w = {"Hips": 1.0 - a1, "Spine": a1 * (1.0 - a2), "Neck": a1 * a2}
    # the head's share of the plush shape itself (head, snout, cheeks, jowls vs body, belly, tufts): it has no neck
    # to speak of, and a hand-over that follows where the shapes merge doesn't tear the jowls when the head turns
    w = take(w, "Head", smoothstep(0.3, 0.8, HEAD_SHARE(p).get("head", 0.0)))
    w = take(w, "Mouth", smoothstep(-1.35, -1.72, p.y) * smoothstep(1.15, 0.95, ell_k(p, SN_C, SN_R)))   # the snout tip nibbles
    return norm_top(w, 3)


def arm_weights(s):
    def fn(c):
        a = smoothstep(0.5, 0.7, abs(c[0])) * smoothstep(-0.25, -0.5, c[1]) + smoothstep(-0.55, -0.75, c[1])
        a = min(1.0, a)
        return norm_top({"Spine": 1.0 - a, ("LeftArm" if s > 0 else "RightArm"): a}, 3)
    return fn


# ------------------------------------------------------------------ the parts
TICKET_L, TICKET_W, TICKET_T, TICKET_GAP = 0.5, 0.36, 0.035, 0.05
TAIL_PATH = [(0, 0.62, 1.05), (0, 0.75, 1.0), (0, 1.35, 0.72), (0, 1.95, 0.95), (0, 2.2, 1.6), (0, 1.95, 2.15),
             (0, 1.5, 2.15), (0, 1.38, 1.75)]
POPCORN = [((0.0, -1.28, 2.32), "POP_BUTTER"), ((0.18, -1.2, 2.3), "POP_BLUE"), ((-0.17, -1.35, 2.31), "POP_CREAM"),
           ((0.05, -1.45, 2.36), "POP_PINK"), ((-0.04, -1.12, 2.4), "POP_BUTTER")]


def ticket_boxes(k):
    """Straight tickets along the curl with gaps, as the concept's strip(): each a box from one point of the path to
    the next, its broad faces facing +-x, ADMIT ONE on every other one (readable from both sides)."""
    pts = R.catmull(TAIL_PATH, 8)
    cum = [0.0]
    for i in range(1, len(pts)):
        cum.append(cum[-1] + (pts[i] - pts[i - 1]).length)

    def at(sv):
        for i in range(1, len(pts)):
            if cum[i] >= sv:
                t = (sv - cum[i - 1]) / max(1e-9, cum[i] - cum[i - 1])
                return pts[i - 1].lerp(pts[i], t)
        return pts[-1]
    total, sv, i, n = cum[-1], 0.08, 0, 0
    while sv + TICKET_L <= total + 1e-6:
        a, b = at(sv), at(sv + TICKET_L)
        d = (b - a).normalized()
        side = Vector((1.0, 0.0, 0.0))
        across = side.cross(d).normalized()
        Wt = Matrix((d, across, side)).transposed().to_4x4()      # local x along, y across, z = +x side
        Wt.translation = (a + b) / 2.0
        key = "ticket_text" if n % 2 == 0 else "ticket_plain"
        # every other ticket a little thicker: where two tickets overlap at the tight end of the curl their faces
        # are never in one plane (no flicker in the game, no black patch in a render)
        bm = R.bm_box((TICKET_L, TICKET_W, TICKET_T + (0.014 if n % 2 else 0.0)))
        k.add("ticket%d" % n, bm, ("plate", key, key, TICKET_L / 2.0, TICKET_W / 2.0, "TICKET"), W=Wt, bone="Tail",
              smooth=False)
        sv += TICKET_L + TICKET_GAP
        n += 1
    return n, total


def bm_teardrop(r, seg, rings, tip):
    bm = R.bm_ball(r, seg, rings)
    for v in bm.verts:
        t = max(0.0, v.co.z / r[2])
        v.co.z += tip * t * t
        sh = 1.0 - 0.6 * t ** 1.5
        v.co.x *= sh
        v.co.y *= sh
    return bm


# full = v01. lite = v02, under the roster's limit for a Rare (2,000 triangles): the same shapes and outlines with
# fewer sides, no caps nobody can see, straight whiskers, and a lighter body whose shading comes from the dense plush
# shape (lowpoly_rare.plush_normals).
DETAIL = {
    "full": {"body": 1500, "caps": True, "foot": (8, 5), "toe": (5, 3), "hand": (8, 5), "nose": (8, 6), "sweat": (8, 5),
             "pop": (7, 4), "arm": 7, "whisker": 3},
    "lite": {"body": 1130, "caps": False, "foot": (8, 3), "toe": (5, 2), "hand": (6, 4), "nose": (6, 5), "sweat": (5, 5),
             "pop": (6, 3), "arm": 5, "whisker": 2},
}


def build_parts(k, D):
    for s, n in ((1, "Left"), (-1, "Right")):
        leg, arm = n + "Leg", n + "Arm"
        # dark legs and pink hand-like hind feet with little toes
        k.add("leg" + n, R.bm_tube_r([(0.42 * s, 0.02, 0.95), (0.43 * s, 0.0, 0.52), (0.45 * s, -0.04, 0.2)],
                                     [0.23, 0.19, 0.144], 6, caps=(False, D["caps"])), ("wgrad", "LIMBG", 0.0, 1.0), bone=leg)
        fc = Vector((0.45 * s, -0.2, 0.12))
        k.add("foot" + n, R.bm_ball((0.2, 0.27, 0.11), *D["foot"]), ("solid", "PINK"), W=M(fc), bone=leg)
        for j in range(4):
            tp = fc + Vector(((j - 1.5) * 0.095 * s + 0.02 * s, -0.27 + abs(j - 1.5) * 0.03, -0.03))
            k.add("toe%s%d" % (n, j), R.bm_ball((0.05, 0.075, 0.045), *D["toe"]), ("solid", "PAD"), W=M(tp), bone=leg)
        k.add("thumb" + n, R.bm_ball((0.075, 0.05, 0.045), *D["toe"]), ("solid", "PAD"),
              W=M(fc + Vector((0.2 * s, -0.12, -0.03))), bone=leg)
        # grey arms hugging the popcorn, pink hands on its sides
        arm_pts = R.catmull([(0.38 * s, -0.3, 2.28), (0.58 * s, -0.48, 2.22), (0.74 * s, -0.8, 2.02), (0.42 * s, -1.12, 1.98)], 2)
        if D["arm"] == 5:                                   # the curve matters on the outer half only
            arm_pts = [arm_pts[i] for i in (0, 2, 3, 4, 6)]
        k.add("arm" + n, R.bm_tube_r(arm_pts, [0.14] + [0.13] * (len(arm_pts) - 2) + [0.12], 6, caps=(D["caps"], D["caps"])),
              ("wgrad", "FURG", 1.5, 2.6), weights=arm_weights(s))
        k.add("hand" + n, R.bm_ball((0.15, 0.13, 0.15), *D["hand"]), ("solid", "PINK"), W=M((0.36 * s, -1.2, 1.98)), bone=arm)
        # tall oval ears, dark with a mauve inside and pale tips, set on the sides of the crown
        ell = [(0.259 * math.cos(2 * math.pi * i / 12), 0.425 * math.sin(2 * math.pi * i / 12)) for i in range(12)]
        k.add("ear" + n, R.bm_prism(ell, 0.1), ("plate", "ear_front", "ear_back", 0.259, 0.425, "EAR"),
              W=M((0.62 * s, -0.22, 3.48), (80, 0, 30 * s)), bone="Head")
    # the pink nose on the snout tip
    k.add("nose", R.bm_ball((0.16, 0.12, 0.13), *D["nose"]), ("solid", "NOSE"), W=M((0.0, -1.98, 2.68)), bone="Mouth")
    # a nervous sweat drop flying off its head
    k.add("sweat", bm_teardrop((0.1, 0.07, 0.13), *D["sweat"], 0.12), ("solid", "SWEAT"), W=M((-0.74, -0.78, 3.32), (0, -18, 0)),
          bone="Head")
    # the popcorn box (red and white stripes), the popcorn bed and five popped kernels
    box_uv = lambda u, i: k.atlas.region("box", 0.5 if u is None else u, 0.03 if u is None else (0.02 if i == 0 else 0.98))
    BOX = M((0.0, -1.28, 0.0))
    k.add("box", R.bm_lathe([(0.3, 1.65), (0.4, 2.25)], 12, uv=box_uv, bottom=True), ("keep",), W=BOX, bone="Spine",
          sharp=40.0)
    if D["caps"]:
        bed = R.bm_lathe([(0.39, 2.21), (0.27, 2.3), (0.0001, 2.34)], 12)
    else:
        bed = R.bm_fan(0.39, 2.21, 0.13, 12)
    k.add("popbed", bed, ("cap", "popbed", 0.4, "POP_CREAM"), W=BOX, bone="Spine")
    # thin dark whiskers off the snout (they twitch with the nose when it nibbles)
    for s in (1, -1):
        for j, dz in enumerate((0.05, -0.06)):
            w = [(0.17 * s, -1.72, 2.74 + dz), (0.45 * s, -1.77, 2.77 + dz * 1.5), (0.72 * s, -1.73, 2.82 + dz * 2.5)]
            radii = [0.02, 0.016, 0.01]
            if D["whisker"] == 2:
                w, radii = [w[0], w[2]], [0.02, 0.01]
            k.add("whisk%d%d" % (s + 1, j), R.bm_tube_r(w, radii, 3), ("solid", "MOUTH"), bone="Mouth")
    rng = random.Random(23)
    for i, (p, key) in enumerate(POPCORN):
        k.add("pop%d" % i, R.bm_lumpy((0.13, 0.12, 0.11), *D["pop"], 0.35, seed=rng.randint(0, 9999)), ("solid", key),
              W=M(p, (rng.uniform(0, 60), rng.uniform(0, 60), rng.uniform(0, 360))), bone="Spine")
    return ticket_boxes(k)


# ------------------------------------------------------------------ build
def build_all(sc, coll, job, out, ver, log):
    t0 = time.time()
    me = R.blob_mesh(coll, BLOBS, NAME, res=job.get("mb_res", 0.045))
    detail = job.get("detail", "lite")
    D = DETAIL[detail]
    dense = R.dense_shape(me)
    me, raw = R.decimate(coll, me, job.get("body_tris", D["body"]), NAME, log)
    R.mark_plush(me)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    surface = R.Surface(me)
    for s, (ex, ez) in zip((1, -1), EYES):
        EYE_Y[s] = surface.front_y(ex, ez)
    log.write("body %.1f s; eye surface y %s\n" % (time.time() - t0, EYE_Y))
    atlas_png = paint(os.path.join(out, "%s_Atlas_%s.png" % (NAME, ver)), surface)
    STYLE["face"] = "dead"          # the BU! face: the same texture with X eyes and the tongue out
    DEAD_PNG[0] = paint(os.path.join(out, "%s_Dead_Atlas_%s.png" % (NAME, ver)), surface)
    STYLE["face"] = "normal"
    json.dump(LAYOUT, open(os.path.join(out, "opossum_atlas_%s.json" % ver), "w"), indent=1)
    log.write("atlas %s, BU! face %s (%.1f s)\n" % (atlas_png, DEAD_PNG[0], time.time() - t0))
    atlas = LP.Atlas(LAYOUT)
    nface = R.body_uvs(me, atlas, PROJ, FACE)
    me.update()
    body = bpy.data.objects.new("TO_body", me)
    coll.objects.link(body)
    R.weight_body(body, body_weights)
    R.smooth_weights(body, iterations=job.get("weight_smooth", 4))     # soften the fold under the jowls
    k = R.Kit(coll, atlas, "TO_")
    k.parts.append(body)
    ntick, tail_len = build_parts(k, D)
    log.write("body: %d tris (%d on the face square); %d tickets on a %.2f stud curl\n"
              % (R.tris_of(body), nface, ntick, tail_len))
    belly = min(v.co.z for v in me.vertices) * S
    mat = LP.make_material(atlas_png, name=NAME + "_Atlas")
    whole = R.join(k.parts, NAME, mat)
    whole.data.transform(Matrix.Scale(S, 4))
    whole.data.update()
    if job.get("plush_normals", detail == "lite"):
        log.write("plush normals on the body: (mean, max) change %s deg; stats %s\n"
                  % (R.plush_normals(whole, dense, scale=S), R.normal_stats(whole.data)))
    rig = R.make_rig(coll, BONES, NAME + "_Rig", BONE_LEN)
    LP.skin(whole, rig)
    return whole, rig, surface, belly


def attachments(surface, top):
    def sc(p):
        return [c * S for c in p]
    return {
        "BeakTip": {"blender": sc([0.0, -1.9, 2.53]), "parent": "Mouth",
                    "note": "the mouth under the pink nose (nibbling, crumbs)"},
        "AboveHead": {"blender": [0.0, -0.4 * S, top + 0.6], "parent": "Head"},
        "ChestFx": {"blender": sc([0.0, -1.28, 2.55]), "parent": "Spine",
                    "note": "just above the popcorn box (popcorn puffs); the box covers the chest"},
    }


# ------------------------------------------------------------------ poses from bones alone (the concept's pivots)
def local_turn(rig, bone, parent_world, rx=0.0, ry=0.0, rz=0.0):
    """Turn a bone as the concept turns a pivot: Euler XYZ in its parent's (already turned) frame."""
    E = R.euler(rx, ry, rz)
    R.turn_bone(rig, bone, parent_world @ E @ parent_world.inverted())


def pose_bu(rig, body):
    """BU!: the scary bit got it. Flat on its back, legs and arms stiff in the air (concept hero pose, no scaling)."""
    Rh = R.euler(-85, 0, -90)
    R.turn_bone(rig, "Hips", Rh)
    local_turn(rig, "Neck", Rh, rz=12)       # the concept's 35-degree head turn, shared by the neck and the head
    local_turn(rig, "Head", Rh, rz=23)
    local_turn(rig, "LeftArm", Rh, rx=-80)
    local_turn(rig, "RightArm", Rh, rx=-80)
    local_turn(rig, "LeftLeg", Rh, rx=-75, ry=-10)
    local_turn(rig, "RightLeg", Rh, rx=-75, ry=10)
    local_turn(rig, "Tail", Rh, rz=-86)      # the ticket curl flops onto the floor beside it (else it props the body up)
    R.settle(rig, body)


def pose_munch(rig, body):
    R.turn_bone(rig, "Mouth", R.euler(rx=8))
    R.turn_bone(rig, "Head", R.euler(rx=5))


POSES = {"bu": pose_bu, "munch": pose_munch}
POSE_CHECKS = {}

# ------------------------------------------------------------------ renders (final units)
VIEWS = {"card": ((0.45, -1.0, 0.28), 19.0), "34": ((0.95, -0.8, 0.3), 19.0), "front": ((0.0, -1.0, 0.12), 19.0),
         "side": ((1.0, 0.0, 0.1), 20.0), "back34": ((-0.8, 0.9, 0.35), 19.0),
         "face": ((0.3, -1.0, 0.15), 10.0, (0.0, -1.3, 3.2)),
         "guest": ((0.55, -0.75, 0.62), 20.0),
         "top": ((0.5, -1.0, 0.8), 19.0, (1.1, -0.5, 0.7))}      # BU!: it lies with its head toward +x
TARGET = (0.0, -0.35, 2.15)
POSE_VIEWS = {"bu": ["top"], "munch": ["card"]}


def main():
    job = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
    out = job["out"]
    os.makedirs(out, exist_ok=True)
    ver = job.get("version", "v01")
    log = open(os.path.join(out, "_log_gameready_%s.txt" % ver), "w", encoding="utf-8", buffering=1)
    log.write("priority below normal: %s\n" % R.low_priority())
    t0 = time.time()
    try:
        blend = os.path.join(out, "%s_%s.blend" % (NAME, ver))
        if os.path.exists(blend):
            raise RuntimeError("refusing to overwrite " + blend)
        sc, coll = R.new_scene("%s_%s" % (NAME, ver), NAME + "_" + ver)
        body, rig, surface, belly = build_all(sc, coll, job, out, ver, log)
        lo, hi = R.bounds([body])
        atts = attachments(surface, hi.z)
        extra = {"scale_from_concept": S, "seat_drop": round(BONES[1][2][2] - belly, 3),
                 "bu_face_texture": os.path.basename(DEAD_PNG[0]), "detail": job.get("detail", "lite"),
                 "shading_normals_deg": R.normal_stats(body.data)}
        st = R.specs(body, rig, atts, belly, extra)
        json.dump(st, open(os.path.join(out, "specs_%s.json" % ver), "w"), indent=1)
        log.write("specs %s\nbuilt in %.1f s\n" % (json.dumps(st), time.time() - t0))
        rest = [v.co.copy() for v in body.data.vertices]
        if job.get("export", True):
            fbx = os.path.join(out, "Creature_%s_%s.fbx" % (NAME, ver))
            LP.export_fbx(body, rig, fbx)
            log.write("fbx %s %d bytes\n" % (fbx, os.path.getsize(fbx)))
        R.reset_pose(rig)
        bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
        log.write("blend %s\n" % blend)
        for pname in job.get("poses", ["bu", "munch"]):
            R.reset_pose(rig)
            POSES[pname](rig, body)
            worst, where = R.posed_stretch(body, rest, detail=True)
            POSE_CHECKS[pname] = {"worst_edge_stretch": round(worst, 2), "where": where,
                                  "lowest_point": round(R.posed_lowest(body), 3)}
            log.write("pose %s: %s\n" % (pname, json.dumps(POSE_CHECKS[pname])))
        json.dump(POSE_CHECKS, open(os.path.join(out, "pose_checks_%s.json" % ver), "w"), indent=1)
        R.reset_pose(rig)
        if job.get("render", True):
            cam = R.setup_render(sc, job.get("engine", "cycles"), job.get("res", 800), job.get("samples", 24),
                                 int(job.get("threads", 3)))
            files = R.render_views(sc, cam, out, NAME, ver, job.get("views", ["card", "34", "front", "side", "back34"]),
                                   VIEWS, TARGET)
            log.write("renders %s (%.1f s)\n" % (files, time.time() - t0))
            tex = next(n for n in body.data.materials[0].node_tree.nodes if n.type == "TEX_IMAGE")
            face_img = tex.image
            dead_img = bpy.data.images.load(DEAD_PNG[0], check_existing=True)
            for pname in job.get("poses", ["bu", "munch"]):
                R.reset_pose(rig)
                POSES[pname](rig, body)
                tex.image = dead_img if pname == "bu" else face_img      # BU! swaps in the play-dead face
                files = R.render_views(sc, cam, out, NAME, ver + "_" + pname, POSE_VIEWS[pname], VIEWS, TARGET)
                log.write("pose %s %s\n" % (pname, files))
            tex.image = face_img
            R.reset_pose(rig)
        log.write("done in %.1f s\n" % (time.time() - t0))
    except Exception:
        import traceback
        log.write(traceback.format_exc())
        raise


if __name__ == "__main__" and bpy.app.background:
    main()
