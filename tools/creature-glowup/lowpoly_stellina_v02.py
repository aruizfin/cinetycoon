"""Game-ready Muah Muah Stellina v02 (beauty-pass look, [Release]).

Same 10 bones at the same pivots as v01 (the species sheet's 8 joints plus Mouth at Roblox 0, 5.03, -0.72 under Head),
plus an 11th bone, Shades (under Head), that carries only the heart shades: her arrival signature slides them down the
face so she peeks over them with a wink. The eyes are painted on the face under the lenses (left eye open with lashes,
right eye a closed wink arc), hidden while the shades are up.

What is new against v01: the body is ONE smooth plush star (metaballs frozen into a mesh and reduced to the budget)
instead of a ball chest, a ball belly, a cone head and four cones, so there are no creases at the arms and neck and she
reads as the star on her card. Smooth skin weights (at most 4 bones a vertex) bend the joins. The body is painted from
projected texture regions (front, back and a sharper face square): the card's warm gold ramp, orange at the feet to
butter at the tips, with white star glints. The Diamond Stellina (Mythic) texture repaints only those regions
(paint_stellina_body.ps1 -Style diamond), so both textures share one UV layout. Face, pearls, boa, gloves and heels
are v01's, sat on the new surface.

Built on lowpoly_stellina.py and lowpoly_pellicano.py (keep all three in one folder).
Headless:  run-blender-own.ps1 -Script lowpoly_stellina_v02.py -Job '{...}'   (job.json next to this file)
job.json: {"version": "v02", "out": <dir>, "atlas": <png>, "layout": <json>, "diamond_atlas": <png or "">,
           "export": true, "render": true, "res": 900, "samples": 48, "threads": 4, "body_tris": 1800,
           "views": ["34", "front", "side", "back34", "card"], "poses": ["muah", "peek"],
           "diamond_views": ["card", "34"], "seed": 7}
Renders on the CPU at below-normal priority, so Studio playtests keep the GPU. Refuses to overwrite a saved .blend.
"""
import bpy, bmesh, math, os, sys, json, time, random
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import lowpoly_stellina as LS
LP = LS.LP
D2R = LS.D2R
NAME = LS.NAME

# ------------------------------------------------------------------ body plan (Blender: x = her LEFT, -y = front, z = up)
ARM_PIV = Vector((1.05, 0.0, 4.45))       # the sheet's LeftArm joint
ARM_ANG = 42.0                            # degrees above horizontal (v01 36, card 42)
ARM_D = Vector((math.cos(ARM_ANG * D2R), 0.0, math.sin(ARM_ANG * D2R)))
ARM_BASE = ARM_PIV - ARM_D * 0.45
ARM_LEN = 1.85                            # the white glove caps the tip, so the width stays under 5.2
ARM_W = (0.8, 0.33)                       # half-width at the base and at the tip
GLOVE_R, GLOVE_AT = 0.41, ARM_LEN + 0.02
LEG_PIV = Vector((0.6, 0.0, 2.75))        # the sheet's LeftLeg joint
LEG_BASE, LEG_FOOT = Vector((0.42, 0.0, 3.25)), Vector((1.47, 0.0, 0.45))   # as v01, so the heels stay put
LEG_D = (LEG_FOOT - LEG_BASE).normalized()
LEG_LEN = (LEG_FOOT - LEG_BASE).length
LEG_W = (0.9, 0.3)
LIMB_START = 0.18                         # the limb balls start this far along, so the roots do not bulge the core
CORE_C, CORE_SIZE = Vector((0.0, 0.0, 3.95)), (2.2, 1.35, 2.25)
CORE_VIS = Vector(tuple(0.58 * s for s in CORE_SIZE))   # a lone metaball shows about 0.58 of its size
CROWN = [(4.55, 1.2), (5.35, 1.12), (6.0, 0.98), (6.7, 0.7), (7.6, 0.36)]   # (z, half-width) of the head point
CROWN_FLAT = 0.84                         # the head point is a little flatter front to back
MB_RES = 0.05

