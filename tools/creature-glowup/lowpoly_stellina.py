"""Game-ready Muah Muah Stellina for Roblox: low-poly, one skinned mesh, one material, one 1024 texture.

Keeps the glow-up look (a gold movie-star starfish in ruby heart shades, red lips, a beauty mark, pearls, a violet
feather boa, white gloves and red wedge heels; never pink) on the exact joints of her species sheet,
src/shared/Creatures/MuahMuahStellina.luau (a concept sheet until D-081), plus a Mouth bone on the lips so the MUAH! kiss can play.

Headless:  blender -b --factory-startup --python lowpoly_stellina.py      (settings in job.json next to it)
It reuses the helpers and the FBX export of lowpoly_pellicano.py (same folder), so both creatures come into
Studio the same way. It builds into its own scene and never touches other scenes or saved files.

job.json: {"version": "v01", "out": <dir>, "atlas": <png>, "layout": <json>, "export": true, "render": true,
           "res": 1000, "samples": 64, "views": ["34", "front", "side", "back34", "card"], "poses": ["muah"], "seed": 7}
"views" are the saved preview angles (VIEWS); "poses" render pose tests from the card angle after the .blend is saved,
so the .blend and the FBX keep the rest pose.
"""
import bpy, bmesh, math, os, sys, json, time, random
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else ""
if HERE and HERE not in sys.path:
    sys.path.insert(0, HERE)
import lowpoly_pellicano as LP  # Atlas, bm_ball, bm_tube, M, Builder, make_material, join_parts, stats, export_fbx, setup_render

D2R = math.pi / 180.0
NAME = "Stellina"

# ------------------------------------------------------------------ skeleton
# The species sheet's joints, Roblox (x, y, z) -> Blender (-x, z, y): x = creature's LEFT, -y = front, z = up.
# Mouth is new: the sheet has no mouth joint; here it carries the lips (the kiss pucker and the "BeakTip" effects).
MOUTH_PIVOT = (0.0, -0.72, 5.03)
BONES = [
    ("Root", None, (0.0, 0.0, 0.0)),
    ("Hips", "Root", (0.0, 0.0, 3.1)),
    ("Spine", "Hips", (0.0, 0.0, 3.6)),
    ("Neck", "Spine", (0.0, 0.0, 4.85)),
    ("Head", "Neck", (0.0, 0.0, 5.05)),
    ("Mouth", "Head", MOUTH_PIVOT),
    ("LeftArm", "Spine", (1.05, 0.0, 4.45)),
    ("RightArm", "Spine", (-1.05, 0.0, 4.45)),
    ("LeftLeg", "Hips", (0.6, 0.0, 2.75)),
    ("RightLeg", "Hips", (-0.6, 0.0, 2.75)),
]
BONE_LEN = 0.4

# ------------------------------------------------------------------ body plan (studs)
CHEST_C, CHEST_R = (0.0, 0.0, 3.98), (1.38, 0.86, 1.24)   # Spine
BELLY_C, BELLY_R = (0.0, 0.0, 3.08), (0.92, 0.56, 0.58)   # Hips: bottom at 2.5, the sheet's "0.6 below the root"
HEAD_PROFILE = [(4.6, 1.0), (5.0, 1.1), (5.45, 1.1), (5.95, 0.99), (6.45, 0.83), (6.95, 0.64), (7.35, 0.47), (7.6, 0.37)]
HEAD_FLAT = 0.74          # the star is flatter front to back than side to side
ARM_BASE, ARM_ANGLE = (0.95, 0.0, 4.4), 36.0               # degrees above horizontal
ARM_PROFILE = [(0.0, 0.74), (0.45, 0.6), (0.9, 0.46), (1.25, 0.34)]
LEG_BASE, LEG_FOOT = (0.42, 0.0, 3.25), (1.47, 0.0, 0.45)
LEG_PROFILE = [(0.0, 0.84), (0.8, 0.68), (1.55, 0.53), (2.25, 0.41), (2.66, 0.33)]  # tip lands on LEG_FOOT
POINT_FLAT = 0.8
GOLD_Z = (2.4, 8.0)       # world heights of the gold gradient on the chest and belly

