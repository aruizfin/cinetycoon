# Bu Bu Opossum: game-ready model v02

**Status:** in the game's code (D-094), built early: [In the game](#in-the-game-d-094)
below. Tag: [Release] (the MVP creature is the Pellicano, D-012). It is one of
the first two Rare game models; the other is
[Occhio Occhio Tarsio](TARSIO-GAMEREADY.md), which also explains how the two
were picked (how they read at guest size on a phone).

**Not imported yet.** In Studio the import is the upload (the Pellicano's import
test, 2026-12-24). Andres said yes to uploading it on 2026-12-25 (his card
"Upload all three"); until it is done, the game shows its blocky stand-in.
D-046 asked for the Pellicano to pass in Studio first; it did on
2026-12-24. The Opossum uses its exporter, axes, bone roll and texture setup,
so the same import settings should work.

![Concept, game model card, 3/4 and back, and the model at guest size on a phone](img/gameready/Opossum_v02_preview.jpg)

## v02: under the roster's limit for a Rare

[ROSTER.md](ROSTER.md) caps a Rare's Blender model at **2,000 triangles**, and
v01 had 2,824. v02 is the same creature, bones, texture and gag with a
1,130-triangle body (v01: 1,498), shaded with the normals of the
28,382-triangle plush shape it was reduced from so it doesn't look faceted;
fewer faces on the feet, toes, hands, arms, nose, sweat drop and popcorn;
straight whiskers; and no caps nobody can see. At guest size it reads the same
as v01 (mean colour difference 1.6 to 2.7 out of 255; the side-by-side is on
the [Tarsio page](TARSIO-GAMEREADY.md)), so **v02 is the final** and v01 is
dropped.

## What it is

