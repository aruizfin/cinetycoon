"""Game-ready Hop Hop Scoiattolo v01 (Epic, [Release]), the stunt double: a flying squirrel whose wings are the two
pull-down screens of a cinema.

One skinned mesh on the creature bone set, built from the approved concept (glowup.py build_scoiattolo, the p11 rebuild),
plus one small prop:
  Scoiattolo  the squirrel. Each wing is cloth from its arm to its flank. While it stands the cloth hangs half folded;
              when the arms go up it pulls out into a flat screen with a HOP! poster. Skin weights do that alone: the open
              screen is designed first, and the standing shape is solved back from it (wing_grid)
  Popcorn     follows Head. Eight kernels blown out of its stuffed cheeks, only while it hangs in the air
HOP! from bones: "tuck" (a short wind-up), "leap" (a star jump, both screens open, jaw open), "land", then back to rest.

The head and the torso are sculpted spheres, reduced, with the dense shape's normals. The 1024 texture is painted here
with numpy from rays at those surfaces. Shares its geometry and map helpers with lowpoly_volpe.py.

Headless:  run-blender-own.ps1 -Script lowpoly_scoiattolo.py -Job '{...}'   (job.json next to this file)
job.json: {"version": "v01", "out": <dir>, "export": true, "render": true, "engine": "cycles" | "workbench",
           "res": 1000, "samples": 40, "threads": 3, "views": ["card", "34", "front", "side", "back34"],
           "poses": ["tuck", "leap", "sit"], "scoiattolo": {<knob>: value, ...}}
Renders on the CPU at below-normal priority. Refuses to overwrite a saved .blend.
"""
import bpy, bmesh, math, os, sys, json, time, random
import numpy as np
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import lowpoly_pellicano as LP
import lowpoly_volpe as V
import lowpoly_rare as R
from lowpoly_rare import M, fill, blend, hexrgb, smooth01, ramp, poly_dist, fur, smoothstep
from lowpoly_volpe import new_bm, quad, zig, seg3, poly_sd

D2R = math.pi / 180.0
NAME = "Scoiattolo"
MODEL = "HopHopScoiattolo"
try:
    KNOBS = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig")).get("scoiattolo", {})
except Exception:
    KNOBS = {}


def knob(name, default):
    v = KNOBS.get(name, default)
    return tuple(v) if isinstance(default, tuple) else v


# ------------------------------------------------------------------ the head grows about its pivot, as on the card
HS = knob("head_scale", 1.15)
PH, HT = Vector((0.0, -0.1, 3.15)), Vector(knob("head_shift", (0.0, 0.0, 0.0)))
HM = Matrix.Translation(PH + HT) @ Matrix.Scale(HS, 4) @ Matrix.Translation(-PH)       # concept head -> game
HMI = HM.inverted()
HINGE_C = Vector((0.0, -0.5, 3.42))            # the jaw's hinge, concept head units


def hp(p):
    return HM @ Vector(p)


def r4(v):
    return tuple(round(c, 4) for c in v)


ARM_S = Vector(knob("shoulder", (0.66, -0.04, 2.64)))
BONES = [
    ("Root", None, (0.0, 0.0, 0.0)),
    ("Hips", "Root", (0.0, 0.0, 1.4)),
    ("Spine", "Hips", (0.0, 0.0, 2.0)),
    ("Neck", "Spine", (0.0, -0.05, 3.0)),
    ("Head", "Neck", r4(PH + HT)),
    ("Mouth", "Head", r4(hp(HINGE_C))),
    ("LeftArm", "Spine", r4(ARM_S)),
    ("RightArm", "Spine", r4((-ARM_S.x, ARM_S.y, ARM_S.z))),
    ("LeftLeg", "Hips", (0.45, 0.05, 1.3)),
    ("RightLeg", "Hips", (-0.45, 0.05, 1.3)),
    ("Tail", "Hips", (0.0, 0.55, 1.5)),
]
BONE_LEN = 0.4
PIV = {n: Vector(p) for n, _, p in BONES}

# ------------------------------------------------------------------ shapes (Blender: +x its left, -y its front, z up)
HC, HR, HPOW = Vector((0.0, -0.1, 4.0)), (1.05, 0.92, 0.92), 2.5
HEAD_LOBES = [((0.0, -0.955, -0.295), knob("muzzle", 0.17), (17.0, 13.0, 16.0), 2.0)]     # a small muzzle
for _s in (1, -1):
    HEAD_LOBES += [((0.74 * _s, -0.6, -0.36), knob("cheek", 0.45), knob("cheek_w", 23.0), 2.0)]      # stuffed cheeks
TC, TR, TPOW = Vector((0.0, 0.04, 2.12)), knob("torso_r", (0.78, 0.68, 0.95)), 2.25
TORSO_LOBES = [((0.0, -0.35, -0.8), 0.08, 45.0, 2.0)]
JAW_C, JAW_R, JAW_TILT = Vector(knob("jaw_c", (0.0, -0.7, 3.27))), knob("jaw_r", (0.27, 0.3, 0.13)), knob("jaw_tilt", -14.0)
JAW_M = Matrix.Translation(JAW_C) @ Matrix.Rotation(JAW_TILT * D2R, 4, "X")
JAW_MI = np.array(JAW_M.inverted())
EYE_C, EYE_R, EYE_ASP = knob("eye_c", (0.49, -0.9, 4.24)), knob("eye_r", 0.465), 1.13
EYE_D, EYE_YAW = knob("eye_d", 0.28), knob("eye_yaw", 18.0)
EAR_PTS = [(-0.17, 0.0), (0.17, 0.0), (0.29, 0.27), (0.265, 0.56), (0.145, 0.84), (0.0, 0.97), (-0.145, 0.84), (-0.265, 0.56),
           (-0.29, 0.27)]
EAR_AT, EAR_TILT, EAR_LEAN = knob("ear_at", (0.62, -0.02, 4.64)), knob("ear_tilt", 14.0), -4.0
SCARF_C, SCARF_R, SCARF_T = (0.0, -0.05, 3.0), (0.66, 0.6), 0.17
# behind the head and off to its left, far enough for the sway of a walk; the tip curls over like a wave
TAIL_P = [tuple(p) for p in knob("tail_p", ((0.0, 0.4, 1.62), (0.05, 1.0, 1.36), (0.22, 1.58, 1.56), (0.42, 1.96, 2.2), (0.6, 2.04, 3.0),
                                            (0.78, 1.9, 3.8), (1.02, 1.74, 4.54), (1.42, 1.7, 5.1), (1.95, 1.8, 5.26), (2.34, 1.94, 4.86)))]
TAIL_R = list(knob("tail_r", (0.26, 0.42, 0.6, 0.75, 0.82, 0.8, 0.71, 0.56, 0.34, 0.015)))
TAIL_TIP = knob("tail_tip", 0.8)
TAIL_SEAM = (-0.7, -0.7, 0.0)
TAIL_STRIPE = knob("tail_stripe", 0.17)        # half the width of the cream inner side, in turns round the brush (0 = none)
LEG_P = [(0.38, 0.06, 1.48), (0.45, 0.0, 1.12), (0.47, 0.02, 0.76), (0.47, 0.1, 0.43), (0.47, 0.03, 0.15)]
LEG_R = [0.3, 0.41, 0.36, 0.2, 0.16]

# ------------------------------------------------------------------ arms and wings
REST_A, GLIDE_A = knob("rest_a", 45.0), knob("glide_a", 10.0)     # below and above the horizon, degrees
ARM_L = knob("arm_len", 1.5)                                      # shoulder to wrist
WB = knob("wing_hold", 0.5)                                       # how much of the arm's turn the outer bottom corner takes
WING_A0 = knob("wing_start", 0.06)                                # the cloth starts this far along the arm
WING_BOT = (knob("wing_in", (0.7, 1.28)), knob("wing_out", (2.26, 1.33)))   # the open screen's lower corners (x, z)
WING_Y, WING_BILLOW, WING_T = 0.07, knob("billow", 0.16), 0.05
WING_N = (4, 4)
WING_HID = knob("wing_hid", 0.15)                                 # this much of the cloth sits behind the body: the picture starts after it

