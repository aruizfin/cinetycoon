"""Game-ready Ciak Ciak Pellicano v02 with five eye options (2026-12-25, for Andres to pick; nothing is uploaded).

Andres likes the beauty-pass Pellicano "but the eyes not so much" and does not know what he would change. This builds
the v02 game model (lowpoly_pellicano_v02.py) with the same five eye looks as the card art (glowup.py, job key
"pell_eyes"): amber (v02 exactly), bright, button, stars, cool. Only the face group changes (eyes, the orange patch,
brows) plus the eye square of the texture (paint_eye_styles.ps1 repaints it on a copy of the v01 atlas). Same 11 bones,
size, atlas layout and every other triangle.

Options B to E sit each eye on the head's surface normal (found with a ray), slightly deeper, so the bigger eyes hug the
rounder v02 head instead of floating; brows are laid on the surface the same way, below the beret.

Headless:  run-blender.ps1 -Script lowpoly_pellicano_eyes.py -Job '{...}'   (job.json next to this file)
job.json: {"style": "bright", "out": <dir>, "atlas": <png>, "layout": <json>, "export": true, "render": true,
           "res": 700, "samples": 40, "threads": 4}
"""
import bpy, math, os, sys, json, time
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import lowpoly_pellicano as lp
import lowpoly_pellicano_v02 as v2   # importing it switches lp to the v02 groups and to CPU renders
from lowpoly_pellicano import D2R, BLACK

STYLES = ("amber", "bright", "button", "stars", "cool")
# per option: eye radii (x, depth, z), eye height, how far the eye's rim plane sits behind the surface, and the brows
# (size, height, roll in degrees for the left brow; the right one mirrors) or a per-side pair for an uneven look
FACE = {
    "bright": {"eye": (0.48, 0.36, 0.48), "z": 7.07, "sink": 0.1,
               "brow": [((0.74, 0.42, 0.13), 7.6, 8.0), ((0.74, 0.42, 0.13), 7.6, 8.0)]},
    "button": {"eye": (0.39, 0.34, 0.49), "z": 7.06, "sink": 0.08,
               "brow": [((0.6, 0.42, 0.15), 7.59, -10.0), ((0.6, 0.42, 0.15), 7.59, -10.0)]},
    "stars": {"eye": (0.48, 0.36, 0.48), "z": 7.07, "sink": 0.1,
              "brow": [((0.74, 0.42, 0.14), 7.61, 0.0), ((0.74, 0.42, 0.14), 7.61, 0.0)]},
    "cool": {"eye": (0.46, 0.34, 0.46), "z": 7.06, "sink": 0.1,
             "brow": [((0.88, 0.45, 0.17), 7.64, 4.0), ((0.88, 0.45, 0.17), 7.5, -6.0)]},   # near brow raised, far one low
}
STYLE = "amber"
_v02_group = lp.build_group


def head_bvh(b):
    head = next(o for o in b.parts if o.name == b.prefix + "head")
    me = head.data   # the builder bakes each part's transform into its vertices
    return BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons])


def surface(bvh, x, z):
    """Head surface point and outward normal straight in front of (x, z)."""
    loc, nrm, _i, _d = bvh.ray_cast(Vector((x, -8.0, z)), Vector((0.0, 1.0, 0.0)))
    if loc is None:
        raise RuntimeError("no head surface at x=%.2f z=%.2f" % (x, z))
    if nrm.y > 0:
        nrm = -nrm
    return loc, nrm.normalized()


def on_surface(p, n, roll=0.0):
    """Matrix: local -Y along the normal n (front), local Z as close to world up as it can be, rolled about local Y."""
    R = n.to_track_quat("-Y", "Z").to_matrix().to_4x4()
    return Matrix.Translation(p) @ R @ Matrix.Rotation(roll * D2R, 4, "Y")