# the Shades test: the arrival signature slides them this far (armature space) and tips the top forward
PEEK_MOVE = Vector((0.0, -0.15, -0.3))
PEEK_TILT = 20.0
POSES = dict(LS.POSES)
POSES["peek"] = [("Shades", {"move": tuple(PEEK_MOVE), "rot": [("X", PEEK_TILT)]})]

BVH = None
OBSTACLES = []        # (name, centre, radii, 3x3 rotation): face parts the sliding shades must not cut


def smoothstep(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def prof(profile, z):
    if z <= profile[0][0]:
        return profile[0][1]
    for (z0, r0), (z1, r1) in zip(profile, profile[1:]):
        if z0 <= z <= z1:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return profile[-1][1]


def mir(v, s):
    return Vector((v.x * s, v.y, v.z))


# ------------------------------------------------------------------ the plush star body
def tube_balls(a, b, w0, w1, start=0.0):
    """Metaball balls along a -> b: a tube tapering from half-width w0 to w1 (as glowup.tube_elems)."""
    L = (b - a).length
    out, s = [], start * L
    while s <= L + 1e-6:
        w = w0 + (w1 - w0) * s / L
        out.append((a + (b - a) * (s / L), w * 1.4))
        s += max(0.03, 0.35 * w)
    return out


def star_mesh(coll, res=MB_RES):
    mb = bpy.data.metaballs.new(NAME + "_star_mb")
    mb.resolution = res
    mb.render_resolution = res
    mb.threshold = 0.6

    def add(co, radius, size=None):
        el = mb.elements.new()
        el.co = tuple(co)
        el.radius = radius
        el.stiffness = 2.0
        if size:
            el.type = "ELLIPSOID"
            el.size_x, el.size_y, el.size_z = size
        else:
            el.type = "BALL"

    add(CORE_C, 1.0, CORE_SIZE)
    z = CROWN[0][0]
    while z <= CROWN[-1][0] + 1e-6:
        w = prof(CROWN, z)
        add((0.0, 0.0, z), w * 1.4, (1.0, CROWN_FLAT, 1.0))
        z += max(0.03, 0.35 * w)
    for s in (1, -1):
        for p, r in tube_balls(mir(ARM_BASE, s), mir(ARM_BASE + ARM_D * ARM_LEN, s), ARM_W[0], ARM_W[1], LIMB_START):
            add(p, r)
        for p, r in tube_balls(mir(LEG_BASE, s), mir(LEG_FOOT, s), LEG_W[0], LEG_W[1], LIMB_START):
            add(p, r)
    tmp = bpy.data.objects.new(NAME + "_star_tmp", mb)
    coll.objects.link(tmp)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp, do_unlink=True)
    bpy.data.metaballs.remove(mb)
    symmetrize(me)
    return me


def symmetrize(me):
    """Keep the x >= 0 half and mirror it, so the decimation (with X symmetry) and the weights come out mirrored."""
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
    """Faces whose normal disagrees with their neighbours' (folded or flipped after the reduction)."""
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
    # tidy: consistent outward normals, then relax any folded triangles back into the surface
    bm = bmesh.new()
    bm.from_mesh(me2)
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


def body_uvs(me, atlas, L):
    """Front faces: the front region, or the sharper face square where a whole face lies inside it; back faces: the
    back region, mirrored so it reads from behind. All three are planar projections of (x, z), which
    paint_stellina_body.ps1 paints with the same maps."""
    P, F = L["body_proj"], L["face_rect"]
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    co = [v.co.copy() for v in me.vertices]
    nface = 0
    for p in me.polygons:
        vs = [co[i] for i in p.vertices]
        front = p.normal.y < 0.0
        in_face = front and all(F["xmin"] <= c.x <= F["xmax"] and F["zmin"] <= c.z <= F["zmax"] for c in vs)
        nface += in_face
        for li in p.loop_indices:
            c = co[me.loops[li].vertex_index]
            if in_face:
                t = atlas.region("body_face", (c.x - F["xmin"]) / (F["xmax"] - F["xmin"]),
                                 (c.z - F["zmin"]) / (F["zmax"] - F["zmin"]))
            else:
                u = (c.x - P["xmin"]) / (P["xmax"] - P["xmin"])
                v = (c.z - P["zmin"]) / (P["zmax"] - P["zmin"])
                t = atlas.region("body_front", u, v) if front else atlas.region("body_back", 1.0 - u, v)
            uv.data[li].uv = t
    return nface


