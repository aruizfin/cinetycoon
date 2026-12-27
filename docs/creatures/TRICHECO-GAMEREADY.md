# Glu Glu Tricheco: game-ready model v01

**Status:** in the game's code (D-090), built early: [In the game](#in-the-game-d-090)
below. Tag: [Release]. The third Legendary, the walrus whose tusks are bendy
straws in two mega slushies ([WAVE-4.md](WAVE-4.md)). Andres said on 2026-12-25
(08:55 UTC) that it goes in the game if it is good enough; the verdict is
under [Score](#score). Imported into Studio on 2026-12-25 (10:03 UTC): the four
meshes and the texture are on Roblox, private to the game's group, not for
sale.

![Concept card next to the game model](img/gameready/Tricheco_v01_preview.jpg)

![The BRAIN FREEZE pose and the props](img/gameready/Tricheco_v01_poses.jpg)

## What it is

Two FBX files that share one origin (the feet) and one texture:

| File | Holds | Triangles |
| --- | --- | --- |
| `Creature_Tricheco_v01.fbx` | The skinned walrus: one plush body (metaballs frozen into one mesh, mirrored, reduced), bent front flippers, hind flippers, the white moustache bristles and **the two straws**, all on 11 bones | 3,414 |
| `Tricheco_Props_v01.fbx` | Three rigid meshes, no bones: `CupsFull` (two full slushies with domed lids, shown at rest), `CupsEmpty` (the same cups sucked flat, for GLU GLU!), `Freeze` (the ice cap with squeezed-shut eyes and strained brows painted on, 8 crystals, 4 icicles, chattering teeth) | 472 / 696 / 509 |

At rest the game shows the walrus and `CupsFull`: **3,886 triangles**. During
the BRAIN FREEZE it shows the walrus, `CupsEmpty` and `Freeze`: **4,619**.
Never more than 5,000 at once.

The straws are part of the walrus mesh, weighted from `Head` (top) to `Root`
(bottom), so they bend between the mouth and the cups when the head moves.

## Files

| File | What | Where |
| --- | --- | --- |
| `Creature_Tricheco_v01.fbx` | The walrus, skeleton, texture embedded, no animation | Drive `01 Art/Creatures/Tricheco/` |
| `Tricheco_Props_v01.fbx` | The three props, texture embedded | Same folder |
| `Tricheco_Atlas_v01.png` | The one 1024 x 1024 texture all four meshes use | Same folder |
| `Tricheco_v01.blend` | Source scene (new `_v02` per change, never overwrite) | Same folder |
| `Tricheco_specs_v01.json` | Every number on this page, machine-readable | Same folder |
| `tools/creature-glowup/lowpoly_tricheco.py` | Builds, paints, skins, exports and renders it headless | Repo |
| `tools/creature-glowup/check_fbx.py` | Re-imports an FBX and reports what the game will see; lists every mesh in a file | Repo |

## Checked (both FBX files re-imported into an empty Blender)

| Check | Target | v01 |
| --- | --- | --- |
| Triangles | under 5,000 shown at once | 3,886 at rest, 4,619 in the freeze |
| Meshes / materials / texture | one texture | walrus: 1 mesh, 1 material; props: 3 meshes (472, 696, 509 triangles), no bones, the same material; the 1024 atlas is embedded once in each file |
| Bones | the creature set | 11, the same names and parents as the Pellicano's (`Tail` included), at the pivots below |
| Weights | max 4 per vertex | max 3, smooth across the joints |
| Size | Legendary 6.5 to 8.5 tall, 5.2 wide max | 6.88 tall, 5.02 wide (front flippers), 4.59 deep; 5.24 deep with the cups in front |

The concept card says 4.5 wide; the game model is 5.02 because the front
flippers stand out from the body. Still under the Legendary 5.2.

## Skeleton (its species sheet uses the same joints)

Roblox model coordinates, origin = feet, front = -Z.

| Bone | Parent | Pivot | Moves |
| --- | --- | --- | --- |
| `Root` | none | 0, 0, 0 | the bottom ends of the straws |
| `Hips` | `Root` | 0, 1.6, 0.3 | rump and lower body |
| `Spine` | `Hips` | 0, 3.0, 0.3 | chest and belly |
| `Neck` | `Spine` | 0, 4.7, -0.1 | neck folds |
| `Head` | `Neck` | 0, 5.4, -0.45 | head, muzzle, moustache, top of the straws |
| `Mouth` | `Head` | 0, 4.8, -1.6 | chin and lower lip |
| `LeftArm` | `Spine` | -1.72, 3.9, -0.25 | left front flipper (rigid) |
| `RightArm` | `Spine` | 1.72, 3.9, -0.25 | right front flipper (rigid) |
| `LeftLeg` | `Hips` | -1.4, 0.3, -0.5 | left hind flipper |
| `RightLeg` | `Hips` | 1.4, 0.3, -0.5 | right hind flipper |
| `Tail` | `Hips` | 0, 0.6, 1.8 | the back of the rump |

**Bone frames.** The import (2026-12-25) found `Root` turned 180 degrees about
Y and the other bones with no rotation under it, as on the Pellicano's model
from the same exporter. So each bone's own axes are the model's turned 180
degrees about Y (local +X = model -X, local +Z = model -Z). Every `Transform`
below is already in the bone's own axes. The game's code works in model axes
instead and turns each pose for the bones (`boneTurn = 180` in the sheet).

**Seated:** it sits on its rump, which is the bottom of the model (0), 1.6
below `Hips`.

## Attachments

| Attachment | Model position | Parent | Position under the bone | For |
| --- | --- | --- | --- | --- |
| `BeakTip` | 0, 4.72, -1.708 | `Mouth` bone | 0, -0.08, 0.108 | front of the mouth, between the straws |
| `AboveHead` | 0, 7.78, -0.45 | `Head` bone | 0, 2.38, 0 | above the crystals; the thaw puff of snow |
| `ChestFx` | 0, 3.0, -1.875 | `Spine` bone | 0, 0, 2.175 | in front of the belly |
| `SlushL` | -1.3, 3.3, -2.45 | `Root` bone | 1.3, 3.3, 2.45 | top of its left cup (blue raspberry): the slurp and the crumple puff |
| `SlushR` | 1.3, 3.3, -2.45 | `Root` bone | -1.3, 3.3, 2.45 | top of its right cup (cherry) |

The model positions are for `WorldPosition` with the model unrotated at its
import position; type the fourth column into `Position`.

## The BRAIN FREEZE (served moment), as designed

The keys below are the model's own, in bone axes. How the game plays them:
[In the game](#in-the-game-d-090).

1. **Slurp** (about 1 s): particles from `SlushL` and `SlushR` up the straws,
   the gulping sound.
2. **Crumple:** hide `CupsFull`, show `CupsEmpty` (Transparency 1 and 0), a
   small puff at both `Slush` points.
3. **Freeze pose** (0.3 s in): show `Freeze` and set the bone `Transform`s:

   | Bone | Key pose (`Transform`) |
   | --- | --- |
   | `LeftArm` | `CFrame.fromAxisAngle(Vector3.new(-0.415, -0.408, -0.813), math.rad(152.4))` |
   | `RightArm` | `CFrame.fromAxisAngle(Vector3.new(-0.415, 0.408, 0.813), math.rad(152.4))` |
   | `Head` | `CFrame.fromAxisAngle(Vector3.new(-1, 0, 0), math.rad(6))` (the head jolts back) |

   **Animate the arms through a middle key, or the paddles pass through its
   face.** A tween or the animation editor turns a bone the short way, and
   for these arms the short way sweeps the paddle across the chest and
   through the muzzle (I swept it against the body: 0.3 studs inside at 70%
   of the way). The long way, out to the side and up, stays at least 0.3
   clear. The maker checked every vertex of both arms again on 2026-12-25: keep
   the middle key, because without it a paddle goes into the body and a cup.
   Put a key halfway: `LeftArm`
   `CFrame.fromAxisAngle(Vector3.new(-0.415, -0.408, -0.813), math.rad(-103.8))`,
   `RightArm`
   `CFrame.fromAxisAngle(Vector3.new(-0.415, 0.408, 0.813), math.rad(-103.8))`
   (arms out to the side), then the key pose.
4. **Shiver** (about 1 s): `Head` plus or minus 2 degrees about Y, about 10
   times a second, with the chattering-teeth sound.
5. **Thaw:** a puff of snow at `AboveHead`, hide `Freeze`, the arms back
   through the middle key to identity (the head straight back), then show
   `CupsFull` again for the next customer.

**`Freeze` follows the head, the cups the body.** The code welds each prop to
an invisible part that follows its bone (`Head` for the ice cap, the root for
the cups), so no constraint is needed.

**Arrival.** The concept had it slide in on its belly hugging its slushies. The
game keeps it simpler: it waddles in like every guest and shivers ("BRRR!").
A slide needs its own way of moving a guest along the path, for one creature
([Release], if it earns it).

## The import (2026-12-25)

Done with the Pellicano's settings: Import Only as a Model ON, Add to Workspace
ON, Insert Using Scene Position ON, Keep Zero Influence Bones OFF, Set Pivot to
Scene Origin ON, Anchored ON, Uses Cages OFF, World Forward **Front**, World Up
**Top**, Scale Unit **Stud**. Studio uploads the meshes and the texture even with
Upload OFF, so the import is the upload. The code loads them by id when a server
starts; no model is kept in the place.

| Mesh | Asset id | Size | Centre from the feet |
| --- | --- | --- | --- |
| Body `Tricheco` (11 bones) | `104020555044309` | 5.0217 x 6.8805 x 4.5891 | 0, 3.4402, -0.2767 |
| `CupsFull` | `128211887790976` | 4.1900 x 3.2800 x 1.5501 | 0, 1.64, -2.45 |
| `CupsEmpty` | `93800163449076` | the same box | the same |
| `Freeze` | `131997259680296` | 2.6622 x 2.9661 x 2.6506 | 0, 5.8981, -0.5538 |
| Texture, all four | `97850532180991` | 1024 x 1024 | |

They face -Z with the feet at 0, the boxes match the FBX files, and the texture
shows on all four. `Root` is turned 180 degrees about Y; the other bones and the
props are not turned.

## What changed from the concept, on purpose

- **The front flippers bend at the elbow.** In the first concept render the
  flippers on its temples looked like floppy dog ears; the concept fixed it by
  bending the arms out. The game model does the same with one rigid flipper
  per arm bone: elbows out to the side in the freeze, paddles pressed flat on
  the temples.
- **Skin a step darker:** a pinkish-brown gradient from #7F4A36 at the
  bottom to #C18B6C on the crown (the concept used one flat #C98B6B), so it
  reads as a walrus, not a peach sea lion, under bright light.
- **The freeze face is a prop.** The squeezed eyes, strained brows and
  chattering teeth are painted on the `Freeze` ice cap that covers the head, so
  the walrus needs no face swap or face bones.
- **Dropped:** the frost on the floor and the snow puff are particles in the
  game, not mesh.

## Score

**7.5/10, honestly, and good enough for the game.** The joke reads in one
frame at phone size, both at rest (straw tusks down into two bright slushies)
and served (ice cap, squeezed eyes, paws clutching its head, crumpled cups).
It is on budget, uses one texture and has the Pellicano's bone names. It beats
the Pellicano's game model v01 (7) and sits just under the v02 with eyes B
(8) that is going into the game now.

Weak spots: the arms are plain tubes that look stiff at the shoulder, the
paddles are flat ovals, and the back is a plain blob with one fat roll. Under
white light the skin reads tan rather than the card's brown. From straight in
front, the paddles on its temples still look a little like ears. The BRAIN
FREEZE also took more code than the other creatures' moments: props that swap,
a timeline of cues, the paddles' long way round and a shiver.

## In the game (D-090)

**Status: DECIDED (Andres's card, 2026-12-25), [Release] built early.** Every
Legendary guest is now Ciak Ciak Pellicano, Muah Muah Stellina or Glu Glu
Tricheco. **Scope, said plainly: D-010 and D-012 planned one Legendary for the
MVP. That still stands; this is a third, and it changes nothing the MVP needs.**
No save change, no Mythic version.

![The walrus's moments on its blocky stand-in: idle, BRRR!, the slurp, the paddles on their way up, the BRAIN FREEZE](img/roster/GluGluTricheco_MOMENTS.jpg)

| Piece | Where | What it does |
| --- | --- | --- |
| Its sheet | `src/shared/Creatures/GluGluTricheco.luau` | The model's ids, boxes, points and props, and the blocky stand-in behind it: 74 parts on the model's exact joints, 6.88 tall, 5.04 wide, its cups and ice cap named like the model's props. Every id at 0 shows the stand-in on purpose; the stand-in also walks in if Roblox can't load the model or one of its props |
| Props | `Logic/CreatureSpec` (`MeshSpec.props`), `Creatures/init.luau` | A model can now have rigid meshes of its own, each welded to a bone's part or the root. The server loads them with the body and builds them hidden or shown as at rest |
| Cues | `Logic/CreatureSpec` (`Gag.cues`), `CreatureController` | A gag can now have more steps, each at its time: show or hide props, a burst (`snow`, `puff`, `slurp`), a sound and how much of it to play. Each client plays them, and the props go back when the gag ends |
| Poses | `Logic/CreaturePose` | `Brrr` and `BrainFreeze`. A creature with something standing in front of it takes smaller steps and looks around less, so its straws stay in its cups |
| Which one comes | `Creatures/init.luau` (`BY_RARITY`), `Logic/SpeciesPick` | First in the Legendary list since D-103: a new save's very first star (third until then). The server rolls the rarity first, then the creature, so the walrus shares the 1 in 400 and adds nothing to it (tested: the same dice give the same stars with two Legendaries or three) |
| Dev command | `DevCommands` | `/legendary tricheco` (any part of its name) |

**Arrival (Brrr, 1.6 s).** It waddles in shivering, shoulders up, teeth
chattering, under a flurry of snow: "BRRR!".

**Served (BrainFreeze, 2.8 s).**

| At | What happens |
| --- | --- |
| 0 s | It leans into its straws: blue and cherry drops run up them, one long comic slurp |
| 0.9 s | "GLU GLU!": the full cups swap for the crumpled ones with a puff at each, two gulps |
| 0.9 to 1.2 s | Its paddles fly to its temples the long way round, out to the side and up, through the model's middle key exactly halfway, so they never touch its face or its cups |
| 1.2 s | BRAIN FREEZE: the ice cap freezes on with a flurry of snow, crackling; it shivers, teeth chattering |
| 2.2 s | The thaw: the cap goes in a puff of snow, its paddles go back down the same way |
| 2.6 s | The cups are full again for the next customer |

It has its moment at the snack counter, turned to you if you are within 30
studs (`atYou`: the frozen face is on its front). The line waits behind it for
the 2.8 s, then it takes its snacks and waddles to its seat, like every served
star since D-087. EFFECTS LOW skips the drops, the puffs and the snow; the cups
and the ice cap still change.

**Seated** it sits on its rump on the cushion (`seatHeight` 1.6), its flippers in
front of it and its slushies hanging at its paddles.

**Its snacks** go between its slushies, because its paddles are full: the first
item snug between the two rims, a second under it, standing on the floor (the
`Palm` point). The sheet's `RightHand` and `LeftHand` are those two spots, on
the root like the cups, so nothing swings into a cup while it waddles.

**Sounds** (Pro Sound Effects, free in any Roblox game, picked by name and
description: swap any that sounds wrong): fast comic snaps for its teeth, a
comic slurp, gulps from a soda can, and ice freezing. Table in
[docs/29](../29-SOUND-AND-MUSIC.md), section 3.

**Who meets it.** Since D-103 every new player, as their very first star, at
about minute 8 to 10 ([STAR-GUESTS.md](STAR-GUESTS.md), section 7). Before it, simulated
with the real luck rules, 300 new saves: the first star is the Pellicano (298) or its golden Mythic (2); the second, about minute
20, is the walrus (161), Stellina (127) or a Mythic (12); 280 meet the walrus as
their second or third star.

Studio test, 2026-12-25 (PR 93, [log](../testing/PR-093-walrus.md)): passed. It
sits on the cushion with its cups clear of everything, has the whole freeze at
the counter turned to you while the line waits, and with one id broken on
purpose the blocky walrus walked in and played the same moments.

Still to do: the six Blender animations (procedural poses stand in, as for the
Pellicano), and a favourite genre and snack ([Release], ROSTER.md).

DECISION (D-090, DECIDED 2026-12-25 by Andres's card): Glu Glu Tricheco, the
game-ready walrus v01 (3,886 triangles at rest, 4,619 in the BRAIN FREEZE), is
the third Legendary, [Release] built early beyond the one Legendary D-010 and
D-012 planned for the MVP. It shares the Legendary chance; it adds none.
