# Renders the 3D pieces of the gamepass icons (D-059) with Blender's Cycles
# on a transparent background, in the look of the game icon (art/launch):
# the same red-and-white pleated popcorn bucket with gold bands and a gold
# star, gold metal, soft studio light with a cool projector rim.
#
#   python render_passes.py -- <outdir> [samples] [size]
#   blender -b -P render_passes.py -- <outdir> [samples] [size]
#
# Writes one PNG per layer (make_pass_icons.py composes them):
#   cash_bucket   the popcorn bucket heaped with gold coins, a few spilling over
#   cash_coins    three loose coins side by side (flying coins)
#   cash_2x       a chunky gold "2X" in Luckiest Guy
#   paint_palette a palette with the four Star Paint finishes (glowing Neon,
#                 crinkled gold Foil, see-through Glass, Hologram light) and a
#                 brush dipped in Neon
#   paint_star    a big gold star
# and layers.json: where each finish blob sits in the palette layer (0..1),
# for the compositor's glows.
# Needs Blender's Python module (pip install bpy==5.3.1, Python 3.13) and
# Luckiest Guy in art/icons/tools/fonts/ (gitignored, see art/icons/README.md)
# or in the folder LAUNCH_FONTS names, as for the launch art.
import json
import math
import os
import random
import sys
import time

import bpy  # first: Blender's module brings bmesh and mathutils with it
import bmesh
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Euler, Vector, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
outdir = argv[0]
SAMPLES = int(argv[1]) if len(argv) > 1 else 128
SIZE = int(argv[2]) if len(argv) > 2 else 1024
os.makedirs(outdir, exist_ok=True)
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.environ.get("LAUNCH_FONTS", os.path.join(HERE, "..", "..", "icons", "tools", "fonts"))
FONT = os.path.join(FONTS, "LuckiestGuy-Regular.ttf")

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.resolution_x = scene.render.resolution_y = SIZE
world = bpy.data.worlds.new("World")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.34, 0.24, 0.5, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0


def srgb(hex_colour):
    h = hex_colour.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def set_input(p, name, value):
    if name in p.inputs:
        p.inputs[name].default_value = value


def material(name, hex_colour, rough=0.5, metallic=0.0, coat=0.0, **extra):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*srgb(hex_colour), 1)
    p.inputs["Roughness"].default_value = rough
    set_input(p, "Metallic", metallic)
    set_input(p, "Coat Weight", coat)
    set_input(p, "Coat Roughness", 0.12)
    for key, value in extra.items():
        set_input(p, key.replace("_", " "), value)
    return m


def bump(m, scale, strength, distance=0.05, kind="NOISE", detail=4.0):
    """A bump from a noise (or Voronoi, for crinkles) on material m."""
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    coord = nt.nodes.new("ShaderNodeTexCoord")
    tex = nt.nodes.new("ShaderNodeTexVoronoi" if kind == "VORONOI" else "ShaderNodeTexNoise")
    tex.inputs["Scale"].default_value = scale
    if kind != "VORONOI":
        tex.inputs["Detail"].default_value = detail
    b = nt.nodes.new("ShaderNodeBump")
    b.inputs["Strength"].default_value = strength
    b.inputs["Distance"].default_value = distance
    nt.links.new(coord.outputs["Object"], tex.inputs["Vector"])
    nt.links.new(tex.outputs["Distance" if kind == "VORONOI" else "Fac"], b.inputs["Height"])
    nt.links.new(b.outputs["Normal"], p.inputs["Normal"])
    return m


RED = material("Red", "#E0243A", 0.35, coat=0.35)
WHITE = material("White", "#FBF6EA", 0.4, coat=0.35)
GOLD = material("Gold", "#FFC93C", 0.25, metallic=0.85, coat=0.3)
COIN = bump(material("Coin", "#FFC234", 0.22, metallic=0.9, coat=0.35), 40.0, 0.05, 0.02)
COIN_DARK = material("CoinDark", "#F0A62A", 0.3, metallic=0.9)  # the recessed face
TEXT_GOLD = material("TextGold", "#FFC93C", 0.22, metallic=0.85, coat=0.4)
WOOD = material("Wood", "#EFC583", 0.5, coat=0.1)
LACQUER = material("Lacquer", "#E0243A", 0.25, coat=0.7)
SILVER = material("Silver", "#D9DDE6", 0.2, metallic=1.0)


