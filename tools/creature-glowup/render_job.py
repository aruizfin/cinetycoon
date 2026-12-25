"""Render driver for the creature glow-up. Reads job.json next to this file.

job.json: {"mode": "cards" | "lineup" | "stats", "tag": "p1", "only": [ids] (optional),
           "res": 1100, "samples": 96, "out": <renders dir>, "blend": <blend dir>}
Run headless:  blender -b --factory-startup --python render_job.py
"""
import bpy, sys, os, json, math, time, traceback
from mathutils import Vector, Matrix, Euler

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import importlib
import glowup
importlib.reload(glowup)
from bpy_extras.object_utils import world_to_camera_view

JOB = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
glowup.FUNNIER = bool(JOB.get("funnier", True))   # "funnier": false rebuilds the pass-3 look of wave 1
glowup.BEAUTY = bool(JOB.get("beauty", False))    # "beauty": true is the p9 beauty pass (D-077)
glowup.ALIVE = bool(JOB.get("alive", False))      # "alive": true adds the "more alive" poses and effects (tag p10)
glowup.REBUILD = bool(JOB.get("rebuild", False))  # "rebuild": true swaps in the hand-rebuilt shapes (Epics tag p11, Rares p12)
glowup.PELL_EYES = str(JOB.get("pell_eyes", "amber"))   # Pellicano eye option: amber, bright, button, stars, cool
# "cpu": true renders on the CPU with "threads" threads (Studio keeps the GPU for its frame-rate tests);
# "low_priority": true drops this Blender process to below-normal priority
CPU = bool(JOB.get("cpu", False))
THREADS = int(JOB.get("threads", 0))
for _d in (JOB["out"], JOB.get("blend") or JOB["out"]):
    os.makedirs(_d, exist_ok=True)
LOG = open(os.path.join(JOB["out"], "_log_%s_%s.txt" % (JOB["mode"], JOB["tag"])), "w", buffering=1, encoding="utf-8")


def log(*a):
    LOG.write(" ".join(str(x) for x in a) + "\n")
    LOG.flush()


if JOB.get("low_priority"):
    try:
        import ctypes
        _k32 = ctypes.windll.kernel32
        # GetCurrentProcess returns a 64-bit pseudo-handle: ctypes' default int return truncates it and the call then
        # fails silently (found 2026-12-25: renders were still at normal priority), so declare the real types
        _k32.GetCurrentProcess.restype = ctypes.c_void_p
        _k32.SetPriorityClass.argtypes = (ctypes.c_void_p, ctypes.c_uint32)
        if _k32.SetPriorityClass(_k32.GetCurrentProcess(), 0x00004000):   # BELOW_NORMAL
            log("priority: below normal")
        else:
            log("priority not changed: SetPriorityClass failed")
    except Exception as _e:
        log("priority not changed:", _e)

RIM = {"RARE": "#4FA3FF", "EPIC": "#B36BFF", "LEGENDARY": "#FFC93C", "COMMON": "#C9CEDC"}
# beauty pass: the Legendary's rims are the warm white of D-047's projector light (FFF4D6). Sky-blue rims turned yellow
# bodies olive; the sky blue lives in the aura (ring, light shaft, stars) instead.
RIM_B = {"RARE": "#4FA3FF", "EPIC": "#B36BFF", "LEGENDARY": "#FFF4D6", "COMMON": "#C9CEDC"}


def fresh_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    glowup.reset_materials()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    if CPU:
        sc.cycles.device = "CPU"
        if THREADS > 0:
            sc.render.threads_mode = "FIXED"
            sc.render.threads = THREADS
    else:
        try:
            prefs = bpy.context.preferences.addons["cycles"].preferences
            prefs.compute_device_type = "OPTIX"
            prefs.get_devices()
            for d in prefs.devices:
                d.use = d.type == "OPTIX"
            sc.cycles.device = "GPU"
        except Exception as e:
            log("gpu setup failed, CPU:", e)
    sc.cycles.samples = JOB.get("samples", 96)
    sc.cycles.use_adaptive_sampling = True
    if JOB.get("noise"):
        sc.cycles.adaptive_threshold = float(JOB["noise"])
    sc.cycles.use_denoising = True
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE" if CPU else "OPTIX"
    except Exception:
        pass
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "AgX"
    for look in ("AgX - Punchy", "Punchy", "AgX - Medium High Contrast"):
        try:
            sc.view_settings.look = look
            break
        except Exception:
            continue
    if JOB.get("view"):   # e.g. "Khronos PBR Neutral": keeps saturated toy colours that AgX turns beige
        try:
            sc.view_settings.view_transform = JOB["view"]
            sc.view_settings.look = "None"
        except Exception as _e:
            log("view transform not set:", _e)
    w = bpy.data.worlds.new("World")
    sc.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = glowup.hexcol("#C8D2EA")
    bg.inputs["Strength"].default_value = 0.45
    return sc


