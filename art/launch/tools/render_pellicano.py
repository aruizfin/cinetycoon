# Renders the game-ready Ciak Ciak Pellicano (the same FBX and texture the game
# loads, D-046/D-066) and the launch art props (a popcorn bucket, kernels) with
# Blender's Cycles on a transparent background, for the icon and thumbnails.
#
# Run with Blender's Python module (pip install bpy==5.3.1 on Python 3.13) or
# with Blender itself:
#   python render_pellicano.py -- <Creature_Pellicano_v01.fbx> <shots.json> <outdir>
#   blender -b -P render_pellicano.py -- <fbx> <shots.json> <outdir>
# The FBX and its atlas stay out of Git (D-046): they are in the art drive and
# in the project files (Pellicano_v01_art.zip). Keep the atlas PNG next to the
# FBX so the importer finds it.
#
# A shot (see ../shots/*.json): name, res [w, h], samples, cam [x, y, z],
# target [x, y, z], lens (mm), pose {bone: [x, y, z] degrees}, lights
# [{name, kind, loc, energy, size, color}], optional world [r, g, b, 1] and
# world_strength (the light all round), move {bone: [x, y, z] studs} (a wing
# raised past 100 degrees leaves a thin strip at the shoulder: move it in),
# hide_bones [bone, ...] (parts shrunk away, such as the legs in a portrait),
# hide_pel, buckets
# [{loc, scale, rot, seed, mix {style: weight}, star (true or the degrees it
# faces)}], kernels [[x, y, z] or
# {at: [x, y, z], style, seed}, ...], kernel_size.
# Popcorn is modelled, not drawn: each piece is 4 to 7 crinkled puffs around
# a brown hull, in cream, butter, caramel or candy pink (POP_STYLES), with a
# soft, slightly see-through skin (subsurface) and toasted patches.
# Bones: Mouth +X opens the clapper (the snap); LeftArm Z -60 / RightArm Z +60
# lift the wings; Head Z turns the face toward a camera on the bird's left.
# The bird faces -Y; a camera at +X, -Y sees the beak pointing left.
import json
import math
import os
import random
import sys
import time

import bpy  # first: bmesh and mathutils come with it
import bmesh
from mathutils import Euler, Vector, noise

args = sys.argv[sys.argv.index("--") + 1:]
fbx, shots_path, outdir = args[0], args[1], args[2]
with open(shots_path) as f:
    shots = json.load(f)
os.makedirs(outdir, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=fbx)
mesh = bpy.data.objects["Pellicano"]
rig = bpy.data.objects["Pellicano_Rig"]

# Roblox draws the colour texture only: drop the importer's normal map.
mat = bpy.data.materials["Pellicano_Atlas"]
nt = mat.node_tree
bsdf = nt.nodes["Principled BSDF"]
for link in list(nt.links):
    if link.to_node == bsdf and link.to_socket.name == "Normal":
        nt.links.remove(link)
for node in list(nt.nodes):
    if node.type == "NORMAL_MAP" or (node.type == "TEX_IMAGE" and node.name != "Image Texture"):
        nt.nodes.remove(node)
bsdf.inputs["Roughness"].default_value = 0.5

scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
world = bpy.data.worlds.new("World")
scene.world = world
world.use_nodes = True
background = world.node_tree.nodes["Background"]


def srgb(hex_colour):
    h = hex_colour.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def principled(m):
    return m.node_tree.nodes["Principled BSDF"]


def set_input(p, name, value):
    if name in p.inputs:
        p.inputs[name].default_value = value