def wood_grain(m):
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    coord = nt.nodes.new("ShaderNodeTexCoord")
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.bands_direction = "X"
    wave.inputs["Scale"].default_value = 1.6
    wave.inputs["Distortion"].default_value = 2.5
    wave.inputs["Detail"].default_value = 1.0
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (*srgb("#F1CD93"), 1)
    ramp.color_ramp.elements[1].color = (*srgb("#E7BE7E"), 1)
    nt.links.new(coord.outputs["Object"], wave.inputs["Vector"])
    nt.links.new(wave.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], p.inputs["Base Color"])


wood_grain(WOOD)

# The four Star Paint finishes, as the game draws them (BuildCatalog finishes).
NEON = material("Neon", "#FF2E9A", 0.3, Emission_Color=(*srgb("#FF2E9A"), 1), Emission_Strength=5.0)
FOIL = bump(material("Foil", "#FFD36A", 0.16, metallic=1.0), 9.0, 0.9, 0.08, "VORONOI")
# Glass as the game draws it: half see-through, tinted, glossy (not refracting)
GLASS = material("Glass", "#B8F0FF", 0.03, Alpha=0.4, coat=1.0)


def hologram_material():
    """See-through light in cyan to violet with faint scan lines."""
    m = material("Hologram", "#7DF3FF", 0.25, Alpha=0.78)
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    coord = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.3
    ramp.color_ramp.elements[0].color = (*srgb("#1FE3FF"), 1)
    ramp.color_ramp.elements[1].position = 0.7
    ramp.color_ramp.elements[1].color = (*srgb("#B04CFF"), 1)
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "BANDS"
    wave.bands_direction = "Z"
    wave.inputs["Scale"].default_value = 26.0
    lines = nt.nodes.new("ShaderNodeMath")
    lines.operation = "MULTIPLY_ADD"
    lines.inputs[1].default_value = 1.8
    lines.inputs[2].default_value = 0.7
    nt.links.new(coord.outputs["Generated"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["X"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], p.inputs["Base Color"])
    nt.links.new(ramp.outputs["Color"], p.inputs["Emission Color"])
    nt.links.new(coord.outputs["Object"], wave.inputs["Vector"])
    nt.links.new(wave.outputs["Fac"], lines.inputs[0])
    nt.links.new(lines.outputs["Value"], p.inputs["Emission Strength"])
    return m


HOLOGRAM = hologram_material()

props = []


def link(ob):
    scene.collection.objects.link(ob)
    props.append(ob)
    return ob


def smooth(me, split=None):
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))


def edge_split(ob, angle=40):
    mod = ob.modifiers.new("Split", "EDGE_SPLIT")
    mod.split_angle = math.radians(angle)


def bevel(ob, width, segments=3, limit="ANGLE"):
    mod = ob.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = limit


