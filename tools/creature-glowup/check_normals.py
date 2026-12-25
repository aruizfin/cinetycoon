"""Did the body's smooth shading (lowpoly_rare.plush_normals) survive the FBX? Re-imports it into an empty scene and
compares how far its normals lean from plain ones with the numbers in the specs file; adds the result to the
re-import check.   job.json: {"fbx": ..., "specs": specs_vNN.json, "check": fbx_check_vNN.json}"""
import json
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import lowpoly_rare as R  # noqa: E402

job = json.load(open(os.path.join(HERE, "job.json"), encoding="utf-8-sig"))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=job["fbx"])
me = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.polygons)).data
was, now = json.load(open(job["specs"]))["shading_normals_deg"], R.normal_stats(me)
ok = abs(was[0] - now[0]) < 0.3 and abs(was[1] - now[1]) < 3.0
c = json.load(open(job["check"]))
c["shading_normals_deg"] = {"exported": was, "reimported": now, "kept": ok}
json.dump(c, open(job["check"], "w"), indent=1)
print("shading normals exported %s reimported %s kept=%s" % (was, now, ok))