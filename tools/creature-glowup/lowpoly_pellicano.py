"""Game-ready Ciak Ciak Pellicano for Roblox: low-poly, one skinned mesh, one material, one 1024 texture.

Keeps the glow-up pass-3 look (big head, googly eyes under grumpy brows, clapperboard beak, beret, gold
film-reel medallion, black-tipped wing feathers) on the exact skeleton of docs/creatures/PELLICANO-BLENDER-BRIEF.md.

Headless:  blender -b --factory-startup --python lowpoly_pellicano.py      (settings in job.json next to it)
Live (Blender MCP, inside an open Blender): exec this file, then call build_live(...) group by group.
It always builds into its own new scene and never touches other scenes or saved files.

job.json: {"mode": "gameready", "version": "v01", "out": <dir>, "atlas": <png>, "layout": <json>,
           "export": true, "render": true, "res": 1000, "samples": 64}
"""
import bpy, bmesh, math, os, sys, json, time
from mathutils import Vector, Matrix, Euler

D2R = math.pi / 180.0
HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else ""

# ------------------------------------------------------------------ skeleton (brief section 5)
# Blender coords: x = creature's LEFT, -y = front, z = up.  Roblox = (-x, z, y) with Z-forward/Y-up FBX export.
BONES = [
    ("Root", None, (0.0, 0.0, 0.0)),
    ("Hips", "Root", (0.0, 0.0, 3.2)),
    ("Spine", "Hips", (0.0, 0.0, 3.9)),
    ("Neck", "Spine", (0.0, -0.9, 5.1)),
    ("Head", "Neck", (0.0, -1.0, 6.2)),
    ("Mouth", "Head", (0.0, -1.9, 6.55)),
    ("LeftArm", "Spine", (1.6, -0.1, 5.0)),
    ("RightArm", "Spine", (-1.6, -0.1, 5.0)),
    ("LeftLeg", "Hips", (0.8, 0.3, 2.4)),
    ("RightLeg", "Hips", (-0.8, 0.3, 2.4)),
    ("Tail", "Hips", (0.0, 2.0, 3.4)),
]
BONE_LEN = 0.4