def flat(name, hex_colour, rough=0.5, coat=0.0, metallic=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = principled(m)
    p.inputs["Base Color"].default_value = (*srgb(hex_colour), 1)
    p.inputs["Roughness"].default_value = rough
    set_input(p, "Metallic", metallic)
    set_input(p, "Coat Weight", coat)
    set_input(p, "Coat Roughness", 0.15)
    return m


# Popcorn colours: base, toasted patches, roughness, subsurface, glaze (coat).
POP_STYLES = {
    "cream": ("#FFF6E3", "#EFCB86", 0.55, 0.35, 0.0),
    "butter": ("#FFE07A", "#EFA43A", 0.45, 0.30, 0.15),
    "caramel": ("#F4A73E", "#B55A14", 0.22, 0.12, 0.85),
    "pink": ("#FFA6D0", "#EE5E9E", 0.30, 0.20, 0.60),
}
DEFAULT_MIX = {"cream": 0.55, "butter": 0.25, "caramel": 0.12, "pink": 0.08}


def popcorn_material(name, base, toast, rough, sss, coat):
    m = flat(name, base, rough, coat)
    nt = m.node_tree
    p = principled(m)
    set_input(p, "Subsurface Weight", sss)
    set_input(p, "Subsurface Radius", (1.0, 0.75, 0.45))
    set_input(p, "Subsurface Scale", 0.08)
    coord = nt.nodes.new("ShaderNodeTexCoord")
    # toasted patches: a large, soft noise between the base and toasted colours
    patches = nt.nodes.new("ShaderNodeTexNoise")
    patches.inputs["Scale"].default_value = 2.2
    patches.inputs["Detail"].default_value = 2.0
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.48
    ramp.color_ramp.elements[0].color = (*srgb(base), 1)
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = (*srgb(toast), 1)
    nt.links.new(coord.outputs["Object"], patches.inputs["Vector"])
    nt.links.new(patches.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], p.inputs["Base Color"])
    # crinkles: a fine noise as a bump
    fine = nt.nodes.new("ShaderNodeTexNoise")
    fine.inputs["Scale"].default_value = 11.0
    fine.inputs["Detail"].default_value = 6.0
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.35
    bump.inputs["Distance"].default_value = 0.04
    nt.links.new(coord.outputs["Object"], fine.inputs["Vector"])
    nt.links.new(fine.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], p.inputs["Normal"])
    return m


RED = flat("Red", "#E0243A", 0.35, coat=0.35)
WHITE = flat("White", "#FBF6EA", 0.4, coat=0.35)
GOLD = flat("Gold", "#FFC93C", 0.25, metallic=0.85)
HULL = flat("Hull", "#7A3E14", 0.35, coat=0.4)
POPCORN = {k: popcorn_material("Pop_" + k, *v) for k, v in POP_STYLES.items()}

props = []


def pick_style(rnd, mix):
    total = sum(mix.values())
    x = rnd.uniform(0, total)
    for k, w in mix.items():
        x -= w
        if x <= 0:
            return k
    return next(iter(mix))


def kernel(centre, rnd, parent=None, size=1.0, style=None, mix=None):
    """One piece of popped corn: 4 to 7 crinkled puffs bursting out of a
    small brown hull, about `size` studs across."""
    style = style or pick_style(rnd, mix or DEFAULT_MIX)
    bm = bmesh.new()
    lobes = rnd.randint(5, 8)
    for i in range(lobes):
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1) + 0.35)).normalized()
        c = d * rnd.uniform(0.14, 0.30) * size
        r = rnd.uniform(0.18, 0.30) * size
        # (bmesh hands out new Python objects for the same vertex, so keep
        # the lists the operator returns instead of comparing sets)
        verts = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r)["verts"]
        squash = Vector((rnd.uniform(0.8, 1.2), rnd.uniform(0.8, 1.2), rnd.uniform(0.7, 1.05)))
        seed = Vector((rnd.uniform(0, 99), rnd.uniform(0, 99), rnd.uniform(0, 99)))
        for v in verts:
            n = v.co.normalized()
            k = noise.noise(n * 2.3 + seed) * 0.14 + noise.noise(n * 5.5 + seed) * 0.05
            q = n * r * (1 + k)
            v.co = Vector((q.x * squash.x, q.y * squash.y, q.z * squash.z)) + c
    if rnd.random() < 0.7:  # the hull, under the puffs
        verts = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.13 * size)["verts"]
        for v in verts:
            v.co = Vector((v.co.x * 1.0, v.co.y * 0.8, v.co.z * 0.38 - 0.17 * size))
        for v in verts:
            for f in v.link_faces:
                f.material_index = 1
    me = bpy.data.meshes.new("Popcorn")
    bm.to_mesh(me)
    bm.free()
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.materials.append(POPCORN[style])
    me.materials.append(HULL)
    ob = bpy.data.objects.new("Popcorn", me)
    scene.collection.objects.link(ob)
    ob.location = centre
    ob.rotation_euler = Euler((rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6), rnd.uniform(0, 2 * math.pi)))
    if parent is not None:
        ob.parent = parent
    props.append(ob)
    return ob