# the same parametric heart the atlas painter draws (paint_atlas.ps1, section 8)
HEART_Y0 = -17.0
HEART_Y1 = max(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
               for t in (2 * math.pi * i / 4000 for i in range(4000)))
HEART_CY = (HEART_Y0 + HEART_Y1) / 2.0
HEART_H = HEART_Y1 - HEART_Y0


# ------------------------------------------------------------------ UVs
def paint_uvs(me, atlas, spec):
    """UVs in the part's LOCAL coordinates. spec = (kind, *args)."""
    kind = spec[0]
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    if kind == "keep":  # UVs were written while building (the boa)
        return
    co = [v.co.copy() for v in me.vertices]
    for p in me.polygons:
        n = p.normal
        for li in p.loop_indices:
            c = co[me.loops[li].vertex_index]
            if kind == "solid":
                t = atlas.swatch(spec[1])
            elif kind == "zgrad":  # gradient strip over a height range given in local z
                t = atlas.grad(spec[1], (c.z - spec[2]) / (spec[3] - spec[2]))
            elif kind == "dotted":  # a star point built along local Z: across = u, along = v
                reg, r0, z0, z1 = spec[1], spec[2], spec[3], spec[4]
                t = atlas.region(reg, 0.5 + c.x / (2.0 * r0), (c.z - z0) / (z1 - z0))
            elif kind == "heart":  # front cap: the painted lens; sides ruby; back dark ruby
                scale = spec[1]
                if n.y < -0.6:
                    hx = c.x / scale
                    hy = c.z / scale + HEART_CY
                    t = atlas.region("heart", (hx + 16.0) / 32.0, (hy - HEART_Y0) / HEART_H)
                elif n.y > 0.6:
                    t = atlas.swatch("RUBY_DARK")
                else:
                    t = atlas.swatch("RUBY")
            else:
                raise ValueError(kind)
            uv.data[li].uv = t


class Builder(LP.Builder):
    """lowpoly_pellicano's Builder with Stellina's UV kinds."""

    def part(self, name, bone, bm, paint, W, bevel=None, smooth=True):
        me = bpy.data.meshes.new(self.prefix + name)
        bm.normal_update()
        bm.to_mesh(me)
        bm.free()
        if smooth:
            me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        tmp = bpy.data.objects.new(self.prefix + name + "_tmp", me)
        self.coll.objects.link(tmp)
        if bevel:
            md = tmp.modifiers.new("Bevel", "BEVEL")
            md.width = bevel[0]
            md.segments = bevel[1]
            md.limit_method = bevel[2] if len(bevel) > 2 else "NONE"
            if md.limit_method == "ANGLE":
                md.angle_limit = 50 * D2R
            try:
                md.harden_normals = True
            except Exception:
                pass
        dg = bpy.context.evaluated_depsgraph_get() if bpy.context.scene == self.sc else self.sc.view_layers[0].depsgraph
        dg.update()
        ev = tmp.evaluated_get(dg)
        me2 = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=dg)
        bpy.data.objects.remove(tmp, do_unlink=True)
        bpy.data.meshes.remove(me)
        me2.name = self.prefix + name
        paint_uvs(me2, self.atlas, paint)
        me2.transform(W)
        me2.update()
        ob = bpy.data.objects.new(self.prefix + name, me2)
        self.coll.objects.link(ob)
        vg = ob.vertex_groups.new(name=bone)
        vg.add(list(range(len(me2.vertices))), 1.0, "REPLACE")
        ob["bone"] = bone
        self.parts.append(ob)
        return ob