# ---- smooth weights: each vertex belongs to the body parts it is nearest the surface of (a soft minimum over
# ---- signed distances), and each part hands its share to bones: the head point to Head (Spine at the neck), an arm
# ---- or a leg to its own bone from its joint outward (Spine or Hips at the root), the core to Spine and Hips by height.
TAU = 0.09


def capsule_r(p, base, d, length, w0, w1):
    v = p - base
    s = v.dot(d)
    sc = min(max(s, 0.0), length)
    w = w0 + (w1 - w0) * sc / length
    return (v - d * sc).length - w, s


def body_weights(c):
    p = Vector(c)
    q = p - CORE_C
    parts = {"core": ((Vector((q.x / CORE_VIS.x, q.y / CORE_VIS.y, q.z / CORE_VIS.z)).length - 1.0) * 1.1, 0.0)}
    zc = min(max(p.z, CROWN[0][0]), CROWN[-1][0])
    parts["crown"] = (Vector((p.x, p.y / CROWN_FLAT, p.z - zc)).length - prof(CROWN, zc), 0.0)
    for s, n in ((1, "Left"), (-1, "Right")):
        a0 = mir(ARM_BASE, s) + mir(ARM_D, s) * (LIMB_START * ARM_LEN)
        r, sa = capsule_r(p, a0, mir(ARM_D, s), ARM_LEN * (1 - LIMB_START),
                          ARM_W[0] + (ARM_W[1] - ARM_W[0]) * LIMB_START, ARM_W[1])
        parts[n + "Arm"] = (r, sa + LIMB_START * ARM_LEN - 0.45)          # along the arm from its joint
        l0 = mir(LEG_BASE, s) + mir(LEG_D, s) * (LIMB_START * LEG_LEN)
        r, sl = capsule_r(p, l0, mir(LEG_D, s), LEG_LEN * (1 - LIMB_START),
                          LEG_W[0] + (LEG_W[1] - LEG_W[0]) * LIMB_START, LEG_W[1])
        parts[n + "Leg"] = (r, sl + LIMB_START * LEG_LEN - (mir(LEG_PIV, s) - mir(LEG_BASE, s)).dot(mir(LEG_D, s)))
    rmin = min(r for r, _ in parts.values())
    soft = {k: math.exp(-(r - rmin) / TAU) for k, (r, _) in parts.items()}
    tot = sum(soft.values())
    w = {}

    def give(bone, x):
        if x > 0.0:
            w[bone] = w.get(bone, 0.0) + x

    for k, f in soft.items():
        f /= tot
        if k == "core":
            sp = smoothstep(3.05, 3.65, p.z)
            give("Spine", f * sp)
            give("Hips", f * (1.0 - sp))
        elif k == "crown":
            hd = smoothstep(4.5, 4.9, p.z)
            give("Head", f * hd)
            give("Spine", f * (1.0 - hd))
        elif k.endswith("Arm"):
            a = smoothstep(-0.1, 0.4, parts[k][1])
            give(k, f * a)
            give("Spine", f * (1.0 - a))
        else:
            a = smoothstep(-0.15, 0.35, parts[k][1])
            give(k, f * a)
            give("Hips", f * (1.0 - a))
    # the face is rigid on Head, like the face parts that sit on it
    face = smoothstep(1.25, 0.95, math.hypot(p.x / 1.1, (p.z - 5.55) / 0.85)) * smoothstep(0.1, -0.35, p.y)
    if face > 0.0:
        w = {k: v * (1.0 - face) for k, v in w.items()}
        w["Head"] = w.get("Head", 0.0) + face
    top = sorted(((v, k) for k, v in w.items() if v > 0.02), reverse=True)[:4]
    s = sum(v for v, _ in top)
    return {k: v / s for v, k in top}


