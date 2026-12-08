"""'Epic' Legendary look for the game-ready Pellicano: a Blender MOCK-UP of effects that are Roblox
effects in game (ParticleEmitter, Beam, Highlight, lights, SurfaceGui glow). Nothing here is added to the
creature mesh, so the model stays at its 3,988 triangles.

Palette "projector light" (warm white + sky blue, the same colours PR 39 gives the Legendary's searchlights).
Gold particles and gold light stay exclusive to the Mythic Golden Pellicano (PR 39); the thin gold outline
stays as the Legendary rarity marker (it is gold on main today).

Live use (Blender MCP): import this file, then call the steps with the game-ready scene.
"""
import bpy, bmesh, math
from mathutils import Vector, Matrix

D = math.pi / 180.0


def hexlin(h):
    """sRGB hex -> linear RGB (Blender colour sockets and light colours are linear)"""
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return tuple(out)


PAL = {
    "core": hexlin("FFF4D6"),     # projector warm white (PR 39 searchlight A)
    "sky": hexlin("96D2FF"),      # projector sky blue   (PR 39 searchlight B)
    "outline": hexlin("FFC828"),  # Legendary gold outline / tag (main today)
    "floor": hexlin("1A1826"),
    "world": hexlin("161628"),
}
COLL = "Aura_mockup (Roblox effects)"


def _rgba(c):
    return tuple(c) + (1.0,) if len(c) == 3 else tuple(c)


def _coll(sc):
    c = bpy.data.collections.get(COLL)
    if c is None:
        c = bpy.data.collections.new(COLL)
    if c.name not in sc.collection.children:
        sc.collection.children.link(c)
    return c


def _link(sc, ob):
    _coll(sc).objects.link(ob)
    return ob


def clear(sc):
    """remove everything this module made (safe to re-run a step)"""
    c = bpy.data.collections.get(COLL)
    if c:
        for ob in list(c.objects):
            bpy.data.objects.remove(ob, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.lights, bpy.data.cameras):
        for d in list(coll):
            if d.users == 0:
                coll.remove(d)


def _mat(name):
    m = bpy.data.materials.get(name)
    if m:
        bpy.data.materials.remove(m)
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL":
            nt.nodes.remove(n)
    return m, nt, next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")


def _blend(m):
    for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
        try:
            setattr(m, attr, val)
        except Exception:
            pass
    try:
        m.use_backface_culling = False
    except Exception:
        pass


def glow_add(name, color, strength):
    """additive glow: Transparent + Emission"""
    m, nt, out = _mat(name)
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = _rgba(color)
    em.inputs["Strength"].default_value = strength
    add = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(tr.outputs[0], add.inputs[0])
    nt.links.new(em.outputs[0], add.inputs[1])
    nt.links.new(add.outputs[0], out.inputs["Surface"])
    _blend(m)
    return m, nt, em


# ------------------------------------------------------------------ 1. hero pose
def hero_pose(sc):
    """bones point up with roll 180: local X = world -X (positive lifts the beak), local Z = world +Y"""
    rig = sc.objects["Pellicano_Rig"]
    if rig.animation_data and rig.animation_data.action:
        rig.animation_data.action.use_fake_user = True  # keep the snap test, just unplug it
        rig.animation_data.action = None
    pose = {
        "Mouth": (32, 0, 0),       # beak wide open: CIAK!
        "Head": (12, 0, 6),        # head tossed back, cocky tilt
        "Spine": (5, 0, 0),        # chest out
        "LeftArm": (24, 0, -108),  # wings up, out and a little forward ("ta-da")
        "RightArm": (24, 0, 108),
        "Tail": (-14, 0, 0),       # tail up
        "LeftLeg": (0, 0, -5),     # wider stance
        "RightLeg": (0, 0, 5),
    }
    for bname, (x, y, z) in pose.items():
        pb = rig.pose.bones[bname]
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (x * D, y * D, z * D)
    return pose


