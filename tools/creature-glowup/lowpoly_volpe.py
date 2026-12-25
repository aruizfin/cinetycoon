"""Game-ready Mah Mah Volpe v01 (Epic, [Release]), the critic fox whose ears are rating cards.

One skinned mesh on the creature bone set, built from the approved concept (glowup.py build_volpe, the p11 rebuild with
the p10 pass's 1.22x head), plus three small props that follow a bone, the way the walrus's ice cap follows its head:
  Volpe    the fox: beret, monocle, scarf, pencil, half-lidded critic eyes, a jaw on the Mouth bone (it really says MAH!)
  Notepad  follows LeftArm. Its front is scribble; its hidden back has the five stars it secretly gave
  Loved    follows Head. Big wet eyes that cover the bored ones, a tear, and four gold stars that cover the grey ones
  Hanky    follows LeftArm, only for the sniffle
MAH! in two beats, from bones: "mah" (a big shrug, jaw open), then "sniff" (hanky on its left eye, all five ear stars
gold, the notepad dropped face down, so the five stars on its back show).

The head is the concept's own sculpt function, reduced; the torso is metaballs, reduced; both keep the dense shape's
normals. The 1024 texture is painted here with numpy from rays at those surfaces, from three sides for the head (front,
side, back), so the snout is not smeared.

Headless:  run-blender-own.ps1 -Script lowpoly_volpe.py -Job '{...}'   (job.json next to this file)
job.json: {"version": "v01", "out": <dir>, "export": true, "render": true, "engine": "cycles" | "workbench",
           "res": 1000, "samples": 40, "threads": 3, "views": ["card", "34", "front", "side", "back34"],
           "poses": ["mah", "sniff", "sit"], "volpe": {<knob>: value, ...}}
Renders on the CPU at below-normal priority. Refuses to overwrite a saved .blend.
"""
import bpy, bmesh, math, os, sys, json, time, random
import numpy as np
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import lowpoly_pellicano as LP
import lowpoly_rare as R
from lowpoly_rare import M, fill, blend, hexrgb, smooth01, ramp, ell_dist, seg_dist, poly_dist, fur, smoothstep

D2R = math.pi / 180.0
NAME = "Volpe"
MODEL = "MahMahVolpe"
try:
    KNOBS = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig")).get("volpe", {})
except Exception:
    KNOBS = {}


def knob(name, default):
    v = KNOBS.get(name, default)
    return tuple(v) if isinstance(default, tuple) else v


# ------------------------------------------------------------------ the head grows 1.22x about its pivot (the p10 card)
HS = knob("head_scale", 1.22)
PH, HT = Vector((0.0, -0.32, 3.85)), Vector(knob("head_shift", (0.0, 0.14, -0.05)))
HM = Matrix.Translation(PH + HT) @ Matrix.Scale(HS, 4) @ Matrix.Translation(-PH)       # concept head -> game
HMI = HM.inverted()
HINGE_C = Vector((0.0, -0.98, 3.60))           # the jaw's hinge, concept head units


def hp(p):
    return HM @ Vector(p)


def r4(v):
    return tuple(round(c, 4) for c in v)


ARM_S = Vector(knob("shoulder", (0.72, -0.14, 2.98)))
BONES = [
    ("Root", None, (0.0, 0.0, 0.0)),
    ("Hips", "Root", (0.0, 0.0, 1.6)),
    ("Spine", "Hips", (0.0, 0.0, 2.1)),
    ("Neck", "Spine", (0.0, -0.1, 3.3)),
    ("Head", "Neck", r4(PH + HT)),
    ("Mouth", "Head", r4(hp(HINGE_C))),
    ("LeftArm", "Spine", r4(ARM_S)),
    ("RightArm", "Spine", r4((-ARM_S.x, ARM_S.y, ARM_S.z))),
    ("LeftLeg", "Hips", (0.42, 0.0, 1.5)),
    ("RightLeg", "Hips", (-0.42, 0.0, 1.5)),
    ("Tail", "Hips", (0.0, 0.55, 1.75)),
]
BONE_LEN = 0.4
PIV = {n: Vector(p) for n, _, p in BONES}

# ------------------------------------------------------------------ shapes
HC, HR = Vector((0.0, -0.32, 4.1)), (0.92, 0.82, 0.78)
HEAD_LOBES = [((0, -0.99, -0.14), 0.6, (16.0, 10.0, 22.0), 2.0)]          # the snout: narrow above, full below
for _s in (1, -1):
    HEAD_LOBES += [((0.75 * _s, -0.55, -0.25), 0.1, 30.0, 2.0),            # full cheeks
                   ((0.92 * _s, -0.25, -0.3), 0.34, 12.0, 1.25),          # pointed cheek tufts
                   ((0.74 * _s, -0.3, -0.6), 0.26, 11.0, 1.25)]
TORSO = [
    ("body", (0.0, 0.0, 2.62), (0.78, 0.7, 1.06)),
    ("belly", (0.0, -0.08, 2.1), (0.82, 0.72, 0.63)),
    ("haunchL", (0.4, 0.04, 1.6), (0.36, 0.42, 0.42)),
    ("shoulderL", (0.56, -0.12, 2.92), (0.26, 0.26, 0.3)),
]
TORSO_INFL = knob("torso_infl", 0.9)
JAW_C, JAW_R, JAW_TILT = Vector((0.0, -1.29, 3.615)), (0.215, 0.36, 0.105), -15.8
JAW_M = Matrix.Translation(JAW_C) @ Matrix.Rotation(JAW_TILT * D2R, 4, "X")
EYE_C, EYE_R, EYE_D, EYE_YAW = (0.36, -1.04, 4.22), 0.25, 0.185, 18.0
LID = knob("lid", 0.45)                # share of the eye the bored lid covers
LOOK = knob("look", (0.2, -0.12))      # a side glance, a little down the nose
WET = knob("wet", 1.2)                 # the wet eyes are this much bigger than the bored ones, so they cover them
# ears: rating cards
EAR_PTS = [(-0.3, 0.0), (0.3, 0.0), (0.42, 0.24), (0.275, 1.06), (0.0, 1.46), (-0.275, 1.06), (-0.42, 0.24)]
EAR_X, EAR_Y, EAR_Z = knob("ear_x", 0.58), knob("ear_y", -0.5), knob("ear_z", 4.5)
EAR_TILT, EAR_LEAN = knob("ear_tilt", 17.0), -8.0
EAR_T = 0.16
STARS = [(-0.145, 0.47, 0.125), (0.145, 0.47, 0.125), (-0.12, 0.79, 0.112), (0.12, 0.79, 0.112), (0.0, 1.085, 0.108)]
BERET_C, BERET_R = knob("beret_c", (0.05, -0.17, 4.85)), knob("beret_r", 0.65)
BERET_ROT = knob("beret_rot", (4.0, 13.0, 0.0))
SCARF_C, SCARF_R, SCARF_T = (0.0, -0.05, 3.13), (0.68, 0.62), 0.165
TAIL_P = [(0.0, 0.38, 1.86), (0.10, 0.84, 1.53), (0.42, 1.36, 1.42), (0.88, 1.68, 1.70), (1.18, 1.74, 2.26),
          (1.31, 1.58, 2.84), (1.32, 1.36, 3.34), (1.25, 1.14, 3.78)]
TAIL_R = [0.24, 0.37, 0.53, 0.65, 0.65, 0.55, 0.36, 0.015]
TAIL_TIP = 0.72                        # the white starts this far along
LEG_P = [(0.42, 0.03, 1.5), (0.43, 0.0, 1.12), (0.445, 0.02, 0.8), (0.45, 0.085, 0.48), (0.45, 0.0, 0.17)]
LEG_R = [0.32, 0.26, 0.19, 0.15, 0.145]

# arms: one rigid bent arm each. The reach is set by the sniffle (hanky on the eye); the shrug and the rest use it too
REST_DIR = knob("rest_dir", (0.06, -0.62, -0.78))
ELBOW_REST = knob("elbow_rest", (0.8, 0.45, -0.1))
MAH_DIR, ELBOW_MAH = knob("mah_dir", (0.88, -0.42, -0.02)), knob("elbow_mah", (0.05, 0.1, -1.0))
ELBOW_SNIFF = knob("elbow_sniff", (0.95, -0.2, -0.55))
ARM_SLACK, ARM_SPLIT = knob("arm_slack", 0.13), 0.48
HEAD_MAH = (-5.0, -9.0, 0.0)                                           # the concept's head turn, degrees
HEAD_SNIFF = knob("head_sniff", (-7.0, -3.0, 0.0))     # chin up; the concept's 8 degree lean drops the cheek onto the arm
JAW_MAH = knob("jaw_mah", 26.0)
DAB = knob("dab", (0.05, -0.02, -0.12))                             # the paw dabs a little below the eye (head units)
PAW_R = 0.175
PAD = (0.56, 0.055, 0.72)
PAD_OFF, PAD_ROT = knob("pad_off", (-0.17, -0.2, 0.2)), knob("pad_rot", (-20.0, 0.0, 10.0))
PENCIL_D, PENCIL_L, PENCIL_R = knob("pencil_d", (0.42, 0.88)), 0.98, 0.068      # against the reach and the elbow: across its
# belly at the notepad while it writes, straight up out of the paw in the shrug
NOTE_FLOOR = ((0.98, -1.5, 0.056), 28.0)                            # where the dropped notepad lies, and its turn