# ------------------------------------------------------------------ atlas / UV helpers
class Atlas:
    def __init__(self, layout):
        self.L = layout
        self.S = float(layout["size"])
        self.idx = {n: i for i, n in enumerate(layout["names"])}
        self.strip = {s["name"]: i for i, s in enumerate(layout["strips"]["list"])}

    def px(self, x, y):
        """pixel (top-left origin) -> UV"""
        return (x / self.S, 1.0 - y / self.S)

    def swatch(self, name):
        sw = self.L["swatch"]
        i = self.idx[name]
        cx = sw["x"] + (i % sw["cols"]) * sw["cell"] + sw["cell"] / 2.0
        cy = sw["y"] + (i // sw["cols"]) * sw["cell"] + sw["cell"] / 2.0
        return self.px(cx, cy)

    def grad(self, name, f):
        st = self.L["strips"]
        k = self.strip[name]
        f = min(1.0, max(0.0, f))
        x = st["x"] + k * st["w"] + st["w"] / 2.0
        m = st["margin"]
        y = st["y"] + st["h"] - 1 - m - f * (st["h"] - 1 - 2 * m)
        return self.px(x, y + 0.5)

    def region(self, key, u, v):
        """u, v in 0..1 inside a named rect (v = 1 at the top of the rect)"""
        r = self.L[key]
        u = min(0.995, max(0.005, u))
        v = min(0.995, max(0.005, v))
        return self.px(r["x"] + u * r["w"], r["y"] + (1.0 - v) * r["h"])


def paint_uvs(me, atlas, paint):
    """Assign UVs on a mesh in its LOCAL coordinates. paint = (kind, *args)."""
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    kind = paint[0]
    co = [v.co.copy() for v in me.vertices]
    zs = [c.z for c in co] or [0.0]
    zmin, zmax = min(zs), max(zs)
    for p in me.polygons:
        n = p.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in p.loop_indices:
            c = co[me.loops[li].vertex_index]
            if kind == "solid":
                t = atlas.swatch(paint[1])
            elif kind == "vgrad":
                t = atlas.grad(paint[1], (c.z - zmin) / max(1e-6, zmax - zmin))
            elif kind == "stripes":  # box projection, same studs-per-pixel on every face
                sx, sy, sz = paint[1]
                if ax == 2:
                    t = atlas.region("stripes", (c.x + sx / 2) / sx, (c.y + sy / 2) / sy)
                elif ax == 0:
                    t = atlas.region("stripes", (c.z + sz / 2) / sx, (c.y + sy / 2) / sy)
                else:
                    t = atlas.region("stripes", (c.x + sx / 2) / sx, (c.z + sz / 2) / sy)
            elif kind == "slate":  # chalk text on both long sides, readable from outside
                sx, sy, sz = paint[1]
                if ax == 0 and abs(n.x) > 0.7:
                    u = (c.y + sy / 2) / sy if n.x > 0 else (sy / 2 - c.y) / sy
                    t = atlas.region("slate", u, (c.z + sz / 2) / sz)
                else:
                    t = atlas.swatch("SLATE")
            elif kind == "disc":  # planar projection along local Y (eye) or local Z (medallion)
                R, mirror, plane = paint[1], paint[2], paint[3]
                a = c.x / (2 * R)
                b = (c.z if plane == "xz" else c.y) / (2 * R)
                u = 0.5 - a if mirror else 0.5 + a
                t = atlas.region(paint[4], u, 0.5 + b)
            else:
                raise ValueError(kind)
            uv.data[li].uv = t


# ------------------------------------------------------------------ geometry
def bm_box(size):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    return bm


def bm_ball(r, seg, rings):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * r[0], v.co.y * r[1], v.co.z * r[2]))
    return bm


def bm_cyl(r1, r2, depth, seg):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r1, radius2=r2, depth=depth)
    return bm


def bm_tube(pts, radius, sides=4):
    """Square-ish tube along a polyline (world points), no caps needed (ends are hidden)."""
    pts = [Vector(p) for p in pts]
    bm = bmesh.new()
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        u = d.orthogonal().normalized()
        w = d.cross(u).normalized()
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides + math.pi / sides
            ring.append(bm.verts.new(p + (u * math.cos(a) + w * math.sin(a)) * radius))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def M(loc, rot=(0, 0, 0)):
    return Matrix.Translation(Vector(loc)) @ Euler(tuple(r * D2R for r in rot)).to_matrix().to_4x4()


class Builder:
    def __init__(self, scene, coll, atlas, prefix="PG_"):
        self.sc = scene
        self.coll = coll
        self.atlas = atlas
        self.prefix = prefix
        self.parts = []

    def part(self, name, bone, bm, paint, W, bevel=None, smooth=True):
        """bevel = (width, segments, 'NONE' | 'ANGLE'). Applies the bevel, paints UVs in local space,
        bakes W into the vertices and returns a rigidly weighted object."""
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
                md.angle_limit = 50 * D2R  # caps only: side edges of 8+ sided cylinders stay smooth
            try:
                md.harden_normals = True
            except Exception:
                pass
        if bpy.context.scene == self.sc:
            dg = bpy.context.evaluated_depsgraph_get()
        else:  # building into a scene that is not shown in the window
            dg = self.sc.view_layers[0].depsgraph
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

    # convenience wrappers
    def box(self, name, bone, size, loc, paint, rot=(0, 0, 0), bevel=0.1, segs=2):
        bw = min(bevel, min(size) * 0.48)
        return self.part(name, bone, bm_box(size), paint, M(loc, rot), bevel=(bw, segs, "NONE") if bw > 0.002 else None)

    def ball(self, name, bone, r, loc, paint, rot=(0, 0, 0), seg=12, rings=8):
        return self.part(name, bone, bm_ball(r, seg, rings), paint, M(loc, rot))

    def cyl(self, name, bone, r1, depth, loc, paint, rot=(0, 0, 0), r2=None, seg=12, bevel=0.05, segs=1):
        b = (min(bevel, r1 * 0.45, depth * 0.45), segs, "ANGLE") if bevel > 0 else None
        return self.part(name, bone, bm_cyl(r1, r1 if r2 is None else r2, depth, seg), paint, M(loc, rot), bevel=b)


