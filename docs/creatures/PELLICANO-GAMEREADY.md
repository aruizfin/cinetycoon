# Ciak Ciak Pellicano: game-ready model v01

**Status:** built and checked in Blender, **not imported into Studio yet**. Tag: [MVP]
(D-012: the MVP creature work is one Legendary). Keeps the glow-up pass 3 look
([GLOWUP.md](GLOWUP.md)) on the exact skeleton of the
[Blender brief](PELLICANO-BLENDER-BRIEF.md).

![Concept (pass 3) next to the game-ready v01](img/gameready/Pellicano_v01_preview.jpg)

## Files

| File | What | Where |
| --- | --- | --- |
| `Creature_Pellicano_v01.fbx` | Mesh + skeleton, texture embedded, no animation | Drive `01 Art/Creatures/Pellicano/` |
| `Pellicano_v01.blend` | Source scene (new `_v02`, `_v03` per change, never overwrite) | Same folder |
| `Pellicano_Atlas_v01.png` | The 1024 x 1024 texture (also inside the FBX) | Same folder |
| `tools/creature-glowup/lowpoly_pellicano.py` | Builds, skins, exports and renders it headless; can also build live in an open Blender | Repo |
| `tools/creature-glowup/paint_atlas.ps1` + `pellicano_atlas.json` | Paints the texture: colour swatches, gradients, diagonal clapper stripes, chalk slate, eye, film reel | Repo |

## Checked (FBX re-imported into an empty Blender)

| Check | Brief | v01 |
| --- | --- | --- |
| Triangles | under 5,000 (aim 3,000 to 4,000) | **3,988** |
| Meshes / materials / texture | 1 / 1 / 1024 | 1 / 1 / 1024, embedded |
| Bones | 11, names and pivots of section 5 | 11, exact names and pivots |
| Weights | max 4 per vertex, slate and clapper rigid | every vertex 100% on one bone; clapper + hook on `Mouth`, slate on `Head`; `Root` has none |
| Size | Legendary 6.5 to 8.5 tall, 5.2 wide max | 8.41 tall (beret stem), 4.26 wide, 8.26 long, feet at 0 |

What changed from the concept, on purpose:

- **Face reads at phone size:** the pupils, catchlights and a heavy, slanted
  upper lid are painted on the eyes, and the brows now point down at the
  middle. The concept's brows had their inner ends up, which reads worried
  rather than grumpy.
- **Diagonal clapper stripes** (the brief asked for them; Parts could only do straight ones).
- **Tail:** three black-tipped feathers that match the wing tips, instead of two flat planks.
- **Dropped:** the popcorn stuck to the beak and the separate pupil and shine
  balls, so the triangles can go where they show.

## Into Studio (step 7 of the brief)

1. **File > Import 3D**, pick the FBX. Scale Unit **Stud**, World Up **Top**,
   World Forward **Front**, Insert Using Scene Position, Anchored.
2. **Check the facing.** The beak must point the same way as a test avatar's
   face (-Z). If it comes in backwards, import again with World Forward set to **Back**.
   The export uses Z Forward / Y Up so that Roblox coordinates are
   (-x, z, y) of Blender's, which is the mapping the brief's pivot table uses.
3. Size check next to a 5-stud avatar: about 1.7 times as tall, feet on the floor.
4. Name the model `CiakCiakPellicano`, put it in `ReplicatedStorage > Assets > Creatures`.
5. Attachments (Roblox coordinates, model origin = feet). Put `BeakTip` under
   the `Mouth` bone so it follows the beak when it snaps:

   | Attachment | Position | Parent |
   | --- | --- | --- |
   | `BeakTip` | 0, 6.45, -5.75 | `Mouth` bone |
   | `AboveHead` | 0, 9.45, -0.85 | `Head` bone |
   | `ChestFx` | 0, 4.45, -1.6 (gold medallion) | `Spine` bone |

6. Bone frames: every bone is exported pointing up with roll 180 degrees, so
   in Roblox each `Bone` should come in with no rotation. If not, tell the
   code PR (joint maths assume the blocky version's frames).
7. Seated test (brief section 3): the belly bottom is 1.95 studs above the
   feet (1.25 below `Hips`).

Then the code PR from step 4 of the brief switches `Creatures.build` to this
model. The six animations are still to do.

## Score

**7/10, honestly.** The first creature that is actually game-ready: on budget,
one mesh, correct skeleton, and it still reads as the director pelican at
phone size. It gets an **8** once it is in Studio with the CIAK snap playing
on a phone. Weak spots: the wings are flat slabs, the body is a white box
from behind, and Roblox lighting will flatten the soft gradients a little.

DECISION (PROPOSED, D-046, Andres to confirm): Game-ready Ciak Ciak Pellicano v01
(3,988 tris, brief skeleton) is the MVP Legendary model; import and test it in
Studio before modelling any other creature.
