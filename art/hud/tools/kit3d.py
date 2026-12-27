"""Shared Blender helpers for the HUD's props (D-104, docs/14-UI-STYLE.md).

Every icon and frame of the HUD is a small object modelled here in code,
lit by the same lamps and shot by the same camera, so they look like they
came out of one prop cupboard. Run through render.py with Blender's own
Python module (pip install bpy).
"""
import math
import os
import random

import bpy

import bmesh
import numpy as np
from mathutils import Vector
from mathutils import noise as mnoise
from scipy import ndimage
from skimage import measure

# The free fonts for words on a prop ("NOW", "2x"), from Google Fonts: Luckiest
# Guy, Fredoka and Oswald. Not in the repo; see ../README.md.
FONTS = os.environ.get("HUD_FONTS", os.path.join(os.path.dirname(os.path.abspath(__file__)), "fonts"))


def font(name):
    return os.path.join(FONTS, name)


# PALETTE ---------------------------------------------------------------------
# The cinema's own materials: velvet, brass, popcorn cream, ticket ink.
RED = "#D8232F"
RED_DARK = "#8E1220"
CREAM = "#FFF0D2"
PAPER = "#FFF7E6"
BRASS = "#FFC93A"
GOLD = "#FFD02E"
INK = "#2A1220"
WOOD = "#B5713A"
WOOD_LIGHT = "#DDA463"
STEEL = "#B9C4D2"
STEEL_DARK = "#56606F"
TEAL = "#16A9A6"
TEAL_DARK = "#0B6C74"
GREEN = "#4DBB3A"
BLUE = "#2F7FD8"
SKIN = "#F3B98A"
BUTTER = "#FFD66B"


