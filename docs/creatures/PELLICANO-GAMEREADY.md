# Ciak Ciak Pellicano: game-ready model v01

**Status:** built and checked in Blender, imported into Studio and tested on
2026-12-24 (every check passed), and in the game since D-066 ("In the game"
below). Tag: [MVP] (D-012: the MVP creature work is one Legendary). Keeps the glow-up pass 3 look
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

**Import test, 2026-12-24 (every check passed).** It came in facing -Z like an
avatar, 8.408 tall, 4.257 wide and 8.262 long with its feet at 0, as one
skinned MeshPart with its 11 bones. The 10 child bones came in with no
rotation; the `Root` bone is turned 180 degrees round Y (Blender's axes), so
each bone's own X and Z point the other way from the model's. Turning the
`Mouth`, `Head` and wing bones moved their parts rigidly, with no tearing. The
belly's lowest point is 1.95 above the feet. The importer uploaded the mesh
and texture to the game's group even with "Upload to Roblox" off; Andres chose
to keep them.

## In the game (D-066)

Every Pellicano guest (a Legendary, and the Golden Pellicano as a Mythic) and
the statue on the plaza is this model; since D-081 a star can also be Muah
Muah Stellina ([STELLINA-GAMEREADY.md](STELLINA-GAMEREADY.md)).
Nothing was saved into the place: the code loads the uploaded mesh and builds
the rig itself, so a new version of the model is a new asset id in the sheet.

| Piece | Where | What it does |
| --- | --- | --- |
| Mesh and texture | Roblox assets `88381187413127` (mesh) and `85688487839388` (texture), owned by the game's group | Uploaded by the import test |
| Sheet | `src/shared/Creatures/CiakCiakPellicano.luau`, its `mesh` | Asset ids, size and box centre, the bones' 180 degree turn, seat height 1.85, effect points `BeakTip`, `AboveHead`, `ChestFx` |
| Rules | `src/shared/Logic/CreatureSpec.luau` | `MeshSpec`, `meshBones` (the 11 bones: `Root` then the joints), `meshParts` (the bone parts and hands that stay, invisible), `top`, the checks in `validate` |
| Loading | `src/shared/Creatures/init.luau` | `Creatures.preload()` at server start loads it once with `AssetService:CreateMeshPartAsync` (3 tries), adds the bones in their rest pose and keeps it as a template; `build` clones it for each guest. The blocky stand-in walks in if it fails or comes without skinning |
| Posing | `src/client/Controllers/CreatureController.luau` | The same procedural poses as the stand-in, written to each `Bone.Transform` as well as the joints |
| Mythic | `src/shared/Creatures/GoldenPellicano.luau`, `GuestNpcs.decorate` | Same mesh and texture in Foil, washed in gold by its Highlight (fill `FFC93C`, 0.35 transparent, only where seen) |
| Statue | `src/server/Systems/IslandGreybox.luau` | The model at 3 times its size, anchored on the plinth once the mesh has loaded |

Why the rig is built in code: `CreateMeshPartAsync` gives a skinned MeshPart
with no bones, and threads don't save the place (only scripts sync, D-003).
So `meshBones` puts each bone at its pivot from the brief's table, turned 180
degrees round Y like the import. The stand-in's bone parts stay (invisible,
no shadow) on their Motor6Ds, so the nametag on `Head`, the popcorn in
`RightHand` and the effect points move with the body as before.

How a pose reaches a bone: a pose is a rotation in the model's axes, and the
bones' axes are turned 180 degrees round Y, so the controller writes
`turn:Inverse() * pose * turn` to the bone. That flips the X and Z parts,
which is why the import test's "Mouth +25" dropped the beak: in the game the
snap still opens it upwards.

Studio test, 2026-12-24 (PR 70, [log](../testing/PR-070-real-pellicano.md)):
passed. The mesh loads in 0.26 s, a guest's build takes 0.5 ms (the blocky
one 0.85 ms), four Legendaries in view add about 13,000 triangles and no draw
calls, the belly sits exactly on the cushion and the snap opens the beak
upwards. The Mythic's wash went from 0.45 to 0.35 there (0.45 read pale,
0.25 flat yellow). A mesh that can't load gives a warning per try (3, over
about 18 s), then the stand-in.

