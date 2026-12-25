"""Game-ready Occhio Occhio Tarsio v01 (Rare, [Release]).

A tarsier whose huge eyes are a pair of 3D cinema glasses, red on its left and cyan on its right, cross-eyed.
OCCHIO!: the glasses spring off its face, and its real eyes turn out to be tiny.

One skinned mesh on the creature bone set at the pivots of its concept skeleton (glowup.py build_tarsio, game pose),
plus one bone for the gag, as the Stellina's Shades:
  Glasses  parent Head, at the bridge of the glasses: frame, lenses and temples are 100% on it, so OCCHIO! is one
           bone move, and the tiny shocked eyes painted on the face show when it moves away
  Mouth    the muzzle, for munching (the concept hung its glasses on its mouth pivot; the game model gives the glasses
           their own bone and puts Mouth behind the muzzle)
The body is one plush shape (metaballs frozen into a mesh, mirrored, reduced to the budget) with smooth weights; the
ears, arms, legs, long feet, tail and glasses are parts joined into the same mesh. The 1024 texture is painted by
this script (numpy, lowpoly_rare.py) from rays at the body itself, so paint and UVs always agree.

Headless:  run-blender-own.ps1 -Script lowpoly_tarsio.py -Job '{...}'   (job.json next to this file)
job.json: {"version": "v01", "out": <dir>, "export": true, "render": true, "engine": "cycles" | "workbench",
           "res": 900, "samples": 32, "threads": 3, "body_tris": 1500,
           "views": ["card", "34", "front", "side", "back34"], "poses": ["occhio", "munch"]}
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
from lowpoly_rare import (M, fill, blend, hexrgb, smooth01, ramp, ell_dist, poly_dist, ang_deg, ell_k_np, fur,
                          smoothstep, ell_member, take, norm_top, mir)

D2R = math.pi / 180.0
NAME = "Tarsio"
MODEL = "OcchioOcchioTarsio"

# ------------------------------------------------------------------ skeleton (Blender: x = its LEFT, -y = front, z = up)
# concept: skeleton(c, hips=(0,0,1.35), spine=(0,0,1.8), neck=(0,-0.05,2.45), head=(0,-0.1,2.6), mouth=(0,-1.2,3.62),
# arm=(0.72,-0.1,2.25), leg=(0.42,0.05,1.25), tail=(0,0.6,1.5)). Roblox = (-x, z, y).
BONES = [
    ("Root", None, (0.0, 0.0, 0.0)),
    ("Hips", "Root", (0.0, 0.0, 1.35)),
    ("Spine", "Hips", (0.0, 0.0, 1.8)),
    ("Neck", "Spine", (0.0, -0.05, 2.45)),
    ("Head", "Neck", (0.0, -0.1, 2.6)),
    ("Mouth", "Head", (0.0, -0.7, 3.0)),
    ("LeftArm", "Spine", (0.72, -0.1, 2.25)),
    ("RightArm", "Spine", (-0.72, -0.1, 2.25)),
    ("LeftLeg", "Hips", (0.42, 0.05, 1.25)),
    ("RightLeg", "Hips", (-0.42, 0.05, 1.25)),
    ("Tail", "Hips", (0.0, 0.6, 1.5)),
    ("Glasses", "Head", (0.0, -1.15, 3.72)),     # y is set on the face surface behind the bridge at build time
]
BONE_LEN = 0.4

# ------------------------------------------------------------------ body plan (the p12 sculpt as metaballs)
THC = (0.0, -0.1, 3.55)          # the head
HEAD_R = (1.22, 1.0, 1.05)
BODY_C = (0.0, 0.05, 1.78)
TB_D = (0.0, -1.0, -0.05)        # the belly faces this way from the body centre
TFACE = (0.0, -1.0, 0.05)        # the paler face disc, from the head centre
TMZ = (0.0, -0.85, -0.52)        # the cream muzzle
BLOBS = [
    ("body", BODY_C, (0.7, 0.6, 0.7)),
    ("hipL", (0.25, 0.05, 1.62), (0.46, 0.5, 0.46)),        # the pear's wide bottom
    ("belly", (0.0, -0.18, 1.72), (0.46, 0.42, 0.5)),
    ("neck", (0.0, -0.05, 2.5), (0.36, 0.34, 0.24)),
    ("head", THC, HEAD_R),
    ("muzzle", (0.0, -0.8, 2.98), (0.46, 0.32, 0.35)),
    ("ruffL", (0.91, -0.34, 3.21), (0.28, 0.28, 0.28)),     # a fluffy ruff at the cheeks, in the silhouette
    ("ruff2L", (0.875, -0.05, 3.06), (0.26, 0.26, 0.26)),
    ("ruff3L", (0.76, -0.53, 3.12), (0.24, 0.24, 0.24)),
]

# ------------------------------------------------------------------ the 3D glasses (concept: frame, lenses, temples)
G0 = Vector((0.0, -1.26, 3.72))
FRAME = (2.75, 0.14, 1.12)
LENS_X, LENS_Y, LENS_R, LENS_D = 0.66, -0.08, 0.5, 0.1
EYE_DX, EYE_R = -0.14, 0.27       # the eye sits toward the nose in its lens (lens-local x, times s)
TEMPLE = (0.08, 1.4, 0.12)
TEMPLE_AT = (1.36, 0.72, 0.23)

# ------------------------------------------------------------------ texture
SWATCHES = [
    ("FUR", "#EE9B4C"), ("FUR_DARK", "#D9853A"), ("CREAM", "#FFE4C2"), ("FACE", "#F6B87A"), ("SKIN", "#F6BFA0"),
    ("PINK", "#FF9BB5"), ("CARD", "#FBFAF5"), ("RED", "#FF2E4D"), ("CYAN", "#1FD3F0"), ("RED_DARK", "#C81E38"),
    ("CYAN_DARK", "#119AB4"), ("WHITE", "#FFFFFF"), ("EYE", "#2A1810"), ("MOUTH", "#4A2418"), ("BLUSH", "#FF8FA0"),
]
C = dict(SWATCHES)
STRIPS = [
    ("FURG", [(0.0, "#D27C36"), (0.45, "#E2893F"), (1.0, "#EE9B4C")]),
]
PROJ = {"xmin": -1.5, "xmax": 1.5, "zmin": 0.98, "zmax": 4.72}
FACE = {"xmin": -1.42, "xmax": 1.42, "zmin": 2.48, "zmax": 4.61}
LAYOUT = {
    "size": 1024,
    "names": [n for n, _ in SWATCHES],
    "swatch": {"x": 0, "y": 0, "cell": 32, "cols": 32},
    "strips": {"x": 0, "y": 40, "w": 32, "h": 440, "margin": 6, "list": [{"name": n} for n, _ in STRIPS]},
    "lensL": {"x": 48, "y": 40, "w": 176, "h": 176},
    "lensR": {"x": 48, "y": 232, "w": 176, "h": 176},
    "ear": {"x": 240, "y": 40, "w": 120, "h": 200},
    "face": {"x": 376, "y": 40, "w": 640, "h": 480},
    "body_front": {"x": 8, "y": 528, "w": 392, "h": 488},
    "body_back": {"x": 408, "y": 528, "w": 392, "h": 488},
}
BODY_STOPS = [(0.9, "#D9813A"), (1.6, "#E48D43"), (2.4, "#EA974A"), (3.3, "#EE9C4E"), (4.7, "#F4A85C")]


def body_field(X, Y, Z, front, hit, px):
    col = ramp(Z, BODY_STOPS)
    col *= (1.0 + 0.05 * fur(X, Z, seed=3))[..., None]
    kh = np.minimum(ell_k_np(X, Y, Z, THC, (1.34, 1.12, 1.13)), ell_k_np(X, Y, Z, (0.0, -0.85, 2.95), (0.62, 0.5, 0.48)))
    head = smooth01(1.06, 0.94, kh)
    # a soft shade where the head overhangs the body
    crease = smooth01(0.05, 0.45, head) * smooth01(0.95, 0.5, head) * smooth01(2.9, 2.55, Z)
    col *= (1.0 - 0.09 * crease)[..., None]
    if not front:
        saddle = smooth01(0.55, 0.25, np.abs(X)) * smooth01(1.15, 1.45, Z) * smooth01(2.5, 2.2, Z)
        col *= (1.0 - 0.07 * saddle)[..., None]
        return col
    belly = smooth01(42.0, 33.0, ang_deg(X, Y, Z, BODY_C, TB_D)) * (1.0 - head)
    blend(col, belly * 0.95, C["CREAM"])
    disc = smooth01(54.0, 40.0, ang_deg(X, Y, Z, THC, TFACE)) * head
    blend(col, disc, C["FACE"])
    muz = smooth01(31.0, 23.0, ang_deg(X, Y, Z, THC, TMZ)) * head
    blend(col, muz, C["CREAM"])
    on_face = head * smooth01(-0.45, -0.75, Y)            # the front of the head only
    for s in (1, -1):
        fill(col, ell_dist(X, Z, 0.82 * s, 2.98, 0.22, 0.14), C["BLUSH"], 0.5 * on_face, soft=0.09)
        # its real eyes, under the glasses: tiny and shocked (a white ring round a pinprick)
        fill(col, ell_dist(X, Z, 0.48 * s, 3.72, 0.175, 0.185), C["WHITE"], on_face, soft=px * 1.3)
        fill(col, np.abs(ell_dist(X, Z, 0.48 * s, 3.72, 0.175, 0.185)) - 0.012, C["MOUTH"], 0.6 * on_face, soft=px * 1.2)
        fill(col, np.hypot(X - 0.48 * s, Z - 3.72) - 0.072, C["EYE"], on_face, soft=px * 1.2)
    fill(col, ell_dist(X, Z, 0.0, 3.13, 0.115, 0.08), C["PINK"], on_face, soft=px * 1.4)
    fill(col, ell_dist(X, Z, -0.035, 3.16, 0.04, 0.022), C["WHITE"], 0.55 * on_face, soft=px)
    smile = [(x, 2.88 - 0.075 * (1.0 - (x / 0.17) ** 2)) for x in np.linspace(-0.17, 0.17, 13)]
    fill(col, poly_dist(X, Z, smile) - 0.019, C["MOUTH"], on_face, soft=px * 1.3)
    return col


LENS_CIRCLE = [None]     # lite: the lens is painted as a circle this big inside its 12-sided disc, card white outside


def lens_field(s):
    ring, dark = (C["RED"], C["RED_DARK"]) if s > 0 else (C["CYAN"], C["CYAN_DARK"])

    def fn(U, V, w, h):
        lx = (U - 0.5) * 2.0 * LENS_R
        lz = (V - 0.5) * 2.0 * LENS_R
        px = 2.0 * LENS_R / w
        r = np.hypot(lx, lz)
        col = np.empty(U.shape + (3,), np.float32)
        col[...] = hexrgb(ring)
        blend(col, smooth01(0.5, 0.12, r) * 0.22, "#FFFFFF")
        fill(col, (0.455 if LENS_CIRCLE[0] is None else LENS_CIRCLE[0] - 0.042) - r, dark, 0.7, soft=0.02)
        if LENS_CIRCLE[0] is not None:
            fill(col, LENS_CIRCLE[0] - r, C["CARD"], 1.0, soft=px * 1.2)
        gloss = R.arc_pts(0.0, 0.0, 0.385, 0.385, 105 * D2R, 150 * D2R, 9)
        fill(col, poly_dist(lx, lz, gloss) - 0.028, "#FFFFFF", 0.55, soft=px * 2)
        ex = EYE_DX * s
        de = np.hypot(lx - ex, lz)
        fill(col, de - EYE_R, C["WHITE"], 1.0, soft=px * 1.2)
        fill(col, np.abs(de - EYE_R) - 0.011, "#3A2020", 0.5, soft=px * 1.2)
        pcx = ex - 0.075 * s                 # cross-eyed: both pupils slide toward the nose
        dp = np.hypot(lx - pcx, lz + 0.01)
        fill(col, dp - 0.165, "#3B2314", 1.0, soft=px * 1.2)
        fill(col, dp - 0.1, "#140A06", 1.0, soft=px * 1.2)
        fill(col, np.hypot(lx - (pcx - 0.05), lz - 0.06) - 0.046, C["WHITE"], 1.0, soft=px * 1.2)
        fill(col, np.hypot(lx - (pcx + 0.055), lz + 0.065) - 0.02, C["WHITE"], 0.8, soft=px * 1.2)
        return col
    return fn


def ear_field(U, V, w, h):
    col = np.empty(U.shape + (3,), np.float32)
    col[...] = hexrgb(C["FUR"])
    X, Z = (U - 0.5) * 0.84, (V - 0.5) * 1.44          # ear-local studs
    col *= (1.0 + 0.04 * fur(X * 3.0, Z * 3.0, seed=11))[..., None]
    fill(col, ell_dist(X, Z, 0.0, -0.02, 0.28, 0.52), C["PINK"], 1.0, soft=0.03)
    fill(col, ell_dist(X, Z, 0.0, -0.06, 0.15, 0.33), "#F27C9C", 0.35, soft=0.08)
    return col


def paint(path, surface):
    regions = {
        "body_front": R.body_region(surface, PROJ, True, body_field),
        "body_back": R.body_region(surface, PROJ, False, body_field, mirror=True),
        "face": R.body_region(surface, FACE, True, body_field),
        "lensL": lens_field(1),
        "lensR": lens_field(-1),
        "ear": ear_field,
    }
    return R.paint_atlas(path, LAYOUT, SWATCHES, STRIPS, regions, NAME + "AtlasPaint")


# ------------------------------------------------------------------ weights
PIV = {n: Vector(p) for n, _, p in BONES}


def body_weights(c):
    p = Vector(c)
    a1 = smoothstep(1.5, 2.1, p.z)                       # Hips -> Spine
    a2 = smoothstep(2.3, 2.52, p.z)                      # Spine -> Neck
    near_axis = smoothstep(0.75, 0.45, math.hypot(p.x, p.y + 0.05))
    a3 = near_axis * smoothstep(2.5, 2.8, p.z) + (1.0 - near_axis) * smoothstep(2.35, 2.5, p.z)   # Neck -> Head
    w = {"Hips": 1.0 - a1, "Spine": a1 * (1.0 - a2), "Neck": a2 * (1.0 - a3), "Head": a2 * a3}
    w = take(w, "Mouth", ell_member(p, (0.0, -1.0, 2.84), (0.5, 0.44, 0.27), inner=0.55, outer=1.3))   # the lower muzzle munches
    return norm_top(w, 3)


def arm_weights(s):
    def fn(c):
        a = smoothstep(0.5, 0.78, abs(c[0]))             # a soft shoulder: the inner end stays with the chest
        return norm_top({"Spine": 1.0 - a, ("LeftArm" if s > 0 else "RightArm"): a}, 3)
    return fn


# ------------------------------------------------------------------ the parts
# full = v01. lite = v02, under the roster's limit for a Rare (2,000 triangles): the same shapes and outlines with
# fewer sides (the ears keep every point of their outline), no caps nobody can see, and a lighter body whose shading
# comes from the dense plush shape (lowpoly_rare.plush_normals).
DETAIL = {
    "full": {"body": 1500, "leg": 8, "toe": 4, "toepad": (6, 3), "arm": 6, "armcap": True, "finger": 4,
             "fingerpad": (6, 3), "ear": (12, 7), "tail": (3, 5), "tailcap": True, "tuft": (10, 6), "lens": 14, "lens_circle": None},
    "lite": {"body": 1100, "leg": 6, "toe": 3, "toepad": (6, 2), "arm": 5, "armcap": False, "finger": 3,
             "fingerpad": (4, 3), "ear": (6, 7), "tail": (2, 4), "tailcap": False, "tuft": (8, 5), "lens": 12, "lens_circle": 0.476},
}


def build_parts(k, D):
    for s, n in ((1, "Left"), (-1, "Right")):
        leg, arm = n + "Leg", n + "Arm"
        # a slim leg and the tarsier's long foot, three long toes with round pink pads
        k.add("leg" + n, R.bm_tube_r([(0.42 * s, 0.05, 1.32), (0.425 * s, 0.07, 0.8), (0.43 * s, 0.1, 0.2)],
                                     [0.21, 0.195, 0.155], D["leg"], caps=(False, True)), ("wgrad", "FURG", 0.0, 2.6), bone=leg)
        k.add("foot" + n, R.bm_tube_r([(0.43 * s, 0.14, 0.2), (0.45 * s, -0.2, 0.15), (0.46 * s, -0.55, 0.13)],
                                      [0.165, 0.135, 0.128], 6, caps=(True, True)), ("solid", "SKIN"), bone=leg)
        for j in (-1, 0, 1):
            t0 = Vector((0.46 * s + j * 0.06, -0.5, 0.13))
            t1 = Vector((0.46 * s + j * 0.2, -0.9, 0.11))
            k.add("toe%s%d" % (n, j + 1), R.bm_tube_r([t0, t1], [0.055, 0.045], D["toe"]), ("solid", "SKIN"), bone=leg)
            k.add("toepad%s%d" % (n, j + 1), R.bm_ball((0.1, 0.11, 0.07), *D["toepad"]), ("solid", "PINK"),
                  W=M(t1 + Vector((j * 0.015, -0.04, -0.02))), bone=leg)
        # a long thin arm (out from under the head, then down) and three long knobbly fingers
        k.add("arm" + n, R.bm_tube_r([(0.4 * s, -0.08, 2.3), (0.72 * s, -0.12, 2.2), (0.88 * s, -0.16, 1.85),
                                      (0.95 * s, -0.2, 1.32)], [0.14, 0.135, 0.125, 0.11], D["arm"], caps=(D["armcap"], True)),
              ("wgrad", "FURG", 0.0, 2.6), weights=arm_weights(s))
        wrist = Vector((0.95 * s, -0.2, 1.3))
        for j in (-1, 0, 1):
            f0 = wrist + Vector((j * 0.04 * s, -0.01, 0.08))
            f1 = wrist + Vector((j * 0.11 * s + 0.03 * s, -0.05, -0.4))
            k.add("finger%s%d" % (n, j + 1), R.bm_tube_r([f0, f1], [0.052, 0.042], D["finger"]), ("solid", "SKIN"), bone=arm)
            k.add("fingerpad%s%d" % (n, j + 1), R.bm_ball((0.085, 0.085, 0.085), *D["fingerpad"]), ("solid", "SKIN"),
                  W=M(f1 + Vector((0.0, 0.0, -0.04))), bone=arm)
        # tall leaf-shaped ears, tipped as on the card, pink inside
        k.add("ear" + n, R.bm_ball((0.42, 0.14, 0.72), *D["ear"]), ("front", "ear", "FUR", 0.42, 0.72),
              W=M((1.05 * s, 0.05, 4.75), (0, -28 * s, 0)), bone="Head")
    # the tail: long and thin, up behind, ending in a cream tuft
    tail = R.catmull([(0, 0.32, 1.5), (0, 0.6, 1.4), (0, 1.3, 1.2), (0, 1.9, 1.6), (0, 2.1, 2.5), (0, 1.9, 3.1)], D["tail"][0])
    k.add("tail", R.bm_tube_r(tail, [0.078 - 0.018 * i / (len(tail) - 1) for i in range(len(tail))], D["tail"][1],
                              caps=(D["tailcap"], False)), ("solid", "FUR"), bone="Tail")
    k.add("tuft", R.bm_lumpy((0.25, 0.21, 0.29), *D["tuft"], 0.22, seed=5), ("solid", "CREAM"), W=M((0.01, 1.9, 3.32)),
          bone="Tail")
    # the 3D glasses: a white card frame, a red lens on its left and a cyan one on its right, temples to the ears
    G = Matrix.Translation(G0)
    glasses = [k.add("frame", R.bm_bevel_box(FRAME, 0.05), ("solid", "CARD"), W=G, bone="Glasses", smooth=False)]
    for s, n in ((1, "L"), (-1, "R")):
        glasses.append(k.add("lens" + n, R.bm_disc_cap(LENS_R, LENS_D, D["lens"], dome=0.05),
                             ("cap", "lens" + n, LENS_R, "CARD" if D["lens_circle"] else ("RED_DARK" if s > 0 else "CYAN_DARK")),
                             W=G @ M((LENS_X * s, LENS_Y, 0.0), (90, 0, 0)), bone="Glasses", sharp=50.0))
        glasses.append(k.add("temple" + n, R.bm_box(TEMPLE), ("solid", "CARD"),
                             W=G @ M((TEMPLE_AT[0] * s, TEMPLE_AT[1], TEMPLE_AT[2])), bone="Glasses", smooth=False))
    return glasses


# ------------------------------------------------------------------ build
def build_all(sc, coll, job, out, ver, log):
    t0 = time.time()
    me = R.blob_mesh(coll, BLOBS, NAME, res=job.get("mb_res", 0.045))
    detail = job.get("detail", "lite")
    D = DETAIL[detail]
    LENS_CIRCLE[0] = D["lens_circle"]
    dense = R.dense_shape(me)
    me, raw = R.decimate(coll, me, job.get("body_tris", D["body"]), NAME, log)
    R.mark_plush(me)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    surface = R.Surface(me)
    gy = surface.front_y(0.0, G0.z)
    BONES[-1] = ("Glasses", "Head", (0.0, round(gy - 0.01, 3), G0.z))
    log.write("body %.1f s; face surface behind the bridge at y %.3f\n" % (time.time() - t0, gy))
    atlas_png = paint(os.path.join(out, "%s_Atlas_%s.png" % (NAME, ver)), surface)
    json.dump(LAYOUT, open(os.path.join(out, "tarsio_atlas_%s.json" % ver), "w"), indent=1)
    log.write("atlas %s (%.1f s)\n" % (atlas_png, time.time() - t0))
    atlas = LP.Atlas(LAYOUT)
    nface = R.body_uvs(me, atlas, PROJ, FACE)
    me.update()
    body = bpy.data.objects.new("TT_body", me)
    coll.objects.link(body)
    R.weight_body(body, body_weights)
    k = R.Kit(coll, atlas, "TT_")
    k.parts.append(body)
    glasses = build_parts(k, D)
    gap = glasses_clearance(surface, glasses)
    log.write("body: %d tris (%d on the face square); glasses clearance %s\n" % (R.tris_of(body), nface, gap))
    belly = min(v.co.z for v in me.vertices)
    mat = LP.make_material(atlas_png, name=NAME + "_Atlas")
    whole = R.join(k.parts, NAME, mat)
    if job.get("plush_normals", detail == "lite"):
        log.write("plush normals on the body: (mean, max) change %s deg; stats %s\n"
                  % (R.plush_normals(whole, dense), R.normal_stats(whole.data)))
    rig = R.make_rig(coll, BONES, NAME + "_Rig", BONE_LEN)
    LP.skin(whole, rig)
    return whole, rig, surface, gap, belly


def glasses_clearance(surface, obs):
    inside, dmin = 0, 9.0
    for ob in obs:
        for v in ob.data.vertices:
            p = ob.matrix_world @ v.co
            if surface.inside(p):
                inside += 1
            loc, nrm, idx, dist = surface.bvh.find_nearest(p)
            dmin = min(dmin, dist)
    return {"vertices_inside_body": inside, "min_distance_to_body": round(dmin, 3)}


def attachments(surface, top):
    mz = 2.86
    return {
        "BeakTip": {"blender": [0.0, surface.front_y(0.0, mz) - 0.04, mz], "parent": "Mouth",
                    "note": "front of the smile, under the nose (munch crumbs, slurp)"},
        "AboveHead": {"blender": [0.0, -0.1, top + 0.6], "parent": "Head"},
        "ChestFx": {"blender": [0.0, surface.front_y(0.0, 1.85) - 0.35, 1.85], "parent": "Spine"},
        "GlassesFx": {"blender": [0.0, G0.y + LENS_Y - 0.12, G0.z], "parent": "Glasses",
                      "note": "in front of the bridge: the OCCHIO! pop burst and 3D sparkles"},
    }


# ------------------------------------------------------------------ poses from bones alone
def pose_occhio(rig, body):
    """OCCHIO!: the glasses spring off its face (forward, up, off to its right, tilted), its arms fly up, a hop."""
    R.turn_bone(rig, "LeftArm", R.euler(ry=-140))
    R.turn_bone(rig, "RightArm", R.euler(ry=140))
    R.turn_bone(rig, "Head", R.euler(rx=-4))
    R.move_bone(rig, "Glasses", OCCHIO_MOVE)
    R.turn_bone(rig, "Glasses", R.euler(*OCCHIO_TURN))
    R.move_bone(rig, "Root", (0.0, 0.0, 0.3))


OCCHIO_MOVE = (-0.9, -1.3, 0.55)       # armature space (Blender axes)
OCCHIO_TURN = (0.0, -12.0, 24.0)       # degrees about X, Y, Z at the moved bridge


def pose_munch(rig, body):
    R.turn_bone(rig, "Mouth", R.euler(rx=10))
    R.turn_bone(rig, "Head", R.euler(rx=6))


POSES = {"occhio": pose_occhio, "munch": pose_munch}
POSE_CHECKS = {}

# ------------------------------------------------------------------ renders
VIEWS = {"card": ((0.4, -1.0, 0.25), 21.0), "34": ((0.95, -0.8, 0.3), 21.0), "front": ((0.0, -1.0, 0.12), 21.0),
         "side": ((1.0, 0.0, 0.1), 22.0), "back34": ((-0.8, 0.9, 0.35), 21.0),
         "face": ((0.3, -1.0, 0.15), 11.0, (0.0, -1.0, 3.55)),
         "guest": ((0.55, -0.75, 0.62), 22.0)}
TARGET = (0.0, -0.35, 2.75)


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
        body, rig, surface, gap, belly = build_all(sc, coll, job, out, ver, log)
        lo, hi = R.bounds([body])
        atts = attachments(surface, hi.z)
        extra = {"glasses": {"bone": "Glasses", "parent": "Head", "pivot_blender": list(BONES[-1][2]),
                             "pivot_roblox": R.rbx(BONES[-1][2]), "rest_clearance": gap,
                             "occhio_move_blender": list(OCCHIO_MOVE), "occhio_turn_deg_xyz": list(OCCHIO_TURN)},
                 "seat_drop": round(PIV["Hips"].z - belly, 3), "detail": job.get("detail", "lite"),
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
        for pname in job.get("poses", ["occhio", "munch"]):
            R.reset_pose(rig)
            POSES[pname](rig, body)
            worst, where = R.posed_stretch(body, rest, detail=True)
            POSE_CHECKS[pname] = {"worst_edge_stretch": round(worst, 2), "where": where,
                                  "lowest_point": round(R.posed_lowest(body), 3)}
            log.write("pose %s: %s\n" % (pname, json.dumps(POSE_CHECKS[pname])))
        json.dump(POSE_CHECKS, open(os.path.join(out, "pose_checks_%s.json" % ver), "w"), indent=1)
        R.reset_pose(rig)
        if job.get("render", True):
            cam = R.setup_render(sc, job.get("engine", "cycles"), job.get("res", 900), job.get("samples", 32),
                                 int(job.get("threads", 3)))
            files = R.render_views(sc, cam, out, NAME, ver, job.get("views", ["card", "34", "front", "side", "back34"]),
                                   VIEWS, TARGET)
            log.write("renders %s (%.1f s)\n" % (files, time.time() - t0))
            for pname in job.get("poses", ["occhio", "munch"]):
                R.reset_pose(rig)
                POSES[pname](rig, body)
                files = R.render_views(sc, cam, out, NAME, ver + "_" + pname, job.get("pose_views", ["card"]), VIEWS,
                                       TARGET)
                log.write("pose %s %s\n" % (pname, files))
            R.reset_pose(rig)
        log.write("done in %.1f s\n" % (time.time() - t0))
    except Exception:
        import traceback
        log.write(traceback.format_exc())
        raise


if __name__ == "__main__" and bpy.app.background:
    main()
