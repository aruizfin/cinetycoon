"""Builds, paints, shades and exports the booths and the marquee front.

    python build.py <folder with LuckiestGuy-Regular.ttf> <output folder> [--size 1024] [--fast]

Blender as a Python module (pip install bpy). Writes:
  Cinema_v02.fbx        every piece, one mesh each, with the pictures inside
  Cinema_v02_A.png      the picture for the ticket booth and the front
  Cinema_v02_B.png      the picture for the snack bar and its machines
  Cinema_v02_<style>.png  the same picture in a style's colours (styles.py)
  sheet.json            each piece's place and size in Roblox's axes, for the game's code

A piece is one of three kinds:
  painted   (…_Body) one plain colour the player can change; its shading is
            in its corner colours, which Roblox multiplies with the part's own
  plain     bulbs, glass and lit panels: the game picks colour and material
  pictured  everything else: colours and shading baked into the picture
"""
import json
import os
import sys
import time

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import front
import kit
import snack
import ticket
from kit import *
from styles import STYLES

NAME = "Cinema_v02"
# model -> (builder, where it stands while baking, its picture)
MODELS = {
    "Ticket": (ticket.build, (0, 0, 0), "A"),
    "Front": (front.build, (0, 60, 0), "A"),
    "Snack": (snack.build, (30, 0, 0), "B"),
}
PAINTED = ("Ticket_Body", "Snack_Body", "Front_Body")
PLAIN = ("Glass", "Glow", "Face", "BulbsA", "BulbsB")
# Shown only when they are on the menu, so they leave no shadow on the rest.
OPTIONAL = ("Snack_HotDog", "Snack_Nachos", "Snack_Wings")
ALONE = ("Ticket_Drawer",)  # it slides out: shaded as if it stood outside

# Flat little things take one plain colour from the picture's bottom strip:
# no seams, and no room needed.
SWATCH = {"admit", "one", "tear", "ticketStar", "pmWord", "sfWord", "hdWord", "wWord", "candyMark", "sideStar", "beamStar", "crestStar", "tmStar", "heap", "pmHeap", "slot", "straw", "mustard", "sfGrid", "tmSlot"}
# How sharp a thing is in the picture, against 1 for the rest.
DENSITY = {"wall": 0.42, "wallStripe": 0.42, "barKick": 0.35, "wingKick": 0.35, "door": 0.62, "kick": 0.5, "pmBackOut": 0.3, "nameBack": 0.1, "caseBack": 0.2, "awning": 0.75, "column": 0.8, "signFace": 0.3, "under": 0.6, "finFace": 0.5, "canopyRim": 0.8}
FRONT_DENSITY = 0.36
STRIP, CELL = 40, 32  # the strip of plain colours, in pixels of 1024


def arguments():
    a = [x for x in sys.argv[1:] if not x.startswith("--")]
    fonts, out = a[0], a[1]
    size = 1024
    if "--size" in sys.argv:
        size = int(sys.argv[sys.argv.index("--size") + 1])
        out = a[1]
    return fonts, out, size, "--fast" in sys.argv


