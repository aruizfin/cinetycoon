"""Re-imports a creature and its props, poses them with the Luau keys written in its specs file, and tests every triangle
of both arms, and of what the paws hold, against everything else, all along each move. It tests the exported files and the
written numbers, not the builder. All in Roblox model axes. job.json beside this file:
{"body": fbx, "props": fbx, "specs": json, "out": json,
 "steps": [{"from": "rest", "to": "mah", "held": {"Notepad": 0.0}, "worn": {}}, ...]}
"held" and "worn" say from which share of the step a prop is visible: held ones move with an arm, worn ones with the head."""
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


def bones_at(a, b, t):
    M = {}
    for n in PIV:                         # parents come first in the list
        qa, qb = key(n, a), key(n, b)
        if qa.dot(qb) < 0:
            qb = -qb
        L = Matrix.Translation(PIV[n]) @ qa.slerp(qb, t).to_matrix().to_4x4() @ Matrix.Translation(-PIV[n])
        M[n] = M[PAR[n]] @ L if PAR[n] else L
    return M


def r3(v):
    return [round(c, 3) for c in v]


def box(vs):
    return {"min": r3([min(p[i] for p in vs) for i in range(3)]), "max": r3([max(p[i] for p in vs) for i in range(3)])}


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

    for st in J["steps"]:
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
