# Muah Muah Stellina: game-ready model v01

**Status:** built and checked in Blender, **not imported into Studio yet**. Tag: [Release]
(the MVP creature is the Pellicano, D-012). Keeps the funnier-pass look
([FUNNIER-PASS.md](FUNNIER-PASS.md)) on the exact joints of her species sheet
([MuahMuahStellina.luau](../../src/shared/Creatures/MuahMuahStellina.luau), a concept
sheet until D-081), plus one new `Mouth` bone for the kiss. **Since D-081 (PROPOSED)
she is in the game** as a second Legendary, and Diamond Stellina as a second
Mythic, shown as the blocky stand-in until this model is imported:
[In the game](#in-the-game-d-081) below.

**Order against D-046.** D-046 (PROPOSED) says to import and test the Pellicano
in Studio before modelling any other creature. The Pellicano is not in Studio
yet, so this model was made ahead of that test, because Andres asked to
"implement everything" (2026-12-23). It uses the Pellicano's exporter, axes,
bone roll and texture setup, so whatever the Pellicano's import teaches fixes
both. Import Stellina only after the Pellicano passes.

![Concept (funnier pass) next to the game-ready v01](img/gameready/Stellina_v01_preview.jpg)

## Why Stellina before the walrus

| | Muah Muah Stellina | Glu Glu Tricheco |
| --- | --- | --- |
| Latest score | 8/10 (funnier pass) | 8/10 (wave 4) |
| Species sheet in the repo | yes: joints, seat height, effect points | not yet |
| Served gag in game | MUAH!: lips, head and arm bones plus built-in hearts | crumpling cups: needs swap meshes |
| Already planned | ROSTER.md named her the next Blender job after the Pellicano | WAVE-4.md: [Release], 1 to 2 sessions |

The walrus is the next one.

## Files

| File | What | Where |
| --- | --- | --- |
| `Creature_Stellina_v01.fbx` | Mesh + skeleton, texture embedded, no animation | Drive `01 Art/Creatures/Stellina/` |
| `Stellina_v01.blend` | Source scene (new `_v02`, `_v03` per change, never overwrite) | Same folder |
| `Stellina_Atlas_v01.png` | The 1024 x 1024 texture (also inside the FBX) | Same folder |
| `tools/creature-glowup/lowpoly_stellina.py` | Builds, skins, exports and renders her headless, plus the MUAH! pose test; uses the helpers in `lowpoly_pellicano.py` | Repo |
| `tools/creature-glowup/stellina_atlas.json` | Her texture layout: swatches, gold and violet gradients, gold star points with bumps, the heart lens | Repo |
| `tools/creature-glowup/paint_atlas.ps1` | Now paints any layout: each section runs only when the layout has it. The Pellicano's texture still comes out byte for byte | Repo |
| `tools/creature-glowup/compose_gameready.ps1` | Now takes the creature's file prefix and labels. The Pellicano's sheet still comes out byte for byte | Repo |

## Checked (FBX re-imported into an empty Blender)

| Check | Target | v01 |
| --- | --- | --- |
| Triangles | under 5,000 (aim 3,000 to 4,000) | **3,944** (the concept: 33,488) |
| Meshes / materials / texture | 1 / 1 / 1024 | 1 / 1 / 1024, embedded |
| Bones | the species sheet's 8 joints | the 8 at their exact pivots, plus `Root` and the new `Mouth`: 10 |
| Weights | max 4 per vertex | every vertex 100% on one bone. Lips on `Mouth`; heart shades, brows, cheeks and mole on `Head`; pearls and boa on `Spine`, the boa's end on `LeftArm`; `Root` and `Neck` have none |
| Size | Legendary 6.5 to 8.5 tall, 5.2 wide max | 7.97 tall, 4.82 wide, 2.25 deep, feet at 0 |
| Seat | body bottom 0.6 below the root centre (3.1) | belly bottom at 2.50 |
| Pose | MUAH! from bones alone | works: lips pushed out, head tilted, kiss hand up, the other arm out, one heel up; nothing tears |

![Rest pose and the MUAH! pose test, made with bones only](img/gameready/Stellina_v01_muah_test.jpg)

What changed from the concept, on purpose:

- **Gold is painted, not metal.** A plain texture in Roblox has no metal shine,
  so the gold is a deep gradient that stays gold under flat light. A
  SurfaceAppearance with a metalness map could add the shine later [Release].
- **The boa is one fluffy tube** (a star-shaped cross-section with random
  spikes) instead of hundreds of separate feathers.
- **The starfish bumps are painted** on the texture instead of modelled.
- **Bigger heart shades and full lips,** so the face reads at phone size. The
  lips sit on their own `Mouth` bone, so MUAH! can push them out.
- **Proportions follow the species sheet's joints** (hips at 3.1, seat
  height 1.2), so she stands a little stockier than on the card.
