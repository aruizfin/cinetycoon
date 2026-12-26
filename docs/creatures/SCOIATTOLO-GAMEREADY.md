# Hop Hop Scoiattolo: game-ready model v01

**Status:** in the game (D-096), built early: [In the game](#in-the-game-d-096)
below. Tested in Studio on 2026-12-26: the [PR 107 log](../testing/PR-107-hop-hop-scoiattolo.md).
Tag: [Release]. The Epic stunt squirrel
([ROSTER.md](ROSTER.md#hop-hop-scoiattolo-epic)) whose wings are cinema
screens ([FUNNIER-PASS.md](FUNNIER-PASS.md)).

Imported into Studio on 2026-12-26 (10:05 UTC), on Andres's yes (the card
"Upload and add it"): the two meshes and the texture are on Roblox, private to
the game's group, not for sale.

![The game model from four sides](img/gameready/Scoiattolo_v01_preview.jpg)

![Face, wind-up, HOP! from two cameras, walking in, and seated with its snacks](img/gameready/Scoiattolo_v01_poses.jpg)

The FBX files, texture, .blend and a moving preview of the jump stay out of
Git. They are on the laptop in `creature-glowup/gameready/scoiattolo/v01/`,
not on Drive yet.

## What it is

The stunt double: huge night eyes, buck teeth, cheeks full of popcorn and a
tail that curls over like a wave. Each wing is a pull-down cinema screen with
a HOP! poster on both sides. While it stands, the cloth hangs half folded.
When the arms go up, it pulls out flat. The skin weights do that, so the game
only turns bones.

| File | What |
| --- | --- |
| `Creature_Scoiattolo_v01.fbx` | The squirrel, skeleton, texture embedded, no animation |
| `Scoiattolo_Props_v01.fbx` | `Popcorn`: eight kernels, same texture |
| `Scoiattolo_Atlas_v01.png` | The one 1024 x 1024 texture both meshes use |
| `Scoiattolo_v01_hop.gif` | The jump, moving, at the timing below |
| `Scoiattolo_v01.blend` | Source scene (new `_v02` per change, never overwrite) |
| `specs_v01.json` | Every number on this page, machine-readable |
| `tools/creature-glowup/lowpoly_scoiattolo.py` | Builds, paints, skins, exports and renders it |
| `tools/creature-glowup/check_poses.py` | Poses the exported files and looks for parts crossing. New: it can test every named piece against every other |

## Numbers

| Check | Limit | v01 |
| --- | --- | --- |
| Triangles | Epic under 3,000 | 2,748 at rest, 2,988 while the popcorn shows |
| Meshes | | squirrel 2,748; `Popcorn` 240 |
| Material and texture | one, 1024 | one, 1024 |
| Weights | max 4 per vertex | max 3 |
| Size | Epic 5 to 7.5 tall, 5.2 wide at most | 6.32 tall, 4.86 wide, 4.27 deep; 5.11 wide with both screens open |

## Skeleton

Roblox model coordinates, origin = feet, front = -Z, its right side = +X. Same
names and parents as the other creatures.

| Bone | Parent | Pivot |
| --- | --- | --- |
| `Root` | none | 0, 0, 0 |
| `Hips` | `Root` | 0, 1.4, 0 |
| `Spine` | `Hips` | 0, 2, 0 |
| `Neck` | `Spine` | 0, 3, -0.05 |
| `Head` | `Neck` | 0, 3.15, -0.1 |
| `Mouth` | `Head` | 0, 3.461, -0.56 |
| `LeftArm` | `Spine` | -0.66, 2.64, -0.04 |
| `RightArm` | `Spine` | 0.66, 2.64, -0.04 |
| `LeftLeg` | `Hips` | -0.45, 1.3, 0.05 |
| `RightLeg` | `Hips` | 0.45, 1.3, 0.05 |
| `Tail` | `Hips` | 0, 1.5, 0.55 |

Bone frames are expected to come in turned 180 degrees about Y, as the other
models from this exporter did (`boneTurn = 180`).

**Its Mouth is a lower jaw: it opens with a NEGATIVE pitch.** It munches at -10
degrees (`habits.munch`, below). The default munch, Honk and Snap turn the
Mouth the way of the Pellicano's beak, which pushes this chin up into the face.

## HOP! (served moment, 1.6 seconds)

Pitch, yaw, roll in degrees, in `CreaturePose`'s own words: pitch + lifts the
front up, roll + swings a right limb out. An empty cell is 0.

| Joint | Wind-up | Leap | Landing | Arrival |
| --- | --- | --- | --- | --- |
| `Hips` | -13, 0, 0 | 12, 0, 0 and y +1.5 | -8, 0, 0 | |
| `Head` | -6, 0, 0 | 3, 0, 0 | 2, 0, 0 | 3, 0, 0 |
| `Mouth` | | -30, 0, 0 | -10, 0, 0 | -30, 0, 0 |
| `LeftArm` | -12, 0, 11 | 0, 0, -55 | 0, 0, -30 | 0, 0, -55 |
| `RightArm` | -12, 0, -11 | 0, 0, 55 | 0, 0, 30 | 0, 0, 55 |
| `LeftLeg` | 13, 0, 0 | -14, 0, -20 | 8, 0, 0 | |
| `RightLeg` | 13, 0, 0 | 16, 0, 20 | 8, 0, 0 | |
| `Tail` | 8, 0, 0 | 14, 0, 0 | 12, 0, 0 | |

| Seconds | What happens | Ease |
| --- | --- | --- |
| 0 to 0.25 | Rest to wind-up | out |
| 0.25 to 0.32 | Holds it | |
| 0.32 to 0.5 | Wind-up to leap, up 1.5 studs | out |
| **0.42** | **"HOP!"** (`hitTime`), its sound, `Popcorn` shows, a puff at each cheek | |
| 0.5 to 1 | Hangs there, 0.08 higher in the middle; both arms shake 2.5 degrees, 9 times a second, so the cloth flutters | |
| 1 to 1.28 | Leap to landing, back to the floor | in |
| 1.15 | `Popcorn` hides | |
| 1.28 to 1.6 | Landing to rest | in and out |

The leap leans back, so both posters face a player's camera, which looks down.
Fade out the look-around (`Head.yaw`) as Kiss and StarPose do. It is the first
gag that really leaves the floor: `Hips.y` goes to 1.5, where the others stay
under 0.2.

**Arrival, "HOP HOP!" (1.4 seconds):** the roster's "glides in with the screens
open", on foot. It walks in and throws both screens open, with the Honk's
timing (0.2 in, held to 1, gone at 1.4). The game sets the arms to the pose,
whatever the walk does with them. In the game it also hops twice on the way,
0.35 high and 0.4 s each, because that is what it says.

## Seated, and with its snacks

These are its sheet's `habits` (D-094).

- **Seated:** the game's own seat pose, plus both arms 15 degrees out. The paws
  then lie on the armrests, and HOP! stays in view during the film. Without it
  they sink 0.17 to 0.25 into the armrests.
- **With a snack:** that arm comes up in front of it, 45 degrees forward and 10
  out, walking and seated. The popcorn stays clear of its cheek, over the
  armrest, and in front of the next guest's shoulders. It stands on the `Palm`
  point, which is on top of the paw only while the arm is up.

The seat surface is 0.30 below the `Hips` pivot. An arm without a snack reaches
2.35 to its side, so that paw goes 0.35 past the middle of a shared armrest.
The tail goes through the backrest and shows above it.

## Checked

Both FBX files were re-imported into an empty Blender and posed with the keys
above. All 58 pieces of the squirrel, and the popcorn while it shows, were
tested against each other in 25 steps along each move. Two kinds of touch
never count: what already touches at rest, and what barely grows from there.

| Move | Result |
| --- | --- |
| Wind-up, leap, landing, rest | Only soft touches: the head presses 0.02 into the scarf, a paw and the pull tab into their own cloth. The first kernel touches the cheek it flies out of. Tail to head: 0.26 clear |
| Arrival, over the walk's widest steps | Arms at 55 degrees: the head presses 0.01 into the scarf. Arms at 73: the rollers' caps press 0.05 into it. Tail to head: 0.10 clear |
| Walk | Nothing crosses. Tail to head 0.15, wing to leg 0.03 clear |
| Look left to right | Tail to head 0.11 clear |
| Seated and munching | The back of the head presses 0.05 into the scarf. On the game's two seats with armrests (sizes from `BuildItems.luau`), the paws lie on top and the edge of the cloth goes 0.04 to 0.12 into the side |
| With a snack: standing, looking round, the walk's widest steps, munching in its seat | Nothing crosses, and nothing touches an armrest. With popcorn, soda or a hot dog in the sizes of `GuestNpcs.luau`: 0.13 clear of the cheek, 0.36 of the belly, 0.50 of the feet. The end of its screen's roller goes 0.13 into the bucket it holds |

By the numbers it also fits the narrowest doorway, 6 studs open: with both
screens open it reaches 2.71 from its middle, so 0.29 is left on that side.

What failed first and is fixed: the tail went into the back of the head in the
wind-up, the pull rings poked through the cloth, the paws sank into the
armrests, and the first jump leaned forward, so a player saw the posters
edge-on.

Built once more from the scripts in this repo alone (2026-12-26, Blender 5.3.1 as
a Python module, in the cloud): the same 2,988 triangles, the same size to 0.001,
the same gaps. The arm turns in `habits` give the angles above in the game's own
`CreaturePose.turnAbout`.

In Studio's evening light (2026-12-26) the posters stay readable and the eyes keep
their shine. HOP! while it already holds a snack never happens: it gets its snacks
after the jump.

## The import (2026-12-26)

Done with the fox's settings: Import Only as a Model ON, Upload to Roblox ON,
Import as Package OFF, Add to Workspace ON, Insert Using Scene Position ON, Keep
Zero Influence Bones OFF, Set Pivot to Scene Origin ON, Anchored ON, Uses Cages
OFF, World Forward **Front**, World Up **Top**, Scale Unit **Stud**, Creator the
game's group. The code loads the model by its ids when a server starts (D-066)
and adds its points itself; no model is kept in the place. The props file came
in the same way, and Roblox gave it the squirrel's own texture id.

| Mesh | Asset id | Size | Centre from the feet |
| --- | --- | --- | --- |
| Body `Scoiattolo` (11 bones) | `75548887839163` | 4.8570 x 6.3194 x 4.2673 | 0.079, 3.160, 0.706 |
| `Popcorn` | `119492265451352` | 4.7452 x 1.5148 x 0.8868 | 0.006, 4.154, -0.940 |
| Texture, both | `107626245667511` | 1024 x 1024 | |

They face -Z with the feet at 0, the boxes match the FBX files, every bone
stands on its pivot, HOP! reads left to right on both posters, front and back,
and the popcorn sits at both cheeks. `Root` is turned 180 degrees about Y; the
other bones and the popcorn are not turned.

## Different from the concept

- HOP! is a star jump, not the roster's backflip. A flip needs 3.5 studs of
  air or the ears go through the floor, and it turns the posters away. On the
  concept card it also read as a jumble of limbs
  ([FUNNIER-PASS.md](FUNNIER-PASS.md)).
- HOP! is painted on the screens. The roster's quirk, a poster of the film it
  came for, is not in v01: it would take one more texture per film.
- The screens are cloth wings. In the concept they were stiff signs.
- The posters fill the screens, with a thin white edge where the concept had a
  wide margin, so HOP! is bigger.
- The tail swings to its left and curls over, with a cream inner side, so it
  shows from the front.
- No speed lines. The popcorn is one prop that shows for 0.7 seconds.

## Score: 8/10

- **For:** the joke is one big jump, and both posters read HOP! from a player's
  camera. The huge eyes, buck teeth and curling tail are clear from a
  distance, and beside the fox nobody will mix them up.
- **Against:** at rest the screens hang half behind its arms, so from above it
  is a cute squirrel first and a cinema joke second. Arms, legs and body are
  plain brown shapes. The tail is so big that it goes through the backrest.
- Scored from renders, and kept after seeing it in the game's evening light
  (2026-12-26). From below, its two eyebrows look like flat planks.

## Scope and decision

D-010 and D-012 keep the MVP to one Legendary, the Pellicano, and the fox is
the first Epic (D-094). The squirrel is one more for the Release, built early.

DECISION (D-096, DECIDED 2026-12-26 on Andres's card "Upload and add it"): Hop
Hop Scoiattolo v01 is the game model for the flying squirrel, [Release], 2,988
triangles at most, and the next Epic in the game. HOP! is a star jump, not a
backflip.

## In the game (D-096)

**Status: DECIDED (D-096), [Release] built early.** The game's second Epic. It
shares the fox's chance: 1 guest in 57 is an Epic, as before, and the two take
turns. It pays five times what a person pays. So nothing in the economy moves,
and there is no save change.

![Its moments on its blocky stand-in: idle, HOP HOP!, the wind-up, HOP!, the landing](img/roster/HopHopScoiattolo_MOMENTS.jpg)

| Piece | Where | What it does |
| --- | --- | --- |
| Its sheet | `src/shared/Creatures/HopHopScoiattolo.luau` | The model's ids, box, points and its popcorn, and the blocky stand-in: 77 parts on the model's exact joints, 6.31 tall, 4.96 wide, its popcorn named like the model's. If the model or the popcorn can't load, the whole stand-in walks in with the same moments |
| Poses | `Logic/CreaturePose` | `Posters` and `Hop`, from the model's keys above |
| Effects | `Controllers/CreatureFx` | None new: `popcorn` (the opossum's kernels, that fly and land on the floor) and `puff` |
| Dev command | `DevCommands` | `/epic scoiattolo` |

**Arrival (Posters, 1.4 s).** It hops in, twice, "HOP HOP!", and both screens
snap open with a flap and a puff of dust: they are old. It bounces when it
lands, at 0.4 and 0.8 s, and walks on the whole time.

**Served (Hop, 1.6 s)**, at the counter, turned to you if you are within 30
studs. The snack line waits a second less than for the fox.

| At | What happens |
| --- | --- |
| 0 to 0.32 s | It ducks |
| 0.42 s | "HOP!": the star jump, with a slide whistle going up. Popcorn bursts out of both cheeks, popping: eight kernels hang beside its face, and nine more out of each cheek fly off and land on the floor |
| 0.5 to 1 s | It hangs there, a stud and a half up, both posters facing you |
| 1.28 s | It lands with a bounce and a puff of dust, and takes its snacks |

**Seated** its paws lie on the armrests and HOP! stays in view, above.

**No star.** A small tag with its name and EPIC in violet, seen from 40 studs
and gone once it sits, and a few violet glints round it; no outline, no light,
no carpet, no banner, no fanfare. Its sounds are heard from 90 studs, not 140.

**Sounds**: four, [docs/29](../29-SOUND-AND-MUSIC.md), section 3.

**Tried without Studio (2026-12-26).** Both moves were played on the exported
model with the game's own poses, in 271 steps, standing, walking, carrying and
seated. Nothing goes under the floor. Its highest point is 6.93 studs at the
door, where the opening is 8, and 7.70 in the jump, under walls of 10. It takes
up to 2.73 studs to one side as it comes in; half an opening is 3. The film of
it changed one thing: the flying popcorn first came out of its mouth and hid
its face at the best moment, so now it comes out of both cheeks.

![The game's own poses on the finished model, drawn outside Roblox: in at the door, both hops, the wind-up, HOP! and the landing](img/gameready/Scoiattolo_v01_in_the_games_poses.jpg)

![In the game: in at the door, served, and in the seats beside the fox](img/gameready/Scoiattolo_in_game.jpg)

Still to do: its Blender animations (procedural poses stand in), and its
release quirk, a tiny poster of the film it came for ([Release], ROSTER.md).