# ------------------------------------------------------------------ the pelican, group by group
FEATHER = ("solid", "FEATHER")
ORANGE = ("solid", "ORANGE")
BLACK = ("solid", "BLACK")

GROUPS = ["legs", "body", "wings", "tail", "head", "face", "beak", "props"]


def build_group(b, g):
    if g == "legs":
        for s, n in ((1, "Left"), (-1, "Right")):
            leg = n + "Leg"
            b.cyl("leg" + n, leg, 0.25, 2.3, (0.8 * s, 0.3, 1.35), ORANGE, seg=8, bevel=0.06)
            b.box("foot" + n, leg, (1.1, 1.35, 0.3), (0.8 * s, 0.1, 0.15), ORANGE, bevel=0.12, segs=2)
            for k in (-1, 0, 1):
                b.ball("toe%s%d" % (n, k + 2), leg, (0.2, 0.26, 0.15), (0.8 * s + k * 0.36, -0.6, 0.16), ORANGE, seg=8, rings=4)
    elif g == "body":
        b.box("belly", "Hips", (3.2, 3.0, 2.5), (0, 0.1, 3.2), ("vgrad", "BODY"), bevel=1.0, segs=3)
        b.ball("bellyplate", "Hips", (1.05, 0.22, 1.1), (0, -1.33, 3.3), ("solid", "CHEST"), seg=12, rings=6)
        b.box("chest", "Spine", (2.6, 2.45, 1.7), (0, -0.1, 4.55), FEATHER, bevel=0.75, segs=3)
        b.box("neck", "Neck", (1.25, 1.25, 1.4), (0, -0.75, 5.45), FEATHER, bevel=0.42, segs=2)
    elif g == "wings":
        for s, n in ((1, "Left"), (-1, "Right")):
            arm = n + "Arm"
            b.box("wing" + n, arm, (0.46, 2.25, 2.35), (1.8 * s, 0.15, 3.9), ("vgrad", "WING"), rot=(0, -6 * s, 0), bevel=0.22, segs=2)
            for k, (fy, fz, frx) in enumerate(((0.0, 2.72, 6), (0.5, 2.62, 14), (1.0, 2.52, 22))):
                b.box("prim%s%d" % (n, k), arm, (0.42, 0.58, 1.05), (1.85 * s, fy, fz), ("vgrad", "PRIM"),
                      rot=(frx, -6 * s, 0), bevel=0.18, segs=2)
    elif g == "tail":
        # three tail feathers fanned out, pointing back and up, black tips like the wing primaries
        d = Vector((0.0, math.cos(32 * D2R), math.sin(32 * D2R)))
        for k, (x0, yaw) in enumerate(((0.34, -26), (0.0, 0), (-0.34, 26))):  # +X feather fans to +X
            dk = Matrix.Rotation(yaw * D2R, 3, "Z") @ d
            ctr = Vector((x0, 1.38, 3.7)) + dk * 0.7
            b.box("tail%d" % k, "Tail", (0.6, 0.26, 1.4), tuple(ctr), ("vgrad", "PRIM"), rot=(122, 0, yaw), bevel=0.11, segs=2)
    elif g == "head":
        b.box("head", "Head", (2.5, 2.4, 2.35), (0, -0.85, 6.65), FEATHER, bevel=0.62, segs=3)
    elif g == "face":
        for s, n in ((1, "Left"), (-1, "Right")):
            b.ball("patch" + n, "Head", (0.62, 0.2, 0.62), (0.66 * s, -1.99, 7.08), ("solid", "PATCH"), seg=12, rings=6)
            r = 0.46
            b.ball("eye" + n, "Head", (r, 0.25, r), (0.66 * s, -2.07, 7.08), ("disc", r, s < 0, "xz", "eye"), seg=14, rings=9)
            b.box("brow" + n, "Head", (0.92, 0.5, 0.2), (0.66 * s, -2.08, 7.66), BLACK, rot=(0, -20 * s, 0), bevel=0.08, segs=1)
    elif g == "beak":
        b.box("slate", "Head", (1.72, 3.55, 1.32), (0, -3.62, 5.72), ("slate", (1.72, 3.55, 1.32)), bevel=0.08, segs=1)
        b.box("clapper", "Mouth", (1.8, 3.6, 0.46), (0, -3.65, 6.63), ("stripes", (1.8, 3.6, 0.46)), bevel=0.06, segs=1)
        b.box("hook", "Mouth", (0.62, 0.5, 0.72), (0, -5.42, 6.32), ORANGE, bevel=0.14, segs=2)
    elif g == "props":
        b.cyl("beret", "Head", 1.25, 0.38, (0.2, -0.85, 7.97), ("solid", "BERET"), rot=(-6, -13, 0), r2=1.18, seg=16, bevel=0.15, segs=2)
        b.cyl("beretstem", "Head", 0.1, 0.3, (0.25, -0.85, 8.19), ("solid", "BERET_DARK"), rot=(-6, -13, 0), seg=6, bevel=0.03)
        b.cyl("medal", "Spine", 0.55, 0.14, (0, -1.5, 4.45), ("disc", 0.55, False, "xy", "medal"), rot=(90, 0, 0), seg=14, bevel=0.03)
        chain = [(0.66, -0.95, 5.3), (0.5, -1.35, 5.12), (0.25, -1.5, 5.03), (0.0, -1.54, 5.0),
                 (-0.25, -1.5, 5.03), (-0.5, -1.35, 5.12), (-0.66, -0.95, 5.3)]
        b.part("chain", "Spine", bm_tube(chain, 0.045, sides=4), ("solid", "GOLD"), Matrix.Identity(4), smooth=True)
    else:
        raise ValueError(g)