# ------------------------------------------------------------------ colours
SWATCHES = [
    ("FOX", "#F27A2A"), ("CREAM", "#FFF1DE"), ("SOCK", "#3E2620"), ("BERET", "#B5172F"), ("GOLD", "#F5B82E"),
    ("CARD", "#FFFDF6"), ("STAR", "#FFC21A"), ("STARHI", "#FFE070"), ("DUD", "#C6C1D6"), ("PAPER", "#FFFDF6"),
    ("LINE", "#9AA3C7"), ("NAVY", "#2E2A40"), ("MUSTARD", "#F2C14E"), ("NOSE", "#2B1A16"), ("NOSEHI", "#7A5A50"),
    ("MOUTH", "#54151E"), ("TONGUE", "#FF7F93"), ("LASH", "#4A2412"), ("PENCIL", "#FFC83D"), ("WOOD", "#E8C9A0"),
    ("LEAD", "#2E2A40"), ("ERASER", "#FF8FAB"), ("FERRULE", "#C9CEDA"), ("TEAR", "#8FD2FF"), ("TEARHI", "#D8F1FF"),
    ("WHITE", "#FFFFFF"), ("BROW", "#3A221B"), ("PAWPAD", "#6B4238"),
]
C = dict(SWATCHES)
STRIPS = [
    ("LID", [(0.0, "#D9651C"), (0.35, "#EE7A2C"), (1.0, "#F58A38")]),
    ("BERETG", [(0.0, "#7E0E20"), (0.35, "#B5172F"), (0.75, "#C9223C"), (1.0, "#D93A50")]),
    ("GOLDG", [(0.0, "#B97A12"), (0.45, "#F0B02A"), (0.8, "#FFD968"), (1.0, "#FFF1B0")]),
    ("SOCKG", [(0.0, "#2C1A15"), (1.0, "#553A31")]),
    ("STARG", [(0.0, "#F2A60C"), (1.0, "#FFDC5A")]),
    ("TEARG", [(0.0, "#62B8F2"), (0.6, "#A6DDFF"), (1.0, "#E6F7FF")]),
]
FUR_STOPS = [(1.0, "#DB5F18"), (2.0, "#EA7023"), (3.4, "#F27A2A"), (5.2, "#F88A38")]
SIZES = {
    "head_front": (440, 346), "head_side": (330, 256), "head_back": (196, 164), "torso_front": (204, 284),
    "torso_back": (204, 284), "tail": (244, 296), "ear_five": (148, 244), "ear_one": (148, 244), "ear_back": (96, 158),
    "eye_critic": (124, 124), "eye_wet": (124, 124), "limb_arm": (92, 150), "limb_leg": (92, 150), "scarf": (320, 40),
    "scarf_end": (58, 150), "pad_front": (112, 144), "pad_back": (112, 144), "hanky": (112, 112), "mouth": (64, 96),
}


def pack(sizes, S=1024, top=46, left=0, pad=14):
    """Shelf packing, tallest first. Deterministic, so the layout never moves between builds."""
    out, x, y, shelf = {}, left + pad, top + pad // 2, 0
    for k, (w, h) in sorted(sizes.items(), key=lambda kv: (-kv[1][1], kv[0])):
        if x + w + pad // 2 > S:
            x, y, shelf = left + pad, y + shelf + pad, 0
        out[k] = {"x": x, "y": y, "w": w, "h": h}
        x += w + pad
        shelf = max(shelf, h)
    if y + shelf > S:
        raise RuntimeError("the atlas is full: %d" % (y + shelf))
    return out


STRIP_W, STRIP_H = 22, 150
LAYOUT = {
    "size": 1024, "names": [n for n, _ in SWATCHES],
    "swatch": {"x": 0, "y": 0, "cell": 32, "cols": 32},
    "strips": {"x": 0, "y": 0, "w": STRIP_W, "h": STRIP_H, "margin": 6, "list": [{"name": n} for n, _ in STRIPS]},
}
_P = pack(dict(SIZES, _strips=(STRIP_W * len(STRIPS), STRIP_H)))
LAYOUT["strips"]["x"], LAYOUT["strips"]["y"] = _P["_strips"]["x"], _P["_strips"]["y"]
LAYOUT.update({k: v for k, v in _P.items() if k != "_strips"})


# ================================================================== the concept's head sculpt (from glowup.py)
def sculpt_dirs(lobes):
    up, L = Vector((0, 0, 1)), []
    for ld, amp, w, sharp in lobes:
        ld = Vector(ld).normalized()
        if isinstance(w, tuple):
            eu = (up - ld * up.dot(ld)).normalized()
            L.append((ld, amp, w, sharp, ld.cross(eu), eu))
        else:
            L.append((ld, amp, w, sharp))
    return L


HEAD_L = sculpt_dirs(HEAD_LOBES)


def head_r(d):
    r = 1.0 / math.sqrt((d.x / HR[0]) ** 2 + (d.y / HR[1]) ** 2 + (d.z / HR[2]) ** 2)
    for lb in HEAD_L:
        cs = d.dot(lb[0])
        if isinstance(lb[2], tuple):
            if cs <= 0.0:
                continue
            ax = math.degrees(math.atan2(d.dot(lb[4]), cs))
            ay = math.degrees(math.atan2(d.dot(lb[5]), cs))
            q = (ax / lb[2][0]) ** 2 + (ay / (lb[2][1] if ay > 0 else lb[2][2])) ** 2
            r += lb[1] * math.exp(-q ** (lb[3] / 2.0))
        else:
            a = math.degrees(math.acos(max(-1.0, min(1.0, cs))))
            r += lb[1] * math.exp(-((a / lb[2]) ** lb[3]))
    return r


def on_head(p, lift=0.0):
    d = (Vector(p) - HC).normalized()
    return HC + d * (head_r(d) + lift)


def head_dense():
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=112, v_segments=72, radius=1.0)
    for v in bm.verts:
        d = v.co.normalized()
        v.co = HC + d * head_r(d)
    me = bpy.data.meshes.new("VO_head_dense")
    bm.to_mesh(me)
    bm.free()
    R.symmetrize(me)
    return me


# ================================================================== paint
def zig(t):
    """Triangle wave, -1..1."""
    return 4.0 * np.abs(t - np.floor(t + 0.5)) - 1.0


def star_poly(r, r_in=0.45, rot=0.0):
    return [((r if i % 2 == 0 else r * r_in) * math.cos((90.0 + 36.0 * i + rot) * D2R),
             (r if i % 2 == 0 else r * r_in) * math.sin((90.0 + 36.0 * i + rot) * D2R)) for i in range(10)]


def poly_sd(X, Z, pts):
    """Signed distance to a closed polygon (negative inside)."""
    d = poly_dist(X, Z, list(pts) + [pts[0]])
    inside = np.zeros(X.shape, bool)
    n = len(pts)
    for i in range(n):
        (x0, z0), (x1, z1) = pts[i], pts[(i + 1) % n]
        if abs(z1 - z0) < 1e-12:
            continue
        c = ((z0 > Z) != (z1 > Z)) & (X < (x1 - x0) * (Z - z0) / (z1 - z0) + x0)
        inside ^= c
    return np.where(inside, -d, d)


def seg3(X, Y, Z, a, b):
    a, b = Vector(a), Vector(b)
    v = b - a
    t = np.clip(((X - a.x) * v.x + (Y - a.y) * v.y + (Z - a.z) * v.z) / max(1e-9, v.length_squared), 0.0, 1.0)
    return np.sqrt((X - a.x - t * v.x) ** 2 + (Y - a.y - t * v.y) ** 2 + (Z - a.z - t * v.z) ** 2)


def paint_star(col, X, Z, cx, cz, r, good, px):
    pts = [(cx + a, cz + b) for a, b in star_poly(r * 1.12)]
    d = poly_sd(X, Z, pts)
    if good:
        fill(col, d, "#C97F00", 1.0, soft=px * 1.3)
        fill(col, d + r * 0.13, C["STAR"], 1.0, soft=px * 1.3)
        fill(col, np.hypot(X - cx + r * 0.12, Z - cz - r * 0.18) - r * 0.34, C["STARHI"], (d < -r * 0.13) * 0.8, soft=r * 0.35)
    else:
        fill(col, d, "#6F6889", 1.0, soft=px * 1.3)            # dark enough to survive bright light on a white card
        fill(col, d + r * 0.15, "#B7B1CC", 1.0, soft=px * 1.3)


def coat(X, Y, Z, seed=5):
    """The orange coat: lighter towards the top, combed strands."""
    f = fur(X + 0.6 * Y, Z, seed=seed, streak=3.2, freq=8.0)
    return ramp(Z, FUR_STOPS) * (1.0 + 0.055 * f)[..., None]


JAW_MI = np.array(JAW_M.inverted())


def jaw_k(X, Y, Z):
    P = [JAW_MI[i][0] * X + JAW_MI[i][1] * Y + JAW_MI[i][2] * Z + JAW_MI[i][3] for i in range(3)]
    return np.sqrt((P[0] / JAW_R[0]) ** 2 + (P[1] / JAW_R[1]) ** 2 + (P[2] / JAW_R[2]) ** 2)


def head_field(X, Y, Z, view, px):
    """The fox face, in concept head units, from the surface position alone, so the three maps agree."""
    zw = (Z - PH.z) * HS + PH.z + HT.z
    col = coat(X, Y, zw)
    px_, py, pz, ax = X - HC.x, Y - HC.y, Z - HC.z, np.abs(X)
    # white cheeks, lower snout and chin, the orange bridge down to the nose (the concept's mask, with a furry edge)
    cheek = -0.14 + 0.12 * smooth01(0.35, 0.85, ax)
    snout = 0.1414 * py + 0.04
    ts = (1.0 - smooth01(0.18, 0.34, ax)) * (1.0 - smooth01(-0.98, -0.78, py))
    zl = cheek + (snout - cheek) * ts
    zl = zl + 0.05 * smooth01(0.42, 0.62, ax) * zig(4.6 * ax - 3.4 * py)
    m = 1.0 - smooth01(-0.018, 0.018, pz - zl)
    yb = -0.1 + 0.085 * zig(5.2 * pz + 0.2)
    m = m * (1.0 - smooth01(-0.025, 0.025, py - yb))
    white = np.empty(X.shape + (3,), np.float32)
    white[...] = hexrgb(C["CREAM"])
    white *= (0.86 + 0.14 * smooth01(-0.95, -0.35, pz))[..., None]         # softly darker under the chin
    col = col * (1.0 - m[..., None]) + white * m[..., None]
    # soft darker sockets round the eyes, and the thin dark line foxes have from the eye down beside the nose
    for s in (1, -1):
        d = np.sqrt((X - EYE_C[0] * s) ** 2 + (Y - EYE_C[1]) ** 2 + (Z - EYE_C[2]) ** 2)
        blend(col, (1.0 - smooth01(0.25, 0.42, d)) * 0.42 * (1.0 - m), "#A8430C")
        a, b = on_head((0.17 * s, -1.2, 4.1)), on_head((0.13 * s, -1.5, 3.99))
        fill(col, seg3(X, Y, Z, a, b) - 0.02, "#8A3A10", 0.55 * (1.0 - m * 0.6), soft=0.035)
    # the mouth: dark where the jaw hides it, and a clean lip line where the jaw meets the snout
    kj = jaw_k(X, Y, Z)
    low = (pz < 0.0) & (Y < HINGE_C.y + 0.02)
    fill(col, (np.abs(kj - 1.05) - 0.075) * 0.15, C["LASH"], low * 0.95, soft=0.012)
    fill(col, (kj - 0.98) * 0.15, C["MOUTH"], low * 1.0, soft=0.01)
    # the unimpressed corner of the mouth pulls up on its left
    for a, b in zip(SMIRK, SMIRK[1:]):
        fill(col, seg3(X, Y, Z, a, b) - 0.017, C["LASH"], 0.95 * (X > 0.0), soft=0.012)
    # a shadow under the beret and where the head sits on the scarf
    col *= (0.84 + 0.16 * smooth01(-0.74, -0.45, pz))[..., None]
    return col