def frustum(name, r0, r1, z0, z1, segs, material, flute=0.0, stripes=0, materials=None):
    """A tapered tube from z0 (radius r0) to z1 (radius r1); with stripes,
    faces alternate between materials and each stripe bulges a little
    (flute), like a paper bucket's pleats."""
    bm = bmesh.new()
    rings = []
    for z, r in ((z0, r0), (z1, r1)):
        ring = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            f = 1 + flute * math.cos(a * stripes) if stripes else 1
            ring.append(bm.verts.new((r * f * math.cos(a), r * f * math.sin(a), z)))
        rings.append(ring)
    per = segs // stripes if stripes else segs
    for i in range(segs):
        face = bm.faces.new((rings[0][i], rings[0][(i + 1) % segs], rings[1][(i + 1) % segs], rings[1][i]))
        # a stripe runs from one bulge's trough to the next: shift by half a stripe
        face.material_index = ((i + per // 2) // per) % 2 if stripes else 0
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    for m in materials or [material]:
        me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    props.append(ob)
    return ob


def star_emblem(parent, radius, z, angle, r_at, tilt):
    """A gold five-pointed star on the bucket's side, facing out at `angle`,
    leaning back by `tilt` like the bucket's wall."""
    bm = bmesh.new()
    pts = []
    for i in range(10):
        a = math.pi / 2 + math.pi * i / 5
        rr = radius if i % 2 == 0 else radius * 0.45
        pts.append((rr * math.cos(a), rr * math.sin(a)))
    front = [bm.verts.new((x, 0.0, y)) for x, y in pts]
    back = [bm.verts.new((x, 0.08, y)) for x, y in pts]
    bm.faces.new(list(reversed(front)))
    bm.faces.new(back)
    for i in range(10):
        bm.faces.new((front[i], front[(i + 1) % 10], back[(i + 1) % 10], back[i]))
    me = bpy.data.meshes.new("Star")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(GOLD)
    ob = bpy.data.objects.new("Star", me)
    scene.collection.objects.link(ob)
    ob.parent = parent
    ob.location = (r_at * math.cos(angle), r_at * math.sin(angle), z)
    ob.rotation_euler = (tilt, 0, angle + math.pi / 2)
    props.append(ob)


def bucket(loc, scale=1.0, rot_z=0.0, seed=3, mix=None, star=False):
    rnd = random.Random(seed)
    h, r0, r1 = 3.2, 1.35, 1.9
    ob = frustum("Bucket", r0, r1, 0, h, 96, None, flute=0.012, stripes=12, materials=[RED, WHITE])
    bottom = frustum("BucketBase", r0 * 0.98, r0 * 0.98, 0, 0.01, 48, WHITE)
    bottom.parent = ob
    for z0, z1 in ((0.0, 0.26), (h - 0.42, h - 0.1)):  # gold bands
        t0, t1 = z0 / h, z1 / h
        band = frustum("Band", (r0 + (r1 - r0) * t0) * 1.016, (r0 + (r1 - r0) * t1) * 1.016, z0, z1, 96, GOLD)
        band.parent = ob
    bpy.ops.mesh.primitive_torus_add(major_radius=r1 * 1.01, minor_radius=0.14, major_segments=64, minor_segments=12, location=(0, 0, h))
    rim = bpy.context.active_object
    rim.data.materials.append(WHITE)
    rim.data.polygons.foreach_set("use_smooth", [True] * len(rim.data.polygons))
    rim.parent = ob
    props.append(rim)
    if star:
        # star: the world direction (degrees) it faces, toward the camera
        a = math.radians(-62 if star is True else star) - rot_z
        z = h * 0.47
        star_emblem(ob, 0.62, z, a, (r0 + (r1 - r0) * z / h) * 1.018, math.atan((r1 - r0) / h))
    # Under the pieces, a crinkled cream dome fills the bucket, so the gaps
    # between pieces show popcorn, not the bucket's inside.
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=1.0, location=(0, 0, h - 0.1))
    fill = bpy.context.active_object
    fill.scale = (r1 * 0.93, r1 * 0.93, 1.4)  # inside the wall all the way down
    fill.data.materials.append(POPCORN["cream"])
    fill.data.polygons.foreach_set("use_smooth", [True] * len(fill.data.polygons))
    fill.parent = ob
    props.append(fill)
    # The heap: pieces on a dome over the rim, none closer than about their size.
    placed = []
    size = 0.95
    for attempt in range(4000):
        a = rnd.uniform(0, 2 * math.pi)
        rr = r1 * math.sqrt(rnd.uniform(0, 1)) * 1.02
        dome = math.sqrt(max(0.0, 1 - (rr / (r1 * 1.12)) ** 2))
        z = h - 0.05 + 1.5 * dome * rnd.uniform(0.6, 1.0)
        p = Vector((rr * math.cos(a), rr * math.sin(a), z))
        s = size * rnd.uniform(0.85, 1.15)
        if all((p - q).length > 0.3 * (s + t) for q, t in placed):
            placed.append((p, s))
        if len(placed) >= 130:
            break
    for p, s in placed:
        kernel(p, rnd, parent=ob, size=s, mix=mix)
    for k in range(16):  # a ring along the lip, a few of them spilling over
        a = 2 * math.pi * (k + rnd.uniform(-0.3, 0.3)) / 16
        rr = r1 * rnd.uniform(0.92, 1.08)
        p = Vector((rr * math.cos(a), rr * math.sin(a), h + rnd.uniform(0.0, 0.25)))
        kernel(p, rnd, parent=ob, size=size * rnd.uniform(0.85, 1.0), mix=mix)
    ob.location = loc
    ob.scale = (scale, scale, scale)
    ob.rotation_euler = (0, 0, rot_z)


def light(name, kind, loc, energy, colour, size, target):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = colour
    if kind == "AREA":
        data.size = size
    ob = bpy.data.objects.new(name, data)
    scene.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = (Vector(target) - ob.location).to_track_quat("-Z", "Y").to_euler()
    return ob


cam_data = bpy.data.cameras.new("Cam")
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
lights = []

for shot in shots:
    started = time.time()
    for ob in list(props):
        if ob.name in bpy.data.objects:
            bpy.data.objects.remove(ob, do_unlink=True)
    props.clear()
    for ob in lights:
        bpy.data.objects.remove(ob, do_unlink=True)
    lights.clear()
    mesh.hide_render = bool(shot.get("hide_pel", False))
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0, 0, 0)
        pb.location = (0, 0, 0)
        pb.scale = (1, 1, 1)
    for bone, rot in shot.get("pose", {}).items():
        rig.pose.bones[bone].rotation_euler = tuple(math.radians(v) for v in rot)
    for bone, offset in shot.get("move", {}).items():
        rig.pose.bones[bone].location = tuple(offset)
    for bone in shot.get("hide_bones", []):
        rig.pose.bones[bone].scale = (0.001, 0.001, 0.001)
    bpy.context.view_layer.update()
    for b in shot.get("buckets", []):
        bucket(b["loc"], b.get("scale", 1.0), math.radians(b.get("rot", 0)), b.get("seed", 3), b.get("mix"), b.get("star", False))
    rnd = random.Random(7)
    for p in shot.get("kernels", []):
        if isinstance(p, dict):
            kernel(p["at"], random.Random(p.get("seed", 7)), size=shot.get("kernel_size", 1.0), style=p.get("style"))
        else:
            kernel(p, rnd, size=shot.get("kernel_size", 1.0))
    scene.render.resolution_x, scene.render.resolution_y = shot["res"]
    scene.cycles.samples = shot.get("samples", 64)
    cam.location = shot["cam"]
    cam.rotation_euler = (Vector(shot["target"]) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam_data.lens = shot.get("lens", 50)
    background.inputs["Color"].default_value = shot.get("world", (0.22, 0.16, 0.32, 1))
    background.inputs["Strength"].default_value = shot.get("world_strength", 0.7)
    for spec in shot["lights"]:
        lights.append(light(spec["name"], spec["kind"], spec["loc"], spec["energy"], spec.get("color", (1, 1, 1)), spec.get("size", 4), spec.get("target", shot["target"])))
    scene.render.filepath = os.path.join(outdir, shot["name"] + ".png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", shot["name"], round(time.time() - started, 1), "s")