def build_face(b, style):
    cfg = FACE[style]
    bvh = head_bvh(b)
    rx, ry, rz = cfg["eye"]
    R = max(rx, rz)
    for k, (s, n) in enumerate(((1, "Left"), (-1, "Right"))):
        p, nrm = surface(bvh, 0.66 * s, cfg["z"])
        W = on_surface(p - nrm * cfg["sink"], nrm)
        b.part("eye" + n, "Head", lp.bm_ball((rx, ry, rz), 16, 10), ("disc", R, s < 0, "xz", "eye"), W)
        size, bz, roll = cfg["brow"][k]
        bp, bn = surface(bvh, 0.64 * s, bz)
        embed = 0.13
        W = on_surface(bp + bn * (size[1] / 2 - embed), bn, roll * s)
        bw = min(0.07, min(size) * 0.45)
        b.part("brow" + n, "Head", lp.bm_box(size), BLACK, W, bevel=(bw, 1, "NONE"))


def build_group_eyes(b, g):
    if g == "face" and STYLE != "amber":
        build_face(b, STYLE)
    else:
        _v02_group(b, g)


lp.build_group = build_group_eyes


def render_set(sc, out, tag, res, samples):
    """v02's 3/4 and front views, plus a face close-up, all on the CPU."""
    lp.setup_render(sc, res, samples)
    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = 85
    cam = bpy.data.objects.new("PreviewCam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    files = []
    for vname, target, d, dist in (("34", (0.0, -1.3, 4.15), (0.95, -0.8, 0.3), 30.0),
                                   ("front", (0.0, -1.3, 4.15), (0.0, -1.0, 0.12), 30.0),
                                   ("face", (0.0, -1.9, 6.95), (0.42, -1.0, 0.16), 11.5)):
        d = Vector(d).normalized()
        cam.location = Vector(target) + d * dist
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        fp = os.path.join(out, "Pellicano_%s_%s.png" % (tag, vname))
        sc.render.filepath = fp
        bpy.ops.render.render(write_still=True)
        files.append(fp)
    return files


def main():
    global STYLE
    job = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
    STYLE = job.get("style", "amber")
    if STYLE not in STYLES:
        raise ValueError("style must be one of %s" % (STYLES,))
    out = job["out"]
    os.makedirs(out, exist_ok=True)
    tag = "v02_eyes_%s" % STYLE
    v2.THREADS = int(job.get("threads", 4))
    log = open(os.path.join(out, "_log_%s.txt" % tag), "w", encoding="utf-8", buffering=1)
    log.write("priority below normal: %s\n" % v2.low_priority())
    t0 = time.time()
    try:
        sc, coll = lp.new_scene("Pellicano_%s" % tag, live=False)
        coll.name = "Pellicano_%s" % tag
        atlas = lp.load_atlas(job["layout"])
        body, rig = lp.build_all(sc, coll, atlas, job["atlas"], groups=v2.GROUPS_V2)
        st = lp.stats(body)
        st["style"] = STYLE
        st["bones"] = [bn.name for bn in rig.data.bones]
        json.dump(st, open(os.path.join(out, "stats_%s.json" % tag), "w"), indent=1)
        log.write("stats %s\n" % json.dumps(st))
        if job.get("export", True):
            fbx = os.path.join(out, "Creature_Pellicano_%s.fbx" % tag)
            lp.export_fbx(body, rig, fbx)
            log.write("fbx %s %d bytes\n" % (fbx, os.path.getsize(fbx)))
        blend = os.path.join(out, "Pellicano_%s.blend" % tag)
        if os.path.exists(blend):
            raise RuntimeError("refusing to overwrite " + blend)
        bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
        log.write("blend %s\n" % blend)
        if job.get("render", True):
            files = render_set(sc, out, tag, job.get("res", 700), job.get("samples", 40))
            log.write("renders %s\n" % files)
        log.write("done in %.1f s\n" % (time.time() - t0))
    except Exception:
        import traceback
        log.write(traceback.format_exc())
        raise


if __name__ == "__main__" and bpy.app.background:
    main()