def srgb(code):
    code = code.lstrip("#")
    out = []
    for i in (0, 2, 4):
        v = int(code[i : i + 2], 16) / 255
        out.append(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _materials.clear()


# MATERIALS -------------------------------------------------------------------
_materials = {}
# The stretchable parts turn this off: broad patches would smear when Roblox
# stretches the middle of a button.
patches = True


def mat(color, rough=0.45, metal=0.0, wear=0.5, bump=0.05, coat=0.0, emit=0.0, grain=None, key=None, shine=0.5):
    """Painted-toy paint: lighter worn edges, darker creases, a little
    unevenness like a brush leaves. `grain`: "wood" or "paper" or "felt"."""
    name = key or f"{color}-{rough}-{metal}-{wear}-{bump}-{coat}-{emit}-{grain}"
    if name in _materials:
        return _materials[name]
    m = bpy.data.materials.new(name[:60])
    m.use_nodes = True
    nt = m.node_tree
    n, l = nt.nodes, nt.links
    bsdf = n["Principled BSDF"]
    base = srgb(color)
    coord = n.new("ShaderNodeTexCoord")

    # Brush unevenness: broad soft noise, plus the material's own grain.
    noise = n.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 2.2
    noise.inputs["Detail"].default_value = 3
    l.new(coord.outputs["Object"], noise.inputs["Vector"])
    vary = n.new("ShaderNodeMapRange")
    vary.inputs["From Min"].default_value = 0.3
    vary.inputs["From Max"].default_value = 0.7
    spread = 0.0 if not patches else (0.10 if metal < 0.5 else 0.04)
    vary.inputs["To Min"].default_value = 1 - spread * 1.2
    vary.inputs["To Max"].default_value = 1 + spread * 0.8
    l.new(noise.outputs["Fac"], vary.inputs["Value"])
    hsv = n.new("ShaderNodeHueSaturation")
    hsv.inputs["Color"].default_value = base
    l.new(vary.outputs["Result"], hsv.inputs["Value"])
    color_out = hsv.outputs["Color"]

    height = None
    if grain == "wood":
        wave = n.new("ShaderNodeTexWave")
        wave.wave_type = "BANDS"
        wave.bands_direction = "Z"
        wave.inputs["Scale"].default_value = 3.2
        wave.inputs["Distortion"].default_value = 5.0
        wave.inputs["Detail"].default_value = 3
        wave.inputs["Detail Scale"].default_value = 1.4
        l.new(coord.outputs["Object"], wave.inputs["Vector"])
        dark = n.new("ShaderNodeMix")
        dark.data_type = "RGBA"
        dark.blend_type = "MULTIPLY"
        dark.inputs["Factor"].default_value = 0.55
        l.new(color_out, dark.inputs["A"])
        ramp = n.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].color = (0.62, 0.45, 0.33, 1)
        ramp.color_ramp.elements[1].color = (1, 1, 1, 1)
        l.new(wave.outputs["Fac"], ramp.inputs["Fac"])
        l.new(ramp.outputs["Color"], dark.inputs["B"])
        color_out = dark.outputs["Result"]
        height = wave.outputs["Fac"]
    elif grain in ("paper", "felt"):
        fine = n.new("ShaderNodeTexNoise")
        fine.inputs["Scale"].default_value = 26 if grain == "paper" else 60
        fine.inputs["Detail"].default_value = 4
        l.new(coord.outputs["Object"], fine.inputs["Vector"])
        height = fine.outputs["Fac"]

    # Creases darken towards plum; edges wear lighter.
    if metal < 0.5:
        ao = n.new("ShaderNodeAmbientOcclusion")
        ao.samples = 8
        ao.inputs["Distance"].default_value = 0.35
        crease = n.new("ShaderNodeMix")
        crease.data_type = "RGBA"
        crease.blend_type = "MULTIPLY"
        crease.inputs["Factor"].default_value = 0.8
        l.new(color_out, crease.inputs["A"])
        aoramp = n.new("ShaderNodeValToRGB")
        aoramp.color_ramp.elements[0].position = 0.15
        aoramp.color_ramp.elements[0].color = (0.30, 0.16, 0.26, 1)
        aoramp.color_ramp.elements[1].position = 0.85
        aoramp.color_ramp.elements[1].color = (1, 1, 1, 1)
        l.new(ao.outputs["AO"], aoramp.inputs["Fac"])
        l.new(aoramp.outputs["Color"], crease.inputs["B"])
        color_out = crease.outputs["Result"]
    if wear > 0:
        bev = n.new("ShaderNodeBevel")
        bev.samples = 6
        bev.inputs["Radius"].default_value = 0.055
        geo = n.new("ShaderNodeNewGeometry")
        dot = n.new("ShaderNodeVectorMath")
        dot.operation = "DOT_PRODUCT"
        l.new(bev.outputs["Normal"], dot.inputs[0])
        l.new(geo.outputs["Normal"], dot.inputs[1])
        edge = n.new("ShaderNodeMapRange")
        edge.inputs["From Min"].default_value = 0.995
        edge.inputs["From Max"].default_value = 0.90
        edge.inputs["To Min"].default_value = 0.0
        edge.inputs["To Max"].default_value = wear
        l.new(dot.outputs["Value"], edge.inputs["Value"])
        light = n.new("ShaderNodeMix")
        light.data_type = "RGBA"
        l.new(edge.outputs["Result"], light.inputs["Factor"])
        l.new(color_out, light.inputs["A"])
        light.inputs["B"].default_value = tuple(min(1.0, c * 0.45 + 0.55 * w) for c, w in zip(base[:3], (1.0, 0.93, 0.80))) + (1,)
        color_out = light.outputs["Result"]
    l.new(color_out, bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Coat Weight"].default_value = coat
    bsdf.inputs["Coat Roughness"].default_value = 0.12
    bsdf.inputs["Specular IOR Level"].default_value = shine
    if emit > 0:
        bsdf.inputs["Emission Color"].default_value = base
        bsdf.inputs["Emission Strength"].default_value = emit
    if bump > 0:
        b = n.new("ShaderNodeBump")
        b.inputs["Strength"].default_value = bump
        b.inputs["Distance"].default_value = 0.05
        if height is None:
            lump = n.new("ShaderNodeTexNoise")
            lump.inputs["Scale"].default_value = 5
            lump.inputs["Detail"].default_value = 2
            l.new(coord.outputs["Object"], lump.inputs["Vector"])
            height = lump.outputs["Fac"]
        l.new(height, b.inputs["Height"])
        l.new(b.outputs["Normal"], bsdf.inputs["Normal"])
    _materials[name] = m
    return m


def brass(tint=BRASS, rough=0.28):
    return mat(tint, rough=rough, metal=0.55, wear=0.5, bump=0.03, coat=0.4)


def steel(tint=STEEL, rough=0.3):
    return mat(tint, rough=rough, metal=0.85, wear=0.35, bump=0.04)


# SHAPES ----------------------------------------------------------------------
def _finish(ob, material, bevel=0.0, segments=4, smooth=True, angle=40):
    if material is not None:
        ob.data.materials.append(material)
    if bevel > 0:
        b = ob.modifiers.new("Bevel", "BEVEL")
        b.width = bevel
        b.segments = segments
        b.limit_method = "ANGLE"
        b.angle_limit = math.radians(angle)
        b.harden_normals = False
    if smooth and hasattr(ob.data, "polygons"):
        for p in ob.data.polygons:
            p.use_smooth = True
    return ob


def _place(ob, loc=(0, 0, 0), rot=(0, 0, 0), scale=None, parent=None):
    ob.location = loc
    ob.rotation_euler = tuple(math.radians(a) for a in rot)
    if scale is not None:
        ob.scale = scale if hasattr(scale, "__len__") else (scale,) * 3
    if parent is not None:
        ob.parent = parent
    return ob


def _mesh(name, bm):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def empty(loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0, parent=None):
    ob = bpy.data.objects.new("Group", None)
    bpy.context.scene.collection.objects.link(ob)
    return _place(ob, loc, rot, scale, parent)


def box(size, material, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.06, parent=None, taper=None, segments=4):
    """A box `size` (x, y, z) centred on loc. taper = (x, y) scale of its top."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if taper and v.co.z > 0:
            v.co.x *= taper[0]
            v.co.y *= taper[1]
    ob = _mesh("Box", bm)
    _finish(ob, material, bevel, segments)
    return _place(ob, loc, rot, None, parent)


def lathe(profile, material, loc=(0, 0, 0), rot=(0, 0, 0), steps=64, parent=None, bevel=0.0, scale=None, close=True):
    """A turned shape from (radius, height) points, bottom to top."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r <= 1e-5:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * math.pi * i / steps), r * math.sin(2 * math.pi * i / steps), z)) for i in range(steps)])
    for a, b in zip(rings, rings[1:]):
        for i in range(steps):
            j = (i + 1) % steps
            if len(a) == 1 and len(b) == 1:
                continue
            if len(a) == 1:
                bm.faces.new((a[0], b[j], b[i]))
            elif len(b) == 1:
                bm.faces.new((a[i], a[j], b[0]))
            else:
                bm.faces.new((a[i], a[j], b[j], b[i]))
    if close:
        if len(rings[0]) > 1:
            bm.faces.new(list(reversed(rings[0])))
        if len(rings[-1]) > 1:
            bm.faces.new(rings[-1])
    ob = _mesh("Lathe", bm)
    _finish(ob, material, bevel, 3)
    return _place(ob, loc, rot, scale, parent)


def cyl(r, h, material, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.03, r2=None, parent=None, steps=64, scale=None):
    top = r if r2 is None else r2
    return lathe([(r, -h / 2), (top, h / 2)], material, loc, rot, steps, parent, bevel, scale)


def ball(r, material, loc=(0, 0, 0), rot=(0, 0, 0), scale=None, parent=None, detail=4):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=r)
    ob = _mesh("Ball", bm)
    _finish(ob, material)
    return _place(ob, loc, rot, scale, parent)