# ------------------------------------------------------------------ 2. floor glow + light pillar
def floor_and_ring(sc, radius=3.4):
    # dark stage floor so the glow has something to land on (mock-up only)
    me = bpy.data.meshes.new("AuraFloor")
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, segments=64, radius=16.0)
    bm.to_mesh(me)
    bm.free()
    fl = _link(sc, bpy.data.objects.new("Stage floor (mock-up only)", me))
    m, nt, out = _mat("AuraFloor")
    bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bs.inputs["Base Color"].default_value = _rgba(PAL["floor"])
    bs.inputs["Roughness"].default_value = 0.55
    nt.links.new(bs.outputs[0], out.inputs["Surface"])
    me.materials.append(m)
    fl.location.z = -0.01

    # glowing disc: bright rim + soft centre (Roblox: SurfaceGui ImageLabel, LightInfluence 0, Brightness 3)
    me = bpy.data.meshes.new("AuraRing")
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, segments=96, radius=1.0)
    bm.to_mesh(me)
    bm.free()
    ring = _link(sc, bpy.data.objects.new("Floor glow (SurfaceGui glow)", me))
    ring.scale = (radius, radius, 1.0)
    ring.location = (0.0, -0.3, 0.02)
    m, nt, em = glow_add("AuraRing", PAL["core"], 1.0)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    gr = nt.nodes.new("ShaderNodeTexGradient")
    gr.gradient_type = "SPHERICAL"   # 1 at the centre, 0 at radius 1
    nt.links.new(tc.outputs["Object"], gr.inputs["Vector"])
    cr = nt.nodes.new("ShaderNodeValToRGB")
    els = cr.color_ramp.elements
    els[0].position, els[0].color = 0.0, (0, 0, 0, 1)
    els[1].position, els[1].color = 1.0, (0.22, 0.22, 0.22, 1)
    for pos, v in ((0.025, 1.0), (0.07, 0.10), (0.5, 0.12)):
        e = els.new(pos)
        e.color = (v, v, v, 1)
    nt.links.new(gr.outputs["Fac"], cr.inputs["Fac"])
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = 10.0
    nt.links.new(cr.outputs["Color"], mul.inputs[0])
    nt.links.new(mul.outputs[0], em.inputs["Strength"])
    mix = nt.nodes.new("ShaderNodeMix")   # sky blue rim, warm white inside
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = _rgba(PAL["sky"])
    mix.inputs["B"].default_value = _rgba(PAL["core"])
    nt.links.new(gr.outputs["Fac"], mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], em.inputs["Color"])
    me.materials.append(m)

    # light pillar: open cone, bright at the edges, fading upwards (Roblox: 2 crossed Beams, LightEmission 1)
    me = bpy.data.meshes.new("AuraPillar")
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, cap_tris=False, segments=48,
                          radius1=radius * 0.95, radius2=radius * 0.7, depth=12.0)
    bm.to_mesh(me)
    bm.free()
    pil = _link(sc, bpy.data.objects.new("Light pillar (Beams)", me))
    pil.location = (0.0, -0.3, 6.0)
    m, nt, em = glow_add("AuraPillar", PAL["sky"], 1.0)
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.4
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    nt.links.new(sep.outputs["Z"], inv.inputs[1])
    fade = nt.nodes.new("ShaderNodeMath")
    fade.operation = "POWER"
    fade.inputs[1].default_value = 1.6
    nt.links.new(inv.outputs[0], fade.inputs[0])
    m1 = nt.nodes.new("ShaderNodeMath")
    m1.operation = "MULTIPLY"
    nt.links.new(lw.outputs["Facing"], m1.inputs[0])
    nt.links.new(fade.outputs[0], m1.inputs[1])
    m2 = nt.nodes.new("ShaderNodeMath")
    m2.operation = "MULTIPLY"
    m2.inputs[1].default_value = 1.2
    nt.links.new(m1.outputs[0], m2.inputs[0])
    nt.links.new(m2.outputs[0], em.inputs["Strength"])
    me.materials.append(m)
    for ob in (ring, pil):
        ob.visible_shadow = False
    return [fl.name, ring.name, pil.name]


