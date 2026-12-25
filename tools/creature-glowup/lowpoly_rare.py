"""Shared helpers for the game-ready Rare creatures (Occhio Occhio Tarsio, Bu Bu Opossum), [Release].

The recipe of the Pellicano, Stellina and Tricheco game models: one skinned mesh on the creature bone set
(src/shared/Logic/CreatureSpec: Root, Hips, Spine, Neck, Head, Mouth, LeftArm, RightArm, LeftLeg, RightLeg, Tail),
one material, one 1024 texture embedded in the FBX, and the Z-forward / Y-up export and bone roll of
lowpoly_pellicano.py (Roblox = (-x, z, y) of Blender).

The body is one plush shape: metaballs frozen into a mesh, mirrored, reduced with X symmetry to the budget, folded
faces relaxed. The texture is painted here with numpy from the body's own surface: every texel of the front and back
maps casts a ray at the body, so markings follow the concept's 3D masks (a belly within so many degrees of the front,
a crown over the face) and a feature hidden behind a snout is not painted onto the snout. Paint and UVs come from the
same planar maps, so they always agree.

Adapted from lowpoly_tricheco.py (plush, tubes, numpy paint) and copied here, so that file can change freely.
"""
import bpy, bmesh, math, os, sys, json, time, random
import numpy as np
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import lowpoly_pellicano as LP

D2R = math.pi / 180.0


# ================================================================== small maths
def smoothstep(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def ell_k(p, c, r):
    return math.sqrt(((p[0] - c[0]) / r[0]) ** 2 + ((p[1] - c[1]) / r[1]) ** 2 + ((p[2] - c[2]) / r[2]) ** 2)


def ell_member(p, c, r, inner=0.85, outer=1.15):
    """1 well inside the ellipsoid, 0 outside, smooth across its skin."""
    return smoothstep(outer, inner, ell_k(p, c, r))


def mir(v, s):
    return Vector((v[0] * s, v[1], v[2]))


def M(loc, rot=(0, 0, 0), scale=None):
    m = Matrix.Translation(Vector(loc)) @ Euler(tuple(r * D2R for r in rot)).to_matrix().to_4x4()
    if scale is not None:
        m = m @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    return m


def frame(z_axis, x_hint, origin):
    z = Vector(z_axis).normalized()
    x = (Vector(x_hint) - z * Vector(x_hint).dot(z)).normalized()
    y = z.cross(x)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = Vector(origin)
    return m


def catmull(P, n_per):
    P = [Vector(p) for p in P]
    out = []
    for i in range(len(P) - 1):
        p0, p1, p2, p3 = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
        for k in range(n_per):
            t = k / n_per
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t))
    out.append(P[-1])
    return out


def norm_top(w, n=3, floor=0.02):
    top = sorted(((v, k) for k, v in w.items() if v > floor), reverse=True)[:n]
    s = sum(v for v, _ in top)
    return {k: v / s for v, k in top}


def take(w, bone, m):
    """Hand a share m of every weight to bone."""
    if m <= 0.0:
        return w
    w = {k: v * (1.0 - m) for k, v in w.items()}
    w[bone] = w.get(bone, 0.0) + m
    return w


# ================================================================== numpy paint (sRGB values)
def hexrgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], dtype=np.float32)