def torus(r, thick, material, loc=(0, 0, 0), rot=(0, 0, 0), scale=None, parent=None):
    prof = []
    bm = bmesh.new()
    big, small = 72, 18
    rows = []
    for i in range(big):
        a = 2 * math.pi * i / big
        rows.append([bm.verts.new(((r + thick * math.cos(b)) * math.cos(a), (r + thick * math.cos(b)) * math.sin(a), thick * math.sin(b))) for b in (2 * math.pi * k / small for k in range(small))])
    for i in range(big):
        for k in range(small):
            bm.faces.new((rows[i][k], rows[(i + 1) % big][k], rows[(i + 1) % big][(k + 1) % small], rows[i][(k + 1) % small]))
    ob = _mesh("Torus", bm)
    _finish(ob, material)
    return _place(ob, loc, rot, scale, parent)


def tube(points, r, material, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), smooth=True, taper=None, cap=True):
    """A round bar along points."""
    cu = bpy.data.curves.new("Tube", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 6
    cu.resolution_u = 16
    cu.use_fill_caps = cap
    if smooth:
        sp = cu.splines.new("BEZIER")
        sp.bezier_points.add(len(points) - 1)
        for i, (bp, p) in enumerate(zip(sp.bezier_points, points)):
            bp.co = p
            bp.handle_left_type = bp.handle_right_type = "AUTO"
            if taper:
                bp.radius = taper[i]
    else:
        sp = cu.splines.new("POLY")
        sp.points.add(len(points) - 1)
        for i, (bp, p) in enumerate(zip(sp.points, points)):
            bp.co = (*p, 1)
            if taper:
                bp.radius = taper[i]
    ob = bpy.data.objects.new("Tube", cu)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(material)
    return _place(ob, loc, rot, None, parent)


def _distance(outline, holes, xs, zs):
    """Signed distance (inside < 0) from every grid point to the outline."""
    X, Z = np.meshgrid(xs, zs, indexing="ij")
    best = np.full(X.shape, 1e9)
    inside = np.zeros(X.shape, bool)
    for ring in [outline, *holes]:
        pts = np.asarray(ring, float)
        nxt = np.roll(pts, -1, axis=0)
        for (ax, az), (bx, bz) in zip(pts, nxt):
            ex, ez = bx - ax, bz - az
            ll = ex * ex + ez * ez
            if ll < 1e-14:
                continue
            t = np.clip(((X - ax) * ex + (Z - az) * ez) / ll, 0, 1)
            best = np.minimum(best, (X - ax - t * ex) ** 2 + (Z - az - t * ez) ** 2)
            if az != bz:
                cross = (az > Z) != (bz > Z)
                inside ^= cross & (X < (bx - ax) * (Z - az) / (bz - az) + ax)
    d = np.sqrt(best)
    return np.where(inside, -d, d)


def slab(outline, thick, material, holes=(), bevel=0.05, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, scale=None, grid=150):
    """A shape cut from a thick board with round edges: `outline` is a list of
    (x, z); it stands up and faces the camera (-Y). A bevel close to half the
    thickness makes it puffy. Works for any outline, holes too."""
    pts = np.asarray(outline, float)
    lo, hi = pts.min(0), pts.max(0)
    span = float(max(hi - lo))
    cell = span / grid
    pad = 3.37 * cell  # not a whole number: a straight side on a grid line shows its seams
    bevel = min(bevel, thick / 2)
    xs = np.arange(lo[0] - pad, hi[0] + pad, cell)
    zs = np.arange(lo[1] - pad, hi[1] + pad, cell)
    layers = max(12, min(60, int(thick / cell) + 6))
    ys = np.linspace(-thick / 2 - thick / layers * 2, thick / 2 + thick / layers * 2, layers)
    flat = _distance(outline, holes, xs, zs)
    qa = flat[:, :, None] + bevel
    qb = np.abs(ys)[None, None, :] - thick / 2 + bevel
    field = np.minimum(np.maximum(qa, qb), 0) + np.hypot(np.maximum(qa, 0), np.maximum(qb, 0)) - bevel
    verts, faces, _, _ = measure.marching_cubes(field, 0.0, spacing=(cell, cell, ys[1] - ys[0]))
    me = bpy.data.meshes.new("Slab")
    co = np.column_stack((verts[:, 0] + xs[0], verts[:, 2] + ys[0], verts[:, 1] + zs[0]))
    me.from_pydata(co.tolist(), [], faces.tolist())
    me.update()
    ob = bpy.data.objects.new("Slab", me)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(material)
    for p in ob.data.polygons:
        p.use_smooth = True
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return _place(ob, loc, rot, scale, parent)


def ridged_star(r, tall, material, inner=0.52, soft=0.10, half=0.17, bevel=0.10, melt=0.03, grid=230):
    """A star with a ridge down every arm, `tall` high in the middle, like the
    brass ones on a cinema's front: soft ridges, no seams."""
    outline = star_shape(r, inner, 5, soft)
    cell = 2 * r / grid
    pad = 3.37 * cell
    xs = zs = np.arange(-r - pad, r + pad, cell)
    top = half + tall
    ys = np.arange(-top - 2.5 * cell, half + 2.5 * cell, cell)
    flat = _distance(outline, (), xs, zs)
    # How far out a point is, per how far the star reaches that way.
    gx, gz = np.meshgrid(xs, zs, indexing="ij")
    if flat.shape != gx.shape:
        gx, gz = gx.T, gz.T
    turn = np.mod(np.arctan2(gz, gx) - math.pi / 2, 2 * math.pi / 5)
    turn = np.minimum(turn, 2 * math.pi / 5 - turn)  # 0 at a tip, 36 degrees between two
    ax, ay = r, 0.0
    bx, by = r * inner * math.cos(math.pi / 5), r * inner * math.sin(math.pi / 5)
    ca, sa = np.cos(turn), np.sin(turn)
    reach = (ax * by - ay * bx) / (ca * (by - ay) - sa * (bx - ax))
    rise = tall * np.clip(1 - np.hypot(gx, gz) / reach, 0, 1)
    rise = ndimage.gaussian_filter(rise, melt * r / cell)
    qa = flat[:, :, None] + bevel
    front = -ys[None, None, :] - rise[:, :, None]
    qb = np.maximum(front, ys[None, None, :]) - half + bevel
    field = np.minimum(np.maximum(qa, qb), 0) + np.hypot(np.maximum(qa, 0), np.maximum(qb, 0)) - bevel
    verts, faces, _, _ = measure.marching_cubes(field, 0.0, spacing=(cell, cell, cell))
    me = bpy.data.meshes.new("Star")
    co = np.column_stack((verts[:, 0] + xs[0], verts[:, 2] + ys[0], verts[:, 1] + zs[0]))
    me.from_pydata(co.tolist(), [], faces.tolist())
    me.update()
    ob = bpy.data.objects.new("Star", me)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(material)
    for p in ob.data.polygons:
        p.use_smooth = True
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return ob


def words(text, size, material, font=None, thick=0.04, bevel=0.012, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, spacing=1.0):
    cu = bpy.data.curves.new("Words", "FONT")
    cu.body = text
    if font:
        cu.font = bpy.data.fonts.load(font)
    cu.size = size
    cu.extrude = thick
    cu.bevel_depth = bevel
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.space_character = spacing
    ob = bpy.data.objects.new("Words", cu)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(material)
    holder = empty(loc, rot, 1.0, parent)
    ob.parent = holder
    ob.rotation_euler = (math.radians(90), 0, 0)
    return holder


# 2D OUTLINES --------------------------------------------------------------------
def star_shape(r, inner=0.5, points=5, soft=0.12, turn=90):
    """A star with softened tips."""
    raw = []
    for i in range(points * 2):
        a = math.radians(turn) + math.pi * i / points
        rr = r if i % 2 == 0 else r * inner
        raw.append(Vector((rr * math.cos(a), rr * math.sin(a))))
    return rounded(raw, soft * r)


def rounded(points, radius, steps=6):
    """Rounds the corners of a polygon."""
    pts = [Vector(p[:2]) for p in points]
    out = []
    n = len(pts)
    for i in range(n):
        p, a, b = pts[i], pts[i - 1], pts[(i + 1) % n]
        da, db = (a - p), (b - p)
        cut = min(radius, da.length * 0.48, db.length * 0.48)
        s, e = p + da.normalized() * cut, p + db.normalized() * cut
        for k in range(steps + 1):
            t = k / steps
            out.append(tuple((1 - t) ** 2 * s + 2 * t * (1 - t) * p + t**2 * e))
    return out


def rect_shape(w, h, radius):
    return rounded([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], radius)


def arrow_shape(w, h, shaft=0.46, head=0.52, soft=0.1):
    """An arrow that points up, w wide and h tall."""
    s = w * shaft / 2
    neck = h / 2 - h * head
    return rounded([(-s, -h / 2), (s, -h / 2), (s, neck), (w / 2, neck), (0, h / 2), (-w / 2, neck), (-s, neck)], soft)


def circle_shape(r, steps=48, at=(0, 0)):
    return [(at[0] + r * math.cos(2 * math.pi * i / steps), at[1] + r * math.sin(2 * math.pi * i / steps)) for i in range(steps)]


def ticket_shape(w, h, bite=0.16, corner=0.06, teeth=0):
    """An admission ticket: round bites out of its short sides."""
    pts = []

    def arc(cx, cy, r, a0, a1, steps=10):
        for k in range(steps + 1):
            a = math.radians(a0 + (a1 - a0) * k / steps)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))

    c = corner
    arc(-w / 2, -h / 2, c, 90, 0, 6)
    arc(w / 2, -h / 2, c, 180, 90, 6)
    arc(w / 2, 0, bite, 270, 90, 14)
    arc(w / 2, h / 2, c, 270, 180, 6)
    arc(-w / 2, h / 2, c, 360, 270, 6)
    arc(-w / 2, 0, bite, 90, -90, 14)
    return pts