# ------------------------------------------------------------------ 3. rising sparkles + orbiting film strip
def _star_mesh(name):
    """two crossed flat 4-point stars, so they read from any angle"""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    for rot in (0.0, 90.0):
        pts = []
        for k in range(8):
            a = k * math.pi / 4
            r = 1.0 if k % 2 == 0 else 0.26
            pts.append(Vector((r * math.cos(a), 0.0, r * math.sin(a))))
        R = Matrix.Rotation(rot * D, 3, "Z")
        vs = [bm.verts.new(R @ p) for p in pts]
        c = bm.verts.new((0, 0, 0))
        for k in range(8):
            bm.faces.new((c, vs[k], vs[(k + 1) % 8]))
    bm.to_mesh(me)
    bm.free()
    return me


def sparkles(sc, r_in=2.4, r_out=3.4, count=220):
    star = _link(sc, bpy.data.objects.new("Sparkle star (ParticleEmitter texture)", _star_mesh("SparkleStar")))
    m, nt, em = glow_add("Sparkle", PAL["core"], 8.0)
    star.data.materials.append(m)
    star.location = (0, 0, -60)  # parked out of view; the particles instance it
    star.hide_render = True
    star.hide_set(True)
    me = bpy.data.meshes.new("SparkleEmitter")  # annulus round the creature
    bm = bmesh.new()
    n = 48
    inner = [bm.verts.new((r_in * math.cos(2 * math.pi * i / n), r_in * math.sin(2 * math.pi * i / n), 0.05)) for i in range(n)]
    outer = [bm.verts.new((r_out * math.cos(2 * math.pi * i / n), r_out * math.sin(2 * math.pi * i / n), 0.05)) for i in range(n)]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((inner[i], outer[i], outer[j], inner[j]))
    bm.to_mesh(me)
    bm.free()
    emi = _link(sc, bpy.data.objects.new("Sparkles (ParticleEmitter)", me))
    emi.location = (0, -0.3, 0)
    md = emi.modifiers.new("Sparkles", "PARTICLE_SYSTEM")
    ps = md.particle_system.settings
    ps.count = count
    ps.frame_start = -90
    ps.frame_end = 600
    ps.lifetime = 70
    ps.lifetime_random = 0.5
    ps.emit_from = "FACE"
    ps.normal_factor = 3.2
    ps.factor_random = 0.8
    ps.effector_weights.gravity = 0.0
    ps.render_type = "OBJECT"
    ps.instance_object = star
    ps.particle_size = 0.24
    ps.size_random = 0.6
    ps.use_rotations = True
    ps.rotation_factor_random = 1.0
    ps.angular_velocity_mode = "RAND"
    ps.angular_velocity_factor = 2.0
    ps.display_method = "RENDER"
    ps.use_dead = False
    ps.show_unborn = False
    emi.show_instancer_for_viewport = False
    emi.show_instancer_for_render = False
    return [star.name, emi.name]


def film_tile(path, w=128, h=96):
    """one film frame: black base, transparent sprocket holes, a lit window (warm centre, sky edges)"""
    import numpy as np
    img = bpy.data.images.get("FilmStripTile")
    if img:
        bpy.data.images.remove(img)
    img = bpy.data.images.new("FilmStripTile", w, h, alpha=True)
    px = np.zeros((h, w, 4), dtype=np.float32)
    px[..., 0:3] = (0.012, 0.012, 0.018)
    px[..., 3] = 1.0
    ys, xs = np.mgrid[0:h, 0:w]
    v = (ys + 0.5) / h
    u = (xs + 0.5) / w
    holes = np.zeros((h, w), dtype=bool)
    for k in range(4):
        cu = (k + 0.5) / 4
        holes |= (np.abs(u - cu) < 0.065) & (((v > 0.06) & (v < 0.16)) | ((v > 0.84) & (v < 0.94)))
    px[holes, 3] = 0.0
    win = (u > 0.07) & (u < 0.93) & (v > 0.24) & (v < 0.76)
    du = np.abs(u - 0.5) / 0.43
    dv = np.abs(v - 0.5) / 0.26
    edge = np.clip(np.maximum(du, dv), 0, 1) ** 3
    core = np.array(PAL["core"], dtype=np.float32)
    sky = np.array(PAL["sky"], dtype=np.float32)
    col = core[None, None, :] * (1 - edge[..., None]) + sky[None, None, :] * edge[..., None]
    px[win, 0:3] = col[win]
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    return img