- **Left out of the mesh:** the signed photo (a separate Part with a
  SurfaceGui, see FUNNIER-PASS.md) and the floating hearts (particles).

## Into Studio (after the Pellicano passes)

1. **File > Import 3D**, pick the FBX, with the settings that worked for the
   Pellicano: Scale Unit **Stud**, World Up **Top**, World Forward **Front**,
   Insert Using Scene Position, Anchored.
2. **Check the facing.** The heart shades must face the same way as a test
   avatar's face (-Z). If they come in backwards, import again with World
   Forward set to **Back**.
3. Size check next to a 5-stud avatar: about 1.6 times as tall, feet on the floor.
4. Name the model `MuahMuahStellina`, put it in `ReplicatedStorage > Assets > Creatures`.
5. Attachments (Roblox coordinates, model origin = feet). `BeakTip` is the
   lips, under the `Mouth` bone so the kiss effects follow them:

   | Attachment | Position | Parent |
   | --- | --- | --- |
   | `BeakTip` | 0, 5.1, -1.0 (front of the lips) | `Mouth` bone |
   | `AboveHead` | 0, 8.9, 0 | `Head` bone |
   | `ChestFx` | 0, 4.0, -1.2 (in front of the boa) | `Spine` bone |

   The concept sheet's offsets were made for the blocky stand-in: its
   `AboveHead` (8.4) would sit inside the new star tip (7.97). Use these.
6. Bone frames: every bone is exported pointing up with roll 180 degrees, as
   on the Pellicano, so each `Bone` should come in with no rotation.
7. Seated test: the belly bottom is 2.50 studs above the feet (0.6 below the
   root centre), as the sheet asks.

The code PR (D-081) has copied the sheet into `src/shared/Creatures/`, with
the `Mouth` joint, the funnier-pass colours (ruby shades, violet boa) and the
signed photo in the left glove, plus a `Shades` joint for the wink (below).
What the import still adds is her `mesh` entry, as the Pellicano's: the asset
ids, the box, the bones' turn, the seat height and the attachment positions
above.

## In the game (D-081)

**Status: PROPOSED, [Release] built early** (Claude's round 3 playtest,
finding 5: both early stars were the same Pellicano). Every Legendary guest
is now Ciak Ciak Pellicano or Muah Muah Stellina, and every Mythic the Golden
Pellicano or Diamond Stellina, at the same odds and pay (D-045). The
Pellicano stays the headliner: a save's very first star, the icon, the
statue (D-024). No save change.