# POPCORN ------------------------------------------------------------------------
_kernels = {}


def kernel(rnd, size=1.0, loc=(0, 0, 0), parent=None, variants=7):
    """One popped kernel: swollen lobes round a buttery heart, creased where
    they meet. Never a plain ball (Andres, 2026-12-25)."""
    index = rnd.randrange(variants)
    if index not in _kernels or _kernels[index].name not in bpy.data.meshes:
        r = random.Random(900 + index)
        mb = bpy.data.metaballs.new(f"Pop{index}")
        mb.resolution = 0.07
        mb.render_resolution = 0.07
        mb.threshold = 0.42
        lobes = r.choice([4, 5, 5, 6])
        for k in range(lobes):
            e = mb.elements.new()
            a = 2 * math.pi * k / lobes + r.uniform(-0.4, 0.4)
            up = r.uniform(-0.30, 0.42)
            d = r.uniform(0.30, 0.44)
            e.co = (d * math.cos(a), d * math.sin(a), up)
            e.radius = r.uniform(0.40, 0.60)
        e = mb.elements.new()
        e.co = (0, 0, 0.05)
        e.radius = 0.5
        ob = bpy.data.objects.new(f"PopSrc{index}", mb)
        bpy.context.scene.collection.objects.link(ob)
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        bpy.data.objects.remove(ob, do_unlink=True)
        # Crinkle it, and butter the low parts.
        bm = bmesh.new()
        bm.from_mesh(me)
        off = Vector((index * 7.1, index * 3.3, 0))
        for v in bm.verts:
            v.co += v.normal * (mnoise.noise(v.co * 3.1 + off) * 0.10 + mnoise.noise(v.co * 7.0 + off) * 0.035)
        bm.to_mesh(me)
        bm.free()
        for p in me.polygons:
            p.use_smooth = True
        me.name = f"PopMesh{index}"
        me.materials.append(popcorn_mat())
        _kernels[index] = me
    ob = bpy.data.objects.new("Kernel", _kernels[index])
    bpy.context.scene.collection.objects.link(ob)
    rot = (rnd.uniform(0, 360), rnd.uniform(0, 360), rnd.uniform(0, 360))
    return _place(ob, loc, rot, size, parent)