def film_ring(sc, tile_img, radius=3.9, height=0.62, frames=18, z=3.0, tilt=12.0):
    me = bpy.data.meshes.new("FilmRing")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    n = 108
    bot = [bm.verts.new((radius * math.cos(2 * math.pi * i / n), radius * math.sin(2 * math.pi * i / n), -height / 2)) for i in range(n)]
    top = [bm.verts.new((radius * math.cos(2 * math.pi * i / n), radius * math.sin(2 * math.pi * i / n), height / 2)) for i in range(n)]
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((bot[i], bot[j], top[j], top[i]))
        u0 = frames * i / n
        u1 = frames * (i + 1) / n
        for lp, (uu, vv) in zip(f.loops, ((u0, 0), (u1, 0), (u1, 1), (u0, 1))):
            lp[uv].uv = (uu, vv)
    bm.to_mesh(me)
    bm.free()
    ob = _link(sc, bpy.data.objects.new("Film ring (spinning MeshPart)", me))
    ob.rotation_mode = "ZXY"  # spin in its own plane first, then tilt
    ob.location = (0, -0.3, z)
    ob.rotation_euler = (tilt * D, 0, 0)
    m, nt, out = _mat("FilmRing")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = tile_img
    tex.extension = "REPEAT"
    tex.interpolation = "Closest"
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = 2.5
    nt.links.new(tex.outputs["Color"], em.inputs["Color"])
    df = nt.nodes.new("ShaderNodeBsdfDiffuse")
    df.inputs["Color"].default_value = (0.02, 0.02, 0.03, 1)
    add = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(df.outputs[0], add.inputs[0])
    nt.links.new(em.outputs[0], add.inputs[1])
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    mx = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(tex.outputs["Alpha"], mx.inputs["Fac"])
    nt.links.new(tr.outputs[0], mx.inputs[1])
    nt.links.new(add.outputs[0], mx.inputs[2])
    nt.links.new(mx.outputs[0], out.inputs["Surface"])
    _blend(m)
    me.materials.append(m)
    ob.visible_shadow = False
    fc = ob.driver_add("rotation_euler", 2)   # one full turn per 8-second loop (240 frames at 30 fps)
    fc.driver.type = "SCRIPTED"
    fc.driver.expression = "frame*%.6f" % (2 * math.pi / 240.0)
    return [ob.name]


# ------------------------------------------------------------------ 4. outline (Roblox Highlight) + lights + bloom + viewport
def outline(sc, width=0.08):
    """inverted hull: a copy of the mesh with reversed faces pushed outwards, back faces culled.
    The creature's own mesh and material are not touched."""
    body = sc.objects["Pellicano"]
    rig = sc.objects["Pellicano_Rig"]
    me = body.data.copy()
    me.name = "Outline_hull (mock-up)"
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    me.materials.clear()
    m, nt, out = _mat("OutlineGold")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = _rgba(PAL["outline"])
    em.inputs["Strength"].default_value = 4.0
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    m.use_backface_culling = True
    me.materials.append(m)
    ol = _link(sc, bpy.data.objects.new("Gold outline (Roblox Highlight)", me))
    ol.parent = rig
    ol.matrix_parent_inverse = body.matrix_parent_inverse.copy()
    a = ol.modifiers.new("Armature", "ARMATURE")
    a.object = rig
    dp = ol.modifiers.new("Hull", "DISPLACE")
    dp.direction = "NORMAL"
    dp.mid_level = 0.0
    dp.strength = -width   # normals were reversed, so negative pushes outwards
    ol.visible_shadow = False
    return [ol.name]