# Key poses in the words of the game's Logic/CreaturePose: (pitch, yaw, roll) in degrees and a lift in studs, each joint's
# Transform = CFrame.new(0, lift, 0) * CFrame.Angles(pitch, yaw, roll) in model axes. HOP! is "tuck", "leap", "land";
# "tada" is the leap without leaving the floor; "sit" is the game's seat pose with the arms a little out, so the paws lie on
# the armrests (rolled in, they sink into them) and HOP! shows; "munch" is the same while it chews, nodding 3 degrees. "carry" holds a snack on
# each paw, clear of its cheeks, its legs, the armrests and the guest next to it; "sit_carry" is that in a seat. The rest are
# the game's own walk and look-around at their widest, only to test the model against them. The leap leans back, so both
# posters face a player's camera above it. The jaw is a lower one: it opens with a negative pitch.
OPEN, SIT_A, CARRY = REST_A + GLIDE_A, knob("sit_a", 15.0), knob("carry", (45.0, 10.0))          # carry: forward, then out
POSES = {
    "tuck": {"Hips": (-13, 0, 0), "Head": (-6, 0, 0), "LeftArm": (-12, 0, 11), "RightArm": (-12, 0, -11), "LeftLeg": (13, 0, 0),
             "RightLeg": (13, 0, 0), "Tail": (8, 0, 0)},
    "leap": {"Hips": (12, 0, 0), "Head": (3, 0, 0), "Mouth": (-30, 0, 0), "LeftArm": (0, 0, -OPEN), "RightArm": (0, 0, OPEN),
             "LeftLeg": (-14, 0, -20), "RightLeg": (16, 0, 20), "Tail": (14, 0, 0)},
    "land": {"Hips": (-8, 0, 0), "Head": (2, 0, 0), "Mouth": (-10, 0, 0), "LeftArm": (0, 0, -30), "RightArm": (0, 0, 30),
             "LeftLeg": (8, 0, 0), "RightLeg": (8, 0, 0), "Tail": (12, 0, 0)},
    "tada": {"Head": (3, 0, 0), "Mouth": (-30, 0, 0), "LeftArm": (0, 0, -OPEN), "RightArm": (0, 0, OPEN)},
    "sit": {"Hips": (5.7, 0, 0), "Neck": (-8.6, 0, 0), "Head": (6.9, 0, 0), "LeftArm": (0, 0, -SIT_A), "RightArm": (0, 0, SIT_A),
            "LeftLeg": (77.3, 6.9, 0), "RightLeg": (77.3, -6.9, 0)},
    "munch": {"Hips": (5.7, 0, 0), "Neck": (-8.6, 0, 0), "Head": (3.9, 0, 0), "Mouth": (-10, 0, 0), "LeftArm": (0, 0, -SIT_A),
              "RightArm": (0, 0, SIT_A), "LeftLeg": (77.3, 6.9, 0), "RightLeg": (77.3, -6.9, 0)},
    "carry": {"LeftArm": (0, -CARRY[0], -CARRY[1]), "RightArm": (0, CARRY[0], CARRY[1])},
    "sit_carry": {"Hips": (5.7, 0, 0), "Neck": (-8.6, 0, 0), "Head": (6.9, 0, 0), "LeftArm": (0, -CARRY[0], -CARRY[1]),
                  "RightArm": (0, CARRY[0], CARRY[1]), "LeftLeg": (77.3, 6.9, 0), "RightLeg": (77.3, -6.9, 0)},
    "walk_a": {"Hips": (0, 0, 8), "Spine": (-4.6, 0, -4), "LeftLeg": (25.8, 0, 0), "RightLeg": (-25.8, 0, 0), "LeftArm": (0, 0, -18.3),
               "RightArm": (0, 0, 18.3), "Tail": (0, 20, 0)},
    "walk_b": {"Hips": (0, 0, -8), "Spine": (-4.6, 0, 4), "LeftLeg": (-25.8, 0, 0), "RightLeg": (25.8, 0, 0), "LeftArm": (0, 0, -12.6),
               "RightArm": (0, 0, 12.6), "Tail": (0, -20, 0)},
    # "tada" while it walks in: the arms held at their pose, or that much higher if the walk's flap is added on top
    "strut_a": {"Hips": (0, 0, 8), "Spine": (-4.6, 0, -4), "Head": (3, 0, 0), "Mouth": (-30, 0, 0), "LeftLeg": (25.8, 0, 0), "RightLeg": (-25.8, 0, 0),
                "LeftArm": (0, 0, -OPEN), "RightArm": (0, 0, OPEN), "Tail": (0, 20, 0)},
    "strut_b": {"Hips": (0, 0, -8), "Spine": (-4.6, 0, 4), "Head": (3, 0, 0), "Mouth": (-30, 0, 0), "LeftLeg": (-25.8, 0, 0), "RightLeg": (25.8, 0, 0),
                "LeftArm": (0, 0, -OPEN - 18.3), "RightArm": (0, 0, OPEN + 18.3), "Tail": (0, -20, 0)},
    "look_l": {"Head": (0, 23, 0), "Tail": (0, -10, 0)},
    "look_r": {"Head": (0, -23, 0), "Tail": (0, 10, 0)},
}
POSES.update({k: {b: tuple(v) for b, v in p.items()} for k, p in KNOBS.get("poses", {}).items()})
LIFT = {"leap": knob("lift", 1.5)}
PALM = knob("palm", (1.989, -0.04, 1.684))                        # where a snack stands, at rest: carried, it is on top of the left paw

# ------------------------------------------------------------------ colours: a step browner than the fox
SWATCHES = [
    ("FUR", "#B5602A"), ("FURD", "#54281A"), ("CREAM", "#FFE9CF"), ("TOOTH", "#FFFDF5"), ("SCARF", "#2FB6FF"),
    ("SCARFD", "#1483CC"), ("BORDER", "#1C1C21"), ("SCREEN", "#F9F9F4"), ("METAL", "#AEB6C2"), ("MOUTH", "#4A1420"),
    ("TONGUE", "#FF6F8E"), ("LASH", "#3A1B12"), ("WHITE", "#FFFFFF"),
]
C = dict(SWATCHES)
STRIPS = [
    ("CREAMG", [(0.0, "#DDB88F"), (0.45, "#FBDDBB"), (1.0, "#FFF1DF")]),
    ("TUFTG", [(0.0, "#8A4423"), (0.35, "#5E2C1A"), (1.0, "#3A190F")]),
    ("METALG", [(0.0, "#5F6673"), (0.45, "#A9B1BD"), (0.8, "#E3E8EF"), (1.0, "#FFFFFF")]),
    ("NOSEG", [(0.0, "#3E121C"), (0.6, "#7A2E3A"), (1.0, "#D08A96")]),
    ("TONGUEG", [(0.0, "#E2506F"), (1.0, "#FF90A8")]),
    ("SCARFG", [(0.0, "#1277BE"), (0.5, "#2FB6FF"), (1.0, "#86DAFF")]),
    ("TOOTHG", [(0.0, "#FFFFFF"), (0.7, "#FFFBEF"), (1.0, "#E3D3B4")]),
]
FUR_STOPS = [(0.3, "#8C4722"), (1.6, "#A85628"), (3.0, "#B8642D"), (4.6, "#C97838"), (5.8, "#D68A48")]
SIZES = {
    "head_front": (470, 338), "head_side": (330, 276), "head_back": (212, 152), "torso_front": (200, 238),
    "torso_back": (150, 178), "tail": (250, 330), "ear_front": (104, 176), "ear_back": (74, 124), "eye": (150, 150),
    "limb_arm": (92, 150), "limb_leg": (112, 150), "scarf": (300, 44), "scarf_end": (60, 176), "screen": (264, 252),
    "mouth": (64, 64), "pop_a": (48, 48), "pop_b": (48, 48), "pop_c": (48, 48),
}
STRIP_W, STRIP_H = 22, 150
LAYOUT = {
    "size": 1024, "names": [n for n, _ in SWATCHES],
    "swatch": {"x": 0, "y": 0, "cell": 32, "cols": 32},
    "strips": {"x": 0, "y": 0, "w": STRIP_W, "h": STRIP_H, "margin": 6, "list": [{"name": n} for n, _ in STRIPS]},
}
_P = V.pack(dict(SIZES, _strips=(STRIP_W * len(STRIPS), STRIP_H)))
LAYOUT["strips"]["x"], LAYOUT["strips"]["y"] = _P["_strips"]["x"], _P["_strips"]["y"]
LAYOUT.update({k: v for k, v in _P.items() if k != "_strips"})


# ================================================================== the sculpted shapes
def shape_r(d, radii, lobes, power):
    """Radius along unit direction d: a soft box pushed out by smooth lobes (glowup.py sculpt_r)."""
    r = (abs(d.x / radii[0]) ** power + abs(d.y / radii[1]) ** power + abs(d.z / radii[2]) ** power) ** (-1.0 / power)
    for lb in lobes:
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


HEAD_L, TORSO_L = V.sculpt_dirs(HEAD_LOBES), V.sculpt_dirs(TORSO_LOBES)


def on_head(p, lift=0.0):
    d = (Vector(p) - HC).normalized()
    return HC + d * (shape_r(d, HR, HEAD_L, HPOW) + lift)


def dense(name, c, radii, lobes, power, nu=112, nv=72):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=nu, v_segments=nv, radius=1.0)
    for v in bm.verts:
        d = v.co.normalized()
        v.co = c + d * shape_r(d, radii, lobes, power)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    R.symmetrize(me)
    return me


# ================================================================== paint
def coat(X, Y, Z, seed=5):
    """The chestnut coat: lighter towards the top, combed strands."""
    f = fur(X + 0.6 * Y, Z, seed=seed, streak=3.2, freq=8.0)
    return ramp(Z, FUR_STOPS) * (1.0 + 0.07 * f)[..., None]


def local_of(Mi, X, Y, Z):
    return [Mi[i][0] * X + Mi[i][1] * Y + Mi[i][2] * Z + Mi[i][3] for i in range(3)]


def eye_frame(s):
    """The eye's frame in concept head units (faces -Y in its own axes, taller than wide)."""
    return M((EYE_C[0] * s, EYE_C[1], EYE_C[2]), (0.0, 0.0, EYE_YAW * s), (1.0, 1.0, EYE_ASP))


EYE_MI = {s: np.array(eye_frame(s).inverted()) for s in (1, -1)}
LIP_Z = knob("lip_z", 3.53)


