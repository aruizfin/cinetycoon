# Ciak Ciak Pellicano: game-ready model v02 with eyes B

**Status:** built and checked in Blender, picked by Andres on 2026-12-25 (eyes B,
"big and friendly"), and in the game since D-088 with v01 behind it
([PELLICANO-GAMEREADY.md](PELLICANO-GAMEREADY.md), "v02 in the game"). Tag:
[MVP]. A **drop-in mesh swap for v01**
([PELLICANO-GAMEREADY.md](PELLICANO-GAMEREADY.md)): same 11 bones at the same
pivots, same belly height, same attachment points, same texture layout. Only
the shape, the face and the texture image change.

![v01 next to v02 with eyes B](img/gameready/Pellicano_v02_eyesB_preview.jpg)

## What changed from v01

| | v01 (in the code now) | v02 + eyes B |
| --- | --- | --- |
| Bones | 11 | **the same 11, same names, parents and pivots** (checked by re-importing the FBX) |
| Weights | every vertex 100% on one bone, `Root` none | the same |
| Triangles | 3,988 | 3,768 |
| Height | 8.408 (beret stem) | 8.408, the same |
| Width | 4.257 | 3.83 (the plump wings sit closer) |
| Length | 8.262 | 8.43 (the tail fan reaches 0.17 further back) |
| Feet / beak front | 0 / -5.67 | the same |
| Belly bottom | 1.95 (1.25 below `Hips`) | **1.95, the same** |
| Attachments | `BeakTip`, `AboveHead`, `ChestFx` | **unchanged**: the beak, the beret and the medallion did not move |
| Body | two boxes (a white box from behind) | a round pear body with a cream bib |
| Wings | flat slabs | plump folded wings, four black-tipped primaries, three coverts |
| Tail | three feathers | a fan of five |
| Head and face | boxy head, angry amber eyes, orange patches | rounder head; eyes B: big round brown eyes with catchlights, black brows, no orange patch |
| Texture | `Pellicano_Atlas_v01.png` | `Pellicano_Atlas_v02_eyesB.png`: the same layout with the eye square repainted, so the game needs this new image |

## Files

| File | What | Where |
| --- | --- | --- |
| `Creature_Pellicano_v02_eyesB.fbx` | Mesh + skeleton, texture embedded, no animation | Drive `01 Art/Creatures/Pellicano/` |
| `Pellicano_Atlas_v02_eyesB.png` | The 1024 x 1024 texture (also inside the FBX) | Same folder |
| `Pellicano_v02_eyesB.blend` | Source scene (new `_v03` per change, never overwrite) | Same folder |
| `Pellicano_specs_v02_eyesB.json` | Every number on this page, machine-readable | Same folder |
| `tools/creature-glowup/lowpoly_pellicano_v02.py` | The v02 shape (body, wings, tail, head) on top of `lowpoly_pellicano.py` | Repo |
| `tools/creature-glowup/lowpoly_pellicano_eyes.py` | v02 with one of the five eye options (`"style": "bright"` is eyes B) | Repo |
| `tools/creature-glowup/paint_eye_styles.ps1` | Repaints only the eye square of the v01 texture for an eye option | Repo |
| `tools/creature-glowup/check_fbx.py` | Re-imports an FBX and reports what the game will see; now also lists every mesh in a file | Repo |

## Into Studio

The same steps as v01, with the settings that worked in the v01 import test
(2026-12-24): Import Only as a Model ON, Add to Workspace ON, Insert Using
Scene Position ON, Keep Zero Influence Bones OFF, Set Pivot to Scene Origin ON,
Anchored ON, Uses Cages OFF, World Forward **Front**, World Up **Top**, Scale
Unit **Stud**. Studio uploads the mesh and the texture even with Upload OFF,
so the import is the upload.

| Attachment | Model position (origin = feet) | Parent | Position under the bone (if it comes in turned 180° about Y) |
| --- | --- | --- | --- |
| `BeakTip` | 0, 6.45, -5.75 | `Mouth` bone | 0, -0.1, 3.85 |
| `AboveHead` | 0, 9.45, -0.85 | `Head` bone | 0, 3.25, -0.15 |
| `ChestFx` | 0, 4.45, -1.6 | `Spine` bone | 0, 0.55, 1.6 |

**Bone frames.** The v01 import test found that `Root` comes in turned 180°
about Y and the other bones have no rotation under it. So each bone's own axes
are the model's axes turned 180° about Y: local +X = model -X, local +Z = model
-Z. Pose code that thinks in model axes must convert:
`bone.Transform = r:Inverse() * offset * r`, where
`r = (model:GetPivot():Inverse() * bone.WorldCFrame).Rotation`.

## Score

**8/10** (v01 was 7). It is the same rig, so nothing in the code has to move.
It no longer looks like a box from behind, and the friendly eyes read at
phone size. Weak spots: the head is still a rounded box, and the wing feathers
are flat cards.

DECISION (D-088, DECIDED: Andres picked eyes B on 2026-12-25): the in-game
Ciak Ciak Pellicano uses game model v02 with eyes B (3,768 tris), a drop-in
swap for v01 with the same bones, pivots, belly height and attachments.
