"""Game-ready Ciak Ciak Pellicano v02 (beauty pass, D-077 PROPOSED, [MVP]).

Same 11-bone skeleton, size, atlas layout and 1024 texture as v01 (gameready/v01/Pellicano_Atlas_v01.png), so in Roblox
only the mesh would change. What is new: a round pear body instead of two boxes (no more "white box" from behind),
plump folded wings that wrap the body with four fanned black-tipped primaries and a scalloped hem of coverts, a fanned
five-feather tail, a rounder head and a cream bib. Built on lowpoly_pellicano.py (keep both in one folder).

Headless:  run-blender.ps1 -Script lowpoly_pellicano_v02.py -Job '{...}'   (job.json next to this file)
job.json: {"version": "v02", "out": <dir>, "atlas": <png>, "layout": <json>, "export": true, "render": true,
           "res": 800, "samples": 48, "threads": 4}
Renders on the CPU at below-normal priority, so a Studio playtest keeps the GPU.
"""
import bpy, bmesh, math, os, sys, json, time
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import lowpoly_pellicano as lp
from lowpoly_pellicano import M, D2R, FEATHER, ORANGE, BLACK

GROUPS_V2 = ["legs", "body", "wings", "tail", "head", "face", "beak", "props"]

# visible body profile (z, radius) and its forward lean: shared by the belly, the chest and the bib
BELLY = [(1.95, 0.0), (2.08, 0.75), (2.3, 1.18), (2.6, 1.48), (2.95, 1.66), (3.35, 1.72), (3.75, 1.66), (4.1, 1.52),
         (4.3, 1.40), (4.45, 1.10), (4.5, 0.0)]
CHEST = [(3.7, 1.45), (4.0, 1.50), (4.3, 1.45), (4.6, 1.30), (4.9, 1.10), (5.15, 0.88), (5.35, 0.70), (5.42, 0.0)]
SY = 0.94   # a little flatter front to back


def lean(z):
    """Body centre along Y: upright below the wings, leaning toward the neck above."""
    return 0.1 if z <= 3.4 else 0.1 - 0.65 * min(1.0, (z - 3.4) / 2.0)


def prof_r(profile, z):
    for (z0, r0), (z1, r1) in zip(profile, profile[1:]):
        if z0 <= z <= z1:
            return r0 + (r1 - r0) * (z - z0) / max(1e-6, z1 - z0)
    return 0.0


# ------------------------------------------------------------------ new primitives
def bm_lathe(profile, seg, sx=1.0, sy=SY, yc=lean, a0=0.0, a1=360.0, scale=1.0):
    """Surface of revolution around Z. profile = [(z, r)] bottom to top; r = 0 is a pole. Angle 0 = front (-Y),
    growing toward +X. a1 - a0 < 360 makes an open shell (the bib). Faces point away from the axis."""
    bm = bmesh.new()
    full = (a1 - a0) >= 359.9
    n = seg if full else seg + 1
    rings = []
    for z, r in profile:
        y0 = yc(z)
        r *= scale
        if r <= 1e-5:
            rings.append([bm.verts.new((0.0, y0, z))])
            continue
        rings.append([bm.verts.new((r * sx * math.sin((a0 + (a1 - a0) * k / seg) * D2R),
                                    y0 - r * sy * math.cos((a0 + (a1 - a0) * k / seg) * D2R), z)) for k in range(n)])
    span = (lambda ring: len(ring)) if full else (lambda ring: len(ring) - 1)
    for A, B in zip(rings, rings[1:]):
        if len(A) == 1 and len(B) > 1:
            for k in range(span(B)):
                bm.faces.new((A[0], B[(k + 1) % len(B)], B[k]))
        elif len(B) == 1 and len(A) > 1:
            for k in range(span(A)):
                bm.faces.new((A[k], A[(k + 1) % len(A)], B[0]))
        elif len(A) > 1 and len(B) > 1:
            for k in range(span(A)):
                k2 = (k + 1) % len(A)
                bm.faces.new((A[k], A[k2], B[k2], B[k]))
    for f in bm.faces:   # outward: away from the lathe axis at the face's height
        c = f.calc_center_median()
        if f.normal.dot(c - Vector((0.0, yc(c.z), c.z))) < 0:
            f.normal_flip()
    bm.normal_update()
    return bm