![Stellina's moments in the game: the red-carpet pose, the wink, the kiss](img/roster/MuahMuahStellina_MOMENTS.jpg)

| Piece | Where | What it does |
| --- | --- | --- |
| Her sheet | `src/shared/Creatures/MuahMuahStellina.luau` | The blocky stand-in, 69 parts: 7.90 tall, 5.13 wide, on the 10 joints of the model (the 8, `Mouth` at 0, 5.03, -0.72, and `Shades`). Seat height 1.2, belly on the cushion. Points `BeakTip` (her lips), `AboveHead`, `ChestFx` |
| Diamond Stellina | `src/shared/Creatures/DiamondStellina.luau` | The Mythic: her gold turns to ice-blue glass and her freckles glow white; shades, lips, pearls, boa, gloves and heels stay, so she still reads as Stellina. Not gold, which is the Golden Pellicano's. On the model she will get her own diamond texture on the same layout (it uploads with the import); until then the recoloured stand-in |
| Gags | Each sheet's `gags`; `Logic/CreatureSpec` (rules), `Logic/CreaturePose` (poses), `CreatureController` (words, sounds, bursts) | A creature's two moments are data now: the pose, the word, its colour, where it pops up and a burst. The Pellicano's are its honk and CIAK! as before. A new creature with existing poses needs no client code |
| Which one comes | `Logic/SpeciesPick`, `BoxOffice` | Picked when the guest is rolled, so the banner names it ("Muah Muah Stellina is arriving!"): a save's very first star is the headliner, then the creatures this session hasn't met, never the same one twice in a row. Each rarity keeps its own list |
| Dev commands | `DevCommands` | `/legendary stellina`, `/legendary 3 pellicano`, `/mythic diamond` (any part of a name); `/luck new` forgets who came |

**Her arrival (StarPose, 2.6 s).** As she walks in she strikes a red-carpet
pose, one hip out, one glove up, the other on her hip ("MUAH MUAH!" pops over
her head, with a lip smack). At 0.7 s her heart shades slide down her nose
and tip out, her chin dips, and her eyes show over them: the left one open,
the right one winking. They slide back up by 1.85 s. The red carpet's
flashes and cheer play as for every star.

**Served (Kiss, 1.2 s).** Her glove goes to her puckered lips (the `Mouth`
bone pushes them out), then she throws the kiss to you: "MUAH!" in pink from
her lips, five hearts float out toward you, a second lip smack. Her left glove
holds the signed photo out at the same time. EFFECTS LOW skips the hearts.

**Sounds** (Pro Sound Effects, picked by name: swap them if they sound
wrong): arrival "Mouth Pop Thudding Airy Lip Smacks 6" (0.6 s), served
"... Lip Smacks 4" (0.7 s). Not a camera click: the carpet clicks one with
every flash. Table in [docs/29](../29-SOUND-AND-MUSIC.md), section 3.

**Who meets her.** Simulated with the real luck rules
(`tests/SpeciesPick.spec.luau`): 286 of 300 new saves meet the Pellicano
(about minute 4) and then Stellina (about minute 20); the other 14 get a
1-in-4,000 Mythic as one of the two. A player who comes back past 100
tickets meets either first, about half and half.

**The import (needs Andres's yes: it uploads the mesh and texture to Roblox
even with "Upload to Roblox" off).** The v02 model (smoother body, warmer
gold, Diamond texture on the same layout) is being made in Blender with an
11th bone, `Shades`, under `Head`: the frames, lenses and glints weighted to
it, her eyes painted under the lenses (the left open, the right winking), so
the peek plays with bones as on the stand-in. Then: the Pellicano's import
steps above, her `mesh` entry in the sheet with the new asset ids, and
Diamond Stellina's `mesh` look with her diamond texture id. Until then she
is the stand-in for everyone, and nothing in the game waits on her.

Still to do: the import; the six animations (procedural poses stand in, as
for the Pellicano); she has no favourite genre or snack yet ([Release],
ROSTER.md).

## Score

**7/10, honestly.** On budget, one mesh, the sheet's exact joints, and it
still reads as Stellina at phone size: heart shades, lips, boa. MUAH! already
works with bones alone. Weak spots: the gold is flatter and more yellow than
the concept's metal, the boa is chunkier than real feathers, the arms show
creases where they meet the chest, and from behind she is a plain gold star.
It gets an **8** once it is in Studio with MUAH! playing on a phone.

DECISION (PROPOSED, D-060, Andres to confirm): Game-ready Muah Muah Stellina v01
(3,944 tris, the sheet's joints plus `Mouth`) is the second Legendary model,
[Release]; it goes into Studio only after the Pellicano passes its test (D-046).