def select(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def shapes():
    """Builds all three, tags every face, and joins each piece into one mesh."""
    origins = {}
    for name, (make, at, _) in MODELS.items():
        origins[name] = Vector(at)
        with Group(at):
            make()
    pieces = {}
    for o in PIECES:
        kind = o.name.split(".")[0]
        me = o.data
        n = len(me.polygons)
        d = DENSITY.get(kind, 1.0) * (FRONT_DENSITY if o["piece"].startswith("Front") else 1.0)
        a = me.attributes.new("dens", "FLOAT", "FACE")
        a.data.foreach_set("value", [0.0 if kind in SWATCH else d] * n)
        if not me.uv_layers:
            me.uv_layers.new(name="UVMap")
        pieces.setdefault(o["piece"], []).append(o)
    joined = {}
    for name, objs in pieces.items():
        select(objs)
        if len(objs) > 1:
            bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = o.data.name = name
        joined[name] = o
    PIECES.clear()
    PIECES.extend(joined.values())
    return joined, origins


def kind_of(name):
    if name in PAINTED:
        return "painted"
    return "plain" if name.split("_")[1] in PLAIN else "pictured"


def swatches():
    return {name: i for i, name in enumerate(PALETTE)}


def unwrap(objs, size):
    """One picture for all of `objs`: smart islands by size, packed above the colour strip."""
    sc = bpy.context.scene
    sc.tool_settings.use_uv_select_sync = True
    cells = swatches()
    for o in objs:
        dens = np.empty(len(o.data.polygons), np.float32)
        o.data.attributes["dens"].data.foreach_get("value", dens)
        o.data.polygons.foreach_set("select", dens > 0)
    select(objs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.uv.smart_project(angle_limit=math.radians(58), island_margin=0, correct_aspect=False)
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    for o in objs:
        dens = np.empty(len(o.data.polygons), np.float32)
        o.data.attributes["dens"].data.foreach_get("value", dens)
        uv = o.data.uv_layers.active.uv
        flat = np.empty(len(o.data.loops) * 2, np.float32)
        uv.foreach_get("vector", flat)
        per = np.repeat(np.where(dens > 0, dens, 0), [p.loop_total for p in o.data.polygons])
        flat = flat.reshape(-1, 2) * per[:, None]
        uv.foreach_set("vector", flat.ravel())
    select(objs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.pack_islands(udim_source="CLOSEST_UDIM", rotate=True, rotate_method="CARDINAL", scale=True, margin_method="FRACTION", margin=2.6 / size, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    s = STRIP / 1024
    used = 0.0
    for o in objs:
        me = o.data
        dens = np.empty(len(me.polygons), np.float32)
        me.attributes["dens"].data.foreach_get("value", dens)
        flat = np.empty(len(me.loops) * 2, np.float32)
        uv = me.uv_layers.active.uv
        uv.foreach_get("vector", flat)
        flat = flat.reshape(-1, 2)
        flat[:, 0] = flat[:, 0] * (1 - s)
        flat[:, 1] = flat[:, 1] * (1 - s) + s
        for p in me.polygons:
            if dens[p.index] <= 0:
                i = cells[me.materials[p.material_index].name.split(".")[0]]
                flat[p.loop_start:p.loop_start + p.loop_total] = ((i % 32 + 0.5) * CELL / 1024, ((i // 32) * 8 + 4) / 1024)
        uv.foreach_set("vector", flat.ravel())
        for p in me.polygons:
            if dens[p.index] > 0:
                q = flat[p.loop_start:p.loop_start + p.loop_total]
                x, y = q[:, 0], q[:, 1]
                used += 0.5 * abs(np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1)))
    world = sum(p.area for o in objs for p in o.data.polygons)
    print(f"  the picture is {used * 100:.0f} % full, about {math.sqrt(used * size * size / world):.0f} pixels a stud")


def bake_setup(samples):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = False
    sc.cycles.use_denoising = False
    sc.cycles.max_bounces = 3
    sc.cycles.diffuse_bounces = 2
    sc.cycles.glossy_bounces = 0
    sc.cycles.sample_clamp_indirect = 4
    sc.render.bake.margin = 4
    sc.render.bake.margin_type = "EXTEND"
    sc.render.threads_mode = "AUTO"


def light_world():
    """A soft white sky, brighter overhead, and a pale floor."""
    sc = bpy.context.scene
    w = bpy.data.worlds.new("Bake")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], ramp.inputs[0])
    ramp.color_ramp.elements[0].color = (0.92, 0.9, 0.94, 1)
    ramp.color_ramp.elements[1].color = (1.12, 1.1, 1.08, 1)
    nt.links.new(ramp.outputs[0], bg.inputs[0])
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=160)
    me = bpy.data.meshes.new("BakeFloor")
    bm.to_mesh(me)
    bm.free()
    m = bpy.data.materials.new("BakeFloor")
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.72, 0.66, 0.62, 1)
    me.materials.append(m)
    o = bpy.data.objects.new("BakeFloor", me)
    sc.collection.objects.link(o)
    return o


def emit(m, make):
    """Gives a material a bake-only shader: an emission of whatever `make` returns."""
    nt = m.node_tree
    e = nt.nodes.get("BakeEmit") or nt.nodes.new("ShaderNodeEmission")
    e.name = "BakeEmit"
    nt.links.new(make(nt), e.inputs[0])
    nt.links.new(e.outputs[0], nt.nodes["Material Output"].inputs["Surface"])


def restore(m):
    nt = m.node_tree
    nt.links.new(nt.nodes["Principled BSDF"].outputs[0], nt.nodes["Material Output"].inputs["Surface"])


def flat_colour(m, swaps=None):
    """The material's own colour, or the one a style swaps it for."""
    def make(nt):
        n = nt.nodes.get("BakeColour") or nt.nodes.new("ShaderNodeRGB")
        n.name = "BakeColour"
        name = m.name.split(".")[0]
        n.outputs[0].default_value = linear(swaps[name]) if swaps and name in swaps else linear(PALETTE[name][0])
        return n.outputs[0]
    emit(m, make)


def lit_mask(m):
    """White where the thing gives light itself: a lit sign has no shade."""
    def make(nt):
        n = nt.nodes.new("ShaderNodeRGB")
        lit = 1.0 if nt.nodes["Principled BSDF"].inputs["Emission Strength"].default_value > 0 else 0.0
        n.outputs[0].default_value = (lit, lit, lit, 1)
        return n.outputs[0]
    emit(m, make)


def edge_mask(m):
    """White where a surface turns a corner: worn, lighter edges."""
    def make(nt):
        bev = nt.nodes.new("ShaderNodeBevel")
        bev.samples = 6
        bev.inputs["Radius"].default_value = 0.05
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        dot = nt.nodes.new("ShaderNodeVectorMath")
        dot.operation = "DOT_PRODUCT"
        nt.links.new(bev.outputs[0], dot.inputs[0])
        nt.links.new(geo.outputs["Normal"], dot.inputs[1])
        sub = nt.nodes.new("ShaderNodeMath")
        sub.operation = "SUBTRACT"
        sub.inputs[0].default_value = 1.0
        nt.links.new(dot.outputs["Value"], sub.inputs[1])
        return sub.outputs[0]
    emit(m, make)


def new_image(name, size, floating=True):
    im = bpy.data.images.new(name, size, size, alpha=False, float_buffer=floating)
    im.colorspace_settings.name = "Non-Color" if floating else "sRGB"
    return im


def aim(objs, im):
    for m in {m for o in objs for m in o.data.materials}:
        nt = m.node_tree
        n = nt.nodes.get("BakeTarget") or nt.nodes.new("ShaderNodeTexImage")
        n.name = "BakeTarget"
        n.image = im
        nt.nodes.active = n


def pixels(im):
    a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(im.size[1], im.size[0], 4)


def bake_light(objs, all_objs, hidden, clear, **kw):
    for o in all_objs:
        o.hide_render = o.name in hidden
    select(objs)
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, use_clear=clear, **kw)
    for o in all_objs:
        o.hide_render = False