def head_field(X, Y, Z, view, px):
    """The face, in concept head units, from the surface position alone, so the three maps agree."""
    zw = (Z - PH.z) * HS + PH.z + HT.z
    col = coat(X, Y, zw)
    py, pz, ax = Y - HC.y, Z - HC.z, np.abs(X)
    # cream muzzle, stuffed cheeks and chin, with a furry edge on the cheeks
    zl = 0.0 - 0.1 * smooth01(0.12, 0.42, ax) + 0.17 * smooth01(0.55, 0.85, ax) + 0.05 * smooth01(0.9, 1.2, ax)
    zl = zl + 0.05 * smooth01(0.62, 0.85, ax) * zig(3.8 * ax - 3.0 * py)
    m = 1.0 - smooth01(-0.02, 0.02, pz - zl)
    yb = -0.26 + 0.09 * zig(4.4 * pz + 0.2)
    m = m * (1.0 - smooth01(-0.025, 0.025, py - yb))
    cream = np.empty(X.shape + (3,), np.float32)
    cream[...] = hexrgb(C["CREAM"])
    cream *= (0.84 + 0.16 * smooth01(-0.95, -0.4, pz))[..., None]
    col = col * (1.0 - m[..., None]) + cream * m[..., None]
    for s in (1, -1):
        # a pale ring round each eye, so the dark eyes stand off the brown fur
        P = local_of(EYE_MI[s], X, Y, Z)
        k = np.hypot(np.hypot(P[0], P[2]) / EYE_R, np.minimum(P[1], 0.0) / EYE_D)        # 1 on the line where the eyeball leaves the face
        near = (P[1] < 0.35)
        fill(col, (k - 1.24) * EYE_R, "#F8DDBC", near * 0.95, soft=0.04)
        fill(col, (k - 1.05) * EYE_R, C["LASH"], near * 0.9, soft=0.02)
        # rosy, overstuffed cheeks
        b = on_head((0.98 * s, -0.86, 3.6))
        d = np.sqrt((X - b.x) ** 2 + (Y - b.y) ** 2 + (Z - b.z) ** 2)
        blend(col, (1.0 - smooth01(0.08, 0.34, d)) * 0.42, "#FF9C8F")
    # the grin: dark under the lip line, and a cheeky corner on its left
    low = Y < HC.y - 0.35
    grin = np.maximum((np.hypot(X / 0.31, (Z - LIP_Z) / 0.3) - 1.0) * 0.3, Z - (LIP_Z + 0.03 - 0.12 * np.abs(X)))
    fill(col, grin, C["MOUTH"], low * 1.0, soft=0.012)
    K = local_of(JAW_MI, X, Y, Z)
    kj = np.sqrt((K[0] / JAW_R[0]) ** 2 + (K[1] / JAW_R[1]) ** 2 + (K[2] / JAW_R[2]) ** 2)
    fill(col, (kj - 0.97) * 0.15, C["MOUTH"], low * 1.0, soft=0.01)
    for a, b in list(zip(SMIRK, SMIRK[1:])) + list(zip(SMIRK_R, SMIRK_R[1:])) + [(LIP_A, LIP_B)]:
        fill(col, seg3(X, Y, Z, a, b) - 0.017, C["LASH"], 0.95, soft=0.012)
    col *= (0.82 + 0.18 * smooth01(-0.88, -0.55, pz))[..., None]
    return col


SMIRK = [on_head(p) for p in ((0.0, -1.2, LIP_Z + 0.03), (0.16, -1.1, LIP_Z - 0.005), (0.33, -1.05, LIP_Z + 0.03), (0.44, -1.0, LIP_Z + 0.13))]
SMIRK_R = [on_head(p) for p in ((0.0, -1.2, LIP_Z + 0.03), (-0.16, -1.1, LIP_Z - 0.005), (-0.31, -1.05, LIP_Z + 0.02), (-0.38, -1.0, LIP_Z + 0.07))]
LIP_A, LIP_B = on_head((0.0, -1.2, 3.72)), on_head((0.0, -1.2, LIP_Z + 0.03))


def torso_field(X, Y, Z, view, px):
    col = coat(X, Y, Z, seed=11)
    if view == "front":
        cx, cz, rx, rz = 0.0, 2.02, 0.5, 0.74
        ang = np.arctan2((Z - cz) / rz, X / rx)
        rr = np.sqrt((X / rx) ** 2 + ((Z - cz) / rz) ** 2)
        edge = 1.0 + 0.055 * zig(ang * 26.0 / (2 * math.pi))
        m = (1.0 - smooth01(-0.02, 0.02, (rr - edge) * 0.5)) * (1.0 - smooth01(-0.2, -0.05, Y))
        cream = np.empty(X.shape + (3,), np.float32)
        cream[...] = hexrgb(C["CREAM"])
        cream *= (0.88 + 0.12 * smooth01(1.3, 2.2, Z) + 0.02 * fur(X, Z, seed=3, streak=3.0, freq=7.0))[..., None]
        col = col * (1.0 - m[..., None]) + cream * m[..., None]
    col *= (0.72 + 0.28 * smooth01(0.02, 0.42, 3.12 - Z))[..., None]              # the scarf's shadow
    col *= (0.86 + 0.14 * smooth01(1.1, 1.5, Z))[..., None]                      # between the legs
    return col


