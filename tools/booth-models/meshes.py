"""Writes the meshes of an exported FBX as JSON, for the pictures of the items
on their catalog cards (tools/catalog-render).

    <python with bpy> tools/booth-models/meshes.py <Cinema_v01.fbx> <out.json>

The FBX is opened as Roblox's 3D Importer opens it, so the cards show the
very meshes that are uploaded. The JSON: "<item>/<piece>" (the names of
src/shared/BoothMeshes.luau) to its triangles' corners, in studs from the
item's pivot, in Roblox's axes: p positions, n normals, u picture
coordinates, c the shading in the painted pieces' vertex colours.
"""

import json
import sys

import bpy

from build import MODELS

ITEMS = {"Ticket": "ticket_booth", "Snack": "snack_bar", "Front": "marquee_front"}


def corners(ob, away):
    mesh = ob.data
    mesh.calc_loop_triangles()
    uv = mesh.uv_layers.active.data if mesh.uv_layers else None
    shade = mesh.color_attributes.get("Shade")
    p, n, u, c = [], [], [], []
    for triangle in mesh.loop_triangles:
        for loop in triangle.loops:
            spot = mesh.vertices[mesh.loops[loop].vertex_index].co
            normal = mesh.corner_normals[loop].vector
            # Blender's x right, front -y, up z to Roblox's -x, up y, front -z.
            p += [round(-(spot.x - away[0]), 4), round(spot.z - away[2], 4), round(spot.y - away[1], 4)]
            n += [round(-normal.x, 3), round(normal.z, 3), round(normal.y, 3)]
            if uv:
                u += [round(uv[loop].uv.x, 5), round(uv[loop].uv.y, 5)]
            if shade:
                at = loop if shade.domain == "CORNER" else mesh.loops[loop].vertex_index
                c.append(round(shade.data[at].color_srgb[0], 3))
    return {"p": p, "n": n, "u": u, "c": c}


def main():
    source, target = sys.argv[1], sys.argv[2]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=source, axis_forward="Z", axis_up="Y", use_image_search=False)
    out = {}
    for ob in bpy.data.objects:
        if ob.type != "MESH":
            continue
        ob.data.transform(ob.matrix_world)
        model, piece = ob.name.split("_", 1)
        piece = piece.split(".")[0]
        out[f"{ITEMS[model]}/{piece}"] = corners(ob, MODELS[model][1])
    with open(target, "w") as file:
        json.dump(out, file, separators=(",", ":"))
    print(f"{len(out)} meshes, {sum(len(m['p']) // 9 for m in out.values())} triangles in {target}")


if __name__ == "__main__":
    main()