def to_srgb(x):
    x = np.clip(x, 0, 1)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * np.power(x, 1 / 2.4) - 0.055)


def shade_of(light):
    """Bake light -> how much of a colour stays: never black, a little tinted in the shade."""
    lum = light[..., :3] @ np.array([0.3, 0.5, 0.2], np.float32)
    k = np.clip(np.power(np.clip(lum * 1.1, 0, None), 0.9), 0.0, 1.5)
    t = np.clip(k, 0, 1)[..., None]
    shadow = np.array([0.36, 0.25, 0.34], np.float32)
    return shadow + (1 - shadow) * t, np.clip(k - 1.17, 0, 0.33), light[..., :3] / np.maximum(lum[..., None], 1e-4)


def bake_flat(objs, mats, im, swaps=None):
    """One plain bake: every texel its material's colour."""
    bake_setup(1)
    aim(objs, im)
    for m in mats:
        flat_colour(m, swaps)
    select(objs)
    bpy.ops.object.bake(type="EMIT", use_clear=True)


def compose(name, size, out, c, l, e, g, swaps=None):
    """Colours, light, worn edges and lit signs -> one PNG."""
    keep, over, tint = shade_of(l)
    # Warm light from the bulbs and lit panels, the colour itself, then lighter edges.
    rgb = c * keep * (0.55 + 0.45 * np.clip(tint, 0, 1.6))
    rgb = rgb + (np.array([1.0, 0.86, 0.6], np.float32) - rgb) * (over * 0.55)[..., None]
    w = np.clip((e - 0.02) * 2.6, 0, 1) * np.clip(keep[..., 0] * 1.6 - 0.75, 0, 1) * 0.3
    rgb = rgb + (np.clip(rgb * 1.7 + 0.12, 0, 1) - rgb) * w[..., None]
    rgb = rgb + (np.clip(c * 1.06, 0, 1) - rgb) * g * 0.8
    done = to_srgb(rgb)
    strip = int(STRIP * size / 1024)
    done[:strip] = 0.5
    for tone, i in swatches().items():
        x0, y0 = int((i % 32) * CELL * size / 1024), int((i // 32) * 8 * size / 1024)
        colour = swaps[tone] if swaps and tone in swaps else PALETTE[tone][0]
        done[y0:y0 + 8 * size // 1024, x0:x0 + CELL * size // 1024] = np.array(colour) / 255
    im = new_image(name, size, False)
    px = np.ones((size, size, 4), np.float32)
    px[..., :3] = done
    im.pixels.foreach_set(px.ravel())
    im.filepath_raw = os.path.join(out, name + ".png")
    im.file_format = "PNG"
    im.save()
    return im


def picture(letter, objs, everything, size, samples, out):
    """Bakes colours, light and edges, and paints them together: the booths' picture and its styles'."""
    t = time.time()
    glass = {o.name for o in everything if o.name.endswith("_Glass")}
    colour, light, edge, lit = (new_image(letter + s, size) for s in ("_colour", "_light", "_edge", "_lit"))
    mats = {m for o in objs for m in o.data.materials}
    bake_flat(objs, mats, colour)
    c = pixels(colour)[..., :3].copy()
    aim(objs, lit)
    for m in mats:
        lit_mask(m)
    select(objs)
    bpy.ops.object.bake(type="EMIT", use_clear=True)
    bake_setup(max(4, samples // 12))
    aim(objs, edge)
    for m in mats:
        edge_mask(m)
    select(objs)
    bpy.ops.object.bake(type="EMIT", use_clear=True)
    for m in mats:
        restore(m)
    bake_setup(samples)
    aim(objs, light)
    main = [o for o in objs if o.name not in OPTIONAL and o.name not in ALONE]
    bake_light(main, everything, glass | set(OPTIONAL), True)
    extra = [o for o in objs if o.name in OPTIONAL]
    if extra:
        bake_light(extra, everything, glass, False)
    for o in objs:
        if o.name in ALONE:
            bake_light([o], everything, {x.name for x in everything if x is not o}, False)
    l, e, g = pixels(light), pixels(edge)[..., 0], pixels(lit)[..., :1]
    im = compose(f"{NAME}_{letter}", size, out, c, l, e, g)
    for style, (of, swaps) in STYLES.items():
        if of == letter:
            bake_flat(objs, mats, colour, swaps)
            compose(f"{NAME}_{style}", size, out, pixels(colour)[..., :3].copy(), l, e, g, swaps)
    im.pack()
    print(f"  picture {letter} and its styles: {time.time() - t:.0f} s")
    # From here on every pictured piece has one material: this picture.
    m = bpy.data.materials.new(f"{NAME}_{letter}")
    m.use_nodes = True
    n = m.node_tree.nodes.new("ShaderNodeTexImage")
    n.image = im
    m.node_tree.links.new(n.outputs[0], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.45
    for o in objs:
        o.data.materials.clear()
        o.data.materials.append(m)
        o.data.polygons.foreach_set("material_index", [0] * len(o.data.polygons))


def shade_corners(o, everything, samples):
    """The shading of a painted piece, in its corners' colours."""
    glass = {x.name for x in everything if x.name.endswith("_Glass")}
    a = o.data.color_attributes.new("Light", "FLOAT_COLOR", "CORNER")
    o.data.color_attributes.active_color = a
    bake_setup(samples)
    bake_light([o], everything, glass | set(OPTIONAL), True, target="VERTEX_COLORS")
    flat = np.empty(len(o.data.loops) * 4, np.float32)
    a.data.foreach_get("color", flat)
    keep, _, _ = shade_of(flat.reshape(-1, 4))
    grey = np.clip(keep.mean(axis=1) * 1.04, 0.42, 1.0)
    o.data.color_attributes.remove(a)
    b = o.data.color_attributes.new("Shade", "BYTE_COLOR", "CORNER")
    o.data.color_attributes.active_color = b
    o.data.color_attributes.render_color_index = 0
    rgba = np.ones((len(grey), 4), np.float32)
    rgba[:, :3] = grey[:, None]
    b.data.foreach_set("color_srgb", rgba.ravel())


def rows(o, heights):
    """Cuts a painted piece at some heights, so its shading has corners to sit in."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    for z in heights:
        bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=(0, 0, z), plane_no=(0, 0, 1), dist=1e-4)
    bm.to_mesh(o.data)
    bm.free()


def sheet(pieces, origins):
    """Every piece's middle (from the item's own middle on the floor) and size, in Roblox's axes."""
    out = {}
    for name, o in sorted(pieces.items()):
        at = origins[name.split("_")[0]]
        co = np.empty(len(o.data.vertices) * 3, np.float32)
        o.data.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3) - np.array(at, np.float32)
        lo, hi = co.min(0), co.max(0)
        mid, size = (lo + hi) / 2, hi - lo
        o.data.calc_loop_triangles()
        out[name] = {
            "kind": kind_of(name),
            "offset": [round(float(v), 3) + 0.0 for v in (-mid[0], mid[2], mid[1])],
            "size": [round(float(v), 3) for v in (size[0], size[2], size[1])],
            "triangles": len(o.data.loop_triangles),
        }
    return out


def luau(data, path):
    """The same sheet as lines for src/shared/BoothMeshes.luau (its mesh ids go in by hand)."""
    lines = []
    for name, d in data.items():
        at, size = (", ".join(f"{v:g}" for v in d[k]) for k in ("offset", "size"))
        lines.append(f'\t\t{name.split("_")[1]} = piece(0, {{ {at} }}, {{ {size} }}), -- {name}, {d["triangles"]} triangles')
    open(path, "w").write("\n".join(lines) + "\n")


def export(objs, path):
    for o in objs:
        for a in [a for a in o.data.attributes if a.name == "dens"]:
            o.data.attributes.remove(a)
        for k in list(o.keys()):
            del o[k]
    select(objs)
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="Z", axis_up="Y", global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", bake_space_transform=False, use_mesh_modifiers=True, mesh_smooth_type="FACE", use_tspace=False, colors_type="SRGB", prioritize_active_color=True, bake_anim=False, path_mode="COPY", embed_textures=True)


def main():
    fonts, out, size, fast = arguments()
    FONTS["dir"] = fonts
    os.makedirs(out, exist_ok=True)
    t = time.time()
    reset()
    pieces, origins = shapes()
    everything = list(pieces.values())
    rows(pieces["Ticket_Body"], (0.95, 2.35))
    rows(pieces["Snack_Body"], (0.95, 2.35))
    rows(pieces["Front_Body"], (1.6, 4.5, 8.4))
    print(f"shapes: {time.time() - t:.0f} s")
    light_world()
    for letter in ("A", "B"):
        objs = [o for o in everything if kind_of(o.name) == "pictured" and MODELS[o.name.split("_")[0]][2] == letter]
        unwrap(objs, size)
    for name in PAINTED:
        shade_corners(pieces[name], everything, 32 if fast else 200)
    for letter in ("A", "B"):
        objs = [o for o in everything if kind_of(o.name) == "pictured" and MODELS[o.name.split("_")[0]][2] == letter]
        picture(letter, objs, everything, size, 12 if fast else 96, out)
    data = sheet(pieces, origins)
    json.dump(data, open(os.path.join(out, "sheet.json"), "w"), indent=1)
    luau(data, os.path.join(out, "sheet.luau"))
    export(everything, os.path.join(out, NAME + ".fbx"))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, NAME + ".blend"), compress=True)
    totals = {}
    for name, d in data.items():
        totals[name.split("_")[0]] = totals.get(name.split("_")[0], 0) + d["triangles"]
    print(f"done in {time.time() - t:.0f} s, triangles {totals}")


if __name__ == "__main__":
    main()