def smooth01(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def ramp(T, stops):
    ts = [t for t, _ in stops]
    cols = np.stack([hexrgb(c) for _, c in stops])
    return np.stack([np.interp(T, ts, cols[:, k]) for k in range(3)], axis=-1).astype(np.float32)


def ell_dist(X, Z, cx, cz, rx, rz, rot=0.0):
    dx, dz = X - cx, Z - cz
    if rot:
        c, s = math.cos(rot), math.sin(rot)
        dx, dz = c * dx + s * dz, -s * dx + c * dz
    return (np.sqrt((dx / rx) ** 2 + (dz / rz) ** 2) - 1.0) * min(rx, rz)


def seg_dist(X, Z, a, b):
    ax, az = a
    vx, vz = b[0] - ax, b[1] - az
    t = np.clip(((X - ax) * vx + (Z - az) * vz) / (vx * vx + vz * vz + 1e-12), 0.0, 1.0)
    return np.hypot(X - ax - t * vx, Z - az - t * vz)


def poly_dist(X, Z, pts):
    d = None
    for a, b in zip(pts, pts[1:]):
        e = seg_dist(X, Z, a, b)
        d = e if d is None else np.minimum(d, e)
    return d


def fill(col, dist, colour, alpha=1.0, soft=0.01):
    """Blend colour where dist < 0 (a signed distance in the same units as soft), with a soft edge. alpha may be an
    array (a mask)."""
    m = np.clip(0.5 - dist / max(soft, 1e-6), 0.0, 1.0) * alpha
    col[...] = col * (1.0 - m[..., None]) + hexrgb(colour) * m[..., None]


def blend(col, m, colour):
    col[...] = col * (1.0 - m[..., None]) + hexrgb(colour) * m[..., None]


def arc_pts(cx, cz, rx, rz, a0, a1, n=14):
    return [(cx + rx * math.cos(a0 + (a1 - a0) * k / (n - 1)), cz + rz * math.sin(a0 + (a1 - a0) * k / (n - 1)))
            for k in range(n)]


def _hash01(i, j, seed):
    n = (i * 374761393 + j * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF).astype(np.float32) / 65535.0


def vnoise(X, Y, freq, seed=0):
    """Smooth value noise in 0..1."""
    x, y = X * freq, Y * freq
    xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    xf, yf = (x - xi).astype(np.float32), (y - yi).astype(np.float32)
    u, v = xf * xf * (3 - 2 * xf), yf * yf * (3 - 2 * yf)
    return (_hash01(xi, yi, seed) * (1 - u) * (1 - v) + _hash01(xi + 1, yi, seed) * u * (1 - v)
            + _hash01(xi, yi + 1, seed) * (1 - u) * v + _hash01(xi + 1, yi + 1, seed) * u * v)


def fur(X, Z, seed=0, streak=4.0, freq=7.0):
    """Combed-fur variation in -1..1: noise stretched along Z (streaks running down the coat) plus a softer layer."""
    a = vnoise(X, Z / streak, freq, seed)
    b = vnoise(X, Z, freq * 0.35, seed + 7)
    return (a * 0.65 + b * 0.35) * 2.0 - 1.0


def ang_deg(X, Y, Z, c, d):
    """Angle in degrees between (P - c) and direction d, per texel."""
    d = Vector(d).normalized()
    dx, dy, dz = X - c[0], Y - c[1], Z - c[2]
    n = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-9
    return np.degrees(np.arccos(np.clip((dx * d.x + dy * d.y + dz * d.z) / n, -1.0, 1.0)))


def ell_k_np(X, Y, Z, c, r):
    return np.sqrt(((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2)


# a 5 x 7 bitmap font for the little bits of text the creatures carry (tickets, labels)
FONT = {
    "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
    "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
    "I": ["###", ".#.", ".#.", ".#.", ".#.", ".#.", "###"],
    "M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
    "N": ["#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#"],
    "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
    "3": ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
    " ": ["..", "..", "..", "..", "..", "..", ".."],
}


def text_bitmap(lines, line_gap=3):
    rows = []
    for li, line in enumerate(lines):
        glyphs = [FONT[ch] for ch in line]
        for r in range(7):
            rows.append(".".join(g[r] for g in glyphs))
        if li < len(lines) - 1:
            rows += [""] * line_gap
    wmax = max(len(r) for r in rows)
    out = np.zeros((len(rows), wmax), bool)
    for i, r in enumerate(rows):
        off = (wmax - len(r)) // 2
        for j, ch in enumerate(r):
            out[i, off + j] = ch == "#"
    return out


def text_mask(U, V, lines, cx, cy, cell, px):
    """Coverage 0..1 of a block of text centred at (cx, cy) (V up), cell = studs per font pixel; 3 x 3 supersampled."""
    bm = text_bitmap(lines)
    hc, wc = bm.shape
    x0, y0 = cx - wc * cell / 2.0, cy + hc * cell / 2.0
    acc = np.zeros(U.shape, np.float32)
    for oy in (-1 / 3.0, 0.0, 1 / 3.0):
        for ox in (-1 / 3.0, 0.0, 1 / 3.0):
            gx = np.floor((U + ox * px - x0) / cell).astype(np.int64)
            gy = np.floor((y0 - (V + oy * px)) / cell).astype(np.int64)
            ok = (gx >= 0) & (gx < wc) & (gy >= 0) & (gy < hc)
            on = np.zeros(U.shape, bool)
            on[ok] = bm[gy[ok], gx[ok]]
            acc += on
    return acc / 9.0


def paint_atlas(path, layout, swatches, strips, regions, img_name, pad=6):
    """Swatch cells, gradient strips, then each region: regions[key] = fn(U, V, w, h) -> (h, w, 3) sRGB, U and V in
    0..1 across the rect (V = 1 at its top), evaluated `pad` texels past its edges too."""
    S = layout["size"]
    A = np.empty((S, S, 4), np.float32)
    A[..., :3] = 0.5
    A[..., 3] = 1.0
    sw = layout["swatch"]
    for i, (n, h) in enumerate(swatches):
        x = sw["x"] + (i % sw["cols"]) * sw["cell"]
        y = sw["y"] + (i // sw["cols"]) * sw["cell"]
        A[y:y + sw["cell"], x:x + sw["cell"], :3] = hexrgb(h)
    st = layout["strips"]
    ys = np.arange(st["y"], st["y"] + st["h"])
    f = np.clip((st["y"] + st["h"] - 1 - st["margin"] - ys) / float(st["h"] - 1 - 2 * st["margin"]), 0.0, 1.0)
    for k, (n, stops) in enumerate(strips):
        x = st["x"] + k * st["w"]
        A[st["y"]:st["y"] + st["h"], x:x + st["w"], :3] = ramp(f, stops)[:, None, :]
    for key, fn in regions.items():
        R = layout[key]
        x0, y0, w, h = R["x"], R["y"], R["w"], R["h"]
        xs = np.arange(max(0, x0 - pad), min(S, x0 + w + pad))
        ys = np.arange(max(0, y0 - pad), min(S, y0 + h + pad))
        PX, PY = np.meshgrid(xs + 0.5, ys + 0.5)
        U = (PX - x0) / w
        V = 1.0 - (PY - y0) / h
        A[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1, :3] = np.clip(fn(U, V, w, h), 0.0, 1.0)
    img = bpy.data.images.new(img_name, S, S, alpha=True)
    img.pixels.foreach_set(np.ascontiguousarray(np.flipud(A)).ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return path


# ================================================================== the body surface (rays)
class Surface:
    def __init__(self, me):
        self.bvh = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
        self.misses = []

    def hit(self, x, z, front=True):
        return self.bvh.ray_cast(Vector((x, -50.0 if front else 50.0, z)), Vector((0.0, 1.0 if front else -1.0, 0.0)))

    def front_y(self, x, z):
        loc = self.hit(x, z)[0]
        return None if loc is None else loc.y

    def back_y(self, x, z):
        loc = self.hit(x, z, False)[0]
        return None if loc is None else loc.y

    def surf(self, x, z, push=0.0, front=True):
        """Point on the front (or back) surface pushed out along its normal, and the normal."""
        loc, nrm, idx, dist = self.hit(x, z, front)
        if loc is None:
            loc, nrm, idx, dist = self.bvh.find_nearest(Vector((x, -1.0 if front else 1.0, z)))
            self.misses.append((round(x, 2), round(z, 2)))
        n = nrm.normalized()
        if (front and n.y > 0) or (not front and n.y < 0):
            n = -n
        return loc + n * push, n

    def inside(self, p):
        """Ray parity test: is p inside the closed body?"""
        n, o = 0, Vector(p)
        d = Vector((0.0, 0.0, 1.0))
        for _ in range(16):
            loc = self.bvh.ray_cast(o, d)[0]
            if loc is None:
                break
            n += 1
            o = loc + d * 1e-4
        return n % 2 == 1

    def ymap(self, X, Z, front, dilate=24):
        """y of the surface seen through each texel (front: the nearest from -Y; back: from +Y), and a hit mask.
        Misses next to the silhouette take the nearest hit's y, so filtering at the edge sees the right colour."""
        h, w = X.shape
        Y = np.full(h * w, np.nan, np.float32)
        xs, zs = X.ravel().astype(np.float64), Z.ravel().astype(np.float64)
        d = Vector((0.0, 1.0 if front else -1.0, 0.0))
        o = Vector((0.0, -50.0 if front else 50.0, 0.0))
        rc = self.bvh.ray_cast
        for i in range(xs.size):
            o.x = xs[i]
            o.z = zs[i]
            loc = rc(o, d)[0]
            if loc is not None:
                Y[i] = loc.y
        Y = Y.reshape(h, w)
        hit = ~np.isnan(Y)
        Yf, ok = np.where(hit, Y, 0.0).astype(np.float32), hit.copy()
        for _ in range(dilate):
            if ok.all():
                break
            new = ok.copy()
            for ax, sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
                Ys, oks = np.roll(Yf, sh, axis=ax), np.roll(ok, sh, axis=ax)
                t = ~new & oks
                Yf[t] = Ys[t]
                new |= t
            ok = new
        return Yf, hit


def body_uvs(me, atlas, proj, face=None, keys=("body_front", "body_back", "face")):
    """Planar front/back maps of the body (x, z), and a sharper face square for front faces inside it."""
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    co = [v.co.copy() for v in me.vertices]
    nface = 0
    for p in me.polygons:
        vs = [co[i] for i in p.vertices]
        front = p.normal.y < 0.0
        in_face = bool(face) and front and all(face["xmin"] <= c.x <= face["xmax"] and face["zmin"] <= c.z <= face["zmax"]
                                               for c in vs)
        nface += in_face
        for li in p.loop_indices:
            c = co[me.loops[li].vertex_index]
            if in_face:
                t = atlas.region(keys[2], (c.x - face["xmin"]) / (face["xmax"] - face["xmin"]),
                                 (c.z - face["zmin"]) / (face["zmax"] - face["zmin"]))
            else:
                u = (c.x - proj["xmin"]) / (proj["xmax"] - proj["xmin"])
                v = (c.z - proj["zmin"]) / (proj["zmax"] - proj["zmin"])
                t = atlas.region(keys[0], u, v) if front else atlas.region(keys[1], 1.0 - u, v)
            uv.data[li].uv = t
    return nface


def body_region(surface, rect, front, field, mirror=False):
    """A paint_atlas region fn for a planar body map: texel -> world (x, z) -> ray -> field(X, Y, Z, front, hit, px)."""
    def fn(U, V, w, h):
        uu = 1.0 - U if mirror else U
        X = rect["xmin"] + uu * (rect["xmax"] - rect["xmin"])
        Z = rect["zmin"] + V * (rect["zmax"] - rect["zmin"])
        Y, hit = surface.ymap(X, Z, front)
        return field(X, Y, Z, front, hit, (rect["xmax"] - rect["xmin"]) / w)
    return fn


# ================================================================== plush body (metaballs -> mesh)
def blob_list(blobs):
    """(name, centre, visible radii[, euler degrees]); names ending in L are mirrored to R."""
    out = []
    for b in blobs:
        name, c, r = b[0], b[1], b[2]
        rot = b[3] if len(b) > 3 else (0.0, 0.0, 0.0)
        out.append((name, Vector(c), r, rot))
        if name.endswith("L"):
            out.append((name[:-1] + "R", Vector((-c[0], c[1], c[2])), r, (rot[0], -rot[1], -rot[2])))
    return out


def blob_shares(blobs, groups, infl=1.0, threshold=0.6, stiffness=3.0):
    """fn(p) -> {group: share of the metaball field at p}. The same elements blob_mesh builds (field of one element:
    stiffness * (1 - k^2)^3 inside its size), grouped by blob name (`groups`, mirrored R names follow their L name;
    others count as "body"). Shares change exactly where the shapes merge, so they make smooth skin weights for a
    head that sits on a body with no neck."""
    k0 = math.sqrt(1.0 - (threshold / stiffness) ** (1.0 / 3.0))
    els = []
    for bname, c, r, rot in blob_list(blobs):
        src = bname[:-1] + "L" if bname.endswith("R") and (bname[:-1] + "L") in groups else bname
        size = (r[0] / k0 * infl, r[1] / k0 * infl, r[2] / k0 * infl)
        rinv = Euler(tuple(a * D2R for a in rot)).to_matrix().inverted() if any(rot) else None
        els.append((groups.get(src, "body"), c, size, rinv))

    def fn(p):
        tot = {}
        for g, c, size, rinv in els:
            d = Vector(p) - c
            if rinv is not None:
                d = rinv @ d
            k2 = (d.x / size[0]) ** 2 + (d.y / size[1]) ** 2 + (d.z / size[2]) ** 2
            if k2 < 1.0:
                tot[g] = tot.get(g, 0.0) + stiffness * (1.0 - k2) ** 3
        s = sum(tot.values())
        return {g: v / s for g, v in tot.items()} if s > 1e-9 else {}
    return fn


def blob_mesh(coll, blobs, name, res=0.05, infl=1.0, threshold=0.6, stiffness=3.0):
    k = math.sqrt(1.0 - (threshold / stiffness) ** (1.0 / 3.0))   # a lone element shows this share of its size
    mb = bpy.data.metaballs.new(name + "_mb")
    mb.resolution = res
    mb.render_resolution = res
    mb.threshold = threshold
    for bname, c, r, rot in blob_list(blobs):
        el = mb.elements.new()
        el.type = "ELLIPSOID"
        el.co = tuple(c)
        el.radius = 1.0
        el.stiffness = stiffness
        el.size_x, el.size_y, el.size_z = (r[0] / k * infl, r[1] / k * infl, r[2] / k * infl)
        if any(rot):
            el.rotation = Euler(tuple(a * D2R for a in rot)).to_quaternion()
    tmp = bpy.data.objects.new(name + "_mb_tmp", mb)
    coll.objects.link(tmp)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp, do_unlink=True)
    bpy.data.metaballs.remove(mb)
    symmetrize(me)
    return me


def symmetrize(me):
    """Keep the x >= 0 half and mirror it, so the reduction (with X symmetry) and the weights come out mirrored."""
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5,
                           plane_co=(0.0, 0.0, 0.0), plane_no=(1.0, 0.0, 0.0), clear_inner=True)
    for v in bm.verts:
        if abs(v.co.x) < 1e-4:
            v.co.x = 0.0
    ret = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])
    for e in ret["geom"]:
        if isinstance(e, bmesh.types.BMVert):
            e.co.x = -e.co.x
    bmesh.ops.reverse_faces(bm, faces=[e for e in ret["geom"] if isinstance(e, bmesh.types.BMFace)])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()


def folds(bm):
    bm.faces.ensure_lookup_table()
    bad = []
    for f in bm.faces:
        nb = Vector()
        for e in f.edges:
            for g in e.link_faces:
                if g is not f:
                    nb += g.normal
        if nb.length > 1e-9 and f.normal.dot(nb.normalized()) < 0.2:
            bad.append(f)
    return bad


def decimate(coll, me, target, name, log=None, floor=None):
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    ob = bpy.data.objects.new(name + "_dec_tmp", me)
    coll.objects.link(ob)
    md = ob.modifiers.new("Decimate", "DECIMATE")
    md.decimate_type = "COLLAPSE"
    md.ratio = min(1.0, target / float(tris))
    md.use_collapse_triangulate = True
    md.use_symmetry = True
    md.symmetry_axis = "X"
    bpy.context.view_layer.update()
    me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.meshes.remove(me)
    bm = bmesh.new()
    bm.from_mesh(me2)
    if floor is not None:
        for v in bm.verts:
            if v.co.z < floor:
                v.co.z = floor
    bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    first = len(folds(bm))
    for it in range(8):
        bad = folds(bm)
        if not bad:
            break
        vs = list({v for f in bad for v in f.verts})
        bmesh.ops.smooth_vert(bm, verts=vs, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True,
                              mirror_clip_x=True)
        bm.normal_update()
    last = len(folds(bm))
    if log:
        log.write("decimate: %d raw tris -> %d; %d folded faces after the reduction, %d after relaxing\n"
                  % (tris, len(bm.faces), first, last))
    bm.to_mesh(me2)
    bm.free()
    return me2, tris


def dense_shape(me):
    """The dense plush body before the reduction: a BVH of it, its points, its faces and its smooth normals."""
    co = [v.co.copy() for v in me.vertices]
    faces = [tuple(p.vertices) for p in me.polygons]
    return BVHTree.FromPolygons(co, faces), co, faces, [v.normal.copy() for v in me.vertices]


def mark_plush(me):
    """Mark the body's faces, so plush_normals still knows them after the join."""
    a = me.attributes.get("plush") or me.attributes.new("plush", "INT", "FACE")
    a.data.foreach_set("value", [1] * len(me.polygons))


def plush_normals(ob, dense, scale=1.0, limit=40.0):
    """The usual game-art trick: the reduced body keeps the dense body's normals, so 1,100 triangles shade as smoothly
    as the 28,000 they came from. Only the faces marked by mark_plush change, by at most `limit` degrees (a fold can
    be deeper in the dense shape than in the reduced one). -> (mean, max) change in degrees."""
    bvh, co, faces, nrm = dense
    me = ob.data
    cn = np.empty(len(me.loops) * 3, np.float32)
    me.corner_normals.foreach_get("vector", cn)
    cn = cn.reshape(-1, 3)
    mark = np.zeros(len(me.polygons), np.int32)
    me.attributes["plush"].data.foreach_get("value", mark)
    new, degs = {}, []
    for p in me.polygons:
        if mark[p.index] != 1:
            continue
        for li in p.loop_indices:
            vi = me.loops[li].vertex_index
            if vi not in new:
                old = Vector(cn[li])
                loc, _fn, fi, _d = bvh.find_nearest(me.vertices[vi].co / scale)
                acc = Vector((0.0, 0.0, 0.0))
                for i in faces[fi]:
                    acc += nrm[i] / ((co[i] - loc).length + 1e-4)
                acc.normalize()
                deg = math.degrees(old.angle(acc, 0.0))
                if deg > limit:
                    acc = old.slerp(acc, limit / deg).normalized()
                    deg = limit
                new[vi] = acc
                degs.append(deg)
            cn[li] = new[vi]
    me.attributes.remove(me.attributes["plush"])
    me.normals_split_custom_set([tuple(n) for n in cn.tolist()])
    me.update()
    return round(sum(degs) / max(1, len(degs)), 1), round(max(degs or [0.0]), 1)


def normal_stats(me):
    """How far the shading normals lean from plain area-weighted ones: (mean, max) degrees over smooth faces. The same
    numbers before the export and after a re-import mean that the custom normals survived the FBX."""
    acc = [Vector((0.0, 0.0, 0.0)) for _ in me.vertices]
    for p in me.polygons:
        for vi in p.vertices:
            acc[vi] += p.normal * p.area
    degs = []
    for p in me.polygons:
        if p.use_smooth:
            for li in p.loop_indices:
                a = acc[me.loops[li].vertex_index]
                if a.length > 1e-12:
                    degs.append(math.degrees(a.angle(me.corner_normals[li].vector, 0.0)))
    return round(sum(degs) / max(1, len(degs)), 2), round(max(degs or [0.0]), 1)


# ================================================================== geometry
def bm_fan(r, z, dome, seg):
    """A round lid: one ring at height z and a middle point `dome` higher."""
    bm = bmesh.new()
    ring = [bm.verts.new((r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), z)) for k in range(seg)]
    c = bm.verts.new((0.0, 0.0, z + dome))
    for k in range(seg):
        bm.faces.new((ring[k], ring[(k + 1) % seg], c))
    bm.normal_update()
    return bm


