"""Creature glow-up: shared helpers + one builder per creature (Blender 5.3, bpy only).

Units: 1 Blender unit = 1 stud. Z is up, the creature faces -Y (Blender front view),
its own left side is +X. Every builder makes the same pivots as the game's shared
skeleton (hips, spine, neck, head, mouth, armL/armR, legL/legR, tail) so poses work
the same way for every species.
"""
import bpy, bmesh, math, random
from mathutils import Vector, Matrix, Euler

D2R = math.pi / 180.0
FONT_BLACK = r"C:\Windows\Fonts\ariblk.ttf"
FONT_CHALK = r"C:\Windows\Fonts\segoepr.ttf"

# ---------------------------------------------------------------- materials

def _lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


RECOLOR = {}   # beauty pass: one creature's palette upgrades {"#OLD": "#NEW"}, set by render_job around each build


def hexcol(h, a=1.0):
    if RECOLOR:
        h = RECOLOR.get("#" + h.lstrip("#").upper(), h)
    h = h.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    return (_lin(r), _lin(g), _lin(b), a)


_MATS = {}


def reset_materials():
    _MATS.clear()


def mat(hexc, rough=0.55, metal=0.0, emit=0.0, emit_hex=None, coat=0.0, sheen=0.0, name=None):
    key = name or ("m_%s_%.2f_%.2f_%.2f_%.2f_%.2f" % (hexc, rough, metal, emit, coat, sheen))
    m = _MATS.get(key)
    if m is not None and m.name in bpy.data.materials:
        return m
    m = bpy.data.materials.new(key)
    try:
        m.use_nodes = True
    except Exception:
        pass
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = hexcol(hexc)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0:
        b.inputs["Emission Color"].default_value = hexcol(emit_hex or hexc)
        b.inputs["Emission Strength"].default_value = emit
    if coat > 0:
        b.inputs["Coat Weight"].default_value = coat
        b.inputs["Coat Roughness"].default_value = 0.08
    if sheen > 0:
        b.inputs["Sheen Weight"].default_value = sheen
        b.inputs["Sheen Roughness"].default_value = 0.4
    m.diffuse_color = hexcol(hexc)
    _MATS[key] = m
    return m


def ramp_mat(name, stops, coord="OBJ", axis=(0.0, 1.0, 1.0), freq=6.0, mode="STRIPES", rough=0.5, emit=0.0,
             offset=0.0, sheen=0.0):
    """Procedural two-or-more colour material.
    mode STRIPES: sin(freq * dot(axis, objcoord)) -> hard bands (stops = [hexA, hexB]).
    mode GRADIENT: dot(axis, objcoord) + offset -> smooth ramp (stops = [(pos, hex), ...])."""
    if name in _MATS and _MATS[name].name in bpy.data.materials:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    nodes, links = nt.nodes, nt.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = rough
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs[0])
    acc = None
    for i, w in enumerate(axis):
        if w == 0:
            continue
        mm = nodes.new("ShaderNodeMath")
        mm.operation = "MULTIPLY"
        links.new(sep.outputs[i], mm.inputs[0])
        mm.inputs[1].default_value = w * (freq if mode == "STRIPES" else 1.0)
        if acc is None:
            acc = mm
        else:
            ad = nodes.new("ShaderNodeMath")
            ad.operation = "ADD"
            links.new(acc.outputs[0], ad.inputs[0])
            links.new(mm.outputs[0], ad.inputs[1])
            acc = ad
    ramp = nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    if mode == "STRIPES":
        s = nodes.new("ShaderNodeMath")
        s.operation = "SINE"
        links.new(acc.outputs[0], s.inputs[0])
        f = nodes.new("ShaderNodeMath")
        f.operation = "MULTIPLY_ADD"
        links.new(s.outputs[0], f.inputs[0])
        f.inputs[1].default_value = 0.5
        f.inputs[2].default_value = 0.5
        links.new(f.outputs[0], ramp.inputs["Fac"])
        cr.interpolation = "CONSTANT"
        cr.elements[0].position = 0.0
        cr.elements[0].color = hexcol(stops[0])
        cr.elements[1].position = 0.5
        cr.elements[1].color = hexcol(stops[1])
    else:
        src = acc
        if offset:
            ad = nodes.new("ShaderNodeMath")
            ad.operation = "ADD"
            links.new(acc.outputs[0], ad.inputs[0])
            ad.inputs[1].default_value = offset
            src = ad
        links.new(src.outputs[0], ramp.inputs["Fac"])
        cr.interpolation = "LINEAR"
        cr.elements[0].position = stops[0][0]
        cr.elements[0].color = hexcol(stops[0][1])
        cr.elements[1].position = stops[-1][0]
        cr.elements[1].color = hexcol(stops[-1][1])
        for pos, hx in stops[1:-1]:
            el = cr.elements.new(pos)
            el.color = hexcol(hx)
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    if emit > 0:
        links.new(ramp.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit
    if sheen > 0:
        bsdf.inputs["Sheen Weight"].default_value = sheen
        bsdf.inputs["Sheen Roughness"].default_value = 0.4
    _MATS[name] = m
    return m


def radial_stripes_mat(name, hex_a, hex_b, n=8, rough=0.4, coat=0.4):
    """Stripes that run round the object's local Z axis (a striped popcorn bucket): n stripe pairs."""
    if name in _MATS and _MATS[name].name in bpy.data.materials:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = rough
    if coat > 0:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = 0.08
    tc = nodes.new("ShaderNodeTexCoord")
    gt = nodes.new("ShaderNodeTexGradient")
    gt.gradient_type = "RADIAL"
    links.new(tc.outputs["Object"], gt.inputs["Vector"])
    mm = nodes.new("ShaderNodeMath")
    mm.operation = "MULTIPLY"
    mm.inputs[1].default_value = float(n)
    links.new(gt.outputs["Fac"], mm.inputs[0])
    fr = nodes.new("ShaderNodeMath")
    fr.operation = "FRACT"
    links.new(mm.outputs[0], fr.inputs[0])
    ramp = nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.interpolation = "CONSTANT"
    cr.elements[0].position = 0.0
    cr.elements[0].color = hexcol(hex_a)
    cr.elements[1].position = 0.5
    cr.elements[1].color = hexcol(hex_b)
    links.new(fr.outputs[0], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    m.diffuse_color = hexcol(hex_a)
    _MATS[name] = m
    return m


# shared face materials
def M_WHITE():
    return mat("#FFFFFF", rough=0.25, coat=0.3, name="eye_white")


def M_PUPIL():
    return mat("#1A1430", rough=0.12, coat=0.8, name="pupil")


def M_SHINE():
    return mat("#FFFFFF", rough=0.2, emit=3.0, name="shine")


def M_BLUSH():
    return mat("#FF86A6", rough=0.65, name="blush")


def M_MOUTH():
    return mat("#4A1830", rough=0.5, name="mouth")


def M_TONGUE():
    return mat("#FF6F91", rough=0.45, name="tongue")


# ---------------------------------------------------------------- builder

class Creature:
    def __init__(self, cid, offset=(0, 0, 0), coll=None):
        self.cid = cid
        self.coll = coll or bpy.context.scene.collection
        self.off = Vector(offset)
        self.piv = {}
        self.pivW = {}
        self.objs = []
        self.root = self.pivot("root", (0, 0, 0), None)

    # -- plumbing
    def _link(self, ob):
        self.coll.objects.link(ob)
        self.objs.append(ob)
        return ob

    def pivot(self, name, pos, parent="root"):
        e = bpy.data.objects.new("%s_%s" % (self.cid, name), None)
        e.empty_display_size = 0.25
        self._link(e)
        W = Matrix.Translation(self.off + Vector(pos))
        if parent is not None:
            e.parent = self.piv[parent]
            e.matrix_parent_inverse = self.pivW[parent].inverted()
        e.matrix_basis = W
        self.piv[name] = e
        self.pivW[name] = W.copy()
        return e

    def _place(self, ob, Wlocal, parent):
        ob.parent = self.piv[parent]
        ob.matrix_parent_inverse = self.pivW[parent].inverted()
        ob.matrix_basis = Matrix.Translation(self.off) @ Wlocal
        return ob

    @staticmethod
    def M(loc, rot=(0, 0, 0)):
        return Matrix.Translation(Vector(loc)) @ Euler(tuple(r * D2R for r in rot)).to_matrix().to_4x4()

    def _mesh(self, name, bm, material, smooth=True):
        me = bpy.data.meshes.new("%s_%s" % (self.cid, name))
        bm.normal_update()
        bm.to_mesh(me)
        bm.free()
        if smooth:
            me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.materials.append(material)
        ob = bpy.data.objects.new("%s_%s" % (self.cid, name), me)
        return self._link(ob)

    # -- primitives (loc/rot in creature space; rot in degrees)
    def box(self, name, size, loc, material, parent="root", rot=(0, 0, 0), bevel=None, segs=3, W=None):
        sx, sy, sz = size
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            v.co.x *= sx
            v.co.y *= sy
            v.co.z *= sz
        ob = self._mesh(name, bm, material)
        bw = min(size) * 0.22 if bevel is None else bevel
        bw = min(bw, min(size) * 0.48)
        if bw > 0.002:
            md = ob.modifiers.new("Bevel", "BEVEL")
            md.width = bw
            md.segments = segs
            md.limit_method = "NONE"
            try:
                md.harden_normals = True
            except Exception:
                pass
        return self._place(ob, W if W is not None else self.M(loc, rot), parent)

    def ball(self, name, r, loc, material, parent="root", rot=(0, 0, 0), seg=24, rings=14, W=None):
        if isinstance(r, (int, float)):
            r = (r, r, r)
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
        for v in bm.verts:
            v.co.x *= r[0]
            v.co.y *= r[1]
            v.co.z *= r[2]
        ob = self._mesh(name, bm, material)
        return self._place(ob, W if W is not None else self.M(loc, rot), parent)

    def cyl(self, name, r1, depth, loc, material, parent="root", rot=(0, 0, 0), r2=None, seg=24, bevel=0.04, W=None):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r1,
                              radius2=(r1 if r2 is None else r2), depth=depth)
        ob = self._mesh(name, bm, material)
        if bevel > 0:
            md = ob.modifiers.new("Bevel", "BEVEL")
            md.width = min(bevel, r1 * 0.45, depth * 0.45)
            md.segments = 2
            md.limit_method = "ANGLE"
            md.angle_limit = 40 * D2R
            try:
                md.harden_normals = True
            except Exception:
                pass
        return self._place(ob, W if W is not None else self.M(loc, rot), parent)

    def torus(self, name, R, r, loc, material, parent="root", rot=(0, 0, 0), seg=32, rseg=10, W=None, arc=360.0):
        bm = bmesh.new()
        rings = []
        full = abs(arc - 360.0) < 1e-3
        nseg = seg if full else seg + 1
        for i in range(nseg):
            a = (arc * D2R) * i / seg
            ring = []
            for j in range(rseg):
                bb = 2 * math.pi * j / rseg
                x = (R + r * math.cos(bb)) * math.cos(a)
                y = (R + r * math.cos(bb)) * math.sin(a)
                z = r * math.sin(bb)
                ring.append(bm.verts.new((x, y, z)))
            rings.append(ring)
        last = seg if full else seg
        for i in range(last):
            i2 = (i + 1) % nseg if full else i + 1
            for j in range(rseg):
                j2 = (j + 1) % rseg
                bm.faces.new((rings[i][j], rings[i2][j], rings[i2][j2], rings[i][j2]))
        ob = self._mesh(name, bm, material)
        return self._place(ob, W if W is not None else self.M(loc, rot), parent)

    def prism(self, name, pts2d, depth, loc, material, parent="root", rot=(0, 0, 0), bevel=0.06, W=None):
        """Extrude a 2D outline (x, z) along Y (centred). Faces -Y with no rotation."""
        bm = bmesh.new()
        fr = [bm.verts.new((x, -depth / 2, z)) for x, z in pts2d]
        bk = [bm.verts.new((x, depth / 2, z)) for x, z in pts2d]
        bm.faces.new(list(reversed(fr)))
        bm.faces.new(bk)
        n = len(pts2d)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((fr[i], fr[j], bk[j], bk[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        ob = self._mesh(name, bm, material)
        if bevel > 0:
            md = ob.modifiers.new("Bevel", "BEVEL")
            md.width = bevel
            md.segments = 2
            md.limit_method = "ANGLE"
            md.angle_limit = 50 * D2R
            try:
                md.harden_normals = True
            except Exception:
                pass
        return self._place(ob, W if W is not None else self.M(loc, rot), parent)

    def tube(self, name, pts, radius, material, parent="root", radii=None, order=3, caps=True, res=6):
        cu = bpy.data.curves.new("%s_%s" % (self.cid, name), "CURVE")
        cu.dimensions = "3D"
        cu.bevel_depth = radius
        cu.bevel_resolution = 2
        cu.resolution_u = res
        try:
            cu.use_fill_caps = caps
        except Exception:
            pass
        sp = cu.splines.new("NURBS")
        sp.points.add(len(pts) - 1)
        for i, (p, co) in enumerate(zip(sp.points, pts)):
            p.co = (co[0], co[1], co[2], 1.0)
            if radii is not None:
                p.radius = radii[i]
        sp.use_endpoint_u = True
        sp.order_u = max(2, min(order, len(pts)))
        cu.materials.append(material)
        ob = bpy.data.objects.new("%s_%s" % (self.cid, name), cu)
        self._link(ob)
        return self._place(ob, Matrix.Identity(4), parent)

    def text(self, name, body, loc, size, material, parent="root", rot=(90, 0, 0), extrude=0.02, font=FONT_BLACK, W=None):
        cu = bpy.data.curves.new("%s_%s" % (self.cid, name), "FONT")
        cu.body = body
        cu.size = size
        cu.extrude = extrude
        cu.align_x = "CENTER"
        cu.align_y = "CENTER"
        cu.resolution_u = 3
        try:
            cu.font = bpy.data.fonts.load(font, check_existing=True)
        except Exception:
            pass
        cu.materials.append(material)
        ob = bpy.data.objects.new("%s_%s" % (self.cid, name), cu)
        self._link(ob)
        return self._place(ob, W if W is not None else self.M(loc, rot), parent)

    # -- compound helpers
    def eye(self, name, center, r, parent="head", yaw=0.0, pitch=0.0, pupil=0.64, look=(0.0, 0.0),
            iris=None, lid=0.0, lid_mat=None, lid_tilt=0.0, shine=True, depth=0.55, closed=False, lash=None, arc_mat=None):
        """Big cartoon eye facing -Y (turned by yaw/pitch). look = pupil shift in eye radii (x, z).
        lid: 0 = open, 1 = shut (upper lid comes down). closed=True draws a happy closed arc instead."""
        F = self.M(center, (pitch, 0, yaw))

        def at(loc, rot=(0, 0, 0)):
            return F @ self.M(loc, rot)
        if closed:
            pts = []
            for i in range(7):
                t = -1 + 2 * i / 6.0
                pts.append(F @ Vector((t * r * 0.95, -r * 0.35, -r * 0.35 + (1 - t * t) * r * 0.55)))
            self.tube(name + "_arc", [tuple(p - self.off) for p in [Vector(q) + self.off for q in pts]], r * 0.13,
                      arc_mat or M_PUPIL(), parent)
            return
        if BEAUTY:   # beauty pass: shaded sclera, a coloured iris ring, a smaller pupil, a wet cornea (eye_b)
            return eye_b(self, name, F, r, parent, pupil, look, iris, lid, lid_mat, lid_tilt, shine, depth, lash)
        self.ball(name + "_white", (r, r * depth, r), None, M_WHITE(), parent, W=at((0, 0, 0)), seg=28, rings=16)
        px, pz = look[0] * r * 0.35, look[1] * r * 0.35
        if iris:
            self.ball(name + "_iris", (r * pupil * 1.35, r * 0.2, r * pupil * 1.35), None, mat(iris, rough=0.2, coat=0.6),
                      parent, W=at((px, -r * depth * 0.86, pz)), seg=24, rings=12)
        self.ball(name + "_pupil", (r * pupil, r * 0.2, r * pupil), None, M_PUPIL(), parent,
                  W=at((px, -r * depth * 0.93, pz)), seg=24, rings=12)
        if shine:
            self.ball(name + "_shine1", r * 0.2, None, M_SHINE(), parent,
                      W=at((px - r * 0.26, -r * depth * 1.05, pz + r * 0.26)), seg=12, rings=8)
            self.ball(name + "_shine2", r * 0.09, None, M_SHINE(), parent,
                      W=at((px + r * 0.24, -r * depth * 1.05, pz - r * 0.22)), seg=10, rings=6)
        if lid > 0:
            lm = lid_mat or M_WHITE()
            # upper lid: a squashed ball whose lower edge sits at height (1 - 2*lid) * r
            edge = (1.0 - 2.0 * lid) * r
            self.ball(name + "_lid", (r * 1.08, r * depth * 1.12, r * 0.9), None, lm, parent,
                      W=at((0, -r * 0.02, edge + r * 0.9), (0, lid_tilt, 0)), seg=24, rings=12)
        if lash:
            for k in (-1, 0, 1):
                self.box(name + "_lash%d" % (k + 1), (r * 0.09, r * 0.09, r * 0.42), None, mat(lash, rough=0.4), parent,
                         W=at((k * r * 0.45 + r * 0.1, -r * 0.2, r * 1.05), (0, k * 25 + 10, 0)), bevel=r * 0.04, segs=2)

    def brow(self, name, center, length, angle, thick, material, parent="head", yaw=0.0):
        """angle > 0 lifts the outer end."""
        self.box(name, (length, thick * 0.9, thick), center, material, parent, rot=(0, -angle, yaw), bevel=thick * 0.45)

    def smile(self, name, center, width, depth, thick, material, parent="head", open_=False, yaw=0.0):
        F = self.M(center, (0, 0, yaw))
        pts = []
        for i in range(7):
            t = -1 + 2 * i / 6.0
            pts.append(tuple(F @ Vector((t * width / 2, 0, -(1 - t * t) * depth))))
        self.tube(name, pts, thick, material, parent)

    def popcorn(self, name, center, s, parent, rng, palette=("#FFF8E6", "#FFF1C9", "#FFE08A", "#F5C451")):
        if BEAUTY:   # beauty pass: one lumpy popped kernel with a hull fleck, in six flavours (popcorn_b)
            return popcorn_b(self, name, center, s, parent, rng, palette)
        c = Vector(center)
        n = rng.choice((3, 4, 4))
        for i in range(n):
            d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
            if d.length < 1e-3:
                d = Vector((0, 0, 1))
            d.normalize()
            rr = s * rng.uniform(0.42, 0.62)
            self.ball("%s_%d" % (name, i), (rr, rr * rng.uniform(0.8, 1.0), rr * rng.uniform(0.8, 1.0)),
                      tuple(c + d * s * 0.5), mat(rng.choice(palette), rough=0.7, sheen=0.2), parent,
                      rot=(rng.uniform(0, 90), rng.uniform(0, 90), 0), seg=10, rings=7)

    def spring(self, name, p0, p1, radius, turns, wire, material, parent):
        p0, p1 = Vector(p0), Vector(p1)
        ax = (p1 - p0)
        L = ax.length
        ax.normalize()
        u = ax.orthogonal().normalized()
        v = ax.cross(u).normalized()
        pts = []
        n = int(turns * 10) + 1
        for i in range(n):
            t = i / (n - 1)
            a = 2 * math.pi * turns * t
            pts.append(tuple(p0 + ax * (L * t) + (u * math.cos(a) + v * math.sin(a)) * radius))
        self.tube(name, pts, wire, material, parent, order=3, res=4)

    def sparkle(self, name, center, s, material, parent="root", rot=(0, 0, 0)):
        if BEAUTY:   # beauty pass: a flat 4-point star with curved sides instead of two crossed balls
            return star4(self, name, center, s, material, parent, rot)
        self.ball(name + "_a", (s * 0.12, s * 0.12, s), center, material, parent, rot=rot, seg=8, rings=6)
        self.ball(name + "_b", (s, s * 0.12, s * 0.12), center, material, parent, rot=rot, seg=8, rings=6)

    def heart(self, name, center, s, depth, material, parent="root", rot=(0, 0, 0), bevel=0.05):
        pts = []
        for i in range(48):
            t = 2 * math.pi * i / 48
            x = 16 * math.sin(t) ** 3
            z = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
            pts.append((x * s / 16.0, z * s / 16.0))
        return self.prism(name, pts, depth, center, material, parent, rot=rot, bevel=bevel)

    def feathers(self, name, pts, parent, mats, rng, step=0.11, per=7, core_r=0.16, core_mat=None,
                 length=(0.17, 0.27), thick=0.045, flat=0.7):
        """A fluffy feather boa along a polyline: a thin core plus thin feathers sticking out all round."""
        P = [Vector(p) for p in pts]
        samples = []
        for i in range(len(P) - 1):
            a, b = P[i], P[i + 1]
            n = max(1, int((b - a).length / step))
            for j in range(n):
                samples.append((a.lerp(b, j / n), (b - a).normalized()))
        samples.append((P[-1], (P[-1] - P[-2]).normalized()))
        k = 0
        for si, (p, t) in enumerate(samples):
            if core_mat is not None:
                self.ball("%s_core%d" % (name, si), core_r, tuple(p), core_mat, parent, seg=10, rings=6)
            u = t.orthogonal().normalized()
            v = t.cross(u).normalized()
            for f in range(per):
                a = 2 * math.pi * (f + rng.uniform(-0.3, 0.3)) / per + si * 0.7
                d = (u * math.cos(a) + v * math.sin(a) + t * rng.uniform(-0.15, 0.45)).normalized()
                L = rng.uniform(*length)
                q = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
                W = Matrix.Translation(p + d * (core_r * 0.6 + L * 0.55)) @ q
                roll = Matrix.Rotation(rng.uniform(0, math.pi), 4, "Z")
                self.ball("%s_f%d" % (name, k), (thick, thick * flat, L * 0.55), None, rng.choice(mats), parent,
                          W=W @ roll, seg=6, rings=4)
                k += 1

    # -- poses
    def pose(self, name, rx=0.0, ry=0.0, rz=0.0):
        self.piv[name].rotation_euler = Euler((rx * D2R, ry * D2R, rz * D2R))

    def scale_pivot(self, name, s):
        self.piv[name].scale = (s, s, s)

    def move_pivot(self, name, dx=0.0, dy=0.0, dz=0.0):
        self.piv[name].location = self.piv[name].location + Vector((dx, dy, dz))

    def lift(self, dz):
        self.piv["root"].location = self.piv["root"].location + Vector((0, 0, dz))


# ---------------------------------------------------------------- skeleton

def skeleton(c, hips, spine, neck, head, mouth, arm, leg, tail):
    """Same bone set as src/shared/Logic/CreatureSpec (positions in creature space)."""
    c.pivot("hips", hips, "root")
    c.pivot("spine", spine, "hips")
    c.pivot("neck", neck, "spine")
    c.pivot("head", head, "neck")
    c.pivot("mouth", mouth, "head")
    c.pivot("armL", (arm[0], arm[1], arm[2]), "spine")
    c.pivot("armR", (-arm[0], arm[1], arm[2]), "spine")
    c.pivot("legL", (leg[0], leg[1], leg[2]), "hips")
    c.pivot("legR", (-leg[0], leg[1], leg[2]), "hips")
    c.pivot("tail", tail, "hips")


# ---------------------------------------------------------------- avatar (scale)

def build_avatar(c, hero=False):
    skeleton(c, (0, 0, 2), (0, 0, 3), (0, 0, 4), (0, 0, 4.5), (0, 0, 4.4), (1.5, 0, 3.8), (0.5, 0, 2), (0, 0.4, 2))
    g = mat("#A7ABBD", rough=0.6, name="avatar")
    c.box("torso", (2.0, 1.0, 2.0), (0, 0, 3.0), g, "spine", bevel=0.06)
    c.box("head", (1.2, 1.2, 1.0), (0, 0, 4.5), g, "head", bevel=0.25)
    for s, n in ((1, "L"), (-1, "R")):
        c.box("arm" + n, (1.0, 1.0, 2.0), (1.5 * s, 0, 3.0), g, "arm" + n, bevel=0.06)
        c.box("leg" + n, (1.0, 1.0, 2.0), (0.5 * s, 0, 1.0), g, "leg" + n, bevel=0.06)


# ---------------------------------------------------------------- Ciak Ciak Pellicano (Legendary, approved hero)

def build_pellicano(c, hero=False):
    if BEAUTY:   # beauty pass (D-077): the same pelican rebuilt from smooth feathered shapes, same pivots and size
        return build_pellicano_b(c, hero)
    skeleton(c, hips=(0, 0, 3.0), spine=(0, 0, 3.7), neck=(0, -0.55, 4.9), head=(0, -0.7, 5.6),
             mouth=(0, -1.55, 6.33), arm=(1.55, 0.05, 4.75), leg=(0.78, 0.15, 2.3), tail=(0, 1.5, 3.3))
    FEATHER = mat("#F7F4EC", rough=0.6, sheen=0.25)
    CHEST = mat("#FFE7B8", rough=0.6, sheen=0.25)
    WING = mat("#E6E9EF", rough=0.6, sheen=0.25)
    BLACK = mat("#1C1C21", rough=0.45)
    ORANGE = mat("#FF8C28", rough=0.5)
    PATCH = mat("#FFB347", rough=0.5)
    BERET = mat("#C81E2D", rough=0.75, sheen=0.4)
    GOLD = mat("#FFC828", rough=0.28, metal=1.0)
    CHALK = mat("#F2F2F2", rough=0.9, emit=0.15)
    STRIPE = ramp_mat("pell_clapper", ["#1C1C21", "#F2F2F2"], axis=(0.0, 1.0, 1.0), freq=7.5, rough=0.45)
    # glow-up pass 3: soft shading so the body is not a flat white block (warm cream belly -> white top,
    # grey-blue lower wing -> white), and black-tipped stepped primaries as in the Blender brief
    BODYG = ramp_mat("pell_body", [(0.0, "#FFDCA8"), (0.42, "#FFF0D6"), (1.0, "#F9F7F1")], axis=(0.0, 0.0, 0.4),
                     mode="GRADIENT", offset=0.5, rough=0.6, sheen=0.25)
    WINGG = ramp_mat("pell_wing", [(0.0, "#BFC9DB"), (0.55, "#E8EBF1"), (1.0, "#F7F6F2")], axis=(0.0, 0.0, 0.42),
                     mode="GRADIENT", offset=0.5, rough=0.6, sheen=0.25)
    PRIM = ramp_mat("pell_primary", [(0.0, "#1C1C21"), (0.40, "#1C1C21"), (0.52, "#CDD4E1"), (1.0, "#E8EBF1")],
                    axis=(0.0, 0.0, 0.9), mode="GRADIENT", offset=0.5, rough=0.55, sheen=0.2)

    # legs + webbed feet
    for s, n in ((1, "L"), (-1, "R")):
        c.cyl("leg" + n, 0.27, 2.2, (0.78 * s, 0.15, 1.3), ORANGE, "leg" + n)
        c.box("foot" + n, (1.15, 1.45, 0.32), (0.78 * s, -0.3, 0.16), ORANGE, "leg" + n, bevel=0.13)
        for k in (-1, 0, 1):
            c.ball("toe%s%d" % (n, k + 1), (0.2, 0.26, 0.15), (0.78 * s + k * 0.36, -1.0, 0.16), ORANGE, "leg" + n, seg=12, rings=8)
    # pear body
    c.box("belly", (3.15, 2.95, 2.45), (0, 0.1, 3.0), BODYG, "hips", bevel=1.05, segs=4)
    c.box("chest", (2.55, 2.4, 1.65), (0, -0.05, 4.4), FEATHER, "spine", bevel=0.78, segs=4)
    c.ball("bellyplate", (1.05, 0.22, 1.1), (0, -1.3, 3.25), CHEST, "hips", seg=28, rings=14)
    # tail feathers
    c.box("tail1", (1.8, 1.3, 0.35), (0, 1.75, 3.55), FEATHER, "tail", rot=(-25, 0, 0), bevel=0.15)
    c.box("tail2", (1.3, 0.9, 0.32), (0, 2.25, 3.95), BLACK, "tail", rot=(-35, 0, 0), bevel=0.14)
    # wings (arms)
    for s, n in ((1, "L"), (-1, "R")):
        c.box("wing" + n, (0.5, 2.3, 2.35), (1.72 * s, 0.2, 3.85), WINGG, "arm" + n, rot=(0, -6 * s, 0), bevel=0.22)
        for k, (fy, fz, frx) in enumerate(((0.05, 2.75, 6), (0.55, 2.62, 14), (1.05, 2.5, 22))):
            c.box("prim%s%d" % (n, k), (0.44, 0.6, 1.1), (1.79 * s, fy, fz), PRIM, "arm" + n, rot=(frx, -6 * s, 0), bevel=0.2)
        c.ball("hand" + n, 0.01, (1.8 * s, -0.6, 2.9), WING, "arm" + n)  # RightHand/LeftHand mount point
    # neck + big head
    c.box("neck", (1.25, 1.25, 1.4), (0, -0.55, 5.25), FEATHER, "neck", bevel=0.45)
    c.box("head", (2.3, 2.15, 2.25), (0, -0.7, 6.55), FEATHER, "head", bevel=0.62, segs=4)
    # eyes: big, set forward, orange patch ring, grumpy director brows
    for s, n in ((1, "L"), (-1, "R")):
        c.ball("patch" + n, (0.56, 0.2, 0.56), (0.6 * s, -1.68, 6.98), PATCH, "head", seg=24, rings=12)
        c.eye("eye" + n, (0.6 * s, -1.78, 6.98), 0.43, "head", look=(-0.25 * s, -0.15), lid=0.32 if not hero else 0.18,
              lid_mat=FEATHER, lid_tilt=10 * s)
        c.brow("brow" + n, (0.62 * s, -1.9, 7.52 if not hero else 7.62), 0.82, (-18 if not hero else -8) * s, 0.2, BLACK)
    # clapperboard beak: slate (lower, rigid on head) + striped clapper stick (upper, on mouth)
    c.box("slate", (1.55, 3.2, 1.2), (0, -3.25, 5.72), BLACK, "head", bevel=0.12)
    for s in (1, -1):
        rot = (90, 0, 90 * s)
        c.text("ciak%d" % (s + 1), "CIAK!", (0.79 * s, -3.35, 5.86), 0.62, CHALK, "head", rot=rot, extrude=0.01, font=FONT_CHALK)
        c.text("scena%d" % (s + 1), "SCENA 1 - CIAK 15", (0.79 * s, -3.35, 5.33), 0.17, CHALK, "head", rot=rot, extrude=0.005, font=FONT_CHALK)
    c.box("clapper", (1.6, 3.35, 0.42), (0, -3.25, 6.55), STRIPE, "mouth", bevel=0.08)
    c.box("hook", (0.55, 0.45, 0.62), (0, -4.85, 6.38), ORANGE, "mouth", bevel=0.14)
    # popcorn stuck at the beak corner (it has been snacking)
    rng = random.Random(7)
    c.popcorn("pcA", (0.82, -1.95, 5.92), 0.26, "head", rng)
    c.popcorn("pcB", (-0.86, -2.1, 5.75), 0.22, "head", rng)
    # beret (tilted) + stem
    c.cyl("beret", 1.2, 0.36, (0.18, -0.7, 7.78), BERET, "head", rot=(-6, -13, 0), bevel=0.15)
    c.cyl("beretstem", 0.07, 0.32, (0.22, -0.7, 8.04), BERET, "head", rot=(-6, -13, 0), bevel=0.02)
    # gold film-reel medallion on a chain
    c.cyl("medal", 0.58, 0.14, (0, -1.48, 4.42), GOLD, "spine", rot=(90, 0, 0), bevel=0.04)
    for k in range(3):
        a = k * 120 * D2R + 90 * D2R
        c.cyl("medalhole%d" % k, 0.14, 0.05, (0.28 * math.cos(a), -1.56, 4.42 + 0.28 * math.sin(a)), BLACK, "spine", rot=(90, 0, 0), bevel=0.0)
    c.tube("chain", [(0.62, -1.05, 5.2), (0.45, -1.42, 4.9), (0.0, -1.5, 4.95), (-0.45, -1.42, 4.9), (-0.62, -1.05, 5.2)], 0.045, GOLD, "spine")
    # glow-up: a 14 % bigger head and beak on a shorter neck (chibi proportions, same 8.5-stud cap)
    c.scale_pivot("head", 1.14)
    c.move_pivot("head", dz=-0.28)

    if hero:  # "CIAK!": clapper open, head tossed back, wings flared, chalk puff, flying popcorn
        c.pose("mouth", rx=-26)
        c.pose("head", rx=-6)
        c.pose("armL", ry=-28)
        c.pose("armR", ry=28)
        c.pose("legL", rx=-10)
        c.pose("legR", rx=8)
        dust = mat("#FFFFFF", rough=0.9, emit=0.3, name="chalk_dust")
        for i, (x, y, z, r) in enumerate([(0.0, -5.15, 5.9, 0.32), (0.35, -5.35, 6.15, 0.22), (-0.3, -5.3, 6.25, 0.25),
                                          (0.15, -5.55, 5.65, 0.18), (-0.2, -5.1, 5.45, 0.2)]):
            c.ball("dust%d" % i, r, (x, y, z), dust, "head", seg=14, rings=8)
        rng = random.Random(3)
        for i, p in enumerate([(1.3, -4.6, 7.6), (-1.1, -4.2, 7.9), (0.4, -3.6, 8.4), (-1.6, -5.2, 6.9), (1.8, -5.4, 6.6)]):
            c.popcorn("fly%d" % i, p, 0.24, "root", rng)
    return {"rarity": "LEGENDARY", "name": "Ciak Ciak Pellicano", "gag": "CIAK!", "cam": (0.95, -0.8, 0.3)}


# ================================================================ FUNNIER PASS (p5, 2026-12-09)
# Andres asked for funnier creatures: each wave-1 served card gets a second comic beat
# (the frame right after the gag). FUNNIER = False rebuilds the pass-3 look exactly.
FUNNIER = True
# Zap Zap Mantide's served card: True cuts the keyed-out half out of the picture for real (floating eyes and
# tracking markers, a green fringe); False shows deep space inside it instead (the first wave-3 render)
ZAP_CUTOUT = True


def clear_mat(hexc, alpha=0.35, name=None):
    """Glossy and see-through (a snot bubble, drool, sweat)."""
    m = mat(hexc, rough=0.03, coat=1.0, name=name or ("clear_%s_%.2f" % (hexc, alpha)))
    b = m.node_tree.nodes.get("Principled BSDF")
    try:
        b.inputs["Alpha"].default_value = alpha
    except Exception:
        pass
    return m


def soapfilm_mat(name, stops=(("#BFEFFF", 0.0), ("#9FD8FF", 0.35), ("#C9A2FF", 0.55), ("#FF9ED6", 0.72), ("#FFD98A", 0.86),
                                ("#B8FFD8", 1.0))):
    """A cartoon soap bubble: see-through in the middle, a rainbow film glowing toward its edge (by how much the surface
    faces the camera), and a faint gloss for highlights. A glass sphere read as a dark crystal ball instead."""
    m = _cached(name)
    if m:
        return m
    m, nodes, links, out = _bare_mat(name)
    lw = nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.35
    ramp = nodes.new("ShaderNodeValToRGB")
    el = ramp.color_ramp.elements
    el[0].position, el[0].color = stops[0][1], hexcol(stops[0][0])
    el[1].position, el[1].color = stops[-1][1], hexcol(stops[-1][0])
    for hx, pos in stops[1:-1]:
        e = el.new(pos)
        e.color = hexcol(hx)
    links.new(lw.outputs["Facing"], ramp.inputs["Fac"])
    em = nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = 1.15
    links.new(ramp.outputs["Color"], em.inputs["Color"])
    pw = nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = 2.0
    links.new(lw.outputs["Facing"], pw.inputs[0])
    fa = nodes.new("ShaderNodeMath")
    fa.operation = "MULTIPLY_ADD"
    fa.inputs[1].default_value = 0.8
    fa.inputs[2].default_value = 0.08
    links.new(pw.outputs[0], fa.inputs[0])
    tr = nodes.new("ShaderNodeBsdfTransparent")
    gl = nodes.new("ShaderNodeBsdfGlossy")
    gl.inputs["Roughness"].default_value = 0.04
    clear = nodes.new("ShaderNodeMixShader")
    clear.inputs[0].default_value = 0.1
    links.new(tr.outputs[0], clear.inputs[1])
    links.new(gl.outputs[0], clear.inputs[2])
    mix = nodes.new("ShaderNodeMixShader")
    links.new(fa.outputs[0], mix.inputs[0])
    links.new(clear.outputs[0], mix.inputs[1])
    links.new(em.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], out.inputs["Surface"])
    try:
        m.surface_render_method = "BLENDED"
    except Exception:
        pass
    m["beauty_done"] = True
    _MATS[name] = m
    return m


def spiral_eye(c, name, center, r, parent="head", depth=0.55, turns=2.3, spin=1, ink=None, yaw=0.0):
    """Dizzy cartoon eye: the white of the eye with a spiral drawn on its front."""
    F = c.M(center, (0, 0, yaw))
    c.ball(name + "_white", (r, r * depth, r), None, M_WHITE(), parent, W=F, seg=28, rings=16)
    pts = []
    n = int(turns * 16) + 1
    for i in range(n):
        t = i / (n - 1)
        a = spin * 2 * math.pi * turns * t
        rho = r * (0.06 + 0.8 * t)
        x, z = rho * math.cos(a), rho * math.sin(a)
        q = min(0.97, (x * x + z * z) / (r * r))
        pts.append(tuple(F @ Vector((x, -r * depth * math.sqrt(1 - q) - r * 0.05, z))))
    c.tube(name + "_spiral", pts, r * 0.075, ink or M_PUPIL(), parent, order=3, res=3)


def orbit_stars(c, name, center, R, n, size, material, parent="head", tilt=-16.0):
    """Cartoon 'seeing stars': little stars on a tilted ring round the head, with a dotted orbit."""
    T = c.M(center, (tilt, 0, 0))
    for i in range(n):
        a = 2 * math.pi * i / n + 0.35
        p = T @ Vector((R * math.cos(a), R * math.sin(a), 0))
        c.prism("%s%d" % (name, i), star_pts(size), size * 0.4, tuple(p), material, parent, rot=(0, 18 * i, 0), bevel=size * 0.12)
    for k in range(30):
        a = 2 * math.pi * k / 30
        p = T @ Vector((R * math.cos(a), R * math.sin(a), 0))
        c.ball("%s_dot%d" % (name, k), size * 0.1, tuple(p), material, parent, seg=6, rings=4)


def speed_arc(c, name, center, R, a0, a1, radius, material, parent="root", plane=(0, 0, 0)):
    """A tapered motion line along a circular arc (degrees a0 to a1, in the XZ plane turned by `plane`)."""
    T = c.M(center, plane)
    n = 9
    pts, radii = [], []
    for i in range(n):
        t = i / (n - 1)
        a = (a0 + (a1 - a0) * t) * D2R
        pts.append(tuple(T @ Vector((R * math.cos(a), 0, R * math.sin(a)))))
        radii.append(0.12 + 0.88 * math.sin(math.pi * t))
    c.tube(name, pts, radius, material, parent, radii=radii, order=3, res=8)


def rose(c, name, at, s, parent, rot=(0, 0, 0)):
    """A red rose: a cup of petals round a bud, the stem running down local -Z."""
    RED = mat("#D9142F", rough=0.45, sheen=0.5, name="rose_red")
    REDD = mat("#A50D25", rough=0.45, sheen=0.5, name="rose_redd")
    GREEN = mat("#2F9A44", rough=0.5, name="rose_green")
    F = c.M(at, rot)

    def R(x, y, z, rx=0.0, ry=0.0, rz=0.0):
        return F @ c.M((x * s, y * s, z * s), (rx, ry, rz))
    c.ball(name + "_bud", (0.15 * s, 0.15 * s, 0.19 * s), None, REDD, parent, W=R(0, 0, 0.02), seg=14, rings=10)
    for ring, (rad, tilt, sz, n) in enumerate(((0.14, 30, 0.17, 4), (0.22, 52, 0.22, 5))):
        for k in range(n):
            a = 360.0 * k / n + ring * 36
            W = R(0, 0, 0, 0, 0, a) @ Matrix.Translation(Vector((rad * s, 0, -0.03 * s))) @ Euler((0, tilt * D2R, 0)).to_matrix().to_4x4()
            c.ball("%s_pet%d_%d" % (name, ring, k), (0.07 * s, sz * s, sz * 1.05 * s), None, RED if ring else REDD, parent,
                   W=W, seg=12, rings=8)
    for k in range(4):   # green sepals under the bloom
        W = R(0, 0, 0, 0, 0, 90 * k + 45) @ Matrix.Translation(Vector((0.12 * s, 0, -0.2 * s))) @ Euler((0, 110 * D2R, 0)).to_matrix().to_4x4()
        c.ball("%s_sep%d" % (name, k), (0.035 * s, 0.06 * s, 0.13 * s), None, GREEN, parent, W=W, seg=8, rings=6)
    stem = [tuple(F @ Vector((0, 0, -0.18 * s))), tuple(F @ Vector((0.03 * s, 0, -0.8 * s))), tuple(F @ Vector((-0.02 * s, 0, -1.5 * s)))]
    c.tube(name + "_stem", stem, 0.035 * s, GREEN, parent)
    c.ball(name + "_leaf", (0.13 * s, 0.03 * s, 0.07 * s), None, GREEN, parent, W=R(0.11, 0, -0.85, 0, -35, 0), seg=10, rings=6)


def kiss_print(c, name, W, s, material, parent):
    """Red lipstick lips pressed flat on a surface (W: local Y is the surface normal, -Y faces out)."""
    for side in (1, -1):
        c.ball("%s_up%d" % (name, side + 1), (0.12 * s, 0.012, 0.062 * s), None, material, parent,
               W=W @ c.M((0.075 * s * side, 0, 0.035 * s), (0, 14 * side, 0)), seg=14, rings=8)
    c.ball(name + "_lo", (0.17 * s, 0.012, 0.072 * s), None, material, parent, W=W @ c.M((0, 0, -0.065 * s)), seg=16, rings=8)


# ---------------------------------------------------------------- Occhio Occhio Tarsio (Rare)

def build_tarsio(c, hero=False):
    skeleton(c, hips=(0, 0, 1.35), spine=(0, 0, 1.8), neck=(0, -0.05, 2.45), head=(0, -0.1, 2.6),
             mouth=(0, -1.2, 3.62), arm=(0.72, -0.1, 2.25), leg=(0.42, 0.05, 1.25), tail=(0, 0.6, 1.5))
    FUR = mat("#EE9B4C", rough=0.7, sheen=0.35)
    CREAM = mat("#FFE4C2", rough=0.7, sheen=0.3)
    SKIN = mat("#F6BFA0", rough=0.6)
    PINK = mat("#FF9BB5", rough=0.6)
    CARD = mat("#FBFAF5", rough=0.75)
    RED = mat("#FF2E4D", rough=0.08, coat=1.0, emit=0.35)
    CYAN = mat("#1FD3F0", rough=0.08, coat=1.0, emit=0.35)
    STEEL = mat("#C9CED6", rough=0.25, metal=1.0)
    # hand rebuild (p12): a round sculpted head and a soft pear of a body instead of rounded boxes (a teddy in a
    # crate): the head stays huge, its front a little flattened like a real tarsier's face, the cream muzzle and face
    # disc painted on with soft edges, a fluffy ruff at the cheeks; a belly painted on the body; the tarsier's famous
    # long feet as slim feet with long toes that end in round pads, not boxes.
    rb = BEAUTY and REBUILD

    def on_head(p, lift=0.0):   # seats a face detail on the head (the sculpted head moves its surface)
        return Vector(p)

    for s, n in ((1, "L"), (-1, "R")):
        c.cyl("leg" + n, 0.22, 1.1, (0.42 * s, 0.05, 0.75), FUR, "leg" + n)
        if rb:   # a long slim foot and three long toes with round sticky pads
            c.tube("foot" + n, [(0.43 * s, 0.12, 0.2), (0.45 * s, -0.2, 0.15), (0.46 * s, -0.55, 0.13)], 0.15, SKIN, "leg" + n,
                   radii=[1.1, 0.9, 0.85])
            for k in (-1, 0, 1):
                t0 = Vector((0.46 * s + k * 0.08, -0.6, 0.13))
                t1 = t0 + Vector((k * 0.12, -0.3, -0.02))
                c.tube("toe%s%d" % (n, k + 1), [tuple(t0), tuple(t0.lerp(t1, 0.5) + Vector((0, 0, 0.02))), tuple(t1)], 0.055, SKIN,
                       "leg" + n, radii=[1.0, 0.85, 0.8])
                c.ball("toepad%s%d" % (n, k + 1), (0.1, 0.11, 0.07), tuple(t1 + Vector((k * 0.02, -0.06, -0.03))), PINK, "leg" + n,
                       seg=12, rings=8)
        else:
            c.box("foot" + n, (0.55, 1.25, 0.26), (0.45 * s, -0.35, 0.13), SKIN, "leg" + n, bevel=0.11)
            for k in (-1, 0, 1):
                c.ball("toe%s%d" % (n, k + 1), 0.13, (0.45 * s + k * 0.18, -1.0, 0.16), SKIN, "leg" + n, seg=12, rings=8)
    if rb:
        TB_D = Vector((0, -1.0, -0.05)).normalized()

        def tars_belly(p):
            return smoothstep(42.0, 33.0, math.degrees(math.acos(max(-1.0, min(1.0, p.normalized().dot(TB_D))))))
        sculpt_mesh(c, "body", (0, 0.05, 1.78), (0.7, 0.6, 0.7), [((1, 0, -0.5), 0.08, 35.0, 2.0), ((-1, 0, -0.5), 0.08, 35.0, 2.0),
                                                             (tuple(TB_D), 0.05, 40.0, 2.0)],
                    mask_mat("tars_body", "#EE9B4C", "#FFE4C2", rough=0.7, sheen=0.35), "hips", mask_fn=tars_belly, nu=144, nv=96,
                    power=2.2)
    else:
        c.box("body", (1.45, 1.25, 1.35), (0, 0.05, 1.78), FUR, "hips", bevel=0.45)
        c.box("bellyp", (0.95, 0.2, 0.95), (0, -0.56, 1.7), CREAM, "hips", bevel=0.25)
    # long thin arms with long knobbly fingers (the tarsier tell)
    for s, n in ((1, "L"), (-1, "R")):
        c.cyl("arm" + n, 0.13, 1.0, (0.85 * s, -0.15, 1.75), FUR, "arm" + n, rot=(0, 12 * s, 0))
        for k in (-1, 0, 1):
            c.cyl("fing%s%d" % (n, k + 1), 0.05, 0.42, (0.98 * s + k * 0.08, -0.22, 1.08), SKIN, "arm" + n, rot=(0, 12 * s + k * 12, 0), bevel=0.0)
            c.ball("pad%s%d" % (n, k + 1), 0.085, (1.0 * s + k * 0.12, -0.22, 0.86), SKIN, "arm" + n, seg=10, rings=6)
    # tail: long and thin with a tuft
    fun = hero and FUNNIER
    # "more alive" (p10): a 1.15x head, and ONE strong effect: the glasses pop out of the picture in 3D, a jagged comic
    # burst behind them doubled in red and cyan like a 3D film seen without the glasses
    alive = BEAUTY and fun and ALIVE
    c.tube("tail", [(0, 0.6, 1.4), (0, 1.3, 1.2), (0, 1.9, 1.6), (0, 2.1, 2.5), (0, 1.9, 3.1)], 0.07, FUR, "tail")
    for i, (x, y, z, r) in enumerate([(0, 1.9, 3.25, 0.22), (0.12, 1.85, 3.45, 0.17), (-0.1, 1.95, 3.42, 0.16)]):
        k = 1.6 if fun else 1.0   # funnier pass: the fright puffs the tuft up
        c.ball("tuft%d" % i, r * k, (x * k, y, 3.1 + (z - 3.1) * k), CREAM, "tail", seg=14, rings=8)
    # the big head (60 % of the creature)
    if rb:
        THC = Vector((0, -0.1, 3.55))
        TMZ = Vector((0, -0.85, -0.52)).normalized()
        TFACE = Vector((0, -1.0, 0.05)).normalized()

        def tars_face(p):   # a cream muzzle, a soft paler face disc round it
            d = p.normalized()
            muz = smoothstep(30.0, 23.0, math.degrees(math.acos(max(-1.0, min(1.0, d.dot(TMZ))))))
            disc = smoothstep(52.0, 40.0, math.degrees(math.acos(max(-1.0, min(1.0, d.dot(TFACE))))))
            return (disc, muz)
        hl = [(tuple(TMZ), 0.14, (28.0, 16.0, 20.0), 2.0)]
        for s in (1, -1):   # a fluffy ruff at the cheeks, in the silhouette
            hl += [((0.95 * s, -0.25, -0.35), 0.1, 14.0, 1.35), ((0.9 * s, 0.05, -0.5), 0.09, 14.0, 1.35),
                   ((0.8 * s, -0.45, -0.45), 0.08, 13.0, 1.35)]
        _, on_head = sculpt_mesh(c, "head", tuple(THC), (1.22, 1.0, 1.05), hl,
                                 mask_mat("tars_face", "#EE9B4C", "#F6B87A", rough=0.7, sheen=0.35, more=("#FFE4C2",)), "head",
                                 mask_fn=tars_face, nu=192, nv=128, power=2.4)
        c.ball("nose", (0.12, 0.08, 0.09), tuple(on_head((0, -1.36, 3.12), 0.03)), PINK, "head", seg=12, rings=8)
    else:
        c.box("head", (2.45, 2.0, 2.1), (0, -0.1, 3.55), FUR, "head", bevel=0.62, segs=4)
        c.box("muzzle", (1.15, 0.45, 0.72), (0, -1.12, 2.92), CREAM, "head", bevel=0.2)
        c.ball("nose", (0.12, 0.08, 0.09), (0, -1.36, 3.12), PINK, "head", seg=12, rings=8)
    # tall leaf-shaped ears, tipped outward (not round: avoids the three-circle silhouette)
    for s, n in ((1, "L"), (-1, "R")):
        c.ball("ear" + n, (0.42, 0.14, 0.72), (1.05 * s, 0.05, 4.75), FUR, "head", rot=(0, -28 * s, 0), seg=20, rings=10)
        c.ball("earin" + n, (0.28, 0.08, 0.52), (1.03 * s, -0.06, 4.72), PINK, "head", rot=(0, -28 * s, 0), seg=16, rings=8)
        cp = (0.85 * s, -1.08, 2.98)
        c.ball("cheek" + n, (0.24, 0.08, 0.16), tuple(on_head(cp, 0.0)) if rb else cp, M_BLUSH(), "head", seg=12, rings=8)
    # 3D glasses = its eyes (red on its left, cyan on its right), cross-eyed
    gy = -1.26 if not hero else -3.0
    # funnier pass: the glasses boing out up and off to one side, tilted, so its shocked real face shows too
    gyaw = 30 if fun else 0
    G = (Matrix.Translation(Vector((-1.25, -2.6, 4.35) if fun else (0, gy, 3.72)))
         @ Euler((0, (-12 if fun else 0) * D2R, gyaw * D2R)).to_matrix().to_4x4())

    def g(x, y, z=0.0):
        return G @ Vector((x, y, z))
    c.box("frame", (2.75, 0.14, 1.12), None, CARD, "mouth", bevel=0.07, W=G)
    for s, n, M in ((1, "L", RED), (-1, "R", CYAN)):
        c.cyl("lens" + n, 0.5, 0.1, None, M, "mouth", bevel=0.02, W=G @ c.M((0.66 * s, -0.08, 0), (90, 0, 0)))
        # cross-eyed: both pupils slide toward the nose
        c.eye("eye" + n, tuple(g(0.52 * s, -0.16)), 0.27, "mouth", pupil=0.8, look=(-1.1 * s, 0), depth=0.35, yaw=gyaw)
        if not hero:
            c.box("temple" + n, (0.08, 1.4, 0.12), None, CARD, "mouth", bevel=0.03, W=G @ c.M((1.36 * s, 0.72, 0.23)))
    if hero:  # "OCCHIO!": the glasses spring out at you, revealing tiny beady real eyes
        for s in (1, -1):
            if fun and rb:   # the same, seated on the round face
                c.spring("spring%d" % (s + 1), tuple(on_head((0.58 * s, -1.12, 4.08), -0.02)), tuple(g(0.66 * s, 0.08)), 0.2, 5.0, 0.05,
                         STEEL, "head")
                _, BWm = surface_frame(on_head, Vector((0.48 * s, -1.1, 3.72)), -0.02)
                c.ball("beadywhite%d" % (s + 1), (0.2, 0.07, 0.21), None, M_WHITE(), "head", W=BWm, seg=16, rings=10)
                c.ball("beady%d" % (s + 1), 0.085, None, M_PUPIL(), "head", W=BWm @ c.M((0, -0.06, 0)), seg=12, rings=8)
            elif fun:   # springs from the brow; tiny shocked eyes: a pinprick pupil in a white ring
                c.spring("spring%d" % (s + 1), (0.58 * s, -1.12, 4.08), tuple(g(0.66 * s, 0.08)), 0.2, 5.0, 0.05, STEEL, "head")
                c.ball("beadywhite%d" % (s + 1), (0.2, 0.07, 0.21), (0.48 * s, -1.1, 3.72), M_WHITE(), "head", seg=16, rings=10)
                c.ball("beady%d" % (s + 1), 0.085, (0.48 * s, -1.17, 3.72), M_PUPIL(), "head", seg=12, rings=8)
            else:
                sp0 = tuple(on_head((0.66 * s, -1.12, 3.72), -0.02)) if rb else (0.66 * s, -1.12, 3.72)
                c.spring("spring%d" % (s + 1), sp0, tuple(g(0.66 * s, 0.08)), 0.22, 5.0, 0.055, STEEL, "head")
                bq = on_head((0.48 * s, -1.13, 3.75), 0.04) if rb else Vector((0.48 * s, -1.13, 3.75))
                c.ball("beady%d" % (s + 1), 0.11, tuple(bq), M_PUPIL(), "head", seg=12, rings=8)
                c.ball("beadyshine%d" % (s + 1), 0.035, tuple(bq + Vector((-0.03 * s, -0.09, 0.04))), M_SHINE(), "head", seg=8, rings=6)
        if fun:   # it jumps out of its own fur: hair on end, a scream, sweat flying, hands up
            for k, (x, ang) in enumerate([(-0.52, -26), (-0.26, -13), (0.0, 0), (0.26, 13), (0.52, 26)]):
                c.cyl("spike%d" % k, 0.17, 0.75 if k != 2 else 0.9, (x * 1.15, -0.3, 4.88), FUR, "head", rot=(-8, ang, 0),
                      r2=0.0, bevel=0.0, seg=12)
            if rb:   # the scream opens in the sculpted muzzle
                _, MWm = surface_frame(on_head, Vector((0, -1.36, 2.8)), -0.04)
                c.ball("mouthO", (0.19, 0.07, 0.27), None, M_MOUTH(), "head", W=MWm, seg=16, rings=10)
                c.ball("mouthOtongue", (0.11, 0.05, 0.07), None, M_TONGUE(), "head", W=MWm @ c.M((0, -0.03, -0.17)), seg=12, rings=8)
            else:
                c.ball("mouthO", (0.19, 0.07, 0.27), (0, -1.36, 2.8), M_MOUTH(), "head", seg=16, rings=10)
                c.ball("mouthOtongue", (0.11, 0.05, 0.07), (0, -1.39, 2.62), M_TONGUE(), "head", seg=12, rings=8)
            SWEAT = mat("#8FD8FF", rough=0.05, coat=1.0, emit=0.4, name="tear")
            for i, (p, rr) in enumerate([((-1.5, -0.7, 4.55), (0, -35, 0)), ((-1.72, -0.55, 4.1), (0, -60, 0)), ((1.45, -0.75, 4.6), (0, 35, 0))]):
                c.ball("sweat%d" % i, (0.085, 0.085, 0.15), p, SWEAT, "head", rot=rr, seg=12, rings=8)
            c.pose("armL", ry=-140)
            c.pose("armR", ry=140)
            c.pose("head", rx=-4)
            c.lift(0.35)
            if alive:   # ONE strong effect: the 3D pop-out burst behind the flying glasses
                c.scale_pivot("head", 1.15)
                bpy.context.view_layer.update()
                CAMv = Vector((0.75, -1.0, 0.22)).normalized()
                gc = posed(c, "mouth", (-1.25, -2.6, 4.35))
                brng = random.Random(766)

                def burst_pts(Rb, n):
                    pts = []
                    for k in range(2 * n):
                        a = math.pi * k / n + brng.uniform(-0.08, 0.08)
                        rr = Rb * (brng.uniform(0.9, 1.12) if k % 2 == 0 else brng.uniform(0.52, 0.62))
                        pts.append((rr * math.cos(a) * 1.08, rr * math.sin(a) * 1.45))   # taller than wide: it shows above and below the frame
                    return pts
                Rv, Uv = screen_axes(CAMv)
                gc = gc - Rv * 0.3 + Uv * 0.15   # off-centre, away from the face, so it never covers the real eyes
                for k, (hexc, dx, dz, Rb, back) in enumerate((("#FF2E4D", -0.15, 0.05, 1.4, 0.55), ("#1FD3F0", 0.15, -0.05, 1.4, 0.5),
                                                              ("#FFF6C8", 0.0, 0.0, 1.02, 0.42))):
                    BM = mat(hexc, rough=0.4, emit=1.3, emit_hex=hexc, name="tarsio_burst%d" % k)
                    c.prism("popburst%d" % k, burst_pts(Rb, 12), 0.04, None, BM, "root",
                            W=Matrix.Translation(gc + Rv * dx + Uv * dz - CAMv * back) @ facing_front(CAMv), bevel=0.0)
        else:
            c.ball("mouthO", (0.15, 0.06, 0.2), tuple(on_head((0, -1.36, 2.76), -0.02)) if rb else (0, -1.36, 2.76), M_MOUTH(), "head",
                   seg=14, rings=8)
            c.pose("armL", ry=-55)
            c.pose("armR", ry=55)
            c.pose("head", rx=4)
            c.lift(0.25)
    else:
        c.smile("smile", tuple(on_head((0, -1.37, 2.86), 0.01)) if rb else (0, -1.37, 2.86), 0.34, 0.08, 0.035, M_MOUTH())
    return {"rarity": "RARE", "name": "Occhio Occhio Tarsio", "gag": "OCCHIO!",
            "cam": (0.75, -1.0, 0.22) if fun else (1.0, -0.55, 0.16)}


# ---------------------------------------------------------------- Ronf Ronf Bradipo (Rare)

def build_bradipo(c, hero=False):
    skeleton(c, hips=(0, 0, 1.2), spine=(0, 0, 1.9), neck=(0, -0.1, 2.55), head=(0, -0.15, 2.75),
             mouth=(0, -1.15, 3.05), arm=(1.05, -0.05, 2.45), leg=(0.55, 0.0, 0.75), tail=(0, 0.9, 1.0))
    FUR = mat("#7CC79A", rough=0.75, sheen=0.5)      # mossy mint: real sloths grow algae
    FURD = mat("#5FA67C", rough=0.75, sheen=0.5)
    MASK = mat("#FFF0D2", rough=0.7, sheen=0.3)
    FILM = mat("#2B2838", rough=0.35, coat=0.5)
    HOLE = mat("#F4F1E8", rough=0.5)
    CLAW = mat("#FFF4DC", rough=0.4, coat=0.4)
    NOSE = mat("#5A3A2E", rough=0.35, coat=0.5)
    VELVET = mat("#D7263D", rough=0.8, sheen=0.6)
    GOLD = mat("#FFC828", rough=0.3, metal=1.0)
    CAP = ramp_mat("brad_cap", ["#4C6FFF", "#F4F6FF"], axis=(0.0, 0.0, 1.0), freq=9.0, rough=0.8)
    POM = mat("#F4F6FF", rough=0.9, sheen=0.6)
    # "more alive" (p10): a 1.12x head lolling sideways into the snore, and ONE strong effect: the snot bubble swells
    # to the size of its head, a real soap film with rainbow colours swirling round it
    alive = BEAUTY and hero and ALIVE and FUNNIER
    # hand rebuild (p12): no more beveled boxes. One round sculpted head with shaggy side tufts and a painted cream face
    # mask (wide round the eyes, narrow at the chin); the film-strip eye patches bend round the face (surface_box); a
    # round pear body with shoulder shag and a cream belly; long tapered arms with three big hooked sloth claws over the
    # pillow; round haunches with curved toe claws.
    rb = BEAUTY and REBUILD

    def on_head(p, lift=0.0):   # seats a face detail on the head (the sculpted head moves its surface)
        return Vector(p)
    if rb:
        HC = Vector((0, -0.12, 3.4))

        def sloth_face(p):
            u = math.degrees(math.atan2(p.x, -p.y))
            v = math.degrees(math.atan2(p.z, math.hypot(p.x, p.y)))
            lim = 62.0 - 24.0 * smoothstep(0.0, -45.0, v) - 14.0 * smoothstep(15.0, 40.0, v)
            return smoothstep(lim + 4.0, lim - 4.0, abs(u)) * smoothstep(40.0, 34.0, v) * smoothstep(-64.0, -57.0, v)
        lobes = [((0, -1.0, -0.3), 0.14, (32.0, 18.0, 26.0), 2.0)]          # a soft snout
        for s in (1, -1):
            lobes += [((0.75 * s, -0.62, -0.25), 0.08, 28.0, 2.0),          # full cheeks
                      ((0.98 * s, 0.05, 0.1), 0.15, 13.0, 1.35),            # shaggy tufts at the sides of the head
                      ((0.92 * s, 0.2, -0.32), 0.12, 12.0, 1.35),
                      ((0.86 * s, -0.12, 0.45), 0.1, 12.0, 1.35)]
        _, on_head = sculpt_mesh(c, "head", tuple(HC), (1.14, 0.98, 0.92), lobes,
                                 mask_mat("brad_face", "#7CC79A", "#FFF0D2"), "head", mask_fn=sloth_face, nu=224, nv=144)

        def body_paint(p):
            u = math.degrees(math.atan2(p.x, -p.y))
            v = math.degrees(math.atan2(p.z, math.hypot(p.x, p.y)))
            return smoothstep(44.0, 36.0, abs(u)) * smoothstep(34.0, 26.0, v) * smoothstep(-58.0, -50.0, v)
        blobes = [((0, -1.0, -0.3), 0.1, 40.0, 2.0), ((0, 1.0, 0.3), 0.1, 16.0, 1.4)]
        for s in (1, -1):
            blobes += [((0.9 * s, 0.1, 0.55), 0.13, 14.0, 1.35), ((0.75 * s, 0.45, 0.75), 0.1, 13.0, 1.35),
                       ((0.5 * s, 0.85, -0.2), 0.08, 14.0, 1.4), ((1.0 * s, 0.0, -0.1), 0.08, 16.0, 1.4)]
        sculpt_mesh(c, "body", (0, 0.05, 1.62), (1.18, 1.0, 1.08), blobes, mask_mat("brad_body", "#7CC79A", "#FFF0D2"),
                    "hips", mask_fn=body_paint, nu=192, nv=128)
        for s, n in ((1, "L"), (-1, "R")):   # round haunches, a soft foot, three curved toe claws
            c.ball("haunch" + n, (0.46, 0.5, 0.46), (0.55 * s, -0.02, 0.5), FURD, "leg" + n, seg=24, rings=14)
            c.ball("foot" + n, (0.32, 0.4, 0.18), (0.58 * s, -0.3, 0.17), FURD, "leg" + n, seg=20, rings=10)
            for k in (-1, 0, 1):
                b0 = Vector((0.58 * s + k * 0.15, -0.6, 0.16))
                c.tube("toe%s%d" % (n, k + 1), [tuple(b0), tuple(b0 + Vector((0.0, -0.2, -0.02))), tuple(b0 + Vector((0.0, -0.32, -0.12)))],
                       0.06, CLAW, "leg" + n, radii=[1.0, 0.7, 0.2])
    else:
        for s, n in ((1, "L"), (-1, "R")):
            c.box("leg" + n, (0.62, 0.7, 0.75), (0.55 * s, -0.05, 0.38), FURD, "leg" + n, bevel=0.25)
            for k in (-1, 0, 1):
                c.cyl("toe%s%d" % (n, k + 1), 0.07, 0.3, (0.55 * s + k * 0.17, -0.45, 0.08), CLAW, "leg" + n, rot=(90, 0, 0), r2=0.03, bevel=0.0)
        c.box("body", (2.3, 1.9, 2.05), (0, 0.05, 1.65), FUR, "hips", bevel=0.8, segs=4)
        c.box("belly", (1.5, 0.25, 1.35), (0, -0.88, 1.55), MASK, "hips", bevel=0.4)
    c.ball("tail", 0.3, (0, 0.95, 1.0), FURD, "tail", seg=14, rings=8)
    # head + face mask + film-strip eye stripes
    if not rb:
        c.box("head", (2.25, 1.85, 1.75), (0, -0.15, 3.45), FUR, "head", bevel=0.65, segs=4)
        c.box("mask", (1.95, 0.3, 1.25), (0, -1.0, 3.38), MASK, "head", bevel=0.4)
    for s, n in ((1, "L"), (-1, "R")):
        rot = (0, 26 * s, 0)   # outer ends droop (sleepy); the other way round reads as angry brows
        ang = 26 * s * D2R
        # droopy strips of film: the sloth's eye patches, sprocket holes along both edges
        if rb:   # the strip bends round the round face, its holes sit on it
            FW = c.M((0.56 * s, -1.1, 3.56), rot)
            surface_box(c, "film" + n, (1.18, 0.07, 0.42), FW, FILM, "head", on_head, lift=-0.015)
            for k in range(5):
                for row in (1, -1):
                    hp = FW @ Vector((-0.42 + k * 0.21, -0.035, row * 0.14))
                    _, HWm = surface_frame(on_head, hp, 0.06, spin=26 * s)
                    c.box("hole%s%d%d" % (n, k, row + 1), (0.08, 0.03, 0.05), None, HOLE, "head", W=HWm, bevel=0.01, segs=1)
        else:
            c.box("film" + n, (1.1, 0.1, 0.36), (0.55 * s, -1.17, 3.5), FILM, "head", rot=rot, bevel=0.04)
            for k in range(5):
                for row in (1, -1):
                    lx = (-0.4 + k * 0.2)
                    lz = row * 0.125
                    wx = 0.55 * s + lx * math.cos(ang) + lz * math.sin(ang)
                    wz = 3.5 - lx * math.sin(ang) + lz * math.cos(ang)
                    c.box("hole%s%d%d" % (n, k, row + 1), (0.08, 0.03, 0.05), (wx, -1.23, wz), HOLE, "head", rot=rot, bevel=0.01, segs=1)
        if hero:
            ec = tuple(on_head((0.52 * s, -1.2, 3.58), 0.075)) if rb else (0.5 * s, -1.26, 3.52)
            c.eye("eye" + n, ec, 0.19 if rb else 0.17, "head", closed=True, arc_mat=MASK)
            tc = tuple(on_head((0.84 * s, -1.1, 3.28), 0.05)) if rb else (0.82 * s, -1.24, 3.3)
            c.ball("tear" + n, (0.07, 0.05, 0.1), tc, mat("#8FD8FF", rough=0.05, coat=1.0, emit=0.4, name="tear"), "head", seg=12, rings=8)
        else:
            c.eye("eye" + n, tuple(on_head((0.5 * s, -1.2, 3.52), 0.08)) if rb else (0.5 * s, -1.21, 3.52), 0.2, "head",
                  pupil=0.62, look=(0, -0.3), lid=0.5, lid_mat=FUR, depth=0.5)
    c.ball("nose", (0.24, 0.14, 0.17), tuple(on_head((0, -1.2, 3.2), 0.05)) if rb else (0, -1.2, 3.22), NOSE, "head", seg=16, rings=10)
    for s in (1, -1):
        c.ball("cheek%d" % (s + 1), (0.2, 0.07, 0.13), tuple(on_head((0.75 * s, -1.15, 3.1), 0.0)) if rb else (0.75 * s, -1.15, 3.12),
               M_BLUSH(), "head", seg=12, rings=8)
    if hero:  # huge yawn + sleep bubbles
        c.ball("yawn", (0.3, 0.12, 0.5), tuple(on_head((0, -1.1, 2.82), -0.03)) if rb else (0, -1.16, 2.78), M_MOUTH(), "mouth", seg=20, rings=10)
        c.ball("yawntongue", (0.2, 0.08, 0.12), tuple(on_head((0, -1.15, 2.5), 0.0)) if rb else (0, -1.24, 2.42), M_TONGUE(), "mouth",
               seg=14, rings=8)
        ZM = mat("#FFFFFF", rough=0.4, emit=0.6, name="zzz")
        for i, (x, z, sz) in enumerate([(1.35, 4.35, 0.42), (1.85, 4.95, 0.58), (2.45, 5.7, 0.78)]):
            c.text("z%d" % i, "Z", (x, -0.9, z), sz, ZM, "root", rot=(90, 0, -12), extrude=0.06)
        if FUNNIER:   # funnier pass: asleep mid-yawn, a snot bubble swelling with every RONF, a drip of drool
            BUB = clear_mat("#A8DEFF", 0.42, name="brad_bubble")
            RIMW = clear_mat("#FFFFFF", 0.75, name="brad_bubble_rim")
            nostril = on_head((0.11, -1.25, 3.2), 0.05) if rb else Vector((0.11, -1.31, 3.2))
            # alive: well over half its head wide, sagging down to the side so the closed eyes stay clear
            # (0.95 wide out to the side covered a whole lens: a face behind a glass ball)
            d = Vector((0.85, -0.25, -0.46)).normalized() if alive else Vector((0.85, -0.45, -0.3)).normalized()
            BR = 0.68 if alive else 0.42
            if rb and alive:   # the bubble hangs down in front of the yawn (seen through the film), below the eyes,
                d = Vector((0.45, -0.55, -0.72)).normalized()   # so both film-strip eyes stay clear
                BR = 0.6
            bc = nostril + d * BR
            c.ball("snotneck", (0.07, 0.07, 0.06), tuple(nostril + d * 0.03), BUB, "head", seg=10, rings=6)
            c.ball("snot", BR, tuple(bc), soapfilm_mat("brad_bubble_film") if alive else BUB, "head", seg=48 if alive else 32,
                   rings=28 if alive else 18)
            # a cartoon outline and two glints so it reads as a bubble, not a lens
            k = BR / 0.42
            c.torus("snotrim", BR - 0.005, 0.016 * (1.6 if alive else 1.0), None, RIMW, "head", seg=64 if alive else 40, rseg=6,
                    W=Matrix.Translation(bc) @ facing(Vector((0.55, -1.0, 0.45))))
            c.ball("snotshine", (0.12 * k, 0.03 * k, 0.07 * k), tuple(bc + Vector((-0.16, -0.34, 0.18)) * k), M_SHINE(), "head",
                   rot=(0, 30, 0), seg=10, rings=6)
            c.ball("snotshine2", 0.04 * k, tuple(bc + Vector((0.17, -0.33, -0.14)) * k), M_SHINE(), "head", seg=8, rings=6)
            if alive:   # a window glint curving round the film, and a few tiny droplets about to fly
                arc = [bc + (Vector((-0.42, -0.86, 0.3)).normalized() * math.cos(a) + Vector((0, 0.3, 1.0)).normalized() * math.sin(a)) * (BR * 1.01)
                       for a in [math.radians(x) for x in range(18, 75, 8)]]
                c.tube("snotglint", [tuple(p) for p in arc], 0.028, M_SHINE(), "head", radii=[0.3, 0.8, 1.0, 1.0, 0.8, 0.5, 0.3, 0.2])
                DROPW = clear_mat("#CDEFFF", 0.6, name="brad_drool")
                for j, off in enumerate(((1.15, -0.3, 0.55), (1.3, -0.1, -0.2), (0.75, -0.6, 0.98))):
                    c.ball("snotdrop%d" % j, 0.05 + 0.015 * j, tuple(bc + Vector(off) * BR), DROPW, "head", seg=10, rings=6)
            DROOL = clear_mat("#CDEFFF", 0.6, name="brad_drool")
            if rb:   # the drool starts on the sculpted lip
                q0 = on_head((0.24, -1.15, 2.52), 0.02)
                c.tube("drool", [tuple(q0), tuple(q0 + Vector((0.03, -0.03, -0.18))), tuple(q0 + Vector((0.04, -0.04, -0.34)))], 0.035,
                       DROOL, "mouth")
                c.ball("drooldrop", (0.07, 0.065, 0.1), tuple(q0 + Vector((0.04, -0.04, -0.4))), DROOL, "mouth", seg=12, rings=8)
            else:
                c.tube("drool", [(0.24, -1.24, 2.5), (0.27, -1.27, 2.32), (0.28, -1.28, 2.16)], 0.035, DROOL, "mouth")
                c.ball("drooldrop", (0.07, 0.065, 0.1), (0.28, -1.28, 2.1), DROOL, "mouth", seg=12, rings=8)
    else:
        c.smile("smile", tuple(on_head((0, -1.15, 3.0), 0.02)) if rb else (0, -1.17, 3.0), 0.36, 0.06, 0.035, M_MOUTH())
    # sleeping cap, drooping to one side, with a pom-pom
    c.cyl("capband", 0.98, 0.3, (0.05, -0.15, 4.25), POM, "head", rot=(0, -8, 0), bevel=0.12)
    c.tube("cap", [(0.05, -0.15, 4.3), (0.0, -0.15, 4.95), (-0.55, -0.15, 5.25), (-1.2, -0.2, 4.95), (-1.45, -0.25, 4.45)],
           1.0, CAP, "head", radii=[0.92, 0.7, 0.42, 0.22, 0.12], order=3, res=12)
    c.ball("pom", 0.28, (-1.48, -0.25, 4.3), POM, "head", seg=16, rings=10)
    # long arms hugging a red cinema-seat cushion with a gold "F7" plate (Love in Row F)
    for s, n in ((1, "L"), (-1, "R")):
        if rb:   # a long tapered arm round the pillow and three big hooked claws over its front
            wr = Vector((0.72 * s, -1.62, 1.68))
            c.tube("arm" + n, [(1.0 * s, -0.1, 2.3), (1.2 * s, -0.85, 1.85), tuple(wr)], 0.3, FUR, "arm" + n, radii=[1.0, 0.82, 0.62])
            c.ball("hand" + n, (0.2, 0.18, 0.2), tuple(wr), FURD, "arm" + n, seg=16, rings=10)
            for k in (-1, 0, 1):
                b0 = wr + Vector((-0.08 * s, -0.12, 0.12 * k))
                b1 = b0 + Vector((-0.3 * s, -0.14, -0.02))
                c.tube("claw%s%d" % (n, k + 1), [tuple(b0), tuple(b1), tuple(b1 + Vector((-0.16 * s, 0.02, -0.12)))], 0.075, CLAW,
                       "arm" + n, radii=[1.0, 0.75, 0.2])
            continue
        c.cyl("arm" + n, 0.24, 1.55, (1.05 * s, -0.55, 1.95), FUR, "arm" + n, rot=(55, 0, -35 * s))
        for k in (-1, 0, 1):
            c.cyl("claw%s%d" % (n, k + 1), 0.08, 0.5, (0.45 * s + k * 0.03, -1.6, 1.55 + k * 0.17), CLAW, "arm" + n, rot=(0, 90 * s, 0), r2=0.02, bevel=0.0)
    # a puffy pillow (cinema velvet piping) with the seat tag "F7" from Love in Row F
    PILLOW = mat("#FFF6E6", rough=0.85, sheen=0.6)
    c.ball("cushion", (1.05, 0.4, 0.68), (0, -1.4, 1.55), PILLOW, "spine", seg=28, rings=14)
    for s in (1, -1):
        for t in (1, -1):
            c.ball("corner%d%d" % (s + 1, t + 1), (0.22, 0.16, 0.16), (0.88 * s, -1.4, 1.55 + 0.5 * t), PILLOW, "spine", seg=12, rings=8)
    c.ball("tuftbtn", 0.09, (0, -1.8, 1.55), VELVET, "spine", seg=12, rings=8)
    c.box("plate", (0.42, 0.06, 0.24), (0.55, -1.77, 1.15), GOLD, "spine", rot=(0, 12, 0), bevel=0.03)
    c.text("plateTxt", "F7", (0.55, -1.81, 1.15), 0.16, mat("#3A2A10", rough=0.4), "spine", rot=(90, 0, 12), extrude=0.004)
    if hero:
        if alive:   # a bigger head lolling over to one side, fast asleep
            c.scale_pivot("head", 1.25 if rb else 1.12)
            c.pose("head", rx=-14, ry=9)
        else:
            c.pose("head", rx=-14)
        c.pose("neck", rx=-4)
    return {"rarity": "RARE", "name": "Ronf Ronf Bradipo", "gag": "RONF...", "cam": (0.55, -1.0, 0.25)}


# ---------------------------------------------------------------- Clic Clic Lucciola (Rare)

def build_lucciola(c, hero=False):
    skeleton(c, hips=(0, 0, 1.3), spine=(0, 0, 1.9), neck=(0, -0.05, 2.6), head=(0, -0.1, 2.75),
             mouth=(0, -1.0, 3.0), arm=(0.72, -0.1, 2.35), leg=(0.38, 0.0, 1.0), tail=(0, 0.6, 1.4))
    NAVY = mat("#33418A", rough=0.45, coat=0.4)
    NAVYD = mat("#252F66", rough=0.45, coat=0.4)
    THORAX = mat("#FFB23F", rough=0.5)
    SHELL = mat("#F0353A", rough=0.15, coat=1.0)
    GLOW = mat("#F2FF6E", rough=0.4, emit=(9.0 if hero else 2.5), emit_hex="#F6FF8A", name="luc_glow")
    GLOWBODY = mat("#E8F76A", rough=0.4, emit=(2.0 if hero else 0.8), name="luc_glowbody")
    SILVER = mat("#DDE3EA", rough=0.15, metal=1.0)
    LANYARD = mat("#2A7BFF", rough=0.5)
    CARD = mat("#FFFFFF", rough=0.6)
    INK = mat("#1C1C21", rough=0.5)
    # "more alive" (p10): a 1.2x head (bigger dizzy eyes), and ONE strong effect: the flash goes off for real, a burst
    # of light rays round the bulb on a big soft glow behind its head
    alive = BEAUTY and hero and ALIVE and FUNNIER
    # hand rebuild (p12): a bug, not a stack of rounded boxes: one round glossy head (a little square, cartoon-like) with
    # soft cheeks, one round body with its orange chest painted on, smooth teardrop wing cases on the back, slim legs
    # with knees, and the two extra tiny arms joined to the body.
    rb = BEAUTY and REBUILD

    def on_head(p, lift=0.0):   # seats a face detail on the head (the sculpted head moves its surface)
        return Vector(p)

    for s, n in ((1, "L"), (-1, "R")):
        if rb:   # a slim leg with a knee bent a little forward, on the same round boots
            c.tube("leg" + n, [(0.36 * s, 0.03, 1.2), (0.42 * s, -0.08, 0.66), (0.38 * s, -0.02, 0.24)], 0.115, NAVYD, "leg" + n,
                   radii=[1.25, 0.85, 0.85])
            c.ball("knee" + n, 0.125, (0.42 * s, -0.08, 0.66), NAVYD, "leg" + n, seg=14, rings=8)
        else:
            c.cyl("leg" + n, 0.13, 0.85, (0.38 * s, 0.0, 0.6), NAVYD, "leg" + n)
        c.ball("foot" + n, (0.28, 0.4, 0.17), (0.38 * s, -0.15, 0.16), NAVYD, "leg" + n, seg=16, rings=10)
    if rb:
        LC_D = Vector((0, -1.0, 0.08)).normalized()

        def luc_chest(p):   # wide enough to show past the camera on both sides, as the old chest plate did
            return smoothstep(64.0, 52.0, math.degrees(math.acos(max(-1.0, min(1.0, p.normalized().dot(LC_D))))))
        LBM = mask_mat("luc_body", "#33418A", "#FFB23F", rough=0.45, sheen=0.25)
        LBM.node_tree.nodes.get("Principled BSDF").inputs["Coat Weight"].default_value = 0.4
        sculpt_mesh(c, "body", (0, 0.05, 1.85), (0.72, 0.64, 0.76), [(tuple(LC_D), 0.06, 40.0, 2.0)], LBM, "hips",
                    mask_fn=luc_chest, nu=160, nv=112, power=2.3)
        WING = wing_mat("luc_wing", alpha=0.6, glow=0.85) if hero else None
        up_pts = [(0.0, 0.0), (0.2, 0.16), (0.6, 0.3), (1.05, 0.34), (1.45, 0.26), (1.68, 0.1), (1.7, -0.04), (1.52, -0.16),
                  (1.05, -0.2), (0.55, -0.15), (0.18, -0.07)]
        for s, n in ((1, "L"), (-1, "R")):
            if hero:   # CLIC!: the wing cases flick open and the see-through rainbow wings buzz out from under them
                far = s < 0   # the far side (screen left): spread wider and less far back, or the head hides it
                c.ball("shell" + n, (0.36, 0.22, 0.8), (0.62 * s, 0.6, 2.0) if far else (0.5 * s, 0.74, 2.02), SHELL, "spine",
                       rot=(18, -30 * s, -14 * s), seg=28, rings=18)
                for k, (dz, L) in enumerate(((0.32, 1.0), (-0.14, 0.74))):
                    if far:   # out to the side under the head's edge (the head hides anything spread further back)
                        L = L * 1.2
                        d = Vector((-0.95, -0.25, 0.1 if k == 0 else -0.25))
                        root = Vector((-0.3, 0.55, 2.35 - 0.1 * k))
                    else:
                        d = Vector((0.95 * s, 0.32, dz))
                        root = Vector((0.17 * s, 0.66, 2.42 - 0.1 * k))
                    Ww = blade_W(root, d, Vector((0, -1, 0)))
                    pts = [(x * L, -s * z * L) for x, z in up_pts]
                    c.prism("wing%s%d" % (n, k), pts, 0.012, None, WING, "spine", W=Ww, bevel=0.0)
                    for j, (vx, vz) in enumerate(((1.5, 0.14), (1.15, -0.13), (0.85, 0.27))):   # dark veins fanning out
                        v0, v1 = Vector((0.06 * L, 0, 0)), Vector((vx * L, 0, -s * vz * L))
                        vm = v0.lerp(v1, 0.5) + Vector((0, 0, -s * 0.03 * L))
                        c.tube("wingvein%s%d%d" % (n, k, j), [tuple(Ww @ v0), tuple(Ww @ vm), tuple(Ww @ v1)], 0.011, NAVYD, "spine")
            else:   # teardrop wing cases, splayed a touch at the bottom
                c.ball("shell" + n, (0.36, 0.22, 0.8), (0.33 * s, 0.56, 1.98), SHELL, "spine", rot=(8, 0, -9 * s), seg=28, rings=18)
            c.tube("miniarm" + n, [(0.5 * s, -0.32, 1.72), (0.68 * s, -0.42, 1.66), (0.72 * s, -0.47, 1.57)], 0.05, NAVYD, "spine")
            c.ball("minihand" + n, (0.1, 0.1, 0.1), (0.72 * s, -0.48, 1.53), NAVYD, "spine", seg=10, rings=6)
    else:
        c.box("body", (1.35, 1.2, 1.4), (0, 0.05, 1.85), NAVY, "hips", bevel=0.42)
        c.box("thorax", (1.0, 0.24, 0.9), (0, -0.55, 1.95), THORAX, "spine", bevel=0.22)
        for s, n in ((1, "L"), (-1, "R")):  # glossy red wing cases on the back
            c.box("shell" + n, (0.68, 0.5, 1.45), (0.36 * s, 0.62, 1.95), SHELL, "spine", rot=(0, 0, -8 * s), bevel=0.24)
            c.ball("minihand" + n, (0.12, 0.12, 0.12), (0.72 * s, -0.45, 1.55), NAVYD, "spine", seg=10, rings=6)  # 2 extra tiny arms
    # big round head with huge eyes
    if rb:
        LF_D = Vector((0, -0.92, -0.4)).normalized()

        def luc_face(p):   # a lighter periwinkle round the mouth and cheeks, so the face reads off the dark head
            return 0.85 * smoothstep(40.0, 28.0, math.degrees(math.acos(max(-1.0, min(1.0, p.normalized().dot(LF_D))))))
        LHM = mask_mat("luc_head", "#33418A", "#5B6DC4", rough=0.45, sheen=0.25)
        LHM.node_tree.nodes.get("Principled BSDF").inputs["Coat Weight"].default_value = 0.4
        _, on_head = sculpt_mesh(c, "head", (0, -0.1, 3.5), (1.0, 0.86, 0.84),
                                 [((0.85, -0.45, -0.35), 0.06, 25.0, 2.0), ((-0.85, -0.45, -0.35), 0.06, 25.0, 2.0)], LHM, "head",
                                 mask_fn=luc_face, nu=176, nv=112, power=2.6)
    else:
        c.box("head", (2.0, 1.75, 1.7), (0, -0.1, 3.5), NAVY, "head", bevel=0.62, segs=4)

    def eye_at(s):
        p = (0.45 * s, -0.98, 3.62)
        return tuple(on_head(p, -0.02)) if rb else p
    if hero and FUNNIER:   # funnier pass: CLIC! ... and the flash went off right over its own eyes
        for s, n in ((1, "L"), (-1, "R")):
            spiral_eye(c, "eye" + n, eye_at(s), 0.44, "head", spin=s)
        orbit_stars(c, "dizzy", (0, -0.1, 4.3), 1.42, 5, 0.2, mat("#FFE14D", rough=0.3, emit=2.5, name="dizzy_star"), "head")
    elif hero:
        c.eye("eyeL", eye_at(1), 0.44, "head", look=(0.0, 0.25))
        c.eye("eyeR", eye_at(-1), 0.44, "head", closed=True)  # aiming wink
    else:
        for s, n in ((1, "L"), (-1, "R")):
            c.eye("eye" + n, eye_at(s), 0.44, "head", look=(0.0, 0.35))
    for s in (1, -1):
        cp = (0.78 * s, -0.93, 3.12)
        c.ball("cheek%d" % (s + 1), (0.18, 0.06, 0.12), tuple(on_head(cp, 0.0)) if rb else cp, M_BLUSH(), "head", seg=12, rings=8)
        a0 = tuple(on_head((0.35 * s, -0.4, 4.25), -0.03)) if rb else (0.35 * s, -0.4, 4.25)
        c.tube("ant%d" % (s + 1), [a0, (0.5 * s, -0.55, 4.75), (0.72 * s, -0.8, 5.0)], 0.04, NAVYD, "head")
        c.ball("antball%d" % (s + 1), 0.11, (0.74 * s, -0.82, 5.04), GLOWBODY, "head", seg=12, rings=8)
    c.smile("smile", tuple(on_head((0, -0.97, 3.05), 0.01)) if rb else (0, -0.97, 3.05), 0.38, 0.1, 0.035, M_MOUTH())
    if hero:
        tq = tuple(on_head((0.12, -0.98, 2.93), 0.0)) if rb else (0.12, -0.98, 2.93)
        c.ball("tongue", (0.09, 0.05, 0.12), tq, M_TONGUE(), "head", seg=12, rings=8)
    # glow-up pass 3: an old press camera on a blue strap (it IS a paparazzo), PRESS card tucked in the top
    CAMBODY = mat("#2B2B33", rough=0.55)
    GLASS = mat("#2F6BFF", rough=0.05, coat=1.0, name="luc_lens")
    c.tube("lanyard", [(0.45, -0.3, 2.62), (0.42, -0.75, 2.5), (0.0, -1.0, 2.42), (-0.42, -0.75, 2.5), (-0.45, -0.3, 2.62)], 0.035, LANYARD, "spine")
    c.box("cam", (0.95, 0.55, 0.66), (0, -1.0, 2.02), CAMBODY, "spine", bevel=0.08)
    c.box("camtop", (0.98, 0.58, 0.07), (0, -1.0, 2.37), SILVER, "spine", bevel=0.02)
    c.cyl("lensbarrel", 0.25, 0.3, (0, -1.42, 1.98), CAMBODY, "spine", rot=(90, 0, 0), bevel=0.03)
    c.torus("lensring", 0.22, 0.045, (0, -1.58, 1.98), SILVER, "spine", rot=(90, 0, 0), seg=24, rseg=8)
    c.ball("lensglass", (0.18, 0.05, 0.18), (0, -1.575, 1.98), GLASS, "spine", seg=20, rings=10)
    c.ball("lensshine", (0.06, 0.02, 0.04), (-0.07, -1.63, 2.05), M_SHINE(), "spine", seg=8, rings=6)
    c.box("presscard", (0.56, 0.03, 0.27), (0.08, -1.12, 2.52), CARD, "spine", rot=(0, -8, 0), bevel=0.02)
    c.text("press", "PRESS", (0.08, -1.14, 2.52), 0.14, INK, "spine", rot=(90, -8, 0), extrude=0.004)
    # glowing tail = old press-camera flash, curled over the head
    # the tail arcs up past its right shoulder so the flash reads as part of the body, not a head lamp
    fx = 0.55
    tail_pts = [(0, 0.55, 1.35), (0.35, 1.3, 1.6), (0.95, 1.45, 2.65), (1.2, 1.0, 3.8), (0.95, 0.35, 4.6), (fx, -0.3, 4.95)]
    c.tube("tail", tail_pts, 0.34, NAVY, "tail", radii=[1.0, 0.95, 0.85, 0.75, 0.62, 0.55], res=12)
    for k, (t_x, t_y, t_z, rr) in enumerate([(0.95, 1.45, 2.65, 0.29), (1.2, 1.0, 3.75, 0.26), (1.0, 0.4, 4.5, 0.22)]):
        c.ball("glowring%d" % k, (rr * 1.12, rr * 1.12, rr * 0.55), (t_x, t_y, t_z), GLOWBODY, "tail", rot=(0, 0, 0), seg=16, rings=8)
    c.ball("abdomen", (0.5, 0.55, 0.5), (0, 0.95, 1.45), GLOWBODY, "tail", seg=20, rings=12)
    c.cyl("flashneck", 0.14, 0.4, (fx, -0.45, 4.98), SILVER, "tail", rot=(90, 0, 0), bevel=0.02)
    c.cyl("dish", 0.62, 0.38, (fx, -0.85, 4.98), SILVER, "tail", rot=(-90, 0, 0), r2=0.16, seg=28, bevel=0.03)
    c.ball("bulb", 0.26, (fx, -0.98, 4.98), GLOW, "tail", seg=20, rings=12)
    if hero:  # "CLIC!": both hands grip the camera, the tail flash goes off
        flash = mat("#FFFFFF", rough=0.3, emit=12.0, name="flashstar")
        c.sparkle("star1", (fx, -1.4, 4.98), 0.9, flash, "tail")
        c.sparkle("star2", (fx, -1.3, 4.98), 0.6, flash, "tail", rot=(0, 45, 0))
        c.pose("armL", rx=-60, ry=20, rz=-25)
        c.pose("armR", rx=-60, ry=-20, rz=25)
        if FUNNIER:   # woozy: head lolls to one side
            c.pose("head", ry=-9, rz=6)
        if alive:   # the flash for real: light rays round the bulb ("aura_": they don't zoom the camera out), a soft glow
            c.scale_pivot("head", 1.2)
            bpy.context.view_layer.update()
            CAMv = Vector((0.6, -1.0, 0.22)).normalized()
            Rv, Uv = screen_axes(CAMv)
            B = posed(c, "tail", (fx, -1.0, 4.98))
            RAY = mat("#FFFFFF", rough=0.3, emit=9.0, emit_hex="#FFF8D8", name="luc_flashray")
            for k in range(16):
                a = 2 * math.pi * k / 16 + 0.12
                dv = Rv * math.cos(a) + Uv * math.sin(a)
                L, w = (1.05, 0.12) if k % 2 == 0 else (0.65, 0.085)
                c.prism("aura_flashray%d" % k, [(0.0, -w), (L, 0.0), (0.0, w)], 0.02, None, RAY, "root",
                        W=blade_W(B + dv * 0.48 - CAMv * 0.25, dv, CAMv), bevel=0.0)
            glow = _glow_mat("aura_flash", "#FFF3C0", 2.6, [(0.0, 0.95), (0.35, 0.5), (0.75, 0.08), (1.0, 0.0)])
            gob = _glow_disc(c, "aura_flash", glow, Matrix.Translation(B - CAMv * 1.7) @ facing(CAMv) @
                             Matrix.Diagonal((2.3, 2.3, 1.0, 1.0)))
            gob.visible_diffuse = False
    for s, n in ((1, "L"), (-1, "R")):
        c.cyl("arm" + n, 0.12, 0.95, (0.8 * s, -0.15, 1.95), NAVYD, "arm" + n, rot=(0, 15 * s, 0))
        c.ball("hand" + n, 0.17, (0.92 * s, -0.2, 1.45), NAVYD, "arm" + n, seg=14, rings=8)
    return {"rarity": "RARE", "name": "Clic Clic Lucciola", "gag": "CLIC!", "cam": (0.6, -1.0, 0.22)}


# ---------------------------------------------------------------- Bè Bè Pecorcorn (Rare)

def build_pecorcorn(c, hero=False):
    skeleton(c, hips=(0, 0, 1.2), spine=(0, 0, 1.6), neck=(0, -0.9, 2.1), head=(0, -1.05, 2.3),
             mouth=(0, -1.9, 2.15), arm=(0.75, -0.6, 1.1), leg=(0.55, 0.55, 1.1), tail=(0, 1.2, 1.9))
    CORE = mat("#FFF3D4", rough=0.8, sheen=0.4)
    FACE = mat("#DDA066", rough=0.6, sheen=0.3)       # toffee, not black: keeps clear of famous black-faced sheep
    FACED = mat("#A86A36", rough=0.6)
    HOOF = mat("#4A2E1F", rough=0.4, coat=0.5)
    rng = random.Random(11)
    # "more alive" (p10): a 1.25x head, and ONE strong effect: the BÈÈ! shakes the whole fleece, popcorn bursts off it
    # in every direction with motion streaks, and shake lines either side
    alive = BEAUTY and hero and ALIVE and FUNNIER
    # hand rebuild (p12): a sheep's face instead of a box head with a box snout (it read as a teddy or a dog with a big
    # black nose): one sculpted head that runs into a long soft muzzle, painted toffee with a cream muzzle and a pink
    # nose, two small nostrils on top and the bleat as a small open mouth UNDER the muzzle tip; slim legs with knees
    # and split hooves.
    rb = BEAUTY and REBUILD
    # four stubby legs (front pair on the arm bones, back pair on the leg bones)
    for s, n in ((1, "L"), (-1, "R")):
        if rb:
            for nm, y, piv in (("F", -0.6, "arm" + n), ("B", 0.55, "leg" + n)):
                c.tube("leg" + nm + n, [(0.55 * s, y, 1.05), (0.55 * s, y - 0.02, 0.58), (0.55 * s, y, 0.2)], 0.19, FACED, piv,
                       radii=[1.2, 0.85, 0.78])
                c.ball("knee" + nm + n, (0.18, 0.18, 0.15), (0.55 * s, y - 0.03, 0.58), FACED, piv, seg=14, rings=8)
                for t in (1, -1):   # a split hoof: two toes
                    c.ball("hoof%s%s%d" % (nm, n, t + 1), (0.11, 0.17, 0.12), (0.55 * s + 0.085 * t, y - 0.02, 0.1), HOOF, piv,
                           seg=14, rings=8)
            continue
        c.cyl("legF" + n, 0.2, 0.85, (0.55 * s, -0.6, 0.55), FACED, "arm" + n)
        c.cyl("hoofF" + n, 0.23, 0.22, (0.55 * s, -0.6, 0.11), HOOF, "arm" + n)
        c.cyl("legB" + n, 0.2, 0.85, (0.55 * s, 0.55, 0.55), FACED, "leg" + n)
        c.cyl("hoofB" + n, 0.23, 0.22, (0.55 * s, 0.55, 0.11), HOOF, "leg" + n)
    # popcorn-cloud body
    c.ball("core", (1.35, 1.3, 1.02), (0, 0.0, 1.75), CORE, "hips", seg=28, rings=16)
    pts = []
    for i in range(46):
        # fibonacci sphere points on the upper 85 % of the cloud
        y = 1 - (i + 0.5) / 46 * 1.7
        rr = math.sqrt(max(0.0, 1 - y * y))
        th = i * 2.39996
        pts.append(Vector((math.cos(th) * rr * 1.32, math.sin(th) * rr * 1.28, y * 1.0 + 1.78)))
    for i, p in enumerate(pts):
        if p.z < 1.05:
            continue
        c.popcorn("wool%d" % i, tuple(p), rng.uniform(0.32, 0.42), "hips", rng)
    c.popcorn("tailpuff", (0, 1.35, 1.95), 0.38, "tail", rng)
    # caramel head, floppy ears, popcorn tuft
    def on_head(p, lift=0.0):   # seats a face detail on the head (the sculpted head moves its surface)
        return Vector(p)
    if rb:
        HC = Vector((0, -1.5, 2.42))
        MZ = Vector((0, -0.9, -0.43)).normalized()    # toward the muzzle tip
        NZ = Vector((0, -0.97, -0.22)).normalized()   # the nose, on top of the muzzle tip

        def sheep_face(p):
            d = p.normalized()
            a = math.degrees(math.acos(max(-1.0, min(1.0, d.dot(MZ)))))
            b = math.degrees(math.acos(max(-1.0, min(1.0, d.dot(NZ)))))
            return (smoothstep(44.0, 36.0, a), smoothstep(13.0, 9.5, b))   # cream muzzle, pink nose
        _, on_head = sculpt_mesh(c, "head", tuple(HC), (0.68, 0.66, 0.74),
                                 [(tuple(MZ), 0.42, (32.0, 18.0, 24.0), 2.0),
                                  ((0.7, -0.5, 0.2), 0.05, 26.0, 2.0), ((-0.7, -0.5, 0.2), 0.05, 26.0, 2.0)],
                                 mask_mat("pec_face", "#DDA066", "#FFE4C2", more=("#F09A9A",)), "head",
                                 mask_fn=sheep_face, nu=192, nv=128)
    else:
        c.box("head", (1.3, 1.3, 1.45), (0, -1.45, 2.4), FACE, "head", bevel=0.52, segs=4)
        c.box("snout", (0.9, 0.42, 0.58), (0, -2.05, 2.08), FACE, "head", bevel=0.24)
    for s in (1, -1):
        if rb:   # small nostrils on top of the muzzle tip
            _, NW_ = surface_frame(on_head, HC + Vector((0.17 * s, -0.97, -0.2)), -0.006, spin=18 * s)
            c.ball("nostril%d" % (s + 1), (0.07, 0.035, 0.04), None, HOOF, "head", W=NW_, seg=10, rings=6)
        else:
            c.ball("nostril%d" % (s + 1), (0.06, 0.04, 0.05), (0.18 * s, -2.27, 2.18), HOOF, "head", seg=8, rings=6)
        # sheep ears stick out sideways (floppy-down ears made it read as a dog)
        c.ball("ear%d" % (s + 1), (0.52, 0.15, 0.2), (0.88 * s, -1.4, 2.75), FACE, "head", rot=(0, -12 * s, 0), seg=16, rings=10)
        c.ball("earin%d" % (s + 1), (0.36, 0.08, 0.12), (0.9 * s, -1.5, 2.74), mat("#FFB3A8", rough=0.6), "head", rot=(0, -12 * s, 0), seg=14, rings=8)
        c.ball("cheek%d" % (s + 1), (0.16, 0.06, 0.1), tuple(on_head((0.46 * s, -1.98, 2.24), 0.0)) if rb else (0.48 * s, -2.06, 2.22),
               M_BLUSH(), "head", seg=12, rings=8)
    fun = hero and FUNNIER
    for s, n in ((1, "L"), (-1, "R")):
        # funnier pass: served, it goes cross-eyed at the kernel that landed on its nose
        c.eye("eye" + n, tuple(on_head((0.36 * s, -2.02, 2.64), -0.07)) if rb else (0.36 * s, -2.02, 2.62), 0.29, "head",
              look=(-1.15 * s, -0.75) if fun else (0.1 * s, 0.1), lash="#3A2414")
    if FUNNIER:
        # funnier pass: a pat of butter melting on a popcorn tuft ("buttered popcorn" wool). It replaces the
        # striped popcorn-bucket hat, which echoed the popcorn-bucket brainrots the roster steers clear of.
        BUTTER = mat("#FFE27A", rough=0.12, coat=0.9, sheen=0.2, name="pec_butter")
        for i, p in enumerate([(0.0, -1.45, 3.14), (0.3, -1.28, 3.1), (-0.3, -1.36, 3.12), (0.1, -1.74, 3.06), (-0.14, -1.12, 3.1)]):
            c.popcorn("tuft%d" % i, p, 0.27, "head", rng, palette=("#FFF8E6", "#FFF1C9", "#FFFDF4"))
        BT = Matrix.Translation(Vector((0.04, -1.42, 3.4))) @ Euler((-5 * D2R, 9 * D2R, 18 * D2R)).to_matrix().to_4x4()
        c.box("butter", (0.7, 0.52, 0.22), None, BUTTER, "head", W=BT, bevel=0.05)
        c.ball("butterpool", (0.42, 0.34, 0.05), None, BUTTER, "head", W=BT @ c.M((0.05, -0.05, -0.12)), seg=20, rings=8)
        for i, pts in enumerate([[(0.03, -1.62, 3.3), (0.03, -1.86, 3.12), (0.04, -1.99, 2.96)],    # down its nose
                                 [(0.36, -1.08, 3.3), (0.58, -1.04, 3.08), (0.68, -1.02, 2.8)]]):   # down its cheek
            c.tube("drip%d" % i, pts, 0.032, BUTTER, "head")
            c.ball("dripdrop%d" % i, (0.05, 0.05, 0.07), (pts[-1][0], pts[-1][1] - 0.01, pts[-1][2] - 0.04), BUTTER, "head",
                   seg=10, rings=8)
    else:
        # glow-up pass 3: a red-and-white striped popcorn bucket worn as a hat, tipped back, overflowing
        BUCKET = radial_stripes_mat("pec_bucket", "#E8213C", "#FFF8EE", n=8)
        RIM = mat("#FFF8EE", rough=0.45, coat=0.3)
        HAT = Matrix.Translation(Vector((0.05, -1.4, 3.02))) @ Euler((-8 * D2R, 12 * D2R, 0)).to_matrix().to_4x4()
        c.cyl("bucket", 0.4, 0.72, None, BUCKET, "head", r2=0.54, seg=32, bevel=0.03,
              W=HAT @ Matrix.Translation(Vector((0, 0, 0.36))))
        c.torus("bucketrim", 0.54, 0.05, None, RIM, "head", seg=32, rseg=8, W=HAT @ Matrix.Translation(Vector((0, 0, 0.72))))
        for i, p in enumerate([(0, 0, 0.82), (0.3, 0.1, 0.78), (-0.3, -0.05, 0.8), (0.1, -0.32, 0.79), (-0.12, 0.32, 0.8),
                               (0.05, 0.05, 1.05), (0.28, -0.2, 0.98)]):
            c.popcorn("hatcorn%d" % i, tuple(HAT @ Vector(p)), 0.27, "head", rng)
    # glow-up: 25 % bigger so it clears the 4-stud Rare minimum
    c.scale_pivot("root", 1.25)
    if hero:  # "BÈÈ!": bleats, shakes kernels loose, one lands on its nose
        if rb:   # the bleat opens UNDER the muzzle tip (in front of it, it read as a big black nose)
            _, BW_ = surface_frame(on_head, HC + Vector((0, -0.74, -0.67)), -0.04)
            c.ball("bleat", (0.25, 0.09, 0.19), None, M_MOUTH(), "mouth", W=BW_, seg=16, rings=10)
            c.ball("bleattongue", (0.15, 0.05, 0.07), None, M_TONGUE(), "mouth", W=BW_ @ c.M((0, -0.035, -0.09)), seg=12, rings=8)
            c.popcorn("onnose", tuple(on_head(HC + Vector((0, -0.97, 0.02)), 0.13)), 0.2, "head", rng)
        else:
            c.ball("bleat", (0.26, 0.1, 0.22), (0, -2.33, 1.9), M_MOUTH(), "mouth", seg=16, rings=10)
            c.ball("bleattongue", (0.16, 0.06, 0.08), (0, -2.38, 1.79), M_TONGUE(), "mouth", seg=12, rings=8)
            c.popcorn("onnose", (0.0, -2.45, 2.42), 0.2, "head", rng)
        if alive:   # popcorn bursting off the shaking fleece, in the picture plane, never over its face
            c.scale_pivot("head", 1.25)
            CAMv = Vector((0.8, -1.0, 0.3)).normalized()
            Rv, Uv = screen_axes(CAMv)
            WC = Vector((0.0, 0.1, 2.0))   # the middle of the fleece (root space: root scales it)
            STREAK = mat("#FFFFFF", rough=0.4, emit=1.5, name="pec_streak")
            brng = random.Random(2412)
            NB = 10   # fewer, bigger kernels: fourteen small ones read as a sparkler
            for k in range(NB):
                a = math.radians(-28 + 168 * k / (NB - 1) + brng.uniform(-6, 6))
                dv = Rv * math.cos(a) + Uv * math.sin(a)
                p = WC + dv * (1.9 + brng.uniform(0.15, 0.6)) + CAMv * brng.uniform(-0.2, 0.3)
                c.popcorn("popburst%d" % k, tuple(p), brng.uniform(0.3, 0.38), "root", brng)   # "pop": plush_merge skips it
                s0, s1 = p - dv * 0.36, p - dv * (0.36 + brng.uniform(0.4, 0.6))
                c.tube("streak%d" % k, [tuple(s1), tuple(s1.lerp(s0, 0.5)), tuple(s0)], 0.05, STREAK, "root", radii=[0.15, 0.7, 1.0])
            yaw = math.degrees(math.atan2(CAMv.x, -CAMv.y))
            for k, (R, a0, a1) in enumerate(((2.05, -18, 22), (2.35, -14, 18), (2.05, 118, 152), (2.35, 122, 148))):
                speed_arc(c, "shake%d" % k, tuple(WC + CAMv * 0.3), R, a0, a1, 0.05, STREAK, "root", plane=(0, 0, yaw))
        else:
            for i, p in enumerate([(1.7, -0.6, 3.1), (-1.6, -0.2, 3.4), (1.2, 0.4, 3.9), (-0.9, -1.0, 3.95), (1.9, -1.4, 2.4), (-2.0, -1.2, 2.3)]):
                c.popcorn("fly%d" % i, p, 0.3, "root", rng)
        c.pose("head", rx=-12)
        c.lift(0.3)
        c.pose("armL", rx=-20)
        c.pose("armR", rx=-20)
        c.pose("legL", rx=20)
        c.pose("legR", rx=20)
    else:
        c.smile("smile", tuple(on_head(HC + Vector((0, -0.8, -0.6)), 0.01)) if rb else (0, -2.36, 1.92), 0.3, 0.07, 0.03, M_MOUTH())
    return {"rarity": "RARE", "name": "Bè Bè Pecorcorn", "gag": "BÈÈ!", "cam": (0.8, -1.0, 0.3)}


# ---------------------------------------------------------------- Tada Tada Falena (Epic)

def build_falena(c, hero=False):
    skeleton(c, hips=(0, 0, 1.6), spine=(0, 0, 2.4), neck=(0, -0.05, 3.45), head=(0, -0.1, 3.7),
             mouth=(0, -0.95, 4.0), arm=(0.85, 0.35, 3.75), leg=(0.38, 0.0, 1.45), tail=(0, 0.6, 1.8))
    FLUFF = mat("#FFDDA0", rough=0.85, sheen=0.8)   # pass 3: warmer apricot fluff (was a pale butter)
    RUFF = mat("#FFFDF4", rough=0.9, sheen=0.8)
    LEG = mat("#6B4632", rough=0.5)
    EYE = mat("#22163A", rough=0.08, coat=1.0, name="falena_eye")
    VELVET = mat("#C4122F", rough=0.85, sheen=0.9)
    VELVETD = mat("#8E0C22", rough=0.85, sheen=0.9)
    GOLD = mat("#FFC83A", rough=0.3, metal=1.0)
    # "more alive" (p10): a 1.25x head tipped into the wink, a little TADA hop, and ONE strong effect: a confetti cannon
    # goes off round its head (glowing gold, red, white and violet pieces and curly streamers, kept in the picture plane)
    alive = BEAUTY and hero and ALIVE

    for s, n in ((1, "L"), (-1, "R")):
        c.cyl("leg" + n, 0.17, 1.25, (0.42 * s, 0.0, 0.85), LEG, "leg" + n)
        c.ball("legfluff" + n, 0.36, (0.42 * s, 0.0, 1.3), FLUFF, "leg" + n, seg=14, rings=8)
        c.ball("sock" + n, 0.26, (0.42 * s, 0.0, 0.42), RUFF, "leg" + n, seg=14, rings=8)
        c.ball("foot" + n, (0.28, 0.4, 0.17), (0.42 * s, -0.12, 0.16), LEG, "leg" + n, seg=14, rings=8)
    c.box("body", (2.05, 1.75, 2.15), (0, 0.05, 2.45), FLUFF, "hips", bevel=0.8, segs=4)
    c.ball("bellyfluff", (0.75, 0.25, 0.85), (0, -0.84, 2.3), RUFF, "hips", seg=20, rings=12)
    for i in range(12):  # fluffy ruff collar
        a = 2 * math.pi * i / 12
        c.ball("ruff%d" % i, 0.42, (1.02 * math.sin(a), 0.9 * -math.cos(a), 3.42), RUFF, "spine", seg=14, rings=8)
    # gold bow tie
    c.cyl("bowL", 0.22, 0.34, (0.22, -0.98, 3.12), GOLD, "spine", rot=(0, 90, 0), r2=0.04, bevel=0.0)
    c.cyl("bowR", 0.22, 0.34, (-0.22, -0.98, 3.12), GOLD, "spine", rot=(0, -90, 0), r2=0.04, bevel=0.0)
    c.ball("bowknot", 0.1, (0, -1.0, 3.12), GOLD, "spine", seg=12, rings=8)
    # head: big glossy moth eyes with lots of sparkle
    c.box("head", (2.35, 1.9, 1.95), (0, -0.1, 4.55), FLUFF, "head", bevel=0.78, segs=4)
    fun = hero and FUNNIER
    for s, n in ((1, "L"), (-1, "R")):
        if fun and s == 1:   # funnier pass: a showman's wink (with a rose in its teeth, below)
            c.eye("eye" + n, (0.58, -0.92, 4.6), 0.5, "head", closed=True, arc_mat=EYE)
        else:
            c.ball("eye" + n, (0.56, 0.34, 0.62), (0.58 * s, -0.92, 4.62), EYE, "head", seg=28, rings=16)
            for k, (dx, dz, r) in enumerate([(-0.2, 0.24, 0.16), (0.18, -0.22, 0.08), (0.22, 0.2, 0.055)]):
                c.ball("eyeshine%s%d" % (n, k), r, (0.58 * s + dx, -1.24, 4.62 + dz), M_SHINE(), "head", seg=10, rings=6)
        c.ball("cheek" + n, (0.22, 0.06, 0.13), (0.82 * s, -1.02, 4.06), M_BLUSH(), "head", seg=12, rings=8)
        # feathery gold antennae
        base = Vector((0.36 * s, -0.35, 5.45))
        tip = Vector((0.95 * s, -0.6, 6.4))
        c.tube("ant" + n, [tuple(base), tuple(base.lerp(tip, 0.5) + Vector((0.1 * s, 0, 0.1))), tuple(tip)], 0.045, GOLD, "head")
        for k in range(6):
            p = base.lerp(tip, 0.3 + 0.12 * k)
            for side in (1, -1):
                q = p + Vector((side * 0.16 * s, 0.0, 0.14 + side * -0.05))
                c.tube("barb%s%d%d" % (n, k, side + 1), [tuple(p), tuple(q)], 0.025, GOLD, "head", order=2)
    # glow-up pass 3: a tiny showman's top hat between the antennae, fluff peeking out under it
    HATB = mat("#1C1C21", rough=0.35, coat=0.6)
    # set back on the head and tipped back, so the antennae rise in front of the crown
    HT = Matrix.Translation(Vector((0.0, 0.08, 5.47))) @ Euler((-10 * D2R, 7 * D2R, 0)).to_matrix().to_4x4()
    c.cyl("hatbrim", 0.58, 0.08, None, HATB, "head", seg=32, bevel=0.02, W=HT @ Matrix.Translation(Vector((0, 0, 0.04))))
    c.cyl("hatcrown", 0.37, 0.72, None, HATB, "head", r2=0.41, seg=32, bevel=0.03, W=HT @ Matrix.Translation(Vector((0, 0, 0.44))))
    c.cyl("hatband", 0.385, 0.15, None, VELVET, "head", seg=32, bevel=0.0, W=HT @ Matrix.Translation(Vector((0, 0, 0.17))))
    for i, p in enumerate([(-0.55, -0.3, 5.38), (0.55, -0.3, 5.38), (0.0, -0.62, 5.33)]):
        c.ball("tuft%d" % i, 0.2, p, RUFF, "head", seg=12, rings=8)
    c.smile("smile", (0, -1.07, 4.02), 0.36, 0.1, 0.035, M_MOUTH())
    # tiny arms
    for s, n in ((1, "L"), (-1, "R")):
        c.cyl("arm" + n, 0.13, 0.8, (1.08 * s, -0.25, 2.65), FLUFF, "arm" + n, rot=(0, 20 * s, 0))
        c.ball("hand" + n, 0.18, (1.22 * s, -0.3, 2.28), RUFF, "arm" + n, seg=12, rings=8)
    # velvet-curtain wings: pleated panels with gold fringe, tie-backs and a TADA valance
    for s, n in ((1, "L"), (-1, "R")):
        for k in range(5):
            x0 = (1.12 + k * 0.24) * s
            if hero:  # swept open and tied back
                pts = [(x0 + 0.5 * s, 0.5, 4.0), (x0 + 0.75 * s, 0.25, 2.9), (1.95 * s + k * 0.06 * s, 0.05, 1.9),
                       (x0 + 0.95 * s, 0.1, 1.0), (x0 + 1.15 * s, 0.2, 0.55)]
            else:
                pts = [(x0, 0.4, 4.0), (x0 + 0.05 * s, 0.35, 2.9), (x0 * 0.98, 0.3, 1.9), (x0 + 0.1 * s, 0.32, 1.0), (x0 + 0.18 * s, 0.35, 0.55)]
            c.tube("pleat%s%d" % (n, k), pts, 0.2, VELVET if k % 2 == 0 else VELVETD, "arm" + n, radii=[1.0, 1.0, 0.9, 1.0, 1.05], res=10)
            c.ball("tassel%s%d" % (n, k), (0.12, 0.12, 0.16), (pts[-1][0], pts[-1][1], 0.38), GOLD, "arm" + n, seg=12, rings=8)
        tie = (1.95 * s, 0.05, 1.9) if hero else (1.6 * s, 0.32, 1.9)
        c.torus("tie" + n, 0.55 if not hero else 0.42, 0.07, tie, GOLD, "arm" + n, rot=(90, 0, 0), seg=24, rseg=8)
        c.ball("knob" + n, 0.18, (tie[0] + 0.1 * s, tie[1] - 0.6, tie[2] - 0.2), GOLD, "arm" + n, seg=14, rings=8)
    c.box("valance", (4.5, 0.42, 0.62), (0, 0.55, 4.12), VELVET, "spine", bevel=0.18)
    c.box("valtrim", (4.55, 0.46, 0.1), (0, 0.55, 3.82), GOLD, "spine", bevel=0.04)
    for k in range(9):
        c.ball("valtass%d" % k, (0.08, 0.08, 0.13), (-2.0 + k * 0.5, 0.32, 3.7), GOLD, "spine", seg=10, rings=6)
    c.text("tada", "TADÀ!", (1.55, 0.32, 4.15), 0.3, GOLD, "spine", extrude=0.03)
    c.text("tada2", "TADÀ!", (-1.55, 0.32, 4.15), 0.3, GOLD, "spine", extrude=0.03)
    if hero:  # "TADÀ!": curtains swept wide, arms up, stage sparkles
        c.pose("armL", ry=-12)
        c.pose("armR", ry=12)
        c.pose("head", rx=-5, ry=6)
        if alive:   # a bigger head tipped into the wink, the body leaning the other way, and a little hop
            c.scale_pivot("head", 1.25)
            c.move_pivot("head", dz=-0.06)
            c.pose("head", rx=-7, ry=11)
            c.pose("spine", ry=-4)
            c.pose("legL", rx=-14)
            c.pose("legR", rx=20)
            c.move_pivot("hips", dz=0.3)
        sp = mat("#FFE680", rough=0.3, emit=6.0, name="falena_sparkle")
        if not alive:
            for i, p in enumerate([(2.6, -0.8, 5.2), (-2.5, -0.6, 5.5), (2.2, -1.2, 3.0), (-2.4, -1.1, 2.6), (0.0, -1.5, 6.4)]):
                c.sparkle("spark%d" % i, p, 0.32, sp, "root")
        if FUNNIER:   # funnier pass: the wink, a rose between its teeth, and the audience's roses at its feet
            rose(c, "rose", (0.62, -1.22, 3.98), 0.7, "head", rot=(0, 90, -12))
            rose(c, "floorrose0", (1.25, -1.45, 0.2), 0.8, "root", rot=(0, 82, -60))
            rose(c, "floorrose1", (-1.05, -1.75, 0.2), 0.8, "root", rot=(0, 82, -140))
        if alive:   # ONE strong effect: the confetti cannon, all round the head and down the sides, never over the face
            bpy.context.view_layer.update()
            CAMv = Vector((0.32, -1.0, 0.18)).normalized()
            Rv, Uv = screen_axes(CAMv)
            hc = posed(c, "head", (0, -0.1, 4.7)) - CAMv * 0.4      # just behind the head
            CG = mat("#FFD24A", rough=0.25, metal=0.3, emit=1.6, emit_hex="#FFC21A", name="falena_confetti_gold")
            CR = mat("#E8213C", rough=0.4, sheen=0.4, emit=0.25, name="falena_confetti_red")
            CW = mat("#FFFDF4", rough=0.4, emit=0.5, name="falena_confetti_white")
            CV = mat("#A47CFF", rough=0.4, emit=0.6, name="falena_confetti_violet")
            cmats = (CG, CR, CG, CW, CV)
            batches = [[] for _ in cmats]
            crng = random.Random(1123)
            zmax = hc.z + 2.0   # no higher than the hat, so the card does not have to pull back
            placed = tries = 0
            while placed < 84 and tries < 3000:
                tries += 1
                a = math.pi * crng.uniform(-0.25, 1.25)
                r = crng.uniform(1.7, 3.0)
                p = hc + Rv * (1.12 * r * math.cos(a)) + Uv * (0.85 * r * math.sin(a) + 0.2) + CAMv * crng.uniform(-0.5, 0.7)
                if p.z > zmax or abs((p - hc).dot(Rv)) > 3.25:
                    continue
                sz = crng.uniform(0.7, 1.3)
                Wk = Matrix.Translation(p) @ Euler((crng.uniform(0, 6.28), crng.uniform(0, 6.28),
                                                    crng.uniform(0, 6.28))).to_matrix().to_4x4()
                batches[placed % len(cmats)].append((Wk, (0.2 * sz, 0.02, 0.12 * sz)))
                placed += 1
            for i, items in enumerate(batches):
                box_batch(c, "confetti%d" % i, items, cmats[i], "root")
            for k, a_deg in enumerate((12, 34, 56, 124, 146, 168, 80)):   # curly streamers flung out of the burst
                a = math.radians(a_deg)
                d = Rv * math.cos(a) + Uv * math.sin(a)
                q = Rv * -math.sin(a) + Uv * math.cos(a)
                L = 1.0 if a_deg == 80 else 1.25
                pts = [tuple(hc + d * (1.6 + L * t) + q * (0.18 * math.sin(3.0 * math.pi * t)) - Uv * (0.45 * t * t) + CAMv * 0.3)
                       for t in [j / 10.0 for j in range(11)]]
                c.tube("streamer%d" % k, pts, 0.035, (CG, CR, CV)[k % 3], "root", radii=[0.5] + [1.0] * 9 + [0.6], res=6)
            for k, (dx, dz, sz) in enumerate(((2.45, 1.3, 0.3), (-2.5, 1.5, 0.26), (1.1, 1.9, 0.2), (-1.3, 1.95, 0.2))):
                c.sparkle("cspark%d" % k, tuple(hc + Rv * dx + Uv * dz + CAMv * 0.5), sz, sp, "root")
    return {"rarity": "EPIC", "name": "Tada Tada Falena", "gag": "TADÀ!", "cam": (0.32, -1.0, 0.18)}


# ---------------------------------------------------------------- Hop Hop Scoiattolo (Epic)

def build_scoiattolo(c, hero=False):
    skeleton(c, hips=(0, 0, 1.4), spine=(0, 0, 2.0), neck=(0, -0.05, 3.0), head=(0, -0.1, 3.15),
             mouth=(0, -1.0, 3.45), arm=(0.78, -0.05, 2.75), leg=(0.45, 0.05, 1.3), tail=(0, 0.75, 1.5))
    FUR = mat("#F28A3A", rough=0.7, sheen=0.4)
    FURD = mat("#D96E24", rough=0.7, sheen=0.4)
    CREAM = mat("#FFE6C9", rough=0.7, sheen=0.3)
    EYE = mat("#1A1430", rough=0.08, coat=1.0, name="sco_eye")
    TOOTH = mat("#FFFDF5", rough=0.3, coat=0.5)
    NOSE = mat("#7A2E3A", rough=0.3, coat=0.6)
    SCARF = mat("#2FB6FF", rough=0.6, sheen=0.4)
    SCREEN = mat("#F7F7F2", rough=0.5)
    BORDER = mat("#1C1C21", rough=0.5)
    ROLLER = mat("#B9C0CB", rough=0.25, metal=1.0)
    POSTER = ramp_mat("sco_poster", [(0.0, "#FF5E7E"), (0.5, "#FFB13B"), (1.0, "#FFE66B")], mode="GRADIENT", axis=(0, 0, 0.9), rough=0.5)
    # hand rebuild (p11): the beveled boxes become a squirrel: one sculpted head (soft-box skull, stuffed cheeks and a
    # little muzzle painted cream), upright ears with dark tufts, one smooth body with a painted belly, round haunches
    # with toed feet, and one fat smooth S brush instead of a string of beads
    rb = BEAUTY and REBUILD
    fun_ = hero and FUNNIER

    for s, n in ((1, "L"), (-1, "R")):
        if rb:
            c.ball("leg" + n, (0.32, 0.4, 0.5), (0.45 * s, 0.05, 0.85), FUR, "leg" + n, seg=24, rings=14)
            c.ball("foot" + n, (0.27, 0.5, 0.15), (0.47 * s, -0.24, 0.15), CREAM, "leg" + n, seg=20, rings=12)
            for k in (-1, 0, 1):
                c.ball("toe%s%d" % (n, k + 1), (0.085, 0.11, 0.08), (0.47 * s + 0.12 * k, -0.7 + 0.05 * abs(k), 0.1), CREAM,
                       "leg" + n, seg=10, rings=6)
        else:
            c.box("leg" + n, (0.55, 0.65, 0.95), (0.45 * s, 0.05, 0.8), FUR, "leg" + n, bevel=0.22)
            c.box("foot" + n, (0.6, 0.95, 0.28), (0.47 * s, -0.22, 0.14), CREAM, "leg" + n, bevel=0.12)
    if rb:
        def sco_belly(p):
            q = (p.x / 0.5) ** 2 + ((p.z + 0.1) / 0.66) ** 2
            return smoothstep(-0.3, -0.45, p.y) * smoothstep(1.08, 0.92, q)
        sculpt_mesh(c, "body", (0, 0.05, 2.15), (0.8, 0.7, 0.9), [((0, 0, -1), 0.1, 50.0, 2.0)],
                    mask_mat("sco_body", "#F28A3A", "#FFE6C9", rough=0.7, sheen=0.4), "hips", mask_fn=sco_belly, power=2.3)
    else:
        c.box("body", (1.55, 1.35, 1.75), (0, 0.05, 2.15), FUR, "hips", bevel=0.55, segs=4)
        c.box("belly", (1.05, 0.25, 1.25), (0, -0.62, 2.05), CREAM, "hips", bevel=0.3)
    # big bushy S tail with a cream tip
    TB = [(0.85, 1.5, 0.45, FURD), (1.25, 2.0, 0.58, FUR), (1.4, 2.75, 0.66, FUR), (1.2, 3.5, 0.62, FUR), (0.85, 4.15, 0.5, FURD),
          (0.6, 4.6, 0.36, CREAM)]
    if rb:
        c.tube("tail", [(0, y, z) for y, z, r, M in TB[:5]], 0.62, FUR, "tail", radii=[0.66, 1.0, 1.16, 1.08, 0.78], res=12)
        c.ball("tailtip", (0.4, 0.38, 0.44), (0, 0.66, 4.5), CREAM, "tail", rot=(-30, 0, 0), seg=24, rings=14)
    else:
        for i, (y, z, r, M) in enumerate(TB):
            c.ball("tail%d" % i, r, (0, y, z), M, "tail", seg=20, rings=12)
    # head with huge night eyes, buck teeth and puffy cheeks
    if rb:
        def sco_face(p):
            zc = -0.05 - 0.12 * smoothstep(0.15, 0.4, abs(p.x))
            return smoothstep(-0.3, -0.55, p.y) * smoothstep(zc + 0.04, zc - 0.04, p.z)
        lobes = [((0, -0.978, -0.211), 0.1, 20.0, 2.0)]                                   # a little muzzle
        for s in (1, -1):
            lobes.append(((0.62 * s, -0.72, -0.38), 0.4 if fun_ else 0.25, 20.0, 2.0))     # (stuffed) cheeks
        sculpt_mesh(c, "head", (0, -0.1, 4.0), (1.05, 0.92, 0.92), lobes, mask_mat("sco_face", "#F28A3A", "#FFE6C9", rough=0.7, sheen=0.4),
                    "head", mask_fn=sco_face, nu=224, nv=144, power=2.5)
    else:
        c.box("head", (2.1, 1.8, 1.8), (0, -0.1, 4.0), FUR, "head", bevel=0.66, segs=4)
    fun = hero and FUNNIER
    # "more alive" (p10): a 1.2x head, and ONE strong effect: the wind of the glide blows the popcorn out of its stuffed
    # cheeks in two streams past its head
    alive = BEAUTY and fun and ALIVE
    for s, n in ((1, "L"), (-1, "R")):
        # funnier pass: cheeks stuffed with popcorn for the stunt
        if not rb:
            c.ball("cheek" + n, (0.5, 0.36, 0.4) if fun else (0.42, 0.3, 0.32), (0.58 * s if fun else 0.55 * s, -0.95, 3.6), CREAM, "head",
                   seg=18, rings=10)
        c.ball("eye" + n, (0.5, 0.3, 0.55), (0.5 * s, -0.9, 4.22), EYE, "head", seg=28, rings=16)
        c.ball("eyeshine%s1" % n, 0.15, (0.5 * s - 0.17, -1.2, 4.42), M_SHINE(), "head", seg=12, rings=8)
        c.ball("eyeshine%s2" % n, 0.07, (0.5 * s + 0.16, -1.2, 4.04), M_SHINE(), "head", seg=10, rings=6)
        if rb:   # upright squirrel ears with dark tufts at the tips (round ones read as a bear's)
            EW = c.M((0.74 * s, -0.02, 4.92), (0, 12 * s, 0))
            c.ball("ear" + n, (0.26, 0.14, 0.42), None, FUR, "head", W=EW, seg=18, rings=12)
            c.ball("earin" + n, (0.15, 0.06, 0.27), None, CREAM, "head", W=EW @ Matrix.Translation(Vector((0, -0.1, -0.02))), seg=14, rings=8)
            for k, a in enumerate((-24, 0, 24)):
                TW = EW @ Matrix.Translation(Vector((0, 0.0, 0.34))) @ Euler((0, a * D2R, 0)).to_matrix().to_4x4()
                c.cyl("eartuft%s%d" % (n, k), 0.08, 0.36, None, FURD, "head", r2=0.0, seg=10, bevel=0.0,
                      W=TW @ Matrix.Translation(Vector((0, 0, 0.18))))
        else:
            c.ball("ear" + n, (0.32, 0.16, 0.48), (0.75 * s, 0.0, 5.0), FUR, "head", rot=(0, -20 * s, 0), seg=16, rings=10)
            c.ball("earin" + n, (0.2, 0.08, 0.32), (0.74 * s, -0.1, 4.98), CREAM, "head", rot=(0, -20 * s, 0), seg=14, rings=8)
    c.brow("browL", (0.55, -1.0, 4.88), 0.55, 18, 0.13, FURD)       # one cocky raised brow
    c.brow("browR", (-0.55, -1.0, 4.75), 0.55, -4, 0.13, FURD)
    c.ball("nose", (0.14, 0.09, 0.1), (0, -1.12, 3.78), NOSE, "head", seg=12, rings=8)
    c.smile("smile", (0, -1.12, 3.55), 0.5, 0.1, 0.035, M_MOUTH())
    for s in (1, -1):
        c.box("tooth%d" % (s + 1), (0.15, 0.07, 0.24), (0.08 * s, -1.13, 3.38), TOOTH, "head", bevel=0.03)
    # stunt scarf (sky blue so it never reads as a famous red-scarf hero)
    sc_ob = c.torus("scarf", 0.74, 0.2, (0, -0.05, 3.05), SCARF, "spine", rot=(0, 0, 0), seg=28, rseg=10)
    sc_ob.scale = (1.0, 1.0, 0.55)  # a flat band, not a swim ring
    c.box("scarfknot", (0.42, 0.3, 0.34), (0.42, -0.72, 2.98), SCARF, "spine", rot=(0, 0, 25), bevel=0.12)
    c.tube("scarftail", [(0.4, 0.55, 3.05), (0.8, 1.2, 3.2), (1.2, 1.7, 2.9), (1.7, 2.1, 3.15)], 0.13, SCARF, "spine",
           radii=[1.0, 0.95, 0.9, 0.7])
    # arms + pull-down screen membranes (white, black border, roller bar, pull tab, film poster)
    for s, n in ((1, "L"), (-1, "R")):
        c.cyl("arm" + n, 0.15, 1.05, (0.9 * s, -0.05, 2.3), FUR, "arm" + n, rot=(0, 10 * s, 0))
        c.ball("hand" + n, 0.2, (1.0 * s, -0.08, 1.75), CREAM, "arm" + n, seg=14, rings=8)
        c.cyl("roller" + n, 0.09, 1.55, (1.35 * s, 0.1, 2.85), ROLLER, "arm" + n, rot=(0, 90, 0), bevel=0.02)
        c.box("border" + n, (1.42, 0.06, 1.95), (1.35 * s, 0.1, 1.85), BORDER, "arm" + n, bevel=0.03)
        c.box("screen" + n, (1.26, 0.08, 1.75), (1.35 * s, 0.1, 1.87), SCREEN, "arm" + n, bevel=0.02)
        c.box("poster" + n, (0.95, 0.09, 1.3), (1.35 * s, 0.09, 1.92), POSTER, "arm" + n, bevel=0.02)
        c.text("hop" + n, "HOP!", (1.35 * s, 0.03, 1.95), 0.3, mat("#1C1C21", rough=0.4), "arm" + n, extrude=0.01)
        c.box("tab" + n, (0.22, 0.07, 0.16), (1.35 * s, 0.1, 0.84), BORDER, "arm" + n, bevel=0.03)
        c.torus("ring" + n, 0.1, 0.025, (1.35 * s, 0.1, 0.66), ROLLER, "arm" + n, rot=(90, 0, 0), seg=16, rseg=6)
    if fun:  # funnier pass: "HOP!" and it glides straight at you, cheeks stuffed, tongue flapping in the wind
        c.ball("mouthopen", (0.28, 0.12, 0.16), (0, -0.92, 3.32), M_MOUTH(), "head", seg=18, rings=10)
        c.ball("windtongue", (0.34, 0.07, 0.075), None, M_TONGUE(), "head", seg=16, rings=8,
               W=c.M((0.42, -0.95, 3.2), (0, 12, 28)))
        c.pose("hips", rx=24)
        c.pose("head", rx=-26)
        c.pose("armL", ry=-62)
        c.pose("armR", ry=62)
        c.pose("legL", rx=38, ry=-16)
        c.pose("legR", rx=30, ry=16)
        c.pose("tail", rx=30)
        if alive:
            c.scale_pivot("head", 1.2)
        settle(c, "hips")
        c.lift(1.5)
        bpy.context.view_layer.update()
        hp = c.piv["root"].matrix_world.inverted() @ c.piv["hips"].matrix_world.translation   # root-local (root was lifted)
        WHOOSH = mat("#FFFFFF", rough=0.4, emit=1.5, name="whoosh")
        for i, (dx, dz, L) in enumerate([(1.9, 2.2, 2.6), (-1.9, 2.0, 2.3), (1.3, 0.2, 2.0), (-1.2, 0.4, 1.8), (0.0, 3.6, 2.2)]):
            p0 = Vector((hp.x + dx, hp.y + 1.1, hp.z + dz))
            c.tube("whoosh%d" % i, [tuple(p0), tuple(p0 + Vector((0, L * 0.5, 0.12))), tuple(p0 + Vector((0, L, 0.3)))],
                   0.07, WHOOSH, "root", radii=[1.0, 0.65, 0.12])
        if alive:   # ONE strong effect: the wind of the glide blows the popcorn out of its stuffed cheeks, two streams
            # of kernels flying back past its head on both sides (a comet trail hid behind its screen wing)
            CAMv = Vector((0.7, -1.0, 0.12)).normalized()
            Rv, Uv = screen_axes(CAMv)
            back = -CAMv
            hc = posed(c, "head", (0, -0.1, 4.0))
            trng = random.Random(1218)
            for s in (1, -1):
                ch = posed(c, "head", (1.0 * s, -1.0, 3.62))
                side = 1.0 if (ch - hc).dot(Rv) > 0 else -1.0
                d = (Rv * side * 0.6 + Uv * 0.75 + back * 0.6).normalized()
                for k in range(7):
                    q = ch + d * (0.35 + 0.3 * k + 0.02 * k * k) + Uv * trng.uniform(-0.12, 0.12) + Rv * trng.uniform(-0.08, 0.08)
                    c.popcorn("cheekpop%d_%d" % (s + 1, k), tuple(q), 0.27 - 0.018 * k, "root", trng)
                for j, off in enumerate((0.3, -0.26)):   # two wind lines riding along each stream
                    pts = [ch + d * (0.3 + 0.62 * i) + (Rv * -side * 0.35 + Uv * 0.94).normalized() * (off * (1 + 0.5 * i)) for i in range(4)]
                    c.tube("cheekwind%d_%d" % (s + 1, j), [tuple(p) for p in pts], 0.045, WHOOSH, "root", radii=[0.2, 1.0, 0.7, 0.15])
    elif hero:  # "HOP!": a big leap, screens stretched out like wings
        c.pose("armL", ry=-48)
        c.pose("armR", ry=48)
        c.pose("legL", rx=-25, ry=-12)
        c.pose("legR", rx=15, ry=12)
        c.pose("head", rx=-8)
        c.pose("hips", rx=8)
        c.lift(1.1)
    return {"rarity": "EPIC", "name": "Hop Hop Scoiattolo", "gag": "HOP!", "cam": (0.7, -1.0, 0.12)}


# ---------------------------------------------------------------- Muah Muah Stellina (Legendary)

def build_stellina(c, hero=False):
    skeleton(c, hips=(0, 0, 3.4), spine=(0, 0, 3.6), neck=(0, 0, 4.4), head=(0, 0, 4.6),
             mouth=(0, -1.0, 4.2), arm=(0.9, 0, 4.25), leg=(0.55, 0, 3.2), tail=(0, 0.8, 3.4))
    GOLD = mat("#FFC93C", rough=0.32, metal=0.55, coat=0.6, name="stella_gold")
    BUMP = mat("#FFE07A", rough=0.3, metal=0.4, coat=0.6)
    # never pink (keeps it far from the famous pink starfish): ruby, violet, gold, white
    PINK = mat("#D9183B", rough=0.2, coat=1.0, name="stella_ruby")
    LENS = mat("#3A0B16", rough=0.05, coat=1.0)
    LIPS = mat("#E8213C", rough=0.2, coat=1.0)
    PEARL = mat("#FFF8F0", rough=0.15, coat=1.0, sheen=0.3)
    BOA = mat("#9C6BFF", rough=0.95, sheen=1.0)
    CORAL = mat("#FF9E7A", rough=0.65, name="stella_blush")
    GLOVE = mat("#FFFFFF", rough=0.6, sheen=0.3)
    HEEL = mat("#E3162E", rough=0.15, coat=1.0)
    MOLE = mat("#3A1A10", rough=0.4)
    # "more alive" (p10): shades slid down the nose so she peeks over them with a wink, a bigger pucker, the free arm
    # flung higher, and ONE strong effect: the kiss flies at you as a trail of glowing hearts ending in a big one
    alive = BEAUTY and hero and ALIVE
    blob = []
    if BEAUTY:   # beauty pass: glossy bright gold vinyl, sparkle freckles, gradient lenses, iridescent pearls
        # sunny plush gold, not olive metal: warm orange at the feet to butter yellow at the tips, glossy, no metal
        GOLD = gen_ramp_mat("stella_gold_b", [(0.0, "#F28C12"), (0.45, "#FFC72C"), (1.0, "#FFE36A")], axis=2, rough=0.3,
                            sheen=0.0, coat=0.9)
        GOLD["beauty_done"] = True   # the gradient is its shading; skip the kit's cool tint
        BUMP = mat("#FFFBEA", rough=0.2, coat=1.0, emit=0.25, name="stella_freckle")   # white glints, not gold glow
        LENS = gen_ramp_mat("stella_lens_b", [(0.0, "#8A1A3E"), (0.6, "#2A0812"), (1.0, "#12030A")], axis=2, rough=0.05,
                            sheen=0.0, coat=1.0)
        PEARL = mat("#FFF6EE", rough=0.12, coat=1.0, sheen=0.4, name="stella_pearl_b")
        try:   # a thin film gives real pearls their faint rainbow
            PEARL.node_tree.nodes.get("Principled BSDF").inputs["Thin Film Thickness"].default_value = 420.0
            PEARL.node_tree.nodes.get("Principled BSDF").inputs["Thin Film IOR"].default_value = 1.45
        except Exception:
            pass
        PEARL["beauty_done"] = True
    else:
        c.ball("core", (1.45, 0.95, 1.55), (0, 0, 3.75), GOLD, "spine", seg=32, rings=18)

    def arm(name, piv, base, ang, length, r0, r1):
        d = Vector((math.cos(ang * D2R), 0, math.sin(ang * D2R)))
        mid = Vector(base) + d * (length / 2)
        rot_y = 90 - ang
        tip = Vector(base) + d * length
        if BEAUTY:   # the arm becomes part of one smooth plush star (blob_mesh below): no seam where it meets the body
            blob.extend(tube_elems(base, tip, r0 * 0.98, r1 * 1.05, start=0.25 if name == "crown" else 0.18))
        else:
            c.cyl(name, r0, length, tuple(mid), GOLD, piv, rot=(0, rot_y, 0), r2=r1, seg=24, bevel=0.0)
            c.ball(name + "_tip", r1 * 1.05, tuple(tip), GOLD, piv, seg=18, rings=10)
        for k in range(3):  # starfish bumps (beauty pass: little glowing star freckles)
            p = Vector(base) + d * (length * (0.35 + 0.2 * k)) + Vector((0, -((r0 + (r1 - r0) * (0.35 + 0.2 * k)) * 0.92), 0))
            if BEAUTY:
                star4(c, "%s_bump%d" % (name, k), tuple(p + Vector((0, -0.04, 0))), 0.13 - 0.02 * k, BUMP, piv,
                      rot=(0, 20 * k - 15, 0))
            else:
                c.ball("%s_bump%d" % (name, k), 0.09, tuple(p), BUMP, piv, seg=10, rings=6)
        return tip, d

    # head point (up), arms (upper sides), legs (lower sides)
    arm("crown", "head", (0, 0, 4.4), 90, 2.75, 1.0, 0.38)
    tipL, _ = arm("armL", "armL", (0.7, 0, 4.1), 42 if not hero else 40, 1.95, 0.78, 0.33)
    tipR, _ = arm("armR", "armR", (-0.7, 0, 4.1), 138 if not hero else (134 if alive else 118), 1.95, 0.78, 0.33)
    legL, _ = arm("legL", "legL", (0.45, 0, 3.0), -65, 3.15, 0.85, 0.36)
    legR, _ = arm("legR", "legR", (-0.45, 0, 3.0), -115, 3.15, 0.85, 0.36)
    if BEAUTY:   # the core and all five points as one plush star
        blob_mesh(c, "body", [(0.0, 0.0, 3.75, 1.0, (2.4, 1.55, 2.55))] + blob, GOLD, "spine")
    # white gloves, red wedge heels
    for nm, tip, piv in (("gloveL", tipL, "armL"), ("gloveR", tipR, "armR")):
        c.ball(nm, 0.42, tuple(tip), GLOVE, piv, seg=18, rings=10)
        c.torus(nm + "cuff", 0.36, 0.09, tuple(tip + (Vector((0, 0, 0)) )), GLOVE, piv, rot=(0, 90, 0), seg=18, rseg=6)
    for nm, tip, piv, s in (("heelL", legL, "legL", 1), ("heelR", legR, "legR", -1)):
        c.box(nm, (0.75, 1.0, 0.35), (tip.x, -0.15, 0.2), HEEL, piv, bevel=0.12)
        c.cyl(nm + "spike", 0.08, 0.35, (tip.x + 0.05 * s, 0.25, 0.2), HEEL, piv, bevel=0.0)
    # face: heart sunglasses, arched brows, red lips, beauty mark
    gz = -0.17 if alive else 0.0   # alive: the shades slide down the nose
    for s, n in ((1, "L"), (-1, "R")):
        c.heart("glass" + n, (0.6 * s, -0.98 - (0.03 if alive else 0.0), 5.0 + gz), 0.64, 0.14, PINK, "head", rot=(0, 0, 0))
        c.heart("lens" + n, (0.6 * s, -1.06 - (0.03 if alive else 0.0), 5.0 + gz), 0.5, 0.06, LENS, "head", rot=(0, 0, 0), bevel=0.02)
        if BEAUTY:   # a star glint on each lens
            star4(c, "lensshine" + n, (0.6 * s - 0.17, -1.11 - (0.03 if alive else 0.0), 5.15 + gz), 0.13, M_SHINE(), "head",
                  rot=(0, 12, 0))
        else:
            c.ball("lensshine" + n, (0.12, 0.03, 0.07), (0.6 * s - 0.17, -1.1, 5.14), M_SHINE(), "head", seg=10, rings=6)
        if alive:   # peeking over the shades: the near eye open under long lashes, the other one winking
            if s == 1:
                c.eye("eye" + n, (0.6, -0.9, 5.3), 0.23, "head", yaw=12, pitch=-6, pupil=0.62, iris="#7B4FD6", lash="#1E1A22",
                      look=(-0.1, -0.15), lid=0.12, lid_mat=GOLD)
            else:
                c.eye("eye" + n, (-0.6, -0.95, 5.27), 0.23, "head", yaw=-12, closed=True, arc_mat=MOLE)
                for k in (-1, 0, 1):   # lashes on the wink
                    c.box("winklash%d" % (k + 1), (0.03, 0.03, 0.12), None, MOLE, "head",
                          W=c.M((-0.6 + 0.1 * k, -1.04, 5.21), (0, 25 * k, 0)) @ c.M((0, 0, -0.06)), bevel=0.01, segs=1)
        bz = 0.06 if alive else 0.0
        c.tube("brow" + n, [(0.3 * s, -0.98, 5.62 + bz), (0.6 * s, -1.0, 5.8 + bz + (0.05 if alive and s == 1 else 0.0)),
                            (0.92 * s, -0.95, 5.66 + bz)], 0.05, MOLE, "head")
        c.ball("cheek" + n, (0.22, 0.06, 0.13), (0.78 * s, -0.95, 4.5), CORAL, "head", seg=12, rings=8)
    c.tube("bridge", [(0.25, -1.04 - (0.03 if alive else 0.0), 5.08 + gz), (0.0, -1.1 - (0.03 if alive else 0.0), 5.14 + gz),
                      (-0.25, -1.04 - (0.03 if alive else 0.0), 5.08 + gz)], 0.04, PINK, "head")
    if hero:  # pucker for the air kiss
        if alive:
            c.torus("lipsO", 0.15, 0.1, (0, -1.0, 4.36), LIPS, "head", rot=(90, 0, 0), seg=20, rseg=10)
        else:
            c.torus("lipsO", 0.12, 0.08, (0, -0.98, 4.38), LIPS, "head", rot=(90, 0, 0), seg=18, rseg=8)
    else:
        c.ball("lipTop", (0.28, 0.1, 0.09), (0, -0.98, 4.44), LIPS, "head", seg=16, rings=8)
        c.ball("lipBot", (0.24, 0.1, 0.1), (0, -0.98, 4.3), LIPS, "head", seg=16, rings=8)
    c.ball("mole", 0.05, (0.42, -0.97, 4.6), MOLE, "head", seg=8, rings=6)
    # pearl necklace + violet feather boa
    if BEAUTY:   # graded pearls (big in the middle) on a fine gold chain, with a little ruby heart pendant
        chain = []
        for k in range(15):
            t = -1 + 2 * k / 14
            p = (t * 0.8, -0.95 + 0.12 * abs(t), 4.02 - 0.3 * (1 - t * t))
            chain.append(p)
            c.ball("pearl%d" % k, 0.065 + 0.055 * (1 - t * t), p, PEARL, "spine", seg=16, rings=10)
        c.tube("pearlchain", chain[::2], 0.018, mat("#E8B23A", rough=0.25, metal=1.0, name="stella_chain"), "spine")
        c.heart("pendant", (0.0, -1.08, 3.62), 0.17, 0.07, PINK, "spine")
    else:
        for k in range(13):
            t = -1 + 2 * k / 12
            c.ball("pearl%d" % k, 0.1, (t * 0.75, -0.93 + 0.12 * abs(t), 4.02 - 0.28 * (1 - t * t)), PEARL, "spine", seg=12, rings=8)
    # feather boa worn as a diagonal sash: over the left arm, across the chest, round the right hip.
    # glow-up pass 3: hundreds of thin feathers sticking out all round, so it reads fluffy, not as a balloon tube
    BOA2 = mat("#C7A8FF", rough=0.95, sheen=1.0)
    BOA3 = mat("#8455F0", rough=0.95, sheen=1.0)
    BOACORE = mat("#7A4FE6", rough=0.95, sheen=0.8)
    boa_pts = [(1.75, -0.55, 4.95), (1.2, -0.95, 4.45), (0.2, -1.05, 3.55), (-0.8, -0.98, 2.85), (-1.35, -0.4, 2.6),
               (-1.2, 0.5, 2.75)]
    frng = random.Random(5)
    soft = dict(per=8, thick=0.075, flat=0.45, length=(0.18, 0.3))   # wide, flat, soft feathers (not bristles)
    c.feathers("boa", boa_pts, "spine", (BOA, BOA2, BOA2, BOA3), frng, core_mat=BOACORE, **soft)
    # the loose end hanging off the arm
    c.feathers("boaend", [(1.62, -0.5, 4.75), (1.66, -0.5, 4.3), (1.7, -0.48, 3.95)], "armL", (BOA, BOA2, BOA3), frng,
               core_mat=BOACORE, **soft)
    if hero:  # "MUAH!": blows a kiss, a red heart floats away (red, never pink)
        heart = mat("#E8213C", rough=0.2, coat=1.0, emit=0.5, name="kiss_heart")
        if not alive:
            c.heart("kiss", (-1.45, -1.9, 5.7), 0.42, 0.25, heart, "root", rot=(0, 15, 0))
            c.heart("kiss2", (-2.1, -2.4, 6.55), 0.26, 0.15, heart, "root", rot=(0, -12, 0))
        c.pose("head", ry=-6)
        c.pose("spine", ry=4)
        if alive:   # ONE strong effect: the kiss leaves the lips as a trail of small glowing hearts that grow as they
            # fly up and out toward you, ending in one big glowing heart with a soft red glow and a few sparkles
            c.scale_pivot("head", 1.12)   # bigger face features, pulled back so they stay on the star's surface
            c.move_pivot("head", dy=0.11)
            bpy.context.view_layer.update()
            CAMv = (0.35, -1.0, 0.15)
            Rv, Uv = screen_axes(CAMv)
            Fv = Vector(CAMv).normalized()
            lips = posed(c, "head", (0, -1.12, 4.36))
            KISS = mat("#FF2A4E", rough=0.15, coat=1.0, emit=1.8, emit_hex="#FF1E46", name="kiss_glow")
            for k in range(6):   # it dips under the shades first, then climbs past the raised arm (over the lens it was clutter)
                t = (k + 1) / 7.0
                p = lips + Rv * (-2.1 * t) + Uv * (2.3 * t ** 3 - 0.55 * math.sin(math.pi * t)) + Fv * (0.8 * t)
                c.heart("kisstrail%d" % k, tuple(p), 0.1 + 0.12 * t, 0.05 + 0.05 * t, KISS, "root", rot=(0, (-1) ** k * 14, 0))
            big = lips + Rv * (-2.35) + Uv * 1.75 + Fv * 0.95
            c.heart("kissbig", tuple(big), 0.74, 0.3, KISS, "root", rot=(0, 14, 0))
            glow = _glow_mat("aura_kiss", "#FF4A6A", 2.2, [(0.0, 0.85), (0.45, 0.4), (0.8, 0.06), (1.0, 0.0)])
            gob = _glow_disc(c, "aura_kiss", glow, Matrix.Translation(big - Fv * 0.25) @ facing(Fv) @
                             Matrix.Diagonal((1.35, 1.35, 1.0, 1.0)))
            gob.visible_diffuse = False
            SPK = mat("#FFF1F4", rough=0.3, emit=3.0, emit_hex="#FFD0DA", name="kiss_spark")
            for k, (dx, dz, sz) in enumerate(((0.75, 0.55, 0.17), (-0.7, 0.35, 0.13), (0.45, -0.7, 0.12))):
                star4(c, "kissspark%d" % k, tuple(big + Rv * dx + Uv * dz + Fv * 0.1), sz, SPK, "root", rot=(0, 15 * k, 0))
        if FUNNIER:   # funnier pass: ...and a signed photo of itself for you, sealed with a lipstick kiss
            prot = (4, -10, 22)
            PS = 1.4   # the photo is held out toward you, big enough to read
            PH = (Matrix.Translation(tipL + Vector((0.4, -0.75, -0.8))) @ Euler(tuple(r * D2R for r in prot)).to_matrix().to_4x4()
                  @ Matrix.Diagonal((PS, PS, PS, 1.0)))
            PWHITE = mat("#FFFDF7", rough=0.5, name="photo_white")
            PVIOLET = mat("#5B2BB5", rough=0.35, coat=0.6, name="photo_violet")
            c.box("photo", (0.98, 0.04, 1.2), None, PWHITE, "armL", W=PH, bevel=0.015)
            c.box("photopic", (0.82, 0.05, 0.84), None, PVIOLET, "armL", W=PH @ c.M((0, -0.006, 0.12)), bevel=0.01)
            c.prism("photostar", star_pts(0.34), 0.05, None, GOLD, "armL", W=PH @ c.M((0, -0.04, 0.1)), bevel=0.012)
            for s in (1, -1):   # its own heart shades, even in the photo
                c.heart("photoshades%d" % (s + 1), tuple(PH @ Vector((0.075 * s, -0.075, 0.16))), 0.085 * PS, 0.02, PINK, "armL",
                        rot=prot, bevel=0.0)
            c.text("xoxo", "xoxo", None, 0.22, mat("#C4122F", rough=0.4, name="photo_ink"), "armL",
                   W=PH @ c.M((-0.05, -0.03, -0.44), (90, 0, 0)), extrude=0.004, font=FONT_CHALK)
            kiss_print(c, "photokiss", PH @ c.M((0.22, -0.045, -0.12), (0, -14, 0)), 1.25, LIPS, "armL")
    return {"rarity": "LEGENDARY", "name": "Muah Muah Stellina", "gag": "MUAH!", "cam": (0.35, -1.0, 0.15)}


# ================================================================ WAVE 2 (concepts, 2026-12-09)
# Same recipe as wave 1: one cinema object IS a body part, a big gag pose for the reveal card,
# a calm pose for the to-scale lineup. All [Release] concepts; nothing here is in the game.

def star_pts(r_out, r_in=None, n=5):
    """2D star outline (x, z) for prism(); first point straight up."""
    r_in = r_out * 0.45 if r_in is None else r_in
    pts = []
    for i in range(2 * n):
        a = (90.0 + 180.0 * i / n) * D2R
        r = r_out if i % 2 == 0 else r_in
        pts.append((r * math.cos(a), r * math.sin(a)))
    return pts


def on_ellipsoid(center, radii, d, push=0.0):
    """Point on an ellipsoid in direction d (unit-sphere parameter) and its outward normal."""
    d = Vector(d).normalized()
    n = Vector((d.x / radii[0], d.y / radii[1], d.z / radii[2])).normalized()
    p = Vector(center) + Vector((radii[0] * d.x, radii[1] * d.y, radii[2] * d.z)) + n * push
    return p, n


def facing(n):
    """Rotation whose local Z looks along n (for discs, sockets, rolls)."""
    return Vector(n).normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()


def facing_front(n):
    """Rotation whose local -Y (the front of prisms and eyes) looks along n."""
    return Vector(n).normalized().to_track_quat("-Y", "Z").to_matrix().to_4x4()


def _smooth_path(pts, step):
    """Catmull-Rom curve through pts, resampled about `step` apart (list of Vectors)."""
    P = [Vector(p) for p in pts]
    dense = []
    for i in range(len(P) - 1):
        p0 = P[i - 1] if i > 0 else P[i]
        p1, p2 = P[i], P[i + 1]
        p3 = P[i + 2] if i + 2 < len(P) else P[i + 1]
        for k in range(16):
            t = k / 16.0
            dense.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * (t * t)
                                + (3 * p1 - p0 - 3 * p2 + p3) * (t * t * t)))
    dense.append(P[-1])
    out = [dense[0]]
    acc = 0.0
    for a, b in zip(dense, dense[1:]):
        acc += (b - a).length
        if acc >= step:
            out.append(b)
            acc = 0.0
    if (out[-1] - dense[-1]).length > step * 0.35:
        out.append(dense[-1])
    else:
        out[-1] = dense[-1]
    return out


def strip(c, name, pts, width, thick, material, parent, face=(1, 0, 0), seg=0.45, gap=0.04, widths=None, deco=None):
    """Flat panels laid end to end along a smooth path (a ribbon of tickets, a carpet).
    face: the way the flat side looks (kept square to the path). widths=(start, end) tapers it.
    deco(c, i, W, length, width) adds text or trim; W's local X runs along the path, local Z = face."""
    P = _smooth_path(pts, seg)
    f0 = Vector(face).normalized()
    n = len(P) - 1
    out = []
    for i in range(n):
        a, b = P[i], P[i + 1]
        t = b - a
        L = t.length
        if L < 1e-4:
            continue
        t.normalize()
        f = f0 - t * f0.dot(t)
        if f.length < 1e-4:
            f = t.orthogonal()
        f.normalize()
        y = f.cross(t)
        W = Matrix.Translation((a + b) / 2) @ Matrix((t, y, f)).transposed().to_4x4()
        w = width if widths is None else widths[0] + (widths[1] - widths[0]) * i / max(1, n - 1)
        c.box("%s%d" % (name, i), (max(0.02, L - gap), w, thick), None, material, parent, W=W,
              bevel=min(thick * 0.45, 0.02), segs=2)
        if deco:
            deco(c, i, W, L - gap, w)
        out.append((W, L, w))
    return out


def _under(o, piv):
    p = o.parent
    while p is not None:
        if p == piv:
            return True
        p = p.parent
    return False


def settle(c, pivot="hips"):
    """Move a posed body (everything under `pivot`) so its lowest vertex rests on the floor (z = 0).
    Props parented straight to root stay where they were put."""
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    piv = c.piv[pivot]
    lo = 1e9
    for o in c.objs:
        if o.type not in ("MESH", "CURVE", "FONT") or not _under(o, piv):
            continue
        oe = o.evaluated_get(dg)
        try:
            me = oe.to_mesh()
        except Exception:
            continue
        mw = oe.matrix_world
        for v in me.vertices:
            lo = min(lo, (mw @ v.co).z)
        oe.to_mesh_clear()
    if lo < 1e8:
        c.move_pivot(pivot, dz=-lo / c.piv["root"].scale.z)
        bpy.context.view_layer.update()
    return lo


# ---------------------------------------------------------------- Plin Plin Coccinella (Rare)

def build_coccinella(c, hero=False):
    skeleton(c, hips=(0, 0, 1.15), spine=(0, 0, 1.7), neck=(0, -0.3, 3.15), head=(0, -0.45, 3.4),
             mouth=(0, -1.25, 3.1), arm=(0.9, -0.38, 2.5), leg=(0.46, -0.05, 1.0), tail=(0, 0.9, 1.5))
    SHELL = mat("#E8213C", rough=0.2, coat=0.9)
    INK = mat("#2B2336", rough=0.35, coat=0.5)
    CREAM = mat("#FFF1D6", rough=0.5, sheen=0.2)
    GOLD = mat("#F5B82E", rough=0.28, metal=0.8, coat=0.3)
    lit = 9.0 if hero else 3.0
    BULB = mat("#FFE58A", rough=0.2, emit=lit, emit_hex="#FFC93C", coat=0.6)
    BULB2 = mat("#FFF6DA", rough=0.2, emit=lit * 0.8, emit_hex="#FFF0C0", coat=0.6)
    rng = random.Random(31)
    fun = hero and FUNNIER   # funnier pass: one bulb blows mid-PLIN, and it notices
    DEAD = 1                 # the spot on the side the camera sees
    # "more alive" (p10): a 1.2x head, and ONE strong effect: the bulb blows for real, a jagged flash behind the smoke,
    # glass shards flying and little electric zig-zags
    alive = BEAUTY and fun and ALIVE
    dead_pn = None
    # hand rebuild (p12): the marquee has to read. A candy-apple shell that deepens to dark red at its rim, big
    # ladybug spots (each still a bulb in a gold socket), and the seam down its back lit with a row of tiny chaser
    # bulbs; one sculpted body whose cream belly is painted on in plates, like an insect's underside; one sculpted head
    # with a short snout and a big cream muzzle painted on (pale patches beside the eyes read as a second pair of eyes).
    rb = BEAUTY and REBUILD

    def on_head(p, lift=0.0):   # seats a face detail on the head (the sculpted head moves its surface)
        return Vector(p)
    if rb:
        SHELL = jewel_mat("cocc_shell", (("#FF5A6A", 0.0), ("#F22C47", 0.42), ("#C2152F", 0.82), ("#7A0C22", 1.0)), rough=0.14,
                          metal=0.0, coat=1.0, blend=0.4)
    # round dark body, cream belly
    if rb:
        BELLY_D = Vector((0, -1.0, -0.05)).normalized()

        def cocc_belly(p):   # a cream belly in plates: thin dark seams across it
            d = p.normalized()
            belly = smoothstep(44.0, 36.0, math.degrees(math.acos(max(-1.0, min(1.0, d.dot(BELLY_D))))))
            seam = max(smoothstep(0.05, 0.0, abs(p.z - zc)) for zc in (-0.62, -0.26, 0.1, 0.46))
            return (belly, seam * belly)
        bob, _ = sculpt_mesh(c, "body", (0, -0.05, 2.0), (1.0, 0.92, 1.18), [(tuple(BELLY_D), 0.08, 40.0, 2.0)],
                             mask_mat("cocc_body", "#2B2336", "#FFF1D6", rough=0.5, sheen=0.2, more=("#8C7A66",)), "spine",
                             mask_fn=cocc_belly, nu=160, nv=112)
        displace_mesh(bob, (0, -0.05, 2.0), lambda p: -0.025 * max(smoothstep(0.05, 0.0, abs(p.z - zc)) for zc in (-0.62, -0.26, 0.1, 0.46))
                      * smoothstep(44.0, 36.0, math.degrees(math.acos(max(-1.0, min(1.0, p.normalized().dot(BELLY_D)))))))
    else:
        c.ball("body", (1.0, 0.92, 1.18), (0, -0.05, 2.0), INK, "spine", seg=28, rings=16)
        c.ball("belly", (0.72, 0.42, 0.86), (0, -0.62, 1.95), CREAM, "spine", seg=24, rings=14)
    # the shell IS a cinema marquee: red dome, the seven spots are light bulbs, gold chaser lights round the rim
    SC, SR = Vector((0, 0.42, 2.12)), (1.3, 1.05, 1.5)
    c.ball("shell", SR, tuple(SC), SHELL, "spine", seg=40, rings=24)
    seam = []
    for k in range(10):
        a = 0.3 + (2.7 - 0.3) * k / 9
        seam.append((0, SC.y + SR[1] * math.sin(a) * 1.01, SC.z + SR[2] * math.cos(a) * 1.01))
    c.tube("seam", seam, 0.035, INK, "spine")
    if rb:   # tiny chaser bulbs all down the seam
        for k in range(1, 9):
            a = 0.3 + (2.7 - 0.3) * k / 9
            pn = Vector((0, math.sin(a) / SR[1], math.cos(a) / SR[2])).normalized()
            c.ball("seambulb%d" % k, 0.065, tuple(Vector(seam[k]) + pn * 0.05), BULB if k % 2 else BULB2, "spine", seg=12, rings=8)
    spots = [(0.0, 0.3, 0.95), (0.6, 0.45, 0.5), (0.9, 0.25, -0.1), (0.5, 0.75, -0.4),
             (-0.6, 0.45, 0.5), (-0.9, 0.25, -0.1), (-0.5, 0.75, -0.4)]
    for i, d in enumerate(spots):
        p, n = on_ellipsoid(SC, SR, d)
        R = facing(n)
        c.cyl("spot%d" % i, 0.36 if rb else 0.28, 0.08, None, INK, "spine", seg=28 if rb else 24, bevel=0.03, W=Matrix.Translation(p) @ R)
        c.torus("socket%d" % i, 0.19, 0.04, None, GOLD, "spine", seg=20, rseg=8, W=Matrix.Translation(p + n * 0.05) @ R)
        if fun and i == DEAD:   # PLINK: this one blew, a puff of smoke and a last spark
            dead_pn = (p.copy(), n.copy())
            c.ball("bulb%d" % i, 0.17, None, mat("#6F6A80", rough=0.12, coat=0.9), "spine", seg=16, rings=10,
                   W=Matrix.Translation(p + n * 0.12) @ R)
            SMOKE = mat("#B9B5C4", rough=0.95, sheen=0.6)
            puffs = [(n * 0.3 + Vector((0, 0, 0.12)), 0.1), (n * 0.38 + Vector((0.04, 0, 0.36)), 0.14)]   # a thin wisp...
            C = n * 0.48 + Vector((0, 0, 0.82))                                                            # ...then a little cloud: poof
            puffs += [(C, 0.28), (C + Vector((0.24, 0.04, 0.1)), 0.22), (C + Vector((-0.22, -0.04, 0.13)), 0.21),
                      (C + Vector((0.04, 0.0, 0.32)), 0.22), (C + Vector((0.14, 0.0, -0.17)), 0.19)]
            for k, (off, r) in enumerate(puffs):
                c.ball("smoke%d" % k, r, tuple(p + off), SMOKE, "spine", seg=16, rings=10)
            c.sparkle("zap", tuple(p + n * 0.42 + Vector((-0.12, -0.2, 0.05))), 0.34, BULB, "spine", rot=(0, 25, 0))
        else:
            c.ball("bulb%d" % i, 0.17, None, BULB, "spine", seg=16, rings=10, W=Matrix.Translation(p + n * 0.12) @ R)
    z0 = 1.02
    dz = (z0 - SC.z) / SR[2]
    k = math.sqrt(max(0.0, 1 - dz * dz))
    rim = []
    nb = 15
    for i in range(nb):
        ph = (-120 + 240 * i / (nb - 1)) * D2R
        p, n = on_ellipsoid(SC, SR, (k * math.sin(ph), k * math.cos(ph), dz))
        c.ball("chase%d" % i, 0.085, tuple(p + n * 0.05), BULB if i % 2 == 0 else BULB2, "spine", seg=12, rings=8)
        rim.append(tuple(p + n * 0.02 - Vector((0, 0, 0.13))))
    c.tube("rim", rim, 0.055, GOLD, "spine")
    # dark head, cream muzzle (real ladybugs have pale face patches)
    if rb:
        CHC = Vector((0, -0.45, 3.42))
        MUZ_D = Vector((0, -0.95, -0.3)).normalized()
        PATCH_D = {s: Vector((0.62 * s, -0.55, 0.56)).normalized() for s in (1, -1)}

        def cocc_face(p):   # a big cream muzzle (pale head patches beside the eyes read as a second pair of eyes)
            d = p.normalized()
            return smoothstep(41.0, 33.0, math.degrees(math.acos(max(-1.0, min(1.0, d.dot(MUZ_D))))))
        _, on_head = sculpt_mesh(c, "head", tuple(CHC), (0.82, 0.76, 0.74), [(tuple(MUZ_D), 0.18, (30.0, 18.0, 22.0), 2.0)],
                                 mask_mat("cocc_face", "#2B2336", "#FFF1D6", rough=0.4, sheen=0.2), "head", mask_fn=cocc_face,
                                 nu=176, nv=120)
    else:
        c.ball("head", (0.82, 0.76, 0.74), (0, -0.45, 3.42), INK, "head", seg=32, rings=18)
        c.ball("muzzle", (0.56, 0.3, 0.36), (0, -1.06, 3.2), CREAM, "head", seg=24, rings=14)
    for s in (1, -1):
        cp = (0.37 * s, -1.27, 3.17)
        c.ball("cheek%d" % (s + 1), (0.12, 0.05, 0.08), tuple(on_head(cp, 0.0)) if rb else cp, M_BLUSH(), "head", seg=12, rings=8)
    for s, n in ((1, "L"), (-1, "R")):
        ep = tuple(on_head((0.33 * s, -1.1, 3.6), -0.06)) if rb else (0.33 * s, -1.1, 3.6)
        if fun:               # both eyes wide, glancing back at the bulb that just blew
            c.eye("eye" + n, ep, 0.27, "head", yaw=14 * s, pupil=0.56, look=(0.85, 0.6))
        elif hero and s == 1:   # winks at you as the lights come on
            c.eye("eye" + n, ep, 0.27, "head", yaw=14 * s, closed=True, arc_mat=CREAM)
        else:
            c.eye("eye" + n, ep, 0.27, "head", yaw=14 * s, look=(0.15 * s, 0.12))
    if fun:   # an "eek" grimace and a sweat drop
        if rb:   # seated on the sculpted muzzle
            _, GW_ = surface_frame(on_head, Vector((0, -1.33, 3.1)), -0.035)
            c.ball("grim", (0.24, 0.08, 0.11), None, M_MOUTH(), "mouth", W=GW_, seg=16, rings=10)
            c.box("teeth", (0.36, 0.05, 0.075), None, M_WHITE(), "mouth", W=GW_ @ c.M((0, -0.06, 0.01)), bevel=0.02)
        else:
            c.ball("grim", (0.24, 0.08, 0.11), (0, -1.33, 3.1), M_MOUTH(), "mouth", seg=16, rings=10)
            c.box("teeth", (0.36, 0.05, 0.075), (0, -1.39, 3.11), M_WHITE(), "mouth", bevel=0.02)
        DROP = mat("#9ED8FF", rough=0.06, coat=1.0)
        c.ball("sweat", (0.1, 0.07, 0.13), (0.8, -0.74, 3.74), DROP, "head", seg=14, rings=10)
        c.cyl("sweattip", 0.08, 0.14, (0.8, -0.74, 3.88), DROP, "head", r2=0.0, seg=14, bevel=0.0)
    elif hero:
        c.ball("grin", (0.2, 0.1, 0.12), tuple(on_head((0, -1.33, 3.08), -0.02)) if rb else (0, -1.33, 3.08), M_MOUTH(), "mouth",
               seg=16, rings=10)
        c.ball("grintongue", (0.12, 0.05, 0.06), tuple(on_head((0, -1.39, 3.02), -0.01)) if rb else (0, -1.39, 3.02), M_TONGUE(),
               "mouth", seg=12, rings=8)
    else:
        c.smile("smile", tuple(on_head((0, -1.36, 3.16), 0.01)) if rb else (0, -1.36, 3.16), 0.26, 0.06, 0.028, INK)
    # antennae end in two more bulbs
    for s in (1, -1):
        c.tube("ant%d" % (s + 1), [(0.2 * s, -0.55, 4.0), (0.38 * s, -0.72, 4.55), (0.6 * s, -0.95, 4.92), (0.8 * s, -1.05, 5.05)],
               0.045, INK, "head")
        c.torus("antring%d" % (s + 1), 0.1, 0.035, (0.8 * s, -1.05, 4.98), GOLD, "head", seg=16, rseg=6)
        c.ball("antbulb%d" % (s + 1), 0.17, (0.84 * s, -1.07, 5.1), BULB, "head", seg=16, rings=10)
    # six limbs: arms, a tiny middle pair, legs
    for s, n in ((1, "L"), (-1, "R")):
        c.tube("arm" + n, [(0.78 * s, -0.35, 2.5), (1.08 * s, -0.55, 2.15), (1.22 * s, -0.72, 1.72)], 0.1, INK, "arm" + n)
        c.ball("hand" + n, 0.19, (1.25 * s, -0.78, 1.6), INK, "arm" + n, seg=16, rings=10)
        if hero:   # the middle pair does jazz hands too
            mid, mh = [(0.8 * s, -0.45, 1.75), (1.18 * s, -0.6, 1.88), (1.42 * s, -0.7, 2.1)], (1.46 * s, -0.72, 2.18)
        else:
            mid, mh = [(0.8 * s, -0.45, 1.75), (1.05 * s, -0.68, 1.5), (1.1 * s, -0.85, 1.28)], (1.1 * s, -0.9, 1.2)
        c.tube("mid" + n, mid, 0.075, INK, "spine")
        c.ball("midhand" + n, 0.13, mh, INK, "spine", seg=12, rings=8)
        if rb:   # jointed insect legs: a thick thigh, a knee, a slim shin, a foot in two segments with a little claw
            c.tube("leg" + n, [(0.46 * s, -0.08, 1.02), (0.5 * s, -0.16, 0.6), (0.47 * s, -0.12, 0.26)], 0.15, INK, "leg" + n,
                   radii=[1.25, 0.8, 0.85])
            c.ball("knee" + n, 0.15, (0.5 * s, -0.17, 0.6), INK, "leg" + n, seg=14, rings=8)
            c.ball("foot" + n, (0.2, 0.26, 0.13), (0.48 * s, -0.22, 0.14), INK, "leg" + n, seg=16, rings=10)
            c.ball("toe" + n, (0.14, 0.18, 0.1), (0.49 * s, -0.5, 0.1), INK, "leg" + n, seg=14, rings=8)
            for t in (1, -1):
                c.tube("claw%s%d" % (n, t + 1), [(0.49 * s + 0.06 * t, -0.62, 0.1), (0.5 * s + 0.09 * t, -0.72, 0.08),
                                                 (0.5 * s + 0.1 * t, -0.76, 0.02)], 0.03, GOLD, "leg" + n, radii=[1.0, 0.7, 0.3])
        else:
            c.cyl("leg" + n, 0.16, 0.8, (0.46 * s, -0.1, 0.6), INK, "leg" + n)
            c.ball("foot" + n, (0.26, 0.36, 0.15), (0.48 * s, -0.25, 0.15), INK, "leg" + n, seg=16, rings=10)
    if hero:  # "PLIN!": every bulb snaps on, ta-da arms, a wink
        c.pose("armL", ry=-130)
        c.pose("armR", ry=130)
        c.pose("head", rx=-8, ry=6, rz=26)   # looks back over its shoulder at you while the shell lights up
        for i, p in enumerate([(1.8, -0.6, 4.5), (-1.9, -0.2, 4.1), (2.0, 0.5, 3.0), (-1.7, -0.9, 5.2), (0.1, -1.3, 5.7), (2.2, -0.4, 2.1)]):
            c.sparkle("spark%d" % i, p, rng.uniform(0.18, 0.3), BULB, "root", rot=(0, rng.uniform(0, 40), 0))
        if alive and dead_pn is not None:   # the bulb blows for real (the spine is not posed: spine space = root space)
            c.scale_pivot("head", 1.2)
            p0, n0 = dead_pn
            CAMv = Vector((0.95, -0.85, 0.42)).normalized()
            Rv, Uv = screen_axes(CAMv)
            brng = random.Random(1704)
            ctr = p0 + n0 * 0.3 + Vector((0, 0, 0.12))

            def jag(Rb, n_):
                pts = []
                for k in range(2 * n_):
                    a = math.pi * k / n_ + brng.uniform(-0.1, 0.1)
                    rr = Rb * (brng.uniform(0.88, 1.15) if k % 2 == 0 else brng.uniform(0.45, 0.58))
                    pts.append((rr * math.cos(a), rr * math.sin(a)))
                return pts
            for k, (hexc, Rb, back, em) in enumerate((("#FFC93C", 1.2, 0.16, 2.2), ("#FFFBE8", 0.76, 0.1, 3.0))):
                BM = mat(hexc, rough=0.4, emit=em, emit_hex=hexc, name="cocc_blow%d" % k)
                c.prism("blowburst%d" % k, jag(Rb, 11), 0.03, None, BM, "spine",
                        W=Matrix.Translation(ctr - CAMv * back) @ facing_front(CAMv), bevel=0.0)
            GLASS = mat("#DDF2FF", rough=0.05, coat=1.0, emit=0.4, emit_hex="#BFE6FF", name="cocc_glass")
            for k in range(7):   # shards of the bulb flying out across the picture
                a = math.radians(-60 + 26 * k + brng.uniform(-8, 8))
                dv = (Rv * math.cos(a) + Uv * math.sin(a)) * 0.85 + n0 * 0.35
                q = ctr + dv * brng.uniform(0.85, 1.3)
                sz = brng.uniform(0.07, 0.11)
                c.prism("shard%d" % k, [(0, sz * 1.4), (sz, -sz * 0.6), (-sz * 0.8, -sz * 0.9)], 0.02, None, GLASS, "spine",
                        W=Matrix.Translation(q) @ facing_front(CAMv) @ c.M((0, 0, 0), (0, brng.uniform(0, 360), 0)), bevel=0.005)
            ZAPM = mat("#FFF27A", rough=0.3, emit=4.0, emit_hex="#FFE34D", name="cocc_zap")
            for k, a in enumerate((25, 150, 255)):   # three little electric zig-zags
                dv = Rv * math.cos(math.radians(a)) + Uv * math.sin(math.radians(a))
                side = Rv * -math.sin(math.radians(a)) + Uv * math.cos(math.radians(a))
                zz = [ctr + dv * (0.32 + 0.14 * j) + side * (0.07 * (1 if j % 2 else -1)) - CAMv * 0.05 for j in range(6)]
                c.tube("zap%d" % k, [tuple(q) for q in zz], 0.022, ZAPM, "spine", order=1)
        c.lift(0.18)
    return {"rarity": "RARE", "name": "Plin Plin Coccinella", "gag": "PLIN!", "cam": (0.95, -0.85, 0.42), "exposure": 0.35}


# ---------------------------------------------------------------- Bu Bu Opossum (Rare)

def build_opossum(c, hero=False):
    skeleton(c, hips=(0, 0, 1.05), spine=(0, 0, 1.5), neck=(0, -0.2, 2.6), head=(0, -0.3, 2.85),
             mouth=(0, -1.45, 2.65), arm=(0.62, -0.45, 2.3), leg=(0.42, 0.05, 0.9), tail=(0, 0.8, 1.0))
    FUR = mat("#B9B3C7", rough=0.75, sheen=0.5)
    FURL = mat("#ECE7F3", rough=0.75, sheen=0.5)
    FACE = mat("#FFF9F2", rough=0.6, sheen=0.4)
    EAR = mat("#2B2430", rough=0.5, coat=0.3)
    PINK = mat("#FFB0C4", rough=0.55, sheen=0.2)
    NOSE = mat("#FF7FA3", rough=0.25, coat=0.7)
    TICKET = mat("#E8213C", rough=0.45, coat=0.3)
    TINK = mat("#FFF4DE", rough=0.5)
    BOX = radial_stripes_mat("pos_box", "#E8213C", "#FFF8EE", n=6)
    rng = random.Random(23)
    HC, HR = (0, -0.4, 2.95), (0.78, 0.74, 0.68)
    # hand rebuild (p12): one sculpted head that tapers into the long opossum snout (a ball with a snout ball and a
    # crown ball stuck on), the grey crown painted over the white face with a soft edge; a coarse, shaggy grey body
    # with its pale belly painted on.
    rb = BEAUTY and REBUILD

    def on_head(p, lift=0.0):   # seats a face detail on the head (the sculpted head moves its surface)
        return Vector(p)
    if rb:
        FUR = mat("#A19AB2", rough=0.75, sheen=0.5, name="opo_fur")   # a deeper grizzled grey, so the pale belly reads
        OB_D = Vector((0, -1.0, -0.08)).normalized()
        OBR = (0.96, 0.86, 1.1)
        olob = [(tuple(OB_D), 0.06, 40.0, 2.0)]
        for i in range(15):   # a scruffy outline: tufts of coarse fur in a ring round the sides (all-over clumps read
            t = 2 * math.pi * (i + 0.3) / 15   # as bubble wrap); in the playing-dead pose this ring is the silhouette
            olob.append(((math.cos(t), 0.18, math.sin(t) * 1.1), 0.11 + 0.035 * ((i * 5) % 3) / 2, 10.5, 1.5))

        def opo_belly(p):   # the pale belly, a clear soft edge against the grizzled grey sides
            return smoothstep(46.0, 35.0, math.degrees(math.acos(max(-1.0, min(1.0, p.normalized().dot(OB_D))))))
        OBM = mask_mat("opo_body", "#A19AB2", "#F4F0F8", rough=0.75, sheen=0.5)
        fur_strokes(OBM, scale=26.0, stretch=0.2, strength=0.34)
        sculpt_mesh(c, "body", (0, 0.05, 1.5), OBR, olob, OBM, "spine", mask_fn=opo_belly, nu=208, nv=144)
        SN_D = Vector((0, -0.986, -0.169)).normalized()
        CROWN_D = Vector((0, 0.45, 0.89)).normalized()

        def opo_face(p):   # the grey crown over the white face
            return smoothstep(58.0, 46.0, math.degrees(math.acos(max(-1.0, min(1.0, p.normalized().dot(CROWN_D))))))
        hlob = [(tuple(SN_D), 0.78, (13.0, 11.0, 12.0), 2.0), ((0.7, -0.6, -0.35), 0.08, 18.0, 1.4),
                ((-0.7, -0.6, -0.35), 0.08, 18.0, 1.4), ((0.85, -0.2, -0.5), 0.07, 14.0, 1.35), ((-0.85, -0.2, -0.5), 0.07, 14.0, 1.35)]
        _, on_head = sculpt_mesh(c, "head", HC, HR, hlob,
                                 mask_mat("opo_face", "#FFF9F2", "#A19AB2", rough=0.6, sheen=0.4), "head",
                                 mask_fn=opo_face, nu=256, nv=176)
        c.ball("nose", (0.16, 0.12, 0.13), tuple(on_head((0, -1.98, 2.68), 0.05)), NOSE, "head", seg=16, rings=10)
    else:
        c.ball("body", (0.98, 0.88, 1.12), (0, 0.05, 1.5), FUR, "spine", seg=28, rings=16)
        c.ball("belly", (0.68, 0.42, 0.8), (0, -0.5, 1.42), FURL, "spine", seg=24, rings=14)
        c.ball("head", HR, HC, FACE, "head", seg=32, rings=18)
        c.ball("crown", (0.74, 0.62, 0.55), (0, -0.12, 3.18), FUR, "head", seg=28, rings=16)
        # long pointy opossum snout (a short one read as a mouse)
        c.ball("snout", (0.34, 0.8, 0.28), (0, -1.22, 2.78), FACE, "head", rot=(8, 0, 0), seg=24, rings=14)
        c.ball("nose", (0.16, 0.12, 0.13), (0, -1.98, 2.68), NOSE, "head", seg=16, rings=10)
    EARIN = mat("#8C6A7E", rough=0.6)
    for s in (1, -1):
        # tall oval ears with pale tips, set on the sides like a real opossum's
        # (two round black ears on a round head would echo the famous mouse silhouette)
        Wr = (Matrix.Translation(Vector((0.62 * s, -0.22, 3.48))) @ Euler((80 * D2R, 0, 30 * s * D2R)).to_matrix().to_4x4()
              @ Matrix.Diagonal((0.72, 1.18, 1.0, 1.0)))
        c.cyl("ear%d" % (s + 1), 0.36, 0.1, None, EAR, "head", seg=24, bevel=0.04, W=Wr)
        c.cyl("earin%d" % (s + 1), 0.24, 0.04, None, EARIN, "head", seg=20, bevel=0.0, W=Wr @ Matrix.Translation(Vector((0, 0, 0.07))))
        c.ball("eartip%d" % (s + 1), (0.2, 0.09, 0.08), None, FURL, "head", seg=14, rings=8,
               W=Wr @ Matrix.Translation(Vector((0, 0.3, 0.02))))
        cp = (0.48 * s, -0.98, 2.8)
        c.ball("cheek%d" % (s + 1), (0.13, 0.05, 0.08), tuple(on_head(cp, 0.0)) if rb else cp, M_BLUSH(), "head", seg=12, rings=8)
        for k, dz in enumerate((0.05, -0.06)):
            w0 = Vector((0.18 * s, -1.72, 2.74 + dz))
            if rb:   # rooted on the sculpted snout
                w0 = on_head(w0, -0.01)
            c.tube("whisk%d%d" % (s + 1, k), [tuple(w0), (0.45 * s, -1.77, 2.77 + dz * 1.5), (0.72 * s, -1.73, 2.82 + dz * 2.5)],
                   0.012, EAR, "head")

    def on_face(x, z, out=0.03):
        if rb:
            return tuple(on_head((x, HC[1] - HR[1], z), out))
        q = 1 - ((x - HC[0]) / HR[0]) ** 2 - ((z - HC[2]) / HR[2]) ** 2
        return (x, HC[1] - HR[1] * math.sqrt(max(q, 0.0)) - out, z)

    fun = hero and FUNNIER   # funnier pass: one eye peeks to check if you are still watching
    PEEK = 1
    for s, n in ((1, "L"), (-1, "R")):
        ep = tuple(on_head((0.3 * s, -1.02, 3.12), -0.05)) if rb else (0.3 * s, -1.02, 3.12)
        if fun and s == PEEK:
            c.eye("eye" + n, ep, 0.25, "head", yaw=16 * s, pupil=0.72, look=(0.0, -0.15),
                  lid=0.42, lid_mat=FUR)
        elif hero:   # X eyes: it is playing dead
            x0, z0 = 0.3 * s, 3.12
            for k, (a, b) in enumerate((((-0.13, 0.13), (0.13, -0.13)), ((-0.13, -0.13), (0.13, 0.13)))):
                c.tube("x%s%d" % (n, k), [on_face(x0 + a[0], z0 + a[1]), on_face(x0, z0), on_face(x0 + b[0], z0 + b[1])], 0.045, EAR, "head")
        else:      # big nervous eyes glancing sideways, worried brows
            c.eye("eye" + n, ep, 0.25, "head", yaw=16 * s, pupil=0.78, look=(-0.55, 0.05))
            bp_ = (0.3 * s, -0.92, 3.43)
            c.brow("brow" + n, tuple(on_head(bp_, 0.03)) if rb else bp_, 0.3, -22 * s, 0.06, EAR, "head", yaw=14 * s)
    MO_P = (0, -1.84, 2.56)   # where the ghost's tail goes into the mouth
    if hero and rb:   # the open mouth under the snout tip, the tongue lolling out of it
        mq, MWo = surface_frame(on_head, Vector((0, -1.78, 2.54)), -0.03)
        MO_P = tuple(mq + Vector((0, -0.05, 0)))
        c.ball("mouthO", (0.14, 0.08, 0.08), None, M_MOUTH(), "mouth", W=MWo, seg=14, rings=8)
        c.tube("tongue", [tuple(mq + Vector((0.03, -0.04, -0.02))), tuple(mq + Vector((0.13, -0.16, -0.1))),
                          tuple(mq + Vector((0.22, -0.21, -0.24)))], 0.06, M_TONGUE(), "mouth", radii=[1.0, 1.0, 0.8])
    elif hero:
        c.ball("mouthO", (0.14, 0.08, 0.08), (0, -1.78, 2.54), M_MOUTH(), "mouth", seg=14, rings=8)
        c.tube("tongue", [(0.03, -1.83, 2.52), (0.13, -1.95, 2.44), (0.22, -2.0, 2.3)], 0.06, M_TONGUE(), "mouth", radii=[1.0, 1.0, 0.8])
    else:
        c.smile("mouth", tuple(on_head((0, -1.8, 2.56), 0.01)) if rb else (0, -1.8, 2.56), 0.18, -0.03, 0.022, EAR)
        DROP = mat("#9ED8FF", rough=0.06, coat=1.0)
        c.ball("sweat", (0.1, 0.07, 0.13), (-0.74, -0.78, 3.32), DROP, "head", seg=14, rings=10)
        c.cyl("sweattip", 0.08, 0.14, (-0.74, -0.78, 3.46), DROP, "head", r2=0.0, seg=14, bevel=0.0)
    PAD = mat("#FFC9D6", rough=0.5, sheen=0.2, name="opo_pad")
    LIMB = mat("#4A4352", rough=0.7, sheen=0.45, name="opo_limb") if rb else FUR   # an opossum's dark legs: pink hands pop
    for s, n in ((1, "L"), (-1, "R")):
        if hero and rb:   # stiff arms up at the sky, ending in the opossum's little pink star-shaped hands
            c.tube("arm" + n, [(0.55 * s, -0.42, 2.3), (0.66 * s, -0.48, 1.9), (0.72 * s, -0.5, 1.55)], 0.13, FUR, "arm" + n,
                   radii=[1.15, 0.95, 0.8])
            c.tube("sock" + n, [(0.68 * s, -0.49, 1.78), (0.71 * s, -0.5, 1.62), (0.725 * s, -0.5, 1.5)], 0.125, LIMB, "arm" + n,
                   radii=[1.0, 0.92, 0.85])
            hc_ = Vector((0.73 * s, -0.5, 1.45))
            c.ball("hand" + n, (0.13, 0.08, 0.13), tuple(hc_), PINK, "arm" + n, seg=14, rings=8)
            for k in range(5):   # five fingers spread like a star, a round pad on each tip
                a = math.radians(-64 + 32 * k)
                dv = Vector((math.sin(a) * s, -0.12, -math.cos(a)))
                f0, f1 = hc_ + dv * 0.08, hc_ + dv * 0.25
                c.tube("finger%s%d" % (n, k), [tuple(f0), tuple(f0.lerp(f1, 0.5)), tuple(f1)], 0.034, PINK, "arm" + n,
                       radii=[1.0, 0.9, 0.85])
                c.ball("fpad%s%d" % (n, k), 0.046, tuple(f1 + dv * 0.02), PAD, "arm" + n, seg=10, rings=6)
        elif hero:   # stiff arms, posed to point at the sky
            c.tube("arm" + n, [(0.55 * s, -0.42, 2.3), (0.66 * s, -0.48, 1.9), (0.72 * s, -0.5, 1.55)], 0.13, FUR, "arm" + n)
            c.ball("hand" + n, 0.16, (0.73 * s, -0.5, 1.45), PINK, "arm" + n, seg=14, rings=8)
        else:      # clutching the popcorn
            c.tube("arm" + n, [(0.55 * s, -0.4, 2.3), (0.74 * s, -0.8, 2.02), (0.42 * s, -1.12, 1.98)], 0.13, FUR, "arm" + n)
            c.ball("hand" + n, 0.15, (0.36 * s, -1.2, 1.98), PINK, "arm" + n, seg=14, rings=8)
        if rb:   # a tapered leg and a hand-like hind foot: four toes and the opossum's thumb sticking out to the side
            c.tube("leg" + n, [(0.42 * s, 0.02, 0.86), (0.43 * s, 0.0, 0.52), (0.45 * s, -0.04, 0.2)], 0.2, LIMB, "leg" + n,
                   radii=[1.15, 0.95, 0.72])
            fc = Vector((0.45 * s, -0.2, 0.12))
            c.ball("foot" + n, (0.2, 0.27, 0.11), tuple(fc), PINK, "leg" + n, seg=16, rings=10)
            for k in range(4):
                t0 = fc + Vector(((k - 1.5) * 0.085 * s + 0.03 * s, -0.2, 0.0))
                t1 = t0 + Vector(((k - 1.5) * 0.05 * s, -0.19, 0.01))
                c.tube("toe%s%d" % (n, k), [tuple(t0), tuple(t0.lerp(t1, 0.5) + Vector((0, 0, 0.015))), tuple(t1)], 0.04, PINK,
                       "leg" + n, radii=[1.0, 0.9, 0.85])
                c.ball("tpad%s%d" % (n, k), 0.052, tuple(t1 + Vector((0, -0.02, 0))), PAD, "leg" + n, seg=10, rings=6)
            h0 = fc + Vector((-0.15 * s, -0.08, 0.0))
            h1 = h0 + Vector((-0.2 * s, -0.08, 0.01))
            c.tube("thumb" + n, [tuple(h0), tuple(h0.lerp(h1, 0.5)), tuple(h1)], 0.05, PINK, "leg" + n, radii=[1.0, 0.9, 0.85])
            c.ball("thpad" + n, 0.062, tuple(h1 + Vector((-0.02 * s, -0.01, 0))), PAD, "leg" + n, seg=10, rings=6)
        else:
            c.cyl("leg" + n, 0.2, 0.72, (0.42 * s, 0.0, 0.5), FUR, "leg" + n)
            c.ball("foot" + n, (0.24, 0.36, 0.14), (0.45 * s, -0.2, 0.14), PINK, "leg" + n, seg=16, rings=10)

    def admit(parent):
        def deco(c_, i, W, L, w):
            if i % 2 == 0:
                c_.text("admit%d" % i, "ADMIT\nONE", None, 0.11, TINK, parent, extrude=0.004,
                        W=W @ Matrix.Translation(Vector((0, 0, 0.022))))
        return deco

    if not hero:
        c.cyl("box", 0.3, 0.6, (0, -1.28, 1.95), BOX, "spine", r2=0.4, seg=32, bevel=0.02)
        for i, p in enumerate([(0, -1.28, 2.32), (0.18, -1.2, 2.3), (-0.17, -1.35, 2.31), (0.05, -1.45, 2.36), (-0.04, -1.12, 2.4)]):
            c.popcorn("pop%d" % i, p, 0.2, "spine", rng)
        # the tail IS a ribbon of ADMIT ONE tickets, curled like an opossum's
        tail = [(0, 0.75, 1.0), (0, 1.35, 0.72), (0, 1.95, 0.95), (0, 2.2, 1.6), (0, 1.95, 2.15), (0, 1.5, 2.15), (0, 1.38, 1.75)]
        strip(c, "ticket", tail, 0.36, 0.035, TICKET, "tail", face=(1, 0, 0), seg=0.5, gap=0.05, deco=admit("tail"))
    else:
        # the ticket roll unspools across the floor; the popcorn went flying
        path = [(-0.6, 0.25, 0.02), (-1.3, -0.1, 0.02), (-1.75, -0.9, 0.02), (-1.25, -1.75, 0.02), (-0.2, -1.95, 0.02),
                (0.7, -2.35, 0.02), (1.45, -2.55, 0.02)]
        strip(c, "ticket", path, 0.36, 0.035, TICKET, "root", face=(0, 0, 1), seg=0.5, gap=0.05, deco=admit("root"))
        end, prev = Vector(path[-1]), Vector(path[-2])
        tdir = (end - prev).normalized()
        Wroll = Matrix.Translation(end + tdir * 0.3 + Vector((0, 0, 0.3))) @ facing(Vector((-tdir.y, tdir.x, 0)))
        c.cyl("roll", 0.3, 0.37, None, TICKET, "root", seg=32, bevel=0.03, W=Wroll)
        c.cyl("rollcore", 0.1, 0.39, None, TINK, "root", seg=16, bevel=0.0, W=Wroll)
        Wb = Matrix.Translation(Vector((2.35, -1.35, 0.36))) @ Euler((0, 90 * D2R, -35 * D2R)).to_matrix().to_4x4()
        c.cyl("box", 0.3, 0.6, None, BOX, "root", r2=0.4, seg=32, bevel=0.02, W=Wb)
        for i, p in enumerate([(2.95, -1.7, 0.12), (3.25, -1.4, 0.12), (2.8, -2.05, 0.12), (3.35, -1.95, 0.12), (2.45, -2.25, 0.12),
                               (3.65, -1.6, 0.12), (3.0, -1.15, 0.12), (2.7, -1.55, 0.3)]):
            c.popcorn("spill%d" % i, p, 0.2, "root", rng)
        if fun:   # the last ticket of the roll says it all
            TW = Matrix.Translation(Vector((-0.35, -2.85, 0.03))) @ Euler((0, 0, 24 * D2R)).to_matrix().to_4x4()
            c.box("endticket", (1.5, 0.7, 0.045), None, TICKET, "root", W=TW, bevel=0.02)
            c.box("endframe", (1.32, 0.52, 0.01), None, TINK, "root", W=TW @ Matrix.Translation(Vector((0, 0, 0.026))), bevel=0.0, segs=1)
            c.box("endinner", (1.24, 0.44, 0.012), None, TICKET, "root", W=TW @ Matrix.Translation(Vector((0, 0, 0.03))), bevel=0.0, segs=1)
            c.text("theend", "THE END", None, 0.27, TINK, "root", extrude=0.006, W=TW @ Matrix.Translation(Vector((0, 0, 0.04))))
    c.scale_pivot("root", 1.12)   # clears the 4-stud Rare minimum
    # "more alive" (p10): a 1.2x head, and ONE strong effect: playing dead so well that its little ghost floats up out
    # of its mouth (a comic soul on a wispy tail, with a halo), peeking back at you
    alive = BEAUTY and fun and ALIVE
    if hero:  # "BU!": the scary bit got it. Flat on its back, legs up, tongue out
        c.pose("hips", rx=-85, rz=-90)
        c.pose("head", rz=35)
        c.pose("armL", rx=-80)
        c.pose("armR", rx=-80)
        c.pose("legL", rx=-75, ry=-10)
        c.pose("legR", rx=-75, ry=10)
        if alive:
            c.scale_pivot("head", 1.2)
        if alive and rb:   # longer stiff legs, so the little pink feet stick up clear of the body: feet in the air
            for nm in ("legL", "legR"):
                c.scale_pivot(nm, 1.45)
        settle(c, "hips")
        if alive:   # the ghost, built in root space from the posed mouth, rising in the picture plane
            bpy.context.view_layer.update()
            CAMv = Vector((0.5, -1.0, 0.8)).normalized()
            Rv, Uv = screen_axes(CAMv)
            mo = posed(c, "mouth", MO_P)
            G = mo + Uv * 1.75 + Rv * 0.35 + CAMv * 0.3
            GHOST = mat("#F6F9FF", rough=0.35, emit=0.55, emit_hex="#E4EEFF", sheen=0.4, name="opo_ghost")
            gW = Matrix.Translation(G) @ frame_zx(Uv, Rv)   # local Z up the picture, X across it
            c.ball("ghostbody", (0.42, 0.38, 0.5), None, GHOST, "root", W=gW, seg=28, rings=16)
            # the wispy tail curls down into its open mouth
            tail = [G - Uv * 0.35, G - Uv * 0.75 - Rv * 0.22, G - Uv * 1.15 + Rv * 0.08, mo + Uv * 0.28 - Rv * 0.12, mo + Uv * 0.05]
            c.tube("ghosttail", [tuple(p) for p in catmull(tail, 4)], 0.3, GHOST, "root",
                   radii=[1.0 - 0.8 * i / (4 * (len(tail) - 1)) for i in range(4 * (len(tail) - 1) + 1)])
            front = G + CAMv * 0.36
            for s in (1, -1):   # dot eyes looking back at you, little waving arms
                c.ball("ghosteye%d" % (s + 1), 0.065, tuple(front + Rv * (0.14 * s) + Uv * 0.1), M_PUPIL(), "root", seg=10, rings=6)
                c.ball("ghostarm%d" % (s + 1), (0.09, 0.09, 0.16), None, GHOST, "root", seg=12, rings=8,
                       W=Matrix.Translation(G + Rv * (0.43 * s) + Uv * (0.08 + 0.12 * (s > 0))) @ frame_zx(Rv * s + Uv * 0.6, CAMv))
            c.ball("ghostmouth", (0.05, 0.03, 0.06), tuple(front + Uv * -0.09 - CAMv * 0.02), M_MOUTH(), "root", seg=10, rings=6)
            HALO = mat("#FFD34D", rough=0.25, metal=0.3, emit=2.2, emit_hex="#FFC93C", name="opo_halo")
            c.torus("ghosthalo", 0.25, 0.035, None, HALO, "root", seg=32, rseg=8,
                    W=Matrix.Translation(G + Uv * 0.68) @ frame_zx((Uv * 0.75 + CAMv * 0.66).normalized(), Rv))
            glow = _glow_mat("aura_soul", "#DDE8FF", 1.6, [(0.0, 0.8), (0.45, 0.35), (0.85, 0.05), (1.0, 0.0)])
            gob = _glow_disc(c, "aura_soul", glow, Matrix.Translation(G - CAMv * 0.5) @ facing(CAMv) @ Matrix.Diagonal((1.25, 1.25, 1.0, 1.0)))
            gob.visible_diffuse = False
    return {"rarity": "RARE", "name": "Bu Bu Opossum", "gag": "BU!", "cam": (0.5, -1.0, 0.8) if hero else (0.62, -1.0, 0.3), "exposure": 0.7}


# ---------------------------------------------------------------- Mah Mah Volpe (Epic)

def build_volpe(c, hero=False):
    skeleton(c, hips=(0, 0, 1.6), spine=(0, 0, 2.1), neck=(0, -0.15, 3.45), head=(0, -0.32, 3.85),
             mouth=(0, -1.45, 3.75), arm=(0.72, -0.12, 3.2), leg=(0.42, 0.0, 1.55), tail=(0, 0.65, 1.75))
    FOX = mat("#F27A2A", rough=0.6, sheen=0.4)
    CREAM = mat("#FFF3E2", rough=0.65, sheen=0.4)
    SOCK = mat("#3E2620", rough=0.55, sheen=0.3)
    BERET = mat("#B5172F", rough=0.75, sheen=0.6)
    GOLD = mat("#F5B82E", rough=0.25, metal=0.85)
    CARD = mat("#FFFDF6", rough=0.4, coat=0.3)
    STAR = mat("#FFC21A", rough=0.3, metal=0.3, emit=0.6, coat=0.5)
    DUD = mat("#B3AEC2", rough=0.55)
    PAPER = mat("#FFFDF6", rough=0.6)
    LINE = mat("#9AA3C7", rough=0.6)
    fun = hero and FUNNIER   # funnier pass: the critic secretly loved it (a tear, a hanky, five stars on both ears)
    # "more alive" (p10): a 1.22x head (bigger rating-card ears too), and ONE strong effect: the five stars it secretly
    # gave burst up out of the dropped notepad in a glowing arc, growing as they rise
    alive = BEAUTY and fun and ALIVE
    # hand rebuild (p11): a fox's real build instead of stacked primitives: one sculpted head with painted fox markings,
    # hips that grow out of the body into tapered legs in black stockings with toed paws, and a fatter brush with a
    # flame-shaped white tip. The plush step fuses the rest of each colour into one seamless mesh.
    rb = BEAUTY and REBUILD
    # body with a cream bib and an arty striped scarf
    c.ball("torso", (0.82, 0.72, 1.12), (0, 0.0, 2.58), FOX, "spine", seg=28, rings=16)
    c.ball("chest", (0.56, 0.4, 0.82), (0, -0.46, 2.72), CREAM, "spine", seg=24, rings=14)
    c.torus("scarf", 0.6, 0.15, (0, -0.08, 3.25), radial_stripes_mat("volpe_scarf_ring", "#2E2A40", "#F2C14E", n=10, rough=0.8, coat=0.0),
            "spine", rot=(6, 0, 0), seg=36, rseg=10)
    c.box("scarfend", (0.28, 0.09, 0.8), (0.34, -0.72, 2.8), ramp_mat("volpe_scarf_end", ["#2E2A40", "#F2C14E"], axis=(0.0, 0.0, 1.0), freq=22.0, rough=0.8),
          "spine", rot=(10, 0, -10), bevel=0.04)
    # head: cheek fluff, cream muzzle, half-lidded critic eyes, one brow up, a monocle
    def on_head(p, lift=0.0):   # seats a face detail on the head (the sculpted head moves its surface)
        return Vector(p)
    if rb:   # ONE sculpted head with painted fox markings, not a raccoon mask of round balls: a snout that rises into
        # the brow between the eyes, full cheeks that end in pointed tufts, white only on the cheeks, the lower snout and
        # the chin, and the orange bridge running down to the nose
        HC = Vector((0, -0.32, 4.1))

        def fox_face(p):
            ax_ = abs(p.x)
            cheek = -0.14 + 0.12 * smoothstep(0.35, 0.85, ax_)          # just under the eyes, rising to the sides
            snout = 0.1414 * p.y + 0.04                                  # along the snout, a little above its axis
            ts = smoothstep(0.34, 0.18, ax_) * smoothstep(-0.78, -0.98, p.y)
            zl = cheek + (snout - cheek) * ts
            return smoothstep(0.05, -0.3, p.y) * smoothstep(zl + 0.035, zl - 0.035, p.z)
        lobes = [((0, -0.99, -0.14), 0.6, (16.0, 10.0, 22.0), 2.0)]       # snout: narrow above, full below into the chin
        for s in (1, -1):
            lobes += [((0.75 * s, -0.55, -0.25), 0.1, 30.0, 2.0),          # full cheeks
                      ((0.92 * s, -0.25, -0.3), 0.34, 12.0, 1.25),        # cheek tufts, pointed
                      ((0.74 * s, -0.3, -0.6), 0.26, 11.0, 1.25)]
        _, on_head = sculpt_mesh(c, "head", HC, (0.92, 0.82, 0.78), lobes, mask_mat("volpe_face", "#F27A2A", "#FFF3E2"),
                                 "head", mask_fn=fox_face, nu=224, nv=144)
    else:
        c.ball("head", (0.92, 0.82, 0.78), (0, -0.32, 4.1), FOX, "head", seg=32, rings=18)
        c.ball("muzzle", (0.42, 0.64, 0.34), (0, -1.1, 3.93), CREAM, "head", rot=(6, 0, 0), seg=24, rings=14)
    c.ball("nose", (0.15, 0.12, 0.12), (0, -1.73, 3.9), SOCK, "head", seg=16, rings=10)
    for s in (1, -1):
        if not rb:
            c.ball("cheekfluff%d" % (s + 1), (0.5, 0.42, 0.36), (0.62 * s, -0.72, 3.86), CREAM, "head", rot=(0, 0, 25 * s), seg=24, rings=12)
    for s, n in ((1, "L"), (-1, "R")):
        c.eye("eye" + n, (0.36 * s, -1.04, 4.22), 0.25, "head", yaw=18 * s, pupil=0.5, iris="#F2A93B",
              lid=0.5 if hero else 0.4, lid_mat=FOX, look=(0.45, 0.0) if hero else (0.0, -0.1))
    c.brow("browL", (0.36, -0.95, 4.54 if hero else 4.5), 0.34, 24 if hero else 16, 0.07, SOCK, "head", yaw=18)
    c.brow("browR", (-0.36, -1.02, 4.45), 0.34, 6, 0.07, SOCK, "head", yaw=-18)
    c.torus("monocle", 0.3, 0.035, (-0.36, -1.2, 4.22), GOLD, "head", rot=(90, 0, -18), seg=32, rseg=8)
    c.tube("monochain", [(-0.62, -1.17, 4.05), (-0.78, -1.0, 3.7), (-0.62, -0.88, 3.35)], 0.018, GOLD, "head")
    if hero:
        c.ball("meh", (0.15, 0.06, 0.06), tuple(on_head((0.03, -1.6, 3.71), 0.03)) if rb else (0.03, -1.6, 3.71), M_MOUTH(), "mouth",
               rot=(0, -8, 0), seg=14, rings=8)
    else:
        c.tube("smirk", [(-0.15, -1.58, 3.72), (-0.04, -1.62, 3.7), (0.07, -1.61, 3.72), (0.17, -1.57, 3.77)], 0.022, SOCK, "mouth")
    # beret, tipped to one side
    BW = Matrix.Translation(Vector((0.1, -0.3, 4.86))) @ Euler((-6 * D2R, 14 * D2R, 0)).to_matrix().to_4x4()
    c.ball("beret", (0.66, 0.62, 0.2), None, BERET, "head", W=BW, seg=28, rings=12)
    c.cyl("beretstalk", 0.045, 0.14, None, BERET, "head", W=BW @ Matrix.Translation(Vector((0, 0, 0.22))), seg=10, bevel=0.0)
    # the ears ARE rating cards: five gold stars on one, one star out of five on the other
    EAR = [(-0.46, 0.0), (0.46, 0.0), (0.14, 1.28), (0.0, 1.45), (-0.14, 1.28)]
    CARD_PTS = [(x * 0.76, 0.08 + z * 0.78) for x, z in EAR]
    rows = [(-0.16, 0.32, 0.115), (0.16, 0.32, 0.115), (-0.11, 0.63, 0.095), (0.11, 0.63, 0.095), (0.0, 0.9, 0.08)]
    for s, n in ((1, "L"), (-1, "R")):
        EW = Matrix.Translation(Vector((0.5 * s, -0.4, 4.55))) @ Euler((-8 * D2R, 14 * s * D2R, 0)).to_matrix().to_4x4()
        c.prism("ear" + n, EAR, 0.16, None, FOX, "head", W=EW, bevel=0.04)
        c.prism("card" + n, CARD_PTS, 0.04, None, CARD, "head", W=EW @ Matrix.Translation(Vector((0, -0.09, 0.0))), bevel=0.012)
        for k, (x, z, r) in enumerate(rows):
            good = (s == 1) or k == 0 or fun
            c.prism("star%s%d" % (n, k), star_pts(r), 0.03, None, STAR if good else DUD, "head",
                    W=EW @ Matrix.Translation(Vector((x, -0.125, z))), bevel=0.008)
    # arms: dark "socks", a notepad and a pencil
    for s, n in ((1, "L"), (-1, "R")):
        c.tube("uparm" + n, [(0.6 * s, -0.1, 3.15), (0.9 * s, -0.22, 2.75), (0.98 * s, -0.4, 2.38)], 0.15, FOX, "arm" + n)
        c.tube("glove" + n, [(0.98 * s, -0.38, 2.45), (0.92 * s, -0.62, 2.15), (0.78 * s, -0.82, 2.0)], 0.13, SOCK, "arm" + n)
        c.ball("hand" + n, 0.17, (0.75 * s, -0.88, 1.98), SOCK, "arm" + n, seg=14, rings=8)
        if rb:   # a round haunch out of the body, a tapered thigh, a slim stocking bent back at the hock, a toed paw
            c.ball("haunch" + n, (0.3, 0.4, 0.42), (0.4 * s, 0.05, 1.6), FOX, "leg" + n, seg=24, rings=14)
            c.tube("thigh" + n, [(0.42 * s, 0.02, 1.42), (0.44 * s, -0.01, 1.08), (0.44 * s, 0.02, 0.78)], 0.3, FOX, "leg" + n,
                   radii=[1.0, 0.82, 0.62])
            c.tube("shin" + n, [(0.44 * s, 0.04, 0.88), (0.45 * s, 0.09, 0.52), (0.45 * s, -0.04, 0.2)], 0.17, SOCK, "leg" + n,
                   radii=[1.0, 0.8, 0.78])
            c.ball("foot" + n, (0.22, 0.34, 0.14), (0.45 * s, -0.2, 0.14), SOCK, "leg" + n, seg=18, rings=10)
            for k in (-1, 0, 1):
                c.ball("toe%s%d" % (n, k + 1), (0.08, 0.1, 0.075), (0.45 * s + 0.11 * k, -0.47 + 0.04 * abs(k), 0.08), SOCK,
                       "leg" + n, seg=10, rings=6)
        else:
            c.cyl("thigh" + n, 0.27, 0.7, (0.42 * s, 0.0, 1.22), FOX, "leg" + n)
            c.cyl("shin" + n, 0.2, 0.78, (0.42 * s, -0.02, 0.5), SOCK, "leg" + n)
            c.ball("foot" + n, (0.24, 0.4, 0.15), (0.44 * s, -0.2, 0.15), SOCK, "leg" + n, seg=16, rings=10)
    if fun:
        # the notepad dropped at its feet: five stars, scribbled hard
        NW = Matrix.Translation(Vector((0.95, -1.35, 0.03))) @ Euler((90 * D2R, 0, 28 * D2R)).to_matrix().to_4x4()
        npar = "root"
    else:
        NW = Matrix.Translation(Vector((0.62, -1.08, 2.12))) @ Euler((-18 * D2R, 0, 12 * D2R)).to_matrix().to_4x4()
        npar = "armL"
    c.box("notepad", (0.46, 0.05, 0.6), None, PAPER, npar, W=NW, bevel=0.015)
    c.box("notebind", (0.48, 0.07, 0.07), None, BERET, npar, W=NW @ Matrix.Translation(Vector((0, 0.0, 0.3))), bevel=0.02)
    if fun:
        for k in range(5):
            c.prism("notestar%d" % k, star_pts(0.075), 0.02, None, STAR, npar,
                    W=NW @ Matrix.Translation(Vector(((k % 3 - 1) * 0.13 + (0.065 if k > 2 else 0.0), 0.035, 0.12 - (k // 3) * 0.2))), bevel=0.005)
    else:
        for k in range(4):
            c.box("noteline%d" % k, (0.32, 0.012, 0.025), None, LINE, npar, W=NW @ Matrix.Translation(Vector((0, -0.03, 0.15 - k * 0.1))), bevel=0.004)
    if fun:
        # a hanky in the left paw, dabbing its eye; a big tear rolls down the other cheek
        HANKY = mat("#FFFFFF", rough=0.85, sheen=0.6)
        LACE = mat("#BFD9FF", rough=0.7)
        c.ball("hanky", (0.3, 0.12, 0.27), (0.74, -1.05, 2.06), HANKY, "armL", rot=(12, 0, 25), seg=18, rings=10)
        c.ball("hanky2", (0.2, 0.1, 0.17), (0.92, -0.98, 1.88), HANKY, "armL", rot=(-20, 0, -15), seg=14, rings=8)
        c.torus("hankylace", 0.22, 0.025, (0.92, -1.0, 1.86), LACE, "armL", rot=(70, 0, -15), seg=24, rseg=6)
        DROP = mat("#9ED8FF", rough=0.05, coat=1.0)
        TS = [(-0.4, -1.27, 4.02), (-0.43, -1.3, 3.93), (-0.45, -1.31, 3.85)]
        TC_, TT = (-0.46, -1.31, 3.76), (-0.46, -1.31, 3.87)
        if rb:   # the tear runs down the sculpted cheek, the blush sits on it
            TS = [tuple(on_head(p, 0.04)) for p in TS]
            dt = on_head(TC_, 0.07) - Vector(TC_)
            TC_, TT = tuple(Vector(TC_) + dt), tuple(Vector(TT) + dt)
        c.tube("tearstreak", TS, 0.035, DROP, "head")
        c.ball("tear", (0.09, 0.07, 0.12), TC_, DROP, "head", seg=14, rings=10)
        c.cyl("teartip", 0.075, 0.12, TT, DROP, "head", r2=0.0, seg=14, bevel=0.0)
        for s in (1, -1):
            c.ball("blush%d" % (s + 1), (0.13, 0.05, 0.08), tuple(on_head((0.55 * s, -1.13, 3.98), 0.0)) if rb else (0.55 * s, -1.13, 3.98),
                   M_BLUSH(), "head", seg=12, rings=8)
    PW = Matrix.Translation(Vector((-0.7, -0.98, 2.12))) @ Euler((0, -40 * D2R, 0)).to_matrix().to_4x4()
    c.cyl("pencil", 0.045, 0.6, None, mat("#FFC83D", rough=0.5), "armR", W=PW, seg=6, bevel=0.0)
    c.cyl("pencilTip", 0.045, 0.12, None, mat("#E8C9A0", rough=0.7), "armR", W=PW @ Matrix.Translation(Vector((0, 0, 0.36))), r2=0.0, seg=6, bevel=0.0)
    c.cyl("eraser", 0.047, 0.08, None, mat("#FF8FAB", rough=0.6), "armR", W=PW @ Matrix.Translation(Vector((0, 0, -0.34))), seg=6, bevel=0.0)
    # big bushy tail with a white tip
    TLP = [(0, 0.55, 1.75), (0.35, 1.25, 1.35), (0.95, 1.75, 1.65), (1.3, 1.82, 2.4), (1.38, 1.55, 3.05)]
    if rb:   # a fatter brush and a flame-shaped white tip (clumps along its edge read as lumps, not fur)
        c.tube("tail", TLP, 0.5, FOX, "tail", radii=[0.6, 1.05, 1.28, 1.18, 0.84])
        dtip = (Vector(TLP[-1]) - Vector(TLP[-2])).normalized()
        tip0 = Vector(TLP[-1]) + dtip * 0.1
        c.ball("tailtip", (0.46, 0.44, 0.52), None, CREAM, "tail", seg=24, rings=14, W=Matrix.Translation(tip0) @ facing(dtip))
        c.cyl("tailpoint", 0.34, 0.6, None, CREAM, "tail", r2=0.0, seg=20, bevel=0.0,   # pokes 0.4 out of the tip ball
              W=Matrix.Translation(tip0 + dtip * 0.62) @ facing(dtip))
    else:
        c.tube("tail", TLP, 0.5, FOX, "tail", radii=[0.55, 0.95, 1.05, 0.85, 0.5])
        c.ball("tailtip", (0.34, 0.32, 0.4), (1.4, 1.5, 3.18), CREAM, "tail", rot=(-20, 10, 0), seg=20, rings=12)
    if fun:   # "MAH!" ...sniff: one paw still shrugs, the other dabs an eye with the hanky
        c.pose("armL", rx=-94, rz=-15)
        c.pose("armR", rx=-20, ry=62)
        c.pose("head", rx=-6, ry=8)
        c.pose("tail", rz=-12)
        if alive:   # the bigger head is set back a little so the hanky still reaches its eye
            c.scale_pivot("head", 1.22)
            c.move_pivot("head", dy=0.14, dz=-0.05)
            c.move_pivot("armL", dy=-0.1)
            bpy.context.view_layer.update()
            CAMv = Vector((0.3, -1.0, 0.25)).normalized()
            Rv, Uv = screen_axes(CAMv)
            N = posed(c, "armR", (-0.99, -0.98, 2.46))   # the pencil tip, in the shrugging paw
            GSTAR = mat("#FFD43A", rough=0.25, coat=0.6, emit=2.6, emit_hex="#FFC21A", name="volpe_star_glow")
            for k in range(5):   # the five stars it just wrote fly off the pencil in an arc, bigger as they go
                t = k / 4.0
                p = N - Rv * (0.2 + 0.75 * math.sin(t * math.pi / 2)) + Uv * (0.45 + 2.7 * t) - CAMv * 0.15
                c.prism("ratestar%d" % k, star_pts(0.17 + 0.07 * k), 0.08, None, GSTAR, "root",
                        W=Matrix.Translation(p) @ facing_front(CAMv) @ c.M((0, 0, 0), (0, 14 * (k - 2), 0)), bevel=0.02)
            glow = _glow_mat("aura_rating", "#FFD24A", 1.5, [(0.0, 0.75), (0.45, 0.32), (0.85, 0.05), (1.0, 0.0)])
            gob = _glow_disc(c, "aura_rating", glow, Matrix.Translation(N - CAMv * 0.2) @ facing(CAMv)
                             @ Matrix.Diagonal((0.6, 0.6, 1.0, 1.0)))
            gob.visible_diffuse = False
            SPK = mat("#FFF8E0", rough=0.3, emit=3.0, emit_hex="#FFE9A8", name="volpe_star_spark")
            for k, (dx, dz, sz) in enumerate(((-0.2, -0.15, 0.12), (0.25, 0.3, 0.1), (-1.25, 1.7, 0.13), (-0.35, 2.4, 0.12))):
                star4(c, "ratespark%d" % k, tuple(N + Rv * dx + Uv * dz - CAMv * 0.1), sz, SPK, "root", rot=(0, 20 * k, 0))
    elif hero:  # "MAH...": the shrug of a critic who gave you five stars AND one star
        c.pose("armL", rx=-20, ry=-62)
        c.pose("armR", rx=-20, ry=62)
        c.pose("head", rx=-4, ry=-9)
        c.pose("tail", rz=-12)
    return {"rarity": "EPIC", "name": "Mah Mah Volpe", "gag": "MAH!", "cam": (0.3, -1.0, 0.25), "exposure": 0.25}


# ---------------------------------------------------------------- Slurp Slurp Formichiere (Legendary)

def build_formichiere(c, hero=False):
    skeleton(c, hips=(0, 0.25, 1.85), spine=(0, 0.25, 2.4), neck=(0, -0.3, 4.6), head=(0, -0.55, 5.0),
             mouth=(0, -3.0, 4.15), arm=(1.0, -0.3, 4.05), leg=(0.62, 0.25, 1.75), tail=(0, 1.15, 2.0))
    FUR = mat("#C2AE98", rough=0.7, sheen=0.5)
    FURL = mat("#E3D4C2", rough=0.7, sheen=0.5)
    FURD = mat("#86705F", rough=0.7, sheen=0.4)
    BAND = mat("#1E1A22", rough=0.5, sheen=0.3)
    WBAND = mat("#F7F1E6", rough=0.55, sheen=0.3)
    GOLD = mat("#F5B82E", rough=0.25, metal=0.85, coat=0.3)
    VELVET = mat("#C8102E", rough=0.85, sheen=0.9)
    PINKEAR = mat("#E9A6A0", rough=0.6)
    SPARK = mat("#FFE58A", rough=0.2, emit=6.0, emit_hex="#FFC93C")
    rng = random.Random(53)
    fun = hero and FUNNIER   # funnier pass: it slurps the popcorn back up off its own carpet
    # "more alive" (p10): a 1.25x head with bigger bliss eyes, caught mid-SLURP (leaning back, snout dipped to the
    # carpet), a shorter carpet run so the camera comes closer, and ONE strong effect: a popcorn vortex into the snout
    alive = BEAUTY and hero and ALIVE and FUNNIER
    TC, TR = Vector((0, 0.25, 3.1)), (1.25, 1.05, 1.7)
    c.ball("torso", TR, tuple(TC), FUR, "spine", seg=32, rings=18)
    c.ball("belly", (0.85, 0.5, 1.15), (0, -0.42, 2.8), FURL, "spine", seg=28, rings=16)
    if BEAUTY:   # beauty pass: a giant anteater's real build, fused by the plush step into one body: the big shoulder
        # hump behind the neck, strong haunches, and a cheek that runs the head smoothly into the snout
        c.ball("hump", (1.1, 0.85, 0.78), (0, 0.72, 4.02), FUR, "spine", seg=28, rings=16)
        for s in (1, -1):
            c.ball("haunch%d" % (s + 1), (0.72, 0.78, 0.82), (0.72 * s, 0.5, 2.08), FUR, "spine", seg=24, rings=14)
        c.ball("cheek", (0.56, 0.72, 0.5), (0, -1.12, 4.86), FUR, "head", seg=24, rings=14)

    # a giant anteater's real black-and-white shoulder band, worn as a tuxedo collar
    def band_loop(z0, slope, push):
        pts = []
        for i in range(25):
            ph = 2 * math.pi * i / 24
            z = z0
            for _ in range(4):
                kk = math.sqrt(max(0.0, 1 - ((z - TC.z) / TR[2]) ** 2))
                y = TC.y - TR[1] * kk * math.cos(ph)
                z = z0 + slope * (y - TC.y)
            x = TR[0] * kk * math.sin(ph)
            d = Vector((x, y - TC.y, z - TC.z))
            nn = Vector((d.x / TR[0] ** 2, d.y / TR[1] ** 2, d.z / TR[2] ** 2)).normalized()
            pts.append(tuple(Vector((x, y, z)) + nn * push))
        return pts
    if FUNNIER:
        # prettier pass: a slimmer band reads as a collar, not a ruff, and real lapels make it a tuxedo
        c.tube("band", band_loop(4.05, 0.42, 0.05), 0.16, BAND, "spine")
        c.tube("bandW1", band_loop(4.24, 0.42, 0.04), 0.05, WBAND, "spine")
        c.tube("bandW2", band_loop(3.86, 0.42, 0.04), 0.05, WBAND, "spine")
        BC, BR = Vector((0, -0.42, 2.8)), (0.85, 0.5, 1.15)

        def chest(x, z, out=0.035):
            ys = []
            for C_, R_ in ((TC, TR), (BC, BR)):
                q = 1 - (x / R_[0]) ** 2 - ((z - C_.z) / R_[2]) ** 2
                if q > 0:
                    ys.append(C_.y - R_[1] * math.sqrt(q))
            return (x, min(ys) - out, z)
        strip(c, "shirt", [chest(0, 3.62, 0.03), chest(0, 3.3, 0.03), chest(0, 3.0, 0.03), chest(0, 2.72, 0.03)], 0.46, 0.03,
              WBAND, "spine", face=(0, -1, 0), seg=0.12, gap=0.0)
        for s in (1, -1):
            strip(c, "lapel%d" % (s + 1), [chest(0.56 * s, 3.56, 0.06), chest(0.42 * s, 3.28, 0.06), chest(0.27 * s, 3.0, 0.06),
                                           chest(0.12 * s, 2.74, 0.06)], 0.3, 0.035, BAND, "spine", face=(0, -1, 0), seg=0.12, gap=0.0)
        for k, z in enumerate((3.22, 2.96)):
            c.ball("button%d" % k, 0.055, chest(0, z, 0.07), BAND, "spine", seg=10, rings=6)
    else:
        c.tube("band", band_loop(4.05, 0.42, 0.06), 0.24, BAND, "spine")
        c.tube("bandW1", band_loop(4.33, 0.42, 0.05), 0.08, WBAND, "spine")
        c.tube("bandW2", band_loop(3.77, 0.42, 0.05), 0.08, WBAND, "spine")
    BT = Vector((0, -0.86, 3.74))
    for s in (1, -1):
        c.ball("bow%d" % (s + 1), (0.26, 0.1, 0.17), tuple(BT + Vector((0.22 * s, 0, 0))), VELVET, "spine", rot=(0, 14 * s, 0), seg=16, rings=10)
    c.ball("bowknot", 0.1, tuple(BT + Vector((0, -0.05, 0))), GOLD, "spine", seg=12, rings=8)
    sp, sn = on_ellipsoid(TC, TR, (0.5, -0.82, 0.35), push=0.07)
    c.prism("star", star_pts(0.26), 0.07, None, GOLD, "spine", W=Matrix.Translation(sp) @ facing_front(sn), bevel=0.02)
    # head and the long tube snout
    c.ball("head", (0.72, 0.8, 0.66), (0, -0.55, 5.0), FUR, "head", seg=32, rings=18)
    c.tube("snout", [(0, -0.95, 4.92), (0, -1.65, 4.7), (0, -2.35, 4.38), (0, -2.95, 4.1)], 0.42, FURD, "head", radii=[1.0, 0.72, 0.5, 0.34])
    c.ball("nosetip", (0.15, 0.12, 0.13), (0, -3.02, 4.08), BAND, "head", seg=14, rings=8)
    for s in (1, -1):
        Wr = Matrix.Translation(Vector((0.42 * s, -0.3, 5.45))) @ Euler((70 * D2R, 0, 25 * s * D2R)).to_matrix().to_4x4()
        c.cyl("ear%d" % (s + 1), 0.21, 0.08, None, FUR, "head", seg=20, bevel=0.03, W=Wr)
        c.cyl("earin%d" % (s + 1), 0.13, 0.03, None, PINKEAR, "head", seg=16, bevel=0.0, W=Wr @ Matrix.Translation(Vector((0, 0, 0.05))))
    for s, n in ((1, "L"), (-1, "R")):
        if fun:   # eyes shut in bliss, blushing
            c.eye("eye" + n, (0.44 * s, -1.02, 5.36), 0.31 if alive else 0.26, "head", yaw=28 * s, closed=True, arc_mat=BAND)
            c.ball("blush" + n, (0.18, 0.05, 0.11) if alive else (0.14, 0.05, 0.09), (0.5 * s, -1.12, 5.1), M_BLUSH(), "head",
                   rot=(0, 0, 47 * s), seg=12, rings=8)
        else:
            c.eye("eye" + n, (0.44 * s, -1.02, 5.38), 0.21, "head", yaw=28 * s, pupil=0.55, iris="#2FA59A",
                  lid=0.55 if hero else 0.4, lid_mat=FUR, lash="#1E1A22", look=(0.1 * s, 0.05))
    # celebrity shades pushed up on the forehead
    LENS = mat("#1C1830", rough=0.08, coat=1.0)
    sy, sz, sr = (0.1, 0.07, -15) if fun else (0.0, 0.0, 0)   # funnier pass: shoved higher so the blissful eyes show
    for s in (1, -1):
        c.ball("shade%d" % (s + 1), (0.24, 0.06, 0.16), (0.28 * s, -0.9 + sy, 5.56 + sz), LENS, "head", rot=(-35 + sr, 0, 10 * s), seg=20, rings=10)
        c.torus("shaderim%d" % (s + 1), 0.215, 0.028, (0.28 * s, -0.9 + sy, 5.56 + sz), GOLD, "head", rot=(55 + sr, 0, 10 * s), seg=24, rseg=6)
        c.tube("shadearm%d" % (s + 1), [(0.5 * s, -0.86 + sy, 5.57 + sz), (0.62 * s, -0.6 + sy * 0.5, 5.52 + sz * 0.5), (0.6 * s, -0.32, 5.45)],
               0.022, GOLD, "head")
    c.tube("shadebridge", [(-0.08, -0.95 + sy, 5.6 + sz), (0.0, -0.97 + sy, 5.63 + sz), (0.08, -0.95 + sy, 5.6 + sz)], 0.026, GOLD, "head")
    if fun:   # GULP: the popcorn makes lumps on its way up the snout
        c.ball("gulp1", (0.34, 0.4, 0.34), (0, -2.08, 4.55), FURD, "head", rot=(24.5, 0, 0), seg=20, rings=12)
        c.ball("gulp2", (0.27, 0.32, 0.27), (0, -1.45, 4.8), FURD, "head", rot=(17, 0, 0), seg=20, rings=12)
    # strong arms with gold claws, short thick legs
    for s, n in ((1, "L"), (-1, "R")):
        c.tube("arm" + n, [(0.85 * s, -0.2, 4.0), (1.3 * s, -0.45, 3.4), (1.38 * s, -0.75, 2.75)], 0.3, FURD, "arm" + n, radii=[1.0, 0.88, 0.78])
        c.ball("paw" + n, (0.3, 0.33, 0.26), (1.38 * s, -0.88, 2.55), FURD, "arm" + n, seg=16, rings=10)
        for k, dx in enumerate((-0.13, 0.0, 0.13)):
            c.tube("claw%s%d" % (n, k), [(1.38 * s + dx, -1.08, 2.5), (1.38 * s + dx * 1.15, -1.3, 2.32), (1.38 * s + dx * 1.2, -1.24, 2.08)],
                   0.085, GOLD, "arm" + n, radii=[1.0, 0.65, 0.12])
        if FUNNIER:   # prettier pass: a real thigh, a tapered shin, gold toe claws
            c.ball("thigh" + n, (0.5, 0.56, 0.62), (0.62 * s, 0.3, 1.5), FURD, "leg" + n, seg=20, rings=12)
            c.cyl("leg" + n, 0.29, 1.05, (0.64 * s, 0.22, 0.7), FURD, "leg" + n, r2=0.42)
            c.ball("foot" + n, (0.38, 0.55, 0.22), (0.66 * s, 0.02, 0.22), FURD, "leg" + n, seg=20, rings=12)
            for k, dx in enumerate((-0.17, 0.0, 0.17)):
                d = Vector((dx * 0.6, -1.0, -0.35)).normalized()
                base = Vector((0.66 * s + dx, -0.47, 0.2))
                c.cyl("toe%s%d" % (n, k), 0.065, 0.2, None, GOLD, "leg" + n, r2=0.0, seg=10, bevel=0.0,
                      W=Matrix.Translation(base + d * 0.09) @ facing(d))
        else:
            c.cyl("leg" + n, 0.38, 1.25, (0.62 * s, 0.3, 0.85), FURD, "leg" + n)
            c.ball("foot" + n, (0.38, 0.55, 0.22), (0.66 * s, 0.02, 0.22), FURD, "leg" + n, seg=20, rings=12)
    TAILM = [mat("#7D6857", rough=0.8, sheen=0.7), mat("#957F6B", rough=0.8, sheen=0.7),
             mat("#6A5748", rough=0.8, sheen=0.7), mat("#AA9580", rough=0.8, sheen=0.7)]
    if FUNNIER:
        # prettier pass: a giant anteater's tail is a long flag of coarse hair hanging down, not a pom-pom
        tp = [(0, 1.15, 2.0), (0, 1.85, 2.45), (0, 2.45, 3.25), (0, 2.75, 4.2), (0, 2.8, 5.05)]
        c.tube("tailcore", tp, 0.34, FURD, "tail", radii=[1.0, 0.95, 0.85, 0.7, 0.45])
        P = [Vector(p) for p in tp]
        k = 0
        for i in range(len(P) - 1):
            for j in range(5):
                t = (i + j / 5.0) / (len(P) - 1)
                p = P[i].lerp(P[i + 1], j / 5.0)
                for side in (-1, 0, 1):
                    L = rng.uniform(0.85, 1.25) * (0.75 + 0.6 * t)
                    end = p + Vector((0.2 * side + rng.uniform(-0.06, 0.06), 0.42 + rng.uniform(0.0, 0.3), -L))
                    mid = p.lerp(end, 0.45) + Vector((0.04 * side, 0.22, 0.12))
                    c.tube("hair%d" % k, [tuple(p + Vector((0.1 * side, 0.12, 0.1))), tuple(mid), tuple(end)], 0.15, rng.choice(TAILM),
                           "tail", radii=[1.0, 0.75, 0.18])
                    k += 1
        tip = P[-1]
        for side in (-1, 0, 1):   # the end of the flag: hair sweeping back over the top and drooping
            for kk in range(2):
                end = tip + Vector((0.2 * side, 0.75 + 0.2 * kk, -0.3 - 0.45 * kk))
                mid = tip + Vector((0.1 * side, 0.38 + 0.1 * kk, 0.22))
                c.tube("tophair%d" % k, [tuple(tip + Vector((0.06 * side, -0.05, 0.08))), tuple(mid), tuple(end)], 0.16, rng.choice(TAILM),
                       "tail", radii=[1.0, 0.8, 0.2])
                k += 1
    else:
        # huge bushy tail
        c.feathers("tail", [(0, 1.15, 2.0), (0, 1.95, 2.35), (0, 2.45, 3.3), (0, 2.42, 4.5), (0, 2.1, 5.5)], "tail", TAILM, rng,
                   step=0.17, per=10, core_r=0.5, core_mat=FURD, length=(0.42, 0.7), thick=0.24, flat=0.8)

    # the tongue IS a red carpet with gold edges
    def trim(parent):
        def deco(c_, i, W, L, w):
            for s in (1, -1):
                c_.box("trim%d_%d" % (i, s + 1), (max(0.02, L), 0.05, 0.035), None, GOLD, parent,
                       W=W @ Matrix.Translation(Vector((0, s * (w / 2 - 0.035), 0.022))), bevel=0.01, segs=1)
        return deco

    CW = 0.42
    if alive:   # mid-SLURP: a bigger head, snout dipped to the carpet, the body leaning back into the pull
        c.scale_pivot("head", 1.25)
        c.move_pivot("head", dy=0.32, dz=0.04)
        c.pose("head", rx=7)
        c.pose("spine", rx=-5)
        bpy.context.view_layer.update()
    if not hero:   # just the tip pokes out, rolled up like a party blower
        strip(c, "carpet", [(0, -3.02, 4.06), (0, -3.18, 3.86), (0, -3.24, 3.55), (0, -3.2, 3.3)], CW, 0.04, VELVET, "mouth",
              face=(0, -1, 1), seg=0.2, gap=0.0, deco=trim("mouth"))
        c.cyl("carpetroll", 0.11, CW + 0.02, (0, -3.12, 3.18), VELVET, "mouth", rot=(0, 90, 0), seg=20, bevel=0.02)
        for s in (1, -1):
            c.torus("rollrim%d" % (s + 1), 0.1, 0.022, ((CW / 2 + 0.01) * s, -3.12, 3.18), GOLD, "mouth", rot=(0, 90, 0), seg=16, rseg=6)
    else:          # "SLURP!": it rolls out all the way to your feet
        path = [(0, -3.02, 4.06), (0, -3.3, 3.55), (0, -3.5, 2.6), (0, -3.62, 1.4), (0, -3.85, 0.42), (0, -4.3, 0.035),
                (0, -5.0, 0.035), (0, -5.55, 0.035)]
        roll_y, posts = -5.9, (-4.35, -5.55)
        if alive:   # the carpet starts at the posed snout tip and runs out a shorter way, so the camera comes closer
            tip = posed(c, "head", (0, -3.02, 4.06))
            path = [tuple(tip), tuple(tip + Vector((0, -0.22, -0.5))), (0, tip.y - 0.42, 2.5), (0, tip.y - 0.55, 1.35),
                    (0, tip.y - 0.75, 0.42), (0, tip.y - 1.15, 0.035), (0, tip.y - 1.75, 0.035)]
            roll_y, posts = tip.y - 2.1, (tip.y - 1.05, tip.y - 1.95)
        strip(c, "carpet", path, 1.0, 0.05, VELVET, "root", face=(0, -1, 1), seg=0.3, gap=0.0, widths=(CW, 1.15), deco=trim("root"))
        c.cyl("carpetroll", 0.34, 1.2, (0, roll_y, 0.34), VELVET, "root", rot=(0, 90, 0), seg=32, bevel=0.03)
        for s in (1, -1):
            c.torus("rollrim%d" % (s + 1), 0.3, 0.04, (0.6 * s, roll_y, 0.34), GOLD, "root", rot=(0, 90, 0), seg=24, rseg=8)
        for k, y in enumerate(posts):
            c.cyl("postbase%d" % k, 0.24, 0.06, (-0.98, y, 0.03), GOLD, "root", seg=24, bevel=0.02)
            c.cyl("post%d" % k, 0.055, 1.05, (-0.98, y, 0.55), GOLD, "root", seg=12, bevel=0.0)
            c.ball("posttop%d" % k, 0.11, (-0.98, y, 1.1), GOLD, "root", seg=14, rings=8)
        c.tube("rope", [(-0.98, posts[0], 1.02), (-0.98, (posts[0] + posts[1]) / 2, 0.74), (-0.98, posts[1], 1.02)], 0.05, VELVET,
               "root")
        sparks = [(0.95, -5.2, 1.3), (-0.3, -6.2, 1.2), (1.15, -4.2, 2.1), (0.75, -3.7, 3.4), (1.0, -1.9, 5.9), (0.6, -5.8, 2.3)]
        if alive:
            sparks = [(1.05, roll_y + 0.5, 1.4), (-0.35, roll_y - 0.2, 1.1), (1.35, -3.4, 3.4), (-1.3, -2.6, 5.6),
                      (1.1, -1.6, 6.3), (-1.2, roll_y + 0.9, 2.4)]
        for i, p in enumerate(sparks):
            c.sparkle("spark%d" % i, p, rng.uniform(0.2, 0.32), SPARK, "root", rot=(0, rng.uniform(0, 40), 50))
        if alive:   # ONE strong effect: the slurp tears the popcorn off the carpet into a spinning vortex that funnels
            # into the snout tip, with glowing wind streaks and a warm glow where it all goes in
            CAMD = Vector((0.85, -0.75, 0.3)).normalized()
            SWIRL = mat("#FFF3D6", rough=0.3, emit=1.6, emit_hex="#FFD98A", name="slurp_swirl")
            base = Vector((0.0, tip.y - 0.62, 0.75))
            axis = tip - base
            u = axis.normalized()
            e1 = u.cross(CAMD).normalized()   # the spin opens across the picture
            e2 = u.cross(e1).normalized()
            N = 24
            for i in range(N):
                t = i / (N - 1.0)
                ang = 2 * math.pi * 2.3 * t
                rad = 1.05 * (1.0 - t) ** 1.25 + 0.1
                p = base + axis * (0.04 + 0.92 * t) + (e1 * math.cos(ang) + e2 * math.sin(ang) * 0.75) * rad
                c.popcorn("popvortex%d" % i, tuple(p), 0.3 - 0.14 * t, "root", rng)   # "pop": plush_merge leaves it alone
            for k in range(7):   # short tapered arcs stacked up the funnel read as a spin (three full spirals read as a spring)
                t0 = 0.04 + 0.12 * k
                pts, rads = [], []
                for j in range(13):
                    t = t0 + 0.15 * j / 12.0
                    ang = 2 * math.pi * 2.3 * t + k * 1.9
                    rad = 1.4 * (1.0 - t) ** 1.25 + 0.16
                    pts.append(tuple(base + axis * (0.02 + 0.94 * t) + (e1 * math.cos(ang) + e2 * math.sin(ang) * 0.75) * rad))
                    rads.append(0.12 + 0.88 * math.sin(math.pi * j / 12.0))
                c.tube("swirl%d" % k, pts, 0.06 - 0.025 * t0, SWIRL, "root", radii=rads)
            glow = _glow_mat("aura_slurp", "#FFD98A", 2.4, [(0.0, 0.85), (0.45, 0.4), (0.8, 0.06), (1.0, 0.0)])
            gob = _glow_disc(c, "aura_slurp", glow, Matrix.Translation(tip - CAMD * 0.25) @ facing(CAMD) @
                             Matrix.Diagonal((1.1, 1.1, 1.0, 1.0)))
            gob.visible_diffuse = False
        elif fun:   # ...then it slurps the carpet back in, and the popcorn on it marches into its snout like ants
            pts = [(0.1, -5.38, 0.2), (-0.18, -5.05, 0.2), (0.16, -4.72, 0.2), (-0.12, -4.42, 0.22), (0.05, -4.08, 0.36),
                   (-0.08, -3.86, 0.75), (0.09, -3.78, 1.15), (-0.06, -3.71, 1.6), (0.08, -3.64, 2.05), (-0.05, -3.58, 2.5),
                   (0.06, -3.47, 2.95), (-0.04, -3.38, 3.4)]
            for i, p in enumerate(pts):
                c.popcorn("ant%d" % i, p, 0.24, "root", rng)
            for i, p in enumerate([(0.42, -3.3, 4.45), (-0.36, -3.38, 4.3), (0.12, -3.55, 4.72), (0.5, -3.0, 4.75)]):
                c.popcorn("crumb%d" % i, p, 0.15, "root", rng)
        c.pose("armL", rx=-30, ry=-48)   # "after you": an open-arm welcome
        c.pose("armR", rx=-30, ry=48)
        c.pose("tail", rx=-8)
    # 1.15: the hair-flag tail made it 6.496 studs tall at 1.12, a hair under the Legendary minimum of 6.5
    c.scale_pivot("root", 1.15 if FUNNIER else 1.12)
    return {"rarity": "LEGENDARY", "name": "Slurp Slurp Formichiere", "gag": "SLURP!", "cam": (0.85, -0.75, 0.3), "exposure": 0.45}


# ---------------------------------------------------------------- wave 3 helpers

def chevron_eye(c, name, center, size, s, material, parent="head", yaw=0.0, thick=None):
    """A squeezed-shut eye drawn as '>' or '<' (s = +1 for the creature's left eye; the point faces the nose)."""
    F = c.M(center, (0, 0, yaw))
    pts = [(s * 0.55 * size, -0.02, 0.5 * size), (-s * 0.45 * size, -0.06, 0.0), (s * 0.55 * size, -0.02, -0.5 * size)]
    c.tube(name, [tuple(F @ Vector(p)) for p in pts], thick or size * 0.14, material, parent, order=2)


def plus_marker(c, name, p, n, size, material, parent):
    """A white '+' tracking marker stuck flat on a surface (point p, outward normal n)."""
    W = Matrix.Translation(Vector(p)) @ facing(n)
    c.box(name + "a", (size, size * 0.26, 0.03), None, material, parent, W=W, bevel=0.01, segs=1)
    c.box(name + "b", (size * 0.26, size, 0.03), None, material, parent, W=W, bevel=0.01, segs=1)


def space_mat(name="zap_space"):
    """What shows through where the green screen got keyed out: deep space, a violet nebula, tiny glowing stars."""
    if name in _MATS and _MATS[name].name in bpy.data.materials:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.3
    tc = nodes.new("ShaderNodeTexCoord")
    nz = nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 1.5
    nz.inputs["Detail"].default_value = 3.0
    links.new(tc.outputs["Object"], nz.inputs["Vector"])
    rp = nodes.new("ShaderNodeValToRGB")
    cr = rp.color_ramp
    cr.elements[0].position = 0.42
    cr.elements[0].color = hexcol("#11154A")
    cr.elements[1].position = 0.74
    cr.elements[1].color = hexcol("#8E44CC")
    el = cr.elements.new(0.58)
    el.color = hexcol("#27309A")
    links.new(nz.outputs["Fac"], rp.inputs["Fac"])
    links.new(rp.outputs["Color"], bsdf.inputs["Base Color"])
    vo = nodes.new("ShaderNodeTexVoronoi")
    vo.inputs["Scale"].default_value = 5.0
    links.new(tc.outputs["Object"], vo.inputs["Vector"])
    st = nodes.new("ShaderNodeMath")
    st.operation = "LESS_THAN"
    links.new(vo.outputs["Distance"], st.inputs[0])
    st.inputs[1].default_value = 0.11
    mul = nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    links.new(st.outputs[0], mul.inputs[0])
    mul.inputs[1].default_value = 14.0
    bsdf.inputs["Emission Color"].default_value = hexcol("#FFF3C4")
    links.new(mul.outputs[0], bsdf.inputs["Emission Strength"])
    m.diffuse_color = hexcol("#11154A")
    _MATS[name] = m
    return m


def keyed_mat(name="zap_keyed", rim_hex="#45FF78", strength=3.0):
    """Keyed out for real: a hole in the picture (holdout, the card shows through) with a thin glow of green
    spill round the edges, the fringe a rushed chroma key leaves behind."""
    if name in _MATS and _MATS[name].name in bpy.data.materials:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nodes, links = m.node_tree.nodes, m.node_tree.links
    for n_ in list(nodes):
        nodes.remove(n_)
    out = nodes.new("ShaderNodeOutputMaterial")
    hold = nodes.new("ShaderNodeHoldout")
    em = nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = hexcol(rim_hex)
    em.inputs["Strength"].default_value = strength
    lw = nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.5
    rp = nodes.new("ShaderNodeValToRGB")
    cr = rp.color_ramp
    cr.elements[0].position = 0.5
    cr.elements[0].color = (0, 0, 0, 1)
    cr.elements[1].position = 0.88
    cr.elements[1].color = (1, 1, 1, 1)
    links.new(lw.outputs["Facing"], rp.inputs["Fac"])
    mix = nodes.new("ShaderNodeMixShader")
    links.new(rp.outputs["Color"], mix.inputs["Fac"])
    links.new(hold.outputs["Holdout"], mix.inputs[1])
    links.new(em.outputs["Emission"], mix.inputs[2])
    links.new(mix.outputs["Shader"], out.inputs["Surface"])
    m.diffuse_color = hexcol(rim_hex)
    _MATS[name] = m
    return m


def catmull(P, n_per=6):
    """Points along a Catmull-Rom curve through P (n_per samples per span), so a tube follows the path exactly."""
    P = [Vector(p) for p in P]
    ext = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        for j in range(n_per):
            t = j / n_per
            out.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    out.append(P[-1])
    return out


def rim_mat(name, base_hex, rim_hex, rough=0.75, sheen=0.7, lo=0.45, hi=0.95):
    """A coat that turns lighter at the silhouette (grizzled, grey-tipped fur): it keeps a black tail apart
    from a black body without changing what the animal looks like head-on."""
    if name in _MATS and _MATS[name].name in bpy.data.materials:
        return _MATS[name]
    m = mat(base_hex, rough=rough, sheen=sheen, name=name)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    lw = nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.4
    rp = nodes.new("ShaderNodeValToRGB")
    cr = rp.color_ramp
    cr.elements[0].position = lo
    cr.elements[0].color = hexcol(base_hex)
    cr.elements[1].position = hi
    cr.elements[1].color = hexcol(rim_hex)
    links.new(lw.outputs["Facing"], rp.inputs["Fac"])
    links.new(rp.outputs["Color"], nodes.get("Principled BSDF").inputs["Base Color"])
    return m


def fuzzy_sock(c, name, a, b, r, mats, parent, rng, rows=7, per=9, tuft=(0.1, 0.13), sink=0.0):
    """A furry microphone windscreen (a 'dead cat'): a soft capsule from a to b covered in round tufts.
    Round tufts read as fluffy; the spiky feathers() version read as a hairy caterpillar."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    half = (b - a).length / 2 + r * 0.8
    W0 = Matrix.Translation((a + b) / 2) @ facing(d)
    c.ball(name + "core", (r, r, half), None, mats[0], parent, W=W0, seg=20, rings=12)
    k = 0
    for i in range(rows):
        zz = ((i + 0.5) / rows - 0.5) * 2 * half * 0.92
        rr_ = r * math.sqrt(max(0.06, 1 - (zz / half) ** 2))
        for j in range(per):
            th = 2 * math.pi * (j + 0.5 * (i % 2)) / per + rng.uniform(-0.15, 0.15)
            lp = Vector((rr_ * math.cos(th), rr_ * math.sin(th), zz))
            n = (W0.to_3x3() @ Vector((lp.x / r ** 2, lp.y / r ** 2, lp.z / half ** 2))).normalized()
            s_ = rng.uniform(*tuft)
            c.ball("%s_t%d" % (name, k), (s_, s_, s_ * 0.7), None, rng.choice(mats), parent, seg=12, rings=8,
                   W=Matrix.Translation(W0 @ lp + n * s_ * sink) @ facing(n))
            k += 1
    for e, sgn in ((a - d * r * 0.55, -1), (b + d * r * 0.55, 1)):   # a tuft on each round end
        s_ = tuft[1]
        c.ball("%s_end%d" % (name, k), (s_, s_, s_ * 0.75), None, rng.choice(mats), parent, seg=10, rings=6,
               W=Matrix.Translation(e) @ facing(d * sgn))
        k += 1


def scan_mat(name="zap_scan", hex_="#7CFFB0", strength=2.5, peak=0.55):
    """A see-through sheet of light that fades out towards its rim (the key wiping down)."""
    if name in _MATS and _MATS[name].name in bpy.data.materials:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nodes, links = m.node_tree.nodes, m.node_tree.links
    for n_ in list(nodes):
        nodes.remove(n_)
    out = nodes.new("ShaderNodeOutputMaterial")
    tc = nodes.new("ShaderNodeTexCoord")
    gr = nodes.new("ShaderNodeTexGradient")
    gr.gradient_type = "SPHERICAL"
    links.new(tc.outputs["Object"], gr.inputs["Vector"])
    mul = nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.use_clamp = True
    links.new(gr.outputs["Fac"], mul.inputs[0])
    mul.inputs[1].default_value = peak
    tr = nodes.new("ShaderNodeBsdfTransparent")
    em = nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = hexcol(hex_)
    em.inputs["Strength"].default_value = strength
    mix = nodes.new("ShaderNodeMixShader")
    links.new(mul.outputs[0], mix.inputs["Fac"])
    links.new(tr.outputs[0], mix.inputs[1])
    links.new(em.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], out.inputs["Surface"])
    m.diffuse_color = hexcol(hex_)
    _MATS[name] = m
    return m


# ---------------------------------------------------------------- Puf Puf Binturong (Rare)

def build_binturong(c, hero=False):
    """Binturong (bearcat). Real binturongs smell of buttered popcorn (the same 2-AP molecule; Greene et al., 2016),
    so its curly tail is a 4D-cinema scent machine and the scent it puffs at the row is... popcorn."""
    skeleton(c, hips=(0, 0.05, 1.15), spine=(0, 0.05, 1.6), neck=(0, -0.2, 2.5), head=(0, -0.3, 2.9),
             mouth=(0, -1.2, 2.6), arm=(0.72, -0.3, 2.22), leg=(0.45, 0.05, 0.95), tail=(0, 0.82, 1.35))
    FUR = mat("#2B2731", rough=0.75, sheen=0.7)      # shaggy black coat
    FURL = mat("#433D4C", rough=0.75, sheen=0.7)
    SHAG = mat("#7A7383", rough=0.8, sheen=0.8)      # the grey tips of its shag
    FACE = mat("#B7AFC0", rough=0.7, sheen=0.6)      # pale grey face
    WHITE = mat("#FFF6EA", rough=0.7, sheen=0.6)
    NOSE = mat("#231E26", rough=0.25, coat=0.8)
    WHISK = mat("#FFFFFF", rough=0.35)
    BRASS = mat("#D9A441", rough=0.28, metal=0.9, coat=0.3)
    RED = mat("#E3263B", rough=0.4, coat=0.5)
    rng = random.Random(61)

    def flick(name, base, d, r, material, parent):
        """A soft clump of shaggy fur from base along d (soft lumps, not spikes: spikes read as a hedgehog)."""
        b, dv = Vector(base), Vector(d)
        c.ball(name, (r, r * 0.85, dv.length * 0.55), None, material, parent, seg=14, rings=10,
               W=Matrix.Translation(b + dv * 0.5) @ facing(dv))
    # hand rebuild (p12): a shaggy sculpted body and head instead of smooth balls with a face ball and a muzzle ball
    # stuck on: the outline breaks into soft clumps of shag all round, the head runs into a short snout, and the pale
    # grey face and white muzzle are painted onto the one head with soft edges, like a real bearcat's grizzled mask;
    # pale claws on the big feet.
    rb = BEAUTY and REBUILD

    def on_head(p, lift=0.0):   # seats a face detail on the head (the sculpted head moves its surface)
        return Vector(p)
    # a round, shaggy little body
    if rb:
        BELLY_D = Vector((0, -1.0, -0.1)).normalized()
        shag = []
        for i in range(30):   # soft clumps of shag over the whole coat (fibonacci directions), not on the belly
            zz_ = 1 - (i + 0.5) / 30 * 1.75
            rr_ = math.sqrt(max(0.0, 1 - zz_ * zz_))
            dd = Vector((math.cos(i * 2.39996) * rr_, math.sin(i * 2.39996) * rr_, zz_))
            if dd.dot(BELLY_D) > 0.72:
                continue
            shag.append((tuple(dd), 0.085 + 0.03 * ((i * 7) % 3) / 2, 15.0, 1.35))

        def bint_belly(p):   # a lighter belly, and grizzled grey tips on every clump of shag
            d = p.normalized()
            belly = smoothstep(40.0, 30.0, math.degrees(math.acos(max(-1.0, min(1.0, d.dot(BELLY_D))))))
            tip = smoothstep(0.045, 0.11, p.length - sculpt_r(d, (0.92, 0.84, 1.02), []))
            return (belly, tip * (1.0 - belly))
        sculpt_mesh(c, "torso", (0, 0.05, 1.65), (0.92, 0.84, 1.02), [(tuple(BELLY_D), 0.08, 40.0, 2.0)] + shag,
                    mask_mat("bint_body", "#2B2731", "#4A4354", rough=0.75, sheen=0.7, more=("#6A6375",)), "spine", mask_fn=bint_belly,
                    nu=192, nv=128)
    else:
        c.ball("torso", (0.95, 0.85, 1.05), (0, 0.05, 1.65), FUR, "spine", seg=32, rings=18)
        c.ball("belly", (0.62, 0.45, 0.72), (0, -0.42, 1.5), FURL, "spine", seg=24, rings=14)
    for s in (1, -1):
        flick("shoulder%d" % (s + 1), (0.68 * s, -0.05, 2.28), (0.3 * s, 0.05, 0.14), 0.13, FURL, "spine")
    # head: a pale grey face, a big dark nose, white-rimmed ears with long tufts, a messy fringe
    if rb:
        HCb = Vector((0, -0.3, 2.95))
        FACE_D = Vector((0, -0.96, 0.1)).normalized()
        SNOUT_D = Vector((0, -0.975, -0.222)).normalized()

        def bint_face(p):   # a crisp grey face, a white muzzle, grizzled tips on the ruffs (away from the face)
            d = p.normalized()
            a = math.degrees(math.acos(max(-1.0, min(1.0, d.dot(FACE_D)))))
            b = math.degrees(math.acos(max(-1.0, min(1.0, d.dot(SNOUT_D)))))
            tip = smoothstep(0.03, 0.1, p.length - sculpt_r(d, (0.82, 0.75, 0.72), [])) * smoothstep(45.0, 65.0, a)
            return (smoothstep(47.0, 41.0, a), smoothstep(31.0, 24.0, b), tip)
        hl = [(tuple(SNOUT_D), 0.2, (24.0, 16.0, 20.0), 2.0), (tuple(FACE_D), 0.1, 40.0, 2.0)]
        for s in (1, -1):   # shaggy cheek ruffs and a scruffy crown, in the silhouette
            hl += [((0.88 * s, -0.4, -0.25), 0.14, 15.0, 1.35), ((0.9 * s, -0.1, -0.45), 0.12, 14.0, 1.35),
                   ((0.8 * s, 0.2, -0.55), 0.1, 14.0, 1.35), ((0.7 * s, 0.55, 0.3), 0.09, 15.0, 1.35)]
        hl += [((0.0, 0.45, 0.9), 0.08, 16.0, 1.35), ((0.0, 0.85, -0.3), 0.08, 18.0, 1.35)]
        _, on_head = sculpt_mesh(c, "head", tuple(HCb), (0.82, 0.75, 0.72), hl,
                                 mask_mat("bint_face", "#2B2731", "#B7AFC0", rough=0.72, sheen=0.65, more=("#FFF6EA", "#8A8295")), "head",
                                 mask_fn=bint_face, nu=192, nv=128)
        c.ball("nose", (0.17, 0.12, 0.12), tuple(on_head((0, -1.3, 2.86), 0.03)), NOSE, "head", seg=16, rings=10)
    else:
        c.ball("head", (0.82, 0.75, 0.72), (0, -0.3, 2.95), FUR, "head", seg=32, rings=18)
        c.ball("face", (0.6, 0.32, 0.46), (0, -0.78, 2.92), FACE, "head", seg=28, rings=16)
        c.ball("muzzle", (0.4, 0.36, 0.27), (0, -0.95, 2.7), WHITE, "head", seg=24, rings=14)
        c.ball("nose", (0.17, 0.12, 0.12), (0, -1.3, 2.84), NOSE, "head", seg=16, rings=10)
    for s in (1, -1):
        Wr = Matrix.Translation(Vector((0.52 * s, -0.12, 3.5))) @ Euler((75 * D2R, 0, 22 * s * D2R)).to_matrix().to_4x4()
        c.cyl("ear%d" % (s + 1), 0.2, 0.09, None, FUR, "head", seg=20, bevel=0.03, W=Wr)
        c.torus("earrim%d" % (s + 1), 0.19, 0.035, None, WHITE, "head", W=Wr @ Matrix.Translation(Vector((0, 0, 0.03))), seg=24, rseg=6)
        for k, xo in enumerate((-0.07, 0.0, 0.07)):
            b = Wr @ Vector((xo, 0.14, 0.0))
            m = Wr @ Vector((xo * 1.8, 0.33, -0.02))
            t = Wr @ Vector((xo * 2.6 + 0.05 * s, 0.52 - abs(xo), -0.06))
            c.tube("eartuft%d_%d" % (s + 1, k), [tuple(b), tuple(m), tuple(t)], 0.045, SHAG, "head", radii=[1.0, 0.7, 0.15])
        flick("cheek%d_a" % (s + 1), (0.64 * s, -0.6, 2.74), (0.32 * s, -0.05, -0.08), 0.12, SHAG, "head")
        flick("cheek%d_b" % (s + 1), (0.6 * s, -0.52, 2.5), (0.26 * s, 0.0, -0.18), 0.11, SHAG, "head")
        c.ball("blush%d" % (s + 1), (0.13, 0.05, 0.08), tuple(on_head((0.44 * s, -1.0, 2.8), 0.0)) if rb else (0.44 * s, -1.0, 2.8),
               M_BLUSH(), "head", rot=(0, 0, 29 * s), seg=12, rings=8)
    for k, (x, y, dx, dy) in enumerate(((0.0, -0.5, 0.0, -0.16), (0.24, -0.42, 0.12, -0.1), (-0.24, -0.42, -0.12, -0.1),
                                         (0.12, -0.18, 0.05, 0.1), (-0.12, -0.16, -0.05, 0.12))):
        flick("fringe%d" % k, (x, y, 3.56), (dx, dy, 0.26), 0.12, SHAG, "head")
    for s, n in ((1, "L"), (-1, "R")):
        ep = tuple(on_head((0.36 * s, -0.95, 3.1), -0.05)) if rb else (0.36 * s, -0.95, 3.1)
        if hero:   # eyes shut in bliss: it smells... fresh popcorn?!
            c.eye("eye" + n, ep, 0.26, "head", yaw=18 * s, closed=True, arc_mat=M_PUPIL())
        else:
            c.eye("eye" + n, ep, 0.26, "head", yaw=18 * s, pupil=0.62, iris="#D9822B", look=(0.0, -0.05))
        # long white whiskers from the muzzle, and two long eyebrow whiskers like an old professor
        for k, dz in enumerate((0.14, 0.02, -0.1)):
            b = Vector((0.24 * s, -1.2, 2.72 + dz * 0.3))
            if rb:
                b = on_head(b, -0.01)
            m = b + Vector((0.45 * s, -0.08, dz * 0.6 + 0.04))
            e = b + Vector((0.95 * s, -0.05, dz * 1.4 - 0.05))
            c.tube("whisk%s%d" % (n, k), [tuple(b), tuple(m), tuple(e)], 0.013, WHISK, "head", radii=[1.0, 0.8, 0.35])
        for k, (dx, dz) in enumerate(((0.44, 0.24), (0.52, 0.1))):
            b = on_head((0.34 * s, -0.76, 3.42), -0.01) if rb else Vector((0.34 * s, -0.76, 3.42))
            e = b + Vector((dx * s, -0.22, dz))
            c.tube("browwhisk%s%d" % (n, k), [tuple(b), tuple(b.lerp(e, 0.5) + Vector((0, -0.04, 0.06))), tuple(e)], 0.012, WHISK,
                   "head", radii=[1.0, 0.8, 0.35])
    if hero and rb:   # "mmm": the happy open mouth under the snout, seated on it
        _, MW_ = surface_frame(on_head, Vector((0, -1.24, 2.54)), -0.03)
        c.ball("mouthO", (0.15, 0.06, 0.1), None, M_MOUTH(), "mouth", W=MW_, seg=16, rings=10)
        c.ball("mouthOtongue", (0.09, 0.04, 0.05), None, M_TONGUE(), "mouth", W=MW_ @ c.M((0, -0.03, -0.04)), seg=12, rings=8)
        c.ball("drool", (0.045, 0.045, 0.065), tuple(on_head((0.13, -1.24, 2.44), 0.02)), mat("#9ED8FF", rough=0.05, coat=1.0), "mouth",
               seg=12, rings=8)
    elif hero:   # "mmm": a happy open mouth and a drop of drool
        c.ball("mouthO", (0.15, 0.06, 0.1), (0, -1.24, 2.54), M_MOUTH(), "mouth", seg=16, rings=10)
        c.ball("mouthOtongue", (0.09, 0.04, 0.05), (0, -1.27, 2.5), M_TONGUE(), "mouth", seg=12, rings=8)
        c.ball("drool", (0.045, 0.045, 0.065), (0.13, -1.24, 2.42), mat("#9ED8FF", rough=0.05, coat=1.0), "mouth", seg=12, rings=8)
    else:
        c.smile("smile", tuple(on_head((0, -1.25, 2.58), 0.01)) if rb else (0, -1.25, 2.58), 0.26, 0.07, 0.025, M_PUPIL(), "mouth")
    # short arms and legs
    CLAWB = mat("#E2D9C8", rough=0.35, coat=0.5, name="bint_claw")
    for s, n in ((1, "L"), (-1, "R")):
        c.tube("arm" + n, [(0.68 * s, -0.25, 2.25), (0.86 * s, -0.48, 1.92), (0.74 * s, -0.74, 1.64)], 0.16, FUR, "arm" + n)
        c.ball("paw" + n, 0.18, (0.7 * s, -0.82, 1.58), FUR, "arm" + n, seg=14, rings=8)
        c.cyl("leg" + n, 0.25, 0.75, (0.43 * s, 0.05, 0.55), FUR, "leg" + n)
        c.ball("foot" + n, (0.27, 0.4, 0.15), (0.45 * s, -0.16, 0.15), FUR, "leg" + n, seg=16, rings=10)
        if rb:   # big pale claws on the front of each foot
            for k in (-1, 0, 1):
                b0 = Vector((0.45 * s + 0.13 * k, -0.48 + 0.03 * abs(k), 0.16))
                c.tube("claw%s%d" % (n, k + 1), [tuple(b0), tuple(b0 + Vector((0.02 * k, -0.12, -0.02))),
                                                 tuple(b0 + Vector((0.03 * k, -0.18, -0.11)))], 0.045, CLAWB, "leg" + n,
                       radii=[1.0, 0.75, 0.25])
    # the long, thick, curly tail IS a 4D-cinema scent machine: a brass nozzle, a red valve and the 4D tag.
    # It swings out to its left and back in a big C, so the 3/4 camera sees it beside the body (straight up its
    # back, it hid behind the body and the nozzle looked like a hat), and its edges turn grizzled grey like a real
    # binturong's, so the black tail stays apart from the black body.
    CP = [(0.1, 0.8, 1.3), (0.4, 1.5, 1.4), (0.85, 2.1, 2.2), (1.0, 2.15, 3.3), (0.75, 1.6, 4.15), (0.35, 0.85, 4.5)]
    CR_ = [0.75, 1.0, 1.0, 0.92, 0.78, 0.6]
    NPS = 6
    TP = catmull(CP, NPS)
    TR = [CR_[min(i // NPS, len(CR_) - 2)] + (CR_[min(i // NPS, len(CR_) - 2) + 1] - CR_[min(i // NPS, len(CR_) - 2)]) * ((i % NPS) / NPS)
          for i in range(len(TP) - 1)] + [CR_[-1]]
    c.tube("tail", [tuple(p) for p in TP], 0.42, rim_mat("bint_tail", "#2F2A36", "#8F8899"), "tail", radii=TR)
    tip, d = TP[-1], (TP[-1] - TP[-2]).normalized()
    NW = Matrix.Translation(tip + d * 0.1) @ facing(d)
    c.torus("nozring", 0.31, 0.065, None, BRASS, "tail", W=NW, seg=28, rseg=8)
    c.cyl("nozzle", 0.27, 0.5, None, BRASS, "tail", r2=0.12, seg=24, bevel=0.02, W=NW @ Matrix.Translation(Vector((0, 0, 0.25))))
    c.torus("noztip", 0.125, 0.035, None, BRASS, "tail", W=NW @ Matrix.Translation(Vector((0, 0, 0.5))), seg=20, rseg=6)
    camd = Vector((0.45, -1.0, 0.3)).normalized()
    side = (camd - camd.dot(d) * d).normalized()   # the valve wheel sits on the side of the nozzle that faces the row
    VW = Matrix.Translation(tip + d * 0.32 + side * 0.27) @ facing(side)
    c.torus("valve", 0.12, 0.028, None, RED, "tail", W=VW, seg=20, rseg=6)
    c.box("valvebar1", (0.22, 0.035, 0.035), None, RED, "tail", W=VW, bevel=0.01, segs=1)
    c.box("valvebar2", (0.035, 0.22, 0.035), None, RED, "tail", W=VW, bevel=0.01, segs=1)
    c.ball("valvehub", 0.045, None, BRASS, "tail", W=VW, seg=10, rings=6)
    S0 = tip + Vector((0.31, -0.09, 0.04))
    c.tube("tagstring", [tuple(S0), tuple(S0 + Vector((0.09, -0.01, -0.22))), tuple(S0 + Vector((0.13, -0.03, -0.37)))], 0.012, WHITE, "tail")
    TW = Matrix.Translation(S0 + Vector((0.14, -0.03, -0.51))) @ Euler((0, 0, 25 * D2R)).to_matrix().to_4x4()
    c.box("tag", (0.36, 0.04, 0.28), None, RED, "tail", W=TW, bevel=0.02)
    c.text("tag4d", "4D", None, 0.2, WHITE, "tail", extrude=0.008,
           W=TW @ Matrix.Translation(Vector((0, -0.025, 0))) @ Euler((90 * D2R, 0, 0)).to_matrix().to_4x4())
    if hero:   # "PUF!": the whole row braces itself... and it smells of fresh buttered popcorn
        c.pose("tail", rx=22)
        c.pose("head", rx=-14)
        c.pose("armL", rx=-40, rz=-22)   # paws together under its chin: mmm
        c.pose("armR", rx=-40, rz=22)
        CLOUD = [mat("#FFD45E", rough=0.95, sheen=0.8), mat("#FFC23D", rough=0.95, sheen=0.8), mat("#FFE08A", rough=0.95, sheen=0.8)]
        blobs = [(0.0, -1.3, 4.2, 0.2), (0.05, -1.62, 4.32, 0.27), (-0.12, -1.95, 4.45, 0.33),
                 (0.28, -2.2, 4.62, 0.36), (-0.38, -2.3, 4.68, 0.34), (0.0, -2.55, 4.92, 0.42),
                 (0.58, -2.5, 4.98, 0.3), (-0.6, -2.62, 5.02, 0.3), (0.22, -2.88, 5.3, 0.34),
                 (-0.28, -2.95, 5.25, 0.32)]
        for i in range(12):   # small puffs round the rim so it reads as a cloud, not a bunch of balloons
            a = 2 * math.pi * i / 12
            blobs.append((0.78 * math.cos(a), -2.55 - 0.3 * math.sin(a), 4.95 + 0.55 * math.sin(a), rng.uniform(0.13, 0.19)))
        n_cloud0 = len(c.objs)   # the cloud and its kernels (the alive pass lifts them with the body)
        for i, (x, y, z, r) in enumerate(blobs):
            c.ball("cloud%d" % i, r, (x, y, z), CLOUD[i % 3], "root", seg=18, rings=12)
        for i, p in enumerate(((0.32, -2.05, 5.0), (-0.45, -2.5, 5.2), (0.6, -2.95, 4.8), (-0.05, -3.15, 4.78), (0.1, -2.35, 5.42),
                               (-0.7, -2.9, 4.75), (0.75, -2.4, 5.35))):
            c.popcorn("kernel%d" % i, p, 0.22, "root", rng)
        if BEAUTY and ALIVE:   # "more alive" (p10): a 1.2x head, and ONE strong effect: the smell lifts it right off the
            # floor, toes dangling, and golden scent ribbons curl out of the cloud and hook under its nose (the cartoon float).
            # The body rises on the hips pivot, so the floor ring and the shadow stay on the floor and the gap shows
            # (c.lift moved the ring up with it: it just stood on a higher ring).
            LIFT = 0.55
            c.scale_pivot("head", 1.2)
            c.pose("legL", rx=26)
            c.pose("legR", rx=16)
            c.move_pivot("hips", dz=LIFT)
            for ob in c.objs[n_cloud0:]:   # the cloud keeps puffing out of the nozzle, so it rises with the tail
                ob.matrix_basis = Matrix.Translation((0, 0, LIFT)) @ ob.matrix_basis
            bpy.context.view_layer.update()
            CAMv = Vector((0.45, -1.0, 0.3)).normalized()
            Rv, Uv = screen_axes(CAMv)
            nose = posed(c, "head", (0, -1.4, 2.86))
            SCENT = mat("#FFD45E", rough=0.4, emit=1.7, emit_hex="#FFC23D", name="bint_scent")
            # three ribbons leave the cloud on its screen-left side, wave down past the cheek (never across the eyes),
            # and hook into the nose from beside the muzzle like a beckoning finger (the open mouth stays clear)
            for k, (lo_, w_, ph) in enumerate(((0.0, 0.0, 0.0), (0.2, 0.14, 2.2), (0.4, 0.28, 4.1))):
                ctrl = [Vector((-0.55 - w_, -2.35 + 0.1 * k, 4.42 + 0.06 * k + LIFT)),
                        nose - Rv * (1.0 + w_) + Uv * (0.55 - 0.1 * k),
                        nose - Rv * (0.85 + 0.4 * w_) - Uv * (0.3 + 0.6 * lo_),
                        nose - Rv * 0.32 - Uv * (0.12 + 0.1 * lo_),
                        nose - CAMv * 0.12]
                path = catmull(ctrl, 5)
                m_ = len(path)
                pts = []
                for j, q in enumerate(path):
                    t = j / (m_ - 1)
                    T = (path[min(m_ - 1, j + 1)] - path[max(0, j - 1)]).normalized()
                    N = CAMv.cross(T).normalized()
                    pts.append(tuple(q + N * (0.12 * math.sin(2 * math.pi * 2.6 * t + ph) * math.sin(math.pi * t)) - CAMv * 0.1))
                c.tube("scent%d" % k, pts, 0.05 - 0.008 * k, SCENT, "root",
                       radii=[0.3 + 0.7 * math.sin(math.pi * min(1.0, 0.12 + 0.88 * j / (m_ - 1))) for j in range(m_)])
    return {"rarity": "RARE", "name": "Puf Puf Binturong", "gag": "PUF!", "cam": (0.45, -1.0, 0.3), "exposure": 0.55}


# ---------------------------------------------------------------- Ssst Ssst Lemure (Epic)

def build_lemure(c, hero=False):
    """Ring-tailed lemur on the sound crew: its black-and-white ringed tail IS the boom pole."""
    skeleton(c, hips=(0, 0.1, 1.7), spine=(0, 0.1, 2.2), neck=(0, -0.1, 3.45), head=(0, -0.2, 3.9),
             mouth=(0, -1.05, 3.55), arm=(0.55, -0.02, 3.28), leg=(0.42, 0.1, 1.75), tail=(0, 0.6, 1.75))
    BODY = mat("#A3968C", rough=0.7, sheen=0.6)
    BACK = mat("#86796F", rough=0.7, sheen=0.6)
    CREAM = mat("#F6F2EA", rough=0.7, sheen=0.6)
    BLACK = mat("#26232B", rough=0.6, sheen=0.5)
    SNOUT = mat("#3B3641", rough=0.5, coat=0.3)
    NOSE = mat("#1E1B22", rough=0.25, coat=0.8)
    TEAL = mat("#19A79C", rough=0.3, coat=0.7)
    TEALL = mat("#7FE0D6", rough=0.35, coat=0.6)
    CUSH = mat("#2A2533", rough=0.85, sheen=0.5)
    SILVER = mat("#C9CED8", rough=0.2, metal=0.95)
    POLE = mat("#22212A", rough=0.35, metal=0.5)
    CABLE = mat("#3A3F4B", rough=0.5)
    ORANGE = mat("#FF8A1F", rough=0.35, coat=0.6)
    FLUFF = [mat("#BDB8C4", rough=0.95, sheen=0.9), mat("#D3CED9", rough=0.95, sheen=0.9), mat("#A7A2AE", rough=0.95, sheen=0.9)]
    REC = mat("#FF3B3B", rough=0.2, emit=5.0)
    rng = random.Random(83)
    # "more alive" (p10): a 1.25x head and ONE strong effect made bigger: the sneeze blasts out of the posed nose in a
    # widening cone of lumpy mist with a shock ring, speed lines and flying droplets (replaces the ball cloud)
    alive = BEAUTY and hero and ALIVE
    # a slim grey body, a darker back, a cream belly
    c.ball("torso", (0.74, 0.62, 1.0), (0, 0.1, 2.55), BODY, "spine", seg=32, rings=18)
    c.ball("back", (0.64, 0.5, 0.85), (0, 0.3, 2.72), BACK, "spine", seg=28, rings=16)
    c.ball("belly", (0.54, 0.36, 0.78), (0, -0.3, 2.45), CREAM, "spine", seg=28, rings=16)
    # head: grey with a dark cap, a white face, black eye patches, a dark pointed snout
    c.ball("head", (0.72, 0.62, 0.6), (0, -0.2, 4.0), BODY, "head", seg=32, rings=18)
    c.ball("crown", (0.6, 0.5, 0.34), (0, -0.1, 4.32), BACK, "head", seg=28, rings=14)
    c.ball("face", (0.58, 0.3, 0.46), (0, -0.62, 3.95), CREAM, "head", seg=28, rings=16)
    c.ball("snout", (0.2, 0.42, 0.19), (0, -1.0, 3.72), SNOUT, "head", seg=24, rings=14)
    c.ball("nose", (0.11, 0.08, 0.08), (0, -1.4, 3.78), NOSE, "head", seg=14, rings=8)
    EPTS = [(-0.2, 0.0), (0.2, 0.0), (0.12, 0.3), (0.0, 0.46), (-0.12, 0.3)]
    EIN = [(x * 0.62, z * 0.7 + 0.06) for x, z in EPTS]
    for s, n in ((1, "L"), (-1, "R")):
        EW = Matrix.Translation(Vector((0.44 * s, -0.08, 4.4))) @ Euler((0, 24 * s * D2R, 18 * s * D2R)).to_matrix().to_4x4()
        c.prism("ear" + n, EPTS, 0.08, None, BODY, "head", W=EW, bevel=0.03)
        c.prism("earin" + n, EIN, 0.03, None, CREAM, "head", W=EW @ Matrix.Translation(Vector((0, -0.04, 0))), bevel=0.01)
        c.ball("patch" + n, (0.25, 0.07, 0.32), (0.24 * s, -0.86, 3.93), BLACK, "head", rot=(0, 25 * s, 15 * s), seg=20, rings=12)
        if hero:   # ...ETCIU! eyes squeezed shut
            chevron_eye(c, "eye" + n, (0.28 * s, -0.97, 4.0), 0.3, s, CREAM, "head", yaw=15 * s)
        else:      # half-lidded: the strict one who shushes the row
            c.eye("eye" + n, (0.28 * s, -0.9, 4.0), 0.18, "head", yaw=15 * s, pupil=0.5, iris="#FFB020", lid=0.28, lid_mat=BLACK,
                  look=(-0.05 * s, -0.05))
    if hero:   # jaw dropped for the sneeze
        c.ball("mouthO", (0.19, 0.12, 0.15), (0, -1.18, 3.45), M_MOUTH(), "mouth", seg=18, rings=12)
        c.ball("tongue", (0.1, 0.05, 0.05), (0, -1.27, 3.36), M_TONGUE(), "mouth", seg=12, rings=8)
        c.ball("chin", (0.17, 0.26, 0.1), (0, -0.98, 3.28), CREAM, "mouth", seg=18, rings=10)
    else:
        c.ball("chin", (0.17, 0.28, 0.11), (0, -1.0, 3.5), CREAM, "mouth", seg=18, rings=10)
        c.smile("smile", (0, -1.26, 3.53), 0.16, 0.04, 0.018, NOSE, "mouth")
    # teal sound-crew headphones; the band runs behind the ears
    for s in (1, -1):
        p, nn = Vector((0.7 * s, -0.18, 3.95)), Vector((1.0 * s, 0.0, 0.12)).normalized()
        R = facing(nn)
        c.torus("cush%d" % (s + 1), 0.24, 0.06, None, CUSH, "head", W=Matrix.Translation(p + nn * 0.02) @ R, seg=28, rseg=8)
        c.cyl("cup%d" % (s + 1), 0.3, 0.2, None, TEAL, "head", seg=32, bevel=0.05, W=Matrix.Translation(p + nn * 0.13) @ R)
        c.cyl("cupcap%d" % (s + 1), 0.2, 0.05, None, TEALL, "head", seg=28, bevel=0.02, W=Matrix.Translation(p + nn * 0.25) @ R)
    band = []
    for deg in (70, 50, 25, 0, -25, -50, -70):
        a = deg * D2R
        band.append((0.86 * math.sin(a), 0.05, 3.95 + 0.75 * math.cos(a)))
    c.tube("band", band, 0.07, TEAL, "head")
    # arms with black hands, long legs in orange crew sneakers
    for s, n in ((1, "L"), (-1, "R")):
        c.tube("arm" + n, [(0.55 * s, -0.02, 3.28), (0.82 * s, -0.2, 2.85), (0.8 * s, -0.5, 2.45)], 0.14, BODY, "arm" + n, radii=[1.0, 0.9, 0.85])
        c.ball("hand" + n, (0.15, 0.17, 0.13), (0.78 * s, -0.62, 2.38), BLACK, "arm" + n, seg=16, rings=10)
        c.tube("leg" + n, [(0.38 * s, 0.1, 2.0), (0.5 * s, -0.02, 1.3), (0.45 * s, 0.0, 0.32)], 0.22, BODY, "leg" + n, radii=[1.2, 1.0, 0.8])
        c.ball("shoe" + n, (0.26, 0.42, 0.18), (0.45 * s, -0.12, 0.2), ORANGE, "leg" + n, seg=20, rings=12)
        c.ball("toecap" + n, (0.2, 0.17, 0.12), (0.45 * s, -0.42, 0.15), M_WHITE(), "leg" + n, seg=16, rings=10)
        c.box("sole" + n, (0.5, 0.82, 0.07), (0.45 * s, -0.14, 0.035), M_WHITE(), "leg" + n, bevel=0.03)

    # the ringed tail IS the boom pole: it arcs up behind and over its head, with clamps, a coiled cable and the mic
    def bez(P, t):
        u = 1 - t
        return P[0] * u ** 3 + P[1] * 3 * u * u * t + P[2] * 3 * u * t * t + P[3] * t ** 3
    if hero:   # the sneeze whips the tail up and back
        P = [Vector((0, 0.55, 1.75)), Vector((0, 2.3, 2.5)), Vector((0, 1.4, 7.1)), Vector((0, -0.9, 6.7))]
    else:
        P = [Vector((0, 0.55, 1.75)), Vector((0, 2.3, 2.4)), Vector((0, 1.6, 6.6)), Vector((0, -1.7, 5.7))]
    dense = [bez(P, i / 240.0) for i in range(241)]
    L = [0.0]
    for i in range(1, len(dense)):
        L.append(L[-1] + (dense[i] - dense[i - 1]).length)

    def at(f):   # the point at fraction f of the tail's length
        target = max(0.0, min(1.0, f)) * L[-1]
        for i in range(1, len(L)):
            if L[i] >= target:
                k = (target - L[i - 1]) / max(1e-9, L[i] - L[i - 1])
                return dense[i - 1].lerp(dense[i], k)
        return dense[-1].copy()

    def rad(f):
        return 0.23 - 0.07 * f
    NSEG = 15
    for k in range(NSEG):
        f0, f1 = k / NSEG, (k + 1) / NSEG
        fm = (f0 + f1) / 2
        r = rad(fm)
        c.tube("tail%02d" % k, [tuple(at(f0)), tuple(at(fm)), tuple(at(f1))], r, BLACK if k % 2 == 0 else CREAM, "tail",
               radii=[rad(f0) / r, 1.0, rad(f1) / r])
    for f in (0.42, 0.68):
        p0, p1 = at(f), at(f + 0.01)
        c.cyl("clamp%d" % int(f * 100), rad(f) + 0.045, 0.11, None, SILVER, "tail", seg=24, bevel=0.015,
              W=Matrix.Translation(p0) @ facing(p1 - p0))
    X = Vector((1, 0, 0))
    cable = []
    for i in range(121):
        f = 0.2 + 0.7 * i / 120
        p, q = at(f), at(f + 0.004)
        T = (q - p).normalized()
        N = T.cross(X).normalized()
        th = 2 * math.pi * 6 * i / 120
        cable.append(tuple(p + (N * math.cos(th) + X * math.sin(th)) * (rad(f) + 0.028)))
    c.tube("cable", cable, 0.022, CABLE, "tail")
    end = at(1.0)
    tang = (at(1.0) - at(0.985)).normalized()
    if hero:
        # the furry windscreen got blown clean off the mic: it tumbles away, the bare mic is left
        c.cyl("mic", 0.09, 0.5, None, SILVER, "tail", seg=16, bevel=0.02, W=Matrix.Translation(end + tang * 0.25) @ facing(tang))
        c.ball("micgrill", (0.1, 0.1, 0.08), None, POLE, "tail", seg=14, rings=8, W=Matrix.Translation(end + tang * 0.5) @ facing(tang))
        WC = Vector((-0.75, -2.75, 6.15))
        FW2 = Matrix.Translation(WC) @ Euler((0, 62 * D2R, 25 * D2R)).to_matrix().to_4x4()
        fuzzy_sock(c, "windscreen", FW2 @ Vector((0, 0, 0.32)), FW2 @ Vector((0, 0, -0.32)), 0.2, FLUFF, "root", rng)
        c.ball("rec", 0.045, tuple(FW2 @ Vector((0.0, -0.27, 0.36))), REC, "root", seg=10, rings=6)
        # two whoosh arcs on the side it flew from (the arcs lie in a plane turned to face the camera)
        SPEED = mat("#FFFFFF", rough=0.5, emit=0.6)
        for k, (R, a0, a1) in enumerate(((0.58, 285, 345), (0.74, 292, 338))):
            speed_arc(c, "whoosh%d" % k, tuple(WC), R, a0, a1, 0.028 - 0.006 * k, SPEED, "root", plane=(0, 0, 29))
    else:
        c.torus("mount", 0.12, 0.025, None, SILVER, "tail", W=Matrix.Translation(end + Vector((0, -0.03, -0.12))), seg=20, rseg=6)
        c.tube("hanger", [tuple(end), tuple(end + Vector((0, -0.04, -0.2)))], 0.03, SILVER, "tail")
        fuzzy_sock(c, "windscreen", end + Vector((0, -0.06, -0.3)), end + Vector((0, -0.1, -0.9)), 0.2, FLUFF, "tail", rng)
        c.ball("rec", 0.045, tuple(end + Vector((0.0, -0.12, 0.08))), REC, "tail", seg=10, rings=6)
    if hero and alive:   # "SSST!"... ETCIU!, bigger: the head jolts with the blast, the arms fly out
        c.scale_pivot("head", 1.25)
        c.pose("spine", rx=12)
        c.pose("head", ry=-8)
        c.pose("armL", ry=-58)
        c.pose("armR", ry=58)
        bpy.context.view_layer.update()
        nose = posed(c, "head", (0, -1.46, 3.75))
        D = Vector((-0.75, -1.0, -0.1)).normalized()   # out to the picture's left (only partly toward us), clear of the face
        Q1 = D.cross(Vector((0, 0, 1))).normalized()
        Q2 = Q1.cross(D).normalized()
        MIST = [mat("#FFFFFF", rough=0.9, sheen=0.5, emit=0.12, name="lemure_mist0"),
                mat("#E6F2FF", rough=0.9, sheen=0.5, emit=0.12, name="lemure_mist1")]
        DROPM = mat("#9ED8FF", rough=0.05, coat=1.0)
        srng = random.Random(2525)
        for i in range(11):   # the cone of mist: small at the nose, big and lumpy at the far end
            t = i / 10.0
            a = srng.uniform(0, 2 * math.pi)
            jit = (Q1 * math.cos(a) + Q2 * math.sin(a)) * (0.42 * t * srng.uniform(0.3, 1.0))
            dust_puff(c, "sneeze%d" % i, tuple(nose + D * (0.55 + 2.3 * t) + jit), 0.2 + 0.5 * t, MIST[i % 2], "root", seed=i + 3)
        RING = mat("#FFFFFF", rough=0.6, emit=0.9, name="lemure_shockring")
        c.torus("sneezering", 0.42, 0.06, None, RING, "root", W=Matrix.Translation(nose + D * 0.5) @ facing(D), seg=40, rseg=10)
        c.torus("sneezering2", 0.7, 0.045, None, RING, "root", W=Matrix.Translation(nose + D * 1.05) @ facing(D), seg=48, rseg=8)
        SPEED = mat("#FFFFFF", rough=0.5, emit=1.0, name="lemure_sneeze_speed")
        for k in range(6):   # speed lines along the blast
            a = 2 * math.pi * (k + 0.5) / 6
            o = (Q1 * math.cos(a) + Q2 * math.sin(a))
            p0 = nose + D * 0.7 + o * 0.55
            p1 = nose + D * 2.4 + o * 1.25
            c.tube("sneezeline%d" % k, [tuple(p0), tuple(p0.lerp(p1, 0.5)), tuple(p1)], 0.03, SPEED, "root", radii=[0.2, 1.0, 0.3])
        for i in range(10):   # droplets flying off the edge of the cone
            t = 0.25 + 0.075 * i
            a = srng.uniform(0, 2 * math.pi)
            o = (Q1 * math.cos(a) + Q2 * math.sin(a))
            p = nose + D * (0.7 + 2.4 * t) + o * (0.45 + 0.9 * t)
            droplet(c, "droplet%d" % i, p, (D + o * 0.5).normalized(), 0.065 + 0.02 * (i % 3), DROPM)
    elif hero:   # "SSST!"... then the fluffy mic tickles its nose: ETCIU!
        c.pose("spine", rx=10)
        c.pose("armL", ry=-50)
        c.pose("armR", ry=50)
        PUFF = [mat("#FFFFFF", rough=0.9, sheen=0.5), mat("#EEF6FF", rough=0.9, sheen=0.5)]
        DROPM = mat("#9ED8FF", rough=0.05, coat=1.0)
        for i, (x, y, z, r) in enumerate(((-0.05, -1.95, 3.4, 0.24), (-0.3, -2.25, 3.3, 0.32), (-0.25, -2.45, 3.7, 0.3),
                                          (-0.65, -2.6, 3.15, 0.36), (-0.2, -2.85, 3.55, 0.38), (-0.9, -3.0, 3.45, 0.32),
                                          (-0.5, -3.2, 2.95, 0.3), (0.3, -2.9, 3.15, 0.28))):
            c.ball("sneeze%d" % i, r, (x, y, z), PUFF[i % 2], "root", seg=18, rings=12)
        for i in range(10):   # small rim puffs so it reads as one cloud
            a = 2 * math.pi * i / 10
            c.ball("sneezerim%d" % i, rng.uniform(0.11, 0.16), (-0.35 + 0.95 * math.cos(a), -2.6 - 0.25 * math.sin(a), 3.35 + 0.6 * math.sin(a)),
                   PUFF[i % 2], "root", seg=14, rings=10)
        for i, p in enumerate(((0.45, -2.5, 3.75), (-1.25, -2.8, 3.75), (-1.3, -3.4, 2.95), (0.6, -3.3, 3.35), (-0.6, -3.7, 3.55),
                               (0.15, -3.5, 2.65), (-1.0, -2.2, 2.6), (0.55, -2.1, 2.8))):
            c.ball("droplet%d" % i, (0.06, 0.06, 0.09), p, DROPM, "root", seg=10, rings=8)
    return {"rarity": "EPIC", "name": "Ssst Ssst Lemure", "gag": "SSST!", "cam": (0.55, -1.0, 0.3), "exposure": 0.45}


# ---------------------------------------------------------------- Zap Zap Mantide (Epic)

def build_mantide(c, hero=False):
    skeleton(c, hips=(0, 0.3, 2.0), spine=(0, 0.1, 2.3), neck=(0, -0.2, 4.0), head=(0, -0.35, 4.4),
             mouth=(0, -0.65, 4.0), arm=(0.28, -0.3, 3.75), leg=(0.28, 0.25, 2.2), tail=(0, 0.95, 2.0))
    GS = mat("#22C84A", rough=0.45, coat=0.3)
    GSL = mat("#5FE07F", rough=0.45, coat=0.3)
    MARK = mat("#FFFFFF", rough=0.5)
    cut = hero and ZAP_CUTOUT
    # ZAP!: the keyed-out parts become a hole in the picture with a green fringe (ZAP_CUTOUT), or show deep space
    KEYED = (keyed_mat() if ZAP_CUTOUT else space_mat()) if hero else None
    SP = KEYED if hero else GS
    SPW = KEYED if hero else GSL

    def front_marker(name, a, b, r, size, parent, t=0.5):
        """A '+' marker on the camera side of a tube from a to b (radius r): it stays when the green goes."""
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        tw = Vector((0.45, -1.0, 0.28))
        n = (tw - tw.dot(d) * d).normalized()
        plus_marker(c, name, a.lerp(b, t) + n * (r + 0.012), n, size, FLOATMARK, parent)
    # the markers left floating get a touch of glow so they stay white against the bright card
    FLOATMARK = mat("#FFFFFF", rough=0.5, emit=0.9, name="zap_floatmark") if cut else MARK
    STAR = mat("#FFF4C2", rough=0.2, emit=6.0, emit_hex="#FFE27A")
    rng = random.Random(71)
    # "more alive" (p10): bigger floating eyes (they are all that is left of its face), two sweat drops, and ONE strong
    # effect: the key eats it as a digital dissolve, glowing green and white pixels streaming up off the cut line
    alive = BEAUTY and cut and ALIVE
    ER = 0.46 if alive else 0.36
    EX = 0.7 if alive else 0.62
    # abdomen (stays green even when zapped), with tracking markers
    AW = c.M((0, 1.0, 2.0), (18, 0, 0))
    AR = (0.55, 1.2, 0.62)
    c.ball("abdomen", AR, None, GS, "hips", W=AW, seg=32, rings=18)
    for k, d in enumerate(((1, 0.1, 0.0), (1, 0.6, -0.1), (-1, 0.1, 0.0), (-1, 0.6, -0.1), (0.0, 1.0, 0.25))):
        pl, nl = on_ellipsoid(Vector((0, 0, 0)), AR, d)
        n = (AW.to_3x3() @ nl).normalized()
        plus_marker(c, "mkA%d" % k, AW @ pl + n * 0.01, n, 0.2, MARK, "hips")
    # folded wings on its back
    for s in (1, -1):
        WW = c.M((0.16 * s, 1.02, 2.68), (18, 0, 5 * s))
        c.ball("wing%d" % (s + 1), (0.34, 1.15, 0.05), None, GSL, "hips", W=WW, seg=24, rings=12)
        plus_marker(c, "mkW%d" % (s + 1), WW @ Vector((0.0, 0.3, 0.05)), (WW.to_3x3() @ Vector((0, 0, 1))).normalized(), 0.16, MARK, "hips")
    # long upright thorax and neck (when zapped, the key wipes down to a glowing line across the thorax)
    c.ball("meso", (0.36, 0.46, 0.36), (0, 0.12, 2.22), GS, "spine", seg=24, rings=14)
    c.tube("thoraxlo", [(0, 0.08, 2.15), (0, -0.02, 2.62), (0, -0.08, 3.02)], 0.22, GS, "spine", radii=[1.3, 0.92, 0.88])
    c.tube("thoraxhi", [(0, -0.08, 3.0), (0, -0.14, 3.4), (0, -0.22, 4.02)], 0.22, SP, "spine", radii=[0.88, 0.85, 1.0])
    if hero:
        c.torus("keyline", 0.215, 0.03, (0, -0.08, 3.01), mat("#EFFFF2", rough=0.2, emit=8.0, emit_hex="#7CFFB0"), "spine", rot=(-8, 0, 0),
                seg=28, rseg=6)
    c.tube("neck", [(0, -0.22, 4.0), (0, -0.3, 4.22), (0, -0.35, 4.4)], 0.12, SP, "neck")
    # the triangle head: wide on top, a pointy chin
    c.ball("head", (0.78, 0.48, 0.52), (0, -0.35, 4.62), SP, "head", seg=32, rings=18)
    c.cyl("chin", 0.09, 0.52, (0, -0.45, 4.12), SP, "head", r2=0.4, seg=28, bevel=0.06)
    for s, n in ((1, "L"), (-1, "R")):
        if cut:    # keyed out: only the eyes are left, turned to the front and staring down at where its body went
            c.eye("eye" + n, (EX * s, -0.5, 4.82), ER, "head", yaw=22 * s, pupil=0.42, look=(-0.1 * s, -0.8))
        elif hero:
            c.eye("eye" + n, (0.62 * s, -0.5, 4.82), 0.36, "head", yaw=38 * s, pupil=0.42, look=(-0.15 * s, -0.75))
        else:
            c.eye("eye" + n, (0.62 * s, -0.5, 4.82), 0.34, "head", yaw=38 * s, pupil=0.6, iris="#178A3C", look=(-0.1 * s, -0.05))
        c.tube("antenna" + n, [(0.14 * s, -0.52, 5.06), (0.3 * s, -0.66, 5.55), (0.55 * s, -0.62, 5.95), (0.78 * s, -0.45, 6.15)], 0.03, SP, "head")
        c.ball("antip" + n, 0.055, (0.8 * s, -0.43, 6.16), SP, "head", seg=10, rings=6)
    if not hero:
        c.smile("smile", (0, -0.66, 4.02), 0.2, 0.05, 0.022, mat("#0E5A22", rough=0.4), "mouth")
        plus_marker(c, "mkHead", (0, -0.83, 4.74), (0, -0.977, 0.213), 0.16, MARK, "head")
        plus_marker(c, "mkChest", (0, -0.3, 3.0), (0, -1, 0), 0.18, MARK, "spine")
    elif cut:   # the white tracking markers are not green, so the key leaves them floating where the body was
        plus_marker(c, "mkHead", (0, -0.84, 4.66), (0, -0.977, 0.213), 0.2, FLOATMARK, "head")
        front_marker("mkChest", (0, -0.14, 3.4), (0, -0.22, 4.02), 0.19, 0.19, "spine", t=0.15)
        front_marker("mkNeck", (0, -0.14, 3.4), (0, -0.22, 4.02), 0.2, 0.15, "spine", t=0.85)
    # praying raptorial arms with little spikes
    for s, n in ((1, "L"), (-1, "R")):
        if hero:   # hands up and out: where did I go?!
            U = [(0.22 * s, -0.28, 3.78), (0.55 * s, -0.5, 3.82), (0.85 * s, -0.62, 3.92)]
            Fp = [(0.85 * s, -0.62, 3.92), (1.1 * s, -0.66, 4.22), (1.25 * s, -0.62, 4.6)]
        else:      # folded in prayer
            U = [(0.22 * s, -0.28, 3.78), (0.4 * s, -0.6, 3.38), (0.38 * s, -0.86, 2.98)]
            Fp = [(0.38 * s, -0.86, 2.98), (0.3 * s, -1.08, 3.28), (0.17 * s, -1.12, 3.62)]
        c.tube("upper" + n, U, 0.11, SP, "arm" + n)
        c.ball("elbow" + n, 0.12, Fp[0], SP, "arm" + n, seg=14, rings=8)
        c.tube("fore" + n, Fp, 0.09, SP, "arm" + n, radii=[1.0, 1.0, 0.7])
        A, B = Vector(Fp[0]), Vector(Fp[2])
        for k, t in enumerate((0.3, 0.55, 0.8)):
            d = (Vector((-0.75 * s, 0.35, 0.2)) if not hero else Vector((-0.6 * s, 0.2, -0.45))).normalized()
            c.cyl("spike%s%d" % (n, k), 0.035, 0.14, None, SPW, "arm" + n, r2=0.0, seg=8, bevel=0.0,
                  W=Matrix.Translation(A.lerp(B, t) + d * 0.12) @ facing(d))
        if cut:
            front_marker("mkU" + n, U[0], U[2], 0.11, 0.15, "arm" + n, t=0.55)
            front_marker("mkF" + n, Fp[0], Fp[2], 0.09, 0.15, "arm" + n, t=0.6)
    # four thin legs: two that walk, two at the back
    for s, n in ((1, "L"), (-1, "R")):
        c.tube("midleg" + n, [(0.22 * s, 0.12, 2.22), (0.72 * s, 0.0, 2.4), (0.92 * s, -0.2, 1.4), (0.98 * s, -0.32, 0.1)], 0.085, GS,
               "leg" + n, radii=[1.2, 1.0, 0.9, 0.8], order=2)
        c.ball("midknee" + n, 0.11, (0.72 * s, 0.0, 2.4), GS, "leg" + n, seg=12, rings=8)
        c.ball("midfoot" + n, (0.11, 0.16, 0.065), (0.98 * s, -0.38, 0.065), GS, "leg" + n, seg=12, rings=8)
        c.tube("rearleg" + n, [(0.25 * s, 0.45, 2.05), (0.82 * s, 0.85, 2.25), (1.0 * s, 1.35, 1.1), (1.05 * s, 1.65, 0.1)], 0.085, GS,
               "leg" + n, radii=[1.2, 1.0, 0.9, 0.8], order=2)
        c.ball("rearknee" + n, 0.11, (0.82 * s, 0.85, 2.25), GS, "leg" + n, seg=12, rings=8)
        c.ball("rearfoot" + n, (0.11, 0.16, 0.065), (1.05 * s, 1.71, 0.065), GS, "leg" + n, seg=12, rings=8)
    if cut:    # "ZAP!": keyed out from the top down: a sheet of green light at the cut, floating eyes, a sweat drop
        c.pose("head", rx=8)
        c.cyl("scan", 1.25, 0.01, (0, -0.08, 3.01), scan_mat(peak=0.8, strength=3.0), "spine", rot=(-8, 0, 0), seg=48, bevel=0.0)
        if alive:
            SWEAT = clear_mat("#9FE3FF", 0.8, name="zap_sweat")
            c.ball("sweat", (0.13, 0.11, 0.2), (1.32, -0.62, 5.2), SWEAT, "head", seg=16, rings=10)
            c.ball("sweat2", (0.1, 0.085, 0.15), (-1.26, -0.6, 5.32), SWEAT, "head", seg=14, rings=10)
        else:
            c.ball("sweat", (0.09, 0.08, 0.14), (1.12, -0.62, 5.1), clear_mat("#9FE3FF", 0.8, name="zap_sweat"), "head", seg=14, rings=10)
        if alive:   # ONE strong effect: the digital dissolve, a column of glowing pixels rising off the cut and thinning out
            PXG = mat("#7CFFB0", rough=0.3, emit=3.2, emit_hex="#3DFF8A", name="zap_pixel_green")
            PXW = mat("#F2FFF6", rough=0.3, emit=2.4, name="zap_pixel_white")
            prng = random.Random(2680)
            items_g, items_w = [], []
            k = 0
            for _ in range(400):
                if k >= 72:
                    break
                t = prng.random() ** 0.7   # more pixels low down, near the cut
                z = 3.08 + 2.4 * t
                spread = 0.25 + 0.75 * t
                x = prng.uniform(-1, 1) * spread
                y = -0.12 + prng.uniform(-0.6, 0.4) * spread
                if any((x - ex) ** 2 + (z - 4.82) ** 2 < (ER + 0.16) ** 2 for ex in (EX, -EX)):
                    continue   # never in front of the floating eyes
                sz = 0.13 * (1.0 - 0.75 * t) + 0.02
                Wk = Matrix.Translation(Vector((x, y, z))) @ Euler((prng.uniform(-0.3, 0.3), prng.uniform(-0.3, 0.3),
                                                                     prng.uniform(0, 1.57))).to_matrix().to_4x4()
                (items_w if k % 4 == 0 else items_g).append((Wk, (sz, sz, sz)))
                k += 1
            box_batch(c, "pixels_g", items_g, PXG, "root")
            box_batch(c, "pixels_w", items_w, PXW, "root")
    elif hero:   # "ZAP!": keyed out from the top down; a ringed planet drifts across its chest
        c.pose("head", rx=8)
        c.ball("planet", 0.13, (0.02, -0.38, 3.5), mat("#FF9F43", rough=0.4, coat=0.5), "spine", seg=18, rings=10)
        c.torus("planetring", 0.22, 0.018, (0.02, -0.38, 3.5), mat("#FFE3A3", rough=0.3, coat=0.5), "spine", rot=(70, 0, 20), seg=28, rseg=6)
        for i, (p, r) in enumerate((((0.42, -0.86, 4.45), 0.08), ((-0.5, -0.7, 4.3), 0.07), ((0.12, -0.4, 3.8), 0.065),
                                     ((-0.1, -0.36, 3.25), 0.06))):
            c.prism("star%d" % i, star_pts(r), 0.02, None, STAR, "head" if p[2] > 4.0 else "spine",
                    W=Matrix.Translation(Vector(p)) @ facing_front(Vector((0.3, -1, 0.1))), bevel=0.0)
    if hero and not cut:   # (the cut-out card skips these: their four points look too much like the '+' markers)
        SPK = mat("#E9FFF0", rough=0.2, emit=5.0, emit_hex="#7CFFB0")
        for i, (x, y, z, s_) in enumerate(((0.45, -0.25, 3.05, 0.26), (-0.42, -0.1, 2.98, 0.22), (0.2, -0.55, 2.85, 0.18),
                                            (0.62, 0.15, 3.2, 0.16), (-0.6, -0.3, 3.15, 0.2))):
            c.sparkle("keyspark%d" % i, (x, y, z), s_, SPK, "root", rot=(0, rng.uniform(0, 40), 20))
    if cut:   # the keyed-out parts only cut a hole in the picture: they cast no shadow on the eyes and markers, reflect nothing
        for ob in c.objs:
            if any(sl.material == KEYED for sl in ob.material_slots):
                for flag in ("visible_shadow", "visible_diffuse", "visible_glossy", "visible_transmission"):
                    setattr(ob, flag, False)
    return {"rarity": "EPIC", "name": "Zap Zap Mantide", "gag": "ZAP!", "cam": (0.45, -1.0, 0.28), "exposure": 0.3}


# ---------------------------------------------------------------- Grr Grr Geco (Legendary)

def build_geco(c, hero=False):
    skeleton(c, hips=(0, 0.1, 1.6), spine=(0, 0.1, 2.2), neck=(0, -0.1, 4.8), head=(0, -0.2, 5.1),
             mouth=(0, -1.25, 5.42), arm=(1.38, -0.1, 4.35), leg=(0.8, 0.15, 1.45), tail=(0, 1.25, 2.3))
    SUIT = mat("#E2559C", rough=0.22, coat=0.9)
    WART = mat("#C93F86", rough=0.3, coat=0.8)
    BELLY = mat("#C9B3FF", rough=0.35, coat=0.6)
    RIDGE = mat("#A994EA", rough=0.4, coat=0.5)
    DARK = mat("#3A0D22", rough=0.7)
    FELT = mat("#FFF8EE", rough=0.95, sheen=0.6)
    GOLD = mat("#F5B82E", rough=0.25, metal=0.85, coat=0.3)
    TAPE = mat("#2E2440", rough=0.6)
    GECKO = mat("#FFC93C", rough=0.45, coat=0.4)
    GSPOT = mat("#6B3E1F", rough=0.6)
    GBELLY = mat("#FFF0C2", rough=0.5)
    SPARK = mat("#FFE58A", rough=0.2, emit=6.0, emit_hex="#FFC93C")
    rng = random.Random(73)
    # "more alive" (p10): the tiny gecko IS the joke, so it grows 1.55x and pops further out of the zipper, the suit's
    # googly eyes get sillier, and ONE strong effect: a glowing burst of rays behind the gecko pulls the eye to it
    alive = BEAUTY and hero and ALIVE
    TC, TR = Vector((0, 0.1, 3.25)), (1.6, 1.35, 1.85)
    BCn, BRn = Vector((0, -0.55, 3.0)), (1.15, 0.8, 1.4)

    def front(x, z, out=0.0):
        ys = []
        for C_, R_ in ((TC, TR), (BCn, BRn)):
            q = 1 - (x / R_[0]) ** 2 - ((z - C_.z) / R_[2]) ** 2
            if q > 0:
                ys.append(C_.y - R_[1] * math.sqrt(q))
        return Vector((x, min(ys) - out, z))

    def surf_n(x, z):
        e = 0.01
        tx = front(x + e, z) - front(x - e, z)
        tz = front(x, z + e) - front(x, z - e)
        return tx.cross(tz).normalized()

    def tooth(name, x, z, w=0.13, spin=0.0):
        p, nn = front(x, z), surf_n(x, z)
        c.box(name, (w, 0.05, 0.05), None, GOLD, "spine", W=Matrix.Translation(p + nn * 0.03) @ facing(nn) @ Euler((0, 0, spin)).to_matrix().to_4x4(),
              bevel=0.012, segs=1)
    # a rubber monster suit: glossy pink, a ridged lavender belly, warts everywhere, no spikes, no horns
    c.ball("torso", TR, tuple(TC), SUIT, "spine", seg=40, rings=22)
    c.ball("belly", BRn, tuple(BCn), BELLY, "spine", seg=32, rings=18)
    for k, z in enumerate((2.3, 2.75, 3.2, 3.65)):
        c.tube("ridge%d" % k, [tuple(front(x, z, -0.01)) for x in (-0.6, -0.4, -0.2, 0.0, 0.2, 0.4, 0.6)], 0.035, RIDGE, "spine")
    for i, d in enumerate(((0.9, -0.2, 0.4), (0.95, 0.1, -0.2), (0.7, 0.5, 0.6), (0.8, 0.3, -0.55), (0.55, 0.8, 0.1), (0.0, 1.0, 0.3),
                           (0.25, 0.95, -0.4), (0.85, -0.35, -0.1))):
        for s in ((1, -1) if d[0] else (1,)):
            p, n = on_ellipsoid(TC, TR, (d[0] * s, d[1], d[2]))
            c.ball("wart%d_%d" % (i, s + 1), rng.uniform(0.09, 0.15), tuple(p), WART, "spine", seg=12, rings=8)
    HC, HR = Vector((0, -0.3, 5.75)), (1.25, 1.15, 1.0)
    c.ball("head", HR, tuple(HC), SUIT, "head", seg=40, rings=22)
    if BEAUTY:   # beauty pass: a chunkier, cuter rubber monster: round jowls and a row of soft back bumps (still no
        # spikes, no horns), all fused into the suit by the plush step
        for s in (1, -1):
            c.ball("jowl%d" % (s + 1), (0.45, 0.42, 0.38), (1.0 * s, -0.65, 5.35), SUIT, "head", seg=24, rings=14)
        for k, (y, z, r) in enumerate(((0.62, 6.3, 0.28), (0.78, 5.6, 0.26))):
            c.ball("headbump%d" % k, r, (0, y, z), SUIT, "head", seg=20, rings=12)
        for k, (y, z, r) in enumerate(((1.18, 4.2, 0.32), (1.35, 3.35, 0.34), (1.25, 2.5, 0.3))):
            c.ball("backbump%d" % k, r, (0, y, z), SUIT, "spine", seg=20, rings=12)
    for i, d in enumerate(((0.8, -0.2, 0.45), (0.95, 0.1, 0.0), (0.4, 0.3, 0.85), (0.0, 0.8, 0.55), (0.7, -0.45, -0.35))):
        for s in ((1, -1) if d[0] else (1,)):
            p, n = on_ellipsoid(HC, HR, (d[0] * s, d[1], d[2]))
            c.ball("hwart%d_%d" % (i, s + 1), rng.uniform(0.08, 0.13), tuple(p), WART, "head", seg=12, rings=8)

    def hfront(x, z, out=0.0):
        q = 1 - (x / HR[0]) ** 2 - ((z - HC.z) / HR[2]) ** 2
        return Vector((x, HC.y - HR[1] * math.sqrt(max(0.0, q)) - out, z))
    # a big open mouth with soft white felt teeth
    MZ = 5.42
    c.ball("mouthhole", (0.8, 0.3, 0.42), (0, -1.2, MZ), DARK, "head", seg=32, rings=16)
    for k, th in enumerate((60, 80, 100, 120)):
        a = th * D2R
        p = hfront(0.68 * math.cos(a), MZ + 0.357 * math.sin(a), 0.03)
        c.cyl("ftooth%d" % k, 0.03, 0.26, None, FELT, "head", r2=0.1, seg=12, bevel=0.02, W=Matrix.Translation(p + Vector((0, 0, -0.1))))
    for k, th in enumerate((-50, -75, -105, -130)):
        a = th * D2R
        p = hfront(0.68 * math.cos(a), MZ + 0.357 * math.sin(a), 0.03)
        c.cyl("btooth%d" % k, 0.1, 0.24, None, FELT, "head", r2=0.03, seg=12, bevel=0.02, W=Matrix.Translation(p + Vector((0, 0, 0.09))))
    # googly eyes glued on top
    for s, n in ((1, "L"), (-1, "R")):
        look = ((0.55, 0.55) if s == 1 else (-0.4, -0.7)) if hero else (0.35 * s, -0.45)
        c.eye("eye" + n, (0.55 * s, -0.92, 6.42), 0.44 if alive else 0.38, "head", yaw=20 * s, pitch=-12, pupil=0.48, look=look,
              depth=0.7)
    if not hero:   # who is in there? two tiny eyes peek out of the dark mouth
        for s in (1, -1):
            c.eye("peek%d" % (s + 1), (0.17 * s, -1.5, 5.42), 0.16, "head", pupil=0.62, look=(0.0, 0.1))
    # big arms with felt claws, stubby legs, a floppy tail
    for s, n in ((1, "L"), (-1, "R")):
        c.tube("arm" + n, [(1.3 * s, -0.1, 4.4), (1.88 * s, -0.32, 3.78), (2.0 * s, -0.62, 3.12)], 0.42, SUIT, "arm" + n, radii=[1.0, 0.92, 0.85])
        c.ball("hand" + n, (0.44, 0.42, 0.4), (2.0 * s, -0.82, 2.88), SUIT, "arm" + n, seg=24, rings=14)
        for k, dx in enumerate((-0.2, 0.0, 0.2)):
            d = Vector((dx * 0.8 * s, -0.75, -0.65)).normalized()
            b = Vector((2.0 * s + dx * s, -1.12, 2.72))
            c.cyl("claw%s%d" % (n, k), 0.09, 0.3, None, FELT, "arm" + n, r2=0.03, seg=12, bevel=0.02, W=Matrix.Translation(b + d * 0.12) @ facing(d))
        c.cyl("leg" + n, 0.55, 1.25, (0.82 * s, 0.15, 0.95), SUIT, "leg" + n, seg=28)
        c.ball("foot" + n, (0.6, 0.85, 0.32), (0.86 * s, -0.28, 0.32), SUIT, "leg" + n, seg=24, rings=14)
        for k, dx in enumerate((-0.28, 0.0, 0.28)):
            d = Vector((dx * 0.5, -1.0, -0.25)).normalized()
            b = Vector((0.86 * s + dx, -1.0, 0.22))
            c.cyl("toe%s%d" % (n, k), 0.1, 0.28, None, FELT, "leg" + n, r2=0.035, seg=12, bevel=0.02, W=Matrix.Translation(b + d * 0.1) @ facing(d))
    c.tube("tail", [(0, 1.2, 2.3), (0, 2.05, 1.7), (0.3, 2.75, 0.78), (0.85, 3.05, 0.34), (1.45, 3.0, 0.27)], 0.62, SUIT, "tail",
           radii=[1.0, 0.85, 0.6, 0.42, 0.26])
    if not hero:
        # a gold zipper all the way up the front, pulled shut
        c.tube("ztape", [tuple(front(0, z, -0.03)) for z in (4.66, 4.2, 3.7, 3.2, 2.7, 2.2, 2.05)], 0.055, TAPE, "spine")
        for i in range(24):
            tooth("ztooth%d" % i, 0.03 if i % 2 else -0.03, 4.58 - 0.105 * i)
        zp = 4.66
    else:
        # GRRR!... then the zipper opens and the tiny leopard gecko inside pops out to wave: "Ciao!"
        c.pose("armL", ry=-115)
        c.pose("armR", ry=115)
        c.pose("head", rx=10, ry=-8)
        p0, n0 = front(0, 3.85), surf_n(0, 3.85)
        T = Vector((0, n0.z, -n0.y)).normalized()
        OW = Matrix.Translation(p0 - n0 * 0.12) @ Matrix((Vector((1, 0, 0)), T, n0)).transposed().to_4x4()
        c.ball("opening", (0.55, 0.72, 0.22), None, DARK, "spine", W=OW, seg=32, rings=16)
        for side in (1, -1):
            for k in range(11):
                th = (-75 + 15 * k) * D2R
                q = OW @ Vector((side * 0.55 * math.cos(th), 0.72 * math.sin(th), 0.0))
                tooth("ztooth%d_%d" % (side + 1, k), q.x, q.z, w=0.12, spin=th * side)
        c.tube("ztape", [tuple(front(0, z, -0.03)) for z in (3.2, 2.7, 2.25, 2.05)], 0.055, TAPE, "spine")
        for i in range(9):
            tooth("zlow%d" % i, 0.03 if i % 2 else -0.03, 3.08 - 0.105 * i)
        zp = 3.15
        # the gecko: yellow with brown spots, big happy eyes, a fat striped tail, one hand waving
        Gt = p0 + n0 * 0.2 - T * 0.1
        Gh = p0 + n0 * 0.42 + T * 0.45
        c.ball("gtorso", (0.3, 0.26, 0.38), tuple(Gt), GECKO, "spine", seg=24, rings=14)
        c.ball("gbelly", (0.2, 0.1, 0.27), tuple(Gt + Vector((0, -0.2, -0.02))), GBELLY, "spine", seg=18, rings=10)
        c.ball("ghead", (0.36, 0.32, 0.3), tuple(Gh), GECKO, "spine", seg=28, rings=16)
        c.ball("gsnout", (0.25, 0.2, 0.16), tuple(Gh + Vector((0, -0.2, -0.1))), GECKO, "spine", seg=20, rings=12)
        for s in (1, -1):
            c.eye("geye%d" % (s + 1), tuple(Gh + Vector((0.17 * s, -0.27, 0.07))), 0.13, "spine", yaw=25 * s, pupil=0.62, look=(0.0, 0.05))
            c.ball("gblush%d" % (s + 1), (0.06, 0.03, 0.04), tuple(Gh + Vector((0.24 * s, -0.31, -0.1))), M_BLUSH(), "spine", seg=10, rings=6)
        c.smile("gsmile", tuple(Gh + Vector((0, -0.4, -0.13))), 0.24, 0.06, 0.018, GSPOT, "spine")
        for i, d in enumerate(((0.3, -0.2, 0.9), (-0.4, 0.0, 0.85), (0.0, 0.3, 0.95), (0.75, 0.0, 0.6), (-0.75, -0.1, 0.5), (0.5, 0.5, 0.6))):
            p, n = on_ellipsoid(Gh, (0.36, 0.32, 0.3), d)
            c.ball("gspot%d" % i, 0.045, tuple(p), GSPOT, "spine", seg=10, rings=6)
        for i, d in enumerate(((0.7, -0.5, 0.3), (-0.65, -0.45, 0.4), (0.85, 0.1, -0.1), (-0.8, 0.2, 0.1))):
            p, n = on_ellipsoid(Gt, (0.3, 0.26, 0.38), d)
            c.ball("gtspot%d" % i, 0.04, tuple(p), GSPOT, "spine", seg=10, rings=6)
        hand = Gt + Vector((0.6, -0.15, 0.75))
        c.tube("gwave", [tuple(Gt + Vector((0.24, -0.05, 0.1))), tuple(Gt + Vector((0.5, -0.12, 0.42))), tuple(hand)], 0.055, GECKO, "spine")
        c.ball("ghand", 0.08, tuple(hand), GECKO, "spine", seg=12, rings=8)
        for k, off in enumerate(((-0.06, 0.0, 0.08), (-0.02, 0.0, 0.1), (0.03, 0.0, 0.1), (0.07, 0.0, 0.07))):
            c.ball("gfinger%d" % k, 0.032, tuple(hand + Vector(off)), GECKO, "spine", seg=8, rings=6)
        WAVE = mat("#FFFFFF", rough=0.4, emit=1.0)
        for k, r in enumerate((0.2, 0.3)):
            c.tube("gwaveline%d" % k, [tuple(hand + Vector((r * 0.7, -0.02, -r * 0.5))), tuple(hand + Vector((r, -0.02, 0.05))),
                                       tuple(hand + Vector((r * 0.7, -0.02, r * 0.6)))], 0.016, WAVE, "spine")
        rest = Gt + Vector((-0.5, -0.15, -0.18))
        c.tube("grest", [tuple(Gt + Vector((-0.24, -0.05, 0.05))), tuple(Gt + Vector((-0.42, -0.12, -0.08))), tuple(rest)], 0.05, GECKO, "spine")
        c.ball("grhand", 0.07, tuple(rest), GECKO, "spine", seg=12, rings=8)
        GT = [Gt + Vector((0.12, -0.05, -0.3)), Gt + Vector((0.36, -0.14, -0.52)), Gt + Vector((0.34, -0.2, -0.76)), Gt + Vector((0.18, -0.22, -0.86))]
        c.tube("gtail", [tuple(p) for p in GT], 0.13, GECKO, "spine", radii=[1.0, 1.05, 0.8, 0.4])
        for k, t in enumerate((0.3, 0.62)):
            seg_i = 1 if t < 0.5 else 2
            p = GT[seg_i].lerp(GT[seg_i + 1], 0.4)
            c.torus("gband%d" % k, 0.12 - 0.03 * k, 0.03, None, GSPOT, "spine", W=Matrix.Translation(p) @ facing(GT[seg_i + 1] - GT[seg_i]),
                    seg=18, rseg=6)
        for i, (off, s_) in enumerate((((1.05, -0.3, 0.5), 0.3), ((-0.95, -0.35, 0.85), 0.26), ((0.8, -0.4, -0.5), 0.22),
                                        ((-0.75, -0.5, 1.35), 0.24))):
            c.sparkle("gspark%d" % i, tuple(Gt + Vector(off)), s_, SPARK, "root", rot=(0, rng.uniform(0, 40), 20))
        if alive:   # the punchline, bigger: every gecko part (and its sparkles) scaled 1.55x about its body and moved
            # out of the opening, then a burst of glowing rays fanned behind its head in the card's picture plane
            bpy.context.view_layer.update()
            gpre = ("gtorso", "gbelly", "ghead", "gsnout", "geye", "gblush", "gsmile", "gspot", "gtspot", "gwave", "ghand",
                    "gfinger", "grest", "grhand", "gtail", "gband", "gspark")
            S = Matrix.Translation(Gt + n0 * 0.24) @ Matrix.Scale(1.55, 4) @ Matrix.Translation(-Gt)
            for o in [o for o in c.objs if o.name[len(c.cid) + 1:].startswith(gpre)]:
                o.matrix_world = S @ o.matrix_world
            bpy.context.view_layer.update()
            CAMD = Vector((0.4, -1.0, 0.22)).normalized()
            rgt = Vector((0, 0, 1)).cross(CAMD).normalized()
            upv = CAMD.cross(rgt).normalized()
            ctr = (S @ Gh) - CAMD * 0.3
            RAY = mat("#FFF1B8", rough=0.4, emit=2.2, emit_hex="#FFD24A", name="geco_ray")
            ny = -CAMD
            for k in range(14):
                a = 2 * math.pi * (k + 0.5) / 14
                d = rgt * math.cos(a) + upv * math.sin(a)
                W = Matrix((ny.cross(d).normalized(), ny, d)).transposed().to_4x4()
                W.translation = ctr + d * 0.66
                L = 0.95 if k % 2 == 0 else 0.6
                c.prism("ray%d" % k, [(-0.075, 0.0), (0.075, 0.0), (0.0, L)], 0.02, None, RAY, "root", W=W, bevel=0.0)
            glow = _glow_mat("aura_ciao", "#FFD86A", 2.0, [(0.0, 0.8), (0.5, 0.35), (0.85, 0.05), (1.0, 0.0)])
            gob = _glow_disc(c, "aura_ciao", glow, Matrix.Translation(ctr - CAMD * 0.05) @ facing(CAMD) @
                             Matrix.Diagonal((1.6, 1.6, 1.0, 1.0)))
            gob.visible_diffuse = False
    pz, pn = front(0, zp), surf_n(0, zp)
    ZW = Matrix.Translation(pz + pn * 0.06) @ facing(pn)
    c.box("zslider", (0.2, 0.18, 0.08), None, GOLD, "spine", W=ZW, bevel=0.03)
    c.box("zpull", (0.11, 0.3, 0.035), None, GOLD, "spine",
          W=ZW @ Matrix.Translation(Vector((0, -0.2, 0.05))) @ Euler((-25 * D2R, 0, 0)).to_matrix().to_4x4(), bevel=0.015)
    return {"rarity": "LEGENDARY", "name": "Grr Grr Geco", "gag": "GRRR!", "cam": (0.4, -1.0, 0.22), "exposure": 0.3}


# ================================================================ wave 4 (D-057): jokes that land at first sight

def lathe(c, name, profile, material, parent="root", W=None, seg=32, cap_bottom=True, cap_top=False, solid=0.0, warp=None):
    """Revolve a (radius, z) profile round local Z: cups, buckets, bottles. Open at the top unless cap_top.
    warp(r, z, angle) -> r bends the radius per vertex (a crumpled cup)."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        ring = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            rr = warp(r, z, a) if warp else r
            ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), z)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
    if cap_bottom:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = c._mesh(name, bm, material, smooth=warp is None)   # a crumpled cup keeps its creases
    if solid > 0:
        md = ob.modifiers.new("Solidify", "SOLIDIFY")
        md.thickness = solid
        md.offset = -1.0
    return c._place(ob, W if W is not None else Matrix.Identity(4), parent)


def membrane(c, name, pts, material, parent="root", thick=0.04):
    """A thin skin stretched over a 3D outline (a bat's wing): one ear-clipped n-gon with a little thickness."""
    bm = bmesh.new()
    vs = [bm.verts.new(tuple(p)) for p in pts]
    f = bm.faces.new(vs)
    bmesh.ops.triangulate(bm, faces=[f], quad_method="BEAUTY", ngon_method="EAR_CLIP")
    ob = c._mesh(name, bm, material)
    md = ob.modifiers.new("Solidify", "SOLIDIFY")
    md.thickness = thick
    md.offset = 0.0
    return c._place(ob, Matrix.Identity(4), parent)


def holed_disc(c, name, R, thick, holes, material, parent, W, seg=72):
    """A flat disc (axis = local Z) with round holes cut by a Boolean: holes = [(x, y, r), ...] in its plane.
    The cutter is hidden from render, parented to the disc and left out of c.objs, so it is never measured."""
    ob = c.cyl(name, R, thick, None, material, parent, seg=seg, bevel=0.025, W=W)
    bm = bmesh.new()
    for x, y, r in holes:
        g = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=40, radius1=r, radius2=r, depth=thick * 6)
        bmesh.ops.translate(bm, verts=g["verts"], vec=(x, y, 0.0))
    me = bpy.data.meshes.new("%s_%s_cutter" % (c.cid, name))
    bm.to_mesh(me)
    bm.free()
    cut = bpy.data.objects.new("%s_%s_cutter" % (c.cid, name), me)
    c.coll.objects.link(cut)
    cut.parent = ob
    cut.matrix_parent_inverse = Matrix.Identity(4)
    cut.matrix_basis = Matrix.Identity(4)
    cut.hide_render = True
    cut.display_type = "WIRE"
    md = ob.modifiers.new("Holes", "BOOLEAN")
    md.operation = "DIFFERENCE"
    md.object = cut
    try:
        md.solver = "EXACT"
    except Exception:
        pass
    return ob


def box_batch(c, name, items, material, parent="root"):
    """Many small plain boxes in one mesh (film panels, sprocket holes): items = [(W, (sx, sy, sz)), ...]."""
    bm = bmesh.new()
    for W, (sx, sy, sz) in items:
        bmesh.ops.create_cube(bm, size=1.0, matrix=W @ Matrix.Diagonal((sx, sy, sz, 1.0)))
    ob = c._mesh(name, bm, material, smooth=False)
    return c._place(ob, Matrix.Identity(4), parent)


def frame_zx(z, x):
    """Rotation whose local Z looks along z and whose local X lies along x (squared off)."""
    z = Vector(z).normalized()
    x = Vector(x)
    x = (x - z * x.dot(z)).normalized()
    return Matrix((x, z.cross(x), z)).transposed().to_4x4()


def music_note(c, name, center, s, material, parent="root", rot=(0, 0, 0)):
    """An eighth note (a whistle), drawn facing -Y before `rot`."""
    F = c.M(center, rot)
    c.ball(name + "_head", (s * 0.2, s * 0.09, s * 0.14), None, material, parent, W=F @ c.M((0, 0, 0), (0, -24, 0)),
           seg=16, rings=10)
    c.box(name + "_stem", (s * 0.055, s * 0.055, s * 0.8), None, material, parent, W=F @ c.M((s * 0.17, 0, s * 0.4)),
          bevel=s * 0.02, segs=1)
    flag = [(s * 0.17, 0, s * 0.78), (s * 0.33, 0, s * 0.62), (s * 0.36, 0, s * 0.42), (s * 0.27, 0, s * 0.3)]
    c.tube(name + "_flag", [tuple(F @ Vector(p)) for p in flag], s * 0.055, material, parent, radii=[1.0, 0.9, 0.7, 0.4])


def snowflake(c, name, center, s, material, parent="root", rot=(0, 0, 0)):
    """A six-armed flake in the XZ plane (faces -Y before `rot`): three crossed bars, a V of twigs on each arm."""
    F = c.M(center, rot)
    for k in range(3):
        R = F @ Matrix.Rotation(k * math.pi / 3, 4, "Y")
        c.box("%s_bar%d" % (name, k), (s * 2.0, s * 0.14, s * 0.14), None, material, parent, W=R, bevel=s * 0.05, segs=1)
        for e in (1, -1):
            for t in (1, -1):
                c.box("%s_tw%d%d%d" % (name, k, e + 1, t + 1), (s * 0.46, s * 0.11, s * 0.11), None, material, parent,
                      W=R @ Matrix.Translation(Vector((e * s * 0.55, 0, 0))) @ Matrix.Rotation(t * e * 0.8, 4, "Y")
                      @ Matrix.Translation(Vector((e * s * 0.2, 0, 0))), bevel=s * 0.04, segs=1)


def ice_crystal(c, name, base, d, length, r, material, parent):
    """A six-sided ice spike growing out of `base` along d."""
    d = Vector(d).normalized()
    W = Matrix.Translation(Vector(base) + d * (length * 0.35)) @ facing(d)
    c.cyl(name, r, length * 0.7, None, material, parent, seg=6, bevel=0.0, W=W)
    c.cyl(name + "_tip", r, length * 0.3, None, material, parent, r2=0.0, seg=6, bevel=0.0,
          W=W @ Matrix.Translation(Vector((0, 0, length * 0.5))))


def icicle(c, name, top, length, r, material, parent):
    """A drip of ice hanging from `top`, point down."""
    c.cyl(name, 0.004, length, (top[0], top[1], top[2] - length / 2), material, parent, r2=r, seg=8, bevel=0.0)


# ---------------------------------------------------------------- Fiù Fiù Canguro (Rare)

def build_canguro(c, hero=False):
    """Red kangaroo that sneaks its own snacks into the cinema: its pouch is the smuggler's stash. Served, the snack
    goes into the pouch with everything else while it whistles at the ceiling (FIÙ!)... and a hot dog pops back out."""
    skeleton(c, hips=(0, 0.15, 1.5), spine=(0, 0.05, 2.3), neck=(0, -0.1, 3.7), head=(0, -0.3, 4.3),
             mouth=(0, -1.15, 4.0), arm=(0.56, -0.1, 3.35), leg=(0.58, 0.1, 1.2), tail=(0, 0.85, 1.3))
    FUR = mat("#C2653B", rough=0.75, sheen=0.6)
    FURD = mat("#95492A", rough=0.75, sheen=0.6)
    CREAM = mat("#F7E5CA", rough=0.75, sheen=0.5)
    DARK = mat("#4A2C22", rough=0.6, sheen=0.3)
    PINK = mat("#F2AE9E", rough=0.6, sheen=0.3)
    NOSE = mat("#2B1B17", rough=0.25, coat=0.8)
    INSIDE = mat("#5E3524", rough=0.9)
    BREAD = mat("#D99549", rough=0.7, sheen=0.3)
    BREADL = mat("#F3D49A", rough=0.75)
    CHEESE = mat("#FFC93C", rough=0.45, coat=0.3)
    CRUST = mat("#D7893A", rough=0.7)
    PEPP = mat("#C8352C", rough=0.5, coat=0.3)
    MELON = mat("#FF4D5E", rough=0.4, coat=0.4)
    RIND = mat("#3FA34D", rough=0.5, coat=0.3)
    RINDW = mat("#E9F7D9", rough=0.6)
    SEED = mat("#1E1A1C", rough=0.3, coat=0.6)
    BOTTLE = mat("#2FB463", rough=0.12, coat=1.0)
    LABEL = mat("#FFFFFF", rough=0.5)
    CAP = mat("#E8213C", rough=0.35, coat=0.5)
    NACHO = mat("#F4B63F", rough=0.6)
    WRAP = mat("#7A3FC0", rough=0.35, coat=0.6)
    GOLDW = mat("#F2C14E", rough=0.3, metal=0.6)
    BUN = mat("#E3A75F", rough=0.65, sheen=0.3)
    SAUS = mat("#C4472B", rough=0.4, coat=0.4)
    MUST = mat("#FFD23F", rough=0.4, coat=0.3)
    NOTE = mat("#2E2650", rough=0.35, coat=0.5)
    # body: big haunches low down, a narrower chest, a cream front
    c.ball("hipsbody", (0.88, 0.85, 0.95), (0, 0.25, 1.6), FUR, "hips", seg=32, rings=18)
    c.ball("belly", (0.6, 0.4, 0.8), (0, -0.4, 2.0), CREAM, "hips", seg=28, rings=16)
    c.ball("chest", (0.64, 0.56, 0.88), (0, 0.02, 2.95), FUR, "spine", rot=(-6, 0, 0), seg=28, rings=16)
    c.ball("chestfront", (0.46, 0.3, 0.7), (0, -0.4, 2.98), CREAM, "spine", rot=(-6, 0, 0), seg=24, rings=14)
    c.ball("neck", (0.34, 0.34, 0.45), (0, -0.12, 3.7), FUR, "neck", seg=20, rings=12)
    for s, n in ((1, "L"), (-1, "R")):
        # a kangaroo's drumstick haunch nearly sits on its long flat foot; the shin only peeks out behind
        c.ball("thigh" + n, (0.54, 0.95, 0.8), (0.6 * s, 0.08, 0.98), FUR, "leg" + n, rot=(-20, 0, 0), seg=28, rings=16)
        c.tube("shin" + n, [(0.58 * s, -0.3, 0.5), (0.56 * s, 0.22, 0.3), (0.55 * s, 0.52, 0.18)], 0.17, FUR, "leg" + n)
        c.ball("foot" + n, (0.25, 0.9, 0.15), (0.55 * s, -0.32, 0.15), FURD, "leg" + n, seg=20, rings=10)
        for k in (-1, 1):
            c.ball("toe%s%d" % (n, k + 1), (0.08, 0.13, 0.065), (0.55 * s + k * 0.09, -1.18, 0.11), DARK, "leg" + n,
                   seg=10, rings=6)
    # the thick tail sweeps out to its left (toward the 3/4 camera) so it shows beside the leg
    c.tube("tail", [(0.1, 0.8, 1.3), (0.6, 1.35, 0.75), (1.1, 1.85, 0.32), (1.42, 2.2, 0.17)], 0.38, FURD, "tail",
           radii=[1.0, 0.82, 0.55, 0.28])
    # head: long snout, tall ears with dark tips
    c.ball("head", (0.44, 0.48, 0.42), (0, -0.3, 4.32), FUR, "head", seg=28, rings=16)
    c.ball("snout", (0.27, 0.48, 0.26), (0, -0.76, 4.2), FUR, "head", rot=(8, 0, 0), seg=24, rings=14)
    c.ball("muzzle", (0.22, 0.3, 0.17), (0, -0.96, 4.07), CREAM, "head", rot=(8, 0, 0), seg=20, rings=12)
    c.ball("nose", (0.13, 0.09, 0.08), (0, -1.2, 4.26), NOSE, "head", seg=16, rings=10)
    for s, n in ((1, "L"), (-1, "R")):
        We = c.M((0.27 * s, -0.12, 5.0), (-8, 14 * s, 10 * s))
        c.ball("ear" + n, (0.18, 0.08, 0.5), None, FUR, "head", W=We, seg=20, rings=12)
        c.ball("earin" + n, (0.11, 0.04, 0.36), None, PINK, "head", W=We @ c.M((0, -0.05, -0.02)), seg=16, rings=10)
        c.ball("eartip" + n, (0.1, 0.06, 0.14), None, DARK, "head", W=We @ c.M((0, 0.0, 0.39)), seg=12, rings=8)
        if hero:   # shifty: half-shut lids, eyes sliding away from you
            c.eye("eye" + n, (0.22 * s, -0.62, 4.5), 0.16, "head", yaw=20 * s, pupil=0.56, look=(-0.95, 0.05),
                  lid=0.42, lid_mat=FUR)
            c.brow("brow" + n, (0.22 * s, -0.68, 4.75), 0.22, 6 * s, 0.045, DARK, "head", yaw=20 * s)
        else:
            c.eye("eye" + n, (0.22 * s, -0.62, 4.5), 0.16, "head", yaw=20 * s, pupil=0.62, look=(0.05, -0.05))
            c.brow("brow" + n, (0.22 * s, -0.68, 4.72), 0.2, 4 * s, 0.04, DARK, "head", yaw=20 * s)
    if hero:   # lips pursed in a whistle, cheeks puffed: nothing to see here
        c.ball("pucker", (0.085, 0.07, 0.075), (0, -1.16, 3.97), PINK, "mouth", seg=16, rings=10)
        c.ball("puckerhole", (0.04, 0.03, 0.04), (0, -1.225, 3.97), M_MOUTH(), "mouth", seg=12, rings=8)
        for s in (1, -1):
            c.ball("cheek%d" % (s + 1), (0.15, 0.13, 0.12), (0.2 * s, -0.93, 4.02), FUR, "head", seg=16, rings=10)
        # the whistle floats up to the left, where it is looking
        music_note(c, "note1", (-0.55, -1.5, 4.45), 0.42, NOTE, "head", rot=(0, -14, 24))
        music_note(c, "note2", (-0.98, -1.32, 5.02), 0.55, NOTE, "head", rot=(0, 12, 24))
    else:
        c.smile("smile", (0, -1.13, 4.0), 0.2, 0.05, 0.022, M_PUPIL(), "mouth")
    for s, n in ((1, "L"), (-1, "R")):
        if hero:   # paws clasped behind its back, elbows out
            c.tube("arm" + n, [(0.55 * s, -0.1, 3.35), (0.98 * s, 0.05, 2.95), (0.55 * s, 0.5, 2.62)], 0.13, FUR,
                   "arm" + n, radii=[1.0, 0.95, 0.8])
            c.ball("paw" + n, 0.13, (0.42 * s, 0.6, 2.58), DARK, "arm" + n, seg=12, rings=8)
        else:      # short arms, paws curled at its chest
            c.tube("arm" + n, [(0.55 * s, -0.12, 3.35), (0.72 * s, -0.42, 3.02), (0.46 * s, -0.66, 2.92)], 0.13, FUR,
                   "arm" + n, radii=[1.0, 0.9, 0.8])
            c.ball("paw" + n, 0.13, (0.42 * s, -0.7, 2.92), DARK, "arm" + n, seg=12, rings=8)
    # the pouch: a smuggler's stash, stuffed to the brim
    # a wide, soft bulge in its cream belly (not a round pot): a dark slit and a sagging front lip, no rim behind
    PR = (0.78, 0.3, 0.56) if hero else (0.64, 0.28, 0.5)
    PC = (0, -0.46, 1.88)
    c.ball("pouch", PR, PC, CREAM, "hips", seg=28, rings=16)
    O, on = on_ellipsoid(PC, PR, (0, -0.45, 0.9))
    ox, oy = PR[0] * 0.76, PR[1] * 0.62
    OW = Matrix.Translation(O - on * 0.03) @ facing(on)
    c.ball("pouchin", (ox, oy, 0.05), None, INSIDE, "hips", W=OW, seg=24, rings=8)
    lip = [OW @ Vector((ox * 1.03 * math.cos(math.radians(a)), oy * 1.08 * math.sin(math.radians(a)),
                        0.035 - 0.05 * math.sin(math.radians(a)) ** 2)) for a in range(180, 361, 15)]
    c.tube("pouchlip", [tuple(p) for p in lip], 0.05, CREAM, "hips", radii=[0.4] + [1.0] * (len(lip) - 2) + [0.4])

    def at(dx, dy, dz):
        return O + Vector((dx, dy, dz))
    # a baguette...
    p0, p2 = at(0.22, 0.1, -0.2), (at(0.62, -0.23, 1.2) if hero else at(0.45, -0.15, 0.9))
    p1 = p0.lerp(p2, 0.5) + Vector((0.03, -0.03, 0.0))
    c.tube("baguette", [tuple(p0), tuple(p1), tuple(p2)], 0.13, BREAD, "hips", radii=[1.0, 1.0, 0.72])
    d = (p2 - p0).normalized()
    camd = Vector((0.45, -1.0, 0.3)).normalized()
    nb = (camd - d * camd.dot(d)).normalized()
    for k, t in enumerate((0.48, 0.66, 0.84)):
        q = p0.lerp(p2, t) + nb * (0.12 * (1.0 - 0.25 * t))
        c.box("slash%d" % k, (0.17, 0.04, 0.035), None, BREADL, "hips",
              W=Matrix.Translation(q) @ frame_zx(nb, d) @ Matrix.Rotation(math.radians(55), 4, "Z"), bevel=0.012, segs=1)
    # ...a big bottle of soda...
    Wb = Matrix.Translation(at(0.02, 0.1, -0.3)) @ facing((0.06, 0.22, 1.0))
    L = 1.18 if hero else 0.95
    lathe(c, "bottle", [(0.15, 0.0), (0.16, 0.05), (0.16, 0.56 * L), (0.12, 0.68 * L), (0.065, 0.8 * L), (0.06, 0.9 * L)],
          BOTTLE, "hips", W=Wb, seg=24, cap_bottom=True, cap_top=True)
    c.cyl("bottlecap", 0.07, 0.1, None, CAP, "hips", seg=16, bevel=0.015, W=Wb @ Matrix.Translation(Vector((0, 0, 0.94 * L))))
    c.cyl("bottlelabel", 0.165, 0.22, None, LABEL, "hips", seg=24, bevel=0.0, W=Wb @ Matrix.Translation(Vector((0, 0, 0.3 * L))))
    # ...a slice of pizza...
    Wp = Matrix.Translation(at(-0.4, -0.14, 0.43)) @ Euler((0, -24 * D2R, 26 * D2R)).to_matrix().to_4x4()
    c.prism("pizza", [(0, -0.46), (0.34, 0.4), (-0.34, 0.4)], 0.07, None, CHEESE, "hips", W=Wp, bevel=0.02)
    c.tube("pizzacrust", [tuple(Wp @ Vector(p)) for p in ((-0.38, 0.0, 0.42), (0.0, 0.0, 0.5), (0.38, 0.0, 0.42))], 0.085,
           CRUST, "hips")
    for k, (x, z) in enumerate(((-0.11, 0.2), (0.13, 0.22), (0.0, -0.06))):
        c.cyl("pepp%d" % k, 0.085, 0.03, None, PEPP, "hips", seg=16, bevel=0.01, W=Wp @ c.M((x, -0.045, z), (90, 0, 0)))
    if hero:
        # ...a watermelon wedge, a candy bar, and on top the nachos you just served
        Wm = Matrix.Translation(at(0.04, -0.26, 0.31)) @ Euler((-10 * D2R, 14 * D2R, 24 * D2R)).to_matrix().to_4x4()
        pts = [(0.0, -0.32)] + [(0.6 * math.cos(math.radians(a)), -0.32 + 0.6 * math.sin(math.radians(a))) for a in range(50, 131, 10)]
        c.prism("melon", pts, 0.12, None, MELON, "hips", W=Wm, bevel=0.02)
        arc = [Wm @ Vector((0.64 * math.cos(math.radians(a)), 0.0, -0.32 + 0.64 * math.sin(math.radians(a)))) for a in range(46, 135, 11)]
        c.tube("rind", [tuple(p) for p in arc], 0.07, RIND, "hips")
        arc2 = [Wm @ Vector((0.57 * math.cos(math.radians(a)), -0.04, -0.32 + 0.57 * math.sin(math.radians(a)))) for a in range(52, 129, 12)]
        c.tube("rindw", [tuple(p) for p in arc2], 0.025, RINDW, "hips")
        for k, (x, z) in enumerate(((-0.12, 0.05), (0.1, 0.0), (-0.02, -0.12), (0.2, 0.14), (-0.22, 0.16))):
            c.ball("seed%d" % k, (0.03, 0.015, 0.045), None, SEED, "hips", W=Wm @ c.M((x, -0.065, z), (0, 20 * k, 0)), seg=10, rings=6)
        CW = Matrix.Translation(at(0.36, -0.14, 0.19)) @ Euler((0, -42 * D2R, 24 * D2R)).to_matrix().to_4x4()
        c.box("candy", (0.42, 0.1, 0.18), None, WRAP, "hips", W=CW, bevel=0.03)
        c.box("candyband", (0.09, 0.11, 0.19), None, GOLDW, "hips", W=CW @ c.M((0.05, 0, 0)), bevel=0.02)
        for k, (off, r) in enumerate((((0.12, -0.18, 0.17), (12, 18, 30)), ((0.26, -0.08, 0.15), (-15, -28, 10)),
                                      ((0.02, -0.12, 0.11), (6, 52, -18)))):
            c.prism("nacho%d" % k, [(0, -0.17), (0.16, 0.12), (-0.16, 0.12)], 0.03, tuple(at(*off)), NACHO, "hips", rot=r,
                    bevel=0.01)
        c.ball("cheese", (0.11, 0.08, 0.05), tuple(at(0.14, -0.18, 0.07)), CHEESE, "hips", seg=14, rings=8)
        # ...and a hot dog that will not stay in: it pops back out, high and to the right
        HC = Vector((1.22, -1.3, 4.38))
        HWm = Matrix.Translation(HC) @ Euler((0, -42 * D2R, 24 * D2R)).to_matrix().to_4x4()
        P0 = at(0.32, -0.12, 0.25)
        for k in range(7):   # a dotted flight path that starts at the pouch, like a comic: up and out to the side
            t = 0.07 + 0.11 * k
            q = P0.lerp(HC, t) + Vector((0.6, -0.25, 0.15)) * math.sin(math.pi * t)
            c.ball("hop%d" % k, 0.035 + 0.025 * t, tuple(q), NOTE, "root", seg=10, rings=6)
        for k, (a, b) in enumerate((((0.5, -0.98, 2.95), (0.68, -1.04, 3.06)), ((0.5, -1.02, 2.8), (0.7, -1.1, 2.78)))):
            c.tube("pop%d" % k, [a, tuple(Vector(a).lerp(Vector(b), 0.5)), b], 0.03, NOTE, "root", radii=[0.3, 1.0, 0.3])
        c.ball("bun", (0.42, 0.17, 0.13), None, BUN, "root", W=HWm @ c.M((0, 0, -0.04)), seg=20, rings=12)
        for s in (1, -1):
            c.ball("bunlip%d" % (s + 1), (0.4, 0.06, 0.09), None, BUN, "root", W=HWm @ c.M((0, 0.11 * s, 0.05)), seg=18, rings=10)
        c.ball("sausage", (0.5, 0.09, 0.09), None, SAUS, "root", W=HWm @ c.M((0, 0, 0.07)), seg=18, rings=10)
        zz = [HWm @ Vector((-0.34 + 0.085 * i, 0.05 * (1 if i % 2 else -1), 0.155)) for i in range(9)]
        c.tube("mustard", [tuple(p) for p in zz], 0.024, MUST, "root", order=2)
        for k, off in enumerate(((-0.35, 0.02, -0.28), (0.42, -0.05, -0.2), (-0.1, 0.0, -0.42))):
            c.ball("crumb%d" % k, 0.035 + 0.01 * k, tuple(HC + Vector(off)), BUN, "root", seg=8, rings=6)
    c.scale_pivot("head", 1.2)    # a bigger head so the shifty face reads on a small card
    return {"rarity": "RARE", "name": "Fiù Fiù Canguro", "gag": "FIÙ!", "cam": (0.45, -1.0, 0.25), "exposure": 0.45}


# ---------------------------------------------------------------- Squit Squit Criceto (Rare)

def build_criceto(c, hero=False):
    """Golden hamster whose wheel is a film reel: its running turns the film. One snack, full power: it sprints so
    hard the reel flings it round (SQUIT!) and it ends up upside down at the top, cheeks stuffed."""
    WC = Vector((0, 0, 2.62))     # wheel centre; the reel's axis runs along Y, so the camera sees its face
    RT = 2.15                     # inner radius of the film tread
    HW = 0.72                     # half width of the tread
    z0 = WC.z - RT + 0.02         # the hamster's feet on the tread
    HS = 1.3                      # the hamster is drawn at 1/1.3 and scaled up about its feet to fill the wheel
    c.pivot("ham", tuple(WC), "root")      # the whole hamster rides round the wheel on this pivot
    c.pivot("hamsize", (0, 0, z0), "ham")
    c.pivot("hips", (0, -0.02, z0 + 0.55), "hamsize")
    c.pivot("spine", (0, -0.02, z0 + 0.9), "hips")
    c.pivot("neck", (0, -0.1, z0 + 1.3), "spine")
    c.pivot("head", (0, -0.12, z0 + 1.5), "neck")
    c.pivot("mouth", (0, -0.66, z0 + 1.25), "head")
    for s, n in ((1, "L"), (-1, "R")):
        c.pivot("arm" + n, (0.5 * s, -0.3, z0 + 1.0), "spine")
        c.pivot("leg" + n, (0.33 * s, -0.1, z0 + 0.3), "hips")
    c.pivot("tail", (0, 0.62, z0 + 0.35), "hips")
    FUR = mat("#E0A15A", rough=0.75, sheen=0.7)
    FURD = mat("#B97A3D", rough=0.75, sheen=0.7)
    CREAM = mat("#FFF1DC", rough=0.75, sheen=0.6)
    CHEEK = mat("#F6CF94", rough=0.75, sheen=0.7)
    PINK = mat("#F7A8B8", rough=0.55, sheen=0.3)
    TOOTH = mat("#FFFDF5", rough=0.3, coat=0.5)
    WHISK = mat("#FFFFFF", rough=0.4)
    SILVER = mat("#CDD3DC", rough=0.28, metal=0.85, coat=0.3)
    DARKM = mat("#3A3D46", rough=0.35, metal=0.6)
    FILMB = mat("#2A2633", rough=0.35, coat=0.5)
    FRAMEW = mat("#E8B46A", rough=0.35, coat=0.4, emit=0.25)
    HOLEW = mat("#EEE9F5", rough=0.4)
    INK = mat("#2E2650", rough=0.4, coat=0.4)
    rng = random.Random(77)
    ROTX = Matrix.Rotation(math.radians(90), 4, "X")   # local Z -> world -Y, local Y -> world Z
    # the reel: a silver back plate with the classic round cut-outs, a hub, and a front rim
    holes = []
    for k in range(3):
        a = math.radians(90 + 120 * k)
        holes.append((1.3 * math.cos(a), 1.3 * math.sin(a), 0.66))
        b = math.radians(30 + 120 * k)
        holes.append((1.78 * math.cos(b), 1.78 * math.sin(b), 0.2))
    holed_disc(c, "reelplate", RT + 0.27, 0.09, holes, SILVER, "root", Matrix.Translation(WC + Vector((0, HW + 0.06, 0))) @ ROTX)
    c.cyl("hub", 0.42, 0.3, None, SILVER, "root", seg=32, bevel=0.04, W=Matrix.Translation(WC + Vector((0, HW - 0.1, 0))) @ ROTX)
    c.cyl("hubcap", 0.2, 0.42, None, DARKM, "root", seg=24, bevel=0.03, W=Matrix.Translation(WC + Vector((0, HW - 0.12, 0))) @ ROTX)
    c.torus("rimF", RT + 0.07, 0.07, None, SILVER, "root", W=Matrix.Translation(WC + Vector((0, -HW, 0))) @ ROTX, seg=72, rseg=10)
    # the tread the hamster runs on IS the film: dark panels, lit frames, sprocket holes on both edges
    N = 44
    Rm = RT + 0.03
    L = 2 * math.pi * Rm / N - 0.014
    film, frames, sprockets = [], [], []
    for i in range(N):
        a = 2 * math.pi * (i + 0.5) / N
        rad = Vector((math.cos(a), 0, math.sin(a)))
        tan = Vector((-math.sin(a), 0, math.cos(a)))
        W = Matrix.Translation(WC + rad * Rm) @ Matrix((tan, rad.cross(tan), rad)).transposed().to_4x4()
        film.append((W, (L, 2 * HW, 0.06)))
        frames.append((W, (L * 0.64, 2 * HW * 0.6, 0.074)))
        for e in (1, -1):
            sprockets.append((W @ Matrix.Translation(Vector((0, e * (HW - 0.13), 0))), (L * 0.36, 0.11, 0.08)))
    box_batch(c, "film", film, FILMB, "root")
    box_batch(c, "frames", frames, FRAMEW, "root")
    box_batch(c, "sprockets", sprockets, HOLEW, "root")
    # a plain wheel stand behind it
    top = WC + Vector((0, HW + 0.5, 0))
    for s in (1, -1):
        foot = Vector((1.45 * s, HW + 0.5, 0.12))
        c.tube("standleg%d" % (s + 1), [tuple(top), tuple(top.lerp(foot, 0.5) + Vector((0.08 * s, 0, 0))), tuple(foot)], 0.1,
               SILVER, "root")
        c.ball("standfoot%d" % (s + 1), (0.24, 0.32, 0.1), (1.45 * s, HW + 0.5, 0.1), DARKM, "root", seg=16, rings=8)
    c.tube("standbar", [(1.0, HW + 0.5, 0.85), (0.0, HW + 0.5, 0.85), (-1.0, HW + 0.5, 0.85)], 0.06, SILVER, "root")
    c.cyl("axle", 0.12, 0.5, None, SILVER, "root", seg=16, bevel=0.02, W=Matrix.Translation(WC + Vector((0, HW + 0.32, 0))) @ ROTX)
    # the hamster, built standing at the bottom of the wheel and facing you
    c.ball("body", (0.78, 0.68, 0.72), (0, 0.0, z0 + 0.72), FUR, "spine", seg=32, rings=18)
    c.ball("belly", (0.56, 0.4, 0.56), (0, -0.36, z0 + 0.66), CREAM, "spine", seg=24, rings=14)
    c.ball("saddle", (0.5, 0.45, 0.5), (0, 0.32, z0 + 0.98), FURD, "spine", seg=20, rings=12)
    c.ball("head", (0.6, 0.54, 0.5), (0, -0.14, z0 + 1.48), FUR, "head", seg=32, rings=18)
    CK = 0.42 if hero else 0.34    # cheeks: stuffed with the snack
    for s, n in ((1, "L"), (-1, "R")):
        c.ball("cheek" + n, (CK, CK * 0.88, CK * 0.82), (0.44 * s, -0.36, z0 + 1.3), CHEEK, "head", seg=24, rings=14)
        Wear = c.M((0.38 * s, -0.04, z0 + 1.9), (72, 0, 18 * s))
        c.cyl("ear" + n, 0.19, 0.07, None, FUR, "head", seg=20, bevel=0.025, W=Wear)
        c.cyl("earin" + n, 0.13, 0.04, None, PINK, "head", seg=18, bevel=0.01, W=Wear @ c.M((0, 0, 0.03)))
        if hero:   # flung round and round: dizzy spiral eyes
            spiral_eye(c, "eye" + n, (0.25 * s, -0.6, z0 + 1.6), 0.19, "head", turns=2.2, spin=s, yaw=18 * s)
        else:
            c.eye("eye" + n, (0.24 * s, -0.58, z0 + 1.58), 0.13, "head", yaw=18 * s, pupil=0.8, look=(0.0, 0.1))
        for k, dz in enumerate((0.06, 0.0, -0.06)):
            b = Vector((0.18 * s, -0.7, z0 + 1.36 + dz * 0.5))
            e = b + Vector((0.5 * s, -0.05, dz * 1.5))
            c.tube("whisk%s%d" % (n, k), [tuple(b), tuple(b.lerp(e, 0.5) + Vector((0, -0.03, 0.02))), tuple(e)], 0.01, WHISK,
                   "head", radii=[1.0, 0.8, 0.3])
    c.ball("muzzle", (0.25, 0.18, 0.17), (0, -0.6, z0 + 1.34), CREAM, "head", seg=20, rings=12)
    c.ball("nose", (0.075, 0.05, 0.05), (0, -0.77, z0 + 1.43), PINK, "head", seg=12, rings=8)
    if hero:   # mouth wide open in the wind, tongue flapping
        c.ball("mouthO", (0.13, 0.06, 0.12), (0, -0.74, z0 + 1.18), M_MOUTH(), "mouth", seg=16, rings=10)
        c.tube("tongue", [(0.0, -0.78, z0 + 1.12), (0.12, -0.86, z0 + 1.0), (0.26, -0.84, z0 + 0.95)], 0.05, M_TONGUE(),
               "mouth", radii=[1.0, 1.0, 0.7])
        for k in (-1, 1):
            c.box("tooth%d" % (k + 1), (0.06, 0.03, 0.09), (0.035 * k, -0.78, z0 + 1.25), TOOTH, "mouth", bevel=0.015, segs=2)
    else:
        for k in (-1, 1):
            c.box("tooth%d" % (k + 1), (0.06, 0.03, 0.09), (0.035 * k, -0.76, z0 + 1.2), TOOTH, "mouth", bevel=0.015, segs=2)
        c.smile("smile", (0, -0.76, z0 + 1.28), 0.2, 0.04, 0.018, M_PUPIL(), "mouth")
    for s, n in ((1, "L"), (-1, "R")):
        if hero:   # arms flung out
            c.tube("arm" + n, [(0.5 * s, -0.3, z0 + 1.0), (0.82 * s, -0.36, z0 + 0.82), (1.05 * s, -0.4, z0 + 0.55)], 0.085, FUR,
                   "arm" + n)
            c.ball("paw" + n, 0.085, (1.08 * s, -0.42, z0 + 0.5), PINK, "arm" + n, seg=12, rings=8)
        else:      # hugging a popcorn kernel
            c.tube("arm" + n, [(0.5 * s, -0.3, z0 + 1.0), (0.42 * s, -0.55, z0 + 0.85), (0.16 * s, -0.68, z0 + 0.95)], 0.085, FUR,
                   "arm" + n)
            c.ball("paw" + n, 0.085, (0.13 * s, -0.72, z0 + 0.96), PINK, "arm" + n, seg=12, rings=8)
        c.ball("leg" + n, (0.22, 0.24, 0.2), (0.36 * s, -0.12, z0 + 0.2), FUR, "leg" + n, seg=14, rings=8)
        c.ball("foot" + n, (0.15, 0.24, 0.07), (0.33 * s, -0.3, z0 + 0.05), PINK, "leg" + n, seg=14, rings=8)
    c.ball("tailnub", 0.09, (0, 0.66, z0 + 0.4), FUR, "tail", seg=10, rings=6)
    c.scale_pivot("hamsize", HS)
    HY = -0.15                     # and nudged forward, clear of the reel's hub
    c.move_pivot("hamsize", dy=HY)
    if not hero:
        c.popcorn("kernel", (0, -0.86, z0 + 1.0), 0.24, "spine", rng)
    else:
        # "SQUIT!": the reel flings it round; it hangs upside down at the top, a little past the middle
        c.pose("ham", ry=-168)

        def onwheel(p):
            """Where a point of the standing (unscaled) hamster ends up after the scale and the fling."""
            feet = Vector((0, 0, z0))
            q = feet + (Vector(p) - feet) * HS + Vector((0, HY, 0)) - WC
            t = math.radians(-168)
            return WC + Vector((q.x * math.cos(t) + q.z * math.sin(t), q.y, -q.x * math.sin(t) + q.z * math.cos(t)))
        for k, (a0, a1) in enumerate(((200, 252), (296, 344), (22, 62), (112, 150))):   # the reel spinning
            speed_arc(c, "spin%d" % k, tuple(WC + Vector((0, -HW - 0.2, 0))), RT + 0.52, a0, a1, 0.05, INK, "root")
        for k, R in enumerate((1.95, 1.7, 1.45)):   # motion lines trailing behind it
            speed_arc(c, "trail%d" % k, tuple(WC + Vector((0, -0.55, 0))), R, 118 + 6 * k, 146 + 4 * k, 0.03, INK, "root")
        DROP = mat("#9ED8FF", rough=0.06, coat=1.0)
        for k, (off, r) in enumerate((((-0.55, -0.45, 0.1), (0, 30, 0)), ((0.6, -0.5, -0.05), (0, -35, 0)))):
            p = onwheel(Vector((0.0, -0.5, z0 + 1.7))) + Vector(off)
            c.ball("sweat%d" % k, (0.08, 0.06, 0.12), tuple(p), DROP, "root", rot=r, seg=12, rings=8)
        m = onwheel(Vector((0, -0.74, z0 + 1.18)))
        for k, off in enumerate(((0.38, -0.25, -0.22), (0.7, -0.3, -0.05), (0.22, -0.35, -0.48))):
            c.popcorn("spill%d" % k, tuple(m + Vector(off)), 0.17, "root", rng)
    return {"rarity": "RARE", "name": "Squit Squit Criceto", "gag": "SQUIT!", "cam": (0.32, -1.0, 0.2), "exposure": 0.4}


# ---------------------------------------------------------------- Fiù Fiù Lontra (Rare), replaces Fiù Fiù Canguro

def build_lontra(c, hero=False):
    """Sea otter that sneaks its own snacks into the cinema. Real sea otters keep food, and a favourite rock, in a pouch
    of loose skin under each front leg: this one's are stuffed with contraband. Served, your nachos vanish under its
    arm while it whistles at the ceiling (FIÙ!)... and a hot dog pops back out."""
    skeleton(c, hips=(0, 0.1, 1.2), spine=(0, 0.05, 2.0), neck=(0, -0.05, 3.2), head=(0, -0.15, 3.7),
             mouth=(0, -0.9, 3.42), arm=(0.66, -0.12, 2.95), leg=(0.5, 0.05, 0.85), tail=(0, 0.75, 0.9))
    FUR = mat("#7A4E36", rough=0.75, sheen=0.7)
    FURL = mat("#916347", rough=0.75, sheen=0.7)
    HEAD = mat("#EAD8BF", rough=0.75, sheen=0.6)
    PAD = mat("#F7ECDB", rough=0.75, sheen=0.5)
    DARK = mat("#3E2A20", rough=0.6, sheen=0.4)
    NOSE = mat("#231816", rough=0.25, coat=0.8)
    LIP = mat("#B8786A", rough=0.5, sheen=0.3)
    WHISK = mat("#FFFFFF", rough=0.4)
    ROCK = mat("#8E949C", rough=0.85)
    BREAD = mat("#D99549", rough=0.7, sheen=0.3)
    BREADL = mat("#F3D49A", rough=0.75)
    CHEESE = mat("#FFC93C", rough=0.45, coat=0.3)
    CRUST = mat("#D7893A", rough=0.7)
    PEPP = mat("#C8352C", rough=0.5, coat=0.3)
    MELON = mat("#FF4D5E", rough=0.4, coat=0.4)
    RIND = mat("#3FA34D", rough=0.5, coat=0.3)
    RINDW = mat("#E9F7D9", rough=0.6)
    SEED = mat("#1E1A1C", rough=0.3, coat=0.6)
    BOTTLE = mat("#2FB463", rough=0.12, coat=1.0)
    LABEL = mat("#FFFFFF", rough=0.5)
    CAP = mat("#E8213C", rough=0.35, coat=0.5)
    NACHO = mat("#F4B63F", rough=0.6)
    WRAP = mat("#7A3FC0", rough=0.35, coat=0.6)
    GOLDW = mat("#F2C14E", rough=0.3, metal=0.6)
    BUN = mat("#E3A75F", rough=0.65, sheen=0.3)
    SAUS = mat("#C4472B", rough=0.4, coat=0.4)
    MUST = mat("#FFD23F", rough=0.4, coat=0.3)
    NOTE = mat("#2E2650", rough=0.35, coat=0.5)
    camd = Vector((0.45, -1.0, 0.25)).normalized()
    # "more alive" (p10): a 1.2x head, and ONE strong effect: the innocent whistle made visible, a glowing music staff
    # that ribbons out of its pursed lips and curls up over its head like a halo, notes riding on it
    alive = BEAUTY and hero and ALIVE
    # hand rebuild (p12): one sculpted pear of a body instead of four stacked balls (hips, body, chest, neck), with
    # heavy shoulders, a lighter chest painted on, and soft clumps of dense otter fur, their tips frosted; one sculpted
    # head with the whisker pads and chin grown out of it, the pale face fading to brown into the neck.
    rb = BEAUTY and REBUILD

    def on_head(p, lift=0.0):   # seats a face detail on the head (the sculpted head moves its surface)
        return Vector(p)
    # body: a long, soft pear that sits low on big webbed hind feet; a lighter chest
    if rb:
        LBC, LBR = Vector((0, 0.06, 1.85)), (0.86, 0.78, 1.42)
        CHEST_D = Vector((0, -1.0, 0.15)).normalized()
        lob = [((1, 0.05, -0.55), 0.15, 34.0, 2.0), ((-1, 0.05, -0.55), 0.15, 34.0, 2.0), ((0, 0.7, -0.6), 0.12, 34.0, 2.0),
               ((1, -0.1, 0.6), 0.12, 24.0, 2.0), ((-1, -0.1, 0.6), 0.12, 24.0, 2.0),    # heavy shoulders
               ((0, -0.08, 1.0), 0.22, 24.0, 2.0), (tuple(CHEST_D), 0.06, 34.0, 2.0)]   # the neck, the chest
        for i in range(26):   # soft clumps of dense fur (fibonacci directions), off the chest
            zz_ = 1 - (i + 0.5) / 26 * 1.7
            rr_ = math.sqrt(max(0.0, 1 - zz_ * zz_))
            dd = Vector((math.cos(i * 2.39996) * rr_, math.sin(i * 2.39996) * rr_, zz_))
            if dd.dot(CHEST_D) > 0.75:
                continue
            lob.append((tuple(dd), 0.08 + 0.03 * ((i * 5) % 3) / 2, 14.0, 1.4))

        def otter_body(p):   # the lighter chest, and the pale grizzled neck of an old sea otter running down from the head
            d = p.normalized()   # (frosted clump tips read as polka dots: left out)
            chest = smoothstep(36.0, 26.0, math.degrees(math.acos(max(-1.0, min(1.0, d.dot(CHEST_D))))))
            return (chest, smoothstep(0.5, 0.84, d.z))
        BODYM = mask_mat("lontra_body", "#7A4E36", "#9C6C4E", rough=0.75, sheen=0.7, more=("#D2B999",))
        fur_strokes(BODYM)
        sculpt_mesh(c, "body", tuple(LBC), LBR, lob, BODYM, "spine", mask_fn=otter_body, nu=192, nv=128)
    else:
        c.ball("hipsbody", (0.95, 0.86, 0.78), (0, 0.12, 1.02), FUR, "hips", seg=32, rings=18)
        c.ball("body", (0.82, 0.74, 1.12), (0, 0.06, 2.05), FUR, "spine", seg=32, rings=18)
        c.ball("chest", (0.6, 0.36, 0.92), (0, -0.44, 2.05), FURL, "spine", seg=28, rings=16)
        c.ball("neck", (0.58, 0.52, 0.42), (0, -0.06, 3.12), FUR, "neck", seg=24, rings=14)
    for s, n in ((1, "L"), (-1, "R")):
        c.ball("thigh" + n, (0.42, 0.5, 0.48), (0.52 * s, 0.02, 0.6), FUR, "leg" + n, seg=24, rings=14)
        c.ball("foot" + n, (0.34, 0.62, 0.1), (0.56 * s, -0.42, 0.1), DARK, "leg" + n, rot=(0, 0, -10 * s), seg=20, rings=10)
        for k in range(4):     # webbed toes, splayed
            c.ball("toe%s%d" % (n, k), (0.06, 0.16, 0.055), (0.56 * s + (k - 1.5) * 0.13, -0.96, 0.11), DARK, "leg" + n,
                   seg=10, rings=6)
    # a thick, flat tail out behind it, swung toward the camera side so it shows
    c.ball("tail", (0.3, 0.92, 0.13), (0.6, 1.1, 0.2), FUR, "tail", rot=(6, 0, -30), seg=24, rings=12)
    # head: a round, pale sea-otter face with big whisker pads and a big dark nose
    if rb:
        LHC = Vector((0, -0.16, 3.72))
        PAD_D = {s: Vector((0.32 * s, -0.9, -0.33)).normalized() for s in (1, -1)}

        def otter_face(p):   # paler whisker pads; the back of the head a shade warmer, toward the pale neck
            d = p.normalized()
            pad = max(smoothstep(24.0, 17.0, math.degrees(math.acos(max(-1.0, min(1.0, d.dot(PAD_D[s])))))) for s in (1, -1))
            return (pad, smoothstep(-0.1, 0.6, d.y) * 0.6)
        hl = [(tuple(PAD_D[1]), 0.13, 18.0, 2.0), (tuple(PAD_D[-1]), 0.13, 18.0, 2.0),   # whisker pads
              ((0, -0.72, -0.69), 0.07, 18.0, 2.0),                                       # chin
              ((0.92, -0.25, -0.3), 0.07, 18.0, 1.4), ((-0.92, -0.25, -0.3), 0.07, 18.0, 1.4),   # cheek fluff
              ((0.0, 0.35, 0.94), 0.05, 16.0, 1.4)]
        _, on_head = sculpt_mesh(c, "head", tuple(LHC), (0.64, 0.58, 0.54), hl,
                                 mask_mat("lontra_face", "#EAD8BF", "#F7ECDB", rough=0.75, sheen=0.6, more=("#D2B999",)), "head",
                                 mask_fn=otter_face, nu=192, nv=128)
    else:
        c.ball("head", (0.64, 0.58, 0.54), (0, -0.16, 3.72), HEAD, "head", seg=32, rings=18)
    for s, n in ((1, "L"), (-1, "R")):
        if not rb:
            c.ball("pad" + n, (0.25, 0.2, 0.19), (0.16 * s, -0.62, 3.55), PAD, "head", seg=20, rings=12)
        for k, (dx, dz) in enumerate(((0.06, 0.06), (0.14, 0.0), (0.08, -0.07))):
            dp = ((0.16 + dx) * s, -0.8, 3.55 + dz)
            c.ball("dot%s%d" % (n, k), 0.022, tuple(on_head(dp, 0.0)) if rb else dp, DARK, "head", seg=8, rings=6)
        c.ball("ear" + n, (0.12, 0.07, 0.11), (0.53 * s, -0.04, 4.02), FUR, "head", rot=(0, 0, -20 * s), seg=14, rings=8)
        for k, dz in enumerate((0.05, -0.01, -0.07)):
            b = Vector((0.3 * s, -0.74, 3.55 + dz))
            if rb:
                b = on_head(b, -0.01)
            e = b + Vector((0.55 * s, -0.08, dz * 1.6))
            c.tube("whisk%s%d" % (n, k), [tuple(b), tuple(b.lerp(e, 0.5) + Vector((0, -0.03, 0.03))), tuple(e)], 0.012, WHISK,
                   "head", radii=[1.0, 0.8, 0.3])
        ep = tuple(on_head((0.26 * s, -0.6, 3.92), -0.04)) if rb else (0.26 * s, -0.6, 3.92)
        if hero:   # shifty: half-shut lids, eyes sliding away from you
            c.eye("eye" + n, ep, 0.155, "head", yaw=18 * s, pupil=0.56, look=(-0.95, 0.05),
                  lid=0.42, lid_mat=HEAD)
            # "who, me?": one brow up high, the other flat
            bp_ = (0.26 * s, -0.64, 4.2 if s > 0 else 4.13)
            c.brow("brow" + n, tuple(on_head(bp_, 0.03)) if rb else bp_, 0.24, (16 if s > 0 else -4), 0.05, DARK, "head",
                   yaw=18 * s)
        else:
            c.eye("eye" + n, ep, 0.155, "head", yaw=18 * s, pupil=0.62, look=(0.05, -0.05))
            bp_ = (0.26 * s, -0.66, 4.13)
            c.brow("brow" + n, tuple(on_head(bp_, 0.03)) if rb else bp_, 0.2, 4 * s, 0.04, DARK, "head", yaw=18 * s)
    if not rb:
        c.ball("chin", (0.17, 0.13, 0.11), (0, -0.56, 3.34), PAD, "head", seg=16, rings=10)
    c.ball("nose", (0.15, 0.09, 0.1), tuple(on_head((0, -0.82, 3.68), 0.03)) if rb else (0, -0.82, 3.68), NOSE, "head", seg=16,
           rings=10)
    if hero:   # lips pursed in a whistle: nothing to see here
        pk = on_head((0, -0.8, 3.38), 0.03) if rb else Vector((0, -0.8, 3.38))
        c.ball("pucker", (0.08, 0.065, 0.07), tuple(pk), LIP, "mouth", seg=16, rings=10)
        c.ball("puckerhole", (0.038, 0.03, 0.038), tuple(pk + Vector((0, -0.065, 0))), M_MOUTH(), "mouth", seg=12, rings=8)
        if not alive:   # alive: the notes ride on the glowing staff instead (built at the end)
            music_note(c, "note1", (-0.62, -1.15, 4.0), 0.42, NOTE, "head", rot=(0, -14, 24))
            music_note(c, "note2", (-1.05, -0.98, 4.55), 0.55, NOTE, "head", rot=(0, 12, 24))
    else:
        c.smile("smile", tuple(on_head((0, -0.79, 3.4), 0.01)) if rb else (0, -0.79, 3.4), 0.22, 0.05, 0.022, M_PUPIL(), "mouth")
    def poke(u, at):
        """Frame for a snack poking out of a pouch: local +Z points out along u, its flat face turned to the camera."""
        u = Vector(u).normalized()
        return Matrix.Translation(Vector(at)) @ frame_zx(u, u.cross(camd))
    PR, PL = Vector((0.8, -0.1, 2.5)), Vector((-0.8, -0.1, 2.5))
    for s, n in ((1, "L"), (-1, "R")):
        # the pouch of loose skin under each arm, bulging with contraband
        c.ball("pouch" + n, (0.36, 0.48, 0.42), (0.8 * s, -0.1, 2.5), FURL, "spine", seg=24, rings=14)
        # arms clamped over the stash; paws together in front, holding its favourite rock
        sh, el, pw = (0.66 * s, -0.12, 2.98), (1.12 * s, -0.2, 2.32), (0.26 * s, -0.88, 2.2)
        c.tube("arm" + n, [sh, el, pw], 0.19, FUR, "arm" + n, radii=[1.0, 0.95, 0.8])
        c.ball("paw" + n, (0.16, 0.14, 0.13), pw, DARK, "arm" + n, seg=14, rings=8)
    c.ball("rock", (0.27, 0.16, 0.15), (0, -1.0, 2.27), ROCK, "spine", rot=(10, 20, 5), seg=14, rings=10)
    # ---- the contraband, poking out of both armpits
    # a whole baguette clamped under its left arm, sticking out in front and behind
    p0, p2 = Vector((1.02, 1.0, 2.3)), Vector((0.98, -1.18, 2.74))
    p1 = p0.lerp(p2, 0.5) + Vector((0.04, 0.0, 0.03))
    c.tube("baguette", [tuple(p0), tuple(p1), tuple(p2)], 0.145, BREAD, "spine", radii=[0.8, 1.0, 0.75])
    d = (p2 - p0).normalized()
    nb = (camd - d * camd.dot(d)).normalized()
    for k, t in enumerate((0.7, 0.8, 0.9)):
        q = p0.lerp(p2, t) + nb * (0.135 * (1.0 - 0.25 * t))
        c.box("slash%d" % k, (0.19, 0.045, 0.04), None, BREADL, "spine",
              W=Matrix.Translation(q) @ frame_zx(nb, d) @ Matrix.Rotation(math.radians(55), 4, "Z"), bevel=0.012, segs=1)
    # a bottle of soda out of the top of the right pouch, behind its shoulder
    Wb = Matrix.Translation(PL + Vector((-0.12, 0.2, 0.05))) @ facing((-0.42, 0.35, 1.0))
    L = 1.15
    lathe(c, "bottle", [(0.15, 0.0), (0.16, 0.05), (0.16, 0.56 * L), (0.12, 0.68 * L), (0.065, 0.8 * L), (0.06, 0.9 * L)],
          BOTTLE, "spine", W=Wb, seg=24, cap_bottom=True, cap_top=True)
    c.cyl("bottlecap", 0.07, 0.1, None, CAP, "spine", seg=16, bevel=0.015, W=Wb @ Matrix.Translation(Vector((0, 0, 0.94 * L))))
    c.cyl("bottlelabel", 0.165, 0.22, None, LABEL, "spine", seg=24, bevel=0.0, W=Wb @ Matrix.Translation(Vector((0, 0, 0.3 * L))))
    # a slice of pizza sliding out of the bottom of the left pouch, tip first
    up = Vector((0.55, -0.45, -0.7)).normalized()
    Wp = poke(-up, PR + Vector((0.18, -0.3, -0.22)) + up * 0.42)      # local -Z (the tip) points out along up
    c.prism("pizza", [(0, -0.46), (0.34, 0.4), (-0.34, 0.4)], 0.07, None, CHEESE, "spine", W=Wp, bevel=0.02)
    c.tube("pizzacrust", [tuple(Wp @ Vector(p)) for p in ((-0.38, 0.0, 0.42), (0.0, 0.0, 0.5), (0.38, 0.0, 0.42))], 0.085,
           CRUST, "spine")
    for k, (x, z) in enumerate(((-0.11, 0.2), (0.13, 0.22), (0.0, -0.06))):
        c.cyl("pepp%d" % k, 0.085, 0.03, None, PEPP, "spine", seg=16, bevel=0.01, W=Wp @ c.M((x, -0.045, z), (90, 0, 0)))
    if hero:
        # ...a watermelon wedge out of the right pouch, rind first, and a candy bar out of the back of the left one
        um = Vector((-0.6, -0.55, -0.25)).normalized()
        Wm = poke(um, PL + Vector((-0.1, -0.25, -0.05)) + um * 0.36)
        pts = [(0.0, -0.32)] + [(0.6 * math.cos(math.radians(a)), -0.32 + 0.6 * math.sin(math.radians(a))) for a in range(50, 131, 10)]
        c.prism("melon", pts, 0.12, None, MELON, "spine", W=Wm, bevel=0.02)
        arc = [Wm @ Vector((0.64 * math.cos(math.radians(a)), 0.0, -0.32 + 0.64 * math.sin(math.radians(a)))) for a in range(46, 135, 11)]
        c.tube("rind", [tuple(p) for p in arc], 0.07, RIND, "spine")
        arc2 = [Wm @ Vector((0.57 * math.cos(math.radians(a)), -0.04, -0.32 + 0.57 * math.sin(math.radians(a)))) for a in range(52, 129, 12)]
        c.tube("rindw", [tuple(p) for p in arc2], 0.025, RINDW, "spine")
        for k, (x, z) in enumerate(((-0.12, 0.05), (0.1, 0.0), (-0.02, -0.12), (0.2, 0.14), (-0.22, 0.16))):
            c.ball("seed%d" % k, (0.03, 0.015, 0.045), None, SEED, "spine", W=Wm @ c.M((x, -0.065, z), (0, 20 * k, 0)), seg=10, rings=6)
        # snacks only read if they stick out across the picture, not at the camera: build their directions from the
        # screen's right and up
        sr = (-camd).cross(Vector((0, 0, 1))).normalized()   # screen right
        su = sr.cross(-camd).normalized()                    # screen up
        ax = (sr - su * 0.35).normalized()
        CW = Matrix.Translation(PR + Vector((0.22, 0.3, -0.12)) + ax * 0.2) @ frame_zx(ax.cross(camd), ax)
        c.box("candy", (0.46, 0.1, 0.2), None, WRAP, "spine", W=CW, bevel=0.03)
        c.box("candyband", (0.1, 0.11, 0.21), None, GOLDW, "spine", W=CW @ c.M((0.06, 0, 0)), bevel=0.02)
        # ...and your nachos, just stuffed into the top of the left pouch, fanned out like a hand of cards
        NB = PR + Vector((0.16, -0.2, 0.3))
        for k, (a, b) in enumerate(((0.35, 1.0), (0.85, 0.65), (-0.15, 1.0))):
            u = (sr * a + su * b).normalized()
            Wn = poke(-u, NB + u * 0.2)    # tip out along u
            c.prism("nacho%d" % k, [(0, -0.21), (0.2, 0.15), (-0.2, 0.15)], 0.035, None, NACHO, "spine", W=Wn, bevel=0.01)
        c.ball("cheese", (0.13, 0.1, 0.07), tuple(NB + su * 0.12 + sr * 0.05 - camd * 0.12), CHEESE, "spine", seg=14, rings=8)
        # ...and a hot dog that will not stay in: it pops back out, high and to the right
        HC = Vector((1.55, -0.9, 3.9))
        HWm = Matrix.Translation(HC) @ Euler((0, -42 * D2R, 24 * D2R)).to_matrix().to_4x4()
        P0 = Vector((1.05, -0.42, 2.95))
        for k in range(7):   # a dotted flight path that starts at the armpit, like a comic
            t = 0.08 + 0.11 * k
            q = P0.lerp(HC, t) + Vector((0.45, -0.2, 0.1)) * math.sin(math.pi * t)
            c.ball("hop%d" % k, 0.035 + 0.025 * t, tuple(q), NOTE, "root", seg=10, rings=6)
        for k, (a, b) in enumerate((((1.18, -0.66, 3.0), (1.36, -0.74, 3.1)), ((1.2, -0.7, 2.84), (1.4, -0.78, 2.82)))):
            c.tube("pop%d" % k, [a, tuple(Vector(a).lerp(Vector(b), 0.5)), b], 0.03, NOTE, "root", radii=[0.3, 1.0, 0.3])
        c.ball("bun", (0.42, 0.17, 0.13), None, BUN, "root", W=HWm @ c.M((0, 0, -0.04)), seg=20, rings=12)
        for s in (1, -1):
            c.ball("bunlip%d" % (s + 1), (0.4, 0.06, 0.09), None, BUN, "root", W=HWm @ c.M((0, 0.11 * s, 0.05)), seg=18, rings=10)
        c.ball("sausage", (0.5, 0.09, 0.09), None, SAUS, "root", W=HWm @ c.M((0, 0, 0.07)), seg=18, rings=10)
        zz = [HWm @ Vector((-0.34 + 0.085 * i, 0.05 * (1 if i % 2 else -1), 0.155)) for i in range(9)]
        c.tube("mustard", [tuple(p) for p in zz], 0.024, MUST, "root", order=2)
        for k, off in enumerate(((-0.35, 0.02, -0.28), (0.42, -0.05, -0.2), (-0.1, 0.0, -0.42))):
            c.ball("crumb%d" % k, 0.035 + 0.01 * k, tuple(HC + Vector(off)), BUN, "root", seg=8, rings=6)
        if alive:   # the whistle as a glowing staff: out of the lips to the left, up, and curling over the head
            c.scale_pivot("head", 1.2)
            bpy.context.view_layer.update()
            Rv = (-camd).cross(Vector((0, 0, 1))).normalized()
            Uv = Rv.cross(-camd).normalized()
            L0 = posed(c, "mouth", (0, -0.9, 3.38))
            ctrl = [L0 - Rv * 0.12, L0 - Rv * 0.75 + Uv * 0.2, L0 - Rv * 1.4 + Uv * 0.85, L0 - Rv * 1.3 + Uv * 1.7,
                    L0 - Rv * 0.5 + Uv * 2.2, L0 + Rv * 0.5 + Uv * 2.25, L0 + Rv * 1.05 + Uv * 1.9]
            # the first stretch comes toward you, so it runs in front of the bottle it hugs instead of behind it
            path = catmull([p - camd * f for p, f in zip(ctrl, (0.25, 0.6, 0.5, 0.3, 0.2, 0.2, 0.2))], 6)
            m = len(path)
            STAFF = mat("#FFF3C4", rough=0.3, emit=2.2, emit_hex="#FFE08A", name="lontra_staff")
            for j, off in enumerate((-0.16, -0.08, 0.0, 0.08, 0.16)):
                pts = []
                for i in range(m):
                    T = (path[min(m - 1, i + 1)] - path[max(0, i - 1)]).normalized()
                    N = camd.cross(T).normalized()
                    w = min(1.0, 0.5 + 2.0 * i / (m - 1))   # the staff opens up as it leaves the lips
                    pts.append(tuple(path[i] + N * off * w))
                c.tube("staff%d" % j, pts, 0.016, STAFF, "root", radii=[min(1.0, 0.6 + 2.0 * i / (m - 1)) * min(1.0, 4.0 * (1 - i / (m - 1)) + 0.25)
                                                                    for i in range(m)])
            for k, (t, sz, tilt) in enumerate(((0.3, 0.5, -12), (0.5, 0.58, 10), (0.7, 0.54, -6), (0.88, 0.48, 14))):
                i = int(t * (m - 1))
                T = (path[min(m - 1, i + 1)] - path[max(0, i - 1)]).normalized()
                N = camd.cross(T).normalized()
                q = path[i] + N * (0.04 * (1 if k % 2 else -1)) - camd * 0.04
                music_note(c, "note%d" % (k + 1), tuple(q - Uv * 0.12), sz, NOTE, "root", rot=(0, tilt, 24))
    return {"rarity": "RARE", "name": "Fiù Fiù Lontra", "gag": "FIÙ!", "cam": (0.45, -1.0, 0.25), "exposure": 0.45}


# ---------------------------------------------------------------- Tonf Tonf Scarabeo (Rare), replaces Squit Squit Criceto

def film_ribbon(c, name, P, width, mats, parent="root", n_per=5):
    """A strip of film through points P: dark panels, lit frames and sprocket holes along both edges, as 3 meshes.
    Its width stays level (square to the path seen from above), so it lies flat on the floor and stands up in loops."""
    FILMB, FRAMEW, HOLEW = mats
    pts = catmull([Vector(p) for p in P], n_per)
    film, frames, sprockets = [], [], []
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        t = b - a
        L = t.length
        if L < 1e-4:
            continue
        t.normalize()
        h = Vector((t.x, t.y, 0.0))
        if h.length < 1e-3:
            h = Vector((1.0, 0.0, 0.0))
        h.normalize()
        w = Vector((-h.y, h.x, 0.0))
        f = t.cross(w)
        if f.z < 0:
            f, w = -f, -w
        W = Matrix.Translation((a + b) / 2) @ Matrix((t, w, f)).transposed().to_4x4()
        film.append((W, (L - 0.012, width, 0.035)))
        frames.append((W, (L * 0.6, width * 0.6, 0.045)))
        for e in (1, -1):
            sprockets.append((W @ Matrix.Translation(Vector((0, e * (width / 2 - 0.1), 0))), (L * 0.34, 0.1, 0.05)))
    box_batch(c, name, film, FILMB, parent)
    box_batch(c, name + "_frames", frames, FRAMEW, parent)
    box_batch(c, name + "_sprockets", sprockets, HOLEW, parent)


def build_scarabeo(c, hero=False):
    """Dung beetle that rolls a film reel instead of... you know what. Its rolling plays the film. One snack, full
    power: it pushes so hard the reel runs away with it, and it lands on its back on top of it (TONF!), legs kicking."""
    RR = 1.8                      # flange radius: the reel stands on its rims
    HW = 0.5                      # half the reel's width, along Y (the camera sees its face)
    WC = Vector((0, 0, RR))
    RF = 1.0 if hero else 1.32    # film still wound on it (served, a lot of it has unspooled)
    S = 1.25                      # the beetle is built at 1.0 and scaled up on its pivot
    SILVER = mat("#CDD3DC", rough=0.28, metal=0.85, coat=0.3)
    DARKM = mat("#3A3D46", rough=0.35, metal=0.6)
    FILMB = mat("#2A2633", rough=0.35, coat=0.5)
    FILMR = mat("#5A5470", rough=0.3, coat=0.5)
    FRAMEW = mat("#E8B46A", rough=0.35, coat=0.4, emit=0.25)
    HOLEW = mat("#EEE9F5", rough=0.4)
    SHELL = mat("#1FA36E", rough=0.2, metal=0.55, coat=0.8)
    SEAM = mat("#0F5A3E", rough=0.3, coat=0.6)
    COPPER = mat("#DA8236", rough=0.26, metal=0.65, coat=0.6)
    BELLY = mat("#178A62", rough=0.28, metal=0.5, coat=0.7)
    BSEG = mat("#C9762F", rough=0.3, metal=0.5, coat=0.5)
    LEG = mat("#1D2B27", rough=0.35, metal=0.3, coat=0.5)
    HORN = mat("#3B2A1F", rough=0.3, coat=0.6)
    INK = mat("#2E2650", rough=0.4, coat=0.4)
    rng = random.Random(53)
    ROTX = Matrix.Rotation(math.radians(90), 4, "X")   # local Z -> world -Y, local Y -> world Z
    # ---- the reel: two silver flanges with the classic cut-outs, the wound film between them, a hub
    holes = []
    for k in range(3):
        a = math.radians(90 + 120 * k)
        holes.append((0.546 * RR * math.cos(a), 0.546 * RR * math.sin(a), 0.273 * RR))
        b = math.radians(30 + 120 * k)
        holes.append((0.76 * RR * math.cos(b), 0.76 * RR * math.sin(b), 0.083 * RR))
    SPIN = Matrix.Rotation(math.radians(28 if hero else 0), 4, "Z")   # served, it has rolled a little
    for e, nm in ((-1, "F"), (1, "B")):
        Wf = Matrix.Translation(WC + Vector((0, e * HW, 0))) @ ROTX
        holed_disc(c, "flange" + nm, RR, 0.08, holes, SILVER, "root", Wf @ SPIN)
        c.torus("rim" + nm, RR - 0.02, 0.05, None, SILVER, "root", W=Wf, seg=72, rseg=8)
    c.cyl("wound", RF, 2 * HW - 0.1, None, FILMB, "root", seg=64, bevel=0.03, W=Matrix.Translation(WC) @ ROTX)
    for k, r in enumerate((RF * 0.55, RF * 0.78, RF * 0.96)):   # the wound layers catch the light through the cut-outs
        c.torus("layer%d" % k, r, 0.014, None, FILMR, "root", W=Matrix.Translation(WC + Vector((0, -HW + 0.06, 0))) @ ROTX,
                seg=48, rseg=4)
    c.cyl("hub", 0.32, 2 * HW + 0.16, None, SILVER, "root", seg=32, bevel=0.04, W=Matrix.Translation(WC) @ ROTX)
    c.cyl("hubcap", 0.16, 2 * HW + 0.22, None, DARKM, "root", seg=24, bevel=0.03, W=Matrix.Translation(WC) @ ROTX)
    # ---- the beetle, built standing: at rest it stands in front of its reel; served, it is flipped onto the top of it
    O = Vector((0.0, 0.0, 0.0)) if hero else Vector((1.5, -1.7, 0.0))
    piv0 = O + Vector((0, 0, 1.4)) if hero else O     # served it flips round its middle; at rest it grows from its feet
    c.pivot("bug", tuple(piv0), "root")
    c.pivot("hips", tuple(O + Vector((0, 0.05, 0.9))), "bug")    # the usual bone set (CreatureSpec)
    c.pivot("spine", tuple(O + Vector((0, 0.05, 1.6))), "hips")
    c.pivot("neck", tuple(O + Vector((0, -0.05, 2.4))), "spine")
    c.pivot("head", tuple(O + Vector((0, -0.12, 2.68))), "neck")
    c.pivot("mouth", tuple(O + Vector((0, -0.52, 2.46))), "head")
    for s, n in ((1, "L"), (-1, "R")):
        c.pivot("arm" + n, tuple(O + Vector((0.6 * s, -0.3, 2.02))), "spine")
        c.pivot("leg" + n, tuple(O + Vector((0.42 * s, -0.1, 0.62))), "hips")
    c.pivot("tail", tuple(O + Vector((0, 0.5, 0.6))), "hips")

    def P(x, y, z):
        return tuple(O + Vector((x, y, z)))
    # hand rebuild (p12): a jewel scarab instead of two green balls with pins stuck in: an iridescent shell (emerald to
    # blue-violet toward its rim) with fine ribs, a glossy copper shield, a bronze belly in clear plates with dark seams,
    # a broad shovel head with a toothed edge, bigger dizzy eyes, and real insect legs (a thick femur, a tibia that
    # widens into digging teeth, a beaded foot with hooked claws). The beetle is 1.2x bigger against its reel.
    rb = BEAUTY and REBUILD
    if rb:
        S = 1.5 if hero else S   # the card's beetle is bigger against its reel; its own size in the line-up stays
        JEWEL = jewel_mat("scar_jewel", (("#2BD47A", 0.0), ("#12AE9E", 0.38), ("#2E76E6", 0.68), ("#9157EE", 1.0)),
                          ribs=0.22, ribs_axis="X", ribs_scale=7.0)
        PLATE = mask_mat("scar_plates", "#D9903F", "#3B2416", rough=0.3, sheen=0.0)
        PLATE.node_tree.nodes.get("Principled BSDF").inputs["Coat Weight"].default_value = 0.7
        COPPER = mat("#E08A3A", rough=0.22, metal=0.62, coat=0.8, name="scar_copper")
    # a rainbow scarab: emerald shell and belly, copper head and shield, a curved horn
    if rb:
        sculpt_mesh(c, "elytra", P(0, 0.16, 1.36), (0.92, 0.74, 1.06),
                    [((0.62, 0.42, 0.66), 0.07, 22.0, 2.0), ((-0.62, 0.42, 0.66), 0.07, 22.0, 2.0),   # shoulders
                     ((0, 0.3, -1.0), 0.05, 30.0, 2.0)], JEWEL, "bug", nu=160, nv=104, power=2.15)
        BC = Vector(P(0, -0.2, 1.3))
        SEAMS = (-0.66, -0.4, -0.14, 0.12, 0.38)

        def plates(p):   # dark seams between the belly plates, only on the belly side
            return max(smoothstep(0.045, 0.015, abs(p.z - zs)) for zs in SEAMS) * smoothstep(0.05, -0.12, p.y)
        bel, _ = sculpt_mesh(c, "belly", tuple(BC), (0.74, 0.46, 0.94), [], PLATE, "bug", mask_fn=plates, nu=144, nv=120)
        displace_mesh(bel, BC, lambda p: -0.03 * max(smoothstep(0.055, 0.0, abs(p.z - zs)) for zs in SEAMS)
                      * smoothstep(0.05, -0.12, p.y))
        sculpt_mesh(c, "pronotum", P(0, 0.04, 2.3), (0.8, 0.62, 0.42),
                    [((0.85, -0.25, 0.45), 0.05, 20.0, 2.0), ((-0.85, -0.25, 0.45), 0.05, 20.0, 2.0)], COPPER, "bug",
                    nu=128, nv=80, power=2.4)
        sculpt_mesh(c, "headb", P(0, -0.16, 2.74), (0.6, 0.5, 0.4), [((0, -0.9, -0.42), 0.1, (50.0, 14.0, 18.0), 2.0)],
                    COPPER, "head", nu=128, nv=80)
        c.ball("shovel", (0.7, 0.32, 0.085), P(0, -0.52, 2.58), COPPER, "head", rot=(-16, 0, 0), seg=40, rings=14)
        for k in range(6):   # the shovel's toothed front edge
            a = math.radians(-60 + 120 * k / 5.0)
            c.ball("tooth%d" % k, (0.08, 0.075, 0.055), P(0.67 * math.sin(a), -0.52 - 0.305 * math.cos(a), 2.58 + 0.085 * math.cos(a)),
                   COPPER, "head", seg=10, rings=6)
    else:
        c.ball("elytra", (0.86, 0.68, 1.0), P(0, 0.14, 1.38), SHELL, "bug", seg=36, rings=20)
        c.tube("seam", [P(0, 0.62, 2.1), P(0, 0.84, 1.45), P(0, 0.7, 0.62)], 0.028, SEAM, "bug")
        c.ball("belly", (0.68, 0.42, 0.86), P(0, -0.32, 1.32), BELLY, "bug", seg=28, rings=16)
        for k in range(4):    # belly segments
            z = 0.82 + 0.26 * k
            w = 0.5 * math.sqrt(max(0.05, 1 - ((z - 1.32) / 0.86) ** 2))
            c.tube("bseg%d" % k, [P(-w, -0.64, z), P(0, -0.74, z - 0.03), P(w, -0.64, z)], 0.026, BSEG, "bug")
        c.ball("pronotum", (0.74, 0.6, 0.4), P(0, 0.02, 2.3), COPPER, "bug", seg=32, rings=16)
        c.ball("headb", (0.54, 0.46, 0.36), P(0, -0.14, 2.7), COPPER, "head", seg=28, rings=16)
        c.ball("shovel", (0.52, 0.22, 0.09), P(0, -0.46, 2.6), COPPER, "head", rot=(-14, 0, 0), seg=24, rings=12)
        for k in (-1, 1):
            c.ball("tooth%d" % (k + 1), (0.07, 0.07, 0.05), P(0.15 * k, -0.66, 2.56), COPPER, "head", seg=10, rings=6)
    c.tube("horn", [P(0, -0.2, 2.96), P(0, -0.08, 3.3), P(0, 0.28, 3.48)], 0.12, COPPER, "head", radii=[1.0, 0.72, 0.2])
    c.ball("horntip", 0.03, P(0, 0.28, 3.48), HORN, "head", seg=8, rings=6)
    for s, n in ((1, "L"), (-1, "R")):
        if hero and rb:   # bigger googly spiral eyes, set on top of the broader head
            spiral_eye(c, "eye" + n, P(0.3 * s, -0.54, 2.93), 0.31, "head", turns=2.4, spin=s, yaw=16 * s)
        elif hero:   # flipped and dizzy: big googly spiral eyes
            spiral_eye(c, "eye" + n, P(0.27 * s, -0.5, 2.88), 0.25, "head", turns=2.2, spin=s, yaw=16 * s)
        else:
            c.eye("eye" + n, P(0.27 * s, -0.5, 2.88), 0.23, "head", yaw=16 * s, pupil=0.6, look=(-0.1, 0.0))
            c.brow("brow" + n, P(0.29 * s, -0.56, 3.16), 0.22, 8 * s, 0.05, LEG, "head", yaw=16 * s)
        # short antennae ending in a little fan, like a real scarab's
        a0, a1 = Vector(P(0.4 * s, -0.42, 2.72)), Vector(P(0.7 * s, -0.6, 2.86))
        if rb:
            a0, a1 = Vector(P(0.5 * s, -0.5, 2.7)), Vector(P(0.86 * s, -0.7, 2.86))
        c.tube("ant" + n, [tuple(a0), tuple(a0.lerp(a1, 0.5) + Vector((0, 0, 0.04))), tuple(a1)], 0.032, LEG, "head")
        if rb:   # one glossy club at the tip: the three-plate fan read as a little hand at card size
            da = (a1 - a0).normalized()
            c.ball("club" + n, (0.065, 0.065, 0.13), None, COPPER, "head", seg=14, rings=8,
                   W=Matrix.Translation(a1 + da * 0.08) @ facing(da))
            continue
        for k in range(3):
            c.ball("fan%s%d" % (n, k), (0.075, 0.03, 0.14), tuple(a1 + Vector((0.04 * s * k, -0.02, 0.04))), COPPER, "head",
                   rot=(0, -20 * s + 25 * s * k, 0), seg=10, rings=6)
    if hero and rb:   # a wide dizzy "O" under the shovel, the tongue lolling out
        c.ball("mouthO", (0.17, 0.06, 0.12), P(0, -0.62, 2.4), M_MOUTH(), "mouth", seg=16, rings=10)
        c.tube("tongue", [P(0.0, -0.64, 2.36), P(0.12, -0.78, 2.24), P(0.3, -0.76, 2.13)], 0.065, M_TONGUE(), "mouth",
               radii=[1.0, 1.0, 0.75])
    elif hero:
        c.ball("mouthO", (0.12, 0.05, 0.09), P(0, -0.53, 2.43), M_MOUTH(), "mouth", seg=14, rings=8)
        c.tube("tongue", [P(0.0, -0.56, 2.39), P(0.09, -0.65, 2.3), P(0.2, -0.63, 2.24)], 0.045, M_TONGUE(), "mouth",
               radii=[1.0, 1.0, 0.7])
    else:
        c.smile("smile", P(0, -0.53, 2.45), 0.24, 0.055, 0.024, M_PUPIL(), "mouth")

    def leg(name, pts, r):
        if rb:   # four points: hip, knee, ankle, toe
            insect_leg(c, name, pts, r * 1.05, (LEG, LEG, COPPER, LEG), "bug",
                       teeth=3 if name.startswith("fleg") else 0, out=(1 if name.endswith("L") else -1, 0, 0))
            return
        c.tube(name, pts, r, LEG, "bug", radii=[1.0, 0.85, 0.6])
        c.ball(name + "_knee", r * 1.3, pts[1], COPPER, "bug", seg=10, rings=6)
        c.ball(name + "_foot", (r * 1.15, r * 1.6, r * 0.85), pts[2], LEG, "bug", seg=10, rings=6)
    kick_tips = {}
    for s, n in ((1, "L"), (-1, "R")):
        if hero and rb:   # jointed legs kicking up, bent in zig-zags you can see: the head-to-tail axis runs across
            # the picture (its sideways axis runs away from you), so knees point toward the tail or the head, not sideways;
            # the front pair stays below the dizzy face
            v = 0.0 if s > 0 else 0.1
            tips = {"h": (0.45 * s, -1.88 - v, 0.18 + v), "m": (0.65 * s, -2.08 + v, 1.58 - v), "f": (0.6 * s, -1.98 - v, 1.98)}
            leg("hleg" + n, [P(0.36 * s, -0.5, 0.7), P(0.62 * s, -0.95, -0.05 + v), P(0.52 * s, -1.62 - v, 0.38 + v), P(*tips["h"])], 0.095)
            leg("mleg" + n, [P(0.5 * s, -0.55, 1.35), P(0.85 * s, -1.15, 0.92 - v), P(0.75 * s, -1.85 + v, 1.36 - v), P(*tips["m"])], 0.09)
            leg("fleg" + n, [P(0.46 * s, -0.55, 2.0), P(0.8 * s, -1.1, 2.35 - v), P(0.7 * s, -1.78 - v, 2.12), P(*tips["f"])], 0.09)
            for k, t in tips.items():
                kick_tips[k + n] = P(*t)
        elif hero:   # six legs kicking at the ceiling: hind ones toward its tail, front ones waving by its head
            v = 0.0 if s > 0 else 0.12        # a little out of step, left and right
            tips = {"h": (0.8 * s, -1.3 - v, 0.02 + v), "m": (1.15 * s, -1.36 + v, 1.62 - v), "f": (0.72 * s, -1.3 - v, 2.8)}
            leg("hleg" + n, [P(0.42 * s, -0.3, 0.62), P(0.96 * s, -0.8, 0.42), P(*tips["h"])], 0.095)
            leg("mleg" + n, [P(0.66 * s, -0.32, 1.3), P(1.26 * s, -0.78, 1.3), P(*tips["m"])], 0.09)
            leg("fleg" + n, [P(0.6 * s, -0.36, 2.02), P(1.04 * s, -0.86, 2.3), P(*tips["f"])], 0.09)
            for k, t in tips.items():
                kick_tips[k + n] = P(*t)
        elif rb:
            leg("hleg" + n, [P(0.36 * s, -0.3, 0.66), P(0.72 * s, -0.36, 0.4), P(0.6 * s, -0.48, 0.12), P(0.56 * s, -0.62, 0.03)], 0.1)
            leg("mleg" + n, [P(0.55 * s, -0.36, 1.3), P(1.0 * s, -0.4, 1.1), P(0.86 * s, -0.56, 0.86), P(0.8 * s, -0.66, 0.78)], 0.09)
        else:      # standing on its hind legs, middle hands on its hips
            leg("hleg" + n, [P(0.42 * s, -0.1, 0.62), P(0.7 * s, -0.28, 0.36), P(0.55 * s, -0.45, 0.06)], 0.1)
            leg("mleg" + n, [P(0.68 * s, -0.2, 1.3), P(1.02 * s, -0.32, 1.1), P(0.84 * s, -0.52, 0.86)], 0.09)
    if not hero:
        # one front leg proudly on its reel, the other holding up a popcorn kernel
        if rb:
            leg("flegR", [P(-0.5, -0.4, 2.02), P(-1.0, 0.1, 2.3), P(-1.2, 0.7, 2.42), P(-1.25, 0.95, 2.45)], 0.095)
            leg("flegL", [P(0.5, -0.4, 2.02), P(0.98, -0.48, 2.3), P(0.9, -0.68, 2.62), P(0.86, -0.78, 2.8)], 0.095)
        else:
            leg("flegR", [P(-0.6, -0.3, 2.02), P(-1.0, 0.1, 2.3), P(-1.25, 0.9, 2.45)], 0.095)
            leg("flegL", [P(0.6, -0.3, 2.02), P(0.98, -0.48, 2.3), P(0.88, -0.72, 2.66)], 0.095)
        c.popcorn("kernel", P(0.86, -0.84, 2.88), 0.24, "bug", rng)
        c.scale_pivot("bug", S)
    else:
        # TONF!: it pushed so hard that the reel ran away with it; it lands on its back on top, legs kicking
        camd = Vector((0.3, -1.0, 0.27)).normalized()
        hd = Vector((-0.95, -0.3, -0.04)).normalized()   # its head points left, a little toward you
        nbel = Vector((0.0, -0.55, 0.83))                # its belly faces up, and a little toward you
        nbel = (nbel - hd * nbel.dot(hd)).normalized()
        yb = -nbel                                       # its back (local +Y) rests on the reel
        xb = yb.cross(hd)
        Rm = Matrix((xb, yb, hd)).transposed()
        eu = Rm.to_euler("XYZ")
        c.pose("bug", rx=math.degrees(eu.x), ry=math.degrees(eu.y), rz=math.degrees(eu.z))
        c.scale_pivot("bug", S)
        contact = Vector((0, 0, 2 * RR - 0.05))
        target = contact - S * (Rm @ Vector((0, 0.9 if rb else 0.82, -0.04 if rb else -0.02)))   # the middle of its shell sits on the rims
        c.move_pivot("bug", dx=target.x - piv0.x, dy=target.y - piv0.y, dz=target.z - piv0.z)

        def flipped(p):
            """Where a point of the standing beetle ends up once it is flipped onto the reel."""
            return target + S * (Rm @ (Vector(p) - piv0))
        # its head turns to look at you, dizzy: the turn round its own long axis that best faces the camera
        best, best_d = 0, -2.0
        for deg in range(-80, 81, 2):
            a = math.radians(deg)
            face = Rm @ Vector((math.sin(a), -math.cos(a), 0.0))
            if face.dot(camd) > best_d:
                best, best_d = deg, face.dot(camd)
        c.pose("neck", rz=best * 0.85)
        # the film it unspooled on the way, trailing out behind the reel and curling up at the end
        film_ribbon(c, "film", [(0.3, 0.0, RR - RF + 0.02), (0.85, -0.05, 0.12), (1.5, -0.2, 0.03), (2.2, -0.5, 0.03),
                                (2.85, -0.9, 0.03), (3.45, -1.1, 0.03), (4.0, -1.12, 0.05), (4.4, -1.05, 0.12)], 0.85,
                    (FILMB, FRAMEW, HOLEW))
        for k, (a0, a1) in enumerate(((198, 246), (288, 336), (-6, 34))):   # the reel spinning
            speed_arc(c, "spin%d" % k, tuple(WC + Vector((0, -HW - 0.25, 0))), RR + 0.42, a0, a1, 0.05, INK, "root")
        for k, z in enumerate((1.2, 1.95, 2.7)):     # it was rolling to the left: motion lines behind it
            x0 = 2.3 + 0.15 * k
            c.tube("whoosh%d" % k, [(x0, -0.7, z), (x0 + 0.45, -0.7, z), (x0 + 0.9, -0.7, z)], 0.035, INK, "root",
                   radii=[0.2, 1.0, 0.2])
        for nm in ("hL", "mR", "fL", "fR"):          # little kick marks by four feet
            q = flipped(kick_tips[nm])
            speed_arc(c, "kick_" + nm, tuple(q), 0.34, 20, 120, 0.026, INK, "root", plane=(0, 0, 0))
        DROP = mat("#9ED8FF", rough=0.06, coat=1.0)
        hpos = flipped(P(0, -0.5, 3.0))
        for k, off in enumerate(((-0.5, -0.35, 0.4), (0.25, -0.45, 0.6))):
            if BEAUTY and ALIVE:
                break   # alive: the dizzy stars circle there instead
            c.ball("sweat%d" % k, (0.09, 0.07, 0.13), tuple(hpos + Vector(off)), DROP, "root", rot=(0, 30 * (1 - 2 * k), 0),
                   seg=12, rings=8)
        mpos = flipped(P(0, -0.6, 2.42))
        for k, off in enumerate(((0.1, -0.4, 0.6), (-0.45, -0.3, 0.95), (0.4, -0.35, 1.2), (-0.1, -0.5, 1.5))):   # the snack, flying out
            c.popcorn("spill%d" % k, tuple(mpos + Vector(off)), 0.2, "root", rng)
        if BEAUTY and ALIVE:   # "more alive" (p10): a 1.2x head (bigger dizzy eyes), and ONE strong effect: it is
            # seeing stars, a ring of glowing stars circling its dizzy head (an impact burst behind it was hidden by the shell)
            c.scale_pivot("head", 1.4 if rb else 1.2)
            bpy.context.view_layer.update()
            Rv, Uv = screen_axes(camd)
            hc = posed(c, "head", P(0, -0.35, 2.85)) + Uv * 0.3
            DIZZY = mat("#FFD83A", rough=0.35, emit=2.6, emit_hex="#FFC21A", name="scar_dizzy")
            T = c.M(tuple(hc), (24, 0, 0))   # a level ring tipped toward you so it opens into an oval
            Ro = 1.5 if rb else 1.25
            for i in range(5):
                a = 2 * math.pi * i / 5 + 0.5
                p = T @ Vector((Ro * math.cos(a), Ro * math.sin(a), 0))
                sz = 0.3 if math.sin(a) < 0 else 0.23   # the near half bigger
                c.prism("dizzystar%d" % i, star_pts(sz), sz * 0.4, tuple(p), DIZZY, "root", rot=(0, 18 * i, 0), bevel=sz * 0.12)
            for k in range(30):
                a = 2 * math.pi * k / 30
                p = T @ Vector((Ro * math.cos(a), Ro * math.sin(a), 0))
                c.ball("dizzydot%d" % k, 0.032, tuple(p), DIZZY, "root", seg=6, rings=4)
    return {"rarity": "RARE", "name": "Tonf Tonf Scarabeo", "gag": "TONF!", "cam": (0.3, -1.0, 0.27), "exposure": 0.4}


# ---------------------------------------------------------------- Ops Ops Pipistrello (Epic)

def build_pipistrello(c, hero=False):
    """Fruit bat whose ears are surround speakers. It watches every film hanging upside down from the top of its velvet
    seat, so... OPS! Its bucket is upside down too and the popcorn pours straight out. It saves one kernel: on its nose."""
    GZ = 6.6                      # top of the backrest: the bat's feet grip it
    # second pass: midnight-blue velvet, so the seat steps back and the warm bat in front of it is the star
    RED = mat("#2A3B85", rough=0.62, sheen=0.9)
    REDD = mat("#17235A", rough=0.7, sheen=0.6)
    SEATD = mat("#2C2A33", rough=0.45, coat=0.3)
    SEATM = mat("#3D3946", rough=0.4, coat=0.4)
    BRASS = mat("#D9A940", rough=0.3, metal=0.9, coat=0.3)
    # ---- the seat (not posed)
    c.box("backrest", (2.3, 0.5, GZ - 1.9), (0, 0.55, (GZ + 1.9) / 2), RED, "root", bevel=0.22, segs=4)
    for k, x in enumerate((-0.42, 0.42)):   # channel seams
        c.box("seamv%d" % k, (0.05, 0.04, GZ - 2.7), (x, 0.29, (GZ + 2.3) / 2), REDD, "root", bevel=0.02, segs=1)
    c.box("seamh", (2.0, 0.04, 0.05), (0, 0.29, 3.1), REDD, "root", bevel=0.02, segs=1)
    c.box("backshell", (2.2, 0.12, GZ - 2.1), (0, 0.84, (GZ + 2.0) / 2), SEATD, "root", bevel=0.05, segs=2)
    c.box("cushion", (2.4, 1.8, 0.5), (0, -0.45, 1.75), RED, "root", bevel=0.2, segs=4)
    c.box("seatpan", (2.2, 1.5, 0.25), (0, -0.35, 1.38), SEATD, "root", bevel=0.06, segs=2)
    for s, n in ((1, "R"), (-1, "L")):
        c.box("stand" + n, (0.22, 2.0, 2.65), (1.42 * s, -0.25, 1.325), SEATD, "root", bevel=0.08, segs=2)
        c.box("armrest" + n, (0.36, 2.1, 0.2), (1.42 * s, -0.32, 2.75), SEATM, "root", bevel=0.08, segs=3)
    c.torus("cupholder", 0.2, 0.04, (1.42, -1.27, 2.88), SEATM, "root", seg=24, rseg=8)
    c.cyl("cupwell", 0.17, 0.32, (1.42, -1.27, 2.72), SEATD, "root", seg=20, bevel=0.02)
    c.box("plate", (0.5, 0.04, 0.24), (0, 0.27, 2.32), BRASS, "root", bevel=0.03, segs=2)
    c.text("platenum", "F7", (0, 0.245, 2.32), 0.17, SEATD, "root")
    # ---- the bat, built standing on the backrest top and then flipped to hang from it
    FUR = mat("#8C5E46", rough=0.8, sheen=0.7)
    MANTLE = mat("#F0B04E", rough=0.8, sheen=0.8)
    FACE = mat("#BC8259", rough=0.7, sheen=0.6)
    MUZ = mat("#70432F", rough=0.6, sheen=0.4)
    WING = mat("#A86E66", rough=0.5, sheen=0.4)
    BONE = mat("#4A302A", rough=0.5)
    EARIN = mat("#C98A8F", rough=0.6, sheen=0.3)
    CLAW = mat("#F1E8D8", rough=0.35, coat=0.4)
    SPK = mat("#1E1D24", rough=0.5)
    SILVER = mat("#D5DAE2", rough=0.25, metal=0.85, coat=0.3)
    GLOW = mat("#3EE6FF", rough=0.3, emit=1.6)
    rng = random.Random(41)
    # "more alive" (p10): a 1.2x head pulled up into the ruff (so the big ears clear the seat), and ONE strong effect
    # made bigger: a whole waterfall of popcorn fanning out as it falls, splashing off a bigger heap with bounce lines
    alive = BEAUTY and hero and ALIVE
    c.pivot("bat", (0, 0.32, GZ), "root")

    def B(x, y, h):    # a point h above the backrest top, in the standing frame
        return (x, y, GZ + h)
    c.pivot("hips", B(0, -0.3, 0.62), "bat")
    c.pivot("spine", B(0, -0.4, 1.3), "hips")
    c.pivot("head", B(0, -0.6, 2.4), "spine")
    c.pivot("mouth", B(0, -1.5, 2.45), "head")
    # chibi build: a small body, a golden ruff, a big fox-like head
    c.ball("body", (0.66, 0.58, 0.8), B(0, -0.4, 1.3), FUR, "spine", seg=32, rings=18)
    c.ball("mantle", (0.78, 0.68, 0.42), B(0, -0.48, 2.05), MANTLE, "spine", seg=28, rings=14)
    for k in range(10):
        a = 2 * math.pi * k / 10
        c.ball("ruff%d" % k, 0.2, B(0.72 * math.cos(a), -0.48 + 0.58 * math.sin(a), 1.9 + 0.05 * math.sin(3 * a)), MANTLE,
               "spine", seg=12, rings=8)
    c.ball("head", (0.82, 0.74, 0.76), B(0, -0.6, 2.8), FACE, "head", seg=32, rings=18)
    c.ball("muzzle", (0.32, 0.5, 0.26), B(0, -1.3, 2.6), MUZ, "head", seg=24, rings=14)   # a long fox snout
    c.ball("nose", (0.13, 0.08, 0.095), B(0, -1.77, 2.68), mat("#1F1414", rough=0.3, coat=0.6), "head", seg=14, rings=8)
    for s, n in ((1, "L"), (-1, "R")):
        if hero:   # cross-eyed at the one kernel it saved: big eyes
            c.eye("eye" + n, B(0.36 * s, -1.16, 3.0), 0.32, "head", yaw=20 * s, pupil=0.46, look=(-0.65 * s, -0.6), iris="#5A3A22")
            c.brow("brow" + n, B(0.38 * s, -1.0, 3.42), 0.3, -14 * s, 0.065, BONE, "head", yaw=22 * s)
        else:
            c.eye("eye" + n, B(0.35 * s, -1.18, 2.97), 0.3, "head", yaw=20 * s, pupil=0.62, look=(0.0, -0.2), iris="#5A3A22",
                  lid=0.3, lid_mat=FACE)
            c.brow("brow" + n, B(0.37 * s, -1.02, 3.36), 0.28, 6 * s, 0.06, BONE, "head", yaw=22 * s)
        # the ears are surround speakers: tall pointed ears turned out to the side, a speaker set in each
        Wear = (Matrix.Translation(Vector(B(0.55 * s, -0.55, 3.3))) @ Matrix.Rotation(math.radians(35 * s), 4, "Z")
                @ Matrix.Rotation(math.radians(28 * s), 4, "Y"))
        c.ball("ear" + n, (0.36, 0.12, 0.56), None, FUR, "head", W=Wear @ Matrix.Translation(Vector((0, 0.06, 0.42))), seg=24,
               rings=12)
        c.cyl("eartip" + n, 0.22, 0.45, None, FUR, "head", r2=0.0, seg=16, bevel=0.0,
              W=Wear @ Matrix.Translation(Vector((0, 0.06, 0.98))))
        c.ball("earin" + n, (0.28, 0.06, 0.44), None, EARIN, "head", W=Wear @ Matrix.Translation(Vector((0, -0.03, 0.45))),
               seg=20, rings=10)
        Ws = Wear @ Matrix.Translation(Vector((0, -0.08, 0.4))) @ Matrix.Rotation(math.radians(90), 4, "X")
        c.cyl("spk" + n, 0.22, 0.06, None, SPK, "head", seg=32, bevel=0.015, W=Ws)
        c.torus("spkrim" + n, 0.22, 0.035, None, SILVER, "head", W=Ws @ Matrix.Translation(Vector((0, 0, 0.03))), seg=40, rseg=8)
        c.ball("spkcap" + n, (0.08, 0.08, 0.04), None, GLOW, "head", W=Ws @ Matrix.Translation(Vector((0, 0, 0.035))), seg=16,
               rings=8)
        # sturdy little legs up to the backrest top; the toe claws hook over its back edge
        foot = B(0.26 * s, 0.4, -0.04)
        c.tube("leg" + n, [B(0.3 * s, -0.25, 0.62), B(0.28 * s, 0.1, 0.22), foot], 0.13, FUR, "bat", radii=[1.0, 0.85, 0.75])
        c.ball("foot" + n, (0.17, 0.2, 0.11), foot, FUR, "bat", seg=14, rings=8)
        for k in (-1, 0, 1):
            x = 0.26 * s + 0.08 * k
            c.tube("toe%s%d" % (n, k + 1), [B(x, 0.47, -0.1), B(x, 0.78, -0.08), B(x, 0.95, 0.12)], 0.05, CLAW, "bat",
                   radii=[1.0, 0.8, 0.3])
    if hero:
        c.ball("mouthO", (0.14, 0.07, 0.17), B(0, -1.63, 2.4), M_MOUTH(), "mouth", seg=16, rings=10)
        c.ball("tongueO", (0.085, 0.035, 0.055), B(0, -1.68, 2.31), M_TONGUE(), "mouth", seg=10, rings=6)
    else:
        c.smile("smile", B(0, -1.72, 2.47), 0.3, 0.07, 0.024, M_PUPIL(), "mouth")
        for k in (-1, 1):
            c.cyl("fang%d" % (k + 1), 0.04, 0.1, B(0.09 * k, -1.71, 2.41), CLAW, "mouth", r2=0.0, seg=8, bevel=0.0,
                  rot=(180, 0, 0))

    def folded_wing(n, s):
        """A folded wing wraps the side of the body like a cape; its thumb claw pokes out by the chin."""
        c.ball("wingf" + n, (0.3, 0.56, 0.9), B(0.68 * s, -0.4, 1.35), WING, "spine", rot=(0, -8 * s, 0), seg=24, rings=14)
        c.tube("forearm" + n, [B(0.8 * s, -0.56, 0.55), B(0.92 * s, -0.62, 1.35), B(0.74 * s, -0.78, 2.15)], 0.07, BONE, "spine")
        c.cyl("thumb" + n, 0.055, 0.18, None, CLAW, "spine", r2=0.0, seg=8, bevel=0.0,
              W=Matrix.Translation(Vector(B(0.7 * s, -0.84, 2.26))) @ facing((-0.3 * s, -0.4, 1.0)))
    def spread_wing(tag, f, pts):
        """A wing opened out: arm, forearm, three long fingers and the membrane between them (f = 1 or -1 mirrors x)."""
        S, E, Wr, F1, F2, F3, A, A2 = [Vector(B(f * x, y, h)) for (x, y, h) in pts]
        c.tube("uparm" + tag, [tuple(S), tuple(S.lerp(E, 0.5) + Vector((0, -0.05, 0.08))), tuple(E)], 0.09, FUR, "spine")
        c.tube("forearm" + tag, [tuple(E), tuple(E.lerp(Wr, 0.5) + Vector((0, -0.04, 0.06))), tuple(Wr)], 0.07, BONE, "spine")
        for k, F in enumerate((F1, F2, F3)):
            c.tube("finger%s%d" % (tag, k), [tuple(Wr), tuple(Wr.lerp(F, 0.5) + Vector((0, 0.02, 0.0))), tuple(F)], 0.045, BONE,
                   "spine", radii=[1.0, 0.8, 0.5])

        def scallop(P, Q, k=0.22):
            return P.lerp(Q, 0.5).lerp(Wr, k)
        outline = [S, E, Wr, F1, scallop(F1, F2), F2, scallop(F2, F3), F3, scallop(F3, A, 0.15), A, A2]
        membrane(c, "wing" + tag, [tuple(p) for p in outline], WING, "spine", thick=0.035)
        return Wr
    if not hero:
        folded_wing("L", 1)
        folded_wing("R", -1)
    else:
        # OPS!: one wing flung open in surprise (it shows the bat shape at a glance)...
        WrL = spread_wing("L", -1, [(-0.58, -0.45, 1.85), (-1.22, -0.74, 1.78), (-1.86, -0.9, 2.3), (-2.5, -0.7, 1.35),
                                    (-2.32, -0.5, 0.48), (-1.45, -0.32, 0.02), (-0.3, 0.0, 0.3), (-0.6, -0.3, 0.95)])
        c.tube("thumbL", [tuple(WrL), B(1.98, -1.22, 2.42), B(2.16, -1.3, 2.5)], 0.045, CLAW, "spine", radii=[1.0, 0.8, 0.35])
        # ...and the other spread out to the side, holding the bucket "the right way up" for an upside-down bat
        Wr = spread_wing("X", 1, [(-0.58, -0.45, 1.85), (-1.2, -0.72, 1.62), (-1.8, -0.86, 2.0), (-2.28, -0.62, 0.9),
                                  (-1.9, -0.45, 0.25), (-1.18, -0.3, 0.06), (-0.3, 0.0, 0.3), (-0.6, -0.3, 0.95)])
        BC = Vector(B(-2.22, -0.92, 1.68))    # bottom centre of the bucket in the standing frame
        lathe(c, "bucket", [(0.3, 0.0), (0.33, 0.08), (0.46, 0.8), (0.5, 0.86)],
              radial_stripes_mat("bat_bucket", "#E8213C", "#FFFFFF", n=8), "spine", W=Matrix.Translation(BC), seg=40, solid=0.03)
        c.tube("thumbX", [tuple(Wr), B(-1.92, -1.24, 2.02), B(-2.12, -1.33, 2.06)], 0.045, CLAW, "spine", radii=[1.0, 0.8, 0.35])
        c.popcorn("nosekernel", B(0, -1.92, 2.68), 0.2, "head", rng)
    if alive:   # in the standing frame, before the flip: "down" here is up toward the backrest once it hangs
        c.scale_pivot("head", 1.2)
        c.move_pivot("head", dz=-0.25)
    c.pose("bat", ry=180)
    if hero and alive:
        # ---- OPS!, bigger: a waterfall of popcorn that fans out as it falls and splashes off a bigger heap
        top = Vector((2.22, -0.92, GZ - 1.68 - 0.86 - 0.08))
        for k in range(34):
            t = k / 33.0
            z = top.z - (top.z - 0.45) * t ** 1.35
            w = 0.07 + 0.42 * t * t
            p = Vector((top.x + rng.uniform(-w, w), top.y + rng.uniform(-w, w) * 0.7, z))
            c.popcorn("pour%d" % k, tuple(p), 0.2 + 0.04 * rng.random(), "root", rng)
        for k in range(42):   # a bigger heap
            r = 0.85 * math.sqrt(rng.random())
            a = rng.uniform(0, 2 * math.pi)
            h = 0.62 * (1 - r / 0.85) + 0.1
            c.popcorn("heap%d" % k, (top.x + r * math.cos(a), top.y + r * math.sin(a), h), 0.21, "root", rng)
        CAMv = Vector((0.42, -1.0, 0.22)).normalized()
        Rv, Uv = screen_axes(CAMv)
        BOUNCE = mat("#FFF4D6", rough=0.4, emit=1.3, name="bat_bounce")
        hp = Vector((top.x, top.y, 0.8))
        for k in range(9):   # the splash: kernels bounced up and out off the heap, each trailing a little bounce line
            a = math.radians(18 + 144 * k / 8.0)
            d = Rv * math.cos(a) + Uv * math.sin(a) * 0.8
            dist = 0.8 + 0.35 * (k % 3)
            q = hp + d * dist + Uv * 0.25 - CAMv * 0.2
            c.popcorn("splash%d" % k, tuple(q), 0.19, "root", rng)
            c.tube("bounce%d" % k, [tuple(hp + d * 0.32), tuple(hp + d * (dist * 0.55) + Uv * 0.32), tuple(q - d * 0.2)], 0.028,
                   BOUNCE, "root", radii=[0.2, 1.0, 0.5])
        BUTTER = mat("#FFE8A3", rough=0.3, emit=3.0, emit_hex="#FFD24A", name="bat_butter_glint")
        for k, (zf, dx, sz) in enumerate(((0.2, 0.35, 0.16), (0.45, -0.4, 0.14), (0.7, 0.5, 0.15), (0.88, -0.55, 0.13))):
            star4(c, "butterglint%d" % k, tuple(Vector((top.x, top.y, top.z - (top.z - 0.6) * zf)) + Rv * dx - CAMv * 0.3), sz,
                  BUTTER, "root", rot=(0, 25 * k, 0))
        for k, p in enumerate(((1.2, -1.75, 0.08), (3.15, -1.5, 0.08), (2.9, -0.15, 0.08), (0.6, -1.05, 2.06))):
            c.popcorn("stray%d" % k, p, 0.19, "root", rng)
    elif hero:
        # ---- OPS!: the popcorn pours out of the upturned bucket (world space, below the bucket's mouth)
        top = Vector((2.22, -0.92, GZ - 1.68 - 0.86 - 0.08))
        for k in range(20):
            t = k / 19.0
            z = top.z - (top.z - 0.4) * t ** 1.6
            p = Vector((top.x + rng.uniform(-0.06, 0.06) * (1 + 2 * t), top.y + rng.uniform(-0.06, 0.06) * (1 + 2 * t), z))
            c.popcorn("pour%d" % k, tuple(p), 0.2 + 0.03 * rng.random(), "root", rng)
        for k in range(30):   # the heap on the floor
            r = 0.68 * math.sqrt(rng.random())
            a = rng.uniform(0, 2 * math.pi)
            h = 0.5 * (1 - r / 0.68) + 0.1
            c.popcorn("heap%d" % k, (2.22 + r * math.cos(a), -0.92 + r * math.sin(a), h), 0.21, "root", rng)
        for k, p in enumerate(((1.2, -1.75, 0.08), (3.0, -1.5, 0.08), (2.9, -0.2, 0.08), (0.6, -1.05, 2.06), (1.45, -0.7, 2.9))):
            c.popcorn("stray%d" % k, p, 0.19, "root", rng)
    return {"rarity": "EPIC", "name": "Ops Ops Pipistrello", "gag": "OPS!", "cam": (0.42, -1.0, 0.22), "exposure": 0.45}


# ---------------------------------------------------------------- Glu Glu Tricheco (Legendary)

def crumple(H, seed, crush, lobes=3):
    """A lathe() warp that pinches a cup inward round its middle, unevenly, like a paper cup sucked flat."""
    rr = random.Random(seed)
    p1, p2 = rr.uniform(0, 2 * math.pi), rr.uniform(0, 2 * math.pi)

    def warp(r, z, a):
        zn = min(1.0, max(0.0, z / H))
        w = math.sin(math.pi * zn) ** 1.2
        g = 0.5 + 0.35 * math.cos(lobes * a + 5.0 * zn + p1) + 0.15 * math.cos(5 * a - 7.0 * zn + p2)
        return r * (1.0 - crush * w * g)
    return warp


def build_tricheco(c, hero=False):
    """Walrus whose tusks are bendy straws, each stuck in a mega slushie. GLU GLU! Both gone in one go, the cups sucked
    flat... and BRAIN FREEZE: a frozen head, eyes squeezed shut, teeth chattering, flippers pressed to its temples."""
    skeleton(c, hips=(0, 0.3, 1.6), spine=(0, 0.3, 3.0), neck=(0, -0.1, 4.7), head=(0, -0.45, 5.4), mouth=(0, -1.6, 4.8),
             arm=(1.72, -0.25, 3.9), leg=(1.4, -0.5, 0.3), tail=(0, 1.8, 0.6))
    SKIN_HEX = "#C98B6B"
    SKIN = mat(SKIN_HEX, rough=0.6, sheen=0.5)
    SKIND = mat("#A86B50", rough=0.65, sheen=0.4)
    BELLY = mat("#DDA687", rough=0.6, sheen=0.5)
    PAD = mat("#EBC4A6", rough=0.6, sheen=0.6)
    NOSEM = mat("#7E4A38", rough=0.45, coat=0.3)
    DOT = mat("#7A4A36", rough=0.5)
    BRISTLE = mat("#FFF4DF", rough=0.4)
    ICE = mat("#D6F2FF", rough=0.12, coat=1.0, emit=0.15)
    SNOW = mat("#FFFFFF", rough=0.5, emit=0.4, name="walrus_snow")
    STRAW = ramp_mat("walrus_straw", ["#FFFFFF", "#E8213C"], axis=(0.55, 0.2, 1.0), freq=16.0, mode="STRIPES", rough=0.3)
    RING = mat("#F4F1EA", rough=0.35, coat=0.3)
    LID = clear_mat("#EAF6FF", 0.3, name="walrus_lid")
    rng = random.Random(64)
    alive = BEAUTY and hero and ALIVE   # "more alive" test (2026-12-25): a bigger face, a pose caught mid-freeze, one strong effect
    Hc, Hr = Vector((0, -0.45, 5.75)), (1.25, 1.15, 1.05)
    # ---- a big soft pear of a body, sitting heavily
    c.ball("body", (2.0, 1.75, 2.6), (0, 0.3, 2.55), SKIN, "spine", seg=40, rings=22)
    c.ball("seat", (1.7, 1.5, 0.75), (0, 0.3, 0.7), SKIN, "hips", seg=32, rings=16)
    c.ball("belly", (1.4, 1.0, 1.85), (0, -0.62, 2.3), BELLY, "spine", seg=40, rings=22)
    if BEAUTY:   # beauty pass: a walrus is all blubber. Broad shoulders and heavy side rolls (the plush step fuses them
        # into one fleshy body) and soft horizontal skin folds in the bump
        for s in (1, -1):
            c.ball("shoulder%d" % (s + 1), (1.0, 0.95, 0.85), (1.12 * s, 0.42, 3.6), SKIN, "spine", seg=24, rings=14)
            c.ball("sideroll%d" % (s + 1), (0.95, 0.9, 0.6), (1.32 * s, 0.25, 1.55), SKIN, "spine", seg=24, rings=14)
        c.ball("backroll", (1.5, 0.8, 0.7), (0, 1.5, 2.0), SKIN, "spine", seg=24, rings=14)
        for m_, k_ in ((SKIN, 0.3), (SKIND, 0.22), (BELLY, 0.18)):
            skin_folds(m_, strength=k_)
    for k, (z, R) in enumerate(((4.55, 1.28), (4.05, 1.63))):   # neck folds
        c.torus("fold%d" % k, R, 0.07, None, SKIND, "spine",
                W=Matrix.Translation(Vector((0, 0.3, z))) @ Matrix.Diagonal((1.0, 0.875, 1.0, 1.0)), seg=48, rseg=8)
    for s, n in ((1, "L"), (-1, "R")):
        c.ball("rflip" + n, (0.8, 0.45, 0.13), (1.45 * s, -0.75, 0.1), SKIND, "leg" + n, rot=(0, 0, -32 * s), seg=24, rings=10)
    # ---- head: small eyes up high, a huge whiskery moustache
    if hero:   # brain freeze: the top of its head has turned to ice
        HEAD = ramp_mat("walrus_frosthead", [(0.0, SKIN_HEX), (0.45, SKIN_HEX), (0.6, "#BFE6FF"), (1.0, "#F4FCFF")],
                        axis=(0, 0, 1.0), mode="GRADIENT", rough=0.35, sheen=0.3)
    else:
        HEAD = SKIN
    c.ball("head", Hr, tuple(Hc), HEAD, "head", seg=40, rings=22)
    BR = BRISTLE
    for s, n in ((1, "L"), (-1, "R")):
        Pc, Pr = Vector((0.48 * s, -1.5, 5.25)), (0.6, 0.5, 0.5)
        c.ball("pad" + n, Pr, tuple(Pc), PAD, "head", seg=28, rings=16)
        for i, (ax, az) in enumerate(((0.25, 0.25), (0.55, 0.2), (0.82, 0.1), (0.35, -0.05), (0.65, -0.12), (0.2, -0.3),
                                      (0.5, -0.35), (0.78, -0.3))):
            p, nrm = on_ellipsoid(Pc, Pr, Vector((ax * s, -1.0, az)))
            c.ball("dot%s%d" % (n, i), 0.035, tuple(p), DOT, "head", seg=8, rings=6)
        for i, (ax, az) in enumerate(((0.15, -0.5), (0.45, -0.55), (0.75, -0.45), (0.95, -0.3))):   # bristles
            p, nrm = on_ellipsoid(Pc, Pr, Vector((ax * s, -0.8, az)))
            e = p + Vector((0.03 * s * (i + 1), -0.12, -0.3))
            c.tube("bristle%s%d" % (n, i), [tuple(p), tuple(p.lerp(e, 0.5) + Vector((0, -0.03, 0))), tuple(e)], 0.03, BR,
                   "head", radii=[1.0, 0.8, 0.35])
        if alive:   # a bigger, harder squeeze and strained brows that read on a phone
            chevron_eye(c, "eye" + n, (0.62 * s, -1.42, 6.14), 0.38, s, M_PUPIL(), "head", yaw=24 * s, thick=0.075)
            c.brow("brow" + n, (0.64 * s, -1.13, 6.52), 0.44, 26 * s, 0.09, ICE, "head", yaw=26 * s)
        elif hero:
            chevron_eye(c, "eye" + n, (0.6 * s, -1.4, 6.12), 0.3, s, M_PUPIL(), "head", yaw=24 * s, thick=0.055)
            c.brow("brow" + n, (0.62 * s, -1.12, 6.46), 0.36, 18 * s, 0.075, ICE, "head", yaw=26 * s)
        else:
            c.eye("eye" + n, (0.6 * s, -1.34, 6.12), 0.2, "head", yaw=24 * s, pupil=0.7, look=(0.0, 0.0), iris="#4A2C1E")
            c.brow("brow" + n, (0.62 * s, -1.12, 6.42), 0.3, 8 * s, 0.06, SKIND, "head", yaw=26 * s)
    c.ball("nosepad", (0.42, 0.32, 0.22), (0, -1.58, 5.68), PAD, "head", seg=24, rings=12)
    for s in (1, -1):
        c.ball("nostril%d" % (s + 1), (0.07, 0.035, 0.045), (0.14 * s, -1.86, 5.74), NOSEM, "head", rot=(0, 0, -20 * s), seg=10,
               rings=6)
    c.ball("chin", (0.5, 0.4, 0.26), (0, -1.35, 4.55), SKIN, "mouth", seg=24, rings=12)
    if alive:   # a wide, chattering grimace
        c.box("mouthback", (1.02, 0.05, 0.36), (0, -1.74, 4.68), M_MOUTH(), "mouth", bevel=0.07, segs=2)
        c.box("teeth", (0.92, 0.06, 0.26), (0, -1.79, 4.68), mat("#FFFDF5", rough=0.3, coat=0.5), "mouth", bevel=0.035, segs=2)
        for k in range(6):
            c.box("toothgap%d" % k, (0.014, 0.07, 0.26), (-0.46 + 0.92 * (k + 1) / 7.0, -1.8, 4.68), M_PUPIL(), "mouth", bevel=0.0)
        c.box("teethline", (0.92, 0.07, 0.014), (0, -1.8, 4.68), M_PUPIL(), "mouth", bevel=0.0)
    elif hero:   # teeth chattering
        c.box("mouthback", (0.78, 0.05, 0.24), (0, -1.74, 4.73), M_MOUTH(), "mouth", bevel=0.06, segs=2)
        c.box("teeth", (0.68, 0.06, 0.15), (0, -1.79, 4.73), mat("#FFFDF5", rough=0.3, coat=0.5), "mouth", bevel=0.03, segs=2)
        for k in range(5):
            c.box("toothgap%d" % k, (0.012, 0.07, 0.15), (-0.27 + 0.135 * k, -1.8, 4.73), M_PUPIL(), "mouth", bevel=0.0)
        c.box("teethline", (0.68, 0.07, 0.012), (0, -1.8, 4.73), M_PUPIL(), "mouth", bevel=0.0)
    # ---- front flippers
    for s, n in ((1, "L"), (-1, "R")):
        sh = Vector((1.72 * s, -0.25, 3.9))
        if hero:   # pressed to its temples, elbows out: a clear "<" of an arm, not a floppy ear
            el, wr = Vector((2.3 * s, -0.95, 4.35)), Vector((1.35 * s, -1.05, 5.56))
            pts = catmull([sh, el, wr], 5)
            c.tube("arm" + n, [tuple(p) for p in pts], 0.3, SKIN, "arm" + n,
                   radii=[1.0 - 0.35 * i / (len(pts) - 1) for i in range(len(pts))])
            L = Vector((-0.2 * s, 0.3, 1.0)).normalized()
            Wf = Matrix.Translation(wr + L * 0.45) @ frame_zx(L, (s, -0.25, 0.0))
            FR = (0.14, 0.36, 0.55)
            c.ball("flipper" + n, FR, None, SKIND, "arm" + n, W=Wf, seg=24, rings=12)

            def on_back(y, z):   # a point on the outer face of the flipper
                return Wf @ Vector((FR[0] * math.sqrt(max(0.0, 1 - (y / FR[1]) ** 2 - (z / FR[2]) ** 2)) + 0.005, y, z))
            for k in (-1, 0, 1):   # finger ridges
                c.tube("ridge%s%d" % (n, k + 2), [tuple(on_back(0.14 * k, -0.3)), tuple(on_back(0.17 * k, 0.05)),
                                                  tuple(on_back(0.19 * k, 0.38))], 0.028, SKIN, "arm" + n, radii=[0.5, 1.0, 0.5])
        else:      # hugging its two slushies
            el, fp = Vector((2.1 * s, -1.1, 3.2)), Vector((2.02 * s, -2.35, 2.25))
            c.tube("arm" + n, [tuple(sh), tuple(el), tuple(fp)], 0.32, SKIN, "arm" + n, radii=[1.0, 0.8, 0.6])
            c.ball("flipper" + n, (0.18, 0.45, 0.6), tuple(fp), SKIND, "arm" + n, rot=(10, 0, 8 * s), seg=24, rings=12)
    if alive:   # the freeze hits mid-gulp: it jolts back and sways, one back flipper curls up off the cold floor, and a
        # bigger head keeps the squeezed face readable on a phone (the flippers move out to stay on its temples)
        c.pose("spine", rx=-5, ry=6)
        c.pose("head", rx=6)
        c.scale_pivot("head", 1.12)
        for nm, s in (("armL", 1), ("armR", -1)):
            c.move_pivot(nm, dx=0.18 * s, dy=-0.04)
        bpy.context.view_layer.update()
    # ---- the tusks are bendy straws, each one down into a mega slushie
    H = 2.7
    for s, n, band_hex, slush_hex in ((1, "L", "#2E7DE0", "#36A5FF"), (-1, "R", "#E8213C", "#FF4B5C")):
        P = [(0.36 * s, -1.75, 4.95), (0.4 * s, -1.98, 4.45), (0.5 * s, -2.12, 4.0), (0.8 * s, -2.3, 3.7), (1.12 * s, -2.42, 3.52),
             (1.27 * s, -2.45, 3.15), (1.3 * s, -2.45, 2.2)]
        spar = "head"
        if alive:   # after the pose the straws run in world space, from the posed mouth down into the cups
            P = [tuple(posed(c, "head", P[0])), tuple(posed(c, "head", P[1]))] + P[3:]
            spar = "root"
        path = catmull(P, 6)
        c.tube("straw" + n, [tuple(p) for p in path], 0.11, STRAW, spar, order=3)
        for k in range(7):   # the bendy part
            i = 11 + k
            tng = (path[i + 1] - path[i - 1]).normalized()
            c.torus("bend%s%d" % (n, k), 0.118, 0.024, None, RING, spar, W=Matrix.Translation(path[i]) @ facing(tng), seg=16,
                    rseg=6)
        base = Vector((1.3 * s, -2.45, 0.0))
        band = ramp_mat("walrus_band_" + n, [(0.0, "#FAFAF7"), (0.2, "#FAFAF7"), (0.205, band_hex), (0.8, band_hex),
                                            (0.805, "#FAFAF7"), (1.0, "#FAFAF7")], axis=(0, 0, 1.0 / H), mode="GRADIENT",
                        rough=0.45)
        prof = [(0.5 + 0.24 * k / 14.0, H * k / 14.0) for k in range(15)]
        lathe(c, "cup" + n, prof, band, "root", W=Matrix.Translation(base), seg=48, solid=0.03,
              warp=crumple(H, 7 + s, 0.58, lobes=4) if hero else None)   # sucked flat in the served frame
        c.torus("cuprim" + n, 0.75, 0.045, tuple(base + Vector((0, 0, H))), RING, "root", seg=48, rseg=8)
        dome = [(0.76, 0.0), (0.745, 0.12), (0.69, 0.26), (0.58, 0.39), (0.42, 0.49), (0.22, 0.55), (0.13, 0.56)]
        lathe(c, "dome" + n, dome, LID, "root", W=Matrix.Translation(base + Vector((0, 0, H + 0.02))), seg=48, cap_bottom=False)
        if not hero:   # full to the top
            SL = mat(slush_hex, rough=0.3, coat=0.6, name="walrus_slush_" + n)
            c.ball("slush" + n, (0.7, 0.7, 0.44), tuple(base + Vector((0, 0, H + 0.02))), SL, "root", seg=28, rings=14)
            for k in range(9):
                a = 2 * math.pi * k / 9
                c.ball("slushb%s%d" % (n, k), 0.13, tuple(base + Vector((0.42 * math.cos(a), 0.42 * math.sin(a), H + 0.3))), SL,
                       "root", seg=10, rings=6)
    if hero:
        # ---- BRAIN FREEZE: ice crystals out of its head, icicles on the moustache, snow in the air
        for k in range(8):
            a = 2 * math.pi * k / 8 + rng.uniform(-0.3, 0.3)
            up = rng.uniform(0.62, 0.95)
            d = Vector((math.cos(a) * math.sqrt(1 - up * up), math.sin(a) * math.sqrt(1 - up * up), up))
            p, nrm = on_ellipsoid(Hc, Hr, d)
            tilt = (nrm + Vector((rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), 0.2))).normalized()
            ice_crystal(c, "crystal%d" % k, tuple(p - nrm * 0.05), tuple(tilt), rng.uniform(0.32, 0.58), rng.uniform(0.06, 0.09), ICE,
                        "head")
        ICICLE = mat("#9ED9FF", rough=0.08, coat=1.0, emit=0.3, name="walrus_icicle")
        for k, (x, ln) in enumerate(((-0.8, 0.42), (-0.32, 0.5), (0.32, 0.46), (0.8, 0.4))):   # a frozen moustache
            s = 1 if x > 0 else -1
            Pc = Vector((0.48 * s, -1.5, 5.25))
            p, nrm = on_ellipsoid(Pc, (0.6, 0.5, 0.5), Vector(((x - 0.48 * s) / 0.6, -0.75, -0.75)))
            icicle(c, "icicle%d" % k, tuple(p + Vector((0, 0, 0.03))), ln, 0.075, ICICLE, "head")
        for k, (p, sz) in enumerate((((-1.75, -1.2, 6.95), 0.22), ((1.9, -1.0, 7.0), 0.2), ((-2.1, -1.0, 5.55), 0.16),
                                     ((1.55, -1.6, 7.55), 0.15), ((-1.1, -1.7, 7.5), 0.17))):
            snowflake(c, "flake%d" % k, p, sz, SNOW, "root", rot=(0, 15 * k, 0))
        if alive:   # ONE strong effect: the freeze bursts out of the back of its head as a wide crown of big glowing ice
            # shards with a cold halo behind them, plus shiver marks at its sides
            BURST = mat("#BCEBFF", rough=0.06, coat=1.0, emit=1.6, emit_hex="#5CC6FF", name="walrus_burst")
            r3 = random.Random(77)
            bpy.context.view_layer.update()
            camd = Vector((0.4, -1.0, 0.25)).normalized()   # the card camera; the fan opens in its picture plane
            rgt = Vector((0, 0, 1)).cross(camd).normalized()
            upv = camd.cross(rgt).normalized()
            hcw = posed(c, "head", tuple(Hc))
            for k in range(11):
                a = math.radians(-112 + 224 * k / 10.0 + r3.uniform(-5, 5))
                d = (rgt * math.sin(a) + upv * math.cos(a) - camd * 0.3).normalized()
                base = hcw + (rgt * math.sin(a) * Hr[0] + upv * math.cos(a) * Hr[2]) * 0.67 - camd * 0.5
                ln = (1.15 + 0.85 * abs(math.sin(a))) * r3.uniform(0.92, 1.08) * (1.0 if k % 2 == 0 else 0.7)
                ice_crystal(c, "burst%d" % k, tuple(base), tuple(d), ln, 0.21 if k % 2 == 0 else 0.14, BURST, "root")
            glow = _glow_mat("aura_freeze", "#8FD8FF", 2.6, [(0.0, 0.85), (0.45, 0.45), (0.8, 0.06), (1.0, 0.0)])
            gob = _glow_disc(c, "aura_freeze", glow, Matrix.Translation(hcw - camd * 1.6) @ facing(camd) @
                             Matrix.Diagonal((2.8, 2.8, 1.0, 1.0)))
            gob.visible_diffuse = False
            SHIV = mat("#8FD0FF", rough=0.3, emit=0.8, name="walrus_shiver")
            mid = posed(c, "spine", (0, 0.3, 4.3))
            for s in (1, -1):
                for k in range(3):
                    x0 = mid.x + s * (2.8 + 0.3 * k)
                    h = 1.0 - 0.22 * k
                    c.tube("shiver%d_%d" % (s + 1, k), [(x0 + s * 0.14 * math.sin(math.pi * t), mid.y - 0.7, mid.z + h * (t - 0.5))
                                                        for t in (0.0, 0.25, 0.5, 0.75, 1.0)], 0.035, SHIV, "root",
                           radii=[0.4, 0.9, 1.0, 0.9, 0.4])
    return {"rarity": "LEGENDARY", "name": "Glu Glu Tricheco", "gag": "GLU GLU!", "cam": (0.4, -1.0, 0.25), "exposure": 0.45}


# ================================================================ wave 5 (2026-12-23)
# Rule as in wave 4: the joke lands at first sight. Every animal here had no hit in either game's wiki
# (Steal a Brainrot and Plants vs Brainrots, full-text search on 2026-12-23). The pufferfish and snake
# drafts were never built: Steal a Brainrot has Puffaball, Hydra Serpent and Cobra Gelato (WAVE-5.md section 3).

def screen_axes(cam):
    """Screen right and up (world) for a card camera direction: props that must read stick out along these."""
    d = Vector(cam).normalized()
    right = (-d).cross(Vector((0, 0, 1))).normalized()
    up = right.cross(-d).normalized()
    return right, up


def posed(c, pivot, p):
    """Where a rest-pose point under `pivot` ends up after c.pose() calls, in the space of props parented to root
    (call bpy.context.view_layer.update() after posing)."""
    w = c.piv[pivot].matrix_world @ c.pivW[pivot].inverted() @ (c.off + Vector(p))
    return c.piv["root"].matrix_world.inverted() @ w


def spot_on(c, name, center, radii, d, r, material, parent, push=-0.012, flat=0.28):
    """A flat round patch (a spot, a band) lying on an ellipsoid, in direction d from its centre."""
    p, n = on_ellipsoid(center, radii, d, push)
    c.ball(name, (r, r * 0.82, r * flat), None, material, parent, W=Matrix.Translation(p) @ facing(n), seg=14, rings=8)


def spots_on_path(c, name, P, radius, n, rmin, rmax, material, parent, rng, front_ok=True):
    """Flat spots scattered over a tube that follows the points P (the same radius all along)."""
    pts = catmull(P, 6)
    for k in range(n):
        i = rng.randrange(1, len(pts) - 1)
        t = (pts[i + 1] - pts[i - 1]).normalized()
        u = t.orthogonal().normalized()
        v = t.cross(u)
        for _ in range(8):
            a = rng.uniform(0, 2 * math.pi)
            nrm = (u * math.cos(a) + v * math.sin(a)).normalized()
            if front_ok or nrm.y > -0.5:
                break
        r = rng.uniform(rmin, rmax)
        c.ball("%s%d" % (name, k), (r, r * 0.8, r * 0.28), None, material, parent,
               W=Matrix.Translation(pts[i] + nrm * (radius - 0.012)) @ facing(nrm), seg=12, rings=8)


def droplet(c, name, p, d, r, material, parent="root"):
    """A falling drop: a ball with a cone tail pointing back along d."""
    d = Vector(d).normalized()
    c.ball(name, r, tuple(p), material, parent, seg=14, rings=10)
    c.cyl(name + "_tail", r * 0.92, r * 2.0, None, material, parent, r2=0.0, seg=14, bevel=0.0,
          W=Matrix.Translation(Vector(p) - d * r * 1.0) @ facing(-d))


def build_iena(c, hero=False):
    """Spotted hyena, the Legendary of wave 5. AHAHAH! It laughs so hard that the soda it was sipping comes out of
    its nose in two arcs like a garden sprinkler, tears fly, it holds its belly... and the whole room catches the giggles."""
    CAM = (0.4, -1.0, 0.25)
    skeleton(c, hips=(0, 0.1, 2.5), spine=(0, 0.1, 3.1), neck=(0, -0.15, 5.0), head=(0, -0.3, 5.55),
             mouth=(0, -0.85, 5.55), arm=(1.35, -0.1, 4.6), leg=(0.72, 0.05, 2.35), tail=(0, 1.15, 2.7))
    FUR = rim_mat("iena_fur", "#DDB06A", "#F6E2B0", rough=0.7, sheen=0.6)
    CREAM = mat("#F4E4C2", rough=0.65, sheen=0.5)
    SPOT = mat("#5A3820", rough=0.6, sheen=0.3)
    DARK = mat("#44291A", rough=0.55, sheen=0.4)
    MUZ = mat("#6A4630", rough=0.5, sheen=0.3)
    NOSE = mat("#1E1410", rough=0.25, coat=0.6)
    EARIN = mat("#9A6352", rough=0.6)
    TEETH = mat("#FFFDF5", rough=0.3, coat=0.5)
    SODA = mat("#FF8A1F", rough=0.06, coat=1.0, emit=0.2, name="iena_soda")
    FIZZ = mat("#FFF6E4", rough=0.1, coat=1.0, emit=0.3, name="iena_fizz")
    TEAR = mat("#8FD3FF", rough=0.05, coat=1.0, emit=0.15, name="iena_tear")
    rng = random.Random(51)
    # "more alive" (p10): a 1.3x head with bigger laughing eyes, rocking further back with the kick higher and the jaw
    # wider, and its ONE effect made stronger: thicker glowing soda jets that land in a splash crown, plus laugh marks
    alive = BEAUTY and hero and ALIVE
    # ---- a big round body with a shoulder hump and a cream belly, spots everywhere but the belly
    TC, TR = Vector((0, 0.15, 3.75)), (1.5, 1.25, 1.8)
    c.ball("torso", TR, tuple(TC), FUR, "spine", seg=40, rings=22)
    c.ball("hump", (1.3, 1.0, 0.9), (0, 0.45, 4.95), FUR, "spine", seg=32, rings=16)
    c.ball("belly", (1.08, 0.7, 1.32), (0, -0.62, 3.55), CREAM, "spine", seg=32, rings=18)
    c.ball("neckfur", (0.92, 0.85, 0.75), (0, -0.15, 5.35), FUR, "neck", seg=28, rings=14)
    spots_d = []
    k = 0
    while k < 40:
        d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.8, 0.8)))
        if d.length < 0.3:
            continue
        dn = d.normalized()
        if dn.y < -0.45 and abs(dn.x) < 0.62:   # the cream belly
            continue
        sz = rng.uniform(0.15, 0.24)
        spot_on(c, "spot%d" % k, TC, TR, d, sz, SPOT, "spine")
        spots_d.append((dn, sz))
        k += 1
    for k in range(5):
        spot_on(c, "hspot%d" % k, (0, 0.45, 4.95), (1.3, 1.0, 0.9), (rng.uniform(-1, 1), rng.uniform(0.0, 1.0), rng.uniform(0.2, 1)),
                rng.uniform(0.12, 0.18), SPOT, "spine")
    if BEAUTY:   # beauty pass: real hyena blotches instead of polka dots (each spot gets one or two smaller satellites
        # that merge with it into an irregular patch), and a cream ruff that runs from the belly up under the chin
        r2 = random.Random(151)
        for i, (dn, sz) in enumerate(spots_d):
            for j in range(r2.choice((1, 1, 2))):
                off = Vector((r2.uniform(-1, 1), r2.uniform(-1, 1), r2.uniform(-1, 1)))
                off -= dn * off.dot(dn)
                if off.length < 1e-3:
                    continue
                dd = (dn + off.normalized() * sz * r2.uniform(0.55, 0.75) / 1.45).normalized()
                if dd.y < -0.45 and abs(dd.x) < 0.62:
                    continue
                spot_on(c, "spotb%d_%d" % (i, j), TC, TR, dd, sz * r2.uniform(0.55, 0.72), SPOT, "spine")
        c.ball("ruff", (0.74, 0.42, 0.52), (0, -0.8, 4.72), CREAM, "spine", seg=28, rings=16)
    # ---- a bristly dark mane down the back of the neck, and a little fan-shaped tuft on the crown
    for k in range(9):
        t = 0.25 + 0.75 * k / 8.0
        p = Vector((0, -0.45 + 1.75 * t, 7.08 - 2.25 * t + 0.3 * math.sin(math.pi * t)))
        nrm = Vector((0, 0.3 + 0.7 * t, 1.0 - 0.6 * t)).normalized()
        L = 0.46 - 0.14 * abs(t - 0.3)
        c.cyl("mane%d" % k, 0.14, L, None, DARK, "neck", r2=0.0, seg=8, bevel=0.0,
              W=Matrix.Translation(p + nrm * L * 0.3) @ facing(nrm))
    for k, dx in enumerate((-0.13, 0.0, 0.13)):
        nrm = Vector((dx * 2.2, 0.35, 1.0)).normalized()
        L = 0.3 if dx else 0.38
        c.cyl("tuft%d" % k, 0.11, L, None, DARK, "head", r2=0.0, seg=8, bevel=0.0,
              W=Matrix.Translation(Vector((dx, -0.3, 7.08)) + nrm * L * 0.3) @ facing(nrm))
    # ---- head: round, a short dark muzzle, round ears, cream cheeks; the face sits on the head's surface
    HC, HR = Vector((0, -0.38, 6.15)), (1.12, 1.0, 0.98)
    c.ball("head", HR, tuple(HC), FUR, "head", seg=36, rings=20)

    def face(d):
        p, n = on_ellipsoid(HC, HR, d)
        return p, n, math.degrees(math.atan2(n.x, -n.y)), -math.degrees(math.asin(max(-1.0, min(1.0, n.z))))
    eyes = {}
    for s, n in ((1, "L"), (-1, "R")):
        cp, cn = on_ellipsoid(HC, HR, (0.78 * s, -0.8, -0.3))
        CC, CR = cp - cn * 0.16, (0.46, 0.4, 0.35)
        c.ball("cheek" + n, CR, tuple(CC), CREAM, "head", seg=22, rings=12)
        spot_on(c, "blush" + n, CC, CR, (0.25 * s, -1.0, 0.3), 0.17, M_BLUSH(), "head", push=-0.006, flat=0.3)
        ep, en, yaw, pitch = face((0.4 * s, -1.0, 0.3))
        eyes[s] = ep
        if hero:   # squeezed shut with laughing, brows up in the middle
            c.eye("eye" + n, tuple(ep - en * 0.05), 0.33 if alive else 0.28, "head", yaw=yaw, pitch=pitch, closed=True, arc_mat=DARK)
            bp, bn, byaw, _ = face((0.4 * s, -1.0, 0.78 if alive else 0.7))
            c.brow("brow" + n, tuple(bp + bn * 0.03), 0.42 if alive else 0.38, -18 * s, 0.09 if alive else 0.08, DARK, "head",
                   yaw=byaw)
        else:      # sly half-lidded eyes and a smug brow
            c.eye("eye" + n, tuple(ep - en * 0.07), 0.28, "head", yaw=yaw, pitch=pitch, pupil=0.55, iris="#E8A33A",
                  lid=0.35, lid_mat=FUR, look=(-0.15 * s, -0.05))
            bp, bn, byaw, _ = face((0.4 * s, -1.0, 0.62))
            c.brow("brow" + n, tuple(bp + bn * 0.03), 0.34, 10 * s, 0.07, DARK, "head", yaw=byaw)
    for k in range(4):   # spots on the crown and the back of the head, never on the face
        spot_on(c, "headspot%d" % k, HC, HR, ((-1) ** k * rng.uniform(0.35, 0.8), rng.uniform(0.1, 0.8), rng.uniform(0.45, 0.9)),
                rng.uniform(0.09, 0.13), SPOT, "head")
    c.ball("muzzle", (0.6, 0.74, 0.44), (0, -1.28, 5.93), MUZ, "head", seg=28, rings=16)
    NC, NR = Vector((0, -1.95, 6.13)), (0.28, 0.18, 0.2)
    c.ball("nose", NR, tuple(NC), NOSE, "head", seg=20, rings=12)
    nostrils = {}
    for s in (1, -1):
        p, n = on_ellipsoid(NC, NR, (0.4 * s, -1.0, -0.3))
        nostrils[s] = p
        c.ball("nostril%d" % (s + 1), (0.065, 0.065, 0.045), None, mat("#000000", rough=0.6), "head",
               W=Matrix.Translation(p - n * 0.02) @ facing(n), seg=10, rings=6)
    c.ball("mouthin", (0.46, 0.52, 0.32), (0, -1.2, 5.6), M_MOUTH(), "head", seg=24, rings=12)
    for k in range(7):   # a row of small, friendly teeth hanging from the front edge of the upper lip
        a = (-60 + 20 * k) * D2R
        c.ball("tooth%d" % k, (0.07, 0.055, 0.1), (0.28 * math.sin(a), -1.28 - 0.35 * math.cos(a), 5.5), TEETH, "head", seg=10, rings=8)
    c.ball("jaw", (0.52, 0.64, 0.24), (0, -1.25, 5.42), MUZ, "mouth", seg=24, rings=12)
    c.ball("tongue", (0.3, 0.42, 0.1), (0, -1.4, 5.57 if hero else 5.5), M_TONGUE(), "mouth", seg=20, rings=10)
    for s, n in ((1, "L"), (-1, "R")):
        EW = Matrix.Translation(Vector((0.85 * s, -0.15, 6.95))) @ Euler((0, 25 * s * D2R, 8 * s * D2R)).to_matrix().to_4x4()
        c.ball("ear" + n, (0.44, 0.15, 0.52), None, FUR, "head", W=EW, seg=24, rings=12)
        c.ball("earin" + n, (0.3, 0.06, 0.37), None, EARIN, "head", W=EW @ Matrix.Translation(Vector((0, -0.11, -0.02))), seg=20, rings=10)
        c.ball("eartip" + n, (0.17, 0.12, 0.13), None, DARK, "head", W=EW @ Matrix.Translation(Vector((0, 0.0, 0.44))), seg=12, rings=8)
    c.scale_pivot("head", 1.3 if alive else 1.12)   # a bigger head reads better on a phone
    # ---- legs and tail
    for s, n in ((1, "L"), (-1, "R")):
        TH = (0.74 * s, -0.05, 1.95)
        c.ball("thigh" + n, (0.64, 0.62, 0.8), TH, FUR, "leg" + n, seg=24, rings=14)
        c.tube("shin" + n, [(0.77 * s, -0.05, 1.5), (0.8 * s, -0.08, 0.95), (0.83 * s, -0.12, 0.42)], 0.33, FUR, "leg" + n)
        c.ball("foot" + n, (0.43, 0.62, 0.22), (0.85 * s, -0.38, 0.22), DARK, "leg" + n, seg=20, rings=10)
        for k in range(3):   # dark toes
            c.ball("toe%s%d" % (n, k), 0.1, (0.85 * s + (k - 1) * 0.16, -0.95, 0.12), DARK, "leg" + n, seg=10, rings=6)
        for k in range(4):
            spot_on(c, "legspot%s%d" % (n, k), TH, (0.64, 0.62, 0.8),
                    (s * rng.uniform(0.2, 1.0), rng.uniform(-1.0, 0.6), rng.uniform(-0.5, 0.7)), rng.uniform(0.11, 0.16), SPOT, "leg" + n)
    c.tube("tail", [(0, 1.15, 2.7), (0, 1.75, 2.35), (0, 2.15, 2.5)], 0.2, FUR, "tail")
    c.ball("tailtuft", (0.34, 0.32, 0.42), (0, 2.32, 2.72), DARK, "tail", rot=(-30, 0, 0), seg=18, rings=10)

    # ---- the soda cup it was sipping from
    def cup(name, W):
        band = ramp_mat("iena_cupband", [(0.0, "#FAFAF7"), (0.3, "#FAFAF7"), (0.305, "#FF8A1F"), (0.72, "#FF8A1F"),
                                         (0.725, "#FAFAF7"), (1.0, "#FAFAF7")], axis=(0, 0, 1.0 / 1.1), mode="GRADIENT", rough=0.45)
        lathe(c, name, [(0.3 + 0.12 * q / 8.0, 1.1 * q / 8.0) for q in range(9)], band, "root", W=W, seg=40, solid=0.03)
        c.cyl(name + "lid", 0.45, 0.06, None, mat("#F4F1EA", rough=0.35, coat=0.3), "root", W=W @ Matrix.Translation(Vector((0, 0, 1.12))), seg=40)
        c.tube(name + "straw", [tuple(W @ Vector((0.05, 0, 0.9))), tuple(W @ Vector((0.08, 0, 1.45))), tuple(W @ Vector((0.25, 0, 1.75)))], 0.05,
               ramp_mat("iena_straw", ["#FFFFFF", "#E8213C"], axis=(0.3, 0.2, 1.0), freq=18.0, mode="STRIPES", rough=0.3), "root")
    if not hero:
        # at rest: a smug toothy grin, soda in one paw
        for s, n in ((1, "L"), (-1, "R")):
            sh, el = Vector((1.35 * s, -0.1, 4.6)), Vector((1.78 * s, -0.3, 3.65))
            hand = Vector((1.55 * s, -0.75, 2.95)) if s == 1 else Vector((1.45 * s, -1.05, 3.25))
            c.tube("arm" + n, [tuple(sh), tuple(el), tuple(hand)], 0.32, FUR, "arm" + n, radii=[1.0, 0.85, 0.75])
            c.ball("paw" + n, (0.3, 0.3, 0.28), tuple(hand + Vector((0, -0.05, -0.12))), DARK, "arm" + n, seg=18, rings=10)
            spots_on_path(c, "armspot" + n, [sh, el], 0.3, 3, 0.1, 0.14, SPOT, "arm" + n, rng)
        cup("cup", Matrix.Translation(Vector((-1.45, -1.48, 2.6))))
        return {"rarity": "LEGENDARY", "name": "Ah Ah Iena", "gag": "AHAHAH!", "cam": CAM, "exposure": 0.55}
    # ---- AHAHAH!: rocking back on its heels, jaw wide open, holding its belly, soda out of the nose in two arcs
    c.pose("hips", rx=-6)
    c.pose("spine", rx=-9 if alive else -6, rz=5)
    c.pose("neck", rx=-2)
    c.pose("head", rx=16 if alive else 13, ry=-9)   # the body rocks back but the face stays on the camera
    c.pose("mouth", rx=42 if alive else 36)
    c.pose("tail", rx=25)
    c.pose("legR", rx=-38 if alive else -26, ry=8)   # one foot kicked up, stamping with laughter
    c.pose("legL", ry=-6)
    settle(c)
    bpy.context.view_layer.update()
    R, U = screen_axes(CAM)
    F = (-Vector(CAM)).normalized()   # into the picture
    # arms, built where the posed shoulders are now: one paw clutches the belly, the other waves the cup
    shL, shR = posed(c, "spine", (1.35, -0.1, 4.6)), posed(c, "spine", (-1.35, -0.1, 4.6))
    elL = shL + Vector((0.62, -0.45, -0.95))
    pawL = posed(c, "spine", (0.58, -1.24, 3.3))
    c.tube("armL", [tuple(shL), tuple(elL), tuple(pawL)], 0.32, FUR, "root", radii=[1.0, 0.85, 0.75])
    c.ball("pawL", (0.32, 0.26, 0.3), tuple(pawL), DARK, "root", seg=18, rings=10)
    spots_on_path(c, "armspotL", [shL, elL], 0.3, 3, 0.1, 0.14, SPOT, "root", rng)
    elR = shR + Vector((-0.9, -0.3, -0.25))
    pawR = shR + Vector((-1.25, -0.85, 0.55))
    c.tube("armR", [tuple(shR), tuple(elR), tuple(pawR)], 0.32, FUR, "root", radii=[1.0, 0.85, 0.75])
    c.ball("pawR", (0.32, 0.3, 0.3), tuple(pawR), DARK, "root", seg=18, rings=10)
    spots_on_path(c, "armspotR", [shR, elR], 0.3, 3, 0.1, 0.14, SPOT, "root", rng)
    CW = Matrix.Translation(pawR + Vector((-0.12, -0.18, -0.6))) @ Euler((0, -35 * D2R, 0)).to_matrix().to_4x4()
    cup("cup", CW)
    lip = CW @ Vector((-0.4, 0, 1.12))
    for k in range(5):   # a slosh out of the tipped cup
        p = lip + R * (-0.2 - 0.22 * k) + U * (0.2 - 0.06 * k * k)
        c.ball("slosh%d" % k, 0.09 + 0.02 * (k % 2), tuple(p), SODA, "root", seg=12, rings=8)
    # the soda: two thick jets out of the nostrils, side by side, arcing away to one side and breaking into drops
    if alive:   # stronger: a glowing orange soda (it catches the light like a sports-drink ad) and fatter jets
        SODA = mat("#FF9A2E", rough=0.05, coat=1.0, emit=1.1, emit_hex="#FF7A00", name="iena_soda_glow")
        FIZZ = mat("#FFF6E4", rough=0.1, coat=1.0, emit=1.2, name="iena_fizz_glow")
    for s, (rise, reach, fall) in ((1, (0.32, 2.5, 1.25)), (-1, (0.06, 2.15, 1.05))):
        p0 = posed(c, "head", tuple(nostrils[s]))
        Rs = R
        P = [p0, p0 + R * (0.18 * reach) + U * (0.55 * rise) - F * 0.35, p0 + R * (0.45 * reach) + U * rise - F * 0.3,
             p0 + R * (0.72 * reach) + U * (0.55 * rise) - F * 0.15, p0 + R * (0.9 * reach) - U * (0.4 * fall), p0 + R * reach - U * fall]
        path = catmull(P, 6)
        m = len(path)
        c.tube("fountain%d" % (s + 1), [tuple(p) for p in path], 0.155 if alive else 0.12, SODA, "root",
               radii=[0.85 + 0.35 * math.sin(math.pi * i / (m - 1)) - 0.45 * (i / (m - 1)) ** 3 for i in range(m)], res=8)
        tip = path[-1]
        d = (path[-1] - path[-3]).normalized()
        if alive:   # each jet ends in a splash crown of drops thrown out round it
            for j in range(8):
                a = 2 * math.pi * j / 8
                o = (Rs * math.cos(a) + F * math.sin(a) * 0.6) * 0.32 + U * (0.12 + 0.1 * (j % 2))
                droplet(c, "crown%d_%d" % (s + 1, j), tip + d * 0.15 + o, (o + U * 0.6).normalized(), 0.07, SODA)
        for j in range(4):
            droplet(c, "drop%d_%d" % (s + 1, j), tip + d * (0.3 + 0.32 * j) - U * 0.06 * j * j + Rs * 0.04 * j, d, 0.085 - 0.012 * j, SODA)
        for j in range(5):   # spray flying off the arc
            q = path[rng.randrange(m // 4, 3 * m // 4)] + U * rng.uniform(0.18, 0.4) * (1 if j % 2 else -1) + Rs * rng.uniform(-0.1, 0.2)
            droplet(c, "spray%d_%d" % (s + 1, j), q, Rs + U * 0.3, rng.uniform(0.04, 0.06), SODA)
        for j in range(7):   # fizz
            q = path[rng.randrange(1, m - 2)] + Vector((rng.uniform(-0.18, 0.18), rng.uniform(-0.18, 0.18), rng.uniform(-0.12, 0.2)))
            c.ball("fizz%d_%d" % (s + 1, j), rng.uniform(0.035, 0.06), tuple(q), FIZZ, "root", seg=8, rings=6)
    # tears of laughter popping out of the eye corners, up and away
    for s in (1, -1):
        p0 = posed(c, "head", tuple(eyes[s] + Vector((0.27 * s, 0.1, 0.02))))
        Rs = R * s
        for j in range(3):
            q = p0 + Rs * (0.32 + 0.36 * j) + U * (0.3 + 0.12 * j - 0.06 * j * j)
            droplet(c, "tear%d_%d" % (s + 1, j), q, Rs + U * (0.45 - 0.3 * j), 0.11 + (0.03 if j == 1 else 0.0), TEAR)
    if alive:   # laugh marks: three short arcs either side of the head, the comic shake of a belly laugh
        INK = mat("#5A3820", rough=0.4, emit=0.25, name="iena_ink")
        hc = posed(c, "head", tuple(HC))
        for s in (1, -1):
            for k in range(3):
                a0 = math.radians(15 + 30 * k)
                pts = []
                for t in (0.0, 0.5, 1.0):
                    a = a0 + math.radians(16) * (t - 0.5)
                    rr = 1.75 + 0.05 * k
                    pts.append(tuple(hc + R * (s * rr * math.cos(a)) + U * (rr * math.sin(a) - 0.2) - F * 0.2))
                c.tube("laugh%d_%d" % (s + 1, k), pts, 0.045, INK, "root", radii=[0.4, 1.0, 0.4])
    return {"rarity": "LEGENDARY", "name": "Ah Ah Iena", "gag": "AHAHAH!", "cam": CAM, "exposure": 0.55}


def blade_W(root, d, n):
    """Matrix for a prism() that lies along d (its local X) with its flat side facing n (its extrusion axis, local Y)."""
    X = Vector(d).normalized()
    Y = Vector(n) - X * Vector(n).dot(X)
    Y.normalize()
    Z = X.cross(Y)
    return Matrix.Translation(Vector(root)) @ Matrix((X, Y, Z)).transposed().to_4x4()


def sag_strand(c, name, a, b, sag, radius, material, parent="root", down=(0, 0, 1)):
    """A stretched string of gum from a to b, sagging by `sag` (thinner in the middle)."""
    a, b = Vector(a), Vector(b)
    pts = [a.lerp(b, t) - Vector(down) * (sag * 4 * t * (1 - t)) for t in (0.0, 0.25, 0.5, 0.75, 1.0)]
    c.tube(name, [tuple(p) for p in pts], radius, material, parent, radii=[1.3, 0.8, 0.55, 0.8, 1.3])


def patch(c, name, center, radii, d0, R_fn, material, parent, thick=0.04, lift=0.012, nr=12, nt=96, up=(0, 0, 1), wobble=None):
    """A smooth skin laid on an ellipsoid round direction d0 (popped gum, a splat of goo). R_fn(theta) gives its angular
    radius (radians) at each angle theta round d0 (theta = 90 degrees points to `up`), so the edge can be torn yet smooth."""
    d0 = Vector(d0).normalized()
    e2 = Vector(up) - d0 * Vector(up).dot(d0)
    if e2.length < 1e-4:
        e2 = d0.orthogonal()
    e2.normalize()
    e1 = e2.cross(d0)
    rx, ry, rz = radii
    bm = bmesh.new()

    def on(dd, extra=0.0):
        p = Vector((rx * dd.x, ry * dd.y, rz * dd.z))
        nrm = Vector((dd.x / rx, dd.y / ry, dd.z / rz)).normalized()
        return p + nrm * (lift + extra)
    centre = bm.verts.new(on(d0))
    rings = []
    for i in range(1, nr + 1):
        ring = []
        for j in range(nt):
            th = 2 * math.pi * j / nt
            al = R_fn(th) * (i / nr) ** 0.9
            dd = d0 * math.cos(al) + (e1 * math.cos(th) + e2 * math.sin(th)) * math.sin(al)
            ring.append(bm.verts.new(on(dd, wobble(th, i / nr) if wobble else 0.0)))
        rings.append(ring)
    for j in range(nt):
        bm.faces.new((centre, rings[0][j], rings[0][(j + 1) % nt]))
    for i in range(nr - 1):
        for j in range(nt):
            k = (j + 1) % nt
            bm.faces.new((rings[i][j], rings[i + 1][j], rings[i + 1][k], rings[i][k]))
    ob = c._mesh(name, bm, material)   # winding already faces out (e1 x e2 = d0), so no recalc on an open sheet
    md = ob.modifiers.new("Solidify", "SOLIDIFY")
    md.thickness = thick
    md.offset = 1.0
    try:
        md.use_rim = True
    except Exception:
        pass
    return c._place(ob, Matrix.Translation(Vector(center)), parent)


def feather_pts(L, w, n=7):
    """Outline (x, z) of a feather: a blade along +X, width w, with a round tip at x = L."""
    pts = [(0.0, -w / 2)]
    for i in range(n):
        a = -math.pi / 2 + math.pi * i / (n - 1)
        pts.append((L - w / 2 + (w / 2) * math.cos(a), (w / 2) * math.sin(a)))
    pts.append((0.0, w / 2))
    return pts


def scalloped_wing(lead, trail, bumps=8, bulge=0.8):
    """Outline (x, z) of a cartoon bird wing: a smooth leading edge, then a trailing edge of round feather tips.
    lead runs from the root to the wing tip, trail from the wing tip back to the root."""
    L = [Vector((x, 0, z)) for x, z in lead]
    T = [Vector((x, 0, z)) for x, z in trail]
    out = [(p.x, p.z) for p in catmull(L, 5)]
    cen = sum(L + T, Vector()) / len(L + T)
    dense = catmull(T, 12)
    idx = [round(i * (len(dense) - 1) / bumps) for i in range(bumps + 1)]
    for a_i, b_i in zip(idx, idx[1:]):
        a, b = dense[a_i], dense[b_i]
        t = b - a
        nrm = Vector((t.z, 0, -t.x)).normalized()
        if nrm.dot((a + b) / 2 - cen) < 0:
            nrm = -nrm
        for j in range(1, 7):
            ang = math.pi * j / 7
            p = (a + b) / 2 - t * 0.5 * math.cos(ang) + nrm * (t.length * 0.5 * bulge * math.sin(ang))
            out.append((p.x, p.z))
        out.append((b.x, b.z))
    return out[:-1]


def build_fregata(c, hero=False):
    """Magnificent frigatebird, a Rare of wave 5. CIOMP CIOMP: it chews gum all film long, and its famous red throat
    pouch IS the bubble. It blows it bigger and bigger... POP! Gum all over its face."""
    CAM = (0.45, -1.0, 0.22)
    skeleton(c, hips=(0, 0.1, 1.35), spine=(0, 0.1, 1.9), neck=(0, -0.15, 3.55), head=(0, -0.25, 3.95),
             mouth=(0, -0.9, 4.18), arm=(1.0, 0.05, 3.35), leg=(0.45, 0.05, 1.3), tail=(0, 0.95, 1.6))
    INK = rim_mat("fregata_black", "#2A2440", "#9A88E0", rough=0.4, sheen=0.5, lo=0.35, hi=0.95)
    INK2 = rim_mat("fregata_black2", "#1F1A30", "#7C6CC0", rough=0.45, sheen=0.5, lo=0.35, hi=0.95)
    BEAK = mat("#C3C8D4", rough=0.35, coat=0.4)
    HOOK = mat("#7D8394", rough=0.35, coat=0.4)
    GUM = mat("#FF6FA8", rough=0.12, coat=1.0, sheen=0.2, name="fregata_gum")
    FOOT = mat("#E06A7A", rough=0.5)
    rng = random.Random(77)
    # hand rebuild (p12): one sculpted body instead of a torso egg, a chest ball and a neck ball (a black egg on two
    # sticks): a full chest, a neck that flows up into the head, the back tapering toward the tail; black with the
    # oil-slick purple-green sheen of a real frigatebird; five long primaries fanning off each raised wing; feathered
    # thighs on sturdier legs; a bigger burst pouch.
    rb = BEAUTY and REBUILD
    if rb:
        INK = jewel_mat("fregata_irid", (("#221C36", 0.0), ("#30285A", 0.3), ("#6A4AC0", 0.62), ("#33A291", 0.92)),
                        rough=0.34, metal=0.0, coat=0.6, blend=0.45)
        INK2 = jewel_mat("fregata_irid2", (("#19152A", 0.0), ("#272050", 0.3), ("#5A3DAA", 0.62), ("#2B8C7E", 0.92)),
                         rough=0.36, metal=0.0, coat=0.6, blend=0.45)
    # ---- body: a black teardrop with a full chest
    on_body = None
    if rb:
        _, on_body = sculpt_mesh(c, "torso", (0, 0.02, 2.5), (0.95, 0.9, 1.25),
                                 [((0, -0.92, 0.38), 0.14, 36.0, 2.0),    # a full chest
                                  ((0, -0.16, 0.99), 0.6, 22.0, 2.0),     # the neck, flowing up into the head
                                  ((0, 0.6, -0.8), 0.28, 28.0, 2.0)],     # tapering back toward the tail
                                 INK, "spine", nu=160, nv=112)
    else:
        c.ball("torso", (1.1, 1.0, 1.35), (0, 0.1, 2.45), INK, "spine", seg=36, rings=20)
        c.ball("chest", (0.86, 0.62, 1.0), (0, -0.36, 2.75), INK, "spine", seg=32, rings=18)
        c.ball("neck", (0.62, 0.6, 0.62), (0, -0.2, 3.65), INK, "neck", seg=28, rings=14)
    # rows of scalloped chest feathers laid like roof tiles, so the body is not a plain black egg
    CC, CR = Vector((0, -0.36, 2.75)), (0.86, 0.62, 1.0)
    ROWS = ((0.42, 4, 0.04), (0.14, 5, 0.03), (-0.14, 4, 0.02), (-0.42, 5, 0.01))
    if rb:   # feathers over the whole front and sides, so the sheen has edges to catch on
        ROWS = ((0.56, 5, 0.05), (0.28, 6, 0.045), (0.0, 7, 0.04), (-0.28, 7, 0.035), (-0.56, 6, 0.03), (-0.84, 5, 0.025))
    for row, (z, nf, push) in enumerate(ROWS):
        for i in range(nf):
            p, nn = on_ellipsoid(CC, CR, ((i - (nf - 1) / 2) * 0.3, -1.0, z), push)
            if rb:   # seated on the sculpted chest
                p = on_body(p, push)
                nn = (p - on_body(p, push - 0.1)).normalized()
            down = (Vector((0, 0, -1)) + nn * nn.z).normalized()
            c.prism("cfeather%d_%d" % (row, i), feather_pts(0.34, 0.26), 0.04, None, INK2 if (row + i) % 2 else INK, "spine",
                    W=blade_W(p, down, nn), bevel=0.012)
    # ---- head, big eyes, a long hooked beak
    HC, HR = Vector((0, -0.3, 4.35)), (0.85, 0.82, 0.78)
    HR2 = (HR[0] * 1.07, HR[1] * 1.07, HR[2] * 1.07)   # the popped bubble clings a little off the head
    c.ball("head", HR, tuple(HC), INK, "head", seg=36, rings=20)
    eye_d = {}
    for s, n in ((1, "L"), (-1, "R")):
        d = Vector((0.5 * s, -1.0, 0.3)).normalized()
        eye_d[s] = d
        ep, en = on_ellipsoid(HC, HR2 if hero else HR, d)
        yaw = math.degrees(math.atan2(en.x, -en.y))
        pitch = -math.degrees(math.asin(max(-1.0, min(1.0, en.z))))
        if hero:   # popped: wide open and stunned, tiny pupils, peeking out of the gum
            c.eye("eye" + n, tuple(ep - en * 0.02), 0.28, "head", yaw=yaw, pitch=pitch, pupil=0.3, look=(0.0, 0.05))
        else:      # cool, half-lidded, chewing
            c.eye("eye" + n, tuple(ep - en * 0.06), 0.26, "head", yaw=yaw, pitch=pitch, pupil=0.55, iris="#6B4A2B",
                  lid=0.42, lid_mat=INK, look=(-0.1 * s, -0.1))
    up = catmull([(0, -0.9, 4.3), (0, -1.5, 4.24), (0, -2.0, 4.17), (0, -2.22, 4.07), (0, -2.27, 3.9)], 5)
    m = len(up)
    c.tube("beak", [tuple(p) for p in up[:m - 6]], 0.17, BEAK, "head", radii=[1.0 - 0.55 * i / (m - 7) for i in range(m - 6)])
    c.tube("hook", [tuple(p) for p in up[m - 7:]], 0.075, HOOK, "head", radii=[1.0, 0.95, 0.85, 0.7, 0.55, 0.42, 0.3])
    lo = catmull([(0, -0.9, 4.13), (0, -1.45, 4.09), (0, -1.95, 4.07)], 5)
    c.tube("lowbeak", [tuple(p) for p in lo], 0.12, BEAK, "mouth", radii=[1.0 - 0.55 * i / (len(lo) - 1) for i in range(len(lo))])
    # ---- crown feathers: one cool cowlick, or three standing straight up in shock
    for k, a in enumerate((-22, 0, 22) if hero else (35,)):
        L = 0.48 if a == 0 or not hero else 0.4
        c.prism("tuft%d" % k, feather_pts(L, 0.17), 0.05, None, INK, "head",
                W=blade_W((0.08 * math.sin(a * D2R), -0.4, 5.03), (math.sin(a * D2R), -0.25, math.cos(a * D2R)), (0, -1, 0)), bevel=0.015)    # ---- wings, shoulders, a forked tail, little coral feet
    WING = scalloped_wing([(0.0, 0.32), (0.6, 0.55), (1.25, 0.7), (2.1, 0.5), (2.95, 0.12)],
                          [(2.95, 0.12), (2.55, -0.32), (1.9, -0.55), (1.1, -0.62), (0.45, -0.52), (0.0, -0.3)], bumps=9)
    for s, n in ((1, "L"), (-1, "R")):
        c.ball("shoulder" + n, 0.4, (0.9 * s, 0.05, 3.3), INK, "arm" + n, seg=20, rings=12)
        if hero:   # thrown up in shock: the big M of a frigatebird in the sky
            WW = blade_W((0.95 * s, 0.0, 3.45), (0.85 * s, 0.0, 0.52), (0, s, 0))
            c.prism("wing" + n, WING, 0.12, None, INK, "arm" + n, W=WW, bevel=0.035)
            c.prism("wingband" + n, [(0.15, 0.1), (1.2, 0.36), (2.2, 0.16), (2.3, 0.02), (1.2, 0.18), (0.15, -0.06)], 0.13, None, INK2,
                    "arm" + n, W=WW, bevel=0.02)
            if rb:   # five long primaries fanning off the wing tip, laid over the camera side of the wing
                for k in range(5):
                    t = k / 4.0
                    c.prism("primh%s%d" % (n, k), feather_pts(1.0 - 0.28 * t, 0.25), 0.05, None, INK2 if k % 2 else INK, "arm" + n,
                            W=WW @ c.M((2.35 - 0.7 * t, -0.08 * s, 0.05 - 0.3 * t), (0, 6 + 46 * t, 0)), bevel=0.015)
        else:      # folded down along its sides, the long tips crossing past the tail
            WW = blade_W((1.08 * s, 0.05, 3.35), (0.0, 0.45, -0.89), (s, 0.0, 0.1))
            fz = 1 if s == 1 else -1
            c.prism("wing" + n, [(x, z * fz) for x, z in feather_pts(2.2, 0.78, 9)], 0.1, None, INK, "arm" + n, W=WW, bevel=0.03)
            for k, (x0, z0, L) in enumerate(((1.3, 0.12, 1.55), (1.2, -0.06, 1.5), (1.1, -0.22, 1.35))):
                c.prism("prim%s%d" % (n, k), feather_pts(L, 0.28), 0.04, None, INK2 if k % 2 else INK, "arm" + n,
                        W=WW @ c.M((x0, 0.06 * s, z0 * fz), (0, 4 * (k - 1) * fz, 0)), bevel=0.012)
        if rb:   # feathered thighs, so the body doesn't sit on two bare sticks
            c.ball("thigh" + n, (0.3, 0.32, 0.38), (0.42 * s, 0.02, 1.42), INK, "leg" + n, seg=20, rings=12)
            c.ball("ankle" + n, 0.13, (0.44 * s, -0.03, 0.72), FOOT, "leg" + n, seg=12, rings=8)
        c.tube("tarsus" + n, [(0.42 * s, 0.0, 1.25), (0.44 * s, -0.03, 0.7), (0.46 * s, -0.06, 0.2)], 0.125 if rb else 0.1, FOOT,
               "leg" + n)
        c.ball("foot" + n, (0.3, 0.42, 0.07), (0.47 * s, -0.32, 0.07), FOOT, "leg" + n, seg=16, rings=8)
        for k in range(3):
            c.ball("toe%s%d" % (n, k), (0.07, 0.16, 0.06), (0.47 * s + (k - 1) * 0.16, -0.66, 0.07), FOOT, "leg" + n, seg=10, rings=6)
        c.prism("tail" + n, [(0.0, 0.28), (1.9, 0.12), (2.3, 0.0), (1.9, -0.12), (0.0, -0.28)], 0.06, None, INK, "tail",
                W=blade_W((0.14 * s, 0.95, 1.55), (0.75 * s, 1.0, -0.4), (0.4, -1.0, 0.5)), bevel=0.02)
    if not hero:
        # ---- CIOMP CIOMP: chewing, the pouch blown up into a gum bubble under the beak
        c.ball("pouch", (0.62, 0.52, 0.66), (0, -0.98, 3.5), GUM, "neck", seg=32, rings=18)
        c.ball("pouchshine", (0.12, 0.05, 0.08), (-0.25, -1.47, 3.82), M_SHINE(), "neck", rot=(0, 30, 0), seg=10, rings=6)
        return {"rarity": "RARE", "name": "Ciomp Ciomp Fregata", "gag": "POP!", "cam": CAM, "exposure": 0.7}
    # ---- POP!: the bubble burst and wrapped its whole face like a hood. Head turned so the long beak shows side-on.
    c.pose("head", rx=-6, rz=-38)
    c.pose("mouth", rx=10)
    # "more alive" (p10): a 1.15x head, and ONE strong effect: the POP itself, torn shreds of the bubble flying off
    # (scaled here, before the gum strings are measured from the posed head)
    alive = BEAUTY and ALIVE
    if alive:
        c.scale_pivot("head", 1.15)
    bpy.context.view_layer.update()
    R, U = screen_axes(CAM)
    nz = random.Random(5)
    ph = [nz.uniform(0, 6.3) for _ in range(6)]
    D0 = Vector((0.3, -0.92, 0.25)).normalized()
    E2 = (Vector((0, 0, 1)) - D0 * D0.z).normalized()
    E1 = E2.cross(D0)
    TONGUES = ((-1.15, 0.26), (-1.75, 0.36), (-2.3, 0.22), (-0.5, 0.18))

    def R_hood(th):
        r = 1.0 + 0.06 * math.sin(5 * th + ph[0]) + 0.04 * math.sin(11 * th + ph[1]) + 0.025 * math.sin(23 * th + ph[2])
        for c0, w in TONGUES:
            r += w * math.exp(-((th - c0) / 0.08) ** 2)
        return r
    patch(c, "gumhood", HC, HR2, D0, R_hood, GUM, "head", thick=0.04, lift=-0.02)   # a smooth, shiny film: wrinkles read as petals
    sp_, sn_ = on_ellipsoid(HC, HR2, (D0 + E2 * 0.55).normalized(), 0.03)
    c.ball("gumshine", (0.2, 0.12, 0.035), None, M_SHINE(), "head", W=Matrix.Translation(sp_) @ frame_zx(sn_, E1), seg=14, rings=8)
    for k, (c0, w) in enumerate(TONGUES):   # a drop of goo hanging off the end of each tongue
        al = R_hood(c0) * 0.97
        dd = D0 * math.cos(al) + (E1 * math.cos(c0) + E2 * math.sin(c0)) * math.sin(al)
        p, nrm = on_ellipsoid(HC, HR2, dd, 0.0)
        L = 0.28 + 0.12 * (k % 2)
        c.tube("hooddrip%d" % k, [tuple(p), tuple(p + Vector((0, -0.01, -L * 0.6))), tuple(p + Vector((0, -0.02, -L)))], 0.05, GUM,
               "head", radii=[1.6, 0.95, 0.85])
        c.ball("hooddripend%d" % k, 0.085, tuple(p + Vector((0, -0.02, -L - 0.04))), GUM, "head", seg=12, rings=8)
    # the beak sealed in a smooth sleeve of gum, only the hook sticks out
    sl = [p for p in up[:m - 8]]
    c.tube("gumsleeve", [tuple(p + Vector((0, 0, -0.04))) for p in sl], 0.215, GUM, "head",
           radii=[1.0 - 0.45 * i / (len(sl) - 1) for i in range(len(sl))])
    for k, t in enumerate((0.3, 0.55, 0.8)):   # strings between the two halves of the beak
        a = posed(c, "head", up[int(t * (m - 9))] + Vector((0, 0, -0.18)))
        b = posed(c, "mouth", lo[int(t * (len(lo) - 1))] + Vector((0, 0, 0.0)))
        sag_strand(c, "beakstring%d" % k, a, b, 0.05, 0.03, GUM)
    for k, (t, L) in enumerate(((0.3, 0.55), (0.62, 0.38))):   # goo dripping off the beak
        q = up[int(t * (m - 9))] + Vector((0.03, 0, -0.18))
        c.tube("beakdrip%d" % k, [tuple(q), tuple(q + Vector((0, 0, -L * 0.6))), tuple(q + Vector((0, 0, -L)))], 0.05, GUM, "head",
               radii=[1.6, 0.9, 0.8])
        c.ball("beakdripend%d" % k, 0.085, tuple(q + Vector((0, 0, -L - 0.04))), GUM, "head", seg=12, rings=8)
    # what is left of the pouch: a burst, saggy skin with a torn, zig-zag rim, strings stretching up to the beak
    zz = lambda th: 0.16 * (2 * abs(((th * 9 / (2 * math.pi)) % 1.0) - 0.5))
    if rb:   # bigger, and sat a little forward of the sculpted chest
        patch(c, "sac", (0, -0.98, 3.2), (0.54, 0.46, 0.6), (0.1, -0.55, -0.83), lambda th: 1.3 + zz(th) + 0.06 * math.sin(3 * th + ph[3]),
              GUM, "neck", thick=0.04, lift=0.0)
    else:
        patch(c, "sac", (0, -0.9, 3.22), (0.44, 0.38, 0.5), (0.1, -0.55, -0.83), lambda th: 1.2 + zz(th) + 0.06 * math.sin(3 * th + ph[3]), GUM,
              "neck", thick=0.035, lift=0.0)
    for k, (t, end, sag) in enumerate(((0.35, (0.15, -1.08, 3.45), 0.15), (0.62, (-0.08, -1.05, 3.38), 0.25))):
        sag_strand(c, "sacstring%d" % k, posed(c, "head", up[int(t * (m - 9))] + Vector((0, 0, -0.18))), Vector(end), sag, 0.032, GUM)
    # bits of gum still flying away
    if not alive:
        for k in range(7):
            a = (35 + 52 * k) * D2R
            qq = posed(c, "head", HC) + R * (1.6 * math.cos(a)) + U * (1.4 * math.sin(a)) - Vector(CAM).normalized() * 0.2
            r = rng.uniform(0.1, 0.15)
            c.ball("bit%d" % k, (r, r * 0.7, r * 0.85), tuple(qq), GUM, "root", rot=(rng.uniform(0, 90), rng.uniform(0, 90), 0), seg=12, rings=8)
    else:   # the POP: torn shreds of the bubble flying off in every direction, a streak behind each
        # (two glowing rings round the head read as a target, not a pop)
        hcw = posed(c, "head", HC)
        CAMv = Vector(CAM).normalized()
        STREAK = mat("#FFD1E6", rough=0.4, emit=1.4, emit_hex="#FF9BC8", name="fregata_streak")
        srng = random.Random(4417)
        for k in range(8):
            a = math.radians(-20 + 32 * k + srng.uniform(-7, 7))
            dv = R * math.cos(a) + U * math.sin(a)
            dist = srng.uniform(1.55, 2.05)
            p = hcw + dv * dist - CAMv * 0.15
            sz = srng.uniform(0.2, 0.32)
            outline = []
            for j in range(9):   # a torn scrap: an irregular, jagged blob
                t = 2 * math.pi * j / 9
                rr = sz * (srng.uniform(0.75, 1.1) if j % 2 == 0 else srng.uniform(0.45, 0.7))
                outline.append((rr * math.cos(t) * 1.25, rr * math.sin(t)))
            c.prism("shred%d" % k, outline, 0.045, None, GUM, "root", bevel=0.018,
                    W=Matrix.Translation(p) @ facing_front(CAMv) @ c.M((0, 0, 0), (srng.uniform(-25, 25), srng.uniform(0, 360), 0)))
            for j, off in enumerate((0.09, -0.09)):
                side = R * -math.sin(a) + U * math.cos(a)
                s0 = p - dv * (sz + 0.08) + side * off
                c.tube("shredstreak%d_%d" % (k, j), [tuple(s0), tuple(s0 - dv * 0.25), tuple(s0 - dv * (0.5 + 0.1 * j))], 0.026, STREAK,
                       "root", radii=[1.0, 0.6, 0.15])
    return {"rarity": "RARE", "name": "Ciomp Ciomp Fregata", "gag": "POP!", "cam": CAM, "exposure": 0.7}


def scale_mat(name, light_hex, dark_hex=None, axis=(0.0, 0.0, 1.0), freq=10.0, scale=6.0, rough=0.3, coat=0.5, edge=0.6):
    """Glossy reptile skin: optional dark bands (sine of dot(axis, object coords)), a Voronoi scale pattern that draws
    a thin dark line round every scale, and a little bump so each scale catches the light."""
    if name in _MATS and _MATS[name].name in bpy.data.materials:
        return _MATS[name]
    m = mat(light_hex, rough=rough, coat=coat, name=name)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    tc = nodes.new("ShaderNodeTexCoord")
    vor = nodes.new("ShaderNodeTexVoronoi")
    try:
        vor.feature = "DISTANCE_TO_EDGE"
    except Exception:
        pass
    vor.inputs["Scale"].default_value = scale
    links.new(tc.outputs["Object"], vor.inputs["Vector"])
    er = nodes.new("ShaderNodeValToRGB")
    er.color_ramp.elements[0].position = 0.0
    er.color_ramp.elements[0].color = (edge, edge, edge, 1.0)
    er.color_ramp.elements[1].position = 0.07
    er.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    links.new(vor.outputs["Distance"], er.inputs["Fac"])
    if dark_hex:
        sep = nodes.new("ShaderNodeSeparateXYZ")
        links.new(tc.outputs["Object"], sep.inputs[0])
        acc = None
        for i, w in enumerate(axis):
            if w == 0:
                continue
            mm = nodes.new("ShaderNodeMath")
            mm.operation = "MULTIPLY"
            links.new(sep.outputs[i], mm.inputs[0])
            mm.inputs[1].default_value = w * freq
            if acc is None:
                acc = mm
            else:
                ad = nodes.new("ShaderNodeMath")
                ad.operation = "ADD"
                links.new(acc.outputs[0], ad.inputs[0])
                links.new(mm.outputs[0], ad.inputs[1])
                acc = ad
        sn = nodes.new("ShaderNodeMath")
        sn.operation = "SINE"
        links.new(acc.outputs[0], sn.inputs[0])
        br = nodes.new("ShaderNodeValToRGB")
        br.color_ramp.interpolation = "CONSTANT"
        br.color_ramp.elements[0].position = 0.0
        br.color_ramp.elements[0].color = hexcol(light_hex)
        br.color_ramp.elements[1].position = 0.5
        br.color_ramp.elements[1].color = hexcol(dark_hex)
        mad = nodes.new("ShaderNodeMath")
        mad.operation = "MULTIPLY_ADD"
        links.new(sn.outputs[0], mad.inputs[0])
        mad.inputs[1].default_value = 0.5
        mad.inputs[2].default_value = 0.5
        links.new(mad.outputs[0], br.inputs["Fac"])
        base = br.outputs["Color"]
    else:
        rgb = nodes.new("ShaderNodeRGB")
        rgb.outputs[0].default_value = hexcol(light_hex)
        base = rgb.outputs[0]
    mul = nodes.new("ShaderNodeVectorMath")
    mul.operation = "MULTIPLY"
    links.new(base, mul.inputs[0])
    links.new(er.outputs["Color"], mul.inputs[1])
    links.new(mul.outputs["Vector"], bsdf.inputs["Base Color"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.35
    try:
        bump.inputs["Distance"].default_value = 0.02
    except Exception:
        pass
    links.new(vor.outputs["Distance"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    _MATS[name] = m
    return m


def loft(c, name, path, widths, thicks, side, material, parent="root", ring=18):
    """A smooth, flat-ish body swept along a path (a tongue): an ellipse of width widths[i] along `side` and
    thickness thicks[i] at every point, capped at both ends."""
    bm = bmesh.new()
    rings = []
    n = len(path)
    for i, p in enumerate(path):
        p = Vector(p)
        tng = (Vector(path[min(n - 1, i + 1)]) - Vector(path[max(0, i - 1)])).normalized()
        sd = Vector(side) - tng * Vector(side).dot(tng)
        sd.normalize()
        nm = tng.cross(sd)
        rings.append([bm.verts.new(p + sd * (widths[i] * math.cos(2 * math.pi * j / ring)) + nm * (thicks[i] * math.sin(2 * math.pi * j / ring)))
                      for j in range(ring)])
    for i in range(n - 1):
        for j in range(ring):
            k = (j + 1) % ring
            bm.faces.new((rings[i][j], rings[i][k], rings[i + 1][k], rings[i + 1][j]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = c._mesh(name, bm, material)
    return c._place(ob, Matrix.Identity(4), parent)


def build_scinco(c, hero=False):
    """Blue-tongued skink, a Rare of wave 5. A chunky, glossy lizard that hates mushy films. The big kiss scene
    comes on screen... BLEAH! Out comes the huge bright blue tongue, eyes squeezed shut, paws up: no, no, no."""
    CAM = (0.35, -1.0, 0.2)
    skeleton(c, hips=(0, 0.2, 1.2), spine=(0, 0.15, 1.75), neck=(0, -0.15, 3.5), head=(0, -0.3, 3.8),
             mouth=(0, -0.3, 3.92), arm=(0.9, -0.3, 3.0), leg=(0.62, 0.1, 1.1), tail=(0, 0.95, 1.05))
    BODY = scale_mat("scinco_body", "#DDB070", "#6E4226", axis=(0.0, 0.0, 1.0), freq=9.0, scale=10.0, edge=0.82)
    TAILB = scale_mat("scinco_tail", "#DDB070", "#6E4226", axis=(0.45, 1.0, 0.0), freq=6.5, scale=10.0, edge=0.82)
    HEADM = scale_mat("scinco_head", "#D9AC6C", scale=12.0, edge=0.82)
    LIMB = scale_mat("scinco_limb", "#D2A263", scale=13.0, edge=0.82)
    CREAM = scale_mat("scinco_belly", "#F3E0B6", "#E3CB9A", axis=(0.0, 0.0, 1.0), freq=15.0, scale=8.0, edge=0.93)
    HEART = mat("#FF5C8A", rough=0.3, coat=0.6, emit=0.25, emit_hex="#FF5C8A", name="scinco_heart")
    CHOC = mat("#5A341E", rough=0.4, coat=0.3)
    PINK = mat("#E0667E", rough=0.4, coat=0.3)
    BLUE = mat("#2C6BFF", rough=0.22, coat=0.8, emit=0.15, name="scinco_tongue")
    # hand rebuild (p12): one sculpted body with its cream belly painted on (an egg with a second egg stuck on the
    # front), shoulders and haunches; a skink's head: a broad triangle with heavy cheeks and a brow ridge over each
    # eye; tapered limbs, long splayed clawed toes and clawed fingers instead of ball paws.
    rb = BEAUTY and REBUILD
    TC, TR = Vector((0, 0.15, 2.45)), (1.0, 0.94, 1.5)

    def on_head(p, lift=0.0):   # seats a face detail on the head (the sculpted head moves its surface)
        return Vector(p)

    def on_torso(p, lift=0.0):
        return Vector(p)
    # ---- a chunky banded body with a cream belly
    if rb:
        TB_D = Vector((0, -1.0, -0.1)).normalized()

        def skink_belly(p):
            return smoothstep(54.0, 43.0, math.degrees(math.acos(max(-1.0, min(1.0, p.normalized().dot(TB_D))))))
        BODYB = scale_belly_mat("scinco_bodyb", "#DDB070", "#6E4226", "#F3E0B6", "#E3CB9A", axis=(0.0, 0.0, 1.0), freq=9.0,
                                belly_freq=15.0, scale=10.0, edge=0.82)
        tl = [(tuple(TB_D), 0.12, 42.0, 2.0)]
        for s in (1, -1):
            tl += [((s, -0.15, 0.55), 0.08, 28.0, 2.0), ((s, 0.1, -0.62), 0.12, 30.0, 2.0)]
        _, on_torso = sculpt_mesh(c, "torso", tuple(TC), TR, tl, BODYB, "spine", mask_fn=skink_belly, nu=192, nv=128)
    else:
        c.ball("torso", (1.02, 0.96, 1.55), (0, 0.15, 2.45), BODY, "spine", seg=36, rings=22)
        c.ball("belly", (0.78, 0.62, 1.22), (0, -0.42, 2.35), CREAM, "spine", seg=32, rings=18)
    c.ball("neck", (0.82, 0.8, 0.55), (0, -0.3, 3.8), HEADM, "neck", seg=28, rings=14)
    # ---- a long flat wedge of a head: small eyes set high and far back, a dark stripe behind each, a long smile
    HC, HR = Vector((0, -0.8, 4.2)), (0.84, 1.28, 0.6)
    if rb:   # heavy cheeks make the skink's broad triangle of a head; a brow ridge over each eye
        hl = []
        for s in (1, -1):
            hl += [((0.88 * s, 0.3, -0.38), 0.13, 26.0, 2.0), ((0.6 * s, -0.62, 0.5), 0.075, (20.0, 8.0, 9.0), 2.0)]
        _, on_head = sculpt_mesh(c, "head", tuple(HC), HR, hl, HEADM, "head", nu=192, nv=112)
    else:
        c.ball("head", HR, tuple(HC), HEADM, "head", seg=40, rings=20)
    c.ball("jaw", (0.78, 1.15, 0.27), (0, -0.85, 3.82), CREAM, "mouth", seg=36, rings=14)
    c.ball("mouthin", (0.66, 1.0, 0.2), (0, -0.92, 3.95), PINK, "head", seg=28, rings=12)
    eyes = {}
    for s, n in ((1, "L"), (-1, "R")):
        p, nrm = on_ellipsoid(HC, HR, (0.22 * s, -1.0, 0.42))
        if rb:
            p = on_head(p)
        c.ball("nostril" + n, (0.065, 0.055, 0.04), None, CHOC, "head", W=Matrix.Translation(p - nrm * 0.01) @ facing(nrm), seg=10, rings=6)
        d = Vector((0.72 * s, -0.48, 0.4)).normalized()
        ep, en = on_ellipsoid(HC, HR, d)
        if rb:
            ep = on_head(ep)
        eyes[s] = ep
        yaw = math.degrees(math.atan2(en.x, -en.y))
        pitch = -math.degrees(math.asin(max(-1.0, min(1.0, en.z))))
        sp, sn = on_ellipsoid(HC, HR, (0.84 * s, 0.12, 0.36))
        if rb:
            sp = on_head(sp)
        if not hero:   # in the BLEAH! frame the stripe reads as a second shut eye, so it goes
            c.ball("eyestripe" + n, (0.42, 0.075, 0.03), None, CHOC, "head", W=Matrix.Translation(sp) @ frame_zx(sn, (0, 1, -0.15)), seg=16, rings=8)
        if hero:   # squeezed shut: > < on a little eyelid mound
            c.ball("lid" + n, (0.25, 0.25, 0.11), None, HEADM, "head", W=Matrix.Translation(ep) @ facing(en), seg=18, rings=10)
            chevron_eye(c, "eye" + n, tuple(ep + en * 0.1), 0.34, s, CHOC, "head", yaw=yaw, thick=0.05)
        else:
            c.eye("eye" + n, tuple(ep - en * 0.05), 0.23, "head", yaw=yaw, pitch=pitch, pupil=0.6, iris="#C98A2E", look=(-0.1 * s, -0.05),
                  lid=0.25, lid_mat=HEADM)
    if not hero:
        smile = []
        for i in range(11):
            a = (-72 + 14.4 * i) * D2R
            smile.append((0.76 * math.sin(a), -0.85 - 1.14 * math.cos(a), 3.95 + 0.12 * (a / (72 * D2R)) ** 2))
        c.tube("smile", smile, 0.03, CHOC, "head")
    # ---- stubby legs with five toes, a thick banded tail lying on the floor
    for s, n in ((1, "L"), (-1, "R")):
        # one smooth, splayed lizard leg from hip to ankle (a ball thigh on a tube shin looked like a doll's joint)
        if rb:   # a heavier haunch tapering to a slim ankle; long splayed toes, the fourth the longest, each with a claw
            c.tube("leg" + n, [(0.46 * s, 0.1, 1.72), (0.62 * s, 0.04, 1.26), (0.8 * s, -0.08, 0.66), (0.72 * s, -0.22, 0.2)], 0.44,
                   LIMB, "leg" + n, radii=[1.0, 1.1, 0.66, 0.46])   # starts deep in the body: no cap showing at the hip
            fc = Vector((0.71 * s, -0.36, 0.12))
            c.ball("foot" + n, (0.27, 0.36, 0.12), tuple(fc), LIMB, "leg" + n, seg=18, rings=10)
            for k, L in enumerate((0.26, 0.36, 0.42, 0.46, 0.3)):   # inner toe to outer toe
                a = math.radians(-46 + 24 * k) * s
                dv = Vector((math.sin(a), -math.cos(a), 0.0))
                t0 = fc + dv * 0.22 + Vector((0, 0, -0.04))
                if k == 4:   # the outer toe sits further back on the foot
                    t0 = t0 + Vector((0, 0.14, 0))
                t1 = t0 + dv * L + Vector((0, 0, -0.03))
                c.tube("toe%s%d" % (n, k), [tuple(t0), tuple(t0.lerp(t1, 0.5) + Vector((0, 0, 0.035))), tuple(t1)], 0.055, LIMB,
                       "leg" + n, radii=[1.0, 0.82, 0.62])
                claw_tip(c, "claw%s%d" % (n, k), t1, dv + Vector((0, 0, -0.35)), 0.03, CHOC, "leg" + n)
        else:
            c.tube("leg" + n, [(0.58 * s, 0.05, 1.3), (0.8 * s, -0.08, 0.66), (0.72 * s, -0.22, 0.2)], 0.44, LIMB, "leg" + n, radii=[1.0, 0.7, 0.52])
            c.ball("foot" + n, (0.3, 0.46, 0.13), (0.7 * s, -0.4, 0.13), LIMB, "leg" + n, seg=18, rings=10)
            for k in range(5):
                a = (-44 + 22 * k) * D2R
                c.ball("toe%s%d" % (n, k), (0.05, 0.14, 0.05), (0.7 * s + 0.26 * math.sin(a), -0.66 - 0.12 * math.cos(a), 0.06), LIMB,
                       "leg" + n, rot=(0, 0, -math.degrees(a)), seg=10, rings=6)
    tp = [(0, 0.95, 1.05), (0.15, 1.75, 0.5), (0.75, 2.35, 0.3), (1.55, 2.3, 0.22), (2.0, 1.85, 0.2)]
    c.tube("tail", tp, 0.55, TAILB, "tail", radii=[1.0, 0.8, 0.55, 0.33, 0.14])
    if not hero:
        for s, n in ((1, "L"), (-1, "R")):
            sh, el, hd = Vector((0.9 * s, -0.3, 3.0)), Vector((1.18 * s, -0.55, 2.5)), Vector((1.0 * s, -0.95, 2.25))
            if rb:   # a tapered arm and a small hand with three clawed fingers
                c.tube("arm" + n, [tuple(sh), tuple(el), tuple(hd)], 0.2, LIMB, "arm" + n, radii=[1.25, 0.95, 0.75])
                c.ball("paw" + n, (0.16, 0.15, 0.13), tuple(hd + Vector((0, -0.08, -0.04))), LIMB, "arm" + n, seg=14, rings=8)
                for k in range(3):
                    f0 = hd + Vector(((k - 1) * 0.09 * s - 0.04 * s, -0.18, -0.06))
                    f1 = f0 + Vector(((k - 1) * 0.05 * s, -0.14, -0.08))
                    c.tube("finger%s%d" % (n, k), [tuple(f0), tuple(f0.lerp(f1, 0.5)), tuple(f1)], 0.045, LIMB, "arm" + n,
                           radii=[1.0, 0.85, 0.7])
                    claw_tip(c, "fclaw%s%d" % (n, k), f1, f1 - f0, 0.026, CHOC, "arm" + n)
            else:
                c.tube("arm" + n, [tuple(sh), tuple(el), tuple(hd)], 0.2, LIMB, "arm" + n)
                c.ball("paw" + n, (0.2, 0.18, 0.16), tuple(hd + Vector((0, -0.08, -0.04))), LIMB, "arm" + n, seg=14, rings=8)
        return {"rarity": "RARE", "name": "Bleah Bleah Scinco", "gag": "BLEAH!", "cam": CAM, "exposure": 0.55}
    # ---- BLEAH!: leaning away, eyes squeezed shut, jaw dropped, the big blue tongue hanging out, paws up: no, no, no
    c.pose("spine", rx=-6, rz=6)
    c.pose("neck", rx=-2)
    c.pose("head", rx=-4, rz=-35)   # turned away from the kiss, the long head side-on
    c.pose("mouth", rx=24)
    # "more alive" (p10): a 1.15x head, and ONE strong effect: the soppy heart flying at it smacks into its STOP paw and
    # cracks in two, shards flying (scaled before the tongue is measured from the posed mouth)
    alive = BEAUTY and ALIVE
    if alive:
        c.scale_pivot("head", 1.15)
    bpy.context.view_layer.update()
    R, U = screen_axes(CAM)
    side = (c.piv["head"].matrix_world.to_3x3() @ Vector((1, 0, 0))).normalized()
    t0 = posed(c, "mouth", (0, -1.0, 3.98))
    t1 = posed(c, "mouth", (0, -1.75, 3.96))
    P = [t0, t1, t1 + Vector((0, -0.28, -0.2)) + side * 0.02, t1 + Vector((0, -0.36, -0.6)), t1 + Vector((0, -0.3, -0.98))]
    path = catmull(P, 5)
    n = len(path)
    widths, thicks = [], []
    for i in range(n):
        u = i / (n - 1)
        w = 0.36 + 0.14 * u
        if u > 0.82:   # round tip
            w *= math.sqrt(max(0.05, 1 - ((u - 0.82) / 0.18) ** 2))
        widths.append(w)
        thicks.append(0.085 * (1 - 0.3 * u))
    loft(c, "tongue", path, widths, thicks, side, BLUE, "root")
    # paws: the left one held out flat at the screen (stop!), the right one on its queasy tummy
    camd = Vector(CAM).normalized()
    shL = posed(c, "spine", (0.9, -0.3, 3.0))
    elL = shL + Vector((0.65, -0.35, -0.2))
    pawL = elL + Vector((0.25, -0.6, 0.55))
    c.tube("armL", [tuple(shL), tuple(elL), tuple(pawL)], 0.2, LIMB, "root", radii=[1.25, 0.95, 0.8] if rb else None)
    PW = Matrix.Translation(pawL) @ facing_front(camd)
    if rb:   # STOP!: a scaly hand held flat at you, a cream palm, five long fingers each ending in a claw
        c.ball("pawL", (0.24, 0.11, 0.23), None, LIMB, "root", W=PW, seg=16, rings=10)
        c.ball("palmL", (0.17, 0.05, 0.16), None, CREAM, "root", W=PW @ c.M((0, -0.075, -0.01)), seg=14, rings=8)
        for k, L in enumerate((0.17, 0.25, 0.28, 0.25, 0.19)):
            a = (-64 + 32 * k) * D2R
            b0 = Vector((0.18 * math.sin(a), -0.02, 0.18 * math.cos(a) + 0.02))
            dv = Vector((math.sin(a), -0.12, math.cos(a)))
            f0, f1 = PW @ b0, PW @ (b0 + dv * L)
            c.tube("fingerL%d" % k, [tuple(f0), tuple(f0.lerp(f1, 0.5)), tuple(f1)], 0.056, LIMB, "root", radii=[1.0, 0.86, 0.7])
            claw_tip(c, "fclawL%d" % k, f1, f1 - f0, 0.032, CHOC, "root")
    else:
        c.ball("pawL", (0.27, 0.12, 0.26), None, CREAM, "root", W=PW, seg=16, rings=10)
        for k in range(5):
            a = (-50 + 25 * k) * D2R
            c.ball("fingerL%d" % k, (0.058, 0.05, 0.14), None, LIMB, "root", seg=10, rings=6,
                   W=PW @ c.M((0.27 * math.sin(a), 0.01, 0.27 * math.cos(a) + 0.05), (0, math.degrees(a), 0)))
    # the right paw flat on its queasy tummy, fingers spread across it
    rot_sp = (c.piv["spine"].matrix_world @ c.pivW["spine"].inverted()).to_3x3()
    if rb:   # on the sculpted tummy
        bq = Vector((0, -0.42, 2.35)) + Vector((-0.42 * 0.78, -1.0 * 0.62, 0.1 * 1.22))
        bp = on_torso(bq)
        bn = (bp - on_torso(bq, -0.1)).normalized()
    else:
        bp, bn = on_ellipsoid(Vector((0, -0.42, 2.35)), (0.78, 0.62, 1.22), (-0.42, -1.0, 0.1))
    pawR = posed(c, "spine", tuple(bp + bn * 0.06))
    nR = (rot_sp @ bn).normalized()
    fdir = (rot_sp @ Vector((1.0, 0.0, -0.35))).normalized()
    shR = posed(c, "spine", (-0.9, -0.3, 3.0))
    elR = shR + Vector((-0.4, -0.3, -0.75))
    c.tube("armR", [tuple(shR), tuple(elR), tuple(pawR - fdir * 0.12)], 0.2, LIMB, "root", radii=[1.25, 0.95, 0.8] if rb else None)
    FW = Matrix.Translation(pawR) @ frame_zx(nR, fdir)
    if rb:   # a scaly hand, four clawed fingers spread across the tummy
        c.ball("pawR", (0.21, 0.19, 0.09), None, LIMB, "root", W=FW, seg=16, rings=10)
        for k in range(4):
            f0 = FW @ Vector((0.15, (k - 1.5) * 0.085, 0.0))
            f1 = FW @ Vector((0.4, (k - 1.5) * 0.13, -0.04))
            c.tube("fingerR%d" % k, [tuple(f0), tuple(f0.lerp(f1, 0.5) + nR * 0.015), tuple(f1)], 0.05, LIMB, "root",
                   radii=[1.0, 0.86, 0.7])
            claw_tip(c, "fclawR%d" % k, f1, f1 - f0, 0.028, CHOC, "root")
    else:
        c.ball("pawR", (0.24, 0.22, 0.1), None, CREAM, "root", W=FW, seg=16, rings=10)
        for k in range(4):
            c.ball("fingerR%d" % k, (0.15, 0.055, 0.05), None, LIMB, "root", seg=10, rings=6,
                   W=FW @ c.M((0.26, (k - 1.5) * 0.1, 0.0), (0, 0, (k - 1.5) * 10)))
    # the soppy bit it is pushing away: hearts drifting in from the screen side
    def heart_xy(sz, t):
        return (sz * 16 * math.sin(t) ** 3 / 17.0, sz * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 17.0)
    for k, (off, sz, tilt) in enumerate((((0.55, 0.45), 0.3, -14), ((1.05, 0.95), 0.22, 12), ((0.4, 1.25), 0.16, -6))):
        if alive and k == 0:
            continue   # alive: the big one is the heart that cracks on the paw (below)
        hp = pawL + R * off[0] + U * off[1] + camd * 0.1
        pts = [heart_xy(sz, 2 * math.pi * i / 36) for i in range(36)]
        c.prism("heart%d" % k, pts, sz * 0.4, None, HEART, "root", W=blade_W(hp, -R, camd) @ c.M((0, 0, 0), (0, tilt, 0)), bevel=sz * 0.12)
    if alive:   # it smacks into the STOP paw and cracks in two along a zig-zag, the halves tipping apart, shards flying
        sz = 0.42
        hp = pawL + R * 0.62 + U * 0.14 + camd * 0.12   # just past the paw, so the STOP paw itself still shows
        zig = [(0.0, -sz)] + [((0.09 if j % 2 else -0.07) * sz, -sz + (sz * 1.29) * j / 6.0) for j in range(1, 6)] + [(0.0, 0.29 * sz)]
        # each half: its outline from the top dip round one lobe to the bottom tip, then back along the shared crack
        right = [heart_xy(sz, math.pi * i / 18) for i in range(19)] + zig[1:-1]
        left = [heart_xy(sz, math.pi + math.pi * i / 18) for i in range(19)] + list(reversed(zig))[1:-1]
        HB = blade_W(hp, -R, camd)
        for nm, pts, dx, tilt in (("heartA", right, 0.14, 12), ("heartB", left, -0.14, -12)):   # pushed apart, tops tipping out
            c.prism(nm, pts, sz * 0.4, None, HEART, "root", W=HB @ c.M((dx, 0, 0.04), (0, tilt, 0)), bevel=sz * 0.1)
        brng = random.Random(5005)
        for k in range(5):
            a = math.radians(40 + 25 * k + brng.uniform(-8, 8))
            q = hp + (R * -math.cos(a) + U * math.sin(a)) * brng.uniform(0.55, 0.85) + camd * 0.05
            s_ = brng.uniform(0.05, 0.08)
            c.prism("heartshard%d" % k, [(0, s_ * 1.4), (s_, -s_ * 0.6), (-s_ * 0.8, -s_ * 0.9)], s_ * 0.5, None, HEART, "root",
                    W=Matrix.Translation(q) @ facing_front(camd) @ c.M((0, 0, 0), (0, brng.uniform(0, 360), 0)), bevel=0.0)
        SMACK = mat("#FFFFFF", rough=0.4, emit=1.6, name="scinco_smack")
        for k, a in enumerate((205, 235, 265, 295)):   # little impact strokes round the smack
            dv = R * math.cos(math.radians(a)) * -1.0 + U * math.sin(math.radians(a))
            p0 = hp + dv * 0.62
            c.tube("smack%d" % k, [tuple(p0), tuple(p0 + dv * 0.16), tuple(p0 + dv * 0.32)], 0.028, SMACK, "root", radii=[1.0, 0.7, 0.2])
    # shudder lines on both sides
    for s in (1, -1):
        for k in range(3):
            speed_arc(c, "shiver%d_%d" % (s + 1, k), tuple(posed(c, "spine", (1.35 * s, -0.2, 2.9 - 0.32 * k)) + R * s * 0.22 * k), 0.35,
                      -40 if s == 1 else 140, 40 if s == 1 else 220, 0.03, CHOC, "root", plane=(0, 0, 20 * s))
    return {"rarity": "RARE", "name": "Bleah Bleah Scinco", "gag": "BLEAH!", "cam": CAM, "exposure": 0.55}


def fleece(c, name, center, radii, n, rmin, rmax, parent, rng, mats, zmin=-1.0, push=-0.03, seg=14, rings=9):
    """Crimped fleece: a core ellipsoid covered with n round puffs spread evenly over it (a Fibonacci sphere).
    zmin skips the puffs below that height on the unit sphere (the hidden ones)."""
    C = Vector(center)
    c.ball(name + "_core", tuple(r * 0.97 for r in radii), tuple(C), mats[0], parent, seg=28, rings=16)
    for i in range(n):
        z = 1 - (i + 0.5) / n * 2
        if z < zmin:
            continue
        rr = math.sqrt(max(0.0, 1 - z * z))
        th = i * 2.39996 + rng.uniform(-0.25, 0.25)
        p, nn = on_ellipsoid(C, radii, (math.cos(th) * rr, math.sin(th) * rr, z), push)
        r = rng.uniform(rmin, rmax)
        c.ball("%s_%d" % (name, i), (r, r, r * 0.82), None, mats[i % len(mats)], parent, W=Matrix.Translation(p) @ facing(nn),
               seg=seg, rings=rings)


def build_alpaca(c, hero=False):
    """Alpaca, the Epic of wave 5. Its fleece hairdo is so big that the guest behind can't see the film. It pats it
    down politely... BOING! It springs back up twice as tall, still wobbling."""
    CAM = (0.3, -1.0, 0.1)
    skeleton(c, hips=(0, 0.1, 1.3), spine=(0, 0.1, 1.85), neck=(0, -0.3, 3.3), head=(0, -0.55, 4.45),
             mouth=(0, -1.05, 4.32), arm=(0.85, -0.35, 2.9), leg=(0.58, 0.1, 1.15), tail=(0, 1.0, 1.9))
    FL = rim_mat("alpaca_fleece", "#F6EAD8", "#FFFFFF", rough=0.85, sheen=0.9)
    FL2 = rim_mat("alpaca_fleece2", "#EEDFC6", "#FFF9F0", rough=0.85, sheen=0.9)
    MATS = (FL, FL2)
    FACE = mat("#D6A676", rough=0.6, sheen=0.4)
    MUZ = mat("#EBC9A2", rough=0.55, sheen=0.3)
    DARK = mat("#3B2418", rough=0.45, coat=0.4)
    EARIN = mat("#F0A39C", rough=0.6)
    TOOTH = mat("#FFFDF5", rough=0.25, coat=0.6)
    rng = random.Random(57)
    alive = BEAUTY and hero and ALIVE   # "more alive" test (2026-12-25): a bigger face, a pose caught mid-BOING, one strong effect
    # ---- a round cloud of crimped fleece for a body, a fluffy neck
    fleece(c, "body", (0, 0.1, 2.25), (1.08, 0.98, 1.1), 96, 0.23, 0.3, "spine", rng, MATS, push=-0.11)
    fleece(c, "neckf", (0, -0.33, 3.6), (0.5, 0.48, 0.8), 44, 0.17, 0.23, "neck", rng, MATS, push=-0.08)
    # ---- a fawn face, a long soft muzzle with the split lip, two buck teeth on the bottom, banana ears
    HC, HR = Vector((0, -0.66, 4.7)), (0.5, 0.6, 0.5)
    c.ball("head", HR, tuple(HC), FACE, "head", seg=32, rings=18)
    MC, MR = Vector((0, -1.12, 4.5)), (0.36, 0.42, 0.3)
    c.ball("muzzle", MR, tuple(MC), MUZ, "head", seg=28, rings=16)
    c.ball("jaw", (0.27, 0.33, 0.14), (0, -1.12, 4.27), MUZ, "mouth", seg=24, rings=12)

    def on_muz(a_deg, dz, push=0.012):
        a = a_deg * D2R
        return tuple(on_ellipsoid(MC, MR, (math.sin(a), -math.cos(a), dz), push)[0])

    curl = 0.32 if hero else 0.16   # how far the corners of the mouth curl up
    c.tube("smile", [on_muz(-55 + 110 * i / 8, -0.42 + curl * ((-55 + 110 * i / 8) / 55.0) ** 2) for i in range(9)], 0.024, DARK, "head")
    c.tube("lip", [on_muz(0, 0.55), on_muz(0, 0.1), on_muz(0, -0.38)], 0.022, DARK, "head")
    for s, n in ((1, "L"), (-1, "R")):
        p, nn = on_ellipsoid(MC, MR, (0.42 * s, -1.0, 0.55))
        c.ball("nostril" + n, (0.07, 0.045, 0.035), None, DARK, "head", W=Matrix.Translation(p - nn * 0.01) @ frame_zx(nn, (s * 0.5, 0, 1)),
               seg=10, rings=6)
        c.box("tooth" + n, (0.085, 0.05, 0.13), (0.048 * s, -1.5, 4.36), TOOTH, "mouth", bevel=0.02)
        p, nn = on_ellipsoid(MC, MR, (0.8 * s, -0.55, -0.05))
        c.ball("cheek" + n, (0.12, 0.05, 0.08), None, M_BLUSH(), "head", W=Matrix.Translation(p) @ facing(nn), seg=12, rings=8)
        ep, en = on_ellipsoid(HC, HR, (0.66 * s, -0.6, 0.4))
        yaw = math.degrees(math.atan2(en.x, -en.y))
        pitch = -math.degrees(math.asin(max(-1.0, min(1.0, en.z))))
        if hero:   # wide eyes rolled up at the hair, worried brows: oh no
            c.eye("eye" + n, tuple(ep - en * 0.05), 0.28 if alive else 0.24, "head", yaw=yaw, pitch=pitch, pupil=0.5, iris="#5A3A26",
                  look=(-0.12 * s, 0.62), lash="#2A1A10")
            c.brow("brow" + n, tuple(ep + en * 0.04 + Vector((0, 0.02, 0.33 if alive else 0.3))), 0.27 if alive else 0.24,
                   (-30 if alive else -22) * s, 0.065 if alive else 0.055, DARK, "head", yaw=yaw)
        else:
            c.eye("eye" + n, tuple(ep - en * 0.05), 0.24, "head", yaw=yaw, pitch=pitch, pupil=0.62, iris="#5A3A26",
                  look=(0.05 * s, -0.05), lash="#2A1A10", lid=0.22, lid_mat=FACE)
        ear = [(0.36 * s, -0.66, 5.02), (0.6 * s, -0.7, 5.42), (0.72 * s, -0.75, 5.86)]
        c.tube("ear" + n, ear, 0.12, FACE, "head", radii=[0.9, 1.15, 0.3])
        c.tube("earin" + n, [(p_[0] * 0.98, p_[1] - 0.07, p_[2]) for p_ in ear], 0.07, EARIN, "head", radii=[0.7, 1.0, 0.2])
    # ---- the topknot: a pom of fleece between the ears
    if hero:
        fleece(c, "pom", (0, -0.5, 5.3), (0.55, 0.58, 0.42), 48, 0.17, 0.23, "head", rng, MATS, zmin=-0.35, push=-0.04)
        DROP = clear_mat("#9FE3FF", 0.8, name="alpaca_sweat")
        c.ball("sweat", (0.09, 0.07, 0.13), (0.62, -0.85, 4.9), DROP, "head", seg=14, rings=10)
        c.cyl("sweattip", 0.075, 0.13, (0.62, -0.85, 5.03), DROP, "head", r2=0.0, seg=14, bevel=0.0)
    else:
        fleece(c, "pom", (0, -0.48, 5.42), (0.55, 0.58, 0.5), 58, 0.17, 0.23, "head", rng, MATS, zmin=-0.45, push=-0.04)
    # ---- fluffy thighs on slim fawn legs, two-toed hooves, a puff of a tail
    for s, n in ((1, "L"), (-1, "R")):
        fleece(c, "thigh" + n, (0.58 * s, 0.05, 1.05), (0.44, 0.47, 0.45), 30, 0.16, 0.21, "leg" + n, rng, MATS, push=-0.08)
        c.tube("shin" + n, [(0.6 * s, -0.05, 0.72), (0.62 * s, -0.12, 0.38), (0.64 * s, -0.18, 0.18)], 0.16, FACE, "leg" + n)
        for k in (-1, 1):
            c.ball("hoof%s%d" % (n, k + 1), (0.11, 0.17, 0.1), (0.64 * s + 0.075 * k, -0.33, 0.1), DARK, "leg" + n, seg=14, rings=8)
    fleece(c, "tailf", (0, 1.05, 1.85), (0.3, 0.28, 0.3), 14, 0.15, 0.19, "tail", rng, MATS)
    c.scale_pivot("head", 1.42 if alive else 1.3)   # a big cartoon head, so the face still reads under all that hair
    if not hero:
        for s, n in ((1, "L"), (-1, "R")):
            fleece(c, "upper" + n, (0.92 * s, -0.32, 2.72), (0.3, 0.3, 0.36), 14, 0.15, 0.2, "arm" + n, rng, MATS)
            c.tube("fore" + n, [(0.98 * s, -0.42, 2.5), (1.04 * s, -0.62, 2.22), (1.06 * s, -0.8, 2.02)], 0.14, FACE, "arm" + n)
            for k in (-1, 1):
                c.ball("fhoof%s%d" % (n, k + 1), (0.1, 0.14, 0.09), (1.06 * s + 0.06 * k, -0.9, 1.95), DARK, "arm" + n, seg=12, rings=8)
        return {"rarity": "EPIC", "name": "Boing Boing Alpaca", "gag": "BOING!", "cam": CAM, "exposure": 0.5}
    # ---- BOING!: it just patted the hairdo down for the guest behind, and the hairdo sprang back twice as tall
    c.pose("spine", rx=3)
    c.pose("head", rx=-10, rz=-6)
    c.pose("mouth", rx=8)
    if alive:   # BOING caught mid-air: the hairdo springs back so hard it yanks the alpaca off its hooves, mouth open
        c.move_pivot("hips", dz=0.45)
        c.pose("legL", rx=-30, ry=5)
        c.pose("legR", rx=24, ry=-5)
        c.pose("mouth", rx=16)
    bpy.context.view_layer.update()
    R, U = screen_axes(CAM)
    camd = Vector(CAM).normalized()
    plane = (0, 0, math.degrees(math.atan2(CAM[0], -CAM[1])))
    INK = mat("#3A2A4A", rough=0.5, name="alpaca_ink")
    B = posed(c, "head", (0, -0.5, 5.55))
    H, turns = (2.5, 3.5) if alive else (2.7, 3.5)

    def axis(u):
        if alive:   # still whipping over to one side: a wobbling spring, and a wider, less tall card
            return B + Vector((0, 0, H * u)) + R * (1.1 * u * u + 0.1 * math.sin(3 * math.pi * u))
        return B + Vector((0, 0, H * u)) + R * (0.4 * math.sin(math.pi * u) + 0.1 * math.sin(3 * math.pi * u))

    c.tube("hair_core", [tuple(axis(i / 10)) for i in range(11)], 0.33, FL, "root", radii=[1.1 - 0.25 * i / 10 for i in range(11)])
    N = 40 if alive else 42
    for k in range(N):   # a coil of fleece puffs round the core: the hairdo is a spring
        u = k / (N - 1)
        t = 2 * math.pi * turns * u
        rc = 0.52 - 0.12 * u
        p = axis(u) + Vector((rc * math.cos(t), rc * math.sin(t), 0))
        r = (0.31 - 0.07 * u) * rng.uniform(0.92, 1.08)
        c.ball("coil%d" % k, (r, r, r * 0.9), tuple(p), MATS[k % 2], "root", seg=14, rings=9)
    top = axis(1.0) + Vector((0, 0, 0.32))
    fleece(c, "hairtop", tuple(top), (0.48, 0.46, 0.4), 28, 0.18, 0.24, "root", rng, MATS)
    for s in (1, -1):   # still wobbling at the top, zipping up the sides
        for k in range(2):
            a0, a1 = (-38, 38) if s == 1 else (142, 218)
            speed_arc(c, "wobble%d_%d" % (s + 1, k), tuple(top), 0.95 + 0.28 * k, a0, a1, 0.05 if alive else 0.035, INK, "root",
                      plane=plane)
        for k in range(3):
            p0 = axis(0.42 + 0.12 * k) + R * (s * (0.98 + 0.16 * k))
            c.tube("zip%d_%d" % (s + 1, k), [tuple(p0), tuple(p0 + Vector((0, 0, 0.35))), tuple(p0 + Vector((0, 0, 0.7)))],
                   0.042 if alive else 0.03, INK, "root", radii=[0.3, 1.0, 0.3])
    if alive:   # ONE strong effect: the spring-back flings little clouds of fleece off both sides of the hairdo, and soft
        # puffs of dust stay on the floor where its hooves just were
        r2 = random.Random(157)
        for k in range(8):
            s = 1 if k % 2 == 0 else -1
            p = axis(r2.uniform(0.45, 0.95)) + R * (s * r2.uniform(1.05, 1.5)) + Vector((0, 0, r2.uniform(-0.2, 0.4)))
            rr = r2.uniform(0.17, 0.24)
            fleece(c, "fluff%d" % k, tuple(p), (rr, rr, rr * 0.9), 9, rr * 0.45, rr * 0.6, "root", r2, MATS)
        DUST = mat("#FFFBF2", rough=0.95, emit=0.12, name="alpaca_dust")
        for k, (x, y, kk) in enumerate(((0.72, -0.35, 0.5), (-0.68, -0.2, 0.44))):
            dust_puff(c, "dust%d" % k, (x, y, 0.22), kk, DUST, "root", seed=3 + k)
    # front hooves up and open beside its head: "I didn't touch it!"
    for s, n in ((1, "L"), (-1, "R")):
        sh = posed(c, "spine", (0.88 * s, -0.32, 2.85))
        el = sh + R * (0.55 * s) + Vector((0, -0.25, 0.25))
        hd = el + R * (0.2 * s) + Vector((0, -0.2, 0.62))
        fleece(c, "upper" + n, tuple(sh + (el - sh) * 0.35), (0.3, 0.3, 0.33), 14, 0.15, 0.2, "root", rng, MATS)
        c.tube("fore" + n, [tuple(sh + (el - sh) * 0.5), tuple(el), tuple(hd)], 0.17, FACE, "root")
        HW = Matrix.Translation(hd) @ facing_front(camd)
        for k in (-1, 1):
            c.ball("fhoof%s%d" % (n, k + 1), (0.095, 0.08, 0.15), None, DARK, "root", W=HW @ c.M((0.075 * k, 0, 0.08), (0, 8 * k, 0)),
                   seg=12, rings=8)
    return {"rarity": "EPIC", "name": "Boing Boing Alpaca", "gag": "BOING!", "cam": CAM, "exposure": 0.5}


# ================================================================ BEAUTY PASS (p9, 2026-12-24, D-077 PROPOSED)
# Andres asked for every creature to be "more beautiful, more alive, more aura, more everything"; popcorn drawn as
# plain circles in a line was his example of too simple. BEAUTY = False rebuilds every earlier pass exactly. The job
# key "beauty" turns on, for every builder at once:
#   - popcorn_b(): real popped popcorn, one lumpy kernel mesh with a hull fleck, in six flavours (cream, butter,
#     caramel, cheese, pink and blue candy); popcorn that is part of a body (Pecorcorn's wool) stays classic cream,
#   - eye_b(): shaded sclera, a coloured iris ring, a smaller pupil and a wet cornea that catches the lights,
#   - star4(): 4-point star sparkles with curved sides instead of two crossed balls,
#   - beautify_materials(): soft colour variation, a fine surface bump, sheen fuzz and a little subsurface on every
#     matte material (metals, glows, glass and eyes are left alone),
#   - add_aura(): a rarity aura made only of pieces Roblox can build (docs/creatures/BEAUTY-PASS.md),
#   - build_pellicano_b(): the in-game Legendary rebuilt from smooth feathered shapes, same pivots and size.
# Every builder's random layout stays put: popcorn_b() draws from the builder's rng exactly as popcorn() did.
BEAUTY = False
# "more alive" pass (2026-12-25, job key "alive", render tag p10): a bigger face, a pose caught mid-joke and ONE strong
# effect, in `alive` blocks inside the builders. False rebuilds the p9 beauty cards exactly, so both versions stay.
ALIVE = False
# hand rebuilds of the Epic shapes (2026-12-25, job key "rebuild", render tag p11, on top of the alive pass) and of the
# Rare shapes (same key, render tag p12): real anatomy instead of stacked primitives, in `rb` blocks inside the
# builders. False keeps p9 and p10 exactly.
REBUILD = False
EYE_IRIS = "#7A5230"   # warm hazel: the iris when a builder gives none (a builder may set c.iris_hex)
POP_DEFAULT = ("#FFF8E6", "#FFF1C9", "#FFE08A", "#F5C451")
POP_FLAVOURS = {   # flavour: (hex, roughness, coat, subsurface)
    "cream": ("#FFF8EA", 0.55, 0.0, 0.45),
    "butter": ("#FFEA8C", 0.4, 0.35, 0.35),
    "caramel": ("#F7A843", 0.22, 0.8, 0.25),
    "cheese": ("#FFB436", 0.6, 0.0, 0.3),
    "pink": ("#FF94CC", 0.3, 0.55, 0.3),
    "blue": ("#86D4FF", 0.3, 0.55, 0.3),
}
POP_MIX = ["cream"] * 6 + ["butter"] * 5 + ["caramel"] * 3 + ["cheese"] * 2 + ["pink"] * 2 + ["blue"] * 2
POP_BODY = ("wool", "tailpuff", "tuft", "hatcorn")   # popcorn that IS a body part (Pecorcorn) stays classic
# rarity aura: (glow colour, sparkle colours, stars, motes, floor ring strength, halo strength, light pillar)
AURA = {
    "RARE": ("#4FA3FF", ("#E3F1FF", "#8CC8FF"), 7, 6, 2.0, 0.0, False),
    "EPIC": ("#B36BFF", ("#F3E6FF", "#C99BFF"), 10, 9, 2.6, 0.32, False),
    # D-047 "projector light": warm white FFF4D6 + sky blue 96D2FF. Gold glow and gold sparkles stay the Mythic's.
    "LEGENDARY": ("#96D2FF", ("#FFF4D6", "#96D2FF"), 14, 12, 3.0, 0.4, True),
}


def _shade(hx, k):
    """A hex colour made darker (k < 1) or lighter toward white (k > 1), in display space."""
    h = hx.lstrip("#")
    rgb = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    if k <= 1.0:
        rgb = [v * k for v in rgb]
    else:
        t = min(1.0, k - 1.0)
        rgb = [v + (1.0 - v) * t for v in rgb]
    return "#%02X%02X%02X" % tuple(int(round(max(0.0, min(1.0, v)) * 255)) for v in rgb)


def _sock(node, name, kind, out=False):
    """A socket by name and type (a ShaderNodeMix has float, vector and colour sockets with the same names)."""
    socks = node.outputs if out else node.inputs
    for s in socks:
        if s.name == name and s.type == kind:
            return s
    return socks[name]


def _cached(key):
    m = _MATS.get(key)
    return m if (m is not None and m.name in bpy.data.materials) else None


def _bare_mat(name):
    """A node material with its Principled BSDF removed; returns (material, nodes, links, output node)."""
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nodes, links = m.node_tree.nodes, m.node_tree.links
    pb = nodes.get("Principled BSDF")
    if pb is not None:
        nodes.remove(pb)
    out = next(nd for nd in nodes if nd.type == "OUTPUT_MATERIAL")
    return m, nodes, links, out


# ---- popcorn

def _pop_mat(flavour):
    hx, rough, coat, sss = POP_FLAVOURS[flavour]
    key = "pop_%s" % flavour
    m = _cached(key)
    if m:
        return m
    m = mat(hx, rough=rough, coat=coat, sheen=0.3, name=key)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    b = nodes.get("Principled BSDF")
    b.inputs["Subsurface Weight"].default_value = sss
    b.inputs["Subsurface Radius"].default_value = (1.0, 0.7, 0.4)
    b.inputs["Subsurface Scale"].default_value = 0.04
    b.inputs["Emission Color"].default_value = hexcol(hx)   # a faint inner glow keeps small kernels bright in shade
    b.inputs["Emission Strength"].default_value = 0.14
    try:
        b.subsurface_method = "BURLEY"
    except Exception:
        pass
    # puffed starch is never one flat colour: a light, toasty mottling and a soft bump
    tc = nodes.new("ShaderNodeTexCoord")
    nz = nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 6.0
    nz.inputs["Detail"].default_value = 3.0
    links.new(tc.outputs["Object"], nz.inputs["Vector"])
    rp = nodes.new("ShaderNodeValToRGB")
    rp.color_ramp.elements[0].position = 0.35
    rp.color_ramp.elements[0].color = hexcol(_shade(hx, 0.92))
    rp.color_ramp.elements[1].position = 0.68
    rp.color_ramp.elements[1].color = hexcol(_shade(hx, 1.06))
    links.new(nz.outputs["Fac"], rp.inputs["Fac"])
    links.new(rp.outputs["Color"], b.inputs["Base Color"])
    bp = nodes.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = 0.12
    bp.inputs["Distance"].default_value = 0.01
    links.new(nz.outputs["Fac"], bp.inputs["Height"])
    links.new(bp.outputs["Normal"], b.inputs["Normal"])
    m["beauty_done"] = True
    return m


def _hull_mat():
    m = _cached("pop_hull")
    if m:
        return m
    m = mat("#94531A", rough=0.28, coat=0.6, name="pop_hull")
    m["beauty_done"] = True
    return m


def _cloud_bm(lr, k, lobes=(5, 8), core=0.42, off=(0.42, 0.6), rad=(0.34, 0.5), zmin=-0.45, wrinkle=0.018, subdiv=3):
    """A puffy cloud shape (a popped kernel, a puff of chalk dust): a union of round lobes about a core, built as one
    smooth mesh with creases where the lobes meet. Returns (bmesh, surf) where surf(d) is the surface point along d."""
    puffs = []
    for i in range(lr.randint(*lobes)):
        d = Vector((lr.uniform(-1, 1), lr.uniform(-1, 1), lr.uniform(zmin, 1)))
        d = d.normalized() if d.length > 1e-3 else Vector((0, 0, 1))
        puffs.append((d, lr.uniform(*off), lr.uniform(*rad)))
    ph = [lr.uniform(0, 6.3) for _ in range(6)]
    sq = Vector((lr.uniform(0.88, 1.0), lr.uniform(0.88, 1.0), lr.uniform(0.82, 1.0)))

    def radius(d):
        best = core
        for l, o, rho in puffs:   # the far side of each lobe sphere along d
            cd = o * d.dot(l)
            disc = cd * cd - o * o + rho * rho
            if disc > 0.0:
                best = max(best, cd + math.sqrt(disc))
        wob = 0.035 * math.sin(7 * d.x + ph[0]) * math.sin(6 * d.y + ph[1]) * math.sin(8 * d.z + ph[2])
        wr = wrinkle * math.sin(17 * d.x + ph[3]) * math.sin(15 * d.y + ph[4]) * math.sin(16 * d.z + ph[5])
        return best + wob + wr

    def surf(d):
        d = Vector(d).normalized()
        return Vector((d.x * sq.x, d.y * sq.y, d.z * sq.z)) * (radius(d) * k)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    for v in bm.verts:
        v.co = surf(v.co)
    return bm, surf


def dust_puff(c, name, center, k, material, parent="root", seed=1):
    """A soft cloud of chalk dust or smoke: one lumpy mesh instead of a cluster of balls."""
    lr = random.Random(seed * 7919 + len(name))
    bm, _ = _cloud_bm(lr, k, lobes=(7, 10), core=0.5, off=(0.45, 0.72), rad=(0.26, 0.46), zmin=-0.5, wrinkle=0.012)
    ob = c._mesh(name, bm, material)
    return c._place(ob, c.M(center, (0, 0, lr.uniform(0, 360))), parent)


def blob_mesh(c, name, elems, material, parent="root", res=0.08, thresh=0.6):
    """A smooth organic body from metaball elements, frozen into one mesh: soft joints, no seams where parts meet.
    elems: (x, y, z, radius) balls or (x, y, z, radius, (sx, sy, sz)) ellipsoids, in creature space. A lone ball shows
    about 0.58 of its radius; balls 0.25 radius apart make a tube about 0.71 radius thick (tube_elems() does that)."""
    mb = bpy.data.metaballs.new("%s_%s_mb" % (c.cid, name))
    mb.resolution = res
    mb.render_resolution = res
    mb.threshold = thresh
    for e_ in elems:
        el = mb.elements.new()
        el.co = tuple(e_[:3])
        el.radius = e_[3]
        el.stiffness = 2.0
        if len(e_) > 4:
            el.type = "ELLIPSOID"
            el.size_x, el.size_y, el.size_z = e_[4]
        else:
            el.type = "BALL"
    tmp = bpy.data.objects.new("%s_%s_mbtmp" % (c.cid, name), mb)
    bpy.context.scene.collection.objects.link(tmp)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp, do_unlink=True)
    bpy.data.metaballs.remove(mb)
    me.name = "%s_%s" % (c.cid, name)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.materials.clear()
    me.materials.append(material)
    ob = bpy.data.objects.new("%s_%s" % (c.cid, name), me)
    c._link(ob)
    return c._place(ob, Matrix.Identity(4), parent)


def tube_elems(a, b, w0, w1, start=0.0):
    """Metaball balls along a -> b for blob_mesh(): a tube tapering from half-width w0 to w1, from fraction `start` on."""
    a, b = Vector(a), Vector(b)
    L = max(1e-4, (b - a).length)
    out = []
    s = start * L
    while s <= L + 1e-6:
        w = w0 + (w1 - w0) * s / L
        p = a + (b - a) * (s / L)
        out.append((p.x, p.y, p.z, w * 1.4))
        s += max(0.03, 0.35 * w)
    return out


def sculpt_r(d, radii, lobes, power=2.0):
    """Radius of a hand-sculpted shape along unit direction d: the ellipsoid `radii` (power above 2 squares it off
    toward a soft box) pushed out by smooth lobes. A lobe is (unit direction, amount, angular width in degrees,
    sharpness: 2 a soft bump, nearer 1 a pointed tuft), or for an oval lobe such as a snout (direction, amount,
    (width to the side, width up, width down), sharpness, side, up)."""
    rx, ry, rz = radii
    if power == 2.0:
        r = 1.0 / math.sqrt((d.x / rx) ** 2 + (d.y / ry) ** 2 + (d.z / rz) ** 2)
    else:
        r = (abs(d.x / rx) ** power + abs(d.y / ry) ** power + abs(d.z / rz) ** power) ** (-1.0 / power)
    for lb in lobes:
        ld, amp, w, sharp = lb[:4]
        cs = d.dot(ld)
        if isinstance(w, tuple):
            if cs <= 0.0:
                continue
            ax = math.degrees(math.atan2(d.dot(lb[4]), cs))
            ay = math.degrees(math.atan2(d.dot(lb[5]), cs))
            q = (ax / w[0]) ** 2 + (ay / (w[1] if ay > 0 else w[2])) ** 2
            r += amp * math.exp(-q ** (sharp / 2.0))
        else:
            a = math.degrees(math.acos(max(-1.0, min(1.0, cs))))
            r += amp * math.exp(-((a / w) ** sharp))
    return r


def sculpt_mesh(c, name, center, radii, lobes, material, parent, mask_fn=None, nu=144, nv=96, power=2.0):
    """One hand-sculpted closed shape round `center` (creature space): an ellipsoid pushed out along each direction by
    smooth lobes (sculpt_r: a snout, pointed cheek tufts), smooth-shaded, no seams. mask_fn(p), p relative to center,
    paints a second colour (0 to 1 per vertex) into the "vmask" attribute that mask_mat() mixes by. Returns
    (object, on_surface) where on_surface(p, lift) moves a creature-space point out along its direction from center onto
    the sculpted surface, `lift` above it (to seat a blush, a tear or a mouth on the new face)."""
    up = Vector((0, 0, 1))
    L = []
    for lb in lobes:
        ld = Vector(lb[0]).normalized()
        if isinstance(lb[2], tuple):
            eu = (up - ld * up.dot(ld)).normalized()
            L.append((ld, lb[1], lb[2], lb[3], ld.cross(eu), eu))
        else:
            L.append((ld, lb[1], lb[2], lb[3]))
    cen = Vector(center)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=nu, v_segments=nv, radius=1.0)
    for v in bm.verts:
        d = v.co.normalized()
        v.co = cen + d * sculpt_r(d, radii, L, power)
    ob = c._mesh(name, bm, material)
    if mask_fn is not None:   # mask_fn may return one value or a tuple (vmask, vmask2, ...) for more colours
        vals = [mask_fn(v.co - cen) for v in ob.data.vertices]
        vals = [vv if isinstance(vv, tuple) else (vv,) for vv in vals]
        for k in range(len(vals[0])):
            at = ob.data.attributes.new("vmask" if k == 0 else "vmask%d" % (k + 1), "FLOAT", "POINT")
            at.data.foreach_set("value", [max(0.0, min(1.0, vv[k])) for vv in vals])
    c._place(ob, Matrix.Identity(4), parent)

    def on_surface(p, lift=0.0):
        d = (Vector(p) - cen).normalized()
        return cen + d * (sculpt_r(d, radii, L, power) + lift)
    return ob, on_surface


def mask_mat(name, hex_a, hex_b, rough=0.6, sheen=0.4, more=()):
    """A matte material in two colours mixed by the mesh's "vmask" attribute (0 = hex_a, 1 = hex_b), so one sculpted
    mesh carries its own painted markings (a fox's white cheeks) with soft edges and no seams. Each colour in `more` is
    painted over that by the next attribute (vmask2, vmask3, ...). beautify_materials() adds its colour variation,
    volume and fuzz on top, as on any matte material."""
    m = _cached(name)
    if m:
        return m
    m = mat(hex_a, rough=rough, sheen=sheen, name=name)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    b = nodes.get("Principled BSDF")
    prev = None
    for k, hx in enumerate((hex_b,) + tuple(more)):
        at = nodes.new("ShaderNodeAttribute")
        at.attribute_type = "GEOMETRY"
        at.attribute_name = "vmask" if k == 0 else "vmask%d" % (k + 1)
        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        links.new(at.outputs["Fac"], _sock(mix, "Factor", "VALUE"))
        if prev is None:
            _sock(mix, "A", "RGBA").default_value = hexcol(hex_a)
        else:
            links.new(prev, _sock(mix, "A", "RGBA"))
        _sock(mix, "B", "RGBA").default_value = hexcol(hx)
        prev = _sock(mix, "Result", "RGBA", out=True)
    links.new(prev, b.inputs["Base Color"])
    m["sss_scale"] = 0.015   # the beauty pass's soft subsurface would blur the painted edges into smudges
    return m


def smoothstep(e0, e1, x):
    """0 at e0, 1 at e1, smooth in between (e1 may be below e0)."""
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def skin_folds(m, scale=0.7, distortion=3.0, strength=0.3):
    """Soft horizontal skin folds (fat rolls, wrinkles) in a material's bump, in object space so they stay level after
    the plush step. Leaves a material alone if something already drives its normal."""
    nt = m.node_tree
    p = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if p is None or p.inputs["Normal"].is_linked:
        return
    tc = nt.nodes.new("ShaderNodeTexCoord")
    wv = nt.nodes.new("ShaderNodeTexWave")
    wv.wave_type = "BANDS"
    wv.bands_direction = "Z"
    wv.inputs["Scale"].default_value = scale
    wv.inputs["Distortion"].default_value = distortion
    wv.inputs["Detail"].default_value = 2.0
    nt.links.new(tc.outputs["Object"], wv.inputs["Vector"])
    bp = nt.nodes.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = strength
    bp.inputs["Distance"].default_value = 0.03
    nt.links.new(wv.outputs["Fac"], bp.inputs["Height"])
    nt.links.new(bp.outputs["Normal"], p.inputs["Normal"])


# ---------------------------------------------------------------- Rare hand rebuilds (p12) kit

def jewel_mat(name, stops, rough=0.16, metal=0.55, coat=1.0, blend=0.35, ribs=0.0, ribs_axis="X", ribs_scale=6.0):
    """A jewel beetle's shell: its colour slides through `stops` [(hex, position), ...] from where it faces you to its
    rim (Layer Weight Facing through a ramp), glossy and a little metallic under a clear coat. `ribs` adds fine raised
    lines across `ribs_axis` (a scarab's striae) to its bump."""
    m = _cached(name)
    if m:
        return m
    m = mat(stops[0][0], rough=rough, metal=metal, coat=coat, name=name)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    b = nodes.get("Principled BSDF")
    lw = nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = blend
    rp = nodes.new("ShaderNodeValToRGB")
    cr = rp.color_ramp
    for k in range(len(stops) - 2):   # even spacing first, then the real positions in order (keeps the ramp sorted)
        cr.elements.new((k + 1) / (len(stops) - 1))
    for el, (hx, pos) in zip(cr.elements, stops):
        el.position = pos
        el.color = hexcol(hx)
    links.new(lw.outputs["Facing"], rp.inputs["Fac"])
    links.new(rp.outputs["Color"], b.inputs["Base Color"])
    if ribs > 0:
        tc = nodes.new("ShaderNodeTexCoord")
        wv = nodes.new("ShaderNodeTexWave")
        wv.wave_type = "BANDS"
        wv.bands_direction = ribs_axis
        wv.inputs["Scale"].default_value = ribs_scale
        wv.inputs["Distortion"].default_value = 0.0
        links.new(tc.outputs["Object"], wv.inputs["Vector"])
        bp = nodes.new("ShaderNodeBump")
        bp.inputs["Strength"].default_value = ribs
        bp.inputs["Distance"].default_value = 0.02
        links.new(wv.outputs["Fac"], bp.inputs["Height"])
        links.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def fur_strokes(m, scale=36.0, stretch=0.16, strength=0.24):
    """Combed fur in a material's bump: noise stretched along Z (object space) into fine streaks running down the
    coat, so a smooth sculpted body reads as fur at card size. Leaves a material alone if something already drives
    its normal (beautify_materials then skips its own fine bump)."""
    nt = m.node_tree
    p = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if p is None or p.inputs["Normal"].is_linked:
        return
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0, 1.0, stretch)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = scale
    nz.inputs["Detail"].default_value = 4.0
    nt.links.new(mp.outputs["Vector"], nz.inputs["Vector"])
    bp = nt.nodes.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = strength
    bp.inputs["Distance"].default_value = 0.02
    nt.links.new(nz.outputs["Fac"], bp.inputs["Height"])
    nt.links.new(bp.outputs["Normal"], p.inputs["Normal"])


def scale_belly_mat(name, light_hex, dark_hex, belly_hex, belly_dark_hex, axis=(0.0, 0.0, 1.0), freq=9.0, belly_freq=15.0,
                    scale=10.0, edge=0.82):
    """scale_mat() with a painted belly: where the mesh's "vmask" attribute is 1 the dark bands give way to the belly's
    own fine bands (a skink's belly scales run in rows), the scale lines running on across both, so one sculpted body
    carries its back and its belly with a soft edge and no seam."""
    m = _cached(name)
    if m:
        return m
    m = scale_mat(name, light_hex, dark_hex, axis=axis, freq=freq, scale=scale, edge=edge)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    mul = next(n for n in nodes if n.type == "VECT_MATH" and n.operation == "MULTIPLY")
    base = mul.inputs[0].links[0].from_socket
    tc = next(n for n in nodes if n.type == "TEX_COORD")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs[0])
    mm = nodes.new("ShaderNodeMath")
    mm.operation = "MULTIPLY"
    links.new(sep.outputs[2], mm.inputs[0])
    mm.inputs[1].default_value = belly_freq
    sn = nodes.new("ShaderNodeMath")
    sn.operation = "SINE"
    links.new(mm.outputs[0], sn.inputs[0])
    mad = nodes.new("ShaderNodeMath")
    mad.operation = "MULTIPLY_ADD"
    links.new(sn.outputs[0], mad.inputs[0])
    mad.inputs[1].default_value = 0.5
    mad.inputs[2].default_value = 0.5
    br = nodes.new("ShaderNodeValToRGB")
    br.color_ramp.interpolation = "CONSTANT"
    br.color_ramp.elements[0].position = 0.0
    br.color_ramp.elements[0].color = hexcol(belly_hex)
    br.color_ramp.elements[1].position = 0.5
    br.color_ramp.elements[1].color = hexcol(belly_dark_hex)
    links.new(mad.outputs[0], br.inputs["Fac"])
    at = nodes.new("ShaderNodeAttribute")
    at.attribute_type = "GEOMETRY"
    at.attribute_name = "vmask"
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    links.new(at.outputs["Fac"], _sock(mix, "Factor", "VALUE"))
    links.new(base, _sock(mix, "A", "RGBA"))
    links.new(br.outputs["Color"], _sock(mix, "B", "RGBA"))
    links.new(_sock(mix, "Result", "RGBA", out=True), mul.inputs[0])
    return m


def wing_mat(name, stops=(("#D2F7FF", 0.0), ("#B7C6FF", 0.38), ("#F2B5FF", 0.68), ("#FFE7A3", 1.0)), alpha=0.5, glow=0.75):
    """An insect's see-through wing: an iridescent gradient along the wing (Generated X) glowing softly with a faint
    gloss, `alpha` of it showing over the clear part. Marked beauty_done so the beauty pass leaves it alone."""
    m = _cached(name)
    if m:
        return m
    m, nodes, links, out = _bare_mat(name)
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Generated"], sep.inputs[0])
    ramp = nodes.new("ShaderNodeValToRGB")
    el = ramp.color_ramp.elements
    el[0].position, el[0].color = stops[0][1], hexcol(stops[0][0])
    el[1].position, el[1].color = stops[-1][1], hexcol(stops[-1][0])
    for hx, pos in stops[1:-1]:
        e = el.new(pos)
        e.color = hexcol(hx)
    links.new(sep.outputs[0], ramp.inputs["Fac"])
    em = nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = glow
    links.new(ramp.outputs["Color"], em.inputs["Color"])
    gl = nodes.new("ShaderNodeBsdfGlossy")
    gl.inputs["Roughness"].default_value = 0.08
    add = nodes.new("ShaderNodeAddShader")
    links.new(em.outputs[0], add.inputs[0])
    links.new(gl.outputs[0], add.inputs[1])
    tr = nodes.new("ShaderNodeBsdfTransparent")
    mix = nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = alpha
    links.new(tr.outputs[0], mix.inputs[1])
    links.new(add.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], out.inputs["Surface"])
    try:
        m.surface_render_method = "BLENDED"
    except Exception:
        pass
    m["beauty_done"] = True
    _MATS[name] = m
    return m


def claw_tip(c, name, tip, d, r, material, parent, h=None):
    """A small cone (a claw) on the end of a finger or toe at `tip`, pointing along d."""
    h = h or r * 2.4
    dn = Vector(d).normalized()
    c.cyl(name, r, h, None, material, parent, r2=0.0, seg=8, bevel=0.0, W=Matrix.Translation(Vector(tip) + dn * (h * 0.45)) @ facing(dn))


def displace_mesh(ob, center, fn):
    """Moves each vertex of a sculpted mesh out along its direction from `center` by fn(p) studs (p relative to
    center; negative cuts in), for grooves and ridges that lobes can't make, such as the seams between belly plates."""
    cen = Vector(center)
    me = ob.data
    for v in me.vertices:
        p = v.co - cen
        L = p.length
        if L > 1e-6:
            v.co = cen + p * ((L + fn(p)) / L)
    me.update()


def surface_box(c, name, size, W, material, parent, on_surface, lift=0.0, cuts=8):
    """A thin box (size; its frame W faces -Y like prisms) bent onto a sculpted surface: every vertex moves out along
    its direction from the shape's centre onto the skin, the box's front size[1] above it and its back `lift` above it,
    so a flat strip (a film-strip eye patch) hugs a round head instead of poking out of it. Returns the object."""
    sx, sy, sz = size
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=cuts, use_grid_fill=True)
    for v in bm.verts:
        p = W @ Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
        v.co = on_surface(p, lift + (0.5 - v.co.y) * sy)
    ob = c._mesh(name, bm, material, smooth=False)
    return c._place(ob, Matrix.Identity(4), parent)


def surface_frame(on_surface, p, lift=0.0, spin=0.0):
    """A frame seated on a sculpted surface at the point under p: its -Y looks out of the skin (the front of eyes,
    boxes and prisms), turned `spin` degrees round that axis. Returns (point, matrix)."""
    q = on_surface(p, lift)
    n = (q - on_surface(p, lift - 0.1)).normalized()
    return q, Matrix.Translation(q) @ facing_front(n) @ Matrix.Rotation(math.radians(spin), 4, "Y")


def insect_leg(c, name, pts, r, mats, parent, teeth=0, out=None):
    """A beetle's leg through pts = (hip, knee, ankle, toe): a ball joint at the hip, a thick femur that bulges in the
    middle, a tibia that widens toward the ankle (with `teeth` digging teeth on the side `out`, away from the body), a
    tarsus of three shrinking beads and two little hooked claws. mats = (femur, tibia and foot, joints, claws)."""
    FEM, TIB, JNT, CLW = mats
    hip, knee, ankle, toe = [Vector(p) for p in pts]
    c.ball(name + "_coxa", r * 1.4, tuple(hip), JNT, parent, seg=16, rings=10)
    c.tube(name + "_femur", [tuple(hip), tuple((hip + knee) / 2), tuple(knee)], r * 1.3, FEM, parent,
           radii=[0.8, 1.12, 0.72])
    c.ball(name + "_knee", r * 0.98, tuple(knee), JNT, parent, seg=14, rings=8)
    c.tube(name + "_tibia", [tuple(knee), tuple(knee.lerp(ankle, 0.5)), tuple(ankle)], r * 0.9, TIB, parent,
           radii=[0.72, 0.86, 1.0])
    d = (ankle - knee).normalized()
    if teeth and out is not None:
        o = Vector(out)
        o = (o - d * o.dot(d)).normalized()
        for k in range(teeth):
            q = knee.lerp(ankle, 0.5 + 0.2 * k)
            c.cyl(name + "_tooth%d" % k, r * 0.38, r * 0.95, None, TIB, parent, r2=0.0, seg=8, bevel=0.0,
                  W=Matrix.Translation(q + o * r * (0.7 + 0.12 * k)) @ facing(o))
    dt = toe - ankle
    for k in range(4):   # overlapping beads, so the foot reads as one jointed piece and not a dotted line
        c.ball(name + "_tars%d" % k, r * (0.56 - 0.07 * k), tuple(ankle + dt * ((k + 0.5) / 4.2)), CLW, parent,
               seg=10, rings=6)
    dn = dt.normalized()
    bend = (knee - hip).cross(ankle - knee)
    bn = bend.normalized() if bend.length > 1e-6 else dn.orthogonal().normalized()
    sv = dn.cross(bn).normalized()
    for e in (1, -1):
        p1 = toe + dn * r * 0.5 + sv * e * r * 0.38
        p2 = p1 + dn * r * 0.3 - sv * e * r * 0.12 + bn * r * 0.35
        c.tube(name + "_claw%d" % (e + 1), [tuple(toe), tuple(p1), tuple(p2)], r * 0.2, CLW, parent, radii=[1.0, 0.75, 0.2])


PLUSH_DONE = ("CiakCiakPellicano", "MuahMuahStellina")   # rebuilt by hand: their bodies are already one smooth mesh
# beauty-pass palette upgrades, applied through hexcol() while that creature is built (render_job sets RECOLOR)
BEAUTY_PALETTES = {
    # the anteater read grey under the card lights: warm sand fur, honey limbs, a lighter hair flag
    "SlurpSlurpFormichiere": {"#C2AE98": "#CDAE88", "#E3D4C2": "#F2E2C8", "#86705F": "#8C6B4F", "#7D6857": "#8A6A4E",
                              "#957F6B": "#AE8D6C", "#6A5748": "#7A5B41", "#AA9580": "#C8A882"},
    # glossy lighter warts read as candy bumps on the pink suit
    "GrrGrrGeco": {"#C93F86": "#FF86BE"},
}
_PLUSH_SKIP = ("lid", "eye", "lash", "brow", "pupil", "iris", "shine", "tooth", "teeth", "fang", "claw", "nail",
               "whisk", "text", "letter", "aura_", "pop", "sclera", "cornea", "lens")


def _plain_surface(m):
    """True for an ordinary opaque, non-metal, non-glowing surface material (the kind a body is made of)."""
    nt = m.node_tree if m is not None else None
    if nt is None or m.get("beauty_done") or m.name.startswith("aura_") or any(k in m.name for k in _BEAUTY_SKIP):
        return False
    p = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if p is None or any(n.type == "EMISSION" for n in nt.nodes):
        return False
    for key, bad in (("Emission Strength", lambda v: v > 0.01), ("Alpha", lambda v: v < 0.999),
                     ("Transmission Weight", lambda v: v > 0.01), ("Metallic", lambda v: v >= 0.5)):
        s = p.inputs.get(key)
        if s is not None and (bad(s.default_value) or (s.is_linked and key != "Metallic")):
            return False
    return True


def plush_merge(c, voxel=0.035, iters=8, factor=0.5, min_dim=0.3):
    """Beauty pass for creatures still built from stacked balls and tubes: each group of big parts that share one plain
    material becomes ONE seamless mesh (voxel remesh, then smoothed), so the joints read like a single sculpted toy.
    Runs after posing, in world space; small parts, faces, open shells and special materials are left alone.
    Returns how many parts were merged."""
    vl = bpy.context.view_layer
    vl.update()
    dg = bpy.context.evaluated_depsgraph_get()
    groups = {}
    for ob in list(c.objs):
        if ob.type != "MESH" or len(ob.data.materials) != 1 or ob.data.materials[0] is None:
            continue
        if any(k in ob.name.lower() for k in _PLUSH_SKIP) or min(ob.dimensions) < min_dim:
            continue
        if "vmask" in ob.data.attributes:   # a sculpted mesh with painted markings: the remesh would wipe its paint
            continue
        m = ob.data.materials[0]
        if _plain_surface(m):
            groups.setdefault(m.name, []).append(ob)
    merged = 0
    for mname, obs in groups.items():
        if len(obs) < 2:
            continue
        bm = bmesh.new()
        good = []
        for ob in obs:
            me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
            me.transform(ob.matrix_world)
            tb = bmesh.new()
            tb.from_mesh(me)
            closed = len(tb.faces) > 0 and not any(e.is_boundary or not e.is_manifold for e in tb.edges)
            tb.free()
            if closed:
                bm.from_mesh(me)   # appends this part to the group's mesh
                good.append(ob)
            bpy.data.meshes.remove(me)
        if len(good) < 2:
            bm.free()
            continue
        me = bpy.data.meshes.new("%s_plushsrc" % c.cid)
        bm.to_mesh(me)
        bm.free()
        tmp = bpy.data.objects.new("%s_plushtmp" % c.cid, me)
        bpy.context.scene.collection.objects.link(tmp)
        rm = tmp.modifiers.new("remesh", "REMESH")
        rm.mode = "VOXEL"
        rm.voxel_size = voxel
        rm.adaptivity = 0.0
        sm = tmp.modifiers.new("smooth", "SMOOTH")
        sm.factor = factor
        sm.iterations = iters
        vl.update()
        me2 = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        bpy.data.objects.remove(tmp, do_unlink=True)
        bpy.data.meshes.remove(me)
        if len(me2.polygons) < 50:   # the remesh failed: keep the original parts
            bpy.data.meshes.remove(me2)
            continue
        me2.name = "%s_plush_%s" % (c.cid, mname)
        me2.polygons.foreach_set("use_smooth", [True] * len(me2.polygons))
        me2.materials.clear()
        me2.materials.append(bpy.data.materials[mname])
        c._link(bpy.data.objects.new(me2.name, me2))   # already posed, so it lives in world space with no parent
        for ob in good:
            c.objs.remove(ob)
            bpy.data.objects.remove(ob, do_unlink=True)
        merged += len(good)
    vl.update()
    return merged


def quill_pts(L, w, n=12, asym=0.12, root=0.18):
    """Outline (x, z) of a real feather along +X: a narrow quill root, the widest part a little before the middle and a
    soft pointed tip, one vane a little wider than the other (feather_pts() is a blunt finger)."""
    bot, top = [], []
    for i in range(1, n):
        t = i / n
        hw = (w / 2) * max(root, math.sin(math.pi * t ** 0.8) ** 0.6)
        bot.append((L * t, -hw * (1.0 - asym)))
        top.append((L * t, hw * (1.0 + asym)))
    r0 = (w / 2) * root
    return [(0.0, -r0)] + bot + [(L, 0.0)] + top[::-1] + [(0.0, r0)]


def popcorn_b(c, name, center, s, parent, rng, palette=POP_DEFAULT):
    """A real popped kernel: a union of 5 to 8 puffs round a core (creases where they meet), a little wobble, and a
    brown hull fleck on most snack kernels. It draws from rng exactly as popcorn() did, so the builder's layout holds."""
    n = rng.choice((3, 4, 4))
    draws = []
    for i in range(n):
        draws += [rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(0.42, 0.62),
                  rng.uniform(0.8, 1.0), rng.uniform(0.8, 1.0)]
        rng.choice(palette)
        draws += [rng.uniform(0, 90), rng.uniform(0, 90)]
    lr = random.Random(abs(int(sum(draws) * 1e6)) ^ (len(name) * 7919))
    body = name.startswith(POP_BODY)
    if body:
        flav = lr.choice(("cream", "cream", "cream", "butter"))
    elif tuple(palette) != POP_DEFAULT:
        flav = "cream"   # a builder's own palette (Pecorcorn's white tuft): keep it pale
    else:
        flav = lr.choice(POP_MIX)
    k = s * 1.25   # Andres found the popcorn tiny: bigger, still sitting in its pile or bucket
    bm, surf = _cloud_bm(lr, k, subdiv=3 if s >= 0.22 else 2)
    if not body and lr.random() < 0.6:   # the brown hull fleck that says "popcorn", on the flatter underside
        hd = Vector((lr.uniform(-0.6, 0.6), lr.uniform(-0.6, 0.6), -1.0)).normalized()
        surf_p = surf(hd)
        g = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
        Mh = Matrix.Translation(surf_p * 0.97) @ hd.to_track_quat("Z", "Y").to_matrix().to_4x4() @ \
            Matrix.Diagonal((k * 0.17, k * 0.12, k * 0.045, 1.0))
        bmesh.ops.transform(bm, matrix=Mh, verts=g["verts"])
        for f in {f for v in g["verts"] for f in v.link_faces}:
            f.material_index = 1
    me = bpy.data.meshes.new("%s_%s" % (c.cid, name))
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.materials.append(_pop_mat(flav))
    me.materials.append(_hull_mat())
    ob = bpy.data.objects.new("%s_%s" % (c.cid, name), me)
    c._link(ob)
    return c._place(ob, c.M(center, (lr.uniform(0, 360), lr.uniform(0, 360), lr.uniform(0, 360))), parent)


# ---- sparkles

def star4(c, name, center, s, material, parent="root", rot=(0, 0, 0), W=None):
    """A flat 4-point star with curved, pinched sides (the classic sparkle), facing -Y before rot."""
    pts = []
    for i in range(48):
        t = 2 * math.pi * i / 48
        ct, st = math.cos(t), math.sin(t)
        pts.append((s * math.copysign(abs(ct) ** 3.4, ct), s * math.copysign(abs(st) ** 3.4, st)))
    return c.prism(name, pts, max(0.01, s * 0.05), center, material, parent, rot=rot, bevel=0.0, W=W)


# ---- eyes

def _sclera_mat():
    m = _cached("eye_white_b")
    if m:
        return m
    m = mat("#FFFFFF", rough=0.3, coat=0.4, name="eye_white_b")
    nodes, links = m.node_tree.nodes, m.node_tree.links
    b = nodes.get("Principled BSDF")
    lw = nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.35
    rp = nodes.new("ShaderNodeValToRGB")
    rp.color_ramp.elements[0].position = 0.25
    rp.color_ramp.elements[0].color = hexcol("#FFFFFF")
    rp.color_ramp.elements[1].position = 0.92
    rp.color_ramp.elements[1].color = hexcol("#C7D0E4")
    links.new(lw.outputs["Facing"], rp.inputs["Fac"])
    links.new(rp.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Subsurface Weight"].default_value = 0.2
    b.inputs["Subsurface Scale"].default_value = 0.03
    m["beauty_done"] = True
    return m


def _iris_mat(hx):
    key = "iris_b_" + hx.lstrip("#")
    m = _cached(key)
    if m:
        return m
    m = mat(hx, rough=0.22, coat=0.6, name=key)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    b = nodes.get("Principled BSDF")
    tc = nodes.new("ShaderNodeTexCoord")
    sub = nodes.new("ShaderNodeVectorMath")
    sub.operation = "SUBTRACT"
    sub.inputs[1].default_value = (0.5, 0.5, 0.5)
    links.new(tc.outputs["Generated"], sub.inputs[0])
    flat = nodes.new("ShaderNodeVectorMath")
    flat.operation = "MULTIPLY"
    flat.inputs[1].default_value = (2.0, 0.0, 2.0)
    links.new(sub.outputs["Vector"], flat.inputs[0])
    ln = nodes.new("ShaderNodeVectorMath")
    ln.operation = "LENGTH"
    links.new(flat.outputs["Vector"], ln.inputs[0])
    rp = nodes.new("ShaderNodeValToRGB")
    cr = rp.color_ramp
    cr.elements[0].position = 0.0
    cr.elements[0].color = hexcol(_shade(hx, 1.45))
    cr.elements[1].position = 1.0
    cr.elements[1].color = hexcol("#140F22")
    for pos, hh in ((0.45, hx), (0.8, _shade(hx, 0.6)), (0.9, "#140F22")):
        el = cr.elements.new(pos)
        el.color = hexcol(hh)
    links.new(ln.outputs["Value"], rp.inputs["Fac"])
    # fine radial fibres
    nz = nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 24.0
    links.new(tc.outputs["Generated"], nz.inputs["Vector"])
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    _sock(mix, "Factor", "VALUE").default_value = 0.35
    links.new(rp.outputs["Color"], _sock(mix, "A", "RGBA"))
    links.new(nz.outputs["Color"], _sock(mix, "B", "RGBA"))
    links.new(_sock(mix, "Result", "RGBA", out=True), b.inputs["Base Color"])
    m["beauty_done"] = True
    return m


def _cornea_mat():
    """A wet, clear dome: see-through head-on, glossy at the rim and where it mirrors a light."""
    m = _cached("cornea_b")
    if m:
        return m
    m, nodes, links, out = _bare_mat("cornea_b")
    tr = nodes.new("ShaderNodeBsdfTransparent")
    gl = nodes.new("ShaderNodeBsdfGlossy")
    gl.inputs["Roughness"].default_value = 0.04
    fr = nodes.new("ShaderNodeFresnel")
    fr.inputs["IOR"].default_value = 1.5
    mx = nodes.new("ShaderNodeMixShader")
    links.new(fr.outputs["Fac"], mx.inputs[0])
    links.new(tr.outputs[0], mx.inputs[1])
    links.new(gl.outputs[0], mx.inputs[2])
    links.new(mx.outputs[0], out.inputs["Surface"])
    m.diffuse_color = (1.0, 1.0, 1.0, 0.15)
    m["beauty_done"] = True
    _MATS["cornea_b"] = m
    return m


def eye_b(c, name, F, r, parent, pupil, look, iris, lid, lid_mat, lid_tilt, shine, depth, lash):
    """Creature.eye() for the beauty pass: same placement, size and expression, more life."""
    def at(loc, rot=(0, 0, 0)):
        return F @ c.M(loc, rot)
    c.ball(name + "_white", (r, r * depth, r), None, _sclera_mat(), parent, W=at((0, 0, 0)), seg=32, rings=18)
    px, pz = look[0] * r * 0.35, look[1] * r * 0.35
    ir = r * pupil * (1.35 if iris else 1.2)
    pr = r * pupil * (0.78 if iris else 0.66)
    c.ball(name + "_iris", (ir, r * 0.2, ir), None, _iris_mat(iris or getattr(c, "iris_hex", None) or EYE_IRIS), parent,
           W=at((px, -r * depth * 0.86, pz)), seg=28, rings=14)
    c.ball(name + "_pupil", (pr, r * 0.2, pr), None, M_PUPIL(), parent, W=at((px, -r * depth * 0.93, pz)), seg=24, rings=12)
    cy = r * depth * 0.93 + r * 0.24
    co = c.ball(name + "_cornea", (r * 1.03, cy, r * 1.03), None, _cornea_mat(), parent, W=at((0, 0, 0)), seg=32, rings=18)
    co.visible_shadow = False
    if shine:
        c.ball(name + "_shine1", r * 0.17, None, M_SHINE(), parent, W=at((px - r * 0.26, -cy * 0.96, pz + r * 0.26)), seg=12, rings=8)
        c.ball(name + "_shine2", r * 0.08, None, M_SHINE(), parent, W=at((px + r * 0.24, -cy * 0.96, pz - r * 0.22)), seg=10, rings=6)
    if lid > 0:   # a lid that hugs the eye (a cap of a slightly bigger eyeball, cut at the lid line, a thin shell),
        # so it never pokes out of the head above the eye the way the old lid ball did on a round head
        edge = (1.0 - 2.0 * lid) * r
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=18, radius=1.0)
        for v in bm.verts:
            v.co = Vector((v.co.x * r * 1.07, v.co.y * cy * 1.07, v.co.z * r * 1.07))
        nrm = Matrix.Rotation(lid_tilt * D2R, 3, "Y") @ Vector((0.0, 0.0, 1.0))
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=nrm * edge, plane_no=nrm,
                               clear_inner=True)
        ob = c._mesh(name + "_lid", bm, lid_mat or _sclera_mat())
        md = ob.modifiers.new("Solidify", "SOLIDIFY")
        md.thickness = r * 0.07
        md.offset = 1.0
        c._place(ob, at((0, 0, 0)), parent)
    if lash:
        for k in (-1, 0, 1):
            c.box(name + "_lash%d" % (k + 1), (r * 0.09, r * 0.09, r * 0.42), None, mat(lash, rough=0.4), parent,
                  W=at((k * r * 0.45 + r * 0.1, -r * 0.2, r * 1.05), (0, k * 25 + 10, 0)), bevel=r * 0.04, segs=2)


# ---- materials

_BEAUTY_SKIP = ("eye_white", "pupil", "shine", "chalk_dust")


def beautify_materials(height=8.0):
    """Soft colour variation, painted volume (darker low, lighter high up to `height`), a fine surface bump, sheen fuzz
    and a little subsurface on every matte material of the scene. Glows, glass, see-through, metal and eye materials are
    left as they are. Returns how many changed."""
    n = 0
    for m in list(bpy.data.materials):
        if (not m.node_tree) or m.get("beauty_done") or m.name in _BEAUTY_SKIP or m.name.startswith("aura_"):
            continue
        nodes, links = m.node_tree.nodes, m.node_tree.links
        b = next((nd for nd in nodes if nd.type == "BSDF_PRINCIPLED"), None)
        if b is None or any(nd.type == "EMISSION" for nd in nodes):
            continue
        es = b.inputs["Emission Strength"]
        if es.is_linked or es.default_value > 0.01:
            continue
        if b.inputs["Alpha"].is_linked or b.inputs["Alpha"].default_value < 0.999:
            continue
        if b.inputs["Transmission Weight"].default_value > 0.01 or b.inputs["Metallic"].default_value >= 0.5:
            continue
        rough = b.inputs["Roughness"].default_value
        coat = b.inputs["Coat Weight"].default_value
        soft = rough >= 0.35 and coat < 0.5
        tc = nodes.new("ShaderNodeTexCoord")
        # 1) soft colour variation, a cool shade in the dips (paint, not plastic)
        nz = nodes.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = 3.2
        nz.inputs["Detail"].default_value = 3.0
        links.new(tc.outputs["Object"], nz.inputs["Vector"])
        mr = nodes.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = 0.35
        mr.inputs["From Max"].default_value = 0.68
        mr.inputs["To Min"].default_value = 0.0
        mr.inputs["To Max"].default_value = 0.28
        links.new(nz.outputs["Fac"], mr.inputs["Value"])
        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        links.new(mr.outputs["Result"], _sock(mix, "Factor", "VALUE"))
        bc = b.inputs["Base Color"]
        if bc.is_linked:
            links.new(bc.links[0].from_socket, _sock(mix, "A", "RGBA"))
        else:
            _sock(mix, "A", "RGBA").default_value = tuple(bc.default_value)
        _sock(mix, "B", "RGBA").default_value = (0.8, 0.77, 0.86, 1.0)
        # 1b) painted volume: a touch darker near the floor, a touch lighter up top (world height, so every part of
        # a creature shares one soft top light, the way a hand-painted figure is shaded)
        geo = nodes.new("ShaderNodeNewGeometry")
        sz = nodes.new("ShaderNodeSeparateXYZ")
        links.new(geo.outputs["Position"], sz.inputs[0])
        gr = nodes.new("ShaderNodeMapRange")
        gr.inputs["From Min"].default_value = 0.0
        gr.inputs["From Max"].default_value = max(1.0, height)
        gr.inputs["To Min"].default_value = 0.8
        gr.inputs["To Max"].default_value = 1.05
        links.new(sz.outputs["Z"], gr.inputs["Value"])
        vol = nodes.new("ShaderNodeMix")
        vol.data_type = "RGBA"
        vol.blend_type = "MULTIPLY"
        _sock(vol, "Factor", "VALUE").default_value = 1.0
        links.new(_sock(mix, "Result", "RGBA", out=True), _sock(vol, "A", "RGBA"))
        links.new(gr.outputs["Result"], _sock(vol, "B", "RGBA"))
        links.new(_sock(vol, "Result", "RGBA", out=True), bc)
        # 2) a fine bump (felt, fur, skin) unless the material already shapes its own normals
        if not b.inputs["Normal"].is_linked:
            nb = nodes.new("ShaderNodeTexNoise")
            nb.inputs["Scale"].default_value = 45.0
            nb.inputs["Detail"].default_value = 2.0
            links.new(tc.outputs["Object"], nb.inputs["Vector"])
            bp = nodes.new("ShaderNodeBump")
            bp.inputs["Strength"].default_value = 0.06 if soft else 0.025
            bp.inputs["Distance"].default_value = 0.01
            links.new(nb.outputs["Fac"], bp.inputs["Height"])
            links.new(bp.outputs["Normal"], b.inputs["Normal"])
        # 3) matte: a velvet sheen at the silhouette and a touch of subsurface, so it reads soft and alive
        if soft:
            b.inputs["Sheen Weight"].default_value = max(b.inputs["Sheen Weight"].default_value, 0.35)
            b.inputs["Sheen Roughness"].default_value = 0.35
            b.inputs["Subsurface Weight"].default_value = max(b.inputs["Subsurface Weight"].default_value, 0.12)
            b.inputs["Subsurface Radius"].default_value = (1.0, 0.5, 0.3)
            b.inputs["Subsurface Scale"].default_value = m.get("sss_scale", 0.06)   # painted markings ask for less blur
            try:
                b.subsurface_method = "BURLEY"
            except Exception:
                pass
        m["beauty_done"] = True
        n += 1
    return n


def feather_mat(name, stops, axis=(0.0, 0.0, 0.4), offset=0.5, rough=0.62, sheen=0.55, sss=0.15, **_unused):
    """Soft plumage: a gradient (as ramp_mat GRADIENT) with a velvet sheen and a little subsurface; beautify_materials()
    adds the colour variation and the fine bump. (A Voronoi feather pattern was tried first: it read as cracked
    eggshell, so feathers are real shapes instead, with quill_pts().)"""
    m = _cached(name)
    if m:
        return m
    m = ramp_mat(name, stops, axis=axis, mode="GRADIENT", offset=offset, rough=rough, sheen=sheen)
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Subsurface Weight"].default_value = sss
    b.inputs["Subsurface Radius"].default_value = (1.0, 0.6, 0.4)
    b.inputs["Subsurface Scale"].default_value = 0.06
    try:
        b.subsurface_method = "BURLEY"
    except Exception:
        pass
    return m


def gen_ramp_mat(name, stops, axis=0, rough=0.5, sheen=0.4, coat=0.0):
    """A gradient along one axis of the object's own box (Generated coordinates, 0 to 1), so black-tipped feathers
    of any length share one material."""
    m = _cached(name)
    if m:
        return m
    m = mat(stops[0][1], rough=rough, sheen=sheen, coat=coat, name=name)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    tc = nodes.new("ShaderNodeTexCoord")
    sp = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Generated"], sp.inputs[0])
    rp = nodes.new("ShaderNodeValToRGB")
    cr = rp.color_ramp
    cr.elements[0].position = stops[0][0]
    cr.elements[0].color = hexcol(stops[0][1])
    cr.elements[1].position = stops[-1][0]
    cr.elements[1].color = hexcol(stops[-1][1])
    for pos, hx in stops[1:-1]:
        el = cr.elements.new(pos)
        el.color = hexcol(hx)
    links.new(sp.outputs[axis], rp.inputs["Fac"])
    links.new(rp.outputs["Color"], nodes.get("Principled BSDF").inputs["Base Color"])
    return m


# ---- aura

def _glow_mat(name, hx, strength, stops, kind="radial", alpha_max=1.0):
    """Light that fades to clear. kind "radial": by distance from the object's origin in its XY plane (1 = the edge of
    a unit disc); "pillar": up a unit tube (object Z 0 to 1), brighter at its silhouette."""
    m = _cached(name)
    if m:
        return m
    m, nodes, links, out = _bare_mat(name)
    em = nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = hexcol(hx)
    em.inputs["Strength"].default_value = strength
    tr = nodes.new("ShaderNodeBsdfTransparent")
    mx = nodes.new("ShaderNodeMixShader")
    tc = nodes.new("ShaderNodeTexCoord")
    rp = nodes.new("ShaderNodeValToRGB")
    cr = rp.color_ramp
    cr.elements[0].position = stops[0][0]
    cr.elements[0].color = (stops[0][1],) * 3 + (1.0,)
    cr.elements[1].position = stops[-1][0]
    cr.elements[1].color = (stops[-1][1],) * 3 + (1.0,)
    for pos, a in stops[1:-1]:
        el = cr.elements.new(pos)
        el.color = (a, a, a, 1.0)
    if kind == "radial":
        vm = nodes.new("ShaderNodeVectorMath")
        vm.operation = "MULTIPLY"
        vm.inputs[1].default_value = (1.0, 1.0, 0.0)
        links.new(tc.outputs["Object"], vm.inputs[0])
        ln = nodes.new("ShaderNodeVectorMath")
        ln.operation = "LENGTH"
        links.new(vm.outputs["Vector"], ln.inputs[0])
        links.new(ln.outputs["Value"], rp.inputs["Fac"])
        fac = rp.outputs["Color"]
    elif kind == "beam":   # a light shaft on a quad (object x -1..1 across, z 0..1 up): bright core, soft sides
        sp = nodes.new("ShaderNodeSeparateXYZ")
        links.new(tc.outputs["Object"], sp.inputs[0])
        links.new(sp.outputs["Z"], rp.inputs["Fac"])
        ab = nodes.new("ShaderNodeMath")
        ab.operation = "ABSOLUTE"
        links.new(sp.outputs["X"], ab.inputs[0])
        rx = nodes.new("ShaderNodeValToRGB")
        rx.color_ramp.elements[0].position = 0.0
        rx.color_ramp.elements[0].color = (1.0, 1.0, 1.0, 1.0)
        rx.color_ramp.elements[1].position = 1.0
        rx.color_ramp.elements[1].color = (0.0, 0.0, 0.0, 1.0)
        el = rx.color_ramp.elements.new(0.4)
        el.color = (0.45, 0.45, 0.45, 1.0)
        links.new(ab.outputs[0], rx.inputs["Fac"])
        mul = nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        links.new(rp.outputs["Color"], mul.inputs[0])
        links.new(rx.outputs["Color"], mul.inputs[1])
        fac = mul.outputs[0]
    else:
        sp = nodes.new("ShaderNodeSeparateXYZ")
        links.new(tc.outputs["Object"], sp.inputs[0])
        links.new(sp.outputs["Z"], rp.inputs["Fac"])
        lw = nodes.new("ShaderNodeLayerWeight")
        lw.inputs["Blend"].default_value = 0.3
        rim = nodes.new("ShaderNodeMath")
        rim.operation = "MULTIPLY_ADD"
        rim.inputs[1].default_value = 0.85
        rim.inputs[2].default_value = 0.15
        links.new(lw.outputs["Facing"], rim.inputs[0])
        mul = nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        links.new(rp.outputs["Color"], mul.inputs[0])
        links.new(rim.outputs[0], mul.inputs[1])
        fac = mul.outputs[0]
    if alpha_max < 1.0:
        am = nodes.new("ShaderNodeMath")
        am.operation = "MULTIPLY"
        am.inputs[1].default_value = alpha_max
        links.new(fac, am.inputs[0])
        fac = am.outputs[0]
    links.new(fac, mx.inputs[0])
    links.new(tr.outputs[0], mx.inputs[1])
    links.new(em.outputs[0], mx.inputs[2])
    links.new(mx.outputs[0], out.inputs["Surface"])
    m.diffuse_color = hexcol(hx, 0.3)
    m["beauty_done"] = True
    _MATS[name] = m
    return m


def _glow_disc(c, name, material, W, seg=72):
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, cap_tris=False, segments=seg, radius=1.0)
    ob = c._mesh(name, bm, material, smooth=False)
    c._place(ob, W, "root")
    ob.visible_shadow = False
    return ob


def _glow_tube(c, name, material, W, seg=64):
    bm = bmesh.new()
    bot = [bm.verts.new((math.cos(2 * math.pi * i / seg), math.sin(2 * math.pi * i / seg), 0.0)) for i in range(seg)]
    top = [bm.verts.new((v.co.x, v.co.y, 1.0)) for v in bot]
    for i in range(seg):
        j = (i + 1) % seg
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    ob = c._mesh(name, bm, material, smooth=True)
    c._place(ob, W, "root")
    ob.visible_shadow = False
    return ob


def _glow_quad(c, name, material, W):
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in ((-1.0, 0.0, 0.0), (1.0, 0.0, 0.0), (1.0, 0.0, 1.0), (-1.0, 0.0, 1.0))]
    bm.faces.new(vs)
    ob = c._mesh(name, bm, material, smooth=False)
    c._place(ob, W, "root")
    ob.visible_shadow = False
    return ob


def _foot_box(c, z_cut):
    """(x0, x1, y0, y1) of every mesh that reaches below z_cut (legs, feet, the bottom of the body), from world bounds,
    so a long beak, a tail or a prop held high does not pull the floor ring off the feet."""
    xs, ys = [], []
    for ob in c.objs:
        if ob.type != "MESH" or ob.name.split("_", 1)[-1].startswith("aura_"):
            continue
        pts = [ob.matrix_world @ Vector(q) for q in ob.bound_box]
        if min(p.z for p in pts) < z_cut:
            xs += [p.x for p in pts]
            ys += [p.y for p in pts]
    if not xs:
        return None
    return min(xs), max(xs), min(ys), max(ys)


def add_aura(c, rarity, cam, lo, hi, seed=11):
    """The rarity aura round a card's creature, built only from pieces Roblox can show: a soft floor ring and pool
    (a SurfaceGui glow on a flat part), 4-point stars and motes (ParticleEmitters, LightEmission 1), a soft halo
    behind an Epic (a BillboardGui glow image) and, for the Legendary, D-047's sky-blue light shaft drawn behind it
    (in the game a see-through Neon pillar; on a still card a pillar in front of the creature only fogs it).
    Call it after the camera is framed. Returns how many pieces it added."""
    a = AURA.get(rarity)
    if a is None:
        return 0
    col, spark, n_star, n_mote, ring_k, halo_k, pillar = a
    bpy.context.view_layer.update()
    rng = random.Random(seed)
    camd = Vector(cam).normalized()
    Rs, Us = screen_axes(cam)
    z0 = max(0.0, lo.z)
    H = max(1.0, hi.z - z0)
    mid = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, z0 + H * 0.5))
    box = [Vector((x, y, z)) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (z0, hi.z)]
    half_w = max(abs((p - mid).dot(Rs)) for p in box)
    half_h = max(abs((p - mid).dot(Us)) for p in box)
    fb = _foot_box(c, z0 + H * 0.25) or (lo.x, hi.x, lo.y, hi.y)
    cx, cy = (fb[0] + fb[1]) / 2, (fb[2] + fb[3]) / 2
    hips = getattr(c, "piv", {}).get("hips")
    if hips is not None:   # centre the ring under the body, not under a long prop lying on the floor (a red carpet)
        cx, cy = hips.matrix_world.translation.x, hips.matrix_world.translation.y
    Rr = min(max(max(fb[1] - fb[0], fb[3] - fb[2]) * 0.5 * 1.35, H * 0.28), H * 0.42)   # floor ring radius
    n0 = len(c.objs)
    ring = _glow_mat("aura_ring", col, ring_k, [(0.0, 0.0), (0.55, 0.0), (0.76, 0.9), (0.86, 0.45), (1.0, 0.0)])
    _glow_disc(c, "aura_ring", ring, Matrix.Translation((cx, cy, 0.015)) @ Matrix.Diagonal((Rr, Rr, 1.0, 1.0)))
    pool = _glow_mat("aura_pool", col, ring_k * 0.28, [(0.0, 0.42), (0.6, 0.18), (1.0, 0.0)])
    _glow_disc(c, "aura_pool", pool, Matrix.Translation((cx, cy, 0.01)) @ Matrix.Diagonal((Rr * 0.85, Rr * 0.85, 1.0, 1.0)))
    camh = Vector((camd.x, camd.y, 0.0))
    camh = camh.normalized() if camh.length > 1e-3 else Vector((0.0, -1.0, 0.0))
    if halo_k > 0 and not pillar:
        hc = mid - camd * (Rr + 1.2)
        halo = _glow_mat("aura_halo", col, 2.0, [(0.0, halo_k), (0.45, halo_k * 0.55), (1.0, 0.0)])
        hob = _glow_disc(c, "aura_halo", halo, Matrix.Translation(hc) @ facing(camd) @
                         Matrix.Diagonal((half_h * 1.25, half_h * 1.25, 1.0, 1.0)))
        hob.visible_diffuse = False
    if pillar:   # D-047's light shaft, standing behind the creature so it frames it without fogging it
        X = Vector((Rs.x, Rs.y, 0.0)).normalized()
        Y = -camh
        Z = X.cross(Y)
        base = Vector((cx, cy, 0.0)) - camh * (Rr + 0.6)
        bm_ = _glow_mat("aura_beam", col, 2.2, [(0.0, 0.85), (0.12, 0.6), (0.55, 0.18), (1.0, 0.0)], kind="beam",
                        alpha_max=0.55)
        bob = _glow_quad(c, "aura_beam", bm_, Matrix.Translation(base) @ Matrix((X, Y, Z)).transposed().to_4x4() @
                         Matrix.Diagonal((max(Rr * 1.05, half_w * 0.6), 1.0, H * 1.5, 1.0)))
        bob.visible_diffuse = False
    R = Rr
    stars = [mat(hx, rough=0.4, emit=7.0, name="aura_star%d" % i) for i, hx in enumerate(spark)]
    for i in range(n_star):
        ang = rng.uniform(0, 2 * math.pi)
        p = mid + Rs * (half_w * rng.uniform(0.9, 1.12) * math.cos(ang)) + Us * (half_h * rng.uniform(0.85, 1.05) * math.sin(ang)) \
            - camd * rng.uniform(0.2, 0.8)
        if p.z < 0.3:
            p.z = 0.3 + rng.uniform(0.0, 0.5)
        s = rng.uniform(0.12, 0.26) * (1.6 if i % 4 == 0 else 1.0)
        star4(c, "aura_s%d" % i, None, s, stars[i % len(stars)], "root",
              W=Matrix.Translation(p) @ facing_front(camd) @ Matrix.Rotation(rng.uniform(-0.35, 0.35), 4, "Y"))
    if pillar:   # D-047: stars rising from the ring round its feet
        for i in range(5):
            ang = rng.uniform(0, 2 * math.pi)
            p = Vector((cx + R * 1.12 * math.cos(ang), cy + R * 1.12 * math.sin(ang), rng.uniform(0.35, H * 0.35)))
            star4(c, "aura_r%d" % i, None, rng.uniform(0.12, 0.2), stars[i % len(stars)], "root",
                  W=Matrix.Translation(p) @ facing_front(camd))
    mote = mat(spark[0], rough=0.4, emit=5.0, name="aura_mote")
    for i in range(n_mote):
        ang = rng.uniform(0, 2 * math.pi)
        p = mid + Rs * (half_w * rng.uniform(0.75, 1.1) * math.cos(ang)) + Us * (half_h * rng.uniform(0.6, 1.02) * math.sin(ang)) \
            - camd * rng.uniform(0.0, 1.0)
        if p.z < 0.2:
            p.z = 0.2 + rng.uniform(0.0, 0.3)
        c.ball("aura_m%d" % i, rng.uniform(0.03, 0.06), tuple(p), mote, "root", seg=8, rings=6)
    for ob in c.objs[n0:]:
        try:
            ob.visible_shadow = False
        except Exception:
            pass
    return len(c.objs) - n0


# ---- Ciak Ciak Pellicano, rebuilt

# ---- Pellicano eye options (2026-12-25). Andres likes the beauty-pass Pellicano "but the eyes not so much" and does not
# know what he would change, so the same card is rendered with five eye looks and nothing else changed (job key
# "pell_eyes"): amber (the D-077 card), bright, button, stars, cool. The game model v02 gets the same five
# (lowpoly_pellicano_eyes.py). Same eye spots and gaze in every option; only eyes, lids and brows differ.
PELL_EYES = "amber"
PELL_EYE_STYLES = ("amber", "bright", "button", "stars", "cool")


def _surface_y(rx, ry, rz, x, z):
    """The front (-Y) surface of an ellipsoid with radii rx, ry, rz, at (x, z)."""
    return -ry * math.sqrt(max(0.0, 1.0 - (x / rx) ** 2 - (z / rz) ** 2))


def _poly_radius(pts2d, th):
    """Distance from the origin to a star-shaped closed outline (x, z) along the direction th (radians)."""
    dx, dz = math.cos(th), math.sin(th)
    best = None
    m = len(pts2d)
    for i in range(m):
        ax, az = pts2d[i]
        bx, bz = pts2d[(i + 1) % m]
        ex, ez = bx - ax, bz - az
        den = dx * ez - dz * ex
        if abs(den) < 1e-12:
            continue
        t = (ax * ez - az * ex) / den
        u = (ax * dz - az * dx) / den
        if t > 0 and -1e-6 <= u <= 1 + 1e-6:
            best = t if best is None else min(best, t)
    return best or 0.0


def _eye_decal(c, name, F, r, depth, pts2d, material, parent="head", dx=0.0, dz=0.0, off=(0.03, 0.02), nang=80, nring=5):
    """A flat outline (a star pupil) laid ON the front of a sclera ellipsoid (r, r * depth, r) in the eye frame F,
    following its curve: a polar grid, front layer off[0] * r out of the surface, back layer off[1] * r inside."""
    ry = r * depth
    bm = bmesh.new()

    def V(x, z, o):
        X, Z = x + dx, z + dz
        return bm.verts.new((X, _surface_y(r, ry, r, X, Z) + o, Z))
    layers = []
    for o in (-off[0] * r, off[1] * r):
        ctr = V(0.0, 0.0, o)
        rings = []
        for kf in range(1, nring + 1):
            f = kf / float(nring)
            ring = []
            for ka in range(nang):
                th = 2 * math.pi * ka / nang
                R = _poly_radius(pts2d, th) * f
                ring.append(V(R * math.cos(th), R * math.sin(th), o))
            rings.append(ring)
        layers.append((ctr, rings))
    for ctr, rings in layers:
        for ka in range(nang):
            kb = (ka + 1) % nang
            bm.faces.new((ctr, rings[0][ka], rings[0][kb]))
            for kr in range(nring - 1):
                bm.faces.new((rings[kr][ka], rings[kr + 1][ka], rings[kr + 1][kb], rings[kr][kb]))
    fo, bo = layers[0][1][-1], layers[1][1][-1]
    for ka in range(nang):
        kb = (ka + 1) % nang
        bm.faces.new((fo[ka], fo[kb], bo[kb], bo[ka]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = c._mesh(name, bm, material, smooth=False)
    return c._place(ob, F, parent)


def _eye_dome(c, name, F, r, depth, parent="head"):
    """eye_b's wet see-through cornea over a sclera of this size; returns its front depth."""
    cy = r * depth * 0.93 + r * 0.24
    co = c.ball(name + "_cornea", (r * 1.03, cy, r * 1.03), None, _cornea_mat(), parent, W=F, seg=32, rings=18)
    co.visible_shadow = False
    return cy


def _eye_lid(c, name, F, r, cy, lid, lid_tilt, lid_mat, parent="head", thick=0.07):
    """eye_b's lid on its own: a cap of a slightly bigger eyeball cut at the lid line, as a thin shell."""
    edge = (1.0 - 2.0 * lid) * r
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=18, radius=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * r * 1.07, v.co.y * cy * 1.07, v.co.z * r * 1.07))
    nrm = Matrix.Rotation(lid_tilt * D2R, 3, "Y") @ Vector((0.0, 0.0, 1.0))
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=nrm * edge, plane_no=nrm,
                           clear_inner=True)
    ob = c._mesh(name + "_lid", bm, lid_mat)
    md = ob.modifiers.new("Solidify", "SOLIDIFY")
    md.thickness = r * thick
    md.offset = 1.0
    return c._place(ob, F, parent)


def _eye_iris(c, name, F, r, look, iris_hex, pupil=0.64, pupil_k=0.78, shine=(0.17, 0.08), lid=0.0, lid_mat=None,
              lid_tilt=0.0, lid_thick=0.07, depth=0.55, parent="head"):
    """eye_b with its pupil size and catchlights open to tuning."""
    def at(loc):
        return F @ c.M(loc)
    c.ball(name + "_white", (r, r * depth, r), None, _sclera_mat(), parent, W=F, seg=32, rings=18)
    px, pz = look[0] * r * 0.35, look[1] * r * 0.35
    ir, pr = r * pupil * 1.35, r * pupil * pupil_k
    c.ball(name + "_iris", (ir, r * 0.2, ir), None, _iris_mat(iris_hex), parent, W=at((px, -r * depth * 0.86, pz)),
           seg=28, rings=14)
    c.ball(name + "_pupil", (pr, r * 0.2, pr), None, M_PUPIL(), parent, W=at((px, -r * depth * 0.93, pz)), seg=24, rings=12)
    cy = _eye_dome(c, name, F, r, depth, parent)
    if shine:
        c.ball(name + "_shine1", r * shine[0], None, M_SHINE(), parent, W=at((px - r * 0.27, -cy * 0.96, pz + r * 0.27)),
               seg=14, rings=8)
        c.ball(name + "_shine2", r * shine[1], None, M_SHINE(), parent, W=at((px + r * 0.25, -cy * 0.96, pz - r * 0.23)),
               seg=10, rings=6)
    if lid > 0:
        _eye_lid(c, name, F, r, cy, lid, lid_tilt, lid_mat or _sclera_mat(), parent, thick=lid_thick)


def _brow3(c, name, F, ER, s, xs, zs, ys, radius, material, radii=(1.25, 1.0, 0.6), parent="head"):
    """A brow tube through three points of the eye frame F: inner, middle, outer (x in eye radii, mirrored by side s)."""
    c.tube(name, [tuple(F @ Vector((s * x * ER, y * ER, z * ER))) for x, y, z in zip(xs, ys, zs)], radius, material,
           parent, radii=list(radii))


def pell_eyes_b(c, HC, HR, hero, SKIN, BLACK, WHITE, style="amber"):
    if style not in PELL_EYE_STYLES:
        raise ValueError("pell_eyes must be one of %s, not %r" % (PELL_EYE_STYLES, style))
    LASH = mat("#2B2430", rough=0.45, coat=0.2, name="pell_lash")
    BUTTON = mat("#15111C", rough=0.1, coat=1.0, name="pell_button_eye")
    BUTTON["beauty_done"] = True   # glossy black: no felt bump or colour noise
    STAR = mat("#FFD43A", rough=0.25, emit=2.4, emit_hex="#FFC21A", coat=0.5, name="pell_star_eye")
    STAR_RIM = mat("#C2560E", rough=0.35, coat=0.5, name="pell_star_rim")
    STAR_RIM["beauty_done"] = True
    SPARK = mat("#FFF6D8", rough=0.3, emit=3.0, emit_hex="#FFE9A8", name="pell_spark")
    COOL_LID = feather_mat("pell_cool_lid", [(0.0, "#BFC8DB"), (1.0, "#E3E7F0")], axis=(0.0, 0.0, 0.5), offset=0.5, scale=7.0)
    for s, n in ((1, "L"), (-1, "R")):
        d = Vector((0.45 * s, -0.72, 0.72)).normalized()
        ep, en = on_ellipsoid(HC, HR, d)
        yaw = math.degrees(math.atan2(en.x, -en.y)) + 8
        pitch = -math.degrees(math.asin(max(-1.0, min(1.0, en.z)))) + 14
        look = (0.55 if s == 1 else 1.0, -0.45 if hero else -0.35)
        if style == "amber":   # A, the D-077 card: bare orange skin, amber irises, heavy lids slanting down to the middle
            ER = 0.43
            c.ball("patch" + n, (0.62, 0.6, 0.16), None, SKIN, "head", W=Matrix.Translation(ep - en * 0.07) @ facing(en),
                   seg=28, rings=12)
            ec = ep - en * 0.1
            c.eye("eye" + n, tuple(ec), ER, "head", yaw=yaw, pitch=pitch, look=look,
                  lid=0.18 if hero else 0.3, lid_mat=SKIN, lid_tilt=(-6 if hero else -13) * s)
            F = c.M(tuple(ec), (pitch, 0, yaw))
            bz = (1.0, 1.2, 1.28) if hero else (0.9, 1.14, 1.34)   # inner, middle, outer height in eye radii
            _brow3(c, "brow" + n, F, ER, s, (-0.86, 0.0, 0.95), bz, (-0.12, -0.24, -0.06), 0.1, BLACK)
        elif style == "bright":   # B: big friendly cartoon eyes, a warm brown iris, big catchlights, a thin dark lash
            # line on top and soft brows arched up; no orange patch
            ER = 0.48
            ec = ep - en * 0.13
            F = c.M(tuple(ec), (pitch, 0, yaw))
            _eye_iris(c, "eye" + n, F, ER, look, "#7A4A28", pupil=0.62, pupil_k=0.76, shine=(0.24, 0.11),
                      lid=0.09, lid_mat=LASH, lid_tilt=5 * s, lid_thick=0.1)
            _brow3(c, "brow" + n, F, ER, s, (-0.8, 0.0, 0.85), (1.0, 1.17, 1.06), (-0.16, -0.3, -0.1), 0.07, LASH,
                   radii=(0.9, 1.15, 0.75))
        elif style == "button":   # C: glossy black plush-toy button eyes (tall ovals), two catchlights, small soft brows
            ER = 0.42
            ec = ep - en * 0.05
            F = c.M(tuple(ec), (pitch, 0, yaw))
            bx, by, bz = 0.82 * ER, 0.5 * ER, 1.05 * ER
            c.ball("eye" + n + "_button", (bx, by, bz), None, BUTTON, "head", W=F, seg=36, rings=20)
            for k, (x, z, rr) in enumerate(((-0.3, 0.42, 0.21), (0.27, -0.32, 0.09))):
                xx, zz = x * ER, z * ER
                yy = _surface_y(bx, by, bz, xx, zz)
                nrm = Vector((xx / bx ** 2, yy / by ** 2, zz / bz ** 2)).normalized()
                c.ball("eye%s_shine%d" % (n, k + 1), (rr * ER, rr * ER * 0.3, rr * ER), None, M_SHINE(), "head",
                       W=F @ Matrix.Translation(Vector((xx, yy, zz)) + nrm * rr * ER * 0.08) @ facing_front(nrm), seg=16, rings=8)
            _brow3(c, "brow" + n, F, ER, s, (-0.72, 0.0, 0.8), (1.1, 1.22, 1.24), (-0.12, -0.2, -0.08), 0.08, BLACK,
                   radii=(1.1, 1.0, 0.7))
        elif style == "stars":   # D: starstruck: big white eyes with glowing gold star pupils, a catchlight, a little
            # sparkle at each outer corner, brows raised high
            ER = 0.47
            ec = ep - en * 0.12
            F = c.M(tuple(ec), (pitch, 0, yaw))
            c.ball("eye" + n + "_white", (ER, ER * 0.55, ER), None, _sclera_mat(), "head", W=F, seg=32, rings=18)
            px, pz = look[0] * ER * 0.3, look[1] * ER * 0.3
            _eye_decal(c, "eye" + n + "_starrim", F, ER, 0.55, star_pts(ER * 0.7, ER * 0.33), STAR_RIM, dx=px, dz=pz,
                       off=(0.012, 0.03))
            _eye_decal(c, "eye" + n + "_star", F, ER, 0.55, star_pts(ER * 0.6, ER * 0.27), STAR, dx=px, dz=pz,
                       off=(0.03, 0.0))
            cy = _eye_dome(c, "eye" + n, F, ER, 0.55)
            c.ball("eye" + n + "_shine1", ER * 0.14, None, M_SHINE(), "head",
                   W=F @ c.M((px - ER * 0.32, -cy * 0.96, pz + ER * 0.34)), seg=14, rings=8)
            star4(c, "eye" + n + "_spark", None, ER * 0.34, SPARK, "head", W=F @ c.M((s * ER * 1.3, -ER * 0.3, ER * 1.0)))
            _brow3(c, "brow" + n, F, ER, s, (-0.8, 0.0, 0.88), (1.06, 1.24, 1.12), (-0.14, -0.26, -0.08), 0.085, BLACK,
                   radii=(1.0, 1.15, 0.7))
        else:   # "cool", E: a cool, unimpressed director: half-closed grey-blue lids over small teal irises, the near
            # eye's brow cocked up, the far one low and flat
            ER = 0.43
            ec = ep - en * 0.1
            F = c.M(tuple(ec), (pitch, 0, yaw))
            _eye_iris(c, "eye" + n, F, ER, look, "#2F9C8A", pupil=0.5, pupil_k=0.62, shine=(0.15, 0.07),
                      lid=0.36, lid_mat=COOL_LID, lid_tilt=2 * s, lid_thick=0.1)
            bz = (0.98, 1.3, 1.3) if s == 1 else (0.92, 0.98, 0.96)
            _brow3(c, "brow" + n, F, ER, s, (-0.86, 0.0, 0.95), bz, (-0.12, -0.24, -0.06), 0.1, BLACK)


def build_pellicano_b(c, hero=False):
    """Ciak Ciak Pellicano, beauty pass (D-077): the same grumpy director pelican (clapperboard beak that snaps
    "CIAK!", red beret, gold film-reel medal, black-tipped wings, orange webbed feet) rebuilt from smooth feathered
    shapes instead of bevelled boxes. Same pivots and proportions as build_pellicano, which the game model follows."""
    CAM = (0.95, -0.78, 0.36)
    skeleton(c, hips=(0, 0, 3.0), spine=(0, 0, 3.7), neck=(0, -0.55, 4.9), head=(0, -0.7, 5.6),
             mouth=(0, -1.55, 6.33), arm=(1.55, 0.05, 4.75), leg=(0.78, 0.15, 2.3), tail=(0, 1.5, 3.3))
    c.iris_hex = "#C08A2E"   # a warm amber iris
    BODY = feather_mat("pellb_body", [(0.0, "#FFD8A0"), (0.38, "#FFEFD6"), (0.75, "#FCFAF5"), (1.0, "#FCFAF5")],
                       axis=(0.0, 0.0, 0.37), offset=0.5, scale=4.2)
    WHITE = feather_mat("pellb_white", [(0.0, "#F2EFE8"), (1.0, "#FFFFFF")], axis=(0.0, 0.0, 0.5), offset=0.5, scale=5.0)
    HEAD = feather_mat("pellb_head", [(0.0, "#F4F1EB"), (1.0, "#FFFFFF")], axis=(0.0, 0.0, 0.45), offset=0.5, scale=7.0,
                       bump=0.18, edge=0.9)
    BIB = feather_mat("pellb_bib", [(0.0, "#FFCF92"), (1.0, "#FFE8C2")], axis=(0.0, 0.0, 0.45), offset=0.5, scale=8.0,
                      stretch=1.4, edge=0.9, bump=0.2)
    WINGM = feather_mat("pellb_wing", [(0.0, "#B4C0D6"), (0.55, "#E4E9F1"), (1.0, "#F8F7F3")], axis=(-0.25, 0.0, 0.5),
                        offset=0.6, scale=5.5, stretch=1.3)
    PRIM = gen_ramp_mat("pellb_prim", [(0.0, "#EEF1F6"), (0.45, "#CBD3E0"), (0.6, "#24242C"), (1.0, "#141418")], axis=0,
                        rough=0.5, sheen=0.4)
    COVERT = gen_ramp_mat("pellb_covert", [(0.0, "#F7F6F2"), (1.0, "#D6DCE8")], axis=0, rough=0.6, sheen=0.5)
    TAILF = gen_ramp_mat("pellb_tail", [(0.0, "#F7F6F2"), (0.5, "#DDE2EA"), (0.68, "#24242C"), (1.0, "#141418")], axis=0,
                         rough=0.5, sheen=0.4)
    BLACK = mat("#1A1A20", rough=0.45, coat=0.2)
    ORANGE = mat("#FF8A24", rough=0.42, coat=0.25)
    WEB = mat("#F0761C", rough=0.5)
    CLAW = mat("#3A2A22", rough=0.35, coat=0.4)
    SKIN = mat("#FFB347", rough=0.4, coat=0.2)
    BERET = mat("#C81E2D", rough=0.85, sheen=0.7)
    GOLD = mat("#FFC828", rough=0.25, metal=1.0)
    STEEL = mat("#B8BDC8", rough=0.3, metal=1.0)
    CHALK = mat("#F2F2F2", rough=0.9, emit=0.15)
    SLATE = mat("#26262E", rough=0.62)
    STRIPE = ramp_mat("pell_clapper", ["#1C1C21", "#F2F2F2"], axis=(0.0, 1.0, 1.0), freq=7.5, rough=0.45)

    # ---- legs: feathered thighs, tapered orange shins, webbed feet with three toes and dark claws
    for s, n in ((1, "L"), (-1, "R")):
        c.ball("thigh" + n, (0.46, 0.5, 0.42), (0.78 * s, 0.18, 2.3), BODY, "leg" + n, seg=24, rings=14)
        c.tube("leg" + n, [(0.79 * s, 0.15, 2.1), (0.8 * s, 0.06, 1.25), (0.8 * s, -0.02, 0.42)], 0.31, ORANGE, "leg" + n,
               radii=[1.0, 0.84, 0.76])
        c.ball("ankle" + n, 0.27, (0.8 * s, -0.03, 0.4), ORANGE, "leg" + n, seg=18, rings=10)
        root = Vector((0.8 * s, -0.2, 0.22))
        tips = []
        for k, dx in enumerate((-0.45, 0.0, 0.45)):
            tip = Vector((0.8 * s + dx, -1.12 + abs(dx) * 0.25, 0.11))
            tips.append(tip)
            st = root + Vector((dx * 0.25, 0, 0))
            c.tube("toe%s%d" % (n, k), [tuple(st), tuple((st + tip) / 2 + Vector((0, 0, 0.05))), tuple(tip)], 0.13, ORANGE,
                   "leg" + n, radii=[1.1, 0.9, 0.72])
            c.ball("claw%s%d" % (n, k), (0.07, 0.11, 0.06), tuple(tip + Vector((0, -0.1, -0.02))), CLAW, "leg" + n, seg=10, rings=6)
        web = [(0.8 * s - 0.15, -0.2, 0.16), tuple(tips[0] + Vector((0, 0.02, 0.02))),
               tuple((tips[0] + tips[1]) / 2 + Vector((0, 0.28, 0.03))), tuple(tips[1] + Vector((0, 0.02, 0.02))),
               tuple((tips[1] + tips[2]) / 2 + Vector((0, 0.28, 0.03))), tuple(tips[2] + Vector((0, 0.02, 0.02))),
               (0.8 * s + 0.15, -0.2, 0.16)]
        membrane(c, "web" + n, web, WEB, "leg" + n, thick=0.05)
    # ---- a smooth pear body (the old one was two bevelled boxes), a cream bib, a full chest
    prof = [(0.3, -1.4), (0.85, -1.34), (1.27, -1.1), (1.52, -0.66), (1.6, -0.15), (1.55, 0.3), (1.4, 0.75), (1.15, 1.15),
            (0.78, 1.45), (0.3, 1.6)]
    lathe(c, "belly", prof, BODY, "hips", W=Matrix.Translation((0, 0.12, 3.2)) @ Matrix.Diagonal((1.0, 0.92, 1.0, 1.0)),
          seg=40, cap_bottom=True, cap_top=True)
    c.ball("bib", (1.0, 0.32, 1.22), (0, -1.16, 3.15), BIB, "hips", seg=32, rings=18)
    c.ball("chest", (1.25, 1.12, 1.02), (0, -0.1, 4.35), WHITE, "spine", seg=36, rings=20)
    # ---- tail: five fanned, black-tipped feathers
    for k, a in enumerate((-30, -15, 0, 15, 30)):
        d = Vector((math.sin(a * D2R) * 0.55, 1.0, 0.42)).normalized()
        c.prism("tailf%d" % k, feather_pts(1.25 - 0.08 * abs(k - 2), 0.42), 0.05, None, TAILF, "tail",
                W=blade_W((0.12 * (k - 2), 1.45, 3.35 + 0.02 * abs(k - 2)), d, (0, -0.35, 1.0)), bevel=0.012)
    # ---- wings: a scalloped wing, a row of coverts like roof tiles, four fanned black-tipped primaries
    WING_O = scalloped_wing([(0.0, 0.5), (0.7, 0.72), (1.45, 0.62), (2.15, 0.3), (2.55, 0.02)],
                            [(2.55, 0.02), (2.15, -0.42), (1.5, -0.7), (0.75, -0.78), (0.0, -0.55)], bumps=7, bulge=0.7)
    for s, n in ((1, "L"), (-1, "R")):
        c.ball("shoulder" + n, (0.42, 0.62, 0.56), (1.38 * s, 0.02, 4.55), WHITE, "arm" + n, seg=24, rings=14)
        WW = blade_W((1.72 * s, -0.05, 4.98), (0.05 * s, 0.3, -1.0), (s, 0.0, 0.05))
        fz = 1 if s == 1 else -1
        c.prism("wing" + n, [(x, z * fz) for x, z in WING_O], 0.14, None, WINGM, "arm" + n, W=WW, bevel=0.04)
        # long primaries tucked UNDER the wing (local -Y faces the body), so only their black tips fan out past it
        for k, (x0, z0, L, a) in enumerate(((1.2, 0.2, 1.75, -5), (1.15, 0.02, 1.8, 0), (1.1, -0.16, 1.72, 5),
                                            (1.05, -0.34, 1.6, 10), (1.0, -0.5, 1.45, 15))):
            c.prism("prim%s%d" % (n, k), quill_pts(L, 0.4, asym=0.18 * fz), 0.045, None, PRIM, "arm" + n,
                    W=WW @ c.M((x0, -0.1 - 0.02 * k, z0 * fz), (0, a * fz, 0)), bevel=0.008)
        # soft coverts laid like roof tiles along the top of the wing
        for k in range(6):
            c.prism("cov%s%d" % (n, k), quill_pts(0.8, 0.36, asym=0.0), 0.04, None, COVERT, "arm" + n,
                    W=WW @ c.M((0.2 + 0.24 * k, 0.085 + 0.004 * k, (0.34 - 0.12 * k) * fz), (0, (-14 + 5 * k) * fz, 0)),
                    bevel=0.008)
        c.ball("hand" + n, 0.01, (1.8 * s, -0.6, 2.9), WHITE, "arm" + n)   # RightHand/LeftHand mount point
    # ---- neck and a round head
    c.tube("neck", [(0, -0.25, 4.7), (0, -0.5, 5.2), (0, -0.68, 5.75)], 0.62, WHITE, "neck", radii=[1.2, 1.0, 0.95])
    HC, HR = Vector((0, -0.72, 6.5)), (1.17, 1.1, 1.12)
    c.ball("head", HR, tuple(HC), HEAD, "head", seg=40, rings=24)
    # ---- eyes high on the head (clear of the clapper even when it snaps open), both looking at the camera. PELL_EYES
    # picks the look (2026-12-25 options); "amber" is the D-077 card: bare orange skin, amber irises, heavy lids slanting
    # down to the middle, thick black brows
    pell_eyes_b(c, HC, HR, hero, SKIN, BLACK, WHITE, PELL_EYES)
    # ---- the clapperboard beak: a chalkboard slate (lower, rigid on the head) and the striped clapper (upper, Mouth)
    c.box("slate", (1.55, 3.2, 1.2), (0, -3.25, 5.72), SLATE, "head", bevel=0.1)
    for s in (1, -1):
        rot = (90, 0, 90 * s)
        c.text("ciak%d" % (s + 1), "CIAK!", (0.79 * s, -3.35, 5.86), 0.62, CHALK, "head", rot=rot, extrude=0.01, font=FONT_CHALK)
        c.text("scena%d" % (s + 1), "SCENA 1 - CIAK 15", (0.79 * s, -3.35, 5.33), 0.17, CHALK, "head", rot=rot, extrude=0.005,
               font=FONT_CHALK)
        for k, z in enumerate((5.52, 6.22)):
            c.box("chalkline%d_%d" % (s + 1, k), (0.012, 2.95, 0.028), (0.777 * s, -3.25, z), CHALK, "head", bevel=0.0)
    c.cyl("hinge", 0.13, 1.68, (0, -1.72, 6.36), STEEL, "head", rot=(0, 90, 0), bevel=0.02)
    c.box("clapper", (1.6, 3.35, 0.42), (0, -3.25, 6.55), STRIPE, "mouth", bevel=0.08)
    c.tube("hook", [(0, -4.72, 6.66), (0, -5.0, 6.6), (0, -5.1, 6.34)], 0.2, ORANGE, "mouth", radii=[1.15, 0.95, 0.6])
    rng = random.Random(7)   # popcorn at the beak corners: it has been snacking
    c.popcorn("pcA", (0.82, -1.95, 5.92), 0.26, "head", rng)
    c.popcorn("pcB", (-0.86, -2.1, 5.75), 0.22, "head", rng)
    # ---- a soft felt beret, tilted, with its little stem
    BW = Matrix.Translation((0.16, -0.45, 7.56)) @ Euler((-12 * D2R, -12 * D2R, 0)).to_matrix().to_4x4()
    lathe(c, "beret", [(0.02, 0.44), (0.55, 0.43), (0.98, 0.38), (1.24, 0.27), (1.33, 0.14), (1.27, 0.03), (1.05, -0.03), (0.82, 0.0)],
          BERET, "head", W=BW, seg=44, cap_bottom=True, cap_top=True)
    c.tube("beretstem", [tuple(BW @ Vector((0, 0, 0.42))), tuple(BW @ Vector((0.02, 0, 0.6)))], 0.06, BERET, "head")
    # ---- gold film-reel medal on a chain
    MW = Matrix.Translation((0, -1.27, 4.42)) @ facing((0, -1, 0.22))
    holed_disc(c, "medal", 0.58, 0.14, [(0.3 * math.cos((90 + 72 * k) * D2R), 0.3 * math.sin((90 + 72 * k) * D2R), 0.11)
                                         for k in range(5)] + [(0.0, 0.0, 0.07)], GOLD, "spine", MW)
    c.torus("medalrim", 0.58, 0.045, None, GOLD, "spine", W=MW, seg=40, rseg=8)
    c.tube("chain", [(0.62, -0.6, 5.2), (0.45, -0.98, 5.08), (0.0, -1.3, 5.02), (-0.45, -0.98, 5.08), (-0.62, -0.6, 5.2)], 0.045,
           GOLD, "spine")
    # glow-up: a 14 % bigger head and beak on a shorter neck (chibi proportions, same 8.5-stud cap)
    c.scale_pivot("head", 1.14)
    c.move_pivot("head", dz=-0.28)
    if hero:   # "CIAK!": clapper open, head tossed back, wings flared, a puff of chalk dust, popcorn flying
        c.pose("mouth", rx=-26)
        c.pose("head", rx=-6)
        c.pose("armL", ry=-32)
        c.pose("armR", ry=28)
        c.pose("legL", rx=-10)
        c.pose("legR", rx=8)
        bpy.context.view_layer.update()
        dust = mat("#FFFFFF", rough=0.9, emit=0.3, name="chalk_dust")
        dust_puff(c, "dust0", (0.0, -5.2, 5.85), 0.5, dust, "head", seed=2)
        dust_puff(c, "dust1", (-0.15, -5.45, 6.3), 0.3, dust, "head", seed=5)
        dust_puff(c, "dust2", (0.2, -5.0, 5.42), 0.24, dust, "head", seed=9)
        Rs, Us = screen_axes(CAM)
        tip = posed(c, "mouth", (0, -4.4, 6.8))
        rng2 = random.Random(3)
        for i in range(10):   # a fountain of popcorn thrown up by the snap
            a = (25 + 130 * i / 9) * D2R
            rr = 0.95 + 0.3 * (i % 3)
            p = tip + Rs * (rr * math.cos(a)) + Us * (0.35 + rr * 0.7 * math.sin(a)) - Vector(CAM).normalized() * rng2.uniform(-0.3, 0.3)
            c.popcorn("fly%d" % i, tuple(p), rng2.uniform(0.24, 0.3), "root", rng2)
    return {"rarity": "LEGENDARY", "name": "Ciak Ciak Pellicano", "gag": "CIAK!", "cam": CAM}


BUILDERS = {
    "Avatar": build_avatar,
    "FiuFiuLontra": build_lontra,
    "TonfTonfScarabeo": build_scarabeo,
    "FiuFiuCanguro": build_canguro,
    "SquitSquitCriceto": build_criceto,
    "OpsOpsPipistrello": build_pipistrello,
    "GluGluTricheco": build_tricheco,
    "CiakCiakPellicano": build_pellicano,
    "OcchioOcchioTarsio": build_tarsio,
    "RonfRonfBradipo": build_bradipo,
    "ClicClicLucciola": build_lucciola,
    "BeBePecorcorn": build_pecorcorn,
    "TadaTadaFalena": build_falena,
    "HopHopScoiattolo": build_scoiattolo,
    "MuahMuahStellina": build_stellina,
    "PlinPlinCoccinella": build_coccinella,
    "BuBuOpossum": build_opossum,
    "MahMahVolpe": build_volpe,
    "SlurpSlurpFormichiere": build_formichiere,
    "SsstSsstLemure": build_lemure,
    "ZapZapMantide": build_mantide,
    "PufPufBinturong": build_binturong,
    "GrrGrrGeco": build_geco,
    "AhAhIena": build_iena,
    "CiompCiompFregata": build_fregata,
    "BleahBleahScinco": build_scinco,
    "BoingBoingAlpaca": build_alpaca,
}
ORDER = ["CiakCiakPellicano", "OcchioOcchioTarsio", "RonfRonfBradipo", "ClicClicLucciola", "BeBePecorcorn",
         "TadaTadaFalena", "HopHopScoiattolo", "MuahMuahStellina"]
WAVE2 = ["PlinPlinCoccinella", "BuBuOpossum", "MahMahVolpe", "SlurpSlurpFormichiere"]
WAVE3 = ["SsstSsstLemure", "ZapZapMantide", "PufPufBinturong", "GrrGrrGeco"]
WAVE4 = ["FiuFiuLontra", "TonfTonfScarabeo", "OpsOpsPipistrello", "GluGluTricheco"]
WAVE5 = ["AhAhIena", "CiompCiompFregata", "BleahBleahScinco", "BoingBoingAlpaca"]   # D-061 (PROPOSED)
# dropped from wave 4 (D-011): Steal a Brainrot already has a kangaroo (Cangurato Gelato) and a hamster (Spinny Hammy).
# Their gags moved to the sea otter and the dung beetle; the old builders stay so their cards can be rebuilt.
DROPPED = ["FiuFiuCanguro", "SquitSquitCriceto"]
# lineup order: the in-game Pellicano first, then rarity groups, waves 2-5 slotted in next to their tier
ORDER_ALL = ["CiakCiakPellicano", "OcchioOcchioTarsio", "RonfRonfBradipo", "ClicClicLucciola", "BeBePecorcorn",
             "PlinPlinCoccinella", "BuBuOpossum", "PufPufBinturong", "FiuFiuLontra", "TonfTonfScarabeo",
             "CiompCiompFregata", "BleahBleahScinco",
             "TadaTadaFalena", "HopHopScoiattolo", "MahMahVolpe", "SsstSsstLemure", "ZapZapMantide", "OpsOpsPipistrello",
             "BoingBoingAlpaca",
             "MuahMuahStellina", "SlurpSlurpFormichiere", "GrrGrrGeco", "GluGluTricheco", "AhAhIena"]