def lights(sc):
    made = []

    def add(name, kind, loc, target, energy, color, size=1.0, spot=None):
        ld = bpy.data.lights.new(name, kind)
        ld.energy = energy
        ld.color = color
        if kind == "AREA":
            ld.shape = "DISK"
            ld.size = size
        if kind == "SPOT" and spot:
            ld.spot_size = spot * D
            ld.spot_blend = 0.5
            ld.shadow_soft_size = 0.5
        ob = _link(sc, bpy.data.objects.new(name, ld))
        ob.location = loc
        d = (Vector(target) - Vector(loc)).normalized()
        ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        made.append(ob.name)

    add("Spot from above (Roblox SpotLight)", "SPOT", (0.0, -2.0, 17.0), (0, -0.8, 2.5), 4200, PAL["core"], spot=40)
    add("Rim back left (sky PointLight)", "AREA", (-6.5, 6.5, 7.5), (0, -0.5, 4.5), 1500, PAL["sky"], size=5)
    add("Rim back right (sky PointLight)", "AREA", (7.0, 5.5, 6.0), (0, -0.5, 4.5), 1300, PAL["sky"], size=5)
    add("Fill front (mock-up only)", "AREA", (0.0, -15.0, 7.5), (0, -1.0, 4.5), 1700, hexlin("FFF0E0"), size=10)
    add("Fill side L (mock-up only)", "AREA", (12.0, -7.0, 6.0), (0, -0.5, 4.2), 650, hexlin("FFF0E0"), size=8)
    add("Fill side R (mock-up only)", "AREA", (-12.0, -7.0, 6.0), (0, -0.5, 4.2), 650, hexlin("FFF0E0"), size=8)
    sc.objects["Fill front (mock-up only)"].data.specular_factor = 0.0   # no hot spot on the glossy floor
    for n in ("Fill side L (mock-up only)", "Fill side R (mock-up only)"):
        sc.objects[n].data.specular_factor = 0.3
    w = sc.world
    if w is None or w.users > 1:   # never edit a world another scene (his) uses
        w = bpy.data.worlds.get("AuraWorld") or bpy.data.worlds.new("AuraWorld")
        sc.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    bg = w.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = _rgba(PAL["world"])
        bg.inputs["Strength"].default_value = 0.5
    return made