# ------------------------------------------------------------------ geometry
def bm_lathe(profile, seg, flat=1.0, dome=True, bottom=True):
    """Rings of (z, r) from the base up, optionally closed by a dome; one vertex column faces -Y."""
    prof = list(profile)
    top = None
    if dome:
        z, r = prof[-1]
        prof += [(z + r * 0.5, r * 0.8), (z + r * 0.85, r * 0.45)]
        top = z + r
    bm = bmesh.new()
    rings = []
    for z, r in prof:
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg - math.pi / 2
            ring.append(bm.verts.new((r * math.cos(a), flat * r * math.sin(a), z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(seg):
            k2 = (k + 1) % seg
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    if dome:
        pole = bm.verts.new((0.0, 0.0, top))
        for k in range(seg):
            bm.faces.new((rings[-1][k], rings[-1][(k + 1) % seg], pole))
    if bottom:
        c0 = bm.verts.new((0.0, 0.0, prof[0][0]))
        for k in range(seg):
            bm.faces.new((rings[0][(k + 1) % seg], rings[0][k], c0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def lathe_top(profile):
    return profile[-1][0] + profile[-1][1]


def bm_heart(width, thick, n=22, bend=0.0):
    """Heart-shaped slab in the XZ plane, front cap at -Y; bend > 0 curves its sides back (y += bend * x^2)."""
    scale = width / 32.0
    bm = bmesh.new()
    front, back = [], []
    for k in range(n):
        t = 2 * math.pi * k / n
        hx = 16 * math.sin(t) ** 3
        hy = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        x, z = hx * scale, (hy - HEART_CY) * scale
        yb = bend * x * x
        front.append(bm.verts.new((x, yb - thick / 2, z)))
        back.append(bm.verts.new((x, yb + thick / 2, z)))
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((front[k], front[k2], back[k2], back[k]))
    f1 = bm.faces.new(front)
    f2 = bm.faces.new(list(reversed(back)))
    bmesh.ops.triangulate(bm, faces=[f1, f2], quad_method="BEAUTY", ngon_method="EAR_CLIP")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, scale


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
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def bm_prism_yz(pts_yz, width, toe=1.0):
    """A side profile (y, z) pushed across x: the wedge heels. toe < 1 narrows the front (-y) end."""
    ys = [y for y, z in pts_yz]
    y0, y1 = min(ys), max(ys)
    half = lambda y: width / 2 * (toe + (1.0 - toe) * (y - y0) / (y1 - y0))
    bm = bmesh.new()
    Lv = [bm.verts.new((-half(y), y, z)) for y, z in pts_yz]
    Rv = [bm.verts.new((half(y), y, z)) for y, z in pts_yz]
    n = len(pts_yz)
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((Lv[k], Lv[k2], Rv[k2], Rv[k]))
    f1 = bm.faces.new(Lv)
    f2 = bm.faces.new(list(reversed(Rv)))
    bmesh.ops.triangulate(bm, faces=[f1, f2], quad_method="BEAUTY", ngon_method="EAR_CLIP")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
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


def resample(pts, step):
    out = [pts[0].copy()]
    acc = 0.0
    for i in range(1, len(pts)):
        a, b = pts[i - 1].copy(), pts[i]
        seg = (b - a).length
        while acc + seg >= step and seg > 1e-9:
            a = a.lerp(b, (step - acc) / seg)
            out.append(a.copy())
            seg = (b - a).length
            acc = 0.0
        acc += seg
    if (out[-1] - pts[-1]).length > step * 0.35:
        out.append(pts[-1].copy())
    else:
        out[-1] = pts[-1].copy()
    return out


def bm_boa(path, atlas, rng, step=0.16, r_out=0.33, r_in=0.13, npts=7, twist=38.0, jitter=18.0,
           taper=0.35, end_scale=0.5):
    """Feather boa: a star-profile tube with a ragged twist. Feather tips get the light end of the BOA strip,
    the hollows the dark end, so it reads fluffy at phone size without hundreds of feathers."""
    P = resample(catmull(path, 12), step)
    total = sum((P[i] - P[i - 1]).length for i in range(1, len(P)))
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    fvals = []
    rings = []
    u = (P[1] - P[0]).normalized().orthogonal().normalized()
    rot = rng.uniform(0.0, 360.0)
    s_acc = 0.0
    for i, p in enumerate(P):
        if i > 0:
            s_acc += (P[i] - P[i - 1]).length
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        u = (u - t * u.dot(t)).normalized()
        w = t.cross(u)
        sc = end_scale + (1.0 - end_scale) * min(1.0, min(s_acc, total - s_acc) / taper)
        rot += twist + rng.uniform(-jitter, jitter)
        ring = []
        for k in range(2 * npts):
            a = (rot + 180.0 * k / npts) * D2R
            if k % 2 == 0:
                r, f = r_out * rng.uniform(0.72, 1.25), rng.uniform(0.55, 0.88)
            else:
                r, f = r_in * rng.uniform(0.9, 1.1), rng.uniform(0.04, 0.22)
            ring.append(bm.verts.new(p + (u * math.cos(a) + w * math.sin(a)) * r * sc))
            fvals.append(f)
        rings.append(ring)
    m = 2 * npts
    for i in range(len(rings) - 1):
        for k in range(m):
            k2 = (k + 1) % m
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    for ring, p, d in ((rings[0], P[0], (P[0] - P[1]).normalized()), (rings[-1], P[-1], (P[-1] - P[-2]).normalized())):
        tip = bm.verts.new(p + d * r_out * 0.45)
        fvals.append(0.85)
        for k in range(m):
            bm.faces.new((ring[k], ring[(k + 1) % m], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.index_update()
    for f in bm.faces:
        for lp in f.loops:
            lp[uvl].uv = atlas.grad("BOA", fvals[lp.vert.index])
    return bm


def frame_along(base, d):
    """World matrix: origin at base, local +Z along d, local -Y kept as close to world -Y (the front) as possible."""
    z = Vector(d).normalized()
    y = Vector((0.0, 1.0, 0.0))
    y = (y - z * y.dot(z)).normalized()
    x = y.cross(z)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = Vector(base)
    return m


# ------------------------------------------------------------------ surface helpers (to sit the face on the star)
def lathe_radius(profile, z):
    if z < profile[0][0]:
        return None
    for (z0, r0), (z1, r1) in zip(profile, profile[1:]):
        if z0 <= z <= z1:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    zt, rt = profile[-1]
    if z <= zt + rt:
        return math.sqrt(max(0.0, rt * rt - (z - zt) ** 2))
    return None


def front_y(x, z):
    """y of the frontmost body surface (chest, belly or head) at (x, z), or None."""
    best = None
    for c, r in ((CHEST_C, CHEST_R), (BELLY_C, BELLY_R)):
        q = 1.0 - (x / r[0]) ** 2 - ((z - c[2]) / r[2]) ** 2
        if q > 0:
            y = c[1] - r[1] * math.sqrt(q)
            best = y if best is None else min(best, y)
    rr = lathe_radius(HEAD_PROFILE, z)
    if rr is not None and abs(x) < rr:
        y = -HEAD_FLAT * math.sqrt(rr * rr - x * x)
        best = y if best is None else min(best, y)
    return best


def surf(x, z, push=0.0):
    """Point on the front surface pushed out along its normal, and the (pitch, 0, yaw) that faces that normal."""
    e = 0.02
    y = front_y(x, z)
    if y is None or front_y(x + e, z) is None or front_y(x - e, z) is None or front_y(x, z + e) is None or front_y(x, z - e) is None:
        raise ValueError("no body surface at x=%.2f z=%.2f" % (x, z))
    fx = (front_y(x + e, z) - front_y(x - e, z)) / (2 * e)
    fz = (front_y(x, z + e) - front_y(x, z - e)) / (2 * e)
    n = Vector((fx, -1.0, fz)).normalized()
    pos = Vector((x, y, z)) + n * push
    rot = (-math.degrees(math.atan(fz / math.sqrt(1.0 + fx * fx))), 0.0, math.degrees(math.atan(fx)))
    return pos, rot


# ------------------------------------------------------------------ Stellina, group by group
GROUPS = ["body", "head", "arms", "legs", "face", "glam", "boa"]


def build_group(b, g, rng):
    sw = lambda n: ("solid", n)
    if g == "body":
        cz = CHEST_C[2]
        b.part("chest", "Spine", LP.bm_ball(CHEST_R, 14, 10), ("zgrad", "GOLD", GOLD_Z[0] - cz, GOLD_Z[1] - cz),
               LP.M(CHEST_C))
        cz = BELLY_C[2]
        b.part("belly", "Hips", LP.bm_ball(BELLY_R, 12, 7), ("zgrad", "GOLD", GOLD_Z[0] - cz, GOLD_Z[1] - cz),
               LP.M(BELLY_C))
    elif g == "head":
        b.part("head", "Head", bm_lathe(HEAD_PROFILE, 14, flat=HEAD_FLAT),
               ("dotted", "crown", 1.1, HEAD_PROFILE[0][0], lathe_top(HEAD_PROFILE)), Matrix.Identity(4))
    elif g == "arms":
        L = lathe_top(ARM_PROFILE)
        for s, n in ((1, "Left"), (-1, "Right")):
            bone = n + "Arm"
            base = Vector((ARM_BASE[0] * s, ARM_BASE[1], ARM_BASE[2]))
            d = Vector((math.cos(ARM_ANGLE * D2R) * s, 0.0, math.sin(ARM_ANGLE * D2R)))
            W = frame_along(base, d)
            b.part("arm" + n, bone, bm_lathe(ARM_PROFILE, 10, flat=POINT_FLAT),
                   ("dotted", "arm", ARM_PROFILE[0][1], 0.0, L), W)
            b.part("glove" + n, bone, LP.bm_ball((0.37, 0.37, 0.37), 10, 7), sw("GLOVE"),
                   Matrix.Translation(base + d * (L - 0.21)))
            b.part("cuff" + n, bone, bm_torus(0.33, 0.085, 10, 4), sw("GLOVE"), frame_along(base + d * (L - 0.5), d))
    elif g == "legs":
        L = lathe_top(LEG_PROFILE)
        for s, n in ((1, "Left"), (-1, "Right")):
            bone = n + "Leg"
            base = Vector((LEG_BASE[0] * s, LEG_BASE[1], LEG_BASE[2]))
            foot = Vector((LEG_FOOT[0] * s, LEG_FOOT[1], LEG_FOOT[2]))
            d = (foot - base).normalized()
            W = frame_along(base, d)
            b.part("leg" + n, bone, bm_lathe(LEG_PROFILE, 10, flat=POINT_FLAT),
                   ("dotted", "leg", LEG_PROFILE[0][1], 0.0, L), W)
            # red wedge heel: toe on the floor, the wedge rising to the heel
            shoe = [(-0.66, 0.0), (0.46, 0.0), (0.46, 0.58), (0.2, 0.55), (-0.25, 0.36), (-0.6, 0.22), (-0.68, 0.11)]
            b.part("shoe" + n, bone, bm_prism_yz(shoe, 0.66, toe=0.62), sw("HEEL"),
                   Matrix.Translation(Vector((foot.x, -0.08, 0.0))), bevel=(0.05, 1, "ANGLE"))
            b.part("strap" + n, bone, bm_torus(0.36, 0.06, 10, 4), sw("HEEL"), frame_along(base + d * (L - 0.5), d))
    elif g == "face":
        # ruby heart shades, curved to the head
        for s, n in ((1, "Left"), (-1, "Right")):
            pos, rot = surf(0.48 * s, 5.64, 0.015)
            bmh, scale = bm_heart(0.86, 0.1, n=22, bend=0.36)
            b.part("shades" + n, "Head", bmh, ("heart", scale), LP.M(pos, rot), smooth=False)
            pos, rot = surf(0.8 * s, 5.2, 0.0)
            b.part("cheek" + n, "Head", LP.bm_ball((0.2, 0.06, 0.12), 8, 5), sw("BLUSH"), LP.M(pos, rot))
            brow = [surf(x * s, z, 0.03)[0] for x, z in ((0.2, 6.17), (0.48, 6.3), (0.76, 6.18))]
            b.part("brow" + n, "Head", LP.bm_tube(brow, 0.045, sides=4), sw("MOLE"), Matrix.Identity(4))
        bridge = [surf(x, z, 0.045)[0] for x, z in ((0.1, 5.74), (0.0, 5.78), (-0.1, 5.74))]
        b.part("bridge", "Head", LP.bm_tube(bridge, 0.04, sides=4), sw("RUBY"), Matrix.Identity(4))
        pos, rot = surf(0.36, 5.0, 0.01)
        b.part("mole", "Head", LP.bm_ball((0.05, 0.03, 0.05), 6, 4), sw("MOLE"), LP.M(pos, rot))
        # lips on the Mouth bone
        pos, rot = surf(0.0, 5.1, 0.04)
        b.part("lipTop", "Mouth", LP.bm_ball((0.3, 0.12, 0.11), 10, 6), sw("LIPS"), LP.M(pos, rot))
        pos, rot = surf(0.0, 4.96, 0.05)
        b.part("lipBottom", "Mouth", LP.bm_ball((0.26, 0.12, 0.12), 10, 6), sw("LIPS"), LP.M(pos, rot))
    elif g == "glam":
        for k in range(9):
            x = -0.72 + 1.44 * k / 8
            z = 4.25 + 0.3 * (x / 0.72) ** 2
            pos, rot = surf(x, z, 0.06)
            b.part("pearl%d" % k, "Spine", LP.bm_ball((0.12, 0.12, 0.12), 6, 4), sw("PEARL"), Matrix.Translation(pos))
    elif g == "boa":
        def on(x, z, push):
            return tuple(surf(x, z, push)[0])
        # over the left arm, across the chest, over the right leg top, round the hip to the back
        # (the arm and leg points are not in front_y, so the points over them are set by hand)
        path = [(1.6, -0.56, 4.98), (1.15, -0.8, 4.45), on(0.45, 3.85, 0.18), on(-0.3, 3.38, 0.18),
                (-0.92, -0.78, 3.0), (-1.34, -0.3, 2.8), (-1.3, 0.3, 2.84), (-0.85, 0.72, 2.98)]
        b.part("boa", "Spine", bm_boa(path, b.atlas, rng), ("keep",), Matrix.Identity(4))
        end = [(1.58, -0.6, 4.9), (1.68, -0.64, 4.45), (1.72, -0.6, 4.05)]
        b.part("boaEnd", "LeftArm", bm_boa(end, b.atlas, rng, taper=0.25), ("keep",), Matrix.Identity(4))
    else:
        raise ValueError(g)


# ------------------------------------------------------------------ rig, scene, build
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
        eb.roll = math.pi  # bone frame = identity in Roblox space after the Z-forward / Y-up export (as the Pellicano)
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


def build_all(sc, coll, atlas, atlas_png, seed=7):
    rng = random.Random(seed)
    b = Builder(sc, coll, atlas, prefix="SG_")
    for g in GROUPS:
        build_group(b, g, rng)
    mat = LP.make_material(atlas_png, name=NAME + "_Atlas")
    body = LP.join_parts(b.parts, name=NAME)
    body.data.materials.clear()
    body.data.materials.append(mat)
    rig = make_rig(sc, coll)
    LP.skin(body, rig)
    return body, rig


# Previews: Standard, not AgX (AgX bleaches saturated gold to beige; Roblox shows the texture colours more directly)
VIEW_TRANSFORM = ("Standard", "None", -0.35)
VIEWS = {"34": ((0.95, -0.8, 0.3), 30.0), "front": ((0.0, -1.0, 0.12), 30.0),
         "side": ((1.0, 0.0, 0.1), 32.0), "back34": ((-0.8, 0.9, 0.35), 30.0),
         "card": ((0.35, -1.0, 0.15), 30.0)}  # "card" = the reveal card's camera (cards_text / p5 cards)


def setup_preview(sc, res, samples):
    LP.setup_render(sc, res, samples)
    sc.view_settings.view_transform = VIEW_TRANSFORM[0]
    sc.view_settings.look = VIEW_TRANSFORM[1]
    sc.view_settings.exposure = VIEW_TRANSFORM[2]
    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = 85
    cam = bpy.data.objects.new("PreviewCam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def render_views(sc, cam, out, tag, views):
    target = Vector((0.0, -0.4, 4.0))
    files = []
    for vname, d, dist in views:
        d = Vector(d).normalized()
        cam.location = target + d * dist
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        fp = os.path.join(out, "%s_%s_%s.png" % (NAME, tag, vname))
        sc.render.filepath = fp
        bpy.ops.render.render(write_still=True)
        files.append(fp)
    return files


# Pose tests (armature-space turns about each bone's own head, parents first), rendered after the saved views.
# "muah": the served moment, made with bones only: lips pushed out, head tilted, one arm up to blow the kiss,
# the other held out (in game it holds the signed photo, a separate Part).
POSES = {
    "muah": [("Hips", {"rot": [("Y", 5.0)]}),
             ("Spine", {"rot": [("Y", -7.0)]}),
             ("Head", {"rot": [("Y", 12.0), ("Z", -12.0)]}),
             ("Mouth", {"move": (0.0, -0.16, 0.02)}),
             ("RightArm", {"rot": [("Y", 45.0)]}),
             ("LeftArm", {"rot": [("X", 50.0)]}),
             ("LeftLeg", {"rot": [("X", -15.0)]})],
}


def pose_rig(rig, pose):
    vl = bpy.context.view_layer
    for bname, spec in pose:
        vl.update()
        pb = rig.pose.bones[bname]
        head = pb.head.copy()
        R = Matrix.Identity(4)
        for axis, deg in spec.get("rot", []):
            R = Matrix.Rotation(deg * D2R, 4, axis) @ R
        T = Matrix.Translation(Vector(spec.get("move", (0.0, 0.0, 0.0))))
        pb.matrix = T @ Matrix.Translation(head) @ R @ Matrix.Translation(-head) @ pb.matrix
    vl.update()



def main():
    job = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
    out = job["out"]
    os.makedirs(out, exist_ok=True)
    ver = job.get("version", "v01")
    log = open(os.path.join(out, "_log_gameready_%s.txt" % ver), "w", encoding="utf-8", buffering=1)
    t0 = time.time()
    try:
        sc, coll = new_scene("%s_%s" % (NAME, ver), ver)
        with open(job["layout"], encoding="utf-8-sig") as f:
            atlas = LP.Atlas(json.load(f))
        body, rig = build_all(sc, coll, atlas, job["atlas"], seed=job.get("seed", 7))
        st = LP.stats(body)
        st["bones"] = [bn.name for bn in rig.data.bones]
        st["bone_heads"] = {bn.name: [round(c, 3) for c in bn.head_local] for bn in rig.data.bones}
        json.dump(st, open(os.path.join(out, "stats_%s.json" % ver), "w"), indent=1)
        log.write("stats %s\n" % json.dumps(st))
        if job.get("export", True):
            fbx = os.path.join(out, "Creature_%s_%s.fbx" % (NAME, ver))
            LP.export_fbx(body, rig, fbx)
            log.write("fbx %s %d bytes\n" % (fbx, os.path.getsize(fbx)))
        blend = os.path.join(out, "%s_%s.blend" % (NAME, ver))
        if os.path.exists(blend):
            raise RuntimeError("refusing to overwrite " + blend)
        bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
        log.write("blend %s\n" % blend)
        if job.get("render", True):
            names = job.get("views", ["34", "front", "side", "back34"])
            views = [(n, VIEWS[n][0], VIEWS[n][1]) for n in names]
            cam = setup_preview(sc, job.get("res", 1000), job.get("samples", 64))
            files = render_views(sc, cam, out, ver, views)
            log.write("renders %s\n" % files)
            for pname in job.get("poses", []):  # after the save, so the .blend keeps the rest pose
                pose_rig(rig, POSES[pname])
                files = render_views(sc, cam, out, ver, [(pname, VIEWS["card"][0], VIEWS["card"][1])])
                log.write("pose %s %s\n" % (pname, files))
        log.write("done in %.1f s\n" % (time.time() - t0))
    except Exception:
        import traceback
        log.write(traceback.format_exc())
        raise


if __name__ == "__main__" and bpy.app.background:
    main()