SMIRK = [on_head(p) for p in ((0.2, -1.42, 3.67), (0.29, -1.33, 3.70), (0.36, -1.25, 3.76))]


def torso_field(X, Y, Z, view, px):
    col = coat(X, Y, Z, seed=11)
    ax = np.abs(X)
    if view == "front":
        ang = np.arctan2((Z - 2.72) / 0.86, X / 0.52)
        rr = np.sqrt((X / 0.52) ** 2 + ((Z - 2.72) / 0.86) ** 2)
        edge = 1.0 + 0.055 * zig(ang * 26.0 / (2 * math.pi))
        m = (1.0 - smooth01(-0.02, 0.02, (rr - edge) * 0.5)) * (1.0 - smooth01(-0.2, -0.05, Y))
        white = np.empty(X.shape + (3,), np.float32)
        white[...] = hexrgb(C["CREAM"])
        f = fur(X, Z, seed=3, streak=3.0, freq=7.0)
        white *= (0.88 + 0.12 * smooth01(1.8, 2.7, Z) + 0.02 * f)[..., None]
        col = col * (1.0 - m[..., None]) + white * m[..., None]
    col *= (0.74 + 0.26 * smooth01(0.05, 0.42, 3.42 - Z))[..., None]              # the scarf's shadow
    col *= (0.86 + 0.14 * smooth01(1.15, 1.6, Z))[..., None]                      # between the legs
    col *= (0.9 + 0.1 * smooth01(0.0, 0.16, ax + 2.0 * np.maximum(0.0, Z - 1.75)))[..., None]
    return col


def tail_field(U, V, w, h):
    f = fur(U * 4.2, V * 4.4, seed=21, streak=5.0, freq=5.0)
    col = ramp(V, [(0.0, "#D25A16"), (0.35, "#EC7223"), (0.75, "#F27A2A")]) * (1.0 + 0.07 * f)[..., None]
    edge = TAIL_TIP + 0.05 * zig(U * 7.0) + 0.018 * zig(U * 17.0 + 0.3)
    d = V - edge
    blend(col, (1.0 - smooth01(0.0, 0.1, -d)) * 0.4, "#A8430C")                      # the darker band before the tip
    tip = ramp(V, [(TAIL_TIP - 0.05, "#F3DFC8"), (TAIL_TIP + 0.12, C["CREAM"]), (1.0, "#FFFFFF")])
    tip = tip * (1.0 + 0.025 * f)[..., None]
    m = smooth01(-0.006, 0.006, d)
    return col * (1.0 - m[..., None]) + tip * m[..., None]


def limb_field(cut, n):
    """Orange above, a dark sock below, with a furry edge. V = 1 at the shoulder or hip."""
    def fn(U, V, w, h):
        f = fur(U * 1.0, V * 1.6, seed=31, streak=4.0, freq=9.0)
        col = ramp(V, [(cut, "#E46A1F"), (1.0, "#F27A2A")]) * (1.0 + 0.05 * f)[..., None]
        sock = ramp(V, [(0.0, "#332019"), (cut, "#4A2E26")]) * (1.0 + 0.06 * f)[..., None]
        m = 1.0 - smooth01(-0.008, 0.008, V - (cut + 0.055 * zig(U * n)))
        return col * (1.0 - m[..., None]) + sock * m[..., None]
    return fn


def eye_xy(U, V):
    return (U - 0.5) * 2.1, (V - 0.5) * 2.1


def eye_critic(U, V, w, h):
    X, Z = eye_xy(U, V)
    px = 2.1 / w
    col = np.empty(U.shape + (3,), np.float32)
    col[...] = hexrgb("#FFFAF0")
    edge = 1.0 - 2.0 * LID
    ix, iz = LOOK[0], LOOK[1] - 0.06
    fill(col, np.hypot(X - ix, Z - iz) - 0.66, "#8A4B12", 1.0, soft=px * 1.4)
    di = np.hypot(X - ix, Z - iz) - 0.59
    fill(col, di, "#F2A93B", 1.0, soft=px * 1.4)
    fill(col, np.hypot(X - ix, Z - iz + 0.34) - 0.42, "#FFD27A", (di < 0) * 0.85, soft=0.3)
    fill(col, np.hypot(X - ix, Z - iz) - 0.37, "#1B100B", 1.0, soft=px * 1.4)
    fill(col, np.hypot(X - ix + 0.25, Z - iz - 0.02) - 0.135, "#FFFFFF", 1.0, soft=px * 1.4)
    fill(col, np.hypot(X - ix - 0.22, Z - iz + 0.24) - 0.07, "#FFFFFF", 0.9, soft=px * 1.4)
    col *= (0.62 + 0.38 * smooth01(0.0, 0.34, edge - Z))[..., None]                 # the lid's shadow
    fill(col, 0.9 - np.hypot(X, Z), C["LASH"], 0.75 * (Z < edge), soft=0.05)            # a soft lower rim
    return col


def eye_wet(U, V, w, h):
    """The secret: huge, glossy, brim-full."""
    X, Z = eye_xy(U, V)
    px = 2.1 / w
    col = np.empty(U.shape + (3,), np.float32)
    col[...] = hexrgb("#FFFFFF")
    ix, iz = 0.0, 0.02
    fill(col, np.hypot(X - ix, Z - iz) - 0.82, "#7A3E0E", 1.0, soft=px * 1.4)
    di = np.hypot(X - ix, Z - iz) - 0.76
    fill(col, di, "#E8952B", 1.0, soft=px * 1.4)
    fill(col, np.hypot(X - ix, Z - iz + 0.45) - 0.5, "#FFD98C", (di < 0) * 0.9, soft=0.35)
    fill(col, np.hypot(X - ix, Z - iz - 0.03) - 0.56, "#1B100B", 1.0, soft=px * 1.4)
    fill(col, np.hypot(X - ix + 0.26, Z - iz - 0.3) - 0.24, "#FFFFFF", 1.0, soft=px * 1.4)
    fill(col, np.hypot(X - ix - 0.28, Z - iz + 0.22) - 0.13, "#FFFFFF", 1.0, soft=px * 1.4)
    fill(col, np.hypot(X - ix - 0.33, Z - iz - 0.28) - 0.075, "#FFFFFF", 1.0, soft=px * 1.4)
    pool = np.hypot(X, Z - 0.22) - 0.98                                               # tears about to spill
    fill(col, -pool, "#BFE6FF", (Z < 0.0) * 0.9, soft=0.03)
    fill(col, np.abs(pool) - 0.02, "#FFFFFF", (Z < 0.0) * 0.9, soft=0.02)
    fill(col, 0.95 - np.hypot(X, Z), C["LASH"], 0.9, soft=0.04)
    return col


EAR_W, EAR_H0, EAR_H1 = 0.46, -0.03, 1.5


def ear_field(stars):
    """stars: which of the five are gold, or None for the ear's back."""
    def fn(U, V, w, h):
        X, Z = (U - 0.5) * 2 * EAR_W, EAR_H0 + V * (EAR_H1 - EAR_H0)
        px = 2 * EAR_W / w
        f = fur(X, Z, seed=41, streak=4.0, freq=8.0)
        col = ramp(Z, [(0.0, "#D9611A"), (0.5, "#F27A2A"), (1.45, "#F68433")]) * (1.0 + 0.05 * f)[..., None]
        dark = Z - (1.02 + 0.07 * zig(X * 7.0))                                       # foxes have dark ear tips
        fill(col, -dark, C["SOCK"], 1.0, soft=px * 2)
        if stars is None:
            return col
        d = poly_sd(X, Z, EAR_PTS)
        fill(col, d + 0.062, "#C9A98C", 1.0, soft=px * 1.5)                           # the card's shadow line
        fill(col, d + 0.075, C["CARD"], 1.0, soft=px * 1.5)
        for k, (cx, cz, r) in enumerate(STARS):
            paint_star(col, X, Z, cx, cz, r, stars[k], px)
        col *= (0.8 + 0.2 * smooth01(0.1, 0.4, Z))[..., None]
        return col
    return fn


def scarf_field(U, V, w, h):
    n = 9
    ph = np.mod(U * n, 1.0)
    col = np.where((ph < 0.5)[..., None], hexrgb(C["NAVY"]), hexrgb(C["MUSTARD"])).astype(np.float32)
    knit = 0.5 + 0.5 * np.cos((U * n * 8.0 + np.abs(np.mod(V * 4.0, 1.0) - 0.5) * 1.0) * 2 * math.pi)
    col *= (0.86 + 0.18 * knit)[..., None]
    col *= (0.78 + 0.22 * smooth01(0.0, 0.5, np.abs(np.mod(V + 0.25, 1.0) - 0.5) * 2.0))[..., None]
    return np.clip(col, 0.0, 1.0)


def scarf_end_field(U, V, w, h):
    n = 4.0
    ph = np.mod(V * n + 0.1, 1.0)
    col = np.where((ph < 0.5)[..., None], hexrgb(C["NAVY"]), hexrgb(C["MUSTARD"])).astype(np.float32)
    knit = 0.5 + 0.5 * np.cos((V * n * 7.0 + np.abs(np.mod(U * 4.0, 1.0) - 0.5) * 1.0) * 2 * math.pi)
    col *= (0.86 + 0.18 * knit)[..., None]
    fringe = (V < 0.12) & (np.mod(U * 5.0, 1.0) < 0.28)
    col[fringe] = col[fringe] * 0.45
    return np.clip(col, 0.0, 1.0)


def pad_field(back):
    def fn(U, V, w, h):
        X, Z = (U - 0.5) * PAD[0], (V - 0.5) * PAD[2]
        px = PAD[0] / w
        col = np.empty(U.shape + (3,), np.float32)
        col[...] = hexrgb(C["PAPER"])
        if back:                                     # five stars, scribbled hard
            for k, (x, z) in enumerate(((-0.14, 0.09), (0.0, 0.13), (0.14, 0.09), (-0.08, -0.09), (0.08, -0.09))):
                paint_star(col, X, Z, x, z, 0.085, True, px)
            for z in (-0.22, -0.245):
                fill(col, np.maximum(np.abs(X) - 0.2, np.abs(Z - z - 0.012 * np.sin(X * 40.0)) - 0.006), "#D23B4E", 0.9, soft=px)
        else:
            rng = random.Random(4)
            for k in range(6):
                z = 0.2 - 0.082 * k
                x1 = 0.2 - (0.12 if k == 5 else rng.uniform(0.0, 0.05))
                wob = 0.007 * np.sin(X * 55.0 + k * 1.7)
                fill(col, np.maximum(np.abs(X - (x1 - 0.2) / 2.0) - (x1 + 0.2) / 2.0, np.abs(Z - z - wob) - 0.009), "#6F7AA8", 1.0,
                     soft=px * 1.2)
        fill(col, 0.27 - Z, C["BERET"], 1.0, soft=px)                                 # the red binding
        for k in range(6):
            fill(col, np.hypot(X - (-0.225 + 0.09 * k), Z - 0.315) - 0.016, "#5A0A16", 1.0, soft=px)
        return col
    return fn