| | Game model v02 |
| --- | --- |
| Body | one smooth plush shape (metaballs frozen into a mesh, mirrored, reduced to 1,130 triangles): the round body, the head, the long tapered snout, cheeks and jowls, and a ring of scruffy tufts on its outline, as on its p12 card |
| Parts in the same mesh | dark oval ears with a mauve inside and pale tips, the pink nose, four whiskers, grey arms hugging the popcorn box with pink hands on its sides, dark legs, pink hand-like hind feet with four toes and a thumb, the red and white striped popcorn box with a bed of popcorn and five popped kernels, the sweat drop, and the tail: six straight ADMIT ONE tickets in a curl |
| Joins | smooth weights (up to 3 bones per vertex). The head's weight comes from the plush shape itself (how much of the shape there is head, snout, cheeks and jowls rather than body), blurred over the mesh, so the head turns without tearing the jowls even though it has no neck |
| Texture | one 1024 x 1024 texture painted for this model: lavender-grey fur, a paler belly, the white face under a grey crown, big worried brown eyes glancing to its right, worried brows, blush, whisker dots and a small frown |
| BU! face | a second texture on the same UVs: X eyes, no brows, the mouth open and the tongue out. Swap it in for the play-dead moment |
| Bones | the creature bone set at the pivots of its concept skeleton: 11. The concept builds it 1.12 times bigger to clear the 4-stud Rare minimum, and so does the model |
| Triangles | **1,948** (the roster's limit for a Rare is 2,000) |
| Size | 4.37 tall, 2.36 wide, 5.00 deep with the ticket tail (Rare: 4 to 6.5 tall, 5.2 wide max), feet at 0 |
| Belly bottom (seat) | 0.44 above the feet, 0.73 below the `Hips` pivot |

## Files

| File | What | Where it goes |
| --- | --- | --- |
| `Creature_Opossum_v02.fbx` | Mesh + skeleton, texture embedded, no animation | Drive `01 Art/Creatures/Opossum/` |
| `Opossum_Atlas_v02.png` | The 1024 x 1024 texture (also inside the FBX) | Same folder |
| `Opossum_Dead_Atlas_v02.png` | The BU! face texture, same UV layout | Same folder |
| `Opossum_v02.blend` | Source scene (new `_v03` per change, never overwrite) | Same folder |
| `Opossum_specs_v02.json` | Every number in this page, machine-readable | Same folder |
| `fbx_check_v02.json` | What the re-import found, shading included | Same folder |
| `pose_checks_v02.json` | Worst edge stretch and lowest point of each test pose | Same folder |
| `tools/creature-glowup/lowpoly_opossum.py` | Builds, paints (both faces), skins, exports and renders it headless; the BU! and nibble pose tests. `"detail": "lite"` (the default) builds v02, `"full"` the heavier v01 mesh | Repo |
| `tools/creature-glowup/lowpoly_rare.py` | Shared by the Rare game models, see the Tarsio page. Uses `lowpoly_pellicano.py` | Repo |
| `tools/creature-glowup/opossum_atlas_v02.json` | The texture layout: swatches, popcorn box, popcorn bed, ears, face, body front and back, tickets | Repo |

## Checked (FBX re-imported into an empty Blender)

| Check | Target | v02 |
| --- | --- | --- |
| Triangles | Rare: under 2,000 (ROSTER.md) | **1,948** |
| Meshes / materials / texture | 1 / 1 / 1024 | 1 / 1 / 1024, embedded |
| Bones | the creature set, same names and parents | Root, Hips, Spine, Neck, Head, Mouth, LeftArm, RightArm, LeftLeg, RightLeg, Tail: 11 |
| Weights | max 4 per vertex, every leaf bone weighted | max 3, all normalized. Every leaf bone has weights, so Keep Zero Influence Bones OFF drops none: `Mouth` 119 vertices, `Tail` 48, each arm 43, each leg 71. `Root` has none |
| Size | Rare: 4 to 6.5 tall, 5.2 wide max | 4.37 tall, 2.36 wide, 5.00 deep, feet at 0.011 |
| Smooth shading | survives the FBX | it does: the normals lean from plain ones by the same amount before the export and after the re-import (4.7 degrees on average) |
| Tickets | no two faces in one plane | every other ticket is a little thicker, so where two overlap at the tight end of the curl they never share a plane (it would flicker in the game) |
| Poses | BU! and nibble from bones alone | both work, nothing tears (worst edge stretch 1.93 in BU!, where a jowl meets the chest, and 1.11 in the nibble) |

![BU! on its card, BU! from bones alone with the play-dead face, nibble and a close-up](img/gameready/Opossum_v02_poses.jpg)

## BU! (bones and a face swap)

Its gag: the scary bit gets it, and it plays dead.

- **The pose, from bones alone:** `Hips` tips it onto its back (85 degrees
  back and 90 degrees round, as on the card), the neck and head roll its head
  35 degrees to the side between them (12 on `Neck`, 23 on `Head`), the arms
  and legs go stiff in the air (each arm 80 degrees, each leg 75 degrees, the
  legs splayed 10 degrees), the ticket tail flops onto the floor beside it
  (`Tail`, 86 degrees; left alone, it props the body up in the air), and `Root`
  drops it onto the floor. The popcorn box is on `Spine`, so it tips over with
  the body. It is a reference for the animator, not a finished animation.
- **The face:** swap the MeshPart's texture to `Opossum_Dead_Atlas_v02.png`
  for the BU! moment (X eyes, tongue out), and back after. Same UVs, so it is
  one mesh upload and two texture uploads.
- **Effects, not mesh** [Release]: on its card the popcorn flies and the ticket
  roll unspools across the floor. Popcorn is a burst from `ChestFx`; the
  unspooled tickets would need their own prop.
- **Nibble:** `Mouth` holds the front of the snout, the nose and the whiskers;
  it dips 8 degrees to nibble, `CFrame.Angles(math.rad(-8), 0, 0)` in model
  axes, with a 5-degree nod of `Head`.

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
2. **Check the facing.** The snout and the popcorn box must face the same way
   as a test avatar's face (-Z). If they come in backwards, import again with
   World Forward set to **Back**.
3. Size check next to a 5-stud avatar: a little shorter, feet on the floor. Look
   at the shading too, as on the Tarsio page: v02 carries its own smooth normals.
4. Name the model `BuBuOpossum`, put it in `ReplicatedStorage > Assets > Creatures`.
5. Attachments (Roblox coordinates, model origin = feet):

   | Attachment | Model position | Parent | Position under the bone (turned 180° about Y) |
   | --- | --- | --- | --- |
   | `BeakTip` | 0, 2.834, -2.128 (the mouth, under the pink nose) | `Mouth` bone | 0, -0.134, 0.504 |
   | `AboveHead` | 0, 4.976, -0.448 | `Head` bone | 0, 1.784, 0.112 |
   | `ChestFx` | 0, 2.856, -1.434 (just above the popcorn box, which covers the chest) | `Spine` bone | 0, 1.176, 1.434 |

   The model positions are for `WorldPosition` with the model unrotated at its
   import position; type the last column into `Position`.
6. Bone frames: the Pellicano's import test found `Root` turned 180° about Y
   and the other bones with no rotation under it, from the same exporter. So
   each bone's own axes should be the model's axes turned 180° about Y. Check
   `Root` after the import; a pose written in model axes converts as on the
   Tarsio page.
7. **Seated:** the belly bottom is 0.44 above the feet, 0.73 below the `Hips`
   pivot. It sits on its round bottom with its short legs forward, so with the
   root centre at the `Hips` height the seat offset is 0.73.
8. The BU! face: upload `Opossum_Dead_Atlas_v02.png` with it.

Then the code PR adds its species sheet with these joints (pivots in Roblox
model coordinates, already times 1.12): Hips 0, 1.176, 0; Spine 0, 1.68, 0;
Neck 0, 2.912, -0.224; Head 0, 3.192, -0.336; Mouth 0, 2.968, -1.624; LeftArm
-0.694, 2.576, -0.504; RightArm 0.694, 2.576, -0.504; LeftLeg -0.47, 1.008,
0.056; RightLeg 0.47, 1.008, 0.056; Tail 0, 1.12, 0.896. The animations are
still to do.

## Score

**7/10, honestly.** Under the roster's limit (1,948 of 2,000), one mesh, the
shared bone names, and the clearest joke of the Rares at guest size: a worried
white face, a striped popcorn box and a tail of red tickets read at 36 pixels
on the carpet and on a seat. BU! is a real play-dead pose from bones, and the
second face texture sells it. Weak spots: plain tube arms and legs; a slightly
lumpy back where the scruffy tufts start; popcorn that looks blocky up close; a
ticket tail that sticks out about 1.6 studs behind its back, so it goes through
a seat's backrest unless the seated pose swings `Tail` up; and the flying
popcorn and the unspooling ticket roll have to come from effects. It gets an
**8** once it is in Studio playing BU! on a phone.

DECISION (D-091, PROPOSED, with the [Tarsio](TARSIO-GAMEREADY.md)): Game-ready Bu Bu
Opossum v02 (1,948 tris, under the roster's 2,000 for a Rare; the creature bone
set at its concept pivots times 1.12) is one of the first two Rare models, [Release], with BU! from bones plus
a play-dead face texture; it goes into Studio only after Andres approves
uploading Rares, because the import is the upload.

## In the game (D-094)

**Status: PROPOSED, [Release] built early.** One of the game's first two Rare
guests, with the [Tarsio](TARSIO-GAMEREADY.md), whose page has what the two
share: how often they come, what they pay, the scope, the small name tag and
how a creature sits.

![Its moments on its blocky stand-in: idle, a glance over each shoulder, BU!, playing dead](img/roster/BuBuOpossum_MOMENTS.jpg)

| Piece | Where | What it does |
| --- | --- | --- |
| Its sheet | `src/shared/Creatures/BuBuOpossum.luau` | The model's ids, box and points, the second face's texture, and the blocky stand-in: 57 parts on the model's exact joints, 4.39 tall, 2.20 wide |
| A second face | `Logic/CreatureSpec` (`MeshSpec.faces`), `CreatureController` | New for every creature: a cue shows a face by its name and each client swaps the body's texture for it, and back when the gag ends. The stand-in has the same X eyes as parts |
| Poses | `Logic/CreaturePose` | `Tiptoe`, and `PlayDead` from the model's key. The body rolls over its round side on the way down, so it rises up to 0.65 studs and nothing goes through the floor |
| Effects | `Controllers/CreatureFx` | `popcorn`: kernels fly up, bounce and lie on the floor for a moment (not mess for the cleaner); `ghost`: a small ghost floats out of its mouth and is pulled back in |
| Its own popcorn | the sheet's `habits.holds` | It hugs its box all its life, so a popcorn it buys isn't drawn again. Its other snacks go on its head and in the curl of its ticket tail |
| Dev command | `DevCommands` | `/rare opossum` |

**Arrival (Tiptoe, 1.6 s).** It sneaks in your door hunched, looks over each
shoulder, and squeaks. No word.

**Served (PlayDead, 1.6 s)**, at the counter, turned to you if you are within 30
studs. **Longer than ROSTER.md's "under 1 second" for a Rare**, because a body
that falls over and gets up again in less reads as a glitch; the snack line
waits for it.

| At | What happens |
| --- | --- |
| 0.1 s | "BU!": it jumps, with a squeal |
| 0.38 s | Flat on its back with a thud, legs in the air, X eyes, tongue out; the popcorn flies |
| 0.55 s | Its ghost floats out of its mouth |
| 1.2 s | The ghost is pulled back in, and it gets up as if nothing happened |
| 1.55 s | On its feet |

**Seated** its ticket tail swings to its right, clear of the backrest it would
otherwise go through (the weak spot named above).

Still to do: the Studio import and test, its Blender animations (procedural
poses stand in), and its release quirk ([Release], WAVE-2.md).

DECISION (D-094, PROPOSED): see the [Tarsio's page](TARSIO-GAMEREADY.md).
