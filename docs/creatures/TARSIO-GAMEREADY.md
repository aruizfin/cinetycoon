# Occhio Occhio Tarsio: game-ready model v02

**Status:** in the game's code (D-094), built early: [In the game](#in-the-game-d-094)
below. Tag: [Release] (the MVP creature is the Pellicano, D-012). It is one of
the first two Rare game models; the other is [Bu Bu Opossum](OPOSSUM-GAMEREADY.md).

**Not imported yet.** In Studio the import is the upload (the Pellicano's import
test, 2026-12-24). Andres said yes to uploading it on 2026-12-25 (his card
"Upload all three"); until it is done, the game shows its blocky stand-in.
D-046 asked for the Pellicano to pass in Studio first; it did on
2026-12-24. The Tarsio uses its exporter, axes, bone roll and texture setup, so
the same import settings should work.

![Concept, game model card, 3/4 and back, and the model at guest size on a phone](img/gameready/Tarsio_v02_preview.jpg)

## Why the Tarsio and the Opossum

Several Rares can be on screen at once, small, on a phone. So the two to build
first were picked by how they read at guest size: each candidate rendered in
its game pose and shrunk to 64 and 36 pixels tall, on the cinema carpet and on
a red seat.

![The four candidates at guest size](img/gameready/Rares_guest_size_test.jpg)

| Rare | Size (tall x wide x deep) | At 36 px |
| --- | --- | --- |
| **Occhio Occhio Tarsio** | 5.41 x 3.10 x 3.72 | **picked**: bright orange, and the red and cyan 3D glasses still read as glasses |
| **Bu Bu Opossum** | 4.40 x 2.39 x 4.96 | **picked**: the white face, the red ticket tail and the striped popcorn box read on carpet and seat |
| Scinco | 4.80 x 3.31 x 4.64 | a striped tan lizard with no colour pop; its blue tongue isn't out in the game pose |
| Lucciola | 5.59 x 2.57 x 3.42 | navy: it nearly vanishes on the dark carpet |

## v02: under the roster's limit for a Rare

[ROSTER.md](ROSTER.md) caps a Rare's Blender model at **2,000 triangles**,
because Rares come most often. v01 had 2,803 (and the Opossum 2,824), so v02 is
a lighter build of the same creature. The shapes, outline, bones, pivots,
texture and gag stay the same:

- The body went from 1,498 triangles to 1,098. It is shaded with the normals of
  the 32,184-triangle plush shape it was reduced from (the usual game-art
  trick), so the lighter body doesn't look faceted.
- The ears keep every point of their outline with half the triangles. Legs,
  arms, tail, tuft, fingers and toe pads have fewer sides, and caps nobody can
  see are gone.
- The lenses are 12-sided but painted as true circles on the white card, so
  they look rounder than v01's.

![v01 and v02 side by side, up close and at guest size](img/gameready/Rares_v01_v02_compare.jpg)

| Mean colour difference, v01 against v02 (0 to 255) | 96 px | 64 px | 36 px |
| --- | --- | --- | --- |
| Tarsio, on the carpet / on a seat | 5.2 / 4.4 | 4.9 / 4.2 | 4.5 / 3.9 |
| Opossum, on the carpet / on a seat | 2.7 / 2.3 | 2.4 / 2.0 | 1.9 / 1.6 |

For scale, the same measure gives 47 to 94 for a different pose or camera
angle. The two read the same, so **v02 is the final** and v01 is dropped.

## What it is