HK = 0.5


def hanky_field(U, V, w, h):
    X, Y = (U - 0.5) * 2 * HK, (V - 0.5) * 2 * HK
    px = 2 * HK / w
    col = np.empty(U.shape + (3,), np.float32)
    col[...] = hexrgb("#FFFFFF")
    rr = np.hypot(X, Y)
    ang = np.arctan2(Y, X)
    col *= (0.93 + 0.07 * np.cos(ang * 8.0))[..., None]                                # folds
    sq = np.maximum(np.abs(X), np.abs(Y))
    fill(col, 0.228 - sq - 0.014 * np.cos(ang * 24.0), "#8DB9FF", 1.0, soft=px * 1.4)     # the lace edge, scalloped
    fill(col, rr - 0.1, "#E9EEF6", 0.5, soft=0.1)
    return col


def mouth_field(U, V, w, h):
    X, Y = (U - 0.5) * 2.0, V                                                         # V = 0 at the front of the jaw
    col = np.empty(U.shape + (3,), np.float32)
    col[...] = hexrgb(C["MOUTH"])
    fill(col, (np.hypot(X / 0.62, (Y - 0.5) / 0.4) - 1.0) * 0.4, C["TONGUE"], 1.0, soft=0.04)
    fill(col, np.maximum(np.abs(X) - 0.03, np.abs(Y - 0.5) - 0.3), "#D9566C", 0.8, soft=0.04)
    rim = np.hypot(X, (Y - 0.5) * 2.0) - 0.93
    fill(col, -rim, C["CREAM"], 1.0, soft=0.04)
    return col


# ---- planar maps by rays
class Maps:
    """Front, back and (for the head) side maps of one closed shape: the paint and the UVs come from the same rect."""

    def __init__(self, me, prefix, pad=0.06, side=False):
        co = [v.co for v in me.vertices]
        lo = [min(c[k] for c in co) - pad for k in range(3)]
        hi = [max(c[k] for c in co) + pad for k in range(3)]
        self.lo, self.hi, self.prefix, self.side = lo, hi, prefix, side
        self.bvh = BVHTree.FromPolygons([c.copy() for c in co], [tuple(p.vertices) for p in me.polygons])

    def cast(self, A, B, view, dilate=20):
        h, w = A.shape
        a, b = A.ravel().astype(np.float64), B.ravel().astype(np.float64)
        D = np.full(h * w, np.nan, np.float32)
        ax = 0 if view == "side" else 1
        sgn = {"front": 1.0, "back": -1.0, "side": -1.0}[view]
        d = Vector((sgn, 0, 0)) if view == "side" else Vector((0, sgn, 0))
        o = Vector((-50.0 * sgn, 0, 0)) if view == "side" else Vector((0, -50.0 * sgn, 0))
        rc = self.bvh.ray_cast
        for i in range(a.size):
            if view == "side":
                o.y = a[i]
            else:
                o.x = a[i]
            o.z = b[i]
            loc = rc(o, d)[0]
            if loc is not None:
                D[i] = loc[ax]
        D = D.reshape(h, w)
        ok = ~np.isnan(D)
        F = np.where(ok, D, 0.0).astype(np.float32)
        for _ in range(dilate):                      # texels just outside take the nearest surface's depth
            if ok.all():
                break
            new = ok.copy()
            for axis, sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
                Fs, oks = np.roll(F, sh, axis=axis), np.roll(ok, sh, axis=axis)
                t = ~new & oks
                F[t] = Fs[t]
                new |= t
            ok = new
        return F

    def region(self, view, field):
        lo, hi = self.lo, self.hi
        k = 1 if view == "side" else 0

        def fn(U, V, w, h):
            uu = 1.0 - U if view == "back" else U
            A = lo[k] + uu * (hi[k] - lo[k])
            B = lo[2] + V * (hi[2] - lo[2])
            D = self.cast(A, B, view)
            X, Y = (D, A) if view == "side" else (A, D)
            return field(X.astype(np.float32), Y.astype(np.float32), B.astype(np.float32), view, (hi[k] - lo[k]) / w)
        return fn

    def uvs(self, me, atlas):
        uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
        lo, hi = self.lo, self.hi
        n = {"front": 0, "back": 0, "side": 0}
        for p in me.polygons:
            nx, ny = abs(p.normal.x), p.normal.y
            view = "side" if self.side and nx > 1.05 * abs(ny) and nx > 0.45 else ("front" if ny < 0.0 else "back")
            n[view] += 1
            for li in p.loop_indices:
                c = me.vertices[me.loops[li].vertex_index].co
                if view == "side":
                    u = (c.y - lo[1]) / (hi[1] - lo[1])
                else:
                    u = (c.x - lo[0]) / (hi[0] - lo[0])
                    u = 1.0 - u if view == "back" else u
                uv.data[li].uv = atlas.region(self.prefix + "_" + view, u, (c.z - lo[2]) / (hi[2] - lo[2]))
        return n


def paint(path, head, torso):
    regions = {
        "head_front": head.region("front", head_field), "head_side": head.region("side", head_field),
        "head_back": head.region("back", head_field),
        "torso_front": torso.region("front", torso_field), "torso_back": torso.region("back", torso_field),
        "tail": tail_field, "limb_arm": limb_field(0.5, 5.0), "limb_leg": limb_field(0.5, 5.0),
        "eye_critic": eye_critic, "eye_wet": eye_wet,
        "ear_five": ear_field((1, 1, 1, 1, 1)), "ear_one": ear_field((1, 0, 0, 0, 0)), "ear_back": ear_field(None),
        "scarf": scarf_field, "scarf_end": scarf_end_field, "pad_front": pad_field(False), "pad_back": pad_field(True),
        "hanky": hanky_field, "mouth": mouth_field,
    }
    return R.paint_atlas(path, LAYOUT, SWATCHES, STRIPS, regions, NAME + "AtlasPaint")


# ================================================================== geometry with its own UVs
def new_bm():
    bm = bmesh.new()
    return bm, bm.loops.layers.uv.new("UVMap")


def quad(bm, uvl, vs, uvs, out=None):
    """A face with UVs, flipped if it does not look along `out`."""
    f = bm.faces.new(vs)
    for lp, t in zip(f.loops, uvs):
        lp[uvl].uv = t
    if out is not None:
        f.normal_update()
        if f.normal.dot(out) < 0.0:
            f.normal_flip()
    return f


def bm_tube_uv(pts, radii, sides, uv, seam, cap_end=False, squash=None):
    """A tube along world points. uv(u, v): u round it from the seam direction, v 0..1 by length."""
    pts = [Vector(p) for p in pts]
    n = len(pts)
    L = [0.0]
    for i in range(1, n):
        L.append(L[-1] + (pts[i] - pts[i - 1]).length)
    bm, uvl = new_bm()
    prev, rings = Vector(seam), []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        u = (prev - d * prev.dot(d)).normalized()
        w = d.cross(u)
        prev = u
        rings.append([bm.verts.new(p + (u * math.cos(2 * math.pi * k / sides) + w * math.sin(2 * math.pi * k / sides)) * radii[i])
                      for k in range(sides)])
    for i in range(n - 1):
        mid = (pts[i] + pts[i + 1]) / 2.0
        for k in range(sides):
            k2 = (k + 1) % sides
            vs = (rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k])
            c = (vs[0].co + vs[1].co + vs[2].co + vs[3].co) / 4.0
            quad(bm, uvl, vs, (uv(k / sides, L[i] / L[-1]), uv((k + 1) / sides, L[i] / L[-1]),
                               uv((k + 1) / sides, L[i + 1] / L[-1]), uv(k / sides, L[i + 1] / L[-1])), c - mid)
    if cap_end:
        quad(bm, uvl, rings[-1], [uv(k / sides, 1.0) for k in range(sides)], pts[-1] - pts[-2])
    return bm


def bm_eye(r, depth, lid_from, lid_k, na, nf, nl, uv_eye, uv_lid, uv_lash, back=100.0):
    """Half an eyeball facing -Y with its poles on +-X, so the lid's edge is one clean line across it."""
    bm, uvl = new_bm()

    def pt(th, ph, k):
        return Vector((r * k * math.cos(th), -depth * k * math.sin(th) * math.cos(ph), r * k * math.sin(th) * math.sin(ph)))
    a, b = -back * D2R, lid_from * D2R
    bands = [(a + (b - a) * i / nf, a + (b - a) * (i + 1) / nf, 1.0, 1.0, uv_eye) for i in range(nf)]
    if nl:
        e = back * D2R
        bands.append((b, b, 1.0, lid_k, uv_lash))
        bands += [(b + (e - b) * i / nl, b + (e - b) * (i + 1) / nl, lid_k, lid_k, uv_lid) for i in range(nl)]
    for pa, pb, ka, kb, uvf in bands:
        for i in range(na):
            t0, t1 = math.pi * i / na, math.pi * (i + 1) / na
            P = [(pt(t0, pa, ka), pa), (pt(t1, pa, ka), pa), (pt(t1, pb, kb), pb), (pt(t0, pb, kb), pb)]
            if ka == kb and i == 0:
                P = P[:3]
            elif ka == kb and i == na - 1:
                P = [P[0], P[1], P[3]]
            vs = [bm.verts.new(p) for p, _ in P]
            c = sum((p for p, _ in P), Vector()) / len(P)
            out = c.copy() if ka == kb else Vector((0.0, -0.3, -1.0))
            quad(bm, uvl, vs, [uvf(p, ph) for p, ph in P], out)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    return bm


def bm_ear(atlas, front, back):
    bm, uvl = new_bm()

    def ring(y, inset):
        c = Vector((0.0, 0.62))
        out = []
        for x, z in EAR_PTS:
            d = Vector((x, z)) - c
            q = c + d * (1.0 - inset / max(0.2, d.length))
            out.append(Vector((q.x, y, q.y)))
        return out

    def uv(key, mirror):
        return lambda p: atlas.region(key, 0.5 + (-p.x if mirror else p.x) / (2 * EAR_W), (p.z - EAR_H0) / (EAR_H1 - EAR_H0))
    fr, mi, bk = ring(-EAR_T / 2, 0.035), ring(-EAR_T / 2 + 0.05, 0.0), ring(EAR_T / 2, 0.05)
    F, B = uv(front, False), uv(back, True)
    n = len(EAR_PTS)
    vf, vm, vb = [bm.verts.new(p) for p in fr], [bm.verts.new(p) for p in mi], [bm.verts.new(p) for p in bk]
    quad(bm, uvl, vf, [F(p) for p in fr], Vector((0, -1, 0)))
    quad(bm, uvl, vb, [B(p) for p in bk], Vector((0, 1, 0)))
    for k in range(n):
        k2 = (k + 1) % n
        o = (mi[k] + mi[k2]) / 2.0 - Vector((0.0, 0.0, 0.62))
        quad(bm, uvl, (vf[k], vf[k2], vm[k2], vm[k]), (F(fr[k]), F(fr[k2]), F(mi[k2]), F(mi[k])), o)
        quad(bm, uvl, (vm[k], vm[k2], vb[k2], vb[k]), (B(mi[k]), B(mi[k2]), B(bk[k2]), B(bk[k])), o)
    return bm