# ------------------------------------------------------------------ material, join, rig
def make_material(atlas_png, name="Pellicano_Atlas"):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    try:
        mat.use_nodes = True
    except Exception:
        pass
    nt = mat.node_tree
    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        nt.links.new(bsdf.outputs[0], out.inputs[0])
    tex = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None) or nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(atlas_png, check_existing=True)
    tex.interpolation = "Linear"
    tex.location = (-420, 260)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.6
    for key in ("Specular IOR Level", "Specular"):
        if key in bsdf.inputs:
            bsdf.inputs[key].default_value = 0.35
            break
    return mat


def join_parts(parts, name="Pellicano"):
    base = parts[0]
    with bpy.context.temp_override(active_object=base, object=base, selected_objects=parts, selected_editable_objects=parts):
        bpy.ops.object.join()
    base.name = name
    base.data.name = name + "_Mesh"
    return base


def make_rig(scene, coll, name="Pellicano_Rig"):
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
        eb.roll = math.pi  # bone frame = identity in Roblox space after the Z-forward / Y-up export
        eb.use_connect = False
        if parent:
            eb.parent = ebs[parent]
        ebs[bname] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    arm.display_type = "STICK"
    rig.show_in_front = True
    return rig


def skin(body, rig):
    body.parent = rig
    body.matrix_parent_inverse = Matrix.Identity(4)
    md = body.modifiers.new("Armature", "ARMATURE")
    md.object = rig
    md.use_vertex_groups = True