def frustum(name, r0, r1, z0, z1, segs, materials, flute=0.0, stripes=0):
    """A tapered tube from z0 (radius r0) to z1 (radius r1); with stripes,
    faces alternate between the materials and each stripe bulges a little
    (flute), like a paper bucket's pleats (as in art/launch)."""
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
        face.material_index = ((i + per // 2) // per) % 2 if stripes else 0
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    smooth(me)
    for m in materials:
        me.materials.append(m)
    return link(bpy.data.objects.new(name, me))


def star_mesh(name, radius, depth, inner=0.45):
    bm = bmesh.new()
    pts = []
    for i in range(10):
        a = math.pi / 2 + math.pi * i / 5
        rr = radius if i % 2 == 0 else radius * inner
        pts.append((rr * math.cos(a), rr * math.sin(a)))
    front = [bm.verts.new((x, 0.0, y)) for x, y in pts]
    back = [bm.verts.new((x, depth, y)) for x, y in pts]
    bm.faces.new(list(reversed(front)))
    bm.faces.new(back)
    for i in range(10):
        bm.faces.new((front[i], front[(i + 1) % 10], back[(i + 1) % 10], back[i]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(GOLD)
    return link(bpy.data.objects.new(name, me))


def text_object(name, body, size, extrude, bevel_depth, mat):
    curve = bpy.data.curves.new(name, type="FONT")
    curve.body = body
    curve.font = bpy.data.fonts.load(FONT, check_existing=True)
    curve.size = size
    curve.extrude = extrude
    curve.bevel_depth = bevel_depth
    curve.bevel_resolution = 3
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.materials.append(mat)
    return link(bpy.data.objects.new(name, curve))


# --- the coin: a disc with a raised rim and a "$" on both faces ------------
COIN_R, COIN_T = 1.0, 0.17


def coin_proto():
    """A collection holding one coin; instance it with coin_at()."""
    coll = bpy.data.collections.new("CoinProto")
    bm = bmesh.new()
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=72, radius1=COIN_R, radius2=COIN_R, depth=COIN_T)
    caps = [f for f in bm.faces if len(f.verts) > 4]
    inset = bmesh.ops.inset_individual(bm, faces=caps, thickness=0.13, depth=-0.035)
    for f in caps:
        f.material_index = 1
    me = bpy.data.meshes.new("Coin")
    bm.to_mesh(me)
    bm.free()
    smooth(me)
    me.materials.append(COIN)
    me.materials.append(COIN_DARK)
    disc = bpy.data.objects.new("Coin", me)
    edge_split(disc, 35)
    bevel(disc, 0.025, 2)
    coll.objects.link(disc)
    for side in (1, -1):
        t = bpy.data.curves.new("Dollar", type="FONT")
        t.body = "$"
        t.font = bpy.data.fonts.load(FONT, check_existing=True)
        t.size = 1.25
        t.extrude = 0.03
        t.bevel_depth = 0.012
        t.bevel_resolution = 2
        t.align_x = "CENTER"
        t.align_y = "CENTER"
        t.materials.append(COIN)
        ob = bpy.data.objects.new("Dollar", t)
        ob.location = (0, 0, side * (COIN_T / 2 - 0.035 + 0.03))
        ob.rotation_euler = (0 if side > 0 else math.pi, 0, 0)
        coll.objects.link(ob)
    return coll


COIN_COLL = coin_proto()


def coin_at(loc, rot, scale=1.0):
    e = bpy.data.objects.new("CoinInst", None)
    e.instance_type = "COLLECTION"
    e.instance_collection = COIN_COLL
    e.location = loc
    e.rotation_euler = rot
    e.scale = (scale, scale, scale)
    return link(e)


# --- the popcorn bucket of coins ---------------------------------------------
def coin_bucket(rnd):
    h, r0, r1 = 3.2, 1.35, 1.9
    frustum("Bucket", r0, r1, 0, h, 96, [RED, WHITE], flute=0.012, stripes=12)
    frustum("BucketBase", r0 * 0.98, r0 * 0.98, 0, 0.01, 48, [WHITE])
    for z0, z1 in ((0.0, 0.26), (h - 0.42, h - 0.1)):  # gold bands
        t0, t1 = z0 / h, z1 / h
        frustum("Band", (r0 + (r1 - r0) * t0) * 1.016, (r0 + (r1 - r0) * t1) * 1.016, z0, z1, 96, [GOLD])
    bpy.ops.mesh.primitive_torus_add(major_radius=r1 * 1.01, minor_radius=0.14, major_segments=64,
                                     minor_segments=12, location=(0, 0, h))
    rim = bpy.context.active_object
    rim.data.materials.append(WHITE)
    smooth(rim.data)
    props.append(rim)
    # the star faces the camera (which looks from -Y, a little to the left)
    a = math.radians(-100)
    z = h * 0.47
    star = star_mesh("Star", 0.62, 0.08)
    r_at = (r0 + (r1 - r0) * z / h) * 1.018
    star.location = (r_at * math.cos(a), r_at * math.sin(a), z)
    star.rotation_euler = (math.atan((r1 - r0) / h), 0, a + math.pi / 2)
    # a gold dome under the coins, so gaps show gold, not the bucket's inside
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=1.0, location=(0, 0, h - 0.1))
    fill = bpy.context.active_object
    fill.scale = (r1 * 0.93, r1 * 0.93, 1.25)
    fill.data.materials.append(COIN_DARK)
    smooth(fill.data)
    props.append(fill)
    # the heap: coins on a dome over the rim, tilted every way, some upright
    # toward the camera so their "$" shows
    placed = []
    for attempt in range(6000):
        ang = rnd.uniform(0, 2 * math.pi)
        rr = r1 * math.sqrt(rnd.uniform(0, 1)) * 0.98
        dome = math.sqrt(max(0.0, 1 - (rr / (r1 * 1.1)) ** 2))
        zz = h + 0.05 + 1.25 * dome * rnd.uniform(0.75, 1.0)
        p = Vector((rr * math.cos(ang), rr * math.sin(ang), zz))
        s = rnd.uniform(0.42, 0.52)
        if all((p - q).length > 0.62 * (s + t) for q, t in placed):
            placed.append((p, s))
        if len(placed) >= 70:
            break
    for p, s in placed:
        if rnd.random() < 0.35:  # upright, facing the camera
            rot = Euler((math.radians(rnd.uniform(62, 88)), math.radians(rnd.uniform(-25, 25)),
                         math.radians(rnd.uniform(-20, 20))))
        else:  # lying on the heap, tilted
            out = Vector((p.x, p.y, 0)).normalized() if p.xy.length > 0.05 else Vector((0, 0, 0))
            rot = Euler((rnd.uniform(-0.5, 0.5) - out.y * 0.5, rnd.uniform(-0.5, 0.5) + out.x * 0.5,
                         rnd.uniform(0, 2 * math.pi)))
        coin_at(p, rot, s)
    for k in range(5):  # a few spilling over the lip on the camera's side
        ang = math.radians(-100 + rnd.uniform(-60, 60))
        p = Vector((r1 * 1.02 * math.cos(ang), r1 * 1.02 * math.sin(ang), h + rnd.uniform(-0.05, 0.25)))
        coin_at(p, Euler((math.radians(rnd.uniform(40, 80)), rnd.uniform(-0.4, 0.4), ang + math.pi / 2)), 0.47)


def loose_coins():
    for i, (x, rot) in enumerate(((-2.7, (70, 0, -25)), (0, (35, 20, 15)), (2.7, (80, -10, 30)))):
        coin_at((x, 0, 0), Euler(tuple(math.radians(v) for v in rot)), 1.0)


def two_x():
    t = text_object("TwoX", "2X", 2.6, 0.32, 0.045, TEXT_GOLD)
    t.rotation_euler = (math.radians(90), 0, 0)


# --- the palette ---------------------------------------------------------------
def palette_mesh():
    """A kidney-shaped palette with a thumb hole, lying in XY, 0.18 thick."""
    bm = bmesh.new()
    pts = []
    n = 120
    for i in range(n):
        a = 2 * math.pi * i / n
        r = 1.0 + 0.08 * math.cos(2 * a) + 0.05 * math.cos(3 * a + 0.7)
        x, y = 2.6 * r * math.cos(a), 1.9 * r * math.sin(a)
        # the notch on the right-hand side, where the thumb goes
        d = math.atan2(math.sin(a - math.radians(-20)), math.cos(a - math.radians(-20)))
        if abs(d) < 0.35:
            k = math.cos(d / 0.35 * math.pi / 2) ** 2
            x -= 0.55 * k * math.cos(a)
            y -= 0.55 * k * math.sin(a)
        pts.append((x, y))
    verts = [bm.verts.new((x, y, 0)) for x, y in pts]
    face = bm.faces.new(verts)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    for v in [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.z += 0.18
    me = bpy.data.meshes.new("Palette")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(WOOD)
    ob = link(bpy.data.objects.new("Palette", me))
    # the thumb hole
    bpy.ops.mesh.primitive_cylinder_add(radius=0.36, depth=1.0, location=(1.55, -0.62, 0.09))
    hole = bpy.context.active_object
    hole.hide_render = True
    mod = ob.modifiers.new("Hole", "BOOLEAN")
    mod.object = hole
    mod.operation = "DIFFERENCE"
    bevel(ob, 0.05, 3)
    edge_split(ob, 50)
    smooth(me)
    return ob


def blob(name, centre, radius, mat, seed):
    """A dollop of paint: a metaball with a big dome and two small bumps."""
    mb = bpy.data.metaballs.new(name)
    mb.render_resolution = 0.03
    mb.resolution = 0.08
    mb.threshold = 0.6
    rnd = random.Random(seed)
    e = mb.elements.new()
    e.co = (0, 0, 0)
    e.radius = radius
    e.type = "ELLIPSOID"
    e.size_x, e.size_y, e.size_z = 1.0, 0.85, 0.5
    for k in range(2):
        e = mb.elements.new()
        a = rnd.uniform(0, 2 * math.pi)
        e.co = (math.cos(a) * radius * 0.6, math.sin(a) * radius * 0.6, radius * 0.05)
        e.radius = radius * rnd.uniform(0.45, 0.6)
    mb.materials.append(mat)
    ob = link(bpy.data.objects.new(name, mb))
    ob.location = centre
    return ob


def brush():
    """A brush dipped in Neon: red handle, silver ferrule, pink tip."""
    parts = []
    bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=0.15, radius2=0.09, depth=2.6, location=(0, 0, 1.85))
    handle = bpy.context.active_object
    handle.data.materials.append(LACQUER)
    parts.append(handle)
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.17, depth=0.55, location=(0, 0, 0.3))
    ferrule = bpy.context.active_object
    ferrule.data.materials.append(SILVER)
    parts.append(ferrule)
    bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=0.05, radius2=0.19, depth=0.75, location=(0, 0, -0.33))
    tip = bpy.context.active_object
    tip.data.materials.append(NEON)
    parts.append(tip)
    root = bpy.data.objects.new("Brush", None)
    link(root)
    for ob in parts:
        smooth(ob.data)
        ob.parent = root
        props.append(ob)
    return root


