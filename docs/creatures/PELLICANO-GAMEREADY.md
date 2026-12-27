# Ciak Ciak Pellicano: game-ready model v01

**Status:** built and checked in Blender, imported into Studio and tested on
2026-12-24 (every check passed), and in the game since D-066 ("In the game"
below). Since D-088 players see v02 with the big friendly eyes, and v01 shows
only if Roblox can't load v02 ("v02 in the game" below,
[PELLICANO-GAMEREADY-V02.md](PELLICANO-GAMEREADY-V02.md)). Tag: [MVP] (D-012: the MVP creature work is one Legendary). Keeps the glow-up pass 3 look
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
Muah Stellina ([STELLINA-GAMEREADY.md](STELLINA-GAMEREADY.md)), and since D-103
he only visits a cinema with 3 cinema stars ([STAR-GUESTS.md](STAR-GUESTS.md),
section 7).
Nothing was saved into the place: the code loads the uploaded mesh and builds
the rig itself, so a new version of the model is a new asset id in the sheet.

| Piece | Where | What it does |
| --- | --- | --- |
| Mesh and texture | Roblox assets `88381187413127` (mesh) and `85688487839388` (texture), owned by the game's group | Uploaded by the import test. v02's own pair: "v02 in the game" below |
| Sheet | `src/shared/Creatures/CiakCiakPellicano.luau`: `V01`, `V02` and the setting `MODEL` | Per model: asset ids, size and box centre, the bones' 180 degree turn, seat height 1.85, effect points `BeakTip`, `AboveHead`, `ChestFx`; v02's `fallback` is v01 |
| Rules | `src/shared/Logic/CreatureSpec.luau` | `MeshSpec`, `meshBones` (the 11 bones: `Root` then the joints), `meshParts` (the bone parts and hands that stay, invisible), `meshChain` (the model, then its fallbacks), `top`, the checks in `validate` (every model of the chain) |
| Loading | `src/shared/Creatures/init.luau` | `Creatures.preload()` at server start loads it once with `AssetService:CreateMeshPartAsync` (3 tries), adds the bones in their rest pose and keeps it as a template; `build` clones it for each guest. If it fails or comes without skinning, its fallback loads (v01), and the blocky stand-in walks in only when no model loads |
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

Andres then picked eyes B of five options (D-080) and said yes to the import on 2026-12-25: that model, with its own
texture (the eye square repainted), is the one in the game ([PELLICANO-GAMEREADY-V02.md](PELLICANO-GAMEREADY-V02.md),
3,768 triangles). Studio's 3D Importer uploads the mesh and texture to the game's group **even with "Upload to
Roblox" switched off** (found in the v01 import test, 2026-12-24), so the import was the upload.

**The launch art follows the game:** since PR #95 the game icon and the key-art thumbnail (D-075) show v02, rendered
with `art/launch/tools`. The in-game thumbnails 1 to 3 (PR #78) still show v01 and need new shots in Studio.

## v02 in the game (D-088)

Every Pellicano guest, the Golden Pellicano and the plaza statue show v02 with eyes B. It is the same rig, so
nothing that follows the body moved: the nametag, the popcorn, the effect points, the seat, the projector light.

| | v01 | v02 with eyes B |
| --- | --- | --- |
| Assets (the game's group, private) | mesh `88381187413127`, texture `85688487839388` | mesh `91315539401119`, texture `126114899951688` |
| Box (studs) | 4.257 wide, 8.408 tall, 8.262 long | 3.83 wide, 8.408 tall, 8.43 long |
| Box centre in the model | 0, 4.204, -1.54 | 0, 4.204, -1.455 (the beak front stays at z = -5.67; the tail fan reaches 0.17 further back) |
| Belly bottom, seat height | 1.95 above the feet, seat height 1.85 | the same |
| Effect points, bones, bone turn | `BeakTip` 0, 6.45, -5.75; `AboveHead` 0, 9.45, -0.85; `ChestFx` 0, 4.45, -1.6; 11 bones, Root turned 180 | the same |
| Triangles | 3,988 | 3,768 |

The box centre matters: the server puts the MeshPart at it and the bones at their pivots, so a wrong centre shifts the
whole skin off its bones. v02's was measured from its FBX, and its Studio import on 2026-12-25 measured the same: 3.830
x 8.408 x 8.430, centre 0, 4.204, -1.455, 11 bones on their joints, the Root turned 180 degrees and the others not.

**One setting.** `local MODEL: string = "v02"` in `CiakCiakPellicano.luau` picks the model. `"v01"` puts the old
Pellicano back on its own, with no other change.

**v01 behind v02.** v02's `fallback` is v01. The server loads only v02 at start (3 tries over about 18 s); if it
fails (an upload held in moderation, say), the server warns once, starts v01 at once, and the stars after that are
v01; the blocky stand-in walks in only if v01 fails too. A star that arrives while a model is still loading is the
stand-in that one time, as before. Every built star carries a `MeshVersion` attribute (`"v02"` or `"v01"`), so a test
or a live server can see which model it got. Clients fetch v02's texture when they join; a v01 star would fetch its
own the first time one walks in (it would show white for a moment, then textured). The Golden Pellicano is gold on
either model (`CreatureSpec.variant` restyles the whole chain), and both share one texture layout, so a future gold
texture fits both.

Studio test, 2026-12-25 (PR 90, [log](../testing/PR-090-pellicano-v02.md)): passed. A build takes 0.33 ms, it sits on the
cushion at v01's seat height, the golden one keeps its eyes and slate readable, and with v02 broken on purpose v01 stood
there after 18 s.

## Score

**7/10, honestly.** The first creature that is actually game-ready: on budget,
one mesh, correct skeleton, and it still reads as the director pelican at
phone size. It gets an **8** once it is in Studio with the CIAK snap playing
on a phone. Weak spots: the wings are flat slabs, the body is a white box
from behind, and Roblox lighting will flatten the soft gradients a little.

DECISION (PROPOSED, D-046, Andres to confirm): Game-ready Ciak Ciak Pellicano v01
(3,988 tris, brief skeleton) is the MVP Legendary model; import and test it in
Studio before modelling any other creature.