The texture is a different matter: the server only names it, and each
player's client downloads it the first time it draws a Pellicano. Until it
arrives, or if Roblox can't deliver it (a rejected upload, a delivery outage),
the mesh is drawn in its part colour. So the body is white underneath, where
Roblox's default grey made a stone pelican, and clients fetch the texture as
soon as they join, printing one line in the Output if it doesn't come. The
blocky stand-in covers only a mesh the server can't load. The Output line
"ContentId: rbxassetid://85688487839388 failed due to: No asset content
representation found while do_not_fallback_to_baseline is set to true" at a
Play's start is Roblox's asset service asking first for a ready-made copy of
the texture that isn't there yet; the texture itself showed every time in the
Studio tests. Since 22 December 2026 the Developer Forum has reports of the
same line with textures failing in live games, which Roblox staff tied to an
outage (their fix: publish the place again), so look at a star in a live
server after publishing. In PR 73's Studio check
([log](../testing/PR-073-pellicano-texture.md)) that line came 3 times while
the texture still loaded, and our line stayed silent; with the texture id
broken on purpose, ours printed once and the Pellicano walked in plain white.
So Roblox's line alone is no alarm; ours is.

Still to do:

- [Release] The six animations of the brief (Idle, Walk, Sit, Munch, Snap,
  Honk): the procedural poses stand in for them.
- [Release] A gold texture with the same layout for the Golden Pellicano (one
  more upload, Andres's yes first). Its sheet then takes that texture and
  drops the gold wash.
- [Release] The floor glow and film ring under the projector light (D-047).
- [Release] Stellina (her v02 model, D-087) goes in the same way: a `mesh`
  block in her sheet once her import passes (Andres said yes on 2026-12-25).

## v02 (beauty pass, D-077 PROPOSED, 2026-12-25)

![v01 (in game) vs v02, same bones, size and texture](img/gameready/Pellicano_v01_vs_v02.jpg)

Built by `tools/creature-glowup/lowpoly_pellicano_v02.py` (imports `lowpoly_pellicano.py`; keep both in one folder).
A round pear body instead of two boxes (no more white box from behind), plump folded wings that wrap the body with
four fanned black-tipped primaries and a scalloped hem, a fanned five-feather tail, a rounder head and a cream bib.

| Check (FBX re-imported into an empty Blender) | v01 | v02 |
| --- | --- | --- |
| Triangles | 3,988 | **3,880** |
| Meshes / materials / texture | 1 / 1 / 1024 | 1 / 1 / the same `Pellicano_Atlas_v01.png` layout |
| Bones | 11 | the same 11, same pivots; max 1 influence per vertex |
| Size (studs) | 8.41 tall, 4.26 wide, 8.26 long | 8.41 tall, 3.83 wide, 8.43 long, feet at 0 |

Only the mesh changes, so in the game it is a new mesh asset id in `CiakCiakPellicano.luau`'s `mesh` sheet; bones,
seat height and effect points stay. The FBX, `.blend` and renders stay out of Git (art drive, and
`/mnt/project-files/pellicano-gameready-v02.zip`).

**Not in Studio yet, and the import needs Andres's yes:** Studio's 3D Importer uploads the mesh (and texture) to the
game's group **even with "Upload to Roblox" switched off** (found in the v01 import test, 2026-12-24). So importing
v02 creates a new private asset; ask before doing it.

**Follow-up once v02 is really in the game:** the game icon and the key-art thumbnail (D-075, PR 78) show
Pellicano v01. Re-render them with `art/launch/tools` so they match the model players see.

## Score

**7/10, honestly.** The first creature that is actually game-ready: on budget,
one mesh, correct skeleton, and it still reads as the director pelican at
phone size. It gets an **8** once it is in Studio with the CIAK snap playing
on a phone. Weak spots: the wings are flat slabs, the body is a white box
from behind, and Roblox lighting will flatten the soft gradients a little.

DECISION (PROPOSED, D-046, Andres to confirm): Game-ready Ciak Ciak Pellicano v01
(3,988 tris, brief skeleton) is the MVP Legendary model; import and test it in
Studio before modelling any other creature.