| | Game model v02 |
| --- | --- |
| Body | one smooth plush shape (metaballs frozen into a mesh, mirrored, reduced to 1,098 triangles): the pear body, the big round head, the muzzle and the cheek ruff of its p12 card |
| Parts in the same mesh | tall leaf-shaped ears (pink inside), long thin arms with three knobbly fingers, slim legs, the tarsier's long feet with round pink toe pads, the long thin tail with a cream tuft, and the 3D glasses: a white card frame, a red lens on its left, a cyan lens on its right, temples back to the ears |
| Joins | smooth weights (up to 3 bones per vertex) at the hips, chest, neck, shoulders and jaw |
| Texture | one 1024 x 1024 texture painted for this model: orange fur darkening toward the feet, a cream belly, a paler face disc, a cream muzzle, a pink nose, a smile and blush. The lenses carry the big cross-eyed cartoon eyes. Under the glasses, painted on the face: its real eyes, tiny and shocked |
| Bones | the creature bone set at the pivots of its concept skeleton, plus `Glasses` for the gag: 12 |
| Triangles | **1,952** (the roster's limit for a Rare is 2,000) |
| Size | 5.39 tall, 3.02 wide, 3.59 deep (Rare: 4 to 6.5 tall, 5.2 wide max), feet at 0 |
| Belly bottom (seat) | 1.06 above the feet, 0.29 below the `Hips` pivot |

Left out of the mesh: the springs, the scream and the pop burst of its OCCHIO!
card (effects, see below).

## Files

| File | What | Where it goes |
| --- | --- | --- |
| `Creature_Tarsio_v02.fbx` | Mesh + skeleton, texture embedded, no animation | Drive `01 Art/Creatures/Tarsio/` |
| `Tarsio_Atlas_v02.png` | The 1024 x 1024 texture (also inside the FBX) | Same folder |
| `Tarsio_v02.blend` | Source scene (new `_v03` per change, never overwrite) | Same folder |
| `Tarsio_specs_v02.json` | Every number in this page, machine-readable (bones, attachments, the glasses pivot, clearance and OCCHIO! move) | Same folder |
| `fbx_check_v02.json` | What the re-import found, shading included | Same folder |
| `pose_checks_v02.json` | Worst edge stretch and lowest point of each test pose | Same folder |
| `tools/creature-glowup/lowpoly_tarsio.py` | Builds, paints, skins, exports and renders it headless; the OCCHIO! and munch pose tests; the glasses clearance test. `"detail": "lite"` (the default) builds v02, `"full"` the heavier v01 mesh | Repo |
| `tools/creature-glowup/lowpoly_rare.py` | Shared by the Rare game models: the plush body, the texture painter (it paints from rays at the body, so paint and UVs always agree), parts, rig, checks, renders. Uses `lowpoly_pellicano.py` | Repo |
| `tools/creature-glowup/tarsio_atlas_v02.json` | The texture layout: swatches, lenses, ear, face, body front and back | Repo |
| `tools/creature-glowup/check_fbx.py` | Re-imports an FBX into an empty scene and writes what it finds | Repo |
| `tools/creature-glowup/check_normals.py` | Checks that the smooth shading survived the FBX | Repo |
| `tools/creature-glowup/compare_lod.ps1` | The side-by-side of two versions at guest size, with the difference numbers above | Repo |
| `tools/creature-glowup/run-blender-own.ps1` | Runs one headless Blender job and waits for (or stops) only its own process | Repo |

## Checked (FBX re-imported into an empty Blender)

| Check | Target | v02 |
| --- | --- | --- |
| Triangles | Rare: under 2,000 (ROSTER.md) | **1,952** |
| Meshes / materials / texture | 1 / 1 / 1024 | 1 / 1 / 1024, embedded |
| Bones | the creature set, same names and parents | Root, Hips, Spine, Neck, Head, Mouth, LeftArm, RightArm, LeftLeg, RightLeg, Tail, plus `Glasses` (parent `Head`): 12 |
| Weights | max 4 per vertex, every leaf bone weighted | max 3, all normalized. Every leaf bone has weights, so Keep Zero Influence Bones OFF drops none: `Glasses` 90 vertices, `Mouth` 29, `Tail` 78, each arm 63, each leg 78. `Root` has none |
| Size | Rare: 4 to 6.5 tall, 5.2 wide max | 5.39 tall, 3.02 wide, 3.59 deep, feet at 0.007 |
| Smooth shading | survives the FBX | it does: the normals lean from plain ones by the same amount before the export and after the re-import (4.0 degrees on average) |
| Glasses at rest | off the face | 0.195 studs off the face at the nearest point, no vertex inside the body |
| Poses | OCCHIO! and munch from bones alone | both work, nothing tears (worst edge stretch 1.51 and 1.38) |

![OCCHIO! on its card, OCCHIO! from bones alone, munch and a close-up](img/gameready/Tarsio_v02_poses.jpg)

## OCCHIO! (the `Glasses` bone)

Its gag: the 3D glasses spring off its face, its arms fly up, it hops, and its
real eyes turn out to be tiny.

- **`Glasses` bone:** parent `Head`, pivot at the centre of the bridge, on the
  face surface just behind the frame. Roblox (model origin = feet):
  **0, 3.72, -1.093**. Blender: 0, -1.093, 3.72.
- **Weights:** the frame, both lenses and both temples are 100% on `Glasses`;
  nothing else is on it.
- **The pop:** the glasses move 0.9 to its right, 0.55 up and 1.3 forward, then
  turn 24 degrees about the up axis and tip 12 degrees. In model axes (front =
  -Z, its right = +X) that is
  `T = CFrame.new(0.9, 0.55, -1.3) * CFrame.Angles(0, math.rad(24), 0) * CFrame.Angles(0, 0, math.rad(-12))`.
  The arms swing up (each arm bone 140 degrees about the front axis, outward)
  and `Root` lifts 0.3 for the hop. As with the Stellina's peek, write it so it
  works whatever the bone frames turn out to be (read with the Transform at
  identity): `local r = (model:GetPivot():Inverse() * glasses.WorldCFrame).Rotation`,
  then `glasses.Transform = r:Inverse() * T * r`. If the bones come in turned
  180 degrees about Y, as the Pellicano's did, that is
  `CFrame.new(-0.9, 0.55, 1.3) * CFrame.Angles(0, math.rad(24), 0) * CFrame.Angles(0, 0, math.rad(12))`.
- **Tiny shocked eyes:** painted on the face under the glasses (a white ring
  around a pinprick pupil). Hidden while the glasses are on, they show as soon
  as the glasses move.
- **Effects, not mesh** [Release]: the springs between the face and the flying
  glasses (a Beam each, from the face to `GlassesFx`), the pop burst in red and
  cyan, and the scream. `GlassesFx` sits in front of the bridge for them.
- **Munch:** `Mouth` sits behind the muzzle and holds the lower muzzle; it
  drops 10 degrees to munch, `CFrame.Angles(math.rad(-10), 0, 0)` in model axes.

## Into Studio (approved by Andres on 2026-12-25)

Since D-066 the game loads each model by its ids when a server starts and adds
the points itself, so steps 4 and 5 below are not needed any more: write down
the ids and the boxes, then delete the model from the place.

1. **File > Import 3D**, pick the FBX, with the settings that worked in the
   Pellicano's import test (2026-12-24): Import Only as a Model ON, Add to
   Workspace ON, Insert Using Scene Position ON, Keep Zero Influence Bones OFF,
   Set Pivot to Scene Origin ON, Anchored ON, Uses Cages OFF, World Forward
   **Front**, World Up **Top**, Scale Unit **Stud**. Studio uploads the mesh and
   the texture even with Upload OFF, so the import is the upload.
2. **Check the facing.** The glasses must face the same way as a test avatar's
   face (-Z). If they come in backwards, import again with World Forward set
   to **Back**.
3. Size check next to a 5-stud avatar: about as tall, feet on the floor. Look at
   the shading too: v02 carries its own smooth normals, which the Pellicano
   doesn't, so the Pellicano's test says nothing about them. If Studio
   recomputes them, the body looks a little more faceted and nothing else changes.
4. Name the model `OcchioOcchioTarsio`, put it in `ReplicatedStorage > Assets > Creatures`.
5. Attachments (Roblox coordinates, model origin = feet):

   | Attachment | Model position | Parent | Position under the bone (turned 180° about Y) |
   | --- | --- | --- | --- |
   | `BeakTip` | 0, 2.86, -1.161 (the smile, under the nose) | `Mouth` bone | 0, -0.14, 0.461 |
   | `AboveHead` | 0, 5.997, -0.1 | `Head` bone | 0, 3.397, 0 |
   | `ChestFx` | 0, 1.85, -0.98 (in front of the belly) | `Spine` bone | 0, 0.05, 0.98 |
   | `GlassesFx` | 0, 3.72, -1.46 (in front of the bridge) | `Glasses` bone | 0, 0, 0.367 |

   The model positions are for `WorldPosition` with the model unrotated at its
   import position; type the last column into `Position`.
6. Bone frames: the Pellicano's import test found `Root` turned 180° about Y
   and the other bones with no rotation under it, from the same exporter. So
   each bone's own axes, `Glasses` included, should be the model's axes turned
   180° about Y. Check `Root` after the import, and write pose code with the
   conversion in the OCCHIO! section.
7. **Seated:** the belly bottom is 1.06 above the feet, 0.29 below the `Hips`
   pivot. Seated, the legs fold forward and the belly rests on the cushion, so
   with the root centre at the `Hips` height the seat offset is 0.29.

Then the code PR adds its species sheet with these joints (pivots in Roblox
model coordinates): Hips 0, 1.35, 0; Spine 0, 1.8, 0; Neck 0, 2.45, -0.05;
Head 0, 2.6, -0.1; Mouth 0, 3.0, -0.7; LeftArm -0.72, 2.25, -0.1; RightArm
0.72, 2.25, -0.1; LeftLeg -0.42, 1.25, 0.05; RightLeg 0.42, 1.25, 0.05; Tail
0, 1.5, 0.6; `Glasses` 0, 3.72, -1.093 (parent `Head`). The animations are
still to do.

## Score

**7/10, honestly.** Under the roster's limit (1,952 of 2,000, so six of them on
screen cost less than three 4,700-triangle Legendaries), one mesh, one texture,
the shared bone names, and it reads at 36 pixels: orange plus red and cyan says
"the tarsier with the 3D glasses" before anything else. OCCHIO! works from one
bone, and the tiny shocked eyes are already on the face. Weak spots: the arms
and legs are plain thin tubes, with a visible corner at the elbows up close; the
tail's curl shows its straight steps from behind; the fur is a soft painted
streak, nothing more; and the best part of the card (the springs, the scream,
the burst) has to come from effects. It gets an **8** once it is in Studio with
OCCHIO! playing on a phone, springs included.