def bm_ball(r, seg, rings):
    return LP.bm_ball(r, seg, rings)


def bm_lumpy(r, seg, rings, amp, seed, n_bumps=6, sharp=4.0):
    """A ball with a few soft random bumps (popped kernels, tufts)."""
    bm = LP.bm_ball(r, seg, rings)
    rng = random.Random(seed)
    bumps = [(Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized(), rng.uniform(0.5, 1.0))
             for _ in range(n_bumps)]
    for v in bm.verts:
        d = Vector((v.co.x / r[0], v.co.y / r[1], v.co.z / r[2])).normalized()
        s = sum(a * max(0.0, d.dot(bd)) ** sharp for bd, a in bumps)
        v.co *= 1.0 + amp * (s - 0.35)
    return bm


def bm_tube_r(pts, radii, sides, caps=(False, False), twist=0.0):
    """A tube along world points with a radius per point (parallel-transported rings); caps per end."""
    pts = [Vector(p) for p in pts]
    n = len(pts)
    bm = bmesh.new()
    d0 = (pts[1] - pts[0]).normalized()
    prev = d0.orthogonal().normalized()
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        u = (prev - d * prev.dot(d)).normalized()
        w = d.cross(u)
        prev = u
        rings.append([bm.verts.new(p + (u * math.cos(2 * math.pi * k / sides + twist)
                                         + w * math.sin(2 * math.pi * k / sides + twist)) * radii[i])
                      for k in range(sides)])
    for i in range(n - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    for flag, ring in zip(caps, (rings[0], rings[-1])):
        if flag:
            bm.faces.new(ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def bm_box(size):
    return LP.bm_box(size)


def bm_bevel_box(size, width, segments=1):
    bm = LP.bm_box(size)
    bmesh.ops.bevel(bm, geom=bm.verts[:] + bm.edges[:], offset=width, segments=segments, affect="EDGES",
                    profile=0.5, clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    return bm


def bm_disc_cap(r, depth, seg, dome=0.0):
    """A short cylinder along local Z: open at the back, its front (+Z) a fan that bulges `dome` forward."""
    bm = bmesh.new()
    back = [bm.verts.new((r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), -depth / 2))
            for k in range(seg)]
    front = [bm.verts.new((r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), depth / 2))
             for k in range(seg)]
    c = bm.verts.new((0.0, 0.0, depth / 2 + dome))
    for k in range(seg):
        k2 = (k + 1) % seg
        bm.faces.new((back[k], back[k2], front[k2], front[k]))
        bm.faces.new((front[k], front[k2], c))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # an open tube: make sure the fan faces +Z
    for f in bm.faces:
        if len(f.verts) == 3:
            f.normal_update()
            if f.normal.z < 0:
                f.normal_flip()
    return bm


def bm_prism(pts2d, depth, fan=False):
    """A flat plate: polygon pts2d in local XY, depth along Z, both caps."""
    bm = bmesh.new()
    n = len(pts2d)
    a = [bm.verts.new((x, y, -depth / 2)) for x, y in pts2d]
    b = [bm.verts.new((x, y, depth / 2)) for x, y in pts2d]
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((a[k], a[k2], b[k2], b[k]))
    if fan:
        ca, cb = bm.verts.new((0, 0, -depth / 2)), bm.verts.new((0, 0, depth / 2))
        for k in range(n):
            k2 = (k + 1) % n
            bm.faces.new((a[k2], a[k], ca))
            bm.faces.new((b[k], b[k2], cb))
    else:
        bm.faces.new(list(reversed(a)))
        bm.faces.new(b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def bm_lathe(profile, seg, uv=None, bottom=True, top=False):
    """Rings of (r, z) from the base up; column 0 faces -Y. uv(u, i) -> UV with u = 0.5 at the front, i the ring
    index (u None for a cap)."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap") if uv else None
    rings = []
    for r, z in profile:
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / seg - math.pi / 2),
                                    r * math.sin(2 * math.pi * k / seg - math.pi / 2), z)) for k in range(seg)])
    for i in range(len(rings) - 1):
        for k in range(seg):
            k2 = (k + 1) % seg
            f = bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
            if uv:
                ua = ((k / seg) + 0.5) % 1.0
                ub = ua + 1.0 / seg
                for lp, (uu, ii) in zip(f.loops, ((ua, i), (ub, i), (ub, i + 1), (ua, i + 1))):
                    lp[uvl].uv = uv(uu, ii)
    for flag, ring, idx in ((bottom, rings[0], 0), (top, rings[-1], len(rings) - 1)):
        if flag:
            f = bm.faces.new(ring)
            if uv:
                for lp in f.loops:
                    lp[uvl].uv = uv(None, idx)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def bm_ribbon(pts, width, thick, side, uv_broad, uv_edge):
    """A flat band along pts, its broad faces facing +-side, `width` across. uv_broad(s, t, which) gives the UV for
    the +side (which = 1) and -side (which = -1) faces at arc length s and t = -0.5..0.5 across; uv_edge() for the thin
    edges and end caps. Returns (bm, length)."""
    pts = [Vector(p) for p in pts]
    side = Vector(side).normalized()
    n = len(pts)
    s = [0.0]
    for i in range(1, n):
        s.append(s[-1] + (pts[i] - pts[i - 1]).length)
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        wv = side.cross(d).normalized()
        h, a = side * (thick / 2.0), wv * (width / 2.0)
        rings.append([bm.verts.new(p + h + a), bm.verts.new(p + h - a), bm.verts.new(p - h - a), bm.verts.new(p - h + a)])
    for i in range(n - 1):
        r0, r1 = rings[i], rings[i + 1]
        f = bm.faces.new((r0[0], r0[1], r1[1], r1[0]))
        for lp, (ss, tt) in zip(f.loops, ((s[i], 0.5), (s[i], -0.5), (s[i + 1], -0.5), (s[i + 1], 0.5))):
            lp[uvl].uv = uv_broad(ss, tt, 1)
        f = bm.faces.new((r0[2], r0[3], r1[3], r1[2]))
        for lp, (ss, tt) in zip(f.loops, ((s[i], -0.5), (s[i], 0.5), (s[i + 1], 0.5), (s[i + 1], -0.5))):
            lp[uvl].uv = uv_broad(ss, tt, -1)
        for a_, b_ in ((1, 2), (3, 0)):
            f = bm.faces.new((r0[a_], r0[b_], r1[b_], r1[a_]))
            for lp in f.loops:
                lp[uvl].uv = uv_edge()
    for ring in (rings[0], list(reversed(rings[-1]))):
        f = bm.faces.new(ring)
        for lp in f.loops:
            lp[uvl].uv = uv_edge()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm, s[-1]


# ================================================================== UVs of rigid parts (local coordinates)
def paint_uvs(me, atlas, paint, W):
    kind = paint[0]
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    if kind == "keep":
        return
    co = [v.co.copy() for v in me.vertices]
    for p in me.polygons:
        n = p.normal
        for li in p.loop_indices:
            c = co[me.loops[li].vertex_index]
            if kind == "solid":
                t = atlas.swatch(paint[1])
            elif kind == "grad":       # ("grad", strip, z0, z1): by local z
                t = atlas.grad(paint[1], (c.z - paint[2]) / (paint[3] - paint[2]))
            elif kind == "wgrad":      # ("wgrad", strip, z0, z1): by world z
                t = atlas.grad(paint[1], ((W @ c).z - paint[2]) / (paint[3] - paint[2]))
            elif kind == "cap":        # ("cap", region, R, side_swatch): the +Z face planar by local (x, y)
                if n.z > 0.35:
                    t = atlas.region(paint[1], 0.5 + c.x / (2 * paint[2]), 0.5 + c.y / (2 * paint[2]))
                else:
                    t = atlas.swatch(paint[3])
            elif kind == "plate":      # ("plate", front_region, back_region, rx, ry, edge_swatch): a local XY plate
                u, v = 0.5 + c.x / (2 * paint[3]), 0.5 + c.y / (2 * paint[4])
                if n.z > 0.5:
                    t = atlas.region(paint[1], u, v)
                elif n.z < -0.5:
                    t = atlas.region(paint[2], 1.0 - u, v)
                else:
                    t = atlas.swatch(paint[5])
            elif kind == "front":      # ("front", region, back_swatch, rx, rz): the -Y half planar by local (x, z)
                if n.y < 0.0:
                    t = atlas.region(paint[1], 0.5 + c.x / (2 * paint[3]), 0.5 + c.z / (2 * paint[4]))
                else:
                    t = atlas.swatch(paint[2])
            else:
                raise ValueError(kind)
            uv.data[li].uv = t


class Kit:
    """Rigid (or weighted) parts in world space with their UVs, joined into the body later."""

    def __init__(self, coll, atlas, prefix):
        self.coll, self.atlas, self.prefix = coll, atlas, prefix
        self.parts = []

    def add(self, name, bm, paint, W=None, bone=None, weights=None, smooth=True, sharp=None):
        me = bpy.data.meshes.new(self.prefix + name)
        bm.normal_update()
        bm.to_mesh(me)
        bm.free()
        me.polygons.foreach_set("use_smooth", [smooth] * len(me.polygons))
        Wm = W if W is not None else Matrix.Identity(4)
        paint_uvs(me, self.atlas, paint, Wm)
        me.transform(Wm)
        if smooth and sharp is not None:
            try:
                me.set_sharp_from_angle(angle=sharp * D2R)
            except Exception:
                pass
        me.update()
        ob = bpy.data.objects.new(self.prefix + name, me)
        self.coll.objects.link(ob)
        if weights is None:
            vg = ob.vertex_groups.new(name=bone)
            vg.add(list(range(len(me.vertices))), 1.0, "REPLACE")
        else:
            groups = {}
            for v in me.vertices:
                for b, wt in weights(v.co).items():
                    if b not in groups:
                        groups[b] = ob.vertex_groups.new(name=b)
                    groups[b].add([v.index], wt, "REPLACE")
        ob["bone"] = bone or "weighted"
        self.parts.append(ob)
        return ob


def weight_body(ob, fn):
    groups = {}
    for v in ob.data.vertices:
        for bone, wt in fn(v.co).items():
            if bone not in groups:
                groups[bone] = ob.vertex_groups.new(name=bone)
            groups[bone].add([v.index], wt, "REPLACE")


def smooth_weights(ob, iterations=3, factor=0.5, n=3, floor=0.02):
    """Blur the weights over the mesh's edges (each pass mixes a vertex with the mean of its neighbours), then keep
    the top n per vertex, normalized. Spreads a hand-over that the shape makes too sharp (a fold under a jowl) over
    a few rings of vertices."""
    me = ob.data
    nv, ng = len(me.vertices), len(ob.vertex_groups)
    W = np.zeros((nv, ng))
    for v in me.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    E = np.array([e.vertices[:] for e in me.edges], dtype=np.int64)
    cnt = np.zeros(nv)
    np.add.at(cnt, E[:, 0], 1.0)
    np.add.at(cnt, E[:, 1], 1.0)
    for _ in range(iterations):
        acc = np.zeros_like(W)
        np.add.at(acc, E[:, 0], W[E[:, 1]])
        np.add.at(acc, E[:, 1], W[E[:, 0]])
        W = (1.0 - factor) * W + factor * acc / np.maximum(cnt, 1.0)[:, None]
    every = list(range(nv))
    for g in ob.vertex_groups:
        g.remove(every)
    for i in range(nv):
        top = [j for j in np.argsort(W[i])[::-1][:n] if W[i, j] > floor]
        s = sum(W[i, j] for j in top)
        for j in top:
            ob.vertex_groups[int(j)].add([i], float(W[i, j] / s), "REPLACE")


# ================================================================== rig, join, numbers
def make_rig(coll, bones, name, bone_len=0.4):
    arm = bpy.data.armatures.new(name)
    rig = bpy.data.objects.new(name, arm)
    coll.objects.link(rig)
    vl = bpy.context.view_layer
    for o in vl.objects:
        o.select_set(False)
    vl.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    ebs = {}
    for bname, parent, head in bones:
        eb = arm.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(head) + Vector((0, 0, bone_len))
        eb.roll = math.pi      # bone frame = identity in Roblox space after the Z-forward / Y-up export
        eb.use_connect = False
        if parent:
            eb.parent = ebs[parent]
        ebs[bname] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    arm.display_type = "STICK"
    rig.show_in_front = True
    return rig


def new_scene(name, coll_name):
    sc = bpy.context.scene
    for o in list(sc.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    sc.name = name
    sc.unit_settings.system = "NONE"
    coll = bpy.data.collections.new(coll_name)
    sc.collection.children.link(coll)
    return sc, coll


def join(parts, name, mat):
    ob = LP.join_parts(parts, name=name)
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    return ob


def rbx(v):
    return [round(-v[0], 3) + 0.0, round(v[2], 3) + 0.0, round(v[1], 3) + 0.0]


def tris_of(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def bounds(obs):
    co = [ob.matrix_world @ v.co for ob in obs for v in ob.data.vertices]
    lo = Vector((min(c.x for c in co), min(c.y for c in co), min(c.z for c in co)))
    hi = Vector((max(c.x for c in co), max(c.y for c in co), max(c.z for c in co)))
    return lo, hi


def influences(ob):
    vg = {g.index: g.name for g in ob.vertex_groups}
    infl, counts, bad_sum = 0, {}, 0
    for v in ob.data.vertices:
        gs = [g for g in v.groups if g.weight > 1e-4]
        infl = max(infl, len(gs))
        if abs(sum(g.weight for g in gs) - 1.0) > 1e-3:
            bad_sum += 1
        for g in gs:
            counts[vg[g.group]] = counts.get(vg[g.group], 0) + 1
    return infl, counts, bad_sum


def specs(body, rig, atts, belly_bottom, extra=None):
    lo, hi = bounds([body])
    infl, counts, bad_sum = influences(body)
    for a in atts.values():
        a["blender"] = [round(c, 3) + 0.0 for c in a["blender"]]
        a["roblox"] = rbx(a["blender"])
    out = {
        "tris": tris_of(body), "verts": len(body.data.vertices),
        "height": round(hi.z - lo.z, 3), "floor": round(lo.z, 3),
        "width": round(hi.x - lo.x, 3), "depth": round(hi.y - lo.y, 3),
        "front_y": round(lo.y, 3), "back_y": round(hi.y, 3),
        "belly_bottom": round(belly_bottom, 3),
        "max_influences": infl, "weights_not_normalized": bad_sum, "weighted_vertices": counts,
        "bones": [{"name": bn.name, "parent": bn.parent.name if bn.parent else None,
                   "blender": [round(c, 3) + 0.0 for c in bn.head_local], "roblox": rbx(bn.head_local)}
                  for bn in rig.data.bones],
        "attachments": atts,
        "materials": len(body.data.materials), "uv_layers": [u.name for u in body.data.uv_layers],
    }
    if extra:
        out.update(extra)
    return out


# ================================================================== renders (CPU, low priority) and poses
def low_priority():
    try:
        import ctypes
        k32 = ctypes.windll.kernel32
        k32.GetCurrentProcess.restype = ctypes.c_void_p
        k32.SetPriorityClass.argtypes = (ctypes.c_void_p, ctypes.c_uint32)
        return bool(k32.SetPriorityClass(k32.GetCurrentProcess(), 0x00004000))   # BELOW_NORMAL
    except Exception:
        return False


def setup_render(sc, engine, res, samples, threads, view=("Standard", "None", -0.35)):
    if engine == "workbench":
        sc.render.engine = "BLENDER_WORKBENCH"
        sc.render.resolution_x = res
        sc.render.resolution_y = res
        sc.render.film_transparent = True
        sc.render.image_settings.file_format = "PNG"
        sc.render.image_settings.color_mode = "RGBA"
        sh = sc.display.shading
        sh.light = "STUDIO"
        sh.color_type = "TEXTURE"
        sh.show_specular_highlight = True
    else:
        LP.setup_render(sc, res, samples)
        sc.cycles.device = "CPU"
        sc.render.threads_mode = "FIXED"
        sc.render.threads = threads
        try:
            sc.cycles.denoiser = "OPENIMAGEDENOISE"
        except Exception:
            pass
    sc.view_settings.view_transform = view[0]
    sc.view_settings.look = view[1]
    sc.view_settings.exposure = view[2]
    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = 85
    cam = bpy.data.objects.new("PreviewCam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def render_views(sc, cam, out, prefix, tag, names, views, target):
    files = []
    for vname in names:
        spec = views[vname]
        d, dist = Vector(spec[0]).normalized(), spec[1]
        tgt = Vector(spec[2]) if len(spec) > 2 else Vector(target)
        cam.location = tgt + d * dist
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        fp = os.path.join(out, "%s_%s_%s.png" % (prefix, tag, vname))
        sc.render.filepath = fp
        bpy.ops.render.render(write_still=True)
        files.append(fp)
    return files


def turn_bone(rig, name, R):
    """Turn a bone about its own head (armature space)."""
    bpy.context.view_layer.update()
    pb = rig.pose.bones[name]
    h = pb.head.copy()
    pb.matrix = Matrix.Translation(h) @ R.to_4x4() @ Matrix.Translation(-h) @ pb.matrix
    bpy.context.view_layer.update()


def move_bone(rig, name, t):
    bpy.context.view_layer.update()
    pb = rig.pose.bones[name]
    pb.matrix = Matrix.Translation(Vector(t)) @ pb.matrix
    bpy.context.view_layer.update()


def euler(rx=0.0, ry=0.0, rz=0.0):
    return Euler((rx * D2R, ry * D2R, rz * D2R)).to_matrix()


def reset_pose(rig):
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()


def posed_lowest(body):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = body.evaluated_get(dg)
    me = ev.to_mesh()
    z = min((body.matrix_world @ v.co).z for v in me.vertices)
    ev.to_mesh_clear()
    return z


def settle(rig, body):
    """Drop (or lift) the posed creature so its lowest point is on the floor (moves Root)."""
    z = posed_lowest(body)
    move_bone(rig, "Root", (0.0, 0.0, -z))
    return z


def posed_stretch(body, rest_co, detail=False):
    """Largest edge stretch (posed length / rest length) of the posed mesh: a tear check from bones alone.
    detail=True also returns where: the worst edge's rest midpoint and the bones that hold its two ends."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = body.evaluated_get(dg)
    me = ev.to_mesh()
    worst, we = 0.0, None
    for e in body.data.edges:
        a, b = e.vertices
        l0 = (rest_co[a] - rest_co[b]).length
        if l0 > 1e-6:
            r = (me.vertices[a].co - me.vertices[b].co).length / l0
            if r > worst:
                worst, we = r, (a, b, l0)
    ev.to_mesh_clear()
    if not detail:
        return worst
    info = {}
    if we:
        a, b, l0 = we
        names = {g.index: g.name for g in body.vertex_groups}

        def held(i):
            gs = sorted(((g.weight, names[g.group]) for g in body.data.vertices[i].groups), reverse=True)
            return ["%s %.2f" % (n, w) for w, n in gs[:3]]
        mid = (rest_co[a] + rest_co[b]) / 2.0
        info = {"at": [round(c, 2) for c in mid], "rest_len": round(l0, 3), "a": held(a), "b": held(b)}
    return worst, info
