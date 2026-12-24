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
# [{name, kind, loc, energy, size, color}], optional hide_pel, buckets
# [{loc, scale, rot, seed}], kernels [[x, y, z], ...], kernel_size.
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
from mathutils import Vector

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


def flat(name, hex_colour, rough=0.5):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*srgb(hex_colour), 1)
    p.inputs["Roughness"].default_value = rough
    return m


RED = flat("Red", "#E0243A", 0.45)
WHITE = flat("White", "#FBF6EA", 0.5)
POPCORN = [flat("Pop1", "#FFF4D6", 0.7), flat("Pop2", "#FFE08A", 0.7), flat("Pop3", "#FFF9EC", 0.7)]

props = []


def kernel(centre, rnd, parent=None, size=1.0):
    m = POPCORN[rnd.randrange(len(POPCORN))]
    for _ in range(3):
        radius = rnd.uniform(0.2, 0.33) * size
        offset = Vector((rnd.uniform(-0.18, 0.18), rnd.uniform(-0.18, 0.18), rnd.uniform(-0.12, 0.12))) * size
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=radius, location=Vector(centre) + offset)
        s = bpy.context.active_object
        s.data.materials.append(m)
        s.data.polygons.foreach_set("use_smooth", [True] * len(s.data.polygons))
        if parent is not None:
            s.parent = parent
        props.append(s)


def bucket(loc, scale=1.0, rot_z=0.0, seed=3, n_pop=110):
    rnd = random.Random(seed)
    bm = bmesh.new()
    segs, h, r0, r1 = 16, 3.2, 1.35, 1.9
    bottom = [bm.verts.new((r0 * math.cos(2 * math.pi * i / segs), r0 * math.sin(2 * math.pi * i / segs), 0)) for i in range(segs)]
    top = [bm.verts.new((r1 * math.cos(2 * math.pi * i / segs), r1 * math.sin(2 * math.pi * i / segs), h)) for i in range(segs)]
    for i in range(segs):
        face = bm.faces.new((bottom[i], bottom[(i + 1) % segs], top[(i + 1) % segs], top[i]))
        face.material_index = i % 2  # red and white stripes
    bm.faces.new(list(reversed(bottom))).material_index = 1
    me = bpy.data.meshes.new("Bucket")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(RED)
    me.materials.append(WHITE)
    ob = bpy.data.objects.new("Bucket", me)
    scene.collection.objects.link(ob)
    props.append(ob)
    bpy.ops.mesh.primitive_torus_add(major_radius=r1, minor_radius=0.13, major_segments=32, minor_segments=8, location=(0, 0, h))
    rim = bpy.context.active_object
    rim.data.materials.append(WHITE)
    rim.parent = ob
    props.append(rim)
    for _ in range(n_pop):
        a = rnd.uniform(0, 2 * math.pi)
        rr = r1 * math.sqrt(rnd.uniform(0, 1)) * 0.95
        dome = math.sqrt(max(0.0, 1 - (rr / (r1 * 1.05)) ** 2))
        z = h + 0.15 + 1.25 * dome * rnd.uniform(0.55, 1.0)
        kernel((rr * math.cos(a), rr * math.sin(a), z), rnd, parent=ob)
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
    for bone, rot in shot.get("pose", {}).items():
        rig.pose.bones[bone].rotation_euler = tuple(math.radians(v) for v in rot)
    bpy.context.view_layer.update()
    for b in shot.get("buckets", []):
        bucket(b["loc"], b.get("scale", 1.0), math.radians(b.get("rot", 0)), b.get("seed", 3))
    rnd = random.Random(7)
    for p in shot.get("kernels", []):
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