def build_body(b, coll, atlas, L, target, log=None):
    me = star_mesh(coll)
    me, raw = decimate(coll, me, target, log)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    nface = body_uvs(me, atlas, L)
    me.update()
    ob = bpy.data.objects.new(b.prefix + "body", me)
    coll.objects.link(ob)
    groups = {}
    for v in me.vertices:
        for bone, wt in body_weights(v.co).items():
            if bone not in groups:
                groups[bone] = ob.vertex_groups.new(name=bone)
            groups[bone].add([v.index], wt, "REPLACE")
    ob["bone"] = "multi"
    b.parts.append(ob)
    belly = min((v.co.z for v in me.vertices if abs(v.co.x) < 0.15 and v.co.z > 1.2), default=None)
    return ob, raw, nface, belly


# ------------------------------------------------------------------ the surface, for seating the face and props
def init_bvh(body):
    global BVH
    me = body.data
    BVH = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons])


def front_y(x, z):
    hit = BVH.ray_cast(Vector((x, -20.0, z)), Vector((0.0, 1.0, 0.0)))
    return None if hit[0] is None else hit[0].y


def surf(x, z, push=0.0):
    """Point on the front surface pushed out along its (smoothed) normal, and the (pitch, 0, yaw) facing it."""
    e = 0.06
    ys = [front_y(x, z), front_y(x + e, z), front_y(x - e, z), front_y(x, z + e), front_y(x, z - e)]
    if any(v is None for v in ys):
        raise ValueError("no body surface at x=%.2f z=%.2f" % (x, z))
    y, yxp, yxm, yzp, yzm = ys
    fx, fz = (yxp - yxm) / (2 * e), (yzp - yzm) / (2 * e)
    n = Vector((fx, -1.0, fz)).normalized()
    pos = Vector((x, y, z)) + n * push
    rot = (-math.degrees(math.atan(fz / math.sqrt(1.0 + fx * fx))), 0.0, math.degrees(math.atan(fx)))
    return pos, rot


def onto(p, push):
    loc, nrm, idx, dist = BVH.find_nearest(Vector(p))
    return tuple(loc + nrm * push)


def signed_dist(p):
    loc, nrm, idx, dist = BVH.find_nearest(p)
    return (p - loc).dot(nrm)


LS.surf = surf   # v01's "glam" group (pearls) now sits on the new surface


# ------------------------------------------------------------------ face, shades, props
def ellipsoid_part(b, name, bone, radii, pos, rot, paint, seg, rings):
    ob = b.part(name, bone, LP.bm_ball(radii, seg, rings), paint, LP.M(pos, rot))
    OBSTACLES.append((name, Vector(pos), radii, Euler(tuple(r * D2R for r in rot)).to_matrix()))
    return ob