def bm_torus_uv(Rx, Ry, r, seg, rseg, uv):
    bm, uvl = new_bm()
    P = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        ring = []
        for j in range(rseg):
            b = 2 * math.pi * j / rseg
            ring.append(bm.verts.new(((Rx + r * math.cos(b)) * math.cos(a), (Ry + r * math.cos(b)) * math.sin(a), r * math.sin(b))))
        P.append(ring)
    for i in range(seg):
        i2 = (i + 1) % seg
        a = 2 * math.pi * (i + 0.5) / seg
        mid = Vector((Rx * math.cos(a), Ry * math.sin(a), 0.0))
        for j in range(rseg):
            j2 = (j + 1) % rseg
            vs = (P[i][j], P[i2][j], P[i2][j2], P[i][j2])
            c = sum((v.co for v in vs), Vector()) / 4.0
            quad(bm, uvl, vs, (uv(i / seg, j / rseg), uv((i + 1) / seg, j / rseg), uv((i + 1) / seg, (j + 1) / rseg),
                               uv(i / seg, (j + 1) / rseg)), c - mid)
    return bm


def bm_star(r, puff):
    """A puffed star facing -Y: ten triangles that meet at a raised middle."""
    bm = bmesh.new()
    vs = [bm.verts.new((x, 0.0, z)) for x, z in star_poly(r)]
    c = bm.verts.new((0.0, -puff, 0.0))
    for k in range(10):
        f = bm.faces.new((vs[k], vs[(k + 1) % 10], c))
        f.normal_update()
        if f.normal.y > 0:
            f.normal_flip()
    return bm


def bm_hanky(atlas):
    """A cloth held by its middle: local +Z away from the face, +Y up; corners droop. Two sided."""
    bm, uvl = new_bm()
    uv = lambda p: atlas.region("hanky", 0.5 + p[0] / (2 * HK), 0.5 + p[1] / (2 * HK))
    c, r1, r2 = (0.0, 0.0, 0.03), [], []
    for k in range(8):
        a = math.pi / 4 * k + math.pi / 8 * 0
        corner = k % 2 == 1
        r1.append((0.17 * math.cos(a), 0.17 * math.sin(a), 0.05 if corner else 0.0))
        rr = 0.56 if corner else 0.37
        y = rr * math.sin(a)
        r2.append((rr * math.cos(a), y - (0.16 if y < -0.05 else 0.04 if y < 0.1 else 0.0), -0.03 if corner else 0.09))
    flat1 = [(0.17 * math.cos(math.pi / 4 * k), 0.17 * math.sin(math.pi / 4 * k)) for k in range(8)]
    flat2 = [((0.36 if k % 2 else 0.265) * math.cos(math.pi / 4 * k), (0.36 if k % 2 else 0.265) * math.sin(math.pi / 4 * k))
             for k in range(8)]
    for side in (1.0, -1.0):
        off = Vector((0, 0, 0.012 * side))
        vc = bm.verts.new(Vector(c) + off)
        v1 = [bm.verts.new(Vector(p) + off) for p in r1]
        v2 = [bm.verts.new(Vector(p)) for p in r2]
        for k in range(8):
            k2 = (k + 1) % 8
            quad(bm, uvl, (v1[k], v1[k2], vc), (uv(flat1[k]), uv(flat1[k2]), uv((0, 0))), Vector((0, 0, side)))
            quad(bm, uvl, (v2[k], v2[k2], v1[k2], v1[k]), (uv(flat2[k]), uv(flat2[k2]), uv(flat1[k2]), uv(flat1[k])),
                 Vector((0, 0, side)))
    return bm


def bm_drop(r, seg, rings, tip):
    bm = R.bm_ball(r, seg, rings)
    for v in bm.verts:
        t = max(0.0, v.co.z / r[2])
        v.co.z += tip * t * t
        sh = 1.0 - 0.6 * t ** 1.5
        v.co.x *= sh
        v.co.y *= sh
    return bm


# ================================================================== the arms: one solve for three poses
def perp(hint, ax):
    hint = Vector(hint)
    return (hint - ax * hint.dot(ax)).normalized()


def arm_frame(d, elbow):
    c = Vector(d).normalized()
    e = perp(elbow, c)
    return Matrix((c, e, c.cross(e))).transposed()


def eye_frame(s):
    """The eye's frame in game space (faces -Y in its own axes), head at rest."""
    return HM @ M((EYE_C[0] * s, EYE_C[1], EYE_C[2]), (0, 0, EYE_YAW * s))


def solve_arms():
    """Its left arm: shoulder S, elbow E0, paw H0 at rest, and the turns for the shrug and the sniffle."""
    Rh = R.euler(*HEAD_SNIFF)
    piv = PIV["Head"]
    F = eye_frame(1)
    n = (F.to_3x3() @ Vector((0.0, -1.0, 0.0))).normalized()
    out = EYE_D * WET * 1.07 * HS + 0.05 + PAW_R * 0.92
    T_head = F.translation + n * out + Vector(DAB)
    T = piv + Rh @ (T_head - piv)
    S = PIV["LeftArm"]
    c = (T - S).length
    H0 = S + Vector(REST_DIR).normalized() * c
    F0 = arm_frame(REST_DIR, ELBOW_REST)
    Fm = arm_frame(MAH_DIR, ELBOW_MAH)
    Fs = arm_frame(T - S, ELBOW_SNIFF)
    total = c * (1.0 + ARM_SLACK)
    U, L = total * ARM_SPLIT, total * (1.0 - ARM_SPLIT)
    a = (U * U - L * L + c * c) / (2.0 * c)
    h = math.sqrt(max(0.0, U * U - a * a))
    E0 = S + F0 @ Vector((a, h, 0.0))
    return {"S": S, "E0": E0, "H0": H0, "mah": Fm @ F0.transposed(), "sniff": Fs @ F0.transposed(), "T": T,
            "eye_normal": Rh @ n, "reach": c, "upper": U, "fore": L}


ARM = {}


def arm():
    if "S" not in ARM:                      # other keys may be cached first
        ARM.update(solve_arms())
    return ARM


FLIP = Matrix.Diagonal((-1.0, 1.0, 1.0))


def turn_of(bone, pose):
    """Each bone's own turn in a key pose (model axes, relative to its parent)."""
    A = arm()
    if pose == "mah":
        t = {"LeftArm": A["mah"], "RightArm": FLIP @ A["mah"] @ FLIP, "Head": R.euler(*HEAD_MAH), "Mouth": R.euler(rx=JAW_MAH),
             "Tail": R.euler(rz=-12)}
    elif pose == "sniff":
        t = {"LeftArm": A["sniff"], "RightArm": FLIP @ A["mah"] @ FLIP, "Head": R.euler(*HEAD_SNIFF), "Mouth": R.euler(rx=5),
             "Tail": R.euler(rz=-12)}
    elif pose == "sit":
        t = {"LeftLeg": R.euler(rx=-84, rz=6), "RightLeg": R.euler(rx=-84, rz=-6), "Tail": R.euler(ry=SIT_LEAN) @ R.euler(rz=SIT_TAIL),
             "LeftArm": R.euler(rx=-32), "RightArm": R.euler(rx=-32)}     # the notepad clears its knees
    else:
        t = {}
    return t.get(bone)