def stats(body):
    me = body.data
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    xs = [v.co.x for v in me.vertices]
    ys = [v.co.y for v in me.vertices]
    zs = [v.co.z for v in me.vertices]
    groups = {}
    for v in me.vertices:
        if len(v.groups) != 1:
            groups["_bad"] = groups.get("_bad", 0) + 1
        for g in v.groups:
            nm = body.vertex_groups[g.group].name
            groups[nm] = groups.get(nm, 0) + 1
    return {
        "tris": tris, "verts": len(me.vertices), "faces": len(me.polygons),
        "height": round(max(zs) - min(zs), 3), "floor": round(min(zs), 3),
        "width": round(max(xs) - min(xs), 3), "length": round(max(ys) - min(ys), 3),
        "front_y": round(min(ys), 3), "back_y": round(max(ys), 3),
        "materials": len(me.materials), "uv_layers": [u.name for u in me.uv_layers], "groups": groups,
    }


# ------------------------------------------------------------------ scene setup
def new_scene(name, live):
    if live:
        sc = bpy.data.scenes.new(name)
        if bpy.context.window is not None:
            bpy.context.window.scene = sc
    else:
        sc = bpy.context.scene
        for o in list(sc.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        sc.name = name
    sc.unit_settings.system = "NONE"
    coll = bpy.data.collections.new("Pellicano_v01")
    sc.collection.children.link(coll)
    return sc, coll


def load_atlas(layout_path):
    with open(layout_path, encoding="utf-8-sig") as f:
        return Atlas(json.load(f))


def build_all(sc, coll, atlas, atlas_png, groups=GROUPS):
    b = Builder(sc, coll, atlas)
    for g in groups:
        build_group(b, g)
    mat = make_material(atlas_png)
    body = join_parts(b.parts)
    body.data.materials.clear()
    body.data.materials.append(mat)
    rig = make_rig(sc, coll)
    skin(body, rig)
    return body, rig


def export_fbx(body, rig, path):
    vl = bpy.context.view_layer
    for o in vl.objects:
        o.select_set(False)
    body.select_set(True)
    rig.select_set(True)
    vl.objects.active = rig
    bpy.ops.export_scene.fbx(
        filepath=path, use_selection=True, object_types={"ARMATURE", "MESH"},
        global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="Z", axis_up="Y", bake_space_transform=False,
        use_mesh_modifiers=True, mesh_smooth_type="FACE", use_tspace=False,
        add_leaf_bones=False, primary_bone_axis="Y", secondary_bone_axis="X",
        use_armature_deform_only=False, armature_nodetype="NULL",
        bake_anim=False, path_mode="COPY", embed_textures=True)


# ------------------------------------------------------------------ preview renders (headless only)
def setup_render(sc, res, samples):
    sc.render.engine = "CYCLES"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "OPTIX"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == "OPTIX"
        sc.cycles.device = "GPU"
    except Exception:
        pass
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.resolution_x = res
    sc.render.resolution_y = res
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "AgX"
    for look in ("AgX - Punchy", "Punchy"):
        try:
            sc.view_settings.look = look
            break
        except Exception:
            continue
    w = bpy.data.worlds.new("PreviewWorld")
    sc.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.62, 0.68, 0.82, 1.0)
    bg.inputs["Strength"].default_value = 0.55

    def light(name, loc, energy, size):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy = energy
        ld.shape = "DISK"
        ld.size = size
        ob = bpy.data.objects.new(name, ld)
        sc.collection.objects.link(ob)
        ob.location = loc
        d = (Vector((0, -1.0, 4.0)) - Vector(loc)).normalized()
        ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()

    light("Key", (-9, -12, 14), 5200, 8)
    light("Fill", (12, -8, 6), 1600, 10)
    light("Rim", (4, 14, 12), 2600, 6)
    me = bpy.data.meshes.new("floor")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=200)
    bm.to_mesh(me)
    bm.free()
    fl = bpy.data.objects.new("ShadowCatcher", me)
    sc.collection.objects.link(fl)
    fl.is_shadow_catcher = True