def bloom(sc):
    """Glare (bloom) in the compositor, also shown in the viewport. Blender 5 uses compositor node groups."""
    info = {}
    try:
        tree = bpy.data.node_groups.get("AuraBloom")
        if tree:
            bpy.data.node_groups.remove(tree)
        tree = bpy.data.node_groups.new("AuraBloom", "CompositorNodeTree")
        tree.interface.new_socket(name="Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        rl = tree.nodes.new("CompositorNodeRLayers")
        rl.scene = sc
        gl = tree.nodes.new("CompositorNodeGlare")
        ok_type = False
        try:
            gl.glare_type = "BLOOM"
            ok_type = True
        except Exception as e:
            info["glare_type_attr"] = str(e)
        if not ok_type:
            for key in ("Type", "Glare Type"):
                if key in gl.inputs:
                    for val in ("Bloom", "BLOOM"):
                        try:
                            gl.inputs[key].default_value = val
                            ok_type = True
                            break
                        except Exception as e:
                            info["type_socket"] = str(e)
        info["type_set"] = ok_type
        info["inputs"] = [s.name for s in gl.inputs]
        for key, val in (("Threshold", 1.2), ("Strength", 0.6), ("Size", 0.7), ("Smoothness", 0.4)):
            if key in gl.inputs:
                try:
                    gl.inputs[key].default_value = val
                except Exception as e:
                    info[key] = str(e)
        go = tree.nodes.new("NodeGroupOutput")
        tree.links.new(rl.outputs["Image"], gl.inputs["Image"])
        tree.links.new(gl.outputs["Image"], go.inputs[0])
        sc.compositing_node_group = tree
        info["ok"] = True
    except Exception as e:
        info["error"] = str(e)
    return info


def silhouette_outline(sc, px=4, body_name="Pellicano"):
    """Screen-space outline of the creature's outer silhouette only, like a Roblox Highlight:
    Cryptomatte mask of the creature -> dilate by px -> minus the mask -> painted gold after the bloom.
    (EEVEE has no object-index pass, Cryptomatte works.) Blended effects (pillar, film ring, sparkles)
    do not write Cryptomatte, so they never cut the outline."""
    info = {}
    vl = sc.view_layers[0]
    vl.use_pass_cryptomatte_object = True
    tree = sc.compositing_node_group
    if tree is None:
        bloom(sc)
        tree = sc.compositing_node_group
    nodes, links = tree.nodes, tree.links
    for n in list(nodes):
        if n.name.startswith("Outline_"):
            nodes.remove(n)
    gl = next(n for n in nodes if n.bl_idname == "CompositorNodeGlare")
    go = next(n for n in nodes if n.bl_idname == "NodeGroupOutput")
    cm = nodes.new("CompositorNodeCryptomatteV2")
    cm.name = "Outline_crypto"
    cm.source = "RENDER"
    cm.scene = sc
    cm.layer_name = vl.name + ".CryptoObject"
    cm.matte_id = body_name
    dil = nodes.new("CompositorNodeDilateErode")
    dil.name = "Outline_dilate"
    dil.inputs["Size"].default_value = px
    try:
        dil.inputs["Type"].default_value = "Distance"
    except Exception as e:
        info["dil_type"] = str(e)
    links.new(cm.outputs["Matte"], dil.inputs["Mask"])
    sub = nodes.new("ShaderNodeMath")
    sub.name = "Outline_edge"
    sub.operation = "SUBTRACT"
    sub.use_clamp = True
    links.new(dil.outputs["Mask"], sub.inputs[0])
    links.new(cm.outputs["Matte"], sub.inputs[1])
    mix = nodes.new("ShaderNodeMix")
    mix.name = "Outline_paint"
    mix.data_type = "RGBA"
    links.new(sub.outputs[0], mix.inputs[0])            # Factor (float)
    links.new(gl.outputs["Image"], mix.inputs[6])        # A (RGBA)
    gold = tuple(c * 2.2 for c in PAL["outline"]) + (1.0,)
    mix.inputs[7].default_value = gold                  # B (RGBA)
    links.new(mix.outputs[2], go.inputs[0])              # Result (RGBA)
    info["ok"] = True
    return info


def viewport_epic(area, sc):
    engines = [i.identifier for i in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "BLENDER_EEVEE_NEXT"
    sp = area.spaces.active
    sp.shading.type = "RENDERED"
    try:
        sp.shading.use_compositor = "ALWAYS"
    except Exception:
        pass
    sp.overlay.show_overlays = False
    sc.frame_start, sc.frame_end = 1, 240
    sc.render.fps = 30
    try:   # Standard keeps the atlas colours as painted (AgX washed the orange legs out)
        sc.view_settings.view_transform = "Standard"
        sc.view_settings.look = "Medium High Contrast"
    except Exception:
        pass
    r3d = sp.region_3d
    r3d.view_perspective = "PERSP"
    r3d.view_location = (0.0, -0.8, 4.3)
    r3d.view_distance = 24.0
    r3d.view_rotation = Vector((0.85, -1.0, 0.30)).normalized().to_track_quat("Z", "Y")
    return {"engine": sc.render.engine}


def camera(sc, lens=50, dist=37.0):
    """a 50 mm camera needs about twice the viewport distance (the viewport lens frames like 25 mm)"""
    cd = bpy.data.cameras.new("Aura_cam")
    cd.lens = lens
    ob = _link(sc, bpy.data.objects.new("Aura_cam (mock-up)", cd))
    tgt = Vector((0.0, -1.2, 4.9))
    ob.location = tgt + Vector((-0.849, -0.459, 0.262)).normalized() * dist
    ob.rotation_euler = (tgt - ob.location).normalized().to_track_quat("-Z", "Y").to_euler()
    sc.camera = ob
    return ob.name