def build_face(b, push):
    """v01's face. The shades and their bridge go on the Shades bone; `push` is their stand-off from the face."""
    sw = lambda n: ("solid", n)
    shade_parts = []
    for s, n in ((1, "Left"), (-1, "Right")):
        pos, rot = surf(0.48 * s, 5.64, push)
        bmh, scale = LS.bm_heart(0.86, 0.1, n=22, bend=0.36)
        shade_parts.append(b.part("shades" + n, "Shades", bmh, ("heart", scale), LP.M(pos, rot), smooth=False))
        pos, rot = surf(0.8 * s, 5.2, 0.0)
        ellipsoid_part(b, "cheek" + n, "Head", (0.2, 0.06, 0.12), pos, rot, sw("BLUSH"), 8, 5)
        brow = [surf(x * s, z, 0.03)[0] for x, z in ((0.2, 6.17), (0.48, 6.3), (0.76, 6.18))]
        b.part("brow" + n, "Head", LP.bm_tube(brow, 0.045, sides=4), sw("MOLE"), Matrix.Identity(4))
    bridge = [surf(x, z, push + 0.03)[0] for x, z in ((0.1, 5.74), (0.0, 5.78), (-0.1, 5.74))]
    shade_parts.append(b.part("bridge", "Shades", LP.bm_tube(bridge, 0.04, sides=4), sw("RUBY"), Matrix.Identity(4)))
    pos, rot = surf(0.36, 5.0, 0.01)
    ellipsoid_part(b, "mole", "Head", (0.05, 0.03, 0.05), pos, rot, sw("MOLE"), 6, 4)
    pos, rot = surf(0.0, 5.1, 0.04)
    ellipsoid_part(b, "lipTop", "Mouth", (0.3, 0.12, 0.11), pos, rot, sw("LIPS"), 10, 6)
    pos, rot = surf(0.0, 4.96, 0.05)
    ellipsoid_part(b, "lipBottom", "Mouth", (0.26, 0.12, 0.12), pos, rot, sw("LIPS"), 10, 6)
    return shade_parts


def shade_samples(parts):
    pts = []
    for ob in parts:
        me = ob.data
        for p in me.polygons:
            vs = [me.vertices[i].co.copy() for i in p.vertices]
            pts += vs
            pts.append(sum(vs, Vector()) / len(vs))
            pts += [(vs[i] + vs[(i + 1) % len(vs)]) / 2 for i in range(len(vs))]
    return pts


def peek_clearance(pts, pivot, steps=(0.0, 0.2, 0.4, 0.6, 0.8, 1.0), move=None, tilt=None):
    """Smallest gap between the shades and the face (body surface, lips, cheeks, mole) along the slide."""
    move = PEEK_MOVE if move is None else Vector(move)
    tilt = PEEK_TILT if tilt is None else tilt
    worst = {"gap": 9.0}
    for t in steps:
        R = Matrix.Rotation(tilt * t * D2R, 3, "X")
        for p in pts:
            q = pivot + R @ (p - pivot) + move * t
            g = signed_dist(q)
            if g < worst["gap"]:
                worst = {"gap": g, "t": t, "what": "face", "at": [round(c, 3) for c in q]}
            for name, C, rad, Rm in OBSTACLES:
                l = Rm.transposed() @ (q - C)
                k = math.sqrt((l.x / rad[0]) ** 2 + (l.y / rad[1]) ** 2 + (l.z / rad[2]) ** 2)
                g2 = (k - 1.0) * min(rad)
                if g2 < worst["gap"]:
                    worst = {"gap": g2, "t": t, "what": name, "at": [round(c, 3) for c in q]}
    worst["gap"] = round(worst["gap"], 4)
    return worst


def tube_w(W, f):
    return W[0] + (W[1] - W[0]) * f


def limb_radius(c, d, fallback):
    """The body's real radius round a limb axis point c (direction d), measured by rays from the axis, so a cuff or a
    strap sits on the surface instead of sinking into it."""
    u = Vector(d).orthogonal().normalized()
    v = Vector(d).cross(u).normalized()
    rs = []
    for k in range(12):
        a = 2 * math.pi * k / 12
        hit = BVH.ray_cast(c, u * math.cos(a) + v * math.sin(a), 3.0)
        if hit[0] is not None:
            rs.append(hit[3])
    return sum(rs) / len(rs) if len(rs) >= 8 else fallback


