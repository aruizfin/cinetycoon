"""Headless renders of the aura mock-up (stills from a few angles + a short orbit video).
Reads scripts/job.json: blend, scene, out, res [w,h], samples, frame, outline_px,
views [{name, dir[x,y,z], dist, target[x,y,z], lens}], video {res, frames, start_deg, sweep_deg, dir, dist, target, lens}.
Opens a saved COPY of the scene in a new background Blender, so the open window is never touched."""
import bpy, json, os, math
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
job = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
bpy.ops.wm.open_mainfile(filepath=job["blend"], load_ui=False)
sc = bpy.data.scenes[job["scene"]]
cam = sc.camera
log = {"views": [], "video": None}


def place(cam, target, direction, dist, lens):
    t = Vector(target)
    d = Vector(direction).normalized()
    cam.location = t + d * dist
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens


def outline_px(px):
    tree = sc.compositing_node_group
    n = tree.nodes.get("Outline_dilate") if tree else None
    if n:
        n.inputs["Size"].default_value = int(px)


sc.render.engine = "BLENDER_EEVEE"
sc.eevee.taa_render_samples = int(job.get("samples", 64))
sc.render.film_transparent = False
sc.render.use_compositing = True
os.makedirs(job["out"], exist_ok=True)

# ---- stills
sc.render.resolution_x, sc.render.resolution_y = job["res"]
sc.render.resolution_percentage = 100
sc.render.image_settings.file_format = "PNG"
outline_px(job.get("outline_px", 4))
for v in job.get("views", []):
    place(cam, v["target"], v["dir"], v["dist"], v.get("lens", 50))
    sc.frame_set(int(job.get("frame", 60)))
    path = os.path.join(job["out"], "Pellicano_aura_v01_%s.png" % v["name"])
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True, scene=sc.name)
    log["views"].append(path)

# ---- orbit video
vid = job.get("video")
if vid:
    sc.render.resolution_x, sc.render.resolution_y = vid["res"]
    outline_px(vid.get("outline_px", 3))
    try:
        sc.render.image_settings.media_type = "VIDEO"
    except Exception:
        pass
    sc.render.image_settings.file_format = "FFMPEG"
    ff = sc.render.ffmpeg
    ff.format = "MPEG4"
    ff.codec = "H264"
    try:
        ff.constant_rate_factor = "HIGH"
        ff.ffmpeg_preset = "GOOD"
    except Exception:
        pass
    n = int(vid["frames"])
    sc.frame_start, sc.frame_end = 1, n
    d0 = Vector(vid["dir"])
    elev = math.atan2(d0.z, math.hypot(d0.x, d0.y))
    az0 = math.atan2(d0.y, d0.x) + math.radians(vid.get("start_deg", 0.0))
    sweep = math.radians(vid.get("sweep_deg", 60.0))
    for f in range(1, n + 1):
        t = (f - 1) / max(1, n - 1)
        s = t * t * (3 - 2 * t)  # ease in/out
        az = az0 + sweep * s
        d = Vector((math.cos(elev) * math.cos(az), math.cos(elev) * math.sin(az), math.sin(elev)))
        place(cam, vid["target"], d, vid["dist"], vid.get("lens", 50))
        cam.keyframe_insert("location", frame=f)
        cam.keyframe_insert("rotation_euler", frame=f)
    sc.render.filepath = os.path.join(job["out"], "Pellicano_aura_v01_orbit_")
    bpy.ops.render.render(animation=True, scene=sc.name)
    log["video"] = [f for f in os.listdir(job["out"]) if f.endswith(".mp4")]

with open(os.path.join(job["out"], "_render_log.json"), "w", encoding="utf-8") as fh:
    json.dump(log, fh, indent=1)