def tail_path():
    """The brush's spine and its radii: a smooth curve through TAIL_P, with extra rings only where it bends most."""
    n_per = [1, 1, 2, 1, 1, 1, 2, 2, 2]
    dp, P, rad = R.catmull(TAIL_P, 2), [], []
    for i in range(len(dp)):
        if i % 2 == 0 or n_per[i // 2] == 2:
            P.append(Vector(dp[i]))
            rad.append(TAIL_R[i // 2] if i % 2 == 0 else (TAIL_R[i // 2] + TAIL_R[i // 2 + 1]) / 2.0 + 0.025)
    return P, rad


def tail_front():
    """Where the side that looks forward lies on the texture (u, in turns), ring by ring along v: the same frames as bm_tube_uv."""
    P, _ = tail_path()
    L, us, prev = [0.0], [], Vector(TAIL_SEAM)
    for a, b in zip(P, P[1:]):
        L.append(L[-1] + (b - a).length)
    for i in range(len(P)):
        d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        u = (prev - d * prev.dot(d)).normalized()
        prev, w = u, d.cross(u)
        front = Vector((0.0, -1.0, 0.0)) if d.z > 0.0 else Vector((0.0, 0.0, 1.0))
        us.append(math.atan2(front.dot(w), front.dot(u)) / (2 * math.pi))
    return [x / L[-1] for x in L], [float(c) for c in np.unwrap(np.array(us) * 2 * math.pi) / (2 * math.pi)]


TAIL_V, TAIL_FRONT = tail_front()


def tail_field(U, V_, w, h):
    """Layered fur up the brush, a dark band, then a cream tip."""
    f = fur(U * 4.6, V_ * 4.8, seed=21, streak=5.0, freq=5.0)
    col = ramp(V_, [(0.0, "#8C4722"), (0.3, "#A85628"), (0.7, "#C97838")]) * (1.0 + 0.08 * f)[..., None]
    du = np.abs(np.mod(U - np.interp(V_, TAIL_V, TAIL_FRONT) + 0.5, 1.0) - 0.5)         # turns away from its inner side
    for k, v0 in enumerate((0.16, 0.29, 0.42, 0.55)):
        e = V_ - (v0 + 0.032 * zig(U * 6.0 + 0.5 * (k % 2)) + 0.01 * zig(U * 17.0))
        blend(col, (1.0 - smooth01(0.0, 0.075, e)) * (e > 0) * 0.42, "#6E3318")          # each layer shades the next
        blend(col, (1.0 - smooth01(0.0, 0.02, -e)) * (e <= 0) * 0.3, "#E7A566")            # and catches light at its tips
    d = V_ - (TAIL_TIP + 0.05 * zig(U * 6.0) + 0.016 * zig(U * 17.0 + 0.3))
    blend(col, (1.0 - smooth01(0.0, 0.09, -d)) * 0.55, "#5E2C1A")
    tip = ramp(V_, [(TAIL_TIP - 0.05, "#F1D3AE"), (TAIL_TIP + 0.12, C["CREAM"]), (1.0, "#FFF6EA")]) * (1.0 + 0.03 * f)[..., None]
    m = smooth01(-0.006, 0.006, d)
    if TAIL_STRIPE > 0:
        half = TAIL_STRIPE * smooth01(0.2, 0.62, V_) * (1.0 + 0.6 * smooth01(TAIL_TIP - 0.12, TAIL_TIP + 0.04, V_))
        s = half + 0.022 * zig(V_ * 15.0) * smooth01(0.2, 0.4, V_) - du                       # a furry edge
        blend(col, (1.0 - smooth01(0.0, 0.05, -s)) * 0.45, "#6E3318")
        inner = ramp(V_, [(0.25, "#E8BE92"), (0.5, "#F6D9B6"), (0.8, C["CREAM"])]) * (1.0 + 0.04 * f)[..., None]
        ms = smooth01(-0.006, 0.006, s)
        col = col * (1.0 - ms[..., None]) + inner * ms[..., None]
    return col * (1.0 - m[..., None]) + tip * m[..., None]


def leg_field(U, V_, w, h):
    f = fur(U * 1.2, V_ * 1.6, seed=31, streak=4.0, freq=9.0)
    col = ramp(V_, [(0.1, "#94491F"), (0.6, "#AC5929"), (1.0, "#B2602B")]) * (1.0 + 0.06 * f)[..., None]
    cream = ramp(V_, [(0.0, "#F3D3AE"), (0.3, C["CREAM"])]) * (1.0 + 0.03 * f)[..., None]
    m = 1.0 - smooth01(-0.008, 0.008, V_ - (0.24 + 0.045 * zig(U * 6.0)))
    return col * (1.0 - m[..., None]) + cream * m[..., None]


def arm_field(U, V_, w, h):
    """V = 1 at the shoulder. Two straps hold the roller, and the glove of cream fur starts at the wrist."""
    f = fur(U * 1.0, V_ * 1.6, seed=33, streak=4.0, freq=9.0)
    col = ramp(V_, [(0.0, "#C0702F"), (1.0, "#B2602B")]) * (1.0 + 0.06 * f)[..., None]
    cream = np.empty(U.shape + (3,), np.float32)
    cream[...] = hexrgb(C["CREAM"])
    m = 1.0 - smooth01(-0.008, 0.008, V_ - (0.1 + 0.035 * zig(U * 5.0)))
    col = col * (1.0 - m[..., None]) + cream * m[..., None]
    for v0 in (0.68, 0.3):
        fill(col, np.abs(V_ - v0) - 0.032, C["BORDER"], 1.0, soft=0.012)
    return col


def eye_field(U, V_, w, h):
    """Giant night eyes: near black, lit from below, and the big glint is a little cinema screen."""
    X, Z = V.eye_xy(U, V_)
    px = 2.1 / w
    col = ramp(Z, [(-1.0, "#3B2C78"), (-0.4, "#1F1644"), (0.15, "#110B24"), (1.0, "#0A0716")])
    fill(col, np.hypot(X * 0.85, Z + 1.0) - 0.45, "#8D79EA", 0.85, soft=0.55)
    c, s = math.cos(-10 * D2R), math.sin(-10 * D2R)
    gx, gz = X + 0.33, Z - 0.36
    gx, gz = c * gx + s * gz, -s * gx + c * gz
    qx, qz = np.abs(gx) - 0.12, np.abs(gz) - 0.13
    rr = np.hypot(np.maximum(qx, 0.0), np.maximum(qz, 0.0)) + np.minimum(np.maximum(qx, qz), 0.0) - 0.12
    fill(col, rr, "#FFFFFF", 1.0, soft=px * 1.5)
    fill(col, np.hypot(X - 0.36, Z + 0.34) - 0.125, "#FFFFFF", 1.0, soft=px * 1.5)
    fill(col, np.hypot(X - 0.3, Z - 0.44) - 0.055, "#CFC6FF", 1.0, soft=px * 1.5)
    fill(col, 0.95 - np.hypot(X, Z), "#07050F", 0.8, soft=0.07)
    return col


EAR_W, EAR_H0, EAR_H1 = 0.32, -0.03, 1.0


def ear_field(front):
    def fn(U, V_, w, h):
        X, Z = (U - 0.5) * 2 * EAR_W, EAR_H0 + V_ * (EAR_H1 - EAR_H0)
        f = fur(X, Z, seed=41, streak=4.0, freq=10.0)
        col = ramp(Z, [(0.0, "#A85628"), (0.6, "#C97838"), (0.86, "#8A4423"), (0.97, "#5E2C1A")]) * (1.0 + 0.06 * f)[..., None]
        if front:
            d = poly_sd(X, Z, [(x * 0.68, 0.45 + (z - 0.45) * 0.7) for x, z in EAR_PTS])
            fill(col, d, "#F6CFA9", 1.0, soft=0.03)
            fill(col, d + 0.05, "#FFE9CF", 1.0, soft=0.06)
            fill(col, np.hypot(X / 0.09, (Z - 0.36) / 0.24) * 0.1 - 0.1, "#E9967F", 0.75, soft=0.12)
        return col
    return fn


def scarf_field(U, V_, w, h):
    """Twisted cloth: folds running round the ring on a slant."""
    ph = U * 7.0 + V_ * 1.0
    k = 0.5 + 0.5 * np.sin(2 * math.pi * ph) * 0.8 + 0.1 * np.sin(2 * math.pi * (ph * 2.3 + 0.2))
    return ramp(k, [(0.0, "#1277BE"), (0.45, "#29A9F2"), (0.8, "#45C0FF"), (1.0, "#8ADCFF")])


def scarf_end_field(U, V_, w, h):
    k = 0.5 + 0.35 * np.sin(2 * math.pi * (U * 2.0 + 0.15 * np.sin(V_ * 9.0)))
    col = ramp(k, [(0.0, "#1277BE"), (0.45, "#29A9F2"), (0.8, "#45C0FF"), (1.0, "#8ADCFF")])
    for v0 in (0.2, 0.31):
        fill(col, np.abs(V_ - v0) - 0.025, "#FFFFFF", 1.0, soft=0.012)
    fringe = (V_ < 0.1) & (np.mod(U * 5.0, 1.0) < 0.3)
    col[fringe] = col[fringe] * 0.5
    return col


# ---- the film poster on the wing
SCR_W, SCR_H = 1.52, 1.42                     # studs, open


def hop_dist(X, Z, h):
    """Distance to the strokes of HOP!, centred at the origin, letters h tall, each one tipped a little."""
    W = {"H": 0.52, "O": 0.66, "P": 0.46, "!": 0.0}
    gap = 0.42
    x, d = -(sum(W.values()) + 3 * gap) / 2.0, None
    for k, ch in enumerate("HOP!"):
        w = W[ch]
        ang, up = (7.0, -5.0, 6.0, -8.0)[k] * D2R, (0.02, -0.05, 0.03, 0.0)[k]
        lx, lz = X / h - (x + w / 2.0), Z / h - up
        c, s = math.cos(ang), math.sin(ang)
        px, pz = c * lx + s * lz, -s * lx + c * lz
        if ch == "H":
            e = np.minimum(np.minimum(poly_dist(px, pz, [(-w / 2, -0.5), (-w / 2, 0.5)]), poly_dist(px, pz, [(w / 2, -0.5), (w / 2, 0.5)])),
                           poly_dist(px, pz, [(-w / 2, 0.0), (w / 2, 0.0)]))
        elif ch == "O":
            e = poly_dist(px, pz, R.arc_pts(0.0, 0.0, w / 2, 0.5, 0.0, 2 * math.pi, 25))
        elif ch == "P":
            e = poly_dist(px, pz, [(-w / 2, -0.5), (-w / 2, 0.5), (0.0, 0.5)] + R.arc_pts(0.0, 0.23, w / 2, 0.27, math.pi / 2, -math.pi / 2, 9)
                          + [(-w / 2, -0.04)])
        else:
            e = np.minimum(poly_dist(px, pz, [(0.0, -0.08), (0.0, 0.5)]) - 0.03 * np.clip(pz, 0.0, 0.5), np.hypot(px, pz + 0.47) - 0.01)
        d = e if d is None else np.minimum(d, e)
        x += w + gap
    return d * h


def screen_field(U, V_, w, h):
    """A cinema screen: black border with film holes, white cloth, a yellow to pink poster and a HOP! that bursts out of it."""
    X, Z = (U - 0.5) * SCR_W, (V_ - 0.5) * SCR_H
    px = SCR_W / w
    col = np.empty(U.shape + (3,), np.float32)
    col[...] = hexrgb(C["BORDER"])
    zc, hx, hz = 0.02, SCR_W / 2 - 0.075, SCR_H / 2 - 0.13
    white = np.maximum(np.abs(X) - hx, np.abs(Z - zc) - hz)
    fill(col, white, C["SCREEN"], 1.0, soft=px * 1.5)
    fill(col, -white - 0.03, "#D9DCE2", (white < 0) * 0.6, soft=0.06)                          # a soft edge to the cloth
    for z0 in (zc + hz + 0.055, zc - hz - 0.07):                                            # film holes, top and bottom
        q = np.maximum(np.abs(np.mod(X / 0.165 + 0.5, 1.0) - 0.5) * 0.165 - 0.042, np.abs(Z - z0) - 0.026)
        fill(col, q, "#F2F2EC", 1.0, soft=px * 1.5)
    poster = np.maximum(np.abs(X) - (hx - 0.035), np.abs(Z - zc) - (hz - 0.035))                  # the film: it fills the cloth
    grad = ramp((Z - zc) / hz, [(-0.85, "#FF3F7F"), (0.0, "#FF8A3C"), (0.8, "#FFE24A")])
    ang = np.arctan2(Z - zc, X)
    rays = smooth01(-0.15, 0.15, np.sin(ang * 11.0 + 0.6))
    grad = grad * (1.0 - 0.28 * rays[..., None]) + 0.28 * rays[..., None]
    mp = np.clip(0.5 - poster / (px * 1.5), 0.0, 1.0)[..., None]
    col = col * (1.0 - mp) + grad * mp
    pts = []
    for k in range(28):                                                                       # the comic burst
        a = 2 * math.pi * k / 28
        rr = 1.0 if k % 2 == 0 else 0.76
        pts.append((0.55 * rr * math.cos(a), zc + 0.44 * rr * math.sin(a)))
    d = hop_dist(X, Z - zc, 0.345)
    b = np.minimum(poly_sd(X, Z, pts), d - 0.092)                                             # H and ! reach past the burst: a white rim
    fill(col, b - 0.022, C["BORDER"], 1.0, soft=px * 1.5)                                     # of their own keeps them clear of its outline
    fill(col, b, "#FFFFFF", 1.0, soft=px * 1.5)
    fill(col, d - 0.052, C["BORDER"], 1.0, soft=px * 1.5)
    return col


def mouth_field(U, V_, w, h):
    X, Y = (U - 0.5) * 2.0, V_                                                        # V = 0 at the front of the jaw
    col = np.empty(U.shape + (3,), np.float32)
    col[...] = hexrgb(C["MOUTH"])
    fill(col, (np.hypot(X / 0.6, (Y - 0.45) / 0.36) - 1.0) * 0.36, "#D94F69", 1.0, soft=0.05)
    fill(col, 0.9 - np.hypot(X, (Y - 0.5) * 2.0), C["CREAM"], 1.0, soft=0.05)
    return col


def pop_field(hull, crease, puff, light):
    """A kernel's colour by how far out it is: the hull, the creases, the puffs."""
    return lambda U, V_, w, h: ramp(V_, [(0.05, hull), (0.3, crease), (0.62, puff), (0.95, light)])


def paint(path, head, torso):
    regions = {
        "head_front": head.region("front", head_field), "head_side": head.region("side", head_field),
        "head_back": head.region("back", head_field),
        "torso_front": torso.region("front", torso_field), "torso_back": torso.region("back", torso_field),
        "tail": tail_field, "limb_arm": arm_field, "limb_leg": leg_field, "eye": eye_field,
        "ear_front": ear_field(True), "ear_back": ear_field(False), "scarf": scarf_field, "scarf_end": scarf_end_field,
        "screen": screen_field, "mouth": mouth_field,
        "pop_a": pop_field("#D9A042", "#FFDC7E", "#FFF3CB", "#FFFFFA"), "pop_b": pop_field("#9A4C12", "#E58A26", "#FFC063", "#FFE9BC"),
        "pop_c": pop_field("#2A7FC0", "#5CC4F8", "#B4E8FF", "#F4FDFF"),
    }
    return R.paint_atlas(path, LAYOUT, SWATCHES, STRIPS, regions, NAME + "AtlasPaint")


# ================================================================== arms and wings
FLIP = Matrix.Diagonal((-1.0, 1.0, 1.0))
FLIP4 = Matrix.Diagonal((-1.0, 1.0, 1.0, 1.0))


def ray2(deg):
    return Vector((math.cos(deg * D2R), 0.0, math.sin(deg * D2R)))


D_REST, D_GLIDE = ray2(-REST_A), ray2(GLIDE_A)
UP_REST, UP_GLIDE = ray2(90.0 - REST_A), ray2(90.0 + GLIDE_A)         # square to the arm, on its upper side
ARM_TURN = R.euler(ry=-(REST_A + GLIDE_A))                             # its left arm, rest -> glide


def back_from_glide(w):
    """4 x 4: where a point held with share w by the arm must rest, so that the open pose brings it to its place."""
    Mw = Matrix.Identity(3) * (1.0 - w) + ARM_TURN * w
    return Matrix.Translation(ARM_S) @ Mw.inverted().to_4x4() @ Matrix.Translation(-ARM_S)


def wing_open(a, b):
    """The open screen: a 0..1 along the arm, b 0..1 from the arm down. Its left wing."""
    top = ARM_S + D_GLIDE * (ARM_L * (WING_A0 + (1.0 - WING_A0) * a)) - UP_GLIDE * 0.03
    (x0, z0), (x1, z1) = WING_BOT
    bot = Vector((x0 + (x1 - x0) * a, 0.0, z0 + (z1 - z0) * a))
    p = top.lerp(bot, b)
    p.y = ARM_S.y + WING_Y + 0.05 * b + WING_BILLOW * math.sin(math.pi * min(1.0, a * 0.9 + 0.05)) * math.sin(math.pi * 0.62 * b)
    return p


def wing_share(a, b):
    """How much of the arm's turn this point of the cloth takes: all along the arm, none at the flank."""
    top = smoothstep(0.0, 0.3, a)
    return top + (WB * a - top) * b ** 0.8


def torso_weights(c):
    a1 = smoothstep(1.5, 2.1, c.z)
    return R.norm_top({"Hips": 1.0 - a1, "Spine": a1}, 2)


def arm_mix(arm_bone, w, c):
    d = {k: v * (1.0 - w) for k, v in torso_weights(c).items()}
    d[arm_bone] = d.get(arm_bone, 0.0) + w
    return R.norm_top(d, 3, 0.004)


def bm_wing(at, s, arm_bone):
    """One wing, standing. Returns (bmesh, weights by position)."""
    na, nb = WING_N
    bm, uvl = new_bm()
    F, B, held = {}, {}, {}
    for i in range(na + 1):
        for j in range(nb + 1):
            a, b = i / na, j / nb
            g, w = wing_open(a, b), wing_share(a, b)
            A = back_from_glide(w)
            for off, D in ((-WING_T / 2, F), (WING_T / 2, B)):
                p = A @ (g + Vector((0.0, off, 0.0)))
                p.x *= s
                D[i, j] = bm.verts.new(p)
                held[tuple(round(c, 4) for c in p)] = arm_mix(arm_bone, w, p)
    col_at = lambda i: max(0.0, (i / na - WING_HID) / (1.0 - WING_HID))                               # the picture starts beside the body
    uvf = lambda i, j: at.region("screen", col_at(i) if s > 0 else 1.0 - col_at(i), 1.0 - j / nb)     # read from the front
    uvb = lambda i, j: at.region("screen", 1.0 - col_at(i) if s > 0 else col_at(i), 1.0 - j / nb)     # and from behind
    for i in range(na):
        for j in range(nb):
            ij = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
            quad(bm, uvl, [F[k] for k in ij], [uvf(*k) for k in ij], Vector((0, -1, 0)))
            quad(bm, uvl, [B[k] for k in ij], [uvb(*k) for k in ij], Vector((0, 1, 0)))
    e = at.swatch("BORDER")
    mid = sum((v.co for v in F.values()), Vector()) / len(F)
    rim = [(i, 0) for i in range(na)] + [(na, j) for j in range(nb)] + [(i, nb) for i in range(na, 0, -1)] + [(0, j) for j in range(nb, 0, -1)]
    for k0, k1 in zip(rim, rim[1:] + rim[:1]):
        c = (F[k0].co + F[k1].co) / 2.0 - mid
        quad(bm, uvl, (F[k0], F[k1], B[k1], B[k0]), [e] * 4, Vector((c.x, 0.0, c.z)))
    return bm, lambda c: held[tuple(round(x, 4) for x in c)]


def bm_ear(at):
    """A cupped ear: a rim, a hollow lined with cream, a rounded back."""
    bm, uvl = new_bm()
    c = Vector((0.0, 0.45))

    def ring(k, y):
        return [Vector((c.x + (x - c.x) * k, y, c.y + (z - c.y) * k)) for x, z in EAR_PTS]
    fuv = lambda p: at.region("ear_front", 0.5 + p.x / (2 * EAR_W), (p.z - EAR_H0) / (EAR_H1 - EAR_H0))
    buv = lambda p: at.region("ear_back", 0.5 - p.x / (2 * EAR_W), (p.z - EAR_H0) / (EAR_H1 - EAR_H0))
    rim, inn, bk = ring(1.0, 0.0), ring(0.74, -0.075), ring(0.66, 0.13)
    cf, cb = Vector((0.0, 0.035, 0.42)), Vector((0.0, 0.17, 0.42))
    vr, vi, vb = [[bm.verts.new(p) for p in r] for r in (rim, inn, bk)]
    vcf, vcb = bm.verts.new(cf), bm.verts.new(cb)
    n = len(EAR_PTS)
    for k in range(n):
        q = (k + 1) % n
        o = (rim[k] + rim[q]) / 2.0 - Vector((0.0, 0.0, 0.45))
        quad(bm, uvl, (vr[k], vr[q], vi[q], vi[k]), [fuv(p) for p in (rim[k], rim[q], inn[q], inn[k])], o + Vector((0, -0.3, 0)))
        quad(bm, uvl, (vi[k], vi[q], vcf), [fuv(p) for p in (inn[k], inn[q], cf)], Vector((0, -1, 0)))
        quad(bm, uvl, (vr[k], vr[q], vb[q], vb[k]), [buv(p) for p in (rim[k], rim[q], bk[q], bk[k])], o + Vector((0, 0.3, 0)))
        quad(bm, uvl, (vb[k], vb[q], vcb), [buv(p) for p in (bk[k], bk[q], cb)], Vector((0, 1, 0)))
    return bm


def bm_spike(base, tip, half, flat=0.6):
    """A four-sided tuft of hair, open at the base."""
    bm = bmesh.new()
    base, tip = Vector(base), Vector(tip)
    d = (tip - base).normalized()
    u = d.cross(Vector((0, 1, 0))).normalized()
    w = u.cross(d)
    vs = [bm.verts.new(base + u * half * math.cos(a) + w * half * flat * math.sin(a)) for a in (0, math.pi / 2, math.pi, 1.5 * math.pi)]
    t = bm.verts.new(tip)
    for k in range(4):
        f = bm.faces.new((vs[k], vs[(k + 1) % 4], t))
        f.normal_update()
        if f.normal.dot((vs[k].co + vs[(k + 1) % 4].co) / 2 - base) < 0:
            f.normal_flip()
    return bm


def bm_finger(r0, r1, ln):
    """A stubby finger along +Z: a tube that swells towards a blunt tip, open where it leaves the palm."""
    bm = bmesh.new()
    rings = [[bm.verts.new((r * math.cos(2 * math.pi * k / 5), r * math.sin(2 * math.pi * k / 5), z)) for k in range(5)]
             for r, z in ((r0, 0.0), (r1, 0.66 * ln))]
    tip = bm.verts.new((0.0, 0.0, ln))
    for k in range(5):
        k2 = (k + 1) % 5
        bm.faces.new((rings[0][k], rings[0][k2], rings[1][k2], rings[1][k]))
        bm.faces.new((rings[1][k], rings[1][k2], tip))
    return bm


# ================================================================== poses
def turn_of(bone, pose):
    """Each bone's own turn in a key pose, Blender axes, relative to its parent. The game's pitch turns about -X here, its
    yaw about Z and its roll about Y; CFrame.Angles turns by roll first, then yaw, then pitch."""
    a = POSES.get(pose, {}).get(bone)
    if a is None:
        return None
    return Matrix.Rotation(-a[0] * D2R, 3, "X") @ Matrix.Rotation(a[1] * D2R, 3, "Z") @ Matrix.Rotation(a[2] * D2R, 3, "Y")


POSE_BONES = ["Hips", "Spine", "Neck", "Head", "Mouth", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Tail"]


# ================================================================== the parts
def build_parts(k, torso_surf):
    at = k.atlas
    cream = at.swatch("CREAM")
    for s, n in ((1, "Left"), (-1, "Right")):
        # legs: a round haunch that runs down to a long cream foot with three toes
        leg = n + "Leg"
        k.add("leg" + n, V.bm_tube_uv([(x * s, y, z) for x, y, z in LEG_P], LEG_R, 8,
                                      lambda u, v: at.region("limb_leg", u, 1.0 - v), (0.0, 1.0, 0.0)), ("keep",), bone=leg)
        foot = R.bm_ball((0.235, 0.42, 0.16), 8, 4)
        for v in foot.verts:
            v.co.z = max(v.co.z, -0.12)
        k.add("foot" + n, foot, ("grad", "CREAMG", -0.16, 0.16), W=M((0.48 * s, -0.17, 0.12), (0, 0, 5 * s)), bone=leg)
        for j in (-1, 0, 1):
            k.add("toe%s%d" % (n, j + 1), R.bm_ball((0.092, 0.13, 0.098), 4, 3), ("grad", "CREAMG", -0.13, 0.1),
                  W=M((0.505 * s + 0.135 * j, -0.55 + 0.05 * abs(j), 0.099)), bone=leg)
        # arms: a tube with a slight bend, a cream paw with three fingers and a thumb
        arm = n + "Arm"
        d, up = R.mir(D_REST, s), R.mir(UP_REST, s)
        S = R.mir(ARM_S, s)
        H = S + d * (ARM_L + 0.1)
        pts = [S - Vector((0.3 * s, -0.02, -0.02)), S + up * 0.02, S + d * (ARM_L * 0.32) - up * 0.015, S + d * (ARM_L * 0.68) - up * 0.015,
               S + d * ARM_L]
        k.add("arm" + n, V.bm_tube_uv(pts, [0.17, 0.2, 0.175, 0.15, 0.135], 7, lambda u, v: at.region("limb_arm", u, 1.0 - v),
                                      (0.0, 1.0, 0.0)), ("keep",), bone=arm)
        k.add("palm" + n, R.bm_ball((0.17, 0.125, 0.185), 7, 4), ("solid", "CREAM"), W=R.frame(d, up, H), bone=arm)
        for j, (ang, ln) in enumerate(((-36.0, 0.125), (-3.0, 0.14), (30.0, 0.13))):
            f = (d * math.cos(ang * D2R) + up * math.sin(ang * D2R)).normalized()
            k.add("finger%s%d" % (n, j), bm_finger(0.06, 0.077, 0.1 + 1.6 * ln), ("solid", "CREAM"), W=R.frame(f, (0, -1, 0), H), bone=arm)
        th = (up * 0.9 + d * 0.15 + Vector((0, -0.45, 0))).normalized()
        k.add("thumb" + n, bm_finger(0.058, 0.074, 0.28), ("solid", "CREAM"), W=R.frame(th, (0, -1, 0.2), H - d * 0.04),
              bone=arm)
        # the roller of the screen, strapped along the arm
        ro = up * 0.2 + Vector((0.0, 0.07, 0.0))
        a0, a1 = S + d * 0.3 + ro, S + d * (ARM_L + 0.02) + ro
        k.add("roller" + n, V.bm_tube_uv([a0, a1], [0.085, 0.085], 6, lambda u, v: at.grad("METALG", 0.5 + 0.5 * math.cos(2 * math.pi * (u - 0.06))),
                                         up - Vector((0, 0.7, 0))), ("keep",), bone=arm)
        for e, (c0, c1) in enumerate(((a0 - d * 0.05, a0 + d * 0.07), (a1 - d * 0.07, a1 + d * 0.05))):
            k.add("cap%s%d" % (n, e), R.bm_tube_r([c0, c1], [0.116, 0.116], 5, caps=(e == 0, e == 1)), ("solid", "BORDER"), bone=arm, smooth=False)
        # the wing itself, and its pull ring
        bm, held = bm_wing(at, s, arm)
        k.add("wing" + n, bm, ("keep",), weights=held, sharp=50.0)
        w = wing_share(0.5, 1.0)
        A = back_from_glide(w)
        g = wing_open(0.5, 1.0)
        W0 = (FLIP4 if s < 0 else Matrix.Identity(4)) @ A
        hold = lambda c, w=w, arm=arm: arm_mix(arm, w, c)
        tab = LP.bm_box((0.2, 0.085, 0.13))
        ring = V.bm_torus_uv(0.105, 0.105, 0.032, 6, 3, lambda u, v: at.grad("METALG", 0.5 + 0.5 * math.cos(2 * math.pi * (v - 0.2))))
        if s < 0:
            for b_ in (tab, ring):
                bmesh.ops.reverse_faces(b_, faces=b_.faces[:])
        k.add("tab" + n, tab, ("solid", "BORDER"), W=W0 @ M(g + Vector((0, 0, -0.03))), weights=hold, smooth=False)
        k.add("ring" + n, ring, ("keep",), W=W0 @ M(g + Vector((0, 0, -0.19)), (90, 0, 0)), weights=hold)
        # giant glossy eyes
        uv_eye = lambda p, ph: at.region("eye", 0.5 + p.x / (2.1 * EYE_R), 0.5 + p.z / (2.1 * EYE_R))
        k.add("eye" + n, V.bm_eye(EYE_R, EYE_D, 100.0, 1.0, 10, 5, 0, uv_eye, None, None), ("keep",), W=HM @ eye_frame(s), bone="Head")
        # brows: one cocked, one flat
        bx, bz, ang, ln = (0.53, 4.92, 22.0, 0.54) if s > 0 else (-0.5, 4.83, -2.0, 0.52)
        bp = on_head((bx, -0.85, bz), 0.05)
        brow = LP.bm_box((ln, 0.12, 0.12))
        for v in brow.verts:
            if v.co.x * s > 0:
                v.co.z *= 0.55
        k.add("brow" + n, brow, ("solid", "FURD"), W=HM @ M(bp, (-20, -ang, 14 * s)), bone="Head", smooth=False)
        # ears with a lynx tuft
        EW = HM @ M((EAR_AT[0] * s, EAR_AT[1], EAR_AT[2]), (EAR_LEAN, EAR_TILT * s, 8.0 * s))
        k.add("ear" + n, bm_ear(at), ("keep",), W=EW, bone="Head", sharp=60.0)
        for j, (a, ln) in enumerate(((-27.0, 0.3), (0.0, 0.46), (27.0, 0.3))):
            base = Vector((0.07 * math.sin(a * D2R) * 2.0, 0.03, 0.85))
            tip = base + Vector((math.sin(a * D2R), 0.0, math.cos(a * D2R))) * ln
            k.add("tuft%s%d" % (n, j), bm_spike(base, tip, 0.085), ("grad", "TUFTG", 0.85, 1.2), W=EW, bone="Head", smooth=False)
        # buck teeth
        tp = on_head((0.082 * s, -1.2, LIP_Z - 0.03), -0.02)
        tooth = LP.bm_box((0.155, 0.085, 0.25))
        k.add("tooth" + n, tooth, ("grad", "TOOTHG", -0.125, 0.125), W=HM @ M((0.081 * s, tp.y - 0.02, LIP_Z - 0.1), (6, 0, 2 * s)), bone="Head",
              smooth=False)
    k.add("nose", R.bm_ball((0.145, 0.1, 0.1), 7, 4), ("grad", "NOSEG", -0.1, 0.1), W=HM @ M(on_head((0.0, -1.2, 3.83), 0.03)), bone="Head")
    # the jaw: a chin whose hidden top is the inside of the mouth, and the tongue out at the corner
    jaw = R.bm_ball(JAW_R, 8, 4)
    uvl = jaw.loops.layers.uv.new("UVMap")
    jaw.normal_update()
    for f in jaw.faces:
        top = f.normal.z > 0.05
        for lp in f.loops:
            q = lp.vert.co
            lp[uvl].uv = at.region("mouth", 0.5 + q.x / (2 * JAW_R[0]), 0.5 + q.y / (2 * JAW_R[1])) if top else cream
    k.add("jaw", jaw, ("keep",), W=HM @ JAW_M, bone="Mouth")
    k.add("tongue", R.bm_ball((0.105, 0.05, 0.17), 6, 4), ("grad", "TONGUEG", -0.17, 0.17), W=HM @ M(knob("tongue", (0.2, -0.99, 3.3)), (-6, -24, 16)),
          bone="Mouth")
    # the stunt scarf: a ring, a knot, a short end down its chest, a long end that always flies
    SW = M(SCARF_C, (4, 0, 0), (1.0, 1.0, 0.82))
    k.add("scarf", V.bm_torus_uv(SCARF_R[0], SCARF_R[1], SCARF_T, 14, 5, lambda u, v: at.region("scarf", u, v)), ("keep",), W=SW, bone="Neck")
    k.add("knot", R.bm_ball((0.2, 0.145, 0.18), 6, 3), ("grad", "SCARFG", -0.2, 0.2), W=M((-0.3, -0.72, 2.95), (0, 0, -20)), bone="Neck")

    def band(name, P, side, width, weights=None, bone=None):
        broad = lambda sv, t, which: at.region("scarf_end", 0.5 + t, 1.0 - sv / LEN[0])
        LEN = [sum((Vector(b) - Vector(a)).length for a, b in zip(P, P[1:]))]
        bm, _ = R.bm_ribbon(P, width, 0.06, side, broad, lambda: at.swatch("SCARFD"))
        k.add(name, bm, ("keep",), smooth=False, weights=weights, bone=bone)
    P, nn = [], None
    for x, z in ((-0.33, 2.9), (-0.38, 2.6), (-0.4, 2.28)):
        p, nrm = torso_surf.surf(x, z, 0.07, True)
        P.append(p)
        nn = nrm if nn is None else nn + nrm
    band("scarf_front", P, nn, 0.27, weights=lambda c: R.norm_top({"Neck": smoothstep(2.6, 2.95, c.z), "Spine": 1.0 - smoothstep(2.6, 2.95, c.z)}, 2))
    band("scarf_fly", knob("fly", ((-0.42, 0.3, 3.04), (-0.86, 0.62, 3.26), (-1.3, 0.8, 3.16), (-1.72, 0.92, 3.36), (-2.14, 1.0, 3.58), (-2.5, 1.12, 3.5))),
         (0.1, -0.85, 0.5), 0.36, bone="Neck")
    # the brush
    P, rad = tail_path()
    brush = V.bm_tube_uv(P, rad, 9, lambda u, v: at.region("tail", u, v), TAIL_SEAM)
    bmesh.ops.remove_doubles(brush, verts=brush.verts[:], dist=0.02)
    k.add("tail", brush, ("keep",), bone="Tail")


def bm_kernel(r, atlas, key, rng):
    """A popped kernel in 30 triangles: three soft puffs that grow out of one hull, golden where they meet, light outside."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    for k, (ang, size, out) in enumerate(((90.0, 0.7, 0.42), (212.0, 0.62, 0.5), (330.0, 0.56, 0.54))):
        c = Vector((math.cos(ang * D2R) * out, rng.uniform(-0.16, 0.16), math.sin(ang * D2R) * out)) * r
        turn = R.euler(rng.uniform(-40, 40), rng.uniform(-40, 40), rng.uniform(-40, 40))
        ring = [(math.cos(2 * math.pi * i / 5), math.sin(2 * math.pi * i / 5), 0.0) for i in range(5)]
        vs = [bm.verts.new(c + turn @ Vector(d) * size * r) for d in ring + [(0.0, 0.0, 0.9), (0.0, 0.0, -0.9)]]
        for i in range(5):
            for top in (5, 6):
                f = bm.faces.new((vs[i], vs[(i + 1) % 5], vs[top]) if top == 5 else (vs[(i + 1) % 5], vs[i], vs[top]))
                for lp in f.loops:
                    lp[uvl].uv = atlas.region(key, 0.5, 0.08 + 0.87 * smoothstep(0.25, 0.95, lp.vert.co.length / r))
    return bm


# out from the cheek, back, up (concept head units), size, colour
POP_L = [(0.17, 0.0, 0.04, 1.0, "pop_a"), (0.36, 0.26, 0.52, 0.85, "pop_c"), (0.66, 0.06, 0.26, 0.92, "pop_b"), (0.62, 0.42, 0.96, 0.95, "pop_a")]
POP_R = [(0.17, 0.0, 0.06, 0.95, "pop_b"), (0.54, 0.1, 0.14, 0.95, "pop_a"), (0.32, 0.28, 0.66, 0.9, "pop_a"), (0.68, 0.4, 0.74, 0.85, "pop_c")]


def build_props(coll, atlas, mat):
    """Eight kernels in two bursts, one out of each cheek: scattered, never in a line."""
    k = R.Kit(coll, atlas, "SP_")
    rng = random.Random(1218)
    for s in (1, -1):
        c0 = on_head((1.0 * s, -0.86, 3.62), 0.06)
        for i, (x, y, z, size, key) in enumerate(POP_L if s > 0 else POP_R):
            k.add("pop%d%d" % (s > 0, i), bm_kernel(knob("pop_r", 0.235) * size, atlas, key, rng), ("keep",),
                  W=HM @ M(c0 + Vector((s * x, y, z)), [rng.uniform(-50, 50) for _ in range(3)]), bone="Head")
    ob = R.join(k.parts, "Popcorn", mat)
    ob.vertex_groups.clear()
    return {"Popcorn": ob}


# ================================================================== assembly
def build_all(sc, coll, job, out, ver, log):
    t0 = time.time()
    hd = dense("SQ_head_dense", HC, HR, HEAD_L, HPOW)
    head_d = R.dense_shape(hd)
    hm, raw_h = R.decimate(coll, hd, job.get("head_tris", 560), "SQ_head", log)
    td = dense("SQ_torso_dense", TC, TR, TORSO_L, TPOW, 96, 60)
    torso_d = R.dense_shape(td)
    tm, raw_t = R.decimate(coll, td, job.get("torso_tris", 250), "SQ_torso", log)
    head_maps, torso_maps = V.Maps(hm, "head", side=True), V.Maps(tm, "torso")
    log.write("shapes %.1f s: head %d tris, x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f (concept units); torso %d tris, "
              "x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f\n"
              % ((time.time() - t0, len(hm.polygons)) + tuple(c for i in range(3) for c in (head_maps.lo[i], head_maps.hi[i]))
                 + (len(tm.polygons),) + tuple(c for i in range(3) for c in (torso_maps.lo[i], torso_maps.hi[i]))))
    atlas_png = paint(os.path.join(out, "%s_Atlas_%s.png" % (NAME, ver)), head_maps, torso_maps)
    json.dump(LAYOUT, open(os.path.join(out, "scoiattolo_atlas_%s.json" % ver), "w"), indent=1)
    log.write("atlas %s (%.1f s)\n" % (atlas_png, time.time() - t0))
    atlas = LP.Atlas(LAYOUT)
    log.write("head faces by map %s, torso %s\n" % (head_maps.uvs(hm, atlas), torso_maps.uvs(tm, atlas)))
    surf = R.Surface(tm)
    V.mark(hm, 2)
    V.mark(tm, 1)
    hm.transform(HM)
    belly = min(v.co.z for v in tm.vertices)
    k = R.Kit(coll, atlas, "SQ_")
    k.parts.append(V.shape_object(coll, "SQ_torso", tm, fn=torso_weights))
    k.parts.append(V.shape_object(coll, "SQ_head", hm, bone="Head"))
    build_parts(k, surf)
    log.write("parts: %s\n" % json.dumps({o.name[3:]: R.tris_of(o) for o in k.parts}))
    mat = LP.make_material(atlas_png, name=NAME + "_Atlas")
    pieces = [p for o in k.parts for p in loose(o)]
    whole = R.join(k.parts, NAME, mat)
    log.write("shading normals from the dense shapes: (mean, max) change %s deg\n" % (V.transfer_normals(
        whole, {1: torso_d + (Matrix.Identity(4),), 2: head_d + (HMI,)}),))
    props = build_props(coll, atlas, mat)
    rig = R.make_rig(coll, BONES, NAME + "_Rig", BONE_LEN)
    LP.skin(whole, rig)
    if surf.misses:
        log.write("surface lookups off the silhouette (nearest point used): %s\n" % surf.misses)
    return whole, rig, props, belly, pieces


# ================================================================== numbers
def loose(ob):
    """The loose pieces of a part, so check_poses.py can name what it finds in the exported mesh."""
    up = list(range(len(ob.data.vertices)))

    def root(i):
        while up[i] != i:
            up[i] = up[up[i]]
            i = up[i]
        return i
    for e in ob.data.edges:
        up[root(e.vertices[0])] = root(e.vertices[1])
    groups = {}
    for v in ob.data.vertices:
        groups.setdefault(root(v.index), []).append(v.co)
    out = []
    for co in groups.values():
        c = ob.matrix_world @ (sum(co, Vector()) / len(co))
        out.append({"part": ob.name[3:].split(".")[0], "verts": len(co), "center": [round(-c.x, 4), round(c.z, 4), round(c.y, 4)]})
    return out


def attachments(top):
    wc = back_from_glide(wing_share(0.5, 0.5)) @ wing_open(0.5, 0.5)
    att = {
        "BeakTip": {"blender": list(hp(on_head((0.0, -1.2, LIP_Z - 0.1), 0.06))), "parent": "Mouth", "note": "the front of the mouth"},
        "AboveHead": {"blender": [0.0, PIV["Head"].y, top + 0.4], "parent": "Head"},
        "ChestFx": {"blender": [0.0, -0.9, 2.1], "parent": "Spine"},
        "LeftCheek": {"blender": list(hp(on_head((0.98, -0.86, 3.6), 0.05))), "parent": "Head", "note": "popcorn flies out here"},
        "RightCheek": {"blender": list(hp(on_head((-0.98, -0.86, 3.6), 0.05))), "parent": "Head", "note": "and here"},
        "LeftScreen": {"blender": [wc.x, wc.y - 0.1, wc.z], "parent": "LeftArm", "note": "about the middle of the open screen"},
        "RightScreen": {"blender": [-wc.x, wc.y - 0.1, wc.z], "parent": "RightArm"},
    }
    for s, n in ((1, "Left"), (-1, "Right")):
        att[n + "Palm"] = {"blender": list(R.mir(Vector(PALM), s)), "parent": n + "Arm",
                           "note": "on top of its paw once \"carry\" has brought the arm up, for the snack it bought"}
    for a in att.values():
        a["blender"] = [round(c, 3) + 0.0 for c in a["blender"]]
        a["roblox"] = r = R.rbx(a["blender"])
        p = R.rbx(PIV[a["parent"]])
        a["position_under_bone"] = [round(p[0] - r[0], 3) + 0.0, round(r[1] - p[1], 3) + 0.0, round(p[2] - r[2], 3) + 0.0]
    return att


def key_of(bone, pose):
    t = turn_of(bone, pose)
    lift = LIFT.get(pose, 0.0) if bone == "Hips" else 0.0
    if t is None and not lift:
        return None
    k = V.rbx_turn(t if t is not None else Matrix.Identity(3))
    k["pitch_yaw_roll"] = [round(c, 1) + 0.0 for c in POSES[pose].get(bone, (0, 0, 0))]
    if lift:
        k["up"] = lift
        k["luau"] = "CFrame.new(0, %g, 0) * %s" % (lift, k["luau"])
    return k


def specs(whole, rig, props, belly, checks, pieces):
    lo, hi = R.bounds([whole])
    st = R.specs(whole, rig, {}, belly)
    b, p = st["tris"], R.tris_of(props["Popcorn"])
    st["tris"] = {"body": b, "Popcorn": p, "at_rest": b, "in_the_air": b + p}
    st["attachments"] = attachments(hi.z)
    st["props_follow"] = {"Popcorn": "Head"}
    st["key_poses"] = {q: {n: key_of(n, q) for n in POSE_BONES if key_of(n, q)} for q in POSES}
    st["seat_drop"] = round(PIV["Hips"].z - belly, 3)
    st["checks"] = checks
    st["pieces"] = pieces
    return st


# ================================================================== pose the rig, render, export
def apply_pose(rig, props, pose):
    R.reset_pose(rig)
    if LIFT.get(pose):
        R.move_bone(rig, "Hips", (0.0, 0.0, LIFT[pose]))
    for n in POSE_BONES:                       # parents first; each turn is relative to its parent
        t = turn_of(n, pose)
        if t is None:
            continue
        par = rig.data.bones[n].parent
        Rp = (rig.pose.bones[par.name].matrix @ par.matrix_local.inverted()).to_3x3() if par else Matrix.Identity(3)
        R.turn_bone(rig, n, Rp @ t @ Rp.transposed())
    props["Popcorn"].hide_render = pose != "leap"
    props["Popcorn"].matrix_world = rig.matrix_world @ rig.pose.bones["Head"].matrix @ rig.data.bones["Head"].matrix_local.inverted()
    bpy.context.view_layer.update()


def posed_box(body):
    ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    co = [body.matrix_world @ v.co for v in me.vertices]
    ev.to_mesh_clear()
    return [round(min(c[i] for c in co), 2) for i in range(3)], [round(max(c[i] for c in co), 2) for i in range(3)]


VIEWS = {"card": ((0.4, -1.0, 0.25), 26.0), "34": ((0.95, -0.8, 0.3), 26.0), "front": ((0.0, -1.0, 0.1), 26.0),
         "side": ((1.0, 0.0, 0.1), 26.0), "back34": ((-0.7, 0.95, 0.35), 26.0), "back": ((0.0, 1.0, 0.15), 26.0),
         "right34": ((-0.85, -0.85, 0.3), 26.0), "low": ((0.35, -1.0, -0.12), 26.0),
         "face": ((0.3, -1.0, 0.12), 14.0, (0.0, -0.6, 4.3)), "guest": ((0.55, -0.75, 0.62), 26.0)}
TARGET = (0.1, 0.1, 3.3)
VIEW = ("Standard", "None", -0.8)              # a little darker than the kit's own: the cream fur keeps its colour


def mock_seats(sc, top, kind):
    """Only for a picture: three of the game's seats (BuildItems.luau) with their cushion under the squirrel, so its tail
    and its wings can be judged against them. kind: "row", "classic" or "stadium"."""
    boxes, z0 = [], top - 1.5
    red, dark, wood = (0.31, 0.013, 0.021), (0.02, 0.02, 0.025), (0.13, 0.05, 0.02)
    for x in (-4.0, 0.0, 4.0):
        if kind == "stadium":
            boxes += [((2.6, 2.4, 0.7), (x, -0.1, z0 + 1.15), red), ((2.6, 0.6, 2.9), (x, 1.45, z0 + 2.35), red), ((1.7, 0.6, 0.8), (x, 1.35, z0 + 4.1), red)]
        elif kind == "classic":
            boxes += [((2.6, 2.3, 0.6), (x, -0.05, z0 + 1.2), red), ((2.6, 0.5, 1.8), (x, 1.45, z0 + 1.8), red), ((2.5, 0.4, 0.4), (x, 1.45, z0 + 2.7), red)]
        else:
            boxes += [((2.6, 2.4, 0.6), (x, 0.0, z0 + 1.2), red), ((2.6, 0.5, 2.2), (x, 1.45, z0 + 1.9), red)]
    if kind != "stadium":
        boxes.append(((11.4, 2.2 if kind == "row" else 2.0, 0.9 if kind == "row" else 0.8), (0.0, 0.2 if kind == "row" else 0.3, z0 + (0.45 if kind == "row" else 0.4)), dark))
    if kind != "row":
        a = (0.35, 2.2, 1.2, 1.4) if kind == "classic" else (0.5, 2.4, 2.0, 1.0)
        boxes += [((a[0], a[1], a[2]), (x, 0.2, z0 + a[3]), wood if kind == "classic" else dark) for x in (-6.0, -2.0, 2.0, 6.0)]
    made = []
    for i, (size, at, c) in enumerate(boxes):
        bm = LP.bm_box(size)
        me = bpy.data.meshes.new("SeatMock%d" % i)
        bm.to_mesh(me)
        bm.free()
        m = bpy.data.materials.new("SeatMock%d" % i)
        m.use_nodes = True
        bs = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bs.inputs["Base Color"].default_value = c + (1.0,)
        bs.inputs["Roughness"].default_value = 0.8
        m.diffuse_color = c + (1.0,)
        me.materials.append(m)
        ob = bpy.data.objects.new("SeatMock%d" % i, me)
        ob.location = at
        sc.collection.objects.link(ob)
        made.append(ob)
    return made


def export_props(props, path):
    vl = bpy.context.view_layer
    for o in vl.objects:
        o.select_set(False)
    for o in props.values():
        o.hide_set(False)
        o.select_set(True)
    vl.objects.active = props["Popcorn"]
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
        whole, rig, props, belly, pieces = build_all(sc, coll, job, out, ver, log)
        checks = {}
        rest = [v.co.copy() for v in whole.data.vertices]
        for pname in POSES:
            apply_pose(rig, props, pname)
            w, where = R.posed_stretch(whole, rest, detail=True)
            checks["pose_" + pname] = {"worst_edge_stretch": round(w, 2), "where": where, "box": posed_box(whole)}
        apply_pose(rig, props, "rest")
        st = specs(whole, rig, props, belly, checks, pieces)
        json.dump(st, open(os.path.join(out, "specs_%s.json" % ver), "w"), indent=1)
        log.write("specs %s\nbuilt in %.1f s\n" % (json.dumps({q: v for q, v in st.items() if q != "pieces"}), time.time() - t0))
        if job.get("export", True):
            fbx = os.path.join(out, "Creature_%s_%s.fbx" % (NAME, ver))
            LP.export_fbx(whole, rig, fbx)
            pfbx = os.path.join(out, "%s_Props_%s.fbx" % (NAME, ver))
            export_props(props, pfbx)
            log.write("fbx %s %d bytes; props %s %d bytes\n" % (fbx, os.path.getsize(fbx), pfbx, os.path.getsize(pfbx)))
        bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
        log.write("blend %s\n" % blend)
        if job.get("render", True):
            cam = R.setup_render(sc, job.get("engine", "cycles"), job.get("res", 1000), job.get("samples", 40), int(job.get("threads", 3)), VIEW)
            files = R.render_views(sc, cam, out, NAME, ver, job.get("views", ["card", "34", "front", "side", "back34"]), VIEWS, TARGET)
            log.write("renders %s (%.1f s)\n" % (files, time.time() - t0))
            for pname in job.get("poses", ["leap"]):
                apply_pose(rig, props, pname)
                tgt = Vector(TARGET) + Vector((0.0, 0.0, 0.75 * LIFT.get(pname, 0.0)))
                seats = mock_seats(sc, belly, job["seat"]) if pname == "sit" and job.get("seat") else []
                floors = [o for o in sc.objects if o.type == "MESH" and o.is_shadow_catcher]              # lights say True as well
                for o in floors:
                    o.location.z = belly - 1.5 if seats else 0.0
                files = R.render_views(sc, cam, out, NAME, ver + "_" + pname, job.get("pose_views", ["card"]), VIEWS, tgt)
                for o in seats:
                    bpy.data.objects.remove(o, do_unlink=True)
                log.write("pose %s %s (%.1f s)\n" % (pname, files, time.time() - t0))
            apply_pose(rig, props, "rest")
        log.write("done in %.1f s\n" % (time.time() - t0))
    except Exception:
        import traceback
        log.write(traceback.format_exc())
        raise


if __name__ == "__main__" and bpy.app.background:
    main()