def floor(sc):
    me = bpy.data.meshes.new("floor")
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=200)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("ShadowCatcher", me)
    sc.collection.objects.link(ob)
    ob.is_shadow_catcher = True
    return ob


def add_light(sc, name, kind, loc, target, energy, color="#FFFFFF", size=6.0):
    ld = bpy.data.lights.new(name, kind)
    ld.energy = energy
    ld.color = glowup.hexcol(color)[:3]
    if kind == "AREA":
        ld.shape = "DISK"
        ld.size = size
    ob = bpy.data.objects.new(name, ld)
    sc.collection.objects.link(ob)
    ob.location = loc
    d = (Vector(target) - Vector(loc)).normalized()
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    return ob


def geo_objects(objs):
    return [o for o in objs if o.type in ("MESH", "CURVE", "FONT")]


def _world_box(oe):
    """World-space corner points of one evaluated object. Curves (tubes) report a padded bound_box in
    Blender 5.x, which made thin parts like antennae shrink the card framing, so measure their real mesh."""
    if oe.type in ("CURVE", "FONT"):
        try:
            me = oe.to_mesh()
            mw = oe.matrix_world
            ps = [mw @ v.co for v in me.vertices]
            oe.to_mesh_clear()
            if ps:
                lo = Vector((min(p.x for p in ps), min(p.y for p in ps), min(p.z for p in ps)))
                hi = Vector((max(p.x for p in ps), max(p.y for p in ps), max(p.z for p in ps)))
                return [Vector((x, y, z)) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]
        except Exception:
            pass
    return [oe.matrix_world @ Vector(c) for c in oe.bound_box]


def bbox(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in geo_objects(objs):
        for p in _world_box(o.evaluated_get(dg)):
            lo = Vector((min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)))
            hi = Vector((max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z)))
    return lo, hi


def exact_extent(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in geo_objects(objs):
        oe = o.evaluated_get(dg)
        try:
            me = oe.to_mesh()
        except Exception:
            continue
        mw = oe.matrix_world
        for v in me.vertices:
            p = mw @ v.co
            lo = Vector((min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)))
            hi = Vector((max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z)))
        oe.to_mesh_clear()
    return lo, hi