DECISION (D-091, PROPOSED, with the [Opossum](OPOSSUM-GAMEREADY.md)): Game-ready Occhio
Occhio Tarsio v02 (1,952 tris, under the roster's 2,000 for a Rare; the
creature bone set plus `Glasses` at 0, 3.72, -1.093) is one of the first two Rare models, [Release], with OCCHIO!
from bones and effects; it goes into Studio only after Andres approves
uploading Rares, because the import is the upload.

## In the game (D-094)

**Status: PROPOSED, [Release] built early.** One of the game's first two Rare
guests, with the [Opossum](OPOSSUM-GAMEREADY.md): 1 guest in 18 is a Rare, the
two take turns, and each pays twice what a person pays. **Scope, said plainly:
D-010 and D-012 keep the MVP to people and one Legendary. That still stands;
nothing here is needed for it.** No save change.

![Its moments on its blocky stand-in: idle, the glasses hop, OCCHIO!, the glasses fly back](img/roster/OcchioOcchioTarsio_MOMENTS.jpg)

| Piece | Where | What it does |
| --- | --- | --- |
| Its sheet | `src/shared/Creatures/OcchioOcchioTarsio.luau` | The model's ids, box and points, and the blocky stand-in behind it: 39 parts on the model's exact joints, 5.39 tall, 2.99 wide, `Glasses` a joint of its own. Ids at 0 show the stand-in on purpose; it also walks in if Roblox can't load the model |
| Its habits | the sheet's `habits` | New for every creature: how it munches (a jaw drops, a beak's top half lifts), how it sits (its tail swings to its right, out of the backrest) and how its arms come up for the snacks it bought |
| Poses | `Logic/CreaturePose` | `Blink` and `Occhio`, the model's own key: 0.9 to its right, 0.55 up, 1.3 out, turned 24 degrees and tipped 12 |
| Effect | `Controllers/CreatureFx` | `pop3d`: a red and a cyan burst, and a spring behind each lens until the glasses are back |
| Dev command | `DevCommands` | `/rare tarsio` (`/rare 3` adds three Rares) |