def popcorn_mat():
    if "popcorn" in _materials:
        return _materials["popcorn"]
    m = bpy.data.materials.new("popcorn")
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    bsdf = n["Principled BSDF"]
    ao = n.new("ShaderNodeAmbientOcclusion")
    ao.samples = 8
    ao.inputs["Distance"].default_value = 0.30
    ramp = n.new("ShaderNodeValToRGB")
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.18, srgb("#E08A1E")
    e[1].position, e[1].color = 0.92, srgb("#FFF6DE")
    mid = e.new(0.52)
    mid.color = srgb("#FFD774")
    l.new(ao.outputs["AO"], ramp.inputs["Fac"])
    l.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.6
    bsdf.inputs["Subsurface Weight"].default_value = 0.12
    bsdf.inputs["Subsurface Radius"].default_value = (0.2, 0.12, 0.05)
    _materials["popcorn"] = m
    return m


def popcorn_heap(r, z, rnd, size=0.42, count=60, dome=0.8, parent=None, rx=None, ry=None):
    """Popcorn heaped in a round (or rx by ry) mouth at height z."""
    rx, ry = rx or r, ry or r
    placed = []
    tries = 0
    while len(placed) < count and tries < count * 40:
        tries += 1
        a = rnd.uniform(0, 2 * math.pi)
        q = math.sqrt(rnd.random())
        h = dome * math.sqrt(max(0.0, 1 - (q * 0.98) ** 2)) * rnd.uniform(0.35, 1.0)
        p = Vector((rx * q * math.cos(a), ry * q * math.sin(a), z + h))
        if all((p - o).length > size * 0.62 for o in placed):
            placed.append(p)
            kernel(rnd, size * rnd.uniform(0.85, 1.15), p, parent)
    return placed


