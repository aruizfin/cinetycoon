"""Re-imports an exported FBX into an empty scene and reports what a game engine will see.
job.json: {"fbx": <path>, "out": <json report path>}
"""
import bpy, json, os, math

HERE = os.path.dirname(os.path.abspath(__file__))
JOB = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
rep = {}
try:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # import with the same axes we exported with, so Blender coordinates round-trip
    bpy.ops.import_scene.fbx(filepath=JOB["fbx"], axis_forward="Z", axis_up="Y", use_image_search=False)
    rep["objects"] = [(o.name, o.type, o.parent.name if o.parent else None) for o in bpy.data.objects]
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    rep["mesh_count"] = len(meshes)
    rep["all_meshes"] = []          # every mesh, for FBX files that hold several (the walrus props)
    for o in meshes:
        co = [o.matrix_world @ v.co for v in o.data.vertices]
        rep["all_meshes"].append({
            "name": o.name, "tris": sum(len(p.vertices) - 2 for p in o.data.polygons),
            "min": [round(min(c[k] for c in co), 3) for k in range(3)],
            "max": [round(max(c[k] for c in co), 3) for k in range(3)],
            "materials": [m.name for m in o.data.materials if m], "vertex_groups": len(o.vertex_groups),
            "parent": o.parent.name if o.parent else None})
    if meshes:
        me = meshes[0].data
        rep["tris"] = sum(len(p.vertices) - 2 for p in me.polygons)
        rep["materials"] = [m.name for m in me.materials if m]
        rep["uv_layers"] = [u.name for u in me.uv_layers]
        rep["vertex_groups"] = [g.name for g in meshes[0].vertex_groups]
        mx = 0
        for v in me.vertices:
            mx = max(mx, len([g for g in v.groups if g.weight > 1e-4]))
        rep["max_influences"] = mx
        rep["armature_modifier"] = [m.object.name for m in meshes[0].modifiers if m.type == "ARMATURE" and m.object]
        zs = [(meshes[0].matrix_world @ v.co).z for v in me.vertices]
        ys = [(meshes[0].matrix_world @ v.co).y for v in me.vertices]
        rep["height"] = round(max(zs) - min(zs), 3)
        rep["front_y"] = round(min(ys), 3)
    if arms:
        a = arms[0]
        rep["bones"] = {b.name: {"head": [round(c, 3) for c in (a.matrix_world @ b.head_local)],
                                 "parent": b.parent.name if b.parent else None} for b in a.data.bones}
    rep["images"] = [(i.name, list(i.size), bool(i.packed_file)) for i in bpy.data.images]
    rep["ok"] = True
except Exception as e:
    import traceback
    rep["error"] = traceback.format_exc()
json.dump(rep, open(JOB["out"], "w"), indent=1)