**Arrival (Blink, 0.8 s).** As it comes in your door, its glasses hop on its
face, twice, with a hollow little bonk: they are far too big for it. No word.

**Served (Occhio, 0.95 s)**, at the counter, turned to you if you are within 30
studs:

| At | What happens |
| --- | --- |
| 0.12 s | "OCCHIO!": the glasses jump at you on two springs in a red and cyan flash, its arms fly up, it hops, and its real eyes turn out to be tiny. A springy boink |
| 0.68 s | The glasses fly back... |
| 0.86 s | ...and are on its face again |

**Seated** it is itself for the whole film. A person at the 20-guest limit turns
into a plain figure (D-055); a Rare or an Epic keeps its own model in its seat.
Its snacks stand on its raised hands, like a waiter's.

**No star.** A small tag with its name and RARE in blue, seen from 60 studs and
gone once it sits; no outline, no light, no carpet, no banner. Its word is three
quarters of a star's and its sounds are heard from 60 studs, not 140.

**Sounds**: [docs/29](../29-SOUND-AND-MUSIC.md), section 3.

Still to do: the Studio import and test, its Blender animations (procedural
poses stand in), ducking what flies out of the screen, and its favourite film's
tip ([Release], ROSTER.md).

DECISION (D-094, PROPOSED): Occhio Occhio Tarsio and Bu Bu Opossum are the first
Rare guests, 220 in 4,000 between them (half of D-045's 440), x2, with their
game-ready models and the blocky stand-ins behind them.
