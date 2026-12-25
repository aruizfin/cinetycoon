"""Readability test for picking which Rares become game models: each candidate in its game pose (hero=False) with
the p12 rebuilt look, seen the way a guest is seen in the game (from above: front 3/4, back 3/4, side), so the sheet
can show them at phone size. job.json: {"glowup_dir": ..., "ids": [...], "out": ..., "res": 360, "samples": 20,
"threads": 3}"""
import bpy, sys, os, json, math, time
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
JOB = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
sys.path.insert(0, JOB["glowup_dir"])
import glowup

VIEWS = {"front34": (0.55, -0.75, 0.62), "back34": (-0.45, 0.8, 0.75), "side": (1.0, -0.05, 0.55)}


def low_priority():
    try:
        import ctypes
        k32 = ctypes.windll.kernel32
        k32.GetCurrentProcess.restype = ctypes.c_void_p
        k32.SetPriorityClass.argtypes = (ctypes.c_void_p, ctypes.c_uint32)
        return bool(k32.SetPriorityClass(k32.GetCurrentProcess(), 0x00004000))
    except Exception:
        return False


def extent(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    lo = Vector((1e9, 1e9, 1e9))
    hi = -lo
    for o in objs:
        if o.type not in ("MESH", "CURVE", "FONT") or "_aura_" in o.name or o.hide_render:
            continue
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        for v in me.vertices:
            p = o.matrix_world @ v.co
            lo = Vector(map(min, lo, p))
            hi = Vector(map(max, hi, p))
        ev.to_mesh_clear()
    return lo, hi


def setup(sc):
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.render.threads_mode = "FIXED"
    sc.render.threads = int(JOB.get("threads", 3))
    sc.cycles.samples = int(JOB.get("samples", 20))
    sc.cycles.use_denoising = True
    sc.render.resolution_x = sc.render.resolution_y = int(JOB.get("res", 360))
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.6, 0.6, 0.66, 1.0)
    bg.inputs["Strength"].default_value = 0.7
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.2
    sun.data.angle = 0.3
    sun.rotation_euler = Vector((0.35, -0.6, 1.0)).normalized().to_track_quat("Z", "Y").to_euler()
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.type = "ORTHO"
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def main():
    out = JOB["out"]
    os.makedirs(out, exist_ok=True)
    log = open(os.path.join(out, "_log_guestview.txt"), "w", encoding="utf-8", buffering=1)
    log.write("low priority: %s\n" % low_priority())
    glowup.FUNNIER, glowup.BEAUTY, glowup.ALIVE, glowup.REBUILD = True, True, True, bool(JOB.get("rebuild", True))
    for cid in JOB["ids"]:
        t0 = time.time()
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = bpy.context.scene
        glowup._MATS.clear()
        glowup.RECOLOR = dict(glowup.BEAUTY_PALETTES.get(cid, {}))
        c = glowup.Creature(cid)
        info = glowup.BUILDERS[cid](c, hero=False)
        glowup.RECOLOR = {}
        bpy.context.view_layer.update()
        if cid not in glowup.PLUSH_DONE:
            glowup.plush_merge(c)
        lo, hi = extent(c.objs)
        glowup.beautify_materials(hi.z)
        cam = setup(sc)
        lo, hi = extent(c.objs)
        ctr = (lo + hi) / 2
        size = max(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)
        cam.data.ortho_scale = size * 1.18
        for vn, d in VIEWS.items():
            d = Vector(d).normalized()
            cam.location = ctr + d * 40.0
            cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(out, "%s_%s.png" % (cid, vn))
            bpy.ops.render.render(write_still=True)
        log.write("%s height %.2f width %.2f depth %.2f, %.1f s\n" % (cid, hi.z - lo.z, hi.x - lo.x, hi.y - lo.y, time.time() - t0))
    log.write("done\n")


main()