def palette_scene():
    palette_mesh()
    # Neon, Foil, Glass, Hologram round the palette (clockwise from top left)
    spots = {
        "hologram": ((-1.5, 0.45, 0.18), 0.92, HOLOGRAM, 4),
        "foil": ((0.12, 0.92, 0.18), 0.9, FOIL, 2),
        "glass": ((-1.15, -1.0, 0.18), 0.9, GLASS, 3),
        "neon": ((0.45, -0.72, 0.18), 0.92, NEON, 1),
    }
    obs = {}
    for name, (c, r, m, seed) in spots.items():
        obs[name] = blob(name.capitalize() + "Blob", c, r, m, seed)
    b = brush()
    # the tip rests in the Neon dollop, the handle rises to the top right
    b.location = (0.9, -0.45, 0.82)
    b.rotation_euler = Vector((0.5, 0.6, 0.62)).to_track_quat("Z", "Y").to_euler()
    return obs


# --- lights and camera -----------------------------------------------------------
cam_data = bpy.data.cameras.new("Cam")
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
lights = []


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
    lights.append(ob)


def studio(target, scale=1.0, energy=1.0):
    s = scale
    e = energy
    light("Key", "AREA", (-5 * s, -7 * s, 8 * s), 1800 * s * s * e, (1.0, 0.93, 0.82), 5 * s, target)
    light("Rim", "AREA", (6 * s, 5 * s, 6 * s), 1000 * s * s * e, (0.62, 0.84, 1.0), 4 * s, target)
    light("Fill", "AREA", (3 * s, -8 * s, 1.5 * s), 700 * s * s * e, (1.0, 0.86, 0.95), 7 * s, target)
    light("Top", "AREA", (0, 0, 10 * s), 500 * s * s * e, (1.0, 0.95, 0.9), 6 * s, target)


