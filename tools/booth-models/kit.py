"""Low-poly building blocks for the booths and the marquee front (D-102).

Everything is in studs. Blender's axes: x to the right as a guest sees the
front, the front looks toward -y, z is up. The FBX is written Z Forward /
Y Up, so in Roblox a point is (-x, z, y): the front looks toward -Z, like
every build item.

Every object belongs to a piece (`ob["piece"]`): the MeshPart it is joined
into. Its colour comes from the palette: a piece that takes paint is one
colour, the others are baked into one picture (bake.py).
"""
import math
import random

import bpy  # before bmesh: Blender as a Python module needs it first
import bmesh
from mathutils import Euler, Matrix, Vector

FONT = "LuckiestGuy-Regular.ttf"  # Roblox has it too (Enum.Font.LuckiestGuy)
FONTS = {"dir": "."}
PIECES = []
_mats = {}

# name -> (sRGB colour, roughness, metallic, glow)
PALETTE = {
    "velvet": ((190, 30, 50), 0.45, 0, 0),
    "velvetDark": ((120, 18, 38), 0.5, 0, 0),
    "plum": ((56, 28, 70), 0.5, 0, 0),
    "cream": ((250, 234, 204), 0.5, 0, 0),
    "marble": ((255, 246, 230), 0.3, 0, 0),
    "gold": ((255, 190, 50), 0.35, 0.2, 0),
    "goldDark": ((214, 142, 28), 0.4, 0.2, 0),
    "mint": ((66, 200, 182), 0.4, 0, 0),
    "mintDark": ((34, 138, 130), 0.4, 0, 0),
    "steel": ((214, 218, 228), 0.3, 0.2, 0),
    "steelDark": ((128, 134, 150), 0.35, 0.2, 0),
    "ink": ((38, 26, 50), 0.5, 0, 0),
    "white": ((252, 250, 246), 0.45, 0, 0),
    "red": ((224, 40, 48), 0.45, 0, 0),
    "orange": ((246, 134, 34), 0.45, 0, 0),
    "blue": ((48, 122, 222), 0.45, 0, 0),
    "green": ((62, 180, 84), 0.45, 0, 0),
    "purple": ((124, 86, 240), 0.45, 0, 0),
    "pink": ((248, 120, 170), 0.45, 0, 0),
    "butter": ((255, 222, 124), 0.6, 0, 0),
    "corn1": ((206, 136, 40), 0.7, 0, 0),
    "corn2": ((240, 184, 74), 0.7, 0, 0),
    "corn3": ((255, 216, 112), 0.7, 0, 0),
    "corn4": ((255, 232, 158), 0.7, 0, 0),
    "corn5": ((255, 246, 214), 0.7, 0, 0),
    "bun": ((226, 160, 84), 0.7, 0, 0),
    "sausage": ((176, 62, 44), 0.4, 0, 0),
    "cheese": ((255, 184, 28), 0.4, 0, 0),
    "chip": ((246, 186, 74), 0.6, 0, 0),
    "wing": ((196, 96, 30), 0.45, 0, 0),
    "bulb": ((255, 214, 120), 0.3, 0, 6.0),
    "face": ((255, 240, 200), 0.5, 0, 0.5),
    "warm": ((255, 206, 110), 0.4, 0, 2.2),
    "screen": ((52, 84, 196), 0.3, 0, 0.8),
    "glass": ((225, 242, 250), 0.05, 0, 0),
}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    PIECES.clear()
    _mats.clear()


def linear(c):
    def f(v):
        v /= 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return (f(c[0]), f(c[1]), f(c[2]), 1.0)