# STAGE --------------------------------------------------------------------------
def stage(res=512, samples=40, azimuth=-24, elevation=20, lens=95, fill=0.93, key=1.0, warm=True):
    """The one light set-up and camera every prop shares. Call it last: it
    frames whatever is in the scene."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = res
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = 0.0

    # Sky: light above, plum below, so brass has something to mirror.
    world = bpy.data.worlds.new("Stage")
    scene.world = world
    world.use_nodes = True
    n, l = world.node_tree.nodes, world.node_tree.links
    bg = n["Background"]
    tc = n.new("ShaderNodeTexCoord")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Generated"], sep.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.30, (0.10, 0.05, 0.12, 1)
    e[1].position, e[1].color = 0.95, (1.0, 0.95, 0.88, 1)
    mid = e.new(0.52)
    mid.color = (0.42, 0.34, 0.42, 1)
    mr = n.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -1
    mr.inputs["From Max"].default_value = 1
    l.new(sep.outputs["Z"], mr.inputs["Value"])
    l.new(mr.outputs["Result"], ramp.inputs["Fac"])
    l.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.95

    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for ob in scene.objects:
        if ob.type in {"MESH", "CURVE", "FONT", "META"} and not ob.hide_render:
            ev = ob.evaluated_get(dg)
            me = ev.to_mesh()
            if me:
                step = max(1, len(me.vertices) // 4000)
                pts.extend(ob.matrix_world @ me.vertices[i].co for i in range(0, len(me.vertices), step))
                ev.to_mesh_clear()
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    mid_p = (lo + hi) / 2
    size = max((hi - lo).length, 0.01)

    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam_data.lens = lens
    az, el = math.radians(azimuth), math.radians(elevation)
    back = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    cam.location = mid_p + back * size * 3.4
    cam.rotation_euler = (-back).to_track_quat("-Z", "Y").to_euler()
    cam_data.clip_end = 1000
    bpy.context.view_layer.update()
    # Frame it: fit every point in `fill` of the picture, centred.
    for _ in range(4):
        inv = cam.matrix_world.inverted()
        f = cam_data.lens / cam_data.sensor_width
        xs, ys = [], []
        for p in pts:
            q = inv @ p
            xs.append(f * q.x / -q.z)
            ys.append(f * q.y / -q.z)
        cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
        span = max(max(xs) - min(xs), max(ys) - min(ys))
        cam_data.shift_x += 0
        dist = (cam.location - mid_p).length
        right = cam.matrix_world.to_3x3() @ Vector((1, 0, 0))
        up = cam.matrix_world.to_3x3() @ Vector((0, 1, 0))
        cam.location += right * cx * dist / f + up * cy * dist / f
        cam_data.lens *= fill / span
        bpy.context.view_layer.update()

    def lamp(name, direction, energy, color, spread):
        d = bpy.data.lights.new(name, "AREA")
        d.shape = "DISK"
        d.size = size * spread
        d.energy = energy * size * size
        d.color = color
        o = bpy.data.objects.new(name, d)
        scene.collection.objects.link(o)
        o.location = mid_p + Vector(direction).normalized() * size * 2.0
        o.rotation_euler = (mid_p - o.location).to_track_quat("-Z", "Y").to_euler()

    lamp("Key", (-0.75, -1.1, 1.35), 62 * key, (1.0, 0.96, 0.89), 1.1)
    lamp("Fill", (1.3, -0.9, 0.25), 15, (0.86, 0.84, 1.0), 1.8)
    lamp("RimRight", (1.1, 1.0, 0.9), 40, (1.0, 0.86, 0.72), 0.7)
    lamp("RimLeft", (-1.2, 0.9, 0.7), 22, (0.72, 0.85, 1.0), 0.7)
    return scene


def shoot(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def flat_stage(px_w, px_h, unit=100, tilt=24, samples=48, center=(0, 0), light=1.0):
    """For the parts that Roblox stretches (buttons, cards, frames): a camera
    without perspective that looks at an upright slab from a little below, so
    its bottom edge shows as the lip. `unit` pixels per Blender unit."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 5
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = px_w, px_h
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"

    world = bpy.data.worlds.new("Flat")
    scene.world = world
    world.use_nodes = True
    n, l = world.node_tree.nodes, world.node_tree.links
    bg = n["Background"]
    tc = n.new("ShaderNodeTexCoord")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Generated"], sep.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.20, (0.10, 0.06, 0.12, 1)
    e[1].position, e[1].color = 0.92, (1.0, 0.97, 0.92, 1)
    mid = e.new(0.78)
    mid.color = (0.20, 0.17, 0.20, 1)
    mr = n.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -1
    mr.inputs["From Max"].default_value = 1
    l.new(sep.outputs["Z"], mr.inputs["Value"])
    l.new(mr.outputs["Result"], ramp.inputs["Fac"])
    l.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.9

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam_data.ortho_scale = max(px_w, px_h) / unit
    t = math.radians(tilt)
    back = Vector((0, -math.cos(t), -math.sin(t)))
    mid = Vector((center[0], 0, center[1]))
    cam.location = mid + back * 30
    cam.rotation_euler = (-back).to_track_quat("-Z", "Y").to_euler()
    cam_data.clip_end = 100

    # Even light over the whole width, so the middle can be stretched.
    d = bpy.data.lights.new("Sun", "SUN")
    d.energy = 4.1 * light
    d.angle = math.radians(14)
    d.color = (1.0, 0.97, 0.91)
    o = bpy.data.objects.new("Sun", d)
    scene.collection.objects.link(o)
    o.rotation_euler = Vector((0.10, 0.80, -1.0)).to_track_quat("-Z", "Y").to_euler()
    return scene