def build_limbs(b):
    sw = lambda n: ("solid", n)
    for s, n in ((1, "Left"), (-1, "Right")):
        bone = n + "Arm"
        base, d = mir(ARM_BASE, s), mir(ARM_D, s)
        # the glove caps the arm tip (the metaball tip ends inside it); the cuff rings its opening
        b.part("glove" + n, bone, LP.bm_ball((GLOVE_R, GLOVE_R, GLOVE_R), 10, 7), sw("GLOVE"),
               Matrix.Translation(base + d * GLOVE_AT))
        at = GLOVE_AT - GLOVE_R * 0.88
        R = limb_radius(base + d * at, d, tube_w(ARM_W, at / ARM_LEN)) + 0.02
        b.part("cuff" + n, bone, LS.bm_torus(R, 0.085, 12, 4), sw("GLOVE"), LS.frame_along(base + d * at, d))
        bone = n + "Leg"
        base, foot = mir(LEG_BASE, s), mir(LEG_FOOT, s)
        d = (foot - base).normalized()
        shoe = [(-0.66, 0.0), (0.46, 0.0), (0.46, 0.58), (0.2, 0.55), (-0.25, 0.36), (-0.6, 0.22), (-0.68, 0.11)]
        b.part("shoe" + n, bone, LS.bm_prism_yz(shoe, 0.66, toe=0.62), sw("HEEL"),
               Matrix.Translation(Vector((foot.x, -0.08, 0.0))), bevel=(0.05, 1, "ANGLE"))
        R = limb_radius(base + d * (LEG_LEN - 0.5), d, tube_w(LEG_W, (LEG_LEN - 0.5) / LEG_LEN)) + 0.015
        b.part("strap" + n, bone, LS.bm_torus(R, 0.06, 12, 4), sw("HEEL"), LS.frame_along(base + d * (LEG_LEN - 0.5), d))


def build_boa(b, rng):
    # over the left arm, across the chest, round the right hip to the back, each point laid onto the new surface
    path = [onto((1.62, -0.5, 4.98), 0.2), onto((1.15, -0.75, 4.5), 0.2), onto((0.45, -0.8, 3.85), 0.18),
            onto((-0.3, -0.8, 3.38), 0.18), onto((-0.92, -0.7, 3.0), 0.2), onto((-1.3, -0.3, 2.85), 0.2),
            onto((-1.28, 0.3, 2.88), 0.2), onto((-0.85, 0.7, 3.0), 0.2)]
    b.part("boa", "Spine", LS.bm_boa(path, b.atlas, rng), ("keep",), Matrix.Identity(4))
    end = [onto((1.6, -0.6, 4.9), 0.2), (1.7, -0.66, 4.45), (1.74, -0.62, 4.05)]
    b.part("boaEnd", "LeftArm", LS.bm_boa(end, b.atlas, rng, taper=0.25), ("keep",), Matrix.Identity(4))


# ------------------------------------------------------------------ build, check, export
def build_all(sc, coll, atlas, L, atlas_png, job, log):
    rng = random.Random(job.get("seed", 7))
    b = LS.Builder(sc, coll, atlas, prefix="SG_")
    body, raw, nface, belly = build_body(b, coll, atlas, L, job.get("body_tris", 1800), log)
    log.write("body: %d metaball tris reduced to %d (%d on the face square), belly bottom %.3f\n"
              % (raw, sum(len(p.vertices) - 2 for p in body.data.polygons), nface, belly or -1))
    init_bvh(body)
    pivot = surf(0.0, 5.78, 0.0)[0]          # centre of the bridge, on the face surface just behind the frame
    # the shades' stand-off: the smallest that lets them slide the whole way without cutting the face
    report = None
    for push in [0.02 + 0.01 * k for k in range(14)]:
        n0 = len(b.parts)
        OBSTACLES.clear()
        parts = build_face(b, push)
        report = peek_clearance(shade_samples(parts), pivot)
        report["push"] = round(push, 3)
        log.write("shades push %.3f: %s\n" % (push, json.dumps(report)))
        if report["gap"] >= 0.005:
            break
        for ob in b.parts[n0:]:
            me = ob.data
            bpy.data.objects.remove(ob, do_unlink=True)
            bpy.data.meshes.remove(me)
        del b.parts[n0:]
    pts = shade_samples(parts)
    report["rest_gap"] = peek_clearance(pts, pivot, steps=(0.0,))["gap"]
    for down in (0.35, 0.4):   # how much further the game could slide them
        report["slide_%.2f" % down] = peek_clearance(pts, pivot, move=(0.0, -0.15, -down))
    log.write("shades at rest: gap %.3f; slide 0.35: %s; slide 0.40: %s\n"
              % (report["rest_gap"], json.dumps(report["slide_0.35"]), json.dumps(report["slide_0.40"])))
    LS.build_group(b, "glam", rng)
    build_boa(b, rng)
    build_limbs(b)
    mat = LP.make_material(atlas_png, name=NAME + "_Atlas")
    whole = LP.join_parts(b.parts, name=NAME)
    whole.data.materials.clear()
    whole.data.materials.append(mat)
    LS.BONES = LS.BONES[:6] + [("Shades", "Head", tuple(round(c, 4) for c in pivot))] + LS.BONES[6:]
    rig = LS.make_rig(sc, coll)
    LP.skin(whole, rig)
    return whole, rig, mat, pivot, report, belly