def mat(name):
    if name in _mats:
        return _mats[name]
    colour, rough, metal, glow = PALETTE[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = linear(colour)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if glow:
        b.inputs["Emission Color"].default_value = linear(colour)
        b.inputs["Emission Strength"].default_value = glow
    if name == "glass":
        b.inputs["Alpha"].default_value = 0.12
    m.diffuse_color = linear(colour)
    _mats[name] = m
    return m


def add(name, bm, material, piece, smooth=38, keep=False):
    """`keep`: the faces already look the right way (loose faces have no inside to go by)."""
    me = bpy.data.meshes.new(name)
    if not keep:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for x in material if isinstance(material, (list, tuple)) else (material,):
        me.materials.append(mat(x))
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
        me.set_sharp_from_angle(angle=math.radians(smooth))
    ob["piece"] = piece
    PIECES.append(ob)
    return ob


def turn(rot):
    return Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()


def move(ob, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    """Bakes a place, a turn and a size into the mesh: no object ever keeps one."""
    s = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    ob.data.transform(Matrix.Translation(Vector(loc)) @ turn(rot) @ Matrix.Diagonal((*s, 1)))
    ob.data.update()
    return ob


class Group:
    """Everything built inside the with-block, to place as one."""
    def __init__(self, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
        self.where = (loc, rot, scale)

    def __enter__(self):
        self.start = len(PIECES)
        return self

    def __exit__(self, *_):
        self.objs = PIECES[self.start:]
        for o in self.objs:
            move(o, *self.where)


def box(name, size, loc, material, piece, r=0.0, seg=1, rot=(0, 0, 0), no=""):
    """A box, its edges rounded by `r`. `no`: sides left out ("b" bottom, "k" back, "t" top)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if r > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(r, min(size) * 0.49), segments=seg, affect="EDGES", profile=0.5)
    drop = []
    for f in bm.faces:
        n = f.normal
        if ("b" in no and n.z < -0.9) or ("k" in no and n.y > 0.9) or ("t" in no and n.z > 0.9):
            drop.append(f)
    if drop:
        bmesh.ops.delete(bm, geom=drop, context="FACES")
    return move(add(name, bm, material, piece), loc, rot)


def round_rect(w, d, rf, rb=None, seg=4):
    """An outline (counter-clockwise from the front left): `rf` the front corners, `rb` the back ones."""
    rb = rf if rb is None else rb
    hw, hd = w / 2, d / 2
    pts = []

    def arc(cx, cy, r, a0, n):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    arc(-hw + rf, -hd + rf, rf, 180, seg)
    arc(hw - rf, -hd + rf, rf, 270, seg)
    arc(hw - rb, hd - rb, rb, 0, max(1, seg // 2))
    arc(-hw + rb, hd - rb, rb, 90, max(1, seg // 2))
    return pts


def prism(name, outline, z0, z1, material, piece, bevel=0.0, seg=1, both=False, smooth=38, caps="tb"):
    """An outline pushed up from z0 to z1; `bevel` rounds its top edge (and its bottom: `both`)."""
    bm = bmesh.new()
    lo = [bm.verts.new((x, y, z0)) for x, y in outline]
    hi = [bm.verts.new((x, y, z1)) for x, y in outline]
    n = len(outline)
    bottom = bm.faces.new(list(reversed(lo)))
    top = bm.faces.new(hi)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    if bevel > 0:
        edges = [e for e in bm.edges if all(abs(v.co.z - z1) < 1e-5 for v in e.verts)]
        if both:
            edges += [e for e in bm.edges if all(abs(v.co.z - z0) < 1e-5 for v in e.verts)]
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=seg, affect="EDGES", profile=0.5)
    drop = []
    for f in bm.faces:
        if len(f.verts) >= n and ((f.normal.z > 0.9 and "t" not in caps) or (f.normal.z < -0.9 and "b" not in caps)):
            drop.append(f)
    if drop:
        bmesh.ops.delete(bm, geom=drop, context="FACES")
    return add(name, bm, material, piece, smooth)


def ring(name, outer, inner, z0, z1, material, piece, bevel=0.0):
    """A band: the outside wall of `outer` and flat edges in to `inner` (same number of points)."""
    bm = bmesh.new()
    def loop(o, z):
        return [bm.verts.new((x, y, z)) for x, y in o]
    if bevel > 0:
        mid = [((a[0] * (1 - bevel) + b[0] * bevel), (a[1] * (1 - bevel) + b[1] * bevel)) for a, b in zip(outer, inner)]
        h = min((z1 - z0) * 0.35, 0.06)
        rows = [loop(inner, z0), loop(mid, z0), loop(outer, z0 + h), loop(outer, z1 - h), loop(mid, z1), loop(inner, z1)]
    else:
        rows = [loop(inner, z0), loop(outer, z0), loop(outer, z1), loop(inner, z1)]
    n = len(outer)
    for a, b in zip(rows, rows[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    return add(name, bm, material, piece, 30)


def plate(name, outline, thick, material, piece, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, seg=1, back=True):
    """An outline in (x, z) standing up, its face toward -y. `back=False` leaves out its back."""
    ob = prism(name, outline, -thick / 2, thick / 2, material, piece, bevel, seg, both=back, caps="tb" if back else "t")
    ob.data.transform(Matrix.Rotation(math.radians(90), 4, "X"))
    return move(ob, loc, rot)


def lathe(name, profile, seg, material, piece, loc=(0, 0, 0), rot=(0, 0, 0), smooth=45, scale=(1, 1, 1)):
    """A profile of (radius, z) turned round z."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r < 1e-5:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg), z)) for i in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            if len(a) == 1 and len(b) == 1:
                continue
            if len(a) == 1:
                bm.faces.new((a[0], b[j], b[i]))
            elif len(b) == 1:
                bm.faces.new((a[i], a[j], b[0]))
            else:
                bm.faces.new((a[i], a[j], b[j], b[i]))
    return move(add(name, bm, material, piece, smooth), loc, rot, scale)


def cyl(name, r, h, seg, material, piece, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, bottom=True):
    prof = [(0, -h / 2)] if bottom else []
    if bevel > 0:
        prof += ([(r - bevel, -h / 2), (r, -h / 2 + bevel)] if bottom else [(r, -h / 2)]) + [(r, h / 2 - bevel), (r - bevel, h / 2), (0, h / 2)]
    else:
        prof += [(r, -h / 2), (r, h / 2), (0, h / 2)]
    return lathe(name, prof, seg, material, piece, loc, rot)


def ball(name, r, seg, rings, material, piece, loc=(0, 0, 0), scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
    return move(add(name, bm, material, piece, 180), loc, (0, 0, 0), scale)


def bulbs(name, places, r, pieces, material="bulb", face=(0, -1, 0), seg=6):
    """Marquee bulbs, half round, looking toward `face`; every other one in the
    second piece, so the game can light them in turn. `places` may bring its
    own direction as a second item."""
    for k, piece in enumerate(pieces):
        bm = bmesh.new()
        for i, p in enumerate(places):
            if i % len(pieces) != k:
                continue
            at, look = (p if isinstance(p[0], (tuple, list, Vector)) else (p, face))
            out = Vector(look).normalized()
            side = out.orthogonal().normalized()
            up = out.cross(side)
            rows = []
            for rr, d in ((1.0, 0.0), (0.72, 0.68)):
                rows.append([bm.verts.new(Vector(at) + (side * math.cos(2 * math.pi * s / seg) + up * math.sin(2 * math.pi * s / seg)) * (r * rr) + out * (r * d)) for s in range(seg)])
            tip = bm.verts.new(Vector(at) + out * r)
            for s in range(seg):
                t = (s + 1) % seg
                bm.faces.new((rows[0][s], rows[0][t], rows[1][t], rows[1][s]))
                bm.faces.new((rows[1][s], rows[1][t], tip))
        me = bpy.data.meshes.new(name)
        bm.normal_update()
        for f in bm.faces:
            f.smooth = True
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        me.materials.append(mat(material))
        ob["piece"] = piece
        PIECES.append(ob)


def walk(path, step, closed=False, even=False):
    """Points about every `step` along a polyline. `even`: an even number of them."""
    pts = [Vector(p) for p in path]
    if closed:
        pts.append(pts[0])
    total = sum((b - a).length for a, b in zip(pts, pts[1:]))
    n = max(1, round(total / step))
    if even and n % 2:
        n += 1
    out, run, k = [], 0.0, 0
    for i in range(n if closed else n + 1):
        w = total * i / n
        while k < len(pts) - 2 and run + (pts[k + 1] - pts[k]).length < w - 1e-6:
            run += (pts[k + 1] - pts[k]).length
            k += 1
        seg = pts[k + 1] - pts[k]
        out.append(pts[k] + seg * ((w - run) / max(seg.length, 1e-6)))
    return out


def ribs(name, path, z0, z1, piece, material, width=0.5, bulge=0.15, arc=3, every=1, first=0):
    """Half-round ribs side by side along a path (x, y): a fluted front."""
    marks = walk(path, width)
    bm = bmesh.new()
    for i, (a, b) in enumerate(zip(marks, marks[1:])):
        if (i - first) % every:
            continue
        along = b - a
        out = Vector((along.y, -along.x)).normalized()
        lo, hi = [], []
        for k in range(arc + 1):
            t = math.pi * k / arc
            p = a + along * (0.5 - 0.5 * math.cos(t)) + out * (bulge * math.sin(t))
            lo.append(bm.verts.new((p.x, p.y, z0)))
            hi.append(bm.verts.new((p.x, p.y, z1)))
        for k in range(arc):
            bm.faces.new((lo[k], lo[k + 1], hi[k + 1], hi[k]))
    ob = add(name, bm, material, piece, 75)
    return ob


def tube(name, pts, r, seg, material, piece):
    P = [Vector(p) for p in pts]
    bm = bmesh.new()
    rows = []
    for i, p in enumerate(P):
        d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        side = d.orthogonal().normalized() if abs(d.z) > 0.95 else d.cross(Vector((0, 0, 1))).normalized()
        nrm = side.cross(d).normalized()
        rows.append([bm.verts.new(p + side * (r * math.cos(2 * math.pi * k / seg)) + nrm * (r * math.sin(2 * math.pi * k / seg))) for k in range(seg)])
    for a, b in zip(rows, rows[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bm.faces.new(rows[0])
    bm.faces.new(list(reversed(rows[-1])))
    return add(name, bm, material, piece, 70)


def words(name, s, size, material, piece, loc, rot=(0, 0, 0), width=None, thick=0.0, res=2):
    """Lettering as flat faces toward -y, middle at `loc`."""
    cu = bpy.data.curves.new(name, "FONT")
    cu.body = s
    cu.font = bpy.data.fonts.load(FONTS["dir"] + "/" + FONT, check_existing=True)
    cu.size = size
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    cu.resolution_u = res
    cu.extrude = thick / 2
    tmp = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(tmp)
    bpy.context.view_layer.update()
    if width and tmp.dimensions.x > width:
        cu.size = size * width / tmp.dimensions.x
        bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp)
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=size * 0.012)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(9), verts=bm.verts, edges=bm.edges)
    # The font's own middle is not the letters' middle: centre them.
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    bmesh.ops.translate(bm, vec=Vector((-(min(xs) + max(xs)) / 2, -(min(ys) + max(ys)) / 2, 0)), verts=bm.verts)
    out = bpy.data.meshes.new(name)
    for f in bm.faces:
        if f.normal.z < 0 and thick == 0:
            f.normal_flip()
    bm.to_mesh(out)
    bm.free()
    ob = bpy.data.objects.new(name, out)
    bpy.context.scene.collection.objects.link(ob)
    out.materials.append(mat(material))
    ob["piece"] = piece
    PIECES.append(ob)
    ob.data.transform(Matrix.Rotation(math.radians(90), 4, "X"))
    return move(ob, loc, rot)


def star(r, inner=0.5, points=5, up=90):
    return [((r if i % 2 == 0 else r * inner) * math.cos(math.radians(up + 180 * i / points)),
             (r if i % 2 == 0 else r * inner) * math.sin(math.radians(up + 180 * i / points))) for i in range(points * 2)]


def ticket_shape(w, h, notch=0.2, seg=4, cut=0.1):
    """A ticket: a rectangle with a round bite out of each short side."""
    hw, hh = w / 2, h / 2
    pts = [(-hw + cut, -hh), (hw - cut, -hh), (hw, -hh + cut)]
    pts += [(hw - notch * math.cos(math.radians(-90 + 180 * i / seg)), notch * math.sin(math.radians(-90 + 180 * i / seg))) for i in range(seg + 1)]
    pts += [(hw, hh - cut), (hw - cut, hh), (-hw + cut, hh), (-hw, hh - cut)]
    pts += [(-hw + notch * math.cos(math.radians(90 - 180 * i / seg)), notch * math.sin(math.radians(90 - 180 * i / seg))) for i in range(seg + 1)]
    pts += [(-hw, -hh + cut)]
    return pts


def heap(name, w, d, h, n, r, piece, loc=(0, 0, 0), seed=1, square=True):
    """A pile of popped corn: a low dome with lumps over it. Each face takes one
    of five plain tones, darker low down and underneath, so it needs no picture."""
    rnd = random.Random(seed)
    tones = ("corn1", "corn2", "corn3", "corn4", "corn5")
    bm = bmesh.new()
    res = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=1)
    for v in res["verts"]:
        x, y, z = v.co
        if square:
            x, y = max(-1, min(1, x * 1.35)), max(-1, min(1, y * 1.35))
        v.co = Vector((x * w / 2, y * d / 2, max(-0.02, z) * h * 0.84))
    for f in bm.faces:
        f.material_index = 1
    for i in range(n):
        a = i * 2.399963
        q = math.sqrt((i + 0.5) / n)
        x, y = q * math.cos(a), q * math.sin(a)
        z = math.sqrt(max(0, 1 - q * q))
        if square:
            x, y = max(-0.93, min(0.93, x * 1.25)), max(-0.9, min(0.9, y * 1.25))
        res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r * rnd.uniform(0.8, 1.2))
        axis = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1) + 0.01)).normalized()
        m = Matrix.Rotation(rnd.uniform(0, 6.28), 4, axis)
        for v in res["verts"]:
            v.co = m @ (v.co * rnd.uniform(0.74, 1.2)) + Vector((x * (w / 2 - r * 0.4), y * (d / 2 - r * 0.4), z * h * 0.86))
        lift = rnd.uniform(-0.6, 0.6) + (0.5 if i % 5 < 2 else 0)
        for f in {f for v in res["verts"] for f in v.link_faces}:
            f.normal_update()
            f.material_index = max(0, min(4, round(2.0 + f.normal.z * 1.7 + lift)))
    return move(add(name, bm, tones, piece, 30), loc)


def triangles(objs):
    n = 0
    for o in objs:
        o.data.calc_loop_triangles()
        n += len(o.data.loop_triangles)
    return n
