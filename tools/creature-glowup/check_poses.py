"""Re-imports a creature and its props, poses them with the Luau keys written in its specs file, and tests every triangle
of both arms, and of what the paws hold, against everything else, all along each move. It tests the exported files and the
written numbers, not the builder. All in Roblox model axes. job.json beside this file:
{"body": fbx, "props": fbx, "specs": json, "out": json,
 "steps": [{"from": "rest", "to": "mah", "held": {"Notepad": 0.0}, "worn": {}}, ...]}
"held" and "worn" say from which share of the step a prop is visible: held ones move with an arm, worn ones with the head.
If the specs list the model's "pieces" (the builder's part names), every piece is also tested against every other along each
move, and only what does not already touch at rest is reported. "near": [["tail", "head"], ...] adds their smallest gaps."""
import bpy, json, math, os, re, traceback
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
J = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
SP = json.load(open(J["specs"], encoding="utf-8-sig"))
SKIP = J.get("shoulder", 0.45)            # the arm's root sits in the body on purpose
PIV = {b["name"]: Vector(b["roblox"]) for b in SP["bones"]}
PAR = {b["name"]: b["parent"] for b in SP["bones"]}
ARMS = ("LeftArm", "RightArm")


def load(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    bpy.context.view_layer.update()
    return [o for o in bpy.data.objects if o not in before and o.type == "MESH"]


def mesh_of(ob):
    W = ob.matrix_world
    vs = [W @ v.co for v in ob.data.vertices]
    ob.data.calc_loop_triangles()
    return [Vector((-p.x, p.z, p.y)) for p in vs], [tuple(t.vertices) for t in ob.data.loop_triangles]


def key(bone, pose):
    k = SP["key_poses"].get(pose, {}).get(bone)
    if not k:
        return Quaternion((1.0, 0.0, 0.0, 0.0))
    ax, deg = re.search(r"Vector3\.new\(([^)]*)\), math\.rad\(([^)]*)\)", k["luau"]).groups()
    x, y, z = (float(c) for c in ax.split(","))
    return Quaternion(Vector((-x, y, -z)).normalized(), math.radians(float(deg)))   # the bones come in turned 180 about Y


def lift(bone, pose):
    """The offset of a key written as CFrame.new(x, y, z) * CFrame.fromAxisAngle(...)."""
    k = SP["key_poses"].get(pose, {}).get(bone)
    m = re.match(r"CFrame\.new\(([^)]*)\) \* ", k["luau"]) if k else None
    if not m:
        return Vector((0.0, 0.0, 0.0))
    x, y, z = (float(c) for c in m.group(1).split(","))
    return Vector((-x, y, -z))


def bones_at(a, b, t):
    M = {}
    for n in PIV:                         # parents come first in the list
        qa, qb = key(n, a), key(n, b)
        if qa.dot(qb) < 0:
            qb = -qb
        up = lift(n, a).lerp(lift(n, b), t)
        L = Matrix.Translation(PIV[n] + up) @ qa.slerp(qb, t).to_matrix().to_4x4() @ Matrix.Translation(-PIV[n])
        M[n] = M[PAR[n]] @ L if PAR[n] else L
    return M


def r3(v):
    return [round(c, 3) for c in v]


def box(vs):
    return {"min": r3([min(p[i] for p in vs) for i in range(3)]), "max": r3([max(p[i] for p in vs) for i in range(3)])}


def split(vs, tris, listed):
    """The loose pieces of the mesh as {part name: (vertex indices, triangles on those)}, named by where they sit at rest."""
    up = list(range(len(vs)))

    def root(i):
        while up[i] != i:
            up[i] = up[up[i]]
            i = up[i]
        return i
    for a, b, c in tris:
        up[root(a)] = root(b)
        up[root(b)] = root(c)
    groups = {}
    for tr in tris:
        groups.setdefault(root(tr[0]), []).append(tr)
    out, far = {}, 0.0
    for g in groups.values():
        ids = sorted({i for tr in g for i in tr})
        c = sum((vs[i] for i in ids), Vector((0.0, 0.0, 0.0))) / len(ids)
        d, name = min(((Vector(p["center"]) - c).length, p["part"]) for p in listed if p["verts"] == len(ids))
        far = max(far, d)
        out.setdefault(name, []).extend(g)
    pieces = {}
    for name, g in out.items():
        ids = sorted({i for tr in g for i in tr})
        at = {i: k for k, i in enumerate(ids)}
        pieces[name] = (ids, [tuple(at[i] for i in tr) for tr in g])
    return pieces, far


class Pose:
    """Every piece of the model in one pose, with its box and (when first asked for) its tree."""

    def __init__(self, pieces, P, extra):
        self.co = {n: [P[i] for i in ids] for n, (ids, _) in pieces.items()}
        self.tri = {n: t for n, (_, t) in pieces.items()}
        for n, (co, t) in extra.items():
            self.co[n], self.tri[n] = co, t
        self.box = {n: ([min(p[i] for p in c) for i in range(3)], [max(p[i] for p in c) for i in range(3)]) for n, c in self.co.items()}
        self.trees = {}

    def tree(self, n):
        if n not in self.trees:
            self.trees[n] = BVHTree.FromPolygons(self.co[n], self.tri[n])
        return self.trees[n]

    def crossings(self):
        ns, got = sorted(self.co), {}
        for i, x in enumerate(ns):
            (lx, hx) = self.box[x]
            for y in ns[i + 1:]:
                ly, hy = self.box[y]
                if any(lx[k] > hy[k] or ly[k] > hx[k] for k in range(3)):
                    continue
                hit = self.tree(x).overlap(self.tree(y))
                if hit:
                    cs = [sum((self.co[x][j] for j in self.tri[x][h[0]]), Vector((0.0, 0.0, 0.0))) / 3.0 for h in hit]
                    got[x, y] = (len(hit), r3(sum(cs, Vector((0.0, 0.0, 0.0))) / len(cs)))
        return got

    def depth(self, x, y):
        """How far the corners of either piece reach inside the other (0 when only edges cross)."""
        deep = 0.0
        for a, b in ((x, y), (y, x)):
            lo, hi = self.box[b]
            for p in self.co[a]:
                if all(lo[k] <= p[k] <= hi[k] for k in range(3)):
                    at, nrm, _, d = self.tree(b).find_nearest(p)
                    if at is not None and d > deep and (p - at).normalized().dot(nrm) < -0.5:
                        deep = d
        return deep

    def gap(self, x, y):
        best = (9e9, None)
        for a, b in ((x, y), (y, x)):
            for p in self.co[a]:
                hit = self.tree(b).find_nearest(p)
                if hit[0] is not None and hit[3] < best[0]:
                    best = (hit[3], p)
        return best


def test_pieces(res, vs, tris, skin, props):
    """Piece against piece along every move; what touches at rest (an arm in its shoulder, a paw on its arm) is left out."""
    pieces, far = split(vs, tris, SP["pieces"])
    base = Pose(pieces, vs, {}).crossings()
    res["pieces"] = {"found": len(pieces), "named_within": round(far, 4), "touching_at_rest": sorted("%s x %s" % k for k in base), "steps": {}}
    for st in J["steps"]:
        n, rows, near = st.get("samples", 24), {}, {}
        for i in range(n + 1):
            t = i / n
            M = bones_at(st["from"], st["to"], t)
            extra = {pn: ([M[SP["props_follow"][pn]] @ p for p in props[pn][0]], props[pn][1])
                     for role in ("held", "worn") for pn, since in st.get(role, {}).items() if t >= since}
            pose = Pose(pieces, skin(M), extra)
            for k, (hits, where) in pose.crossings().items():
                if hits <= base.get(k, (0,))[0] * 1.6 + (4 if k in base else 0):
                    continue
                e = rows.setdefault("%s x %s" % k, {"pairs": 0, "at_rest": base.get(k, (0,))[0], "from": round(t, 2)})
                e["to"] = round(t, 2)
                e["deep"] = max(e.get("deep", 0.0), round(pose.depth(*k), 3))
                if hits > e["pairs"]:
                    e.update(pairs=hits, worst_at=round(t, 2), where=where)
            for x, y in J.get("near", []):
                if x in pose.co and y in pose.co:
                    d, p = pose.gap(x, y)
                    e = near.get("%s to %s" % (x, y))
                    if e is None or d < e["gap"]:
                        near["%s to %s" % (x, y)] = {"gap": round(d, 3), "share": round(t, 2), "where": r3(p)}
        res["pieces"]["steps"]["%s-%s" % (st["from"], st["to"])] = {"crossing": rows, "near": near}


def main():
    body = load(J["body"])
    if len(body) != 1:
        raise RuntimeError("expected one body mesh, got %s" % [o.name for o in body])
    ob = body[0]
    vs, tris = mesh_of(ob)
    names = [g.name for g in ob.vertex_groups]
    W = []
    for v in ob.data.vertices:
        w = [(names[g.group], g.weight) for g in v.groups if g.weight > 1e-4 and names[g.group] in PIV]
        s = sum(k for _, k in w)
        W.append([(n, k / s) for n, k in w])
    main_bone = [max(w, key=lambda e: e[1])[0] for w in W]
    props = {o.name.split(".")[0]: mesh_of(o) for o in load(J["props"])}
    res = {"body_tris": len(tris), "prop_tris": {n: len(t) for n, (_, t) in props.items()}, "rest_box": box(vs), "steps": {}}
    owner = [next((a for a in ARMS if all(main_bone[i] == a for i in t)), None) for t in tris]

    def skin(M):
        return [sum(((M[n] @ p) * k for n, k in w), Vector((0.0, 0.0, 0.0))) for p, w in zip(vs, W)]

    if SP.get("pieces"):
        test_pieces(res, vs, tris, skin, props)
    for st in J["steps"] if not SP.get("pieces") else []:
        a, b = st["from"], st["to"]
        out = {arm: {"crossing": {}, "closest": None} for arm in ARMS}
        n = st.get("samples", 24)
        for i in range(n + 1):
            t = i / n
            M = bones_at(a, b, t)
            P = skin(M)
            shown = {}
            for role in ("held", "worn"):
                for pn, since in st.get(role, {}).items():
                    if t >= since:
                        F = M[SP["props_follow"][pn]]
                        shown[pn] = (role, [F @ p for p in props[pn][0]], props[pn][1])
            for arm in ARMS:
                S = M[PAR[arm]] @ PIV[arm]
                mv, mt, mn = [], [], []             # what moves with this arm
                ov, ot, on = [], [], []             # everything else
                keep = [k for k, o in enumerate(owner) if o == arm and all((P[j] - S).length > SKIP for j in tris[k])]
                used = set(keep)
                mv, mt, mn = list(P), [tris[k] for k in keep], [arm] * len(keep)
                rest = [k for k, o in enumerate(owner) if o != arm]
                ov, ot, on = list(P), [tris[k] for k in rest], [main_bone[tris[k][0]] for k in rest]
                for pn, (role, pv, pt) in shown.items():
                    V, T, N = (mv, mt, mn) if role == "held" and SP["props_follow"][pn] == arm else (ov, ot, on)
                    base = len(V)
                    V.extend(pv)
                    T.extend(tuple(base + j for j in tr) for tr in pt)
                    N.extend([pn] * len(pt))
                A, B = BVHTree.FromPolygons(mv, mt), BVHTree.FromPolygons(ov, ot)
                hits = {}
                for x, y in A.overlap(B):
                    k = "%s x %s" % (mn[x], on[y])
                    c = sum((mv[j] for j in mt[x]), Vector((0.0, 0.0, 0.0))) / 3.0
                    hits.setdefault(k, []).append(c)
                for k, cs in hits.items():
                    e = out[arm]["crossing"].setdefault(k, {"pairs": 0, "worst_at": 0.0, "from": round(t, 2), "to": 0.0})
                    e["to"] = round(t, 2)
                    if len(cs) > e["pairs"]:
                        e.update(pairs=len(cs), worst_at=round(t, 2), where=r3(sum(cs, Vector((0.0, 0.0, 0.0))) / len(cs)))
                for j in {j for tr in mt for j in tr}:
                    hit = B.find_nearest(mv[j])
                    if hit[0] is not None and (out[arm]["closest"] is None or hit[3] < out[arm]["closest"]["dist"]):
                        out[arm]["closest"] = {"dist": round(hit[3], 3), "share": round(t, 2), "to": on[hit[2]], "where": r3(mv[j])}
        end = skin(bones_at(a, b, 1.0))
        low = {}
        for p, m in zip(end, main_bone):
            low[m] = min(low.get(m, 9e9), p.y)
        out["end_box"], out["end_lowest_by_bone"] = box(end), {m: round(y, 3) for m, y in low.items()}
        res["steps"]["%s-%s" % (a, b)] = out
    if SP.get("pieces"):                                       # boxes only: the pieces were tested one by one above
        for q in dict.fromkeys(st["to"] for st in J["steps"]):
            res["steps"][q] = {"box": box(skin(bones_at(q, q, 1.0)))}
        json.dump(res, open(J["out"], "w", encoding="utf-8"), indent=1)
        return
    # every body part against every other at the end of each move: only crossings the rest pose does not already have
    groups = {}
    for tr in tris:
        m = max(set(main_bone[j] for j in tr), key=[main_bone[j] for j in tr].count)
        groups.setdefault(m, []).append(tr)

    def crossings(P):
        T = {m: BVHTree.FromPolygons(P, g) for m, g in groups.items()}
        ns, got = sorted(T), {}
        for i, x in enumerate(ns):
            for y in ns[i + 1:]:
                hit = T[x].overlap(T[y])
                if hit:
                    cs = [sum((P[j] for j in groups[x][h[0]]), Vector((0.0, 0.0, 0.0))) / 3.0 for h in hit]
                    got["%s x %s" % (x, y)] = (len(hit), r3(sum(cs, Vector((0.0, 0.0, 0.0))) / len(cs)))
        return got

    base = crossings(vs)
    res["new_crossings"] = {}
    for st in J["steps"]:
        P = skin(bones_at(st["to"], st["to"], 1.0))
        now = crossings(P)
        res["new_crossings"][st["to"]] = {k: {"pairs": n, "at_rest": base.get(k, (0,))[0], "where": w}
                                          for k, (n, w) in now.items() if n > base.get(k, (0,))[0]}
    f = SP.get("notepad_on_floor")
    if f:
        c = [float(x) for x in re.search(r"CFrame\.new\(([^)]*)\)", f["luau"]).group(1).split(",")]
        C = Matrix(((c[3], c[4], c[5], c[0]), (c[6], c[7], c[8], c[1]), (c[9], c[10], c[11], c[2]), (0, 0, 0, 1)))
        pv = [C @ p for p in props["Notepad"][0]]
        P = skin(bones_at("sniff", "sniff", 1.0))
        hits = BVHTree.FromPolygons(pv, props["Notepad"][1]).overlap(BVHTree.FromPolygons(P, tris))
        res["notepad_on_floor"] = {"box": box(pv), "crossing_pairs": len(hits)}
    json.dump(res, open(J["out"], "w", encoding="utf-8"), indent=1)


try:
    main()
except Exception:
    open(J["out"], "w", encoding="utf-8").write(json.dumps({"error": traceback.format_exc()}))