def aim(loc, target, lens):
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam_data.lens = lens


def clear():
    for ob in list(props):
        if ob.name in bpy.data.objects:
            bpy.data.objects.remove(ob, do_unlink=True)
    props.clear()
    for ob in lights:
        bpy.data.objects.remove(ob, do_unlink=True)
    lights.clear()


def render(name):
    started = time.time()
    scene.cycles.samples = SAMPLES
    scene.render.filepath = os.path.join(outdir, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", name, round(time.time() - started, 1), "s", flush=True)


only = set(argv[3].split(",")) if len(argv) > 3 else None
layout = {}

if only is None or "cash_bucket" in only:
    clear()
    coin_bucket(random.Random(5))
    aim((-2.2, -10.5, 7.2), (0, 0, 2.55), 58)
    studio((0, 0, 2.5))
    render("cash_bucket")

if only is None or "cash_coins" in only:
    clear()
    loose_coins()
    aim((0, -14, 1.7), (0, 0, 0), 60)
    studio((0, 0, 0), 1.2)
    scene.render.resolution_y = SIZE // 3
    render("cash_coins")
    scene.render.resolution_y = SIZE

if only is None or "cash_2x" in only:
    clear()
    two_x()
    aim((-1.1, -7.6, 1.7), (0, 0, 0), 55)
    studio((0, 0, 0))
    scene.render.resolution_y = SIZE * 3 // 4
    render("cash_2x")
    scene.render.resolution_y = SIZE

if only is None or "paint_palette" in only:
    clear()
    blobs = palette_scene()
    aim((0.3, -4.6, 9.4), (-0.05, 0.15, 0.4), 50)
    studio((0, 0, 0), 1.0, 0.62)
    bpy.context.view_layer.update()
    for name, ob in blobs.items():
        p = world_to_camera_view(scene, cam, ob.location)
        layout[name] = [round(p.x, 4), round(1 - p.y, 4)]
    render("paint_palette")

if only is None or "paint_star" in only:
    clear()
    s = star_mesh("BigStar", 1.6, 0.42, 0.47)
    bevel(s, 0.1, 4)
    edge_split(s, 30)
    s.rotation_euler = (0, 0, math.radians(8))
    aim((-1.0, -9, 1.6), (0, 0.2, 0), 50)
    studio((0, 0, 0))
    render("paint_star")

if layout:
    with open(os.path.join(outdir, "layers.json"), "w") as f:
        json.dump({"palette_blobs": layout}, f, indent=1)
print("DONE")