def render_views(sc, out, tag, res, samples, views):
    setup_render(sc, res, samples)
    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = 85
    cam = bpy.data.objects.new("PreviewCam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    target = Vector((0.0, -1.3, 4.15))
    files = []
    for vname, d, dist in views:
        d = Vector(d).normalized()
        cam.location = target + d * dist
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        fp = os.path.join(out, "Pellicano_%s_%s.png" % (tag, vname))
        sc.render.filepath = fp
        bpy.ops.render.render(write_still=True)
        files.append(fp)
    return files


# ------------------------------------------------------------------ live (MCP) entry points
def build_live(groups, atlas_png, layout_path, scene_name="Pellicano game-ready v01"):
    """Run inside an open Blender. First call creates the scene; later calls add groups to it."""
    atlas = load_atlas(layout_path)
    sc = bpy.data.scenes.get(scene_name)
    if sc is None:
        sc, coll = new_scene(scene_name, live=True)
    else:
        if bpy.context.window is not None and bpy.context.window.scene != sc:
            bpy.context.window.scene = sc
        coll = bpy.data.collections.get("Pellicano_v01")
        if coll is None:
            sc.unit_settings.system = "NONE"
            coll = bpy.data.collections.new("Pellicano_v01")
            sc.collection.children.link(coll)
    b = Builder(sc, coll, atlas)
    for g in groups:
        build_group(b, g)
    mat = make_material(atlas_png)
    for ob in b.parts:
        ob.data.materials.clear()
        ob.data.materials.append(mat)
    return [o.name for o in b.parts]


def finish_live(scene_name="Pellicano game-ready v01"):
    """Join the live parts into one mesh, add the skeleton and skin it (same as the headless build)."""
    sc = bpy.data.scenes[scene_name]
    coll = bpy.data.collections["Pellicano_v01"]
    parts = [o for o in coll.objects if o.type == "MESH" and o.name.startswith("PG_")]
    order = {g: i for i, g in enumerate(["PG_belly"])}
    parts.sort(key=lambda o: order.get(o.name, 1))
    mat = parts[0].data.materials[0] if parts[0].data.materials else None
    body = join_parts(parts)
    if mat:
        body.data.materials.clear()
        body.data.materials.append(mat)
    rig = make_rig(sc, coll)
    skin(body, rig)
    return stats(body)


# ------------------------------------------------------------------ headless main
def main():
    job = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
    out = job["out"]
    os.makedirs(out, exist_ok=True)
    ver = job.get("version", "v01")
    log = open(os.path.join(out, "_log_gameready_%s.txt" % ver), "w", encoding="utf-8", buffering=1)
    t0 = time.time()
    try:
        sc, coll = new_scene("Pellicano_%s" % ver, live=False)
        atlas = load_atlas(job["layout"])
        body, rig = build_all(sc, coll, atlas, job["atlas"])
        st = stats(body)
        st["bones"] = [bn.name for bn in rig.data.bones]
        st["bone_heads"] = {bn.name: [round(c, 3) for c in bn.head_local] for bn in rig.data.bones}
        json.dump(st, open(os.path.join(out, "stats_%s.json" % ver), "w"), indent=1)
        log.write("stats %s\n" % json.dumps(st))
        if job.get("export", True):
            fbx = os.path.join(out, "Creature_Pellicano_%s.fbx" % ver)
            export_fbx(body, rig, fbx)
            log.write("fbx %s %d bytes\n" % (fbx, os.path.getsize(fbx)))
        blend = os.path.join(out, "Pellicano_%s.blend" % ver)
        if os.path.exists(blend):
            raise RuntimeError("refusing to overwrite " + blend)
        bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
        log.write("blend %s\n" % blend)
        if job.get("render", True):
            views = [("34", (0.95, -0.8, 0.3), 30.0), ("front", (0.0, -1.0, 0.12), 30.0),
                     ("side", (1.0, 0.0, 0.1), 32.0), ("back34", (-0.8, 0.9, 0.35), 30.0)]
            files = render_views(sc, out, ver, job.get("res", 1000), job.get("samples", 64), views)
            log.write("renders %s\n" % files)
        log.write("done in %.1f s\n" % (time.time() - t0))
    except Exception:
        import traceback
        log.write(traceback.format_exc())
        raise


if __name__ == "__main__" and bpy.app.background:
    main()