SIT_TAIL, SIT_LEAN = knob("sit_tail", -50.0), knob("sit_lean", 6.0)     # swung further, or not leaning out, the tail goes
# through its left cheek or elbow (check_poses.py)
POSE_BONES = ["Head", "Mouth", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Tail"]


# ================================================================== the parts
def build_parts(k, torso_surf):
    A = arm()
    at = k.atlas
    cream = at.swatch("CREAM")
    for s, n in ((1, "Left"), (-1, "Right")):
        # legs: one tapered tube bent back at the hock, dark stockings, a paw with three toes
        leg = n + "Leg"
        k.add("leg" + n, bm_tube_uv([(x * s, y, z) for x, y, z in LEG_P], LEG_R, 7,
                                    lambda u, v: at.region("limb_leg", u, 1.0 - v), (0.0, 1.0, 0.0)), ("keep",), bone=leg)
        foot = R.bm_ball((0.215, 0.33, 0.15), 7, 4)
        for v in foot.verts:
            v.co.z = max(v.co.z, -0.12)
        k.add("foot" + n, foot, ("grad", "SOCKG", -0.14, 0.2), W=M((0.45 * s, -0.17, 0.12)), bone=leg)
        for j in (-1, 0, 1):
            k.add("toe%s%d" % (n, j + 1), R.bm_ball((0.09, 0.12, 0.095), 4, 3), ("grad", "SOCKG", -0.12, 0.12),
                  W=M((0.45 * s + 0.125 * j, -0.45 + 0.045 * abs(j), 0.09)), bone=leg)
        # arms: orange to the elbow, dark gloves, a round paw with a thumb
        arm_b = n + "Arm"
        S, E, H = [R.mir(p, s) for p in (A["S"], A["E0"], A["H0"])]
        f = (H - E).normalized()
        inward = Vector((-0.8 * s, 0.1, 0.25)).normalized()
        pts = R.catmull([S + inward * 0.26, S, E, H - f * 0.06], 2)
        rad = [0.2, 0.19, 0.18, 0.165, 0.155, 0.14, 0.13]
        k.add("arm" + n, bm_tube_uv(pts, rad, 7, lambda u, v: at.region("limb_arm", u, 1.0 - v), (0.0, 0.3, 1.0)), ("keep",),
              bone=arm_b)
        side = f.cross(Vector((0, 0, 1))).normalized() * s
        paw = R.frame(f, side, H)
        k.add("paw" + n, R.bm_ball((PAW_R, PAW_R * 0.92, PAW_R * 1.08), 7, 4), ("grad", "SOCKG", -0.2, 0.3), W=paw, bone=arm_b)
        thumb = H + Vector((-0.13 * s, -0.02, 0.1))
        k.add("thumb" + n, R.bm_ball((0.07, 0.07, 0.095), 4, 3), ("grad", "SOCKG", -0.1, 0.12), W=M(thumb), bone=arm_b)
        # eyes: the bored half-lidded pair
        Fe = eye_frame(s) @ Matrix.Scale(1.0, 4)
        rr = EYE_R
        uv_eye = lambda p, ph: at.region("eye_critic", 0.5 + p.x / (2.1 * rr), 0.5 + p.z / (2.1 * rr))
        uv_lid = lambda p, ph: at.grad("LID", (ph / D2R - 0.0) / 90.0)
        uv_lash = lambda p, ph: at.swatch("LASH")
        lid_deg = math.degrees(math.asin(max(-1.0, min(1.0, 1.0 - 2.0 * LID))))
        k.add("eye" + n, bm_eye(rr, EYE_D, lid_deg, 1.09, 6, 3, 3, uv_eye, uv_lid, uv_lash), ("keep",), W=Fe, bone="Head", sharp=50.0)
        # brows: one up, one flat, as on the card
        bx, bz, ang, ln = (0.37, 4.585, 20.0, 0.36) if s > 0 else (-0.36, 4.5, 5.0, 0.34)
        bp = on_head((bx, -0.98, bz), 0.035)
        brow = LP.bm_box((ln, 0.075, 0.085))
        for v in brow.verts:
            if v.co.x * s > 0:                       # tapers to the outer end
                v.co.z *= 0.6
        k.add("brow" + n, brow, ("solid", "BROW"), W=HM @ M(bp, (12, -ang, 18 * s)), bone="Head", smooth=False)
        # ears: rating cards, five gold stars on its left, one out of five on its right
        EW = HM @ M((EAR_X * s, EAR_Y, EAR_Z), (EAR_LEAN, EAR_TILT * s, 6.0 * s))
        k.add("ear" + n, bm_ear(at, "ear_five" if s > 0 else "ear_one", "ear_back"), ("keep",), W=EW, bone="Head", smooth=True, sharp=38.0)
    # nose
    nose = R.bm_ball((0.155, 0.125, 0.125), 7, 4)
    k.add("nose", nose, ("grad", "SOCKG", -0.3, 0.26), W=HM @ M((0.0, -1.735, 3.905)), bone="Head")
    # the jaw: a chin whose hidden top is the inside of the mouth
    jaw = R.bm_ball(JAW_R, 8, 4)
    uvl = jaw.loops.layers.uv.new("UVMap")
    jaw.normal_update()
    for v in jaw.verts:
        t = max(0.0, -v.co.y / JAW_R[1])
        v.co.x *= 1.0 - 0.25 * t
    for f in jaw.faces:
        top = f.normal.z > 0.05
        for lp in f.loops:
            q = lp.vert.co
            lp[uvl].uv = at.region("mouth", 0.5 + q.x / (2 * JAW_R[0]), 0.5 + q.y / (2 * JAW_R[1])) if top else cream
    k.add("jaw", jaw, ("keep",), W=HM @ JAW_M, bone="Mouth")
    # monocle on its right eye, and the chain down to the scarf
    ring = bm_torus_uv(0.305, 0.305, 0.042, 12, 4, lambda u, v: at.grad("GOLDG", 0.5 + 0.5 * math.cos(2 * math.pi * (v - 0.12))))
    MW = HM @ M((-0.37, -1.215, 4.22), (90, 0, -18))
    k.add("monocle", ring, ("keep",), W=MW, bone="Head")
    c0 = MW @ Vector((-0.3, -0.12, 0.0))
    c3 = Vector((-0.62, -0.56, 3.2))
    chain = R.catmull([c0, c0.lerp(c3, 0.45) + Vector((-0.2, -0.14, -0.12)), c3], 2)
    zt, zb = c0.z, c3.z
    k.add("chain", bm_tube_uv(chain, [0.022] * len(chain), 3, lambda u, v: at.grad("GOLDG", 0.55), (0, -1, 0)), ("keep",),
          weights=lambda c: R.norm_top({"Head": smoothstep(zb + 0.1, zt - 0.1, c.z), "Neck": 1.0 - smoothstep(zb + 0.1, zt - 0.1, c.z)}, 2))
    # beret, slouched to its left, with its little stalk
    br = BERET_R
    BW = HM @ M(BERET_C, BERET_ROT)
    ber = R.bm_lathe([(br * 0.74, -0.13), (br, -0.03), (br * 0.96, 0.09), (br * 0.6, 0.2), (0.001, 0.235)], 12, bottom=False)
    bmesh.ops.remove_doubles(ber, verts=ber.verts[:], dist=0.004)
    k.add("beret", ber, ("grad", "BERETG", -0.14, 0.24), W=BW, bone="Head")
    k.add("stalk", R.bm_tube_r([(0, 0, 0.2), (0.015, 0.0, 0.29), (0.05, 0.0, 0.36)], [0.05, 0.045, 0.05], 5, caps=(False, True)),
          ("solid", "BERET"), W=BW, bone="Head")
    # the scarf: a chunky striped ring, a knot, one end down its chest and one thrown over the shoulder
    SW = M(SCARF_C, (5, 0, 0))
    k.add("scarf", bm_torus_uv(SCARF_R[0], SCARF_R[1], SCARF_T, 15, 5, lambda u, v: at.region("scarf", u, v)), ("keep",), W=SW, bone="Neck")
    k.add("knot", R.bm_ball((0.17, 0.13, 0.17), 6, 4), ("solid", "MUSTARD"), W=M((0.32, -0.72, 3.1), (0, 0, 20)), bone="Neck")

    def end(name, xs, zs, front, width):
        P, nn = [], None
        for x, z in zip(xs, zs):
            p, nrm = torso_surf.surf(x, z, 0.075, front)
            P.append(p)
            nn = nrm if nn is None else nn + nrm
        broad = lambda sv, t, which: at.region("scarf_end", 0.5 + t, 1.0 - sv / LEN[0])
        LEN = [sum((b - a).length for a, b in zip(P, P[1:]))]
        bm, _ = R.bm_ribbon(P, width, 0.07, nn.normalized(), broad, lambda: at.swatch("NAVY"))
        k.add(name, bm, ("keep",), smooth=False,
              weights=lambda c: R.norm_top({"Neck": smoothstep(2.6, 3.1, c.z), "Spine": 1.0 - smoothstep(2.6, 3.1, c.z)}, 2))
    end("scarf_front", (0.34, 0.37, 0.4), (3.05, 2.6, 2.16), True, 0.3)
    end("scarf_back", (-0.3, -0.34, -0.37), (3.12, 2.66, 2.2), False, 0.3)
    # the pencil in its right paw: big enough to read at guest size
    H = R.mir(A["H0"], -1)
    F0 = FLIP @ arm_frame(REST_DIR, ELBOW_REST) @ FLIP
    d = (F0 @ Vector((-PENCIL_D[0], -PENCIL_D[1], 0.0))).normalized()
    PW = R.frame(d, (0, -1, 0), H + d * 0.18)
    h = PENCIL_L / 2.0
    prof = [(PENCIL_R * 0.96, -h, "ERASER"), (PENCIL_R * 0.96, -h + 0.11, "ERASER"), (PENCIL_R, -h + 0.2, "PENCIL"),
            (PENCIL_R, h - 0.2, "PENCIL"), (PENCIL_R * 0.36, h - 0.06, "WOOD"), (0.001, h, "LEAD")]
    bands = ["ERASER", "FERRULE", "PENCIL", "WOOD", "LEAD"]
    pm, uvl = new_bm()
    rings = [[pm.verts.new((r * math.cos(2 * math.pi * j / 6), r * math.sin(2 * math.pi * j / 6), z)) for j in range(6)] for r, z, _ in prof]
    for i, bn in enumerate(bands):
        for j in range(6):
            j2 = (j + 1) % 6
            vs = (rings[i][j], rings[i][j2], rings[i + 1][j2], rings[i + 1][j])
            c = sum((v.co for v in vs), Vector()) / 4.0
            quad(pm, uvl, vs, [at.swatch(bn)] * 4, Vector((c.x, c.y, 0.0)) + Vector((0, 0, 0.001)))
    quad(pm, uvl, rings[0], [at.swatch("ERASER")] * 6, Vector((0, 0, -1)))
    bmesh.ops.remove_doubles(pm, verts=pm.verts[:], dist=0.002)
    k.add("pencil", pm, ("keep",), W=PW, bone="RightArm", smooth=False)
    ARM["pencil_tip"] = PW @ Vector((0, 0, h))
    # the brush
    n_per = [1, 2, 2, 2, 2, 1, 2]
    P, rad = [], []
    dense, dr = R.catmull(TAIL_P, 2), []
    for i in range(len(TAIL_R) - 1):
        dr += [TAIL_R[i], (TAIL_R[i] + TAIL_R[i + 1]) / 2.0 + (0.03 if i == len(TAIL_R) - 2 else 0.0)]
    dr.append(TAIL_R[-1])
    for i in range(len(dense)):
        if i % 2 == 0 or n_per[min(i // 2, len(n_per) - 1)] == 2:
            P.append(dense[i])
            rad.append(dr[i])
    brush = bm_tube_uv(P, rad, 9, lambda u, v: at.region("tail", u, v), (-0.4, -0.2, -1.0))
    bmesh.ops.remove_doubles(brush, verts=brush.verts[:], dist=0.02)
    k.add("tail", brush, ("keep",), bone="Tail")


def tune_sniff(log):
    """Swing the elbow about the shoulder-to-eye line until no vertex of the arm touches the turned head or the torso."""
    A = arm()
    S, piv, Rhi = A["S"], PIV["Head"], turn_of("Head", "sniff").transposed()
    V = [v for nm in ("armLeft", "pawLeft", "thumbLeft") for v in ARM["parts"][nm][0] if (v - S).length > 0.45]
    F0T, c = arm_frame(REST_DIR, ELBOW_REST).transposed(), (A["T"] - S).normalized()
    b1 = perp(ELBOW_SNIFF, c)
    b2, best = c.cross(b1), None
    for k in range(-24, 25):
        e = b1 * math.cos(k * 5 * D2R) + b2 * math.sin(k * 5 * D2R)
        Rk = Matrix((c, e, c.cross(e))).transposed() @ F0T
        P = [S + Rk @ (v - S) for v in V]
        g = min(min(signed(ARM["bvh_head"], piv + Rhi @ (p - piv)), signed(ARM["bvh_torso"], p)) for p in P)
        sc = min(g, 0.05) * 10.0 - abs(k) * 0.015
        if best is None or sc > best[0]:
            best = (sc, g, k * 5, Rk)
    A["sniff"] = best[3]
    log.write("sniff: elbow swung %d degrees, the arm clears the head and torso by %.3f\n" % (best[2], best[1]))


def build_props(coll, atlas, mat):
    A = arm()
    at = atlas
    props = {}

    def make(name, fn):
        k = R.Kit(coll, atlas, "VP_")
        fn(k)
        ob = R.join(k.parts, name, mat)
        ob.vertex_groups.clear()
        props[name] = ob

    def notepad(k):
        bm = LP.bm_box(PAD)
        uvl = bm.loops.layers.uv.new("UVMap")
        bm.normal_update()
        for f in bm.faces:
            for lp in f.loops:
                q = lp.vert.co
                if f.normal.y < -0.5:
                    lp[uvl].uv = at.region("pad_front", 0.5 + q.x / PAD[0], 0.5 + q.z / PAD[2])
                elif f.normal.y > 0.5:
                    lp[uvl].uv = at.region("pad_back", 0.5 - q.x / PAD[0], 0.5 + q.z / PAD[2])
                else:
                    lp[uvl].uv = at.swatch("BERET" if f.normal.z > 0.5 else "PAPER")
        ARM["pad_w"] = M(A["H0"] + Vector(PAD_OFF), PAD_ROT)
        k.add("pad", bm, ("keep",), W=ARM["pad_w"], bone="LeftArm", smooth=False)
        k.add("bind", LP.bm_box((PAD[0] + 0.03, PAD[1] + 0.05, 0.085)), ("solid", "BERET"),
              W=ARM["pad_w"] @ M((0, 0, PAD[2] / 2.0)), bone="LeftArm", smooth=False)

    def loved(k):
        rr = EYE_R * WET
        uv_eye = lambda p, ph: at.region("eye_wet", 0.5 + p.x / (2.1 * rr), 0.5 + p.z / (2.1 * rr))
        for s in (1, -1):
            k.add("wet%d" % (s + 1), bm_eye(rr, EYE_D * WET * 1.07, 100.0, 1.0, 7, 5, 0, uv_eye, None, None), ("keep",),
                  W=eye_frame(s), bone="Head")
        # four gold stars over the grey ones on its right ear
        EW = HM @ M((-EAR_X, EAR_Y, EAR_Z), (EAR_LEAN, -EAR_TILT, -6.0))
        for i, (x, z, r) in enumerate(STARS):
            if i > 0:
                k.add("star%d" % i, bm_star(r * 1.32, 0.022), ("grad", "STARG", -r, r), W=EW @ M((x, -EAR_T / 2 - 0.016, z)),
                      bone="Head", smooth=False)
        # a tear from under the monocle, down the white cheek
        p0, p1 = on_head((-0.47, -1.12, 3.98), 0.02), on_head((-0.52, -1.05, 3.8), 0.02)
        k.add("streak", R.bm_tube_r([p0, (p0 + p1) / 2.0 + Vector((0, -0.012, 0)), p1], [0.03, 0.036, 0.04], 4),
              ("solid", "TEAR"), W=HM, bone="Head")
        k.add("tear", bm_drop((0.1, 0.085, 0.115), 6, 5, 0.14), ("grad", "TEARG", -0.12, 0.2),
              W=HM @ M(on_head((-0.53, -1.03, 3.72), 0.05)), bone="Head")

    def hanky(k):
        n = A["eye_normal"]
        Q = A["T"] - n * (PAW_R * 0.92 + 0.0)
        W1 = R.frame(n, Vector((0, 0, 1)).cross(n), Q)                  # x sideways, y up, z away from the face
        back = Matrix.Translation(A["S"]) @ A["sniff"].transposed().to_4x4() @ Matrix.Translation(-A["S"])
        k.add("cloth", bm_hanky(at), ("keep",), W=back @ W1, bone="LeftArm")
    make("Notepad", notepad)
    make("Loved", loved)
    make("Hanky", hanky)
    return props


# ================================================================== assembly
def torso_weights(c):
    a1 = smoothstep(1.7, 2.35, c.z)
    return R.norm_top({"Hips": 1.0 - a1, "Spine": a1}, 2)


def transfer_normals(ob, dense, limit=40.0):
    """The reduced head and torso shade like the dense shapes they came from. dense: {mark: (bvh, co, faces, normals,
    matrix from game to dense space)}."""
    me = ob.data
    cn = np.empty(len(me.loops) * 3, np.float32)
    me.corner_normals.foreach_get("vector", cn)
    cn = cn.reshape(-1, 3)
    mark = np.zeros(len(me.polygons), np.int32)
    me.attributes["plush"].data.foreach_get("value", mark)
    new, degs = {}, []
    for p in me.polygons:
        mk = int(mark[p.index])
        if mk not in dense:
            continue
        bvh, co, faces, nrm, inv = dense[mk]
        for li in p.loop_indices:
            vi = me.loops[li].vertex_index
            if vi not in new:
                old = Vector(cn[li])
                loc, _n, fi, _d = bvh.find_nearest(inv @ me.vertices[vi].co)
                acc = Vector((0.0, 0.0, 0.0))
                for i in faces[fi]:
                    acc += nrm[i] / ((co[i] - loc).length + 1e-4)
                acc.normalize()
                deg = math.degrees(old.angle(acc, 0.0))
                if deg > limit:
                    acc, deg = old.slerp(acc, limit / deg).normalized(), limit
                new[vi] = acc
                degs.append(deg)
            cn[li] = new[vi]
    me.attributes.remove(me.attributes["plush"])
    me.normals_split_custom_set([tuple(n) for n in cn.tolist()])
    me.update()
    return round(sum(degs) / max(1, len(degs)), 1), round(max(degs or [0.0]), 1)


def mark(me, value):
    a = me.attributes.get("plush") or me.attributes.new("plush", "INT", "FACE")
    a.data.foreach_set("value", [value] * len(me.polygons))


def shape_object(coll, name, me, bone=None, fn=None):
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.update()
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    R.weight_body(ob, fn or (lambda c: {bone: 1.0}))
    return ob


def build_all(sc, coll, job, out, ver, log):
    t0 = time.time()
    hd = head_dense()
    head_d = R.dense_shape(hd)
    hm, raw_h = R.decimate(coll, hd, job.get("head_tris", 600), "VO_head", log)
    td = R.blob_mesh(coll, TORSO, "VO_torso", res=job.get("mb_res", 0.045), infl=TORSO_INFL)
    torso_d = R.dense_shape(td)
    tm, raw_t = R.decimate(coll, td, job.get("torso_tris", 420), "VO_torso", log)
    head_maps, torso_maps = Maps(hm, "head", side=True), Maps(tm, "torso")
    log.write("shapes %.1f s: head %d of %d tris, x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f (concept units); torso %d of %d, "
              "x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f\n"
              % (time.time() - t0, len(hm.polygons), raw_h, head_maps.lo[0], head_maps.hi[0], head_maps.lo[1], head_maps.hi[1],
                 head_maps.lo[2], head_maps.hi[2], len(tm.polygons), raw_t, torso_maps.lo[0], torso_maps.hi[0], torso_maps.lo[1],
                 torso_maps.hi[1], torso_maps.lo[2], torso_maps.hi[2]))
    atlas_png = paint(os.path.join(out, "%s_Atlas_%s.png" % (NAME, ver)), head_maps, torso_maps)
    json.dump(LAYOUT, open(os.path.join(out, "volpe_atlas_%s.json" % ver), "w"), indent=1)
    log.write("atlas %s (%.1f s)\n" % (atlas_png, time.time() - t0))
    atlas = LP.Atlas(LAYOUT)
    log.write("head faces by map %s, torso %s\n" % (head_maps.uvs(hm, atlas), torso_maps.uvs(tm, atlas)))
    surf = R.Surface(tm)
    mark(hm, 2)
    mark(tm, 1)
    hm.transform(HM)
    belly = min(v.co.z for v in tm.vertices)
    ARM["bvh_head"] = BVHTree.FromPolygons([v.co.copy() for v in hm.vertices], [tuple(p.vertices) for p in hm.polygons])
    ARM["bvh_torso"] = BVHTree.FromPolygons([v.co.copy() for v in tm.vertices], [tuple(p.vertices) for p in tm.polygons])
    k = R.Kit(coll, atlas, "VO_")
    torso = shape_object(coll, "VO_torso", tm, fn=torso_weights)
    k.parts.append(torso)
    k.parts.append(shape_object(coll, "VO_head", hm, bone="Head"))
    build_parts(k, surf)
    log.write("parts: %s\n" % json.dumps({o.name[3:]: R.tris_of(o) for o in k.parts}))
    mat = LP.make_material(atlas_png, name=NAME + "_Atlas")
    ARM["parts"] = {o.name[3:]: ([v.co.copy() for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons]) for o in k.parts}
    tune_sniff(log)
    whole = R.join(k.parts, NAME, mat)
    log.write("shading normals from the dense shapes: (mean, max) change %s deg\n" % (transfer_normals(
        whole, {1: torso_d + (Matrix.Identity(4),), 2: head_d + (HMI,)}),))
    props = build_props(coll, atlas, mat)
    rig = R.make_rig(coll, BONES, NAME + "_Rig", BONE_LEN)
    LP.skin(whole, rig)
    if surf.misses:
        log.write("surface lookups off the silhouette (nearest point used): %s\n" % surf.misses)
    return whole, rig, props, belly


# ================================================================== numbers
TO_RBX = Matrix(((-1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, 1.0, 0.0)))   # Blender -> Roblox axes (a proper rotation)


def rbx_turn(Rm):
    """A turn in Roblox terms: model axes, and the bone's own axes if the bones come in turned 180 degrees about Y (as
    the Pellicano's did in the Studio import test), as Luau for Bone.Transform."""
    axis, ang = (TO_RBX @ Rm @ TO_RBX.transposed()).to_quaternion().to_axis_angle()
    if ang > math.pi:
        axis, ang = -axis, 2 * math.pi - ang
    if ang < 1e-5:
        axis = Vector((1.0, 0.0, 0.0))
    model = [round(c, 3) + 0.0 for c in axis]
    bone = [round(-axis.x, 3) + 0.0, round(axis.y, 3) + 0.0, round(-axis.z, 3) + 0.0]
    deg = round(math.degrees(ang), 1)
    return {"model_axis": model, "deg": deg, "bone_axis": bone,
            "luau": "CFrame.fromAxisAngle(Vector3.new(%g, %g, %g), math.rad(%g))" % (bone[0], bone[1], bone[2], deg)}


def cframe(Wm):
    """A placement in model space as a Roblox CFrame (12 numbers), for a prop whose rest CFrame is the identity."""
    Q = TO_RBX @ Wm.to_3x3() @ TO_RBX.transposed()
    p = R.rbx(Wm.translation)
    return "CFrame.new(%g, %g, %g, %s)" % (p[0], p[1], p[2], ", ".join("%g" % (round(Q[i][j], 4) + 0.0) for i in range(3) for j in range(3)))


def floor_matrix():
    """The dropped notepad, relative to where the prop rests: face down, the five stars up."""
    (x, y, z), yaw = NOTE_FLOOR
    flat = Matrix.Translation(Vector((x, y, z))) @ Matrix.Rotation(yaw * D2R, 4, "Z") @ Matrix.Rotation(90 * D2R, 4, "X")
    return flat @ ARM["pad_w"].inverted()


def attachments(top):
    A = arm()
    mouth = hp(on_head((0.0, -1.62, 3.72), 0.03))
    earR = HM @ M((-EAR_X, EAR_Y, EAR_Z), (EAR_LEAN, -EAR_TILT, -6.0)) @ Vector((0.0, -0.12, 0.8))
    att = {
        "BeakTip": {"blender": list(mouth), "parent": "Mouth", "note": "the front of the mouth"},
        "AboveHead": {"blender": [0.0, PIV["Head"].y, top + 0.5], "parent": "Head"},
        "ChestFx": {"blender": [0.0, -0.95, 2.6], "parent": "Spine"},
        "PencilTip": {"blender": list(A["pencil_tip"]), "parent": "RightArm",
                      "note": "the five stars fly off here when it changes its mind"},
        "EarStars": {"blender": list(earR), "parent": "Head", "note": "the one-star ear: a sparkle when its stars turn gold"},
    }
    for a in att.values():
        a["blender"] = [round(c, 3) + 0.0 for c in a["blender"]]
        a["roblox"] = r = R.rbx(a["blender"])
        p = R.rbx(PIV[a["parent"]])
        a["position_under_bone"] = [round(p[0] - r[0], 3) + 0.0, round(r[1] - p[1], 3) + 0.0, round(p[2] - r[2], 3) + 0.0]
    return att


def specs(whole, rig, props, belly, checks):
    lo, hi = R.bounds([whole])
    st = R.specs(whole, rig, {}, belly)
    t = {n: R.tris_of(o) for n, o in props.items()}
    b = st["tris"]
    st["tris"] = dict({"body": b}, **t)
    st["tris"].update({"at_rest": b + t["Notepad"], "sniffle": b + sum(t.values())})
    st["attachments"] = attachments(hi.z)
    st["props_follow"] = {"Notepad": "LeftArm", "Hanky": "LeftArm", "Loved": "Head"}
    st["key_poses"] = {p: {n: rbx_turn(turn_of(n, p)) for n in POSE_BONES if turn_of(n, p) is not None} for p in ("mah", "sniff", "sit")}
    st["notepad_on_floor"] = {"luau": "Root CFrame * " + cframe(floor_matrix()),
                              "note": "the Notepad part's CFrame in model space once dropped: five stars up"}
    A = arm()
    st["arm"] = {k: round(A[k], 3) for k in ("reach", "upper", "fore")}
    st["arm"]["paw_at_rest"] = [round(c, 3) for c in A["H0"]]
    st["seat_drop"] = round(PIV["Hips"].z - belly, 3)
    st["checks"] = checks
    return st


# ================================================================== every vertex of both arms against the rest
def signed(bvh, p):
    loc, nor, _, d = bvh.find_nearest(p)
    return d if (p - loc).dot(nor) >= 0 else -d


def slerp(Ra, Rb, t):
    a, b = Ra.to_quaternion(), Rb.to_quaternion()
    if a.dot(b) < 0:
        b = -b
    return a.slerp(b, t).to_matrix()


def arm_checks(props, log):
    """Each arm with what it holds, rest -> mah -> sniff by plain tweens, against the torso, the head (turning too) and
    the scarf, tail, beret and monocle. Points within 0.45 of the shoulder are skipped: they sit in the body on purpose."""
    A = arm()
    I = Matrix.Identity(3)
    piv = PIV["Head"]
    out = {}
    PT = ARM["parts"]
    others = {n: BVHTree.FromPolygons(*PT[n]) for n in ("tail", "scarf", "monocle", "beret", "earLeft", "earRight")}
    for s, n in ((1, "Left"), (-1, "Right")):
        S = R.mir(A["S"], s)
        V = [v for nm in ("arm" + n, "paw" + n, "thumb" + n) for v in PT[nm][0]]
        held = {"rest-mah": list(PT["pencil"][0]) if s < 0 else [v.co.copy() for v in props["Notepad"].data.vertices],
                "mah-sniff": list(PT["pencil"][0]) if s < 0 else []}
        hanky = [v.co.copy() for v in props["Hanky"].data.vertices] if s > 0 else []
        name = n + "Arm"
        keys = [(I, I), (turn_of(name, "mah"), turn_of("Head", "mah")), (turn_of(name, "sniff"), turn_of("Head", "sniff"))]
        res = {}
        for (Ka, Kb), step in zip(zip(keys, keys[1:]), ("rest-mah", "mah-sniff")):
            best = {}
            pts = [v for v in V + held[step] if (v - S).length > 0.45]
            for i in range(25):
                t = i / 24.0
                Ra, Rh = slerp(Ka[0], Kb[0], t), slerp(Ka[1], Kb[1], t)
                Rhi = Rh.transposed()
                for v in pts:
                    p = S + Ra @ (v - S)
                    q = piv + Rhi @ (p - piv)
                    g = {"torso": signed(ARM["bvh_torso"], p), "head": signed(ARM["bvh_head"], q),
                         "tail": others["tail"].find_nearest(p)[3], "scarf": others["scarf"].find_nearest(p)[3]}
                    for h in ("monocle", "beret", "earLeft", "earRight"):
                        g[h] = others[h].find_nearest(q)[3]
                    for key, d in g.items():
                        if key not in best or d < best[key][0]:
                            best[key] = (round(d, 3), round(t, 2))
            res[step] = {key: best[key] for key in best if best[key][0] < 0.3}
        if hanky:
            Ra, Rhi = turn_of(name, "sniff"), turn_of("Head", "sniff").transposed()
            res["hanky_to_head"] = round(min(signed(ARM["bvh_head"], piv + Rhi @ (S + Ra @ (v - S) - piv)) for v in hanky), 3)
        out[name] = res
    log.write("arm checks (closest approach, share of the step), under 0.3 only: %s\n" % json.dumps(out))
    return out


# ================================================================== poses
def apply_pose(rig, props, pose):
    R.reset_pose(rig)
    for n in POSE_BONES:                       # parents first; each turn is relative to its parent
        t = turn_of(n, pose)
        if t is None:
            continue
        par = rig.data.bones[n].parent
        Rp = (rig.pose.bones[par.name].matrix @ par.matrix_local.inverted()).to_3x3() if par else Matrix.Identity(3)
        R.turn_bone(rig, n, Rp @ t @ Rp.transposed())
    show = {"Notepad": True, "Loved": pose == "sniff", "Hanky": pose == "sniff"}
    for n, b in (("Notepad", "LeftArm"), ("Hanky", "LeftArm"), ("Loved", "Head")):
        props[n].hide_render = not show[n]
        props[n].matrix_world = rig.matrix_world @ rig.pose.bones[b].matrix @ rig.data.bones[b].matrix_local.inverted()
    if pose == "sniff":
        props["Notepad"].matrix_world = floor_matrix()
    bpy.context.view_layer.update()


VIEWS = {"card": ((0.4, -1.0, 0.25), 26.0), "34": ((0.95, -0.8, 0.3), 26.0), "front": ((0.0, -1.0, 0.1), 26.0),
         "side": ((1.0, 0.0, 0.1), 26.0), "back34": ((-0.7, 0.95, 0.35), 26.0), "back": ((0.0, 1.0, 0.15), 26.0),
         "right34": ((-0.85, -0.85, 0.3), 26.0),
         "face": ((0.3, -1.0, 0.12), 14.0, (0.0, -0.9, 4.5)), "guest": ((0.55, -0.75, 0.62), 26.0)}
TARGET = (0.1, -0.1, 3.1)


def export_props(props, path):
    vl = bpy.context.view_layer
    for o in vl.objects:
        o.select_set(False)
    for o in props.values():
        o.hide_set(False)
        o.select_set(True)
    vl.objects.active = props["Notepad"]
    bpy.ops.export_scene.fbx(
        filepath=path, use_selection=True, object_types={"MESH"},
        global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="Z", axis_up="Y", bake_space_transform=False,
        use_mesh_modifiers=True, mesh_smooth_type="FACE", use_tspace=False,
        bake_anim=False, path_mode="COPY", embed_textures=True)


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
        whole, rig, props, belly = build_all(sc, coll, job, out, ver, log)
        checks = {"arms": arm_checks(props, log)} if job.get("checks", True) else {}
        rest = [v.co.copy() for v in whole.data.vertices]
        for pname in ("mah", "sniff", "sit"):
            apply_pose(rig, props, pname)
            w, where = R.posed_stretch(whole, rest, detail=True)
            checks["pose_" + pname] = {"worst_edge_stretch": round(w, 2), "where": where, "lowest_point": round(R.posed_lowest(whole), 3)}
        apply_pose(rig, props, "rest")
        st = specs(whole, rig, props, belly, checks)
        json.dump(st, open(os.path.join(out, "specs_%s.json" % ver), "w"), indent=1)
        log.write("specs %s\nbuilt in %.1f s\n" % (json.dumps(st), time.time() - t0))
        if job.get("export", True):
            fbx = os.path.join(out, "Creature_%s_%s.fbx" % (NAME, ver))
            LP.export_fbx(whole, rig, fbx)
            pfbx = os.path.join(out, "%s_Props_%s.fbx" % (NAME, ver))
            export_props(props, pfbx)
            log.write("fbx %s %d bytes; props %s %d bytes\n" % (fbx, os.path.getsize(fbx), pfbx, os.path.getsize(pfbx)))
        bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
        log.write("blend %s\n" % blend)
        if job.get("render", True):
            cam = R.setup_render(sc, job.get("engine", "cycles"), job.get("res", 1000), job.get("samples", 40),
                                 int(job.get("threads", 3)))
            files = R.render_views(sc, cam, out, NAME, ver, job.get("views", ["card", "34", "front", "side", "back34"]), VIEWS, TARGET)
            log.write("renders %s (%.1f s)\n" % (files, time.time() - t0))
            for pname in job.get("poses", ["mah", "sniff"]):
                apply_pose(rig, props, pname)
                files = R.render_views(sc, cam, out, NAME, ver + "_" + pname, job.get("pose_views", ["card"]), VIEWS, TARGET)
                log.write("pose %s %s (%.1f s)\n" % (pname, files, time.time() - t0))
            apply_pose(rig, props, "rest")
        log.write("done in %.1f s\n" % (time.time() - t0))
    except Exception:
        import traceback
        log.write(traceback.format_exc())
        raise


if __name__ == "__main__" and bpy.app.background:
    main()