def rbx(v):
    """Blender (x, y, z) -> Roblox (X, Y, Z) = (-x, z, y), as the FBX export maps it."""
    return [round(-v[0], 3) + 0.0, round(v[2], 3) + 0.0, round(v[1], 3) + 0.0]   # + 0.0 turns -0.0 into 0.0


def specs(body, rig, pivot, report, belly):
    me = body.data
    vg = {g.index: g.name for g in body.vertex_groups}
    infl, counts = 0, {}
    for v in me.vertices:
        gs = [g for g in v.groups if g.weight > 1e-4]
        infl = max(infl, len(gs))
        for g in gs:
            counts[vg[g.group]] = counts.get(vg[g.group], 0) + 1
    co = [v.co for v in me.vertices]
    xs, ys, zs = [c.x for c in co], [c.y for c in co], [c.z for c in co]
    lips = [v.co for v in me.vertices if any(vg[g.group] == "Mouth" for g in v.groups)]
    lip_front = min(c.y for c in lips)
    lip_z = sum(c.z for c in lips) / len(lips)
    chest_front = front_y(0.0, 4.0)
    top = max(zs)
    att = {"BeakTip": {"blender": [0.0, round(lip_front - 0.05, 3), round(lip_z, 3)], "parent": "Mouth"},
           "AboveHead": {"blender": [0.0, 0.0, round(top + 0.93, 3)], "parent": "Head"},
           "ChestFx": {"blender": [0.0, round(min(chest_front, -0.9) - 0.35, 3), 4.0], "parent": "Spine"}}
    for a in att.values():
        a["roblox"] = rbx(a["blender"])
    return {
        "tris": sum(len(p.vertices) - 2 for p in me.polygons), "verts": len(me.vertices),
        "height": round(top - min(zs), 3), "floor": round(min(zs), 3), "width": round(max(xs) - min(xs), 3),
        "depth": round(max(ys) - min(ys), 3), "front_y": round(min(ys), 3),
        "belly_bottom": round(belly, 3) if belly is not None else None,
        "max_influences": infl, "weighted_vertices": counts,
        "bones": [{"name": bn.name, "parent": bn.parent.name if bn.parent else None,
                   "blender": [round(c, 3) for c in bn.head_local], "roblox": rbx(bn.head_local)} for bn in rig.data.bones],
        "shades_pivot": {"blender": [round(c, 3) for c in pivot], "roblox": rbx(pivot)},
        "shades_test": {"move_blender": [round(c, 3) for c in PEEK_MOVE], "move_roblox": rbx(PEEK_MOVE),
                        "tilt_deg": PEEK_TILT, "tilt": "top of the frame forward; Roblox CFrame.Angles(math.rad(-20), 0, 0)",
                        "clearance": report},
        "attachments": att, "materials": len(me.materials), "uv_layers": [u.name for u in me.uv_layers],
    }