def tri_count(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    n = 0
    for o in geo_objects(objs):
        oe = o.evaluated_get(dg)
        try:
            me = oe.to_mesh()
            n += sum(len(p.vertices) - 2 for p in me.polygons)
            oe.to_mesh_clear()
        except Exception:
            pass
    return n


def corners(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in geo_objects(objs):
        pts.extend(_world_box(o.evaluated_get(dg)))
    return pts


def frame_camera(sc, cam, objs, direction, lens=55, fill=0.80, iters=4):
    cam.data.lens = lens
    lo, hi = bbox(objs)
    target = (lo + hi) / 2
    dist = (hi - lo).length * 1.6
    d = Vector(direction).normalized()
    pts = corners(objs)
    for _ in range(iters):
        cam.location = target + d * dist
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()
        xs, ys = [], []
        for p in pts:
            v = world_to_camera_view(sc, cam, p)
            xs.append(v.x)
            ys.append(v.y)
        span = max(max(xs) - min(xs), max(ys) - min(ys))
        cx, cy = (max(xs) + min(xs)) / 2 - 0.5, (max(ys) + min(ys)) / 2 - 0.5
        # re-centre: move target along the camera's right/up axes
        right = cam.matrix_world.to_3x3() @ Vector((1, 0, 0))
        up = cam.matrix_world.to_3x3() @ Vector((0, 1, 0))
        fov = 2 * math.atan(18.0 / lens)
        world_w = 2 * dist * math.tan(fov / 2)
        target = target + right * (cx * world_w) + up * (cy * world_w)
        dist = dist * span / fill
    cam.location = target + d * dist
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    bpy.context.view_layer.update()
    return target, dist


def light_rig(sc, target, radius, rarity, projector=False):
    t = Vector(target)
    r = max(radius, 3.0)
    k = (r * 3.2) ** 2
    rims = RIM_B if glowup.BEAUTY else RIM
    rk = 1.35 if glowup.BEAUTY else 1.0   # beauty pass: stronger coloured rims, the creature's aura in the light
    add_light(sc, "Key", "AREA", t + Vector((-1.1, -1.6, 1.3)) * r * 2.2, t, 9.0 * k / 4, "#FFF1DE", size=r * 1.6)
    add_light(sc, "Fill", "AREA", t + Vector((1.8, -1.2, 0.4)) * r * 2.2, t, 3.0 * k / 4, "#D8E6FF", size=r * 2.0)
    add_light(sc, "Rim", "AREA", t + Vector((0.6, 2.2, 1.6)) * r * 2.2, t, 11.0 * k / 4 * rk, rims.get(rarity, "#FFFFFF"), size=r * 1.2)
    add_light(sc, "Rim2", "AREA", t + Vector((-1.6, 1.6, 0.9)) * r * 2.2, t, 6.0 * k / 4 * rk, rims.get(rarity, "#FFFFFF"), size=r * 1.0)
    add_light(sc, "Top", "AREA", t + Vector((0, 0, 2.6)) * r * 2.2, t, 3.0 * k / 4, "#FFFFFF", size=r * 2.5)
    if projector:   # D-047: the Legendary's warm white spotlight from straight above
        sp = add_light(sc, "Projector", "SPOT", t + Vector((0.0, 0.0, 3.0)) * r * 2.2, t, 7.0 * k / 4, "#FFF4D6")
        sp.data.spot_size = 34 * glowup.D2R
        sp.data.spot_blend = 0.6


def camera(sc, name="Cam"):
    cd = bpy.data.cameras.new(name)
    cd.clip_end = 1000
    ob = bpy.data.objects.new(name, cd)
    sc.collection.objects.link(ob)
    sc.camera = ob
    return ob


def save_blend(path):
    bpy.ops.wm.save_as_mainfile(filepath=path, copy=True, compress=True)


def do_cards():
    meta = {}
    mpath = os.path.join(JOB["out"], "cards_%s.json" % JOB["tag"])
    if os.path.exists(mpath):   # several jobs may fill one pass: keep the cards earlier jobs wrote
        try:
            meta = json.load(open(mpath, encoding="utf-8"))
        except Exception:
            meta = {}
    for cid in JOB.get("only") or glowup.ORDER:
        try:
            meta[cid] = do_card(cid)
        except Exception:   # one broken creature must not stop a long batch
            log(cid, "FAILED\n" + traceback.format_exc())
    json.dump(meta, open(mpath, "w", encoding="utf-8"), indent=1, ensure_ascii=False)


def do_card(cid):
    if True:
        t0 = time.time()
        sc = fresh_scene()
        sc.render.resolution_x = sc.render.resolution_y = JOB.get("res", 1100)
        c = glowup.Creature(cid)
        glowup.RECOLOR = dict(glowup.BEAUTY_PALETTES.get(cid, {})) if glowup.BEAUTY else {}
        if glowup.RECOLOR:
            glowup._MATS.clear()   # cached materials from an earlier creature must not skip the new palette
        try:
            info = glowup.BUILDERS[cid](c, hero=True)
        finally:
            glowup.RECOLOR = {}
        sc.view_settings.exposure = info.get("exposure", 0.0)
        bpy.context.view_layer.update()
        if glowup.BEAUTY and JOB.get("plush", True) and cid not in glowup.PLUSH_DONE:
            log(cid, "plush: %d parts merged into seamless bodies" % glowup.plush_merge(c))
        floor(sc)
        cam = camera(sc)
        fobjs = [o for o in c.objs if "_aura_" not in o.name] or c.objs   # a builder's own soft glow doesn't zoom the camera out
        if JOB.get("frame_only"):   # a close-up test: frame only the parts whose names contain these words
            fobjs = [o for o in c.objs if any(k in o.name for k in JOB["frame_only"])] or c.objs
        target, dist = frame_camera(sc, cam, fobjs, info.get("cam", (0.62, -1.0, 0.30)), lens=55, fill=0.80)
        lo, hi = bbox(c.objs)
        light_rig(sc, target, (hi - lo).length / 2, info["rarity"],
                  projector=glowup.BEAUTY and info["rarity"] == "LEGENDARY")
        if glowup.BEAUTY:
            nm = glowup.beautify_materials(hi.z)
            na = glowup.add_aura(c, info["rarity"], info.get("cam", (0.62, -1.0, 0.30)), lo, hi)
            log(cid, "beauty: %d materials, %d aura pieces" % (nm, na))
        sc.render.filepath = os.path.join(JOB["out"], "%s_hero_%s.png" % (cid, JOB["tag"]))
        bpy.ops.render.render(write_still=True)
        save_blend(os.path.join(JOB["blend"], "%s_glowup_%s.blend" % (cid, JOB["tag"])))
        log(cid, "card rendered in %.1fs" % (time.time() - t0))
        return info


def do_lineup():
    sc = fresh_scene()
    sc.render.resolution_x = JOB.get("res_x", 3600)
    sc.render.resolution_y = JOB.get("res_y", 1350)
    sc.view_settings.exposure = JOB.get("exposure", 0.0)
    ids = ["Avatar"] + list(JOB.get("ids") or glowup.ORDER)
    cursor = 0.0
    gap = JOB.get("gap", 1.4)
    entries = []
    allobjs = []
    turn = JOB.get("turn", 22)
    for cid in ids:
        c = glowup.Creature(cid)
        info = glowup.BUILDERS[cid](c, hero=False) or {"rarity": "COMMON", "name": "Avatar (5 studs)", "gag": ""}
        bpy.context.view_layer.update()
        lo, hi = exact_extent(c.objs)
        stats = {"height": round(hi.z - lo.z, 2), "width": round(hi.x - lo.x, 2), "depth": round(hi.y - lo.y, 2),
                 "tris": tri_count(c.objs), "parts": len(geo_objects(c.objs))}
        c.root.rotation_euler = Euler((0, 0, turn * glowup.D2R))
        bpy.context.view_layer.update()
        lo, hi = bbox(c.objs)
        c.root.location = Vector((cursor - lo.x, 0, 0))
        bpy.context.view_layer.update()
        lo, hi = bbox(c.objs)
        cursor = hi.x + gap
        entries.append({"id": cid, "info": info, "stats": stats, "obj": c})
        allobjs += c.objs
        log(cid, stats)
    floor(sc)
    cam = camera(sc)
    cam.data.type = "ORTHO"
    lo, hi = bbox(allobjs)
    aspect = sc.render.resolution_x / sc.render.resolution_y
    ortho = max((hi.x - lo.x) * 1.07, aspect * hi.z / 0.60)
    V = ortho / aspect
    # feet about 72 % down the frame, room for name labels underneath
    center = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, 0.22 * V))
    elev = 8 * glowup.D2R
    d = Vector((0, -math.cos(elev), math.sin(elev)))
    cam.location = center + d * 80
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    cam.data.ortho_scale = ortho
    bpy.context.view_layer.update()
    light_rig(sc, center, (hi - lo).length / 3, "LEGENDARY")
    for L in ("Rim", "Rim2"):
        bpy.data.objects[L].data.color = glowup.hexcol("#B9C7FF")[:3]
    if glowup.BEAUTY:
        log("beauty: %d materials" % glowup.beautify_materials())
    bpy.context.view_layer.update()
    out = []
    for e in entries:
        lo_, hi_ = bbox(e["obj"].objs)
        foot = world_to_camera_view(sc, cam, Vector(((lo_.x + hi_.x) / 2, (lo_.y + hi_.y) / 2, lo_.z)))
        top = world_to_camera_view(sc, cam, Vector(((lo_.x + hi_.x) / 2, (lo_.y + hi_.y) / 2, hi_.z)))
        out.append({"id": e["id"], "name": e["info"]["name"], "rarity": e["info"]["rarity"], "stats": e["stats"],
                    "x": foot.x, "foot_y": 1 - foot.y, "top_y": 1 - top.y})
    sc.render.filepath = os.path.join(JOB["out"], "LINEUP_%s.png" % JOB["tag"])
    bpy.ops.render.render(write_still=True)
    json.dump({"res": [sc.render.resolution_x, sc.render.resolution_y], "items": out},
              open(os.path.join(JOB["out"], "lineup_%s.json" % JOB["tag"]), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    save_blend(os.path.join(JOB["blend"], "LINEUP_glowup_%s.blend" % JOB["tag"]))


try:
    log("job", JOB)
    if JOB["mode"] == "cards":
        do_cards()
    elif JOB["mode"] == "lineup":
        do_lineup()
    log("done")
except Exception:
    log(traceback.format_exc())
LOG.close()