def bm_plump(r, seg, rings, bend=0.0):
    """An ellipsoid whose rings run along local Y (its length), bent so both ends curve toward -X by `bend` * y^2:
    a folded wing that wraps a round body."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    for v in bm.verts:
        x, y, z = v.co
        v.co = Vector((x * r[0], z * r[1], y * r[2]))   # poles on Y (a mirror: normals fixed below)
        v.co.x -= bend * v.co.y * v.co.y
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def quill_outline(L, w, n=5, asym=0.15, root=0.18):
    """A real feather's outline in local (x, z): quill root at the top (z = 0), pointed tip at z = -L, widest a little
    below the root, one vane wider than the other. The tip is the low end, so the PRIM strip paints it black."""
    right, left = [], []
    for i in range(n + 1):
        t = i / n
        hw = 0.5 * w * (root + (1.0 - root) * math.sin(math.pi * t ** 0.85) ** 0.75) * (1.0 - t ** 6)
        right.append((hw * (1 + asym), -t * L))
        if 0 < i < n:
            left.append((-hw * (1 - asym), -t * L))
    return right + list(reversed(left))


def bm_prism(pts, depth):
    """Flat piece: an (x, z) outline extruded along Y, centred (y = +-depth/2)."""
    bm = bmesh.new()
    fr = [bm.verts.new((x, -depth / 2, z)) for x, z in pts]
    bk = [bm.verts.new((x, depth / 2, z)) for x, z in pts]
    bm.faces.new(fr)
    bm.faces.new(list(reversed(bk)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((fr[i], fr[j], bk[j], bk[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def frame(root, tip_dir, face_dir):
    """Matrix for a quill: local -Z (root to tip) along tip_dir, local Y (its flat face) toward face_dir."""
    d = Vector(tip_dir).normalized()
    n = Vector(face_dir)
    n = (n - n.dot(d) * d).normalized()
    z = -d
    x = n.cross(z).normalized()
    m = Matrix.Identity(4)
    for i in range(3):
        m[i][0], m[i][1], m[i][2], m[i][3] = x[i], n[i], z[i], root[i]
    return m


def quill(b, name, bone, root, tip_dir, face_dir, L, w, depth, paint, asym=0.15):
    return b.part(name, bone, bm_prism(quill_outline(L, w, asym=asym), depth), paint, frame(root, tip_dir, face_dir),
                  smooth=False)


# ------------------------------------------------------------------ v02 groups (others come from v01 unchanged)
_v01_group = lp.build_group


def build_group_v2(b, g):
    if g == "body":
        b.part("belly", "Hips", bm_lathe(BELLY, 16), ("vgrad", "BODY"), Matrix.Identity(4))
        b.part("chest", "Spine", bm_lathe(CHEST, 16), FEATHER, Matrix.Identity(4))
        bib = [(z, prof_r(BELLY, z)) for z in (2.35, 2.75, 3.15, 3.55, 3.85, 4.08)]
        b.part("bib", "Hips", bm_lathe(bib, 6, a0=-50, a1=50, scale=1.025), ("solid", "CHEST"), Matrix.Identity(4))
        b.box("neck", "Neck", (1.25, 1.25, 1.4), (0, -0.75, 5.45), FEATHER, bevel=0.5, segs=2)
    elif g == "wings":
        for s, n in ((1, "Left"), (-1, "Right")):
            arm = n + "Arm"
            # plump folded wing, bent round the body, back end lower (pitch), top leaning in
            b.part("wing" + n, arm, bm_plump((0.36, 1.38, 1.12), 12, 8, bend=0.35 * s), ("vgrad", "WING"),
                   M((1.55 * s, 0.2, 3.9), (-20, -6 * s, 0)))
            # four primaries fanned out of the wing's back end, black tips, tips closing toward the tail
            for k, (yr, zr, a, L) in enumerate(((1.05, 3.45, 10, 1.75), (0.85, 3.25, 21, 1.7), (0.62, 3.07, 32, 1.55),
                                                 (0.38, 2.93, 43, 1.38))):
                d = (-s * 0.22, math.cos(a * D2R), -math.sin(a * D2R))
                quill(b, "prim%s%d" % (n, k), arm, (1.47 * s, yr, zr), d, (s, 0, 0.15), L, 0.46, 0.1, ("vgrad", "PRIM"),
                      asym=0.15 * s)
            # a scalloped hem of coverts along the wing's lower edge
            for k, (yr, zr, a) in enumerate(((-0.35, 3.3, 74), (0.12, 3.17, 66), (0.58, 3.02, 58))):
                d = (s * 0.12, math.cos(a * D2R), -math.sin(a * D2R))
                quill(b, "covert%s%d" % (n, k), arm, (1.7 * s, yr, zr), d, (s, 0, 0.3), 0.78, 0.56, 0.08,
                      ("vgrad", "WING"), asym=0.1 * s)
    elif g == "tail":
        # five tail feathers fanned out behind, pointing back and up, black tips like the primaries
        up = Vector((0.0, math.cos(32 * D2R), math.sin(32 * D2R)))
        for k, (x0, yaw, L) in enumerate(((0.4, -34, 1.3), (0.2, -17, 1.5), (0.0, 0, 1.62), (-0.2, 17, 1.5),
                                           (-0.4, 34, 1.3))):
            dk = Matrix.Rotation(yaw * D2R, 3, "Z") @ up
            quill(b, "tail%d" % k, "Tail", (x0, 1.36, 3.72), dk, (0, -0.45, 1.0), L, 0.56, 0.1, ("vgrad", "PRIM"),
                  asym=0.0)
    elif g == "head":
        b.box("head", "Head", (2.5, 2.4, 2.35), (0, -0.85, 6.65), FEATHER, bevel=0.88, segs=3)
    elif g == "face":
        for s, n in ((1, "Left"), (-1, "Right")):
            b.ball("patch" + n, "Head", (0.62, 0.2, 0.62), (0.66 * s, -1.99, 7.08), ("solid", "PATCH"), seg=12, rings=6)
            r = 0.46
            b.ball("eye" + n, "Head", (r, 0.25, r), (0.66 * s, -2.07, 7.08), ("disc", r, s < 0, "xz", "eye"), seg=14, rings=9)
            # brows sit lower on the rounder head (the old spot is on the curve and would float)
            b.box("brow" + n, "Head", (0.92, 0.5, 0.2), (0.66 * s, -1.98, 7.56), BLACK, rot=(0, -20 * s, 0), bevel=0.08,
                  segs=1)
    else:
        _v01_group(b, g)


lp.build_group = build_group_v2


# ------------------------------------------------------------------ CPU renders at low priority
THREADS = 4
_v01_setup = lp.setup_render


def setup_cpu(sc, res, samples):
    _v01_setup(sc, res, samples)
    sc.cycles.device = "CPU"
    sc.render.threads_mode = "FIXED"
    sc.render.threads = THREADS
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass


lp.setup_render = setup_cpu


def low_priority():
    try:
        import ctypes
        k32 = ctypes.windll.kernel32
        # a 64-bit pseudo-handle: without these types ctypes truncates it and the call fails silently
        k32.GetCurrentProcess.restype = ctypes.c_void_p
        k32.SetPriorityClass.argtypes = (ctypes.c_void_p, ctypes.c_uint32)
        return bool(k32.SetPriorityClass(k32.GetCurrentProcess(), 0x00004000))   # BELOW_NORMAL
    except Exception:
        return False


def main():
    global THREADS
    job = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
    out = job["out"]
    os.makedirs(out, exist_ok=True)
    ver = job.get("version", "v02")
    THREADS = int(job.get("threads", 4))
    log = open(os.path.join(out, "_log_gameready_%s.txt" % ver), "w", encoding="utf-8", buffering=1)
    log.write("priority below normal: %s\n" % low_priority())
    t0 = time.time()
    try:
        sc, coll = lp.new_scene("Pellicano_%s" % ver, live=False)
        coll.name = "Pellicano_%s" % ver
        atlas = lp.load_atlas(job["layout"])
        body, rig = lp.build_all(sc, coll, atlas, job["atlas"], groups=GROUPS_V2)
        st = lp.stats(body)
        st["bones"] = [bn.name for bn in rig.data.bones]
        st["bone_heads"] = {bn.name: [round(c, 3) for c in bn.head_local] for bn in rig.data.bones}
        json.dump(st, open(os.path.join(out, "stats_%s.json" % ver), "w"), indent=1)
        log.write("stats %s\n" % json.dumps(st))
        if job.get("export", True):
            fbx = os.path.join(out, "Creature_Pellicano_%s.fbx" % ver)
            lp.export_fbx(body, rig, fbx)
            log.write("fbx %s %d bytes\n" % (fbx, os.path.getsize(fbx)))
        blend = os.path.join(out, "Pellicano_%s.blend" % ver)
        if os.path.exists(blend):
            raise RuntimeError("refusing to overwrite " + blend)
        bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
        log.write("blend %s\n" % blend)
        if job.get("render", True):
            views = [("34", (0.95, -0.8, 0.3), 30.0), ("front", (0.0, -1.0, 0.12), 30.0),
                     ("side", (1.0, 0.0, 0.1), 32.0), ("back34", (-0.8, 0.9, 0.35), 30.0)]
            views = [v for v in views if v[0] in job.get("views", [v[0] for v in views])]
            files = lp.render_views(sc, out, ver, job.get("res", 800), job.get("samples", 48), views)
            log.write("renders %s\n" % files)
        log.write("done in %.1f s\n" % (time.time() - t0))
    except Exception:
        import traceback
        log.write(traceback.format_exc())
        raise


if __name__ == "__main__" and bpy.app.background:
    main()