# ------------------------------------------------------------------ CPU renders at low priority
THREADS = 4
ENGINE = "cycles"     # job "engine": "workbench" gives quick, light shape drafts (flat studio light, texture colours)
_setup = LP.setup_render


def setup_cpu(sc, res, samples):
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
        return
    _setup(sc, res, samples)
    sc.cycles.device = "CPU"
    sc.render.threads_mode = "FIXED"
    sc.render.threads = THREADS
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass


LP.setup_render = setup_cpu


def low_priority():
    try:
        import ctypes
        k32 = ctypes.windll.kernel32
        # a 64-bit pseudo-handle: without these types ctypes truncates it and the call fails silently
        k32.GetCurrentProcess.restype = ctypes.c_void_p
        k32.SetPriorityClass.argtypes = (ctypes.c_void_p, ctypes.c_uint32)
        return bool(k32.SetPriorityClass(k32.GetCurrentProcess(), 0x00004000))   # BELOW_NORMAL
    except Exception:
        return False


def reset_pose(rig):
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()


def main():
    global THREADS, ENGINE
    job = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
    out = job["out"]
    os.makedirs(out, exist_ok=True)
    ver = job.get("version", "v02")
    THREADS = int(job.get("threads", 4))
    ENGINE = job.get("engine", "cycles")
    log = open(os.path.join(out, "_log_gameready_%s.txt" % ver), "w", encoding="utf-8", buffering=1)
    log.write("priority below normal: %s\n" % low_priority())
    t0 = time.time()
    try:
        sc, coll = LS.new_scene("%s_%s" % (NAME, ver), ver)
        with open(job["layout"], encoding="utf-8-sig") as f:
            L = json.load(f)
        atlas = LP.Atlas(L)
        body, rig, mat, pivot, report, belly = build_all(sc, coll, atlas, L, job["atlas"], job, log)
        st = specs(body, rig, pivot, report, belly)
        json.dump(st, open(os.path.join(out, "specs_%s.json" % ver), "w"), indent=1)
        log.write("specs %s\nbuilt in %.1f s\n" % (json.dumps(st), time.time() - t0))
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
            names = job.get("views", ["34", "front", "side", "back34", "card"])
            cam = LS.setup_preview(sc, job.get("res", 900), job.get("samples", 48))
            files = LS.render_views(sc, cam, out, ver, [(n, LS.VIEWS[n][0], LS.VIEWS[n][1]) for n in names])
            log.write("renders %s (%.1f s)\n" % (files, time.time() - t0))
            for pname in job.get("poses", []):   # after the save, so the .blend and the FBX keep the rest pose
                reset_pose(rig)
                LS.pose_rig(rig, POSES[pname])
                files = LS.render_views(sc, cam, out, ver, [(pname, LS.VIEWS["card"][0], LS.VIEWS["card"][1])])
                log.write("pose %s %s\n" % (pname, files))
            reset_pose(rig)
            dia = job.get("diamond_atlas", "")
            if dia:   # the Diamond Stellina: same mesh, the crystal texture
                tex = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE")
                tex.image = bpy.data.images.load(dia, check_existing=True)
                views = [(n, LS.VIEWS[n][0], LS.VIEWS[n][1]) for n in job.get("diamond_views", ["card", "34"])]
                files = LS.render_views(sc, cam, out, ver + "_diamond", views)
                log.write("diamond %s\n" % files)
                if "peek" in job.get("poses", []):
                    LS.pose_rig(rig, POSES["peek"])
                    files = LS.render_views(sc, cam, out, ver + "_diamond", [("peek", LS.VIEWS["card"][0], LS.VIEWS["card"][1])])
                    log.write("diamond pose peek %s\n" % files)
                    reset_pose(rig)
        log.write("done in %.1f s\n" % (time.time() - t0))
    except Exception:
        import traceback
        log.write(traceback.format_exc())
        raise


if __name__ == "__main__" and bpy.app.background:
    main()
