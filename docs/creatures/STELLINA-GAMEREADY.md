# Muah Muah Stellina: game-ready model v02

**Status:** built and checked in Blender, imported into Studio on 2026-12-25
(09:55 UTC, [results](#the-studio-import-2026-12-25)) and **in the game** since
D-087. Tag: [Release] (the MVP creature is the Pellicano, D-012). v02 replaces
v01: same 10 bones at the same pivots, plus an 11th bone, `Shades`, for her
arrival signature, the peek-and-wink. It has the beauty-pass look
([BEAUTY-PASS.md](BEAUTY-PASS.md)): one smooth plush gold star instead of v01's
separate ball, cone and point parts. Decision: D-087 (PROPOSED). She walks in
as a second Legendary and Diamond Stellina as a second Mythic (D-081,
PROPOSED): [In the game](#in-the-game-d-081-d-087) below.

**Order against D-046.** D-046 (PROPOSED) asked to import and test the Pellicano
in Studio before any other creature. It passed that test on 2026-12-24 and has
been in the game since D-066. Stellina uses the Pellicano's exporter, axes,
bone roll and texture setup, and the settings that worked for it worked for
her as they are.

![Beauty card, game model v01 and game model v02](img/gameready/Stellina_v02_preview.jpg)

## Why a v02

v01 was built before the beauty pass. Next to her new card it read as a
cone-headed figure built from separate parts: creases where the arms meet the
chest, lemon yellow, painted bumps, and a plain gold star from behind.
The "Add a second Legendary creature" thread imports her only once, so v02 is
the one to import.

| | v01 | v02 |
| --- | --- | --- |
| Body | a ball chest, a ball belly, a cone head and four tapered points | one smooth plush star (metaballs frozen into a mesh, mirrored, reduced to the budget) |
| Joins | every vertex on one bone, creases where the arms meet the chest | smooth weights (up to 3 bones per vertex) bend the joins |
| Gold | lemon yellow, painted bumps | deeper amber gold, orange at the feet to warm gold at the tips, white star glints front and back |
| Eyes | none (hidden behind the shades) | painted under the lenses: her left eye open with lashes, her right eye a wink arc |
| Bones | 10 | the same 10 at the same pivots, plus `Shades` |
| Mythic | none | Diamond Stellina texture on the same UV layout |
| Triangles | 3,944 | 4,666 |
| Belly bottom (seat) | 2.50 | **2.02**, see the seated test below |

Still left out of the mesh, as in v01: the signed photo (a separate Part with a
SurfaceGui, see FUNNIER-PASS.md) and the floating hearts (particles).

## Files

| File | What | Where |
| --- | --- | --- |
| `Creature_Stellina_v02.fbx` | Mesh + skeleton, gold texture embedded, no animation | Drive `01 Art/Creatures/Stellina/` |
| `Stellina_Atlas_v02.png` | The 1024 x 1024 gold texture (also inside the FBX) | Same folder |
| `Stellina_Diamond_Atlas_v02.png` | The Diamond Stellina (Mythic) texture, same UV layout | Same folder |
| `Stellina_v02.blend` | Source scene (new `_v03` per change, never overwrite) | Same folder |
| `specs_v02.json` | Every number in this page, machine-readable | Same folder |
| `tools/creature-glowup/lowpoly_stellina_v02.py` | Builds, skins, exports and renders her headless; MUAH and peek pose tests; the shades clearance test. Uses `lowpoly_stellina.py` and `lowpoly_pellicano.py` | Repo |
| `tools/creature-glowup/stellina_atlas_v02.json` | v02 texture layout: swatches, heart lens, body regions, gold and diamond styles, eyes, glints | Repo |
| `tools/creature-glowup/paint_stellina_body.ps1` | Paints the body regions in gold or diamond (`-Style gold`, `-Style diamond`) | Repo |
| `tools/creature-glowup/run-blender-own.ps1` | Runs one headless Blender job and waits for (or stops) only its own process, so two jobs on one laptop never stop each other | Repo |

## Checked (FBX re-imported into an empty Blender)

| Check | Target | v02 |
| --- | --- | --- |
| Triangles | under 5,000 (aim 3,000 to 4,000) | **4,666** |
| Meshes / materials / texture | 1 / 1 / 1024 | 1 / 1 / 1024, embedded |
| Bones | v01's 10 at the same pivots | the same 10 at the same pivots, plus `Shades`: 11 |
| Weights | max 4 per vertex | max 3, smooth at the joins. Shades frame, lenses and glints 100% on `Shades` (100 vertices), nothing else on it. Lips 100% on `Mouth`. `Root` and `Neck` have none |
| Size | Legendary 6.5 to 8.5 tall, 5.2 wide max | 7.85 tall, 4.97 wide, 2.35 deep, feet at 0 |
| Poses | MUAH! and the peek from bones alone | both work, nothing tears |

![MUAH, the peek, a close-up of the peek and the Diamond Stellina](img/gameready/Stellina_v02_poses.jpg)

## The peek-and-wink (the `Shades` bone)

Her arrival signature: the heart shades slide down her face and she peeks over
them with a wink.

- **`Shades` bone:** parent `Head`, pivot at the centre of the bridge, on the
  face surface just behind the frame. Roblox (model origin = feet):
  **0, 5.78, -0.862**. Blender: 0, -0.862, 5.78.
- **Weights:** the frame, both lenses and their glints are 100% on `Shades`;
  nothing else is on it.
- **The peek, in model axes** (feet at the origin, front at -Z):
  `CFrame.new(0, -0.3, -0.15) * CFrame.Angles(math.rad(-20), 0, 0)` slides the
  shades 0.3 down and 0.15 forward and tips the top of the frame 20 degrees
  forward. **On the imported bone** (corrected 2026-12-25 from the Pellicano's
  import test) the `Root` comes in turned 180 degrees round Y and the other
  bones unturned against it, so each bone's own +X is the model's -X and its
  +Z the model's -Z: in the bone's own axes the same peek is
  `Shades.Transform = CFrame.new(0, -0.3, 0.15) * CFrame.Angles(math.rad(20), 0, 0)`.
  The model-axes values written straight into `Transform` would push the
  shades into her face. The game writes every pose in model axes and turns it
  into each bone's frame (`unturn * pose * turn`, with the sheet's
  `boneTurn` 180), so `CreaturePose` keeps the model-axes numbers. For any
  bone frame: read `r = (model:GetPivot():Inverse() * shades.WorldCFrame).Rotation`
  with `Transform` at identity, then
  `shades.Transform = r:Inverse() * CFrame.new(0, -0.3, -0.15) * CFrame.Angles(math.rad(-20), 0, 0) * r`.
- **Clearance, tested at six steps along that slide** against the face, the
  lips, the cheeks and the beauty mark: nothing cuts in (0.008 studs to spare
  at the bottom of the lenses). At rest the frame stands 0.05 off the face.
  A 0.35 slide also passes (0.003 to spare); 0.4 touches the top lip, so keep
  the slide between 0.3 and 0.35.
- **Eyes under the lenses** (painted on the face texture): her left eye open
  with lashes and a violet iris, her right eye a closed wink arc. Both are
  hidden while the shades are up and show in the lenses' heart notches at the
  full slide. Same on the Diamond texture.

## Diamond Stellina (Mythic)

Same mesh, other texture: `Stellina_Diamond_Atlas_v02.png`. Only the body
changes: ice-white to pale-blue crystal with soft facets and white star glints.
Shades, lips, pearls, boa, gloves and heels stay the same. In the game she is
the same mesh with this texture on it, so she cost one more texture upload and
no second mesh.

## Into Studio

Done for v02; the steps for the next version. The importer's settings and its
Import button only take real mouse clicks.

1. **File > Import 3D**, pick the FBX, with the settings that worked for the
   Pellicano and for her: Import Only as a Model ON, Upload to Roblox ON,
   Import as Package OFF, Creator the game's group, Add to Workspace ON,
   Insert Using Scene Position ON, Keep Zero Influence Bones OFF, Set Pivot to
   Scene Origin ON, Anchored ON, Uses Cages OFF, World Forward **Front**,
   World Up **Top**, Scale Unit **Stud**. Insert Using Scene Position and
   Anchored are off by default: tick both. Studio uploads the mesh and the
   texture even with Upload OFF, so the import is the upload.
2. **Check the facing.** The heart shades must face the same way as a test
   avatar's face (-Z). If they come in backwards, import again with World
   Forward set to **Back**.
3. Size check next to a 5-stud avatar: about 1.6 times as tall, feet on the floor.
4. Attachments (Roblox coordinates, model origin = feet: set them as
   `WorldPosition` with the model unrotated where it was imported; as local
   `Position`s on their bones they are `BeakTip` 0, 0.002, 0.464,
   `AboveHead` 0, 3.729, 0 and `ChestFx` 0, 0.4, 1.25, in the bones' turned
   axes). The game makes its own from the sheet's model positions:

   | Attachment | Position | Parent |
   | --- | --- | --- |
   | `BeakTip` | 0, 5.032, -1.184 (front of the lips) | `Mouth` bone |
   | `AboveHead` | 0, 8.779, 0 | `Head` bone |
   | `ChestFx` | 0, 4.0, -1.25 (in front of the boa) | `Spine` bone |

5. Bone frames: as on the Pellicano, the `Root` comes in turned 180 degrees
   round Y and every other bone, `Shades` included, with no rotation against
   it. The pivots are model positions and hold. The sheet's `boneTurn` is
   180, confirmed on the imported model.
6. **Seated test: the belly bottom is now 2.015 studs above the feet**, 1.085
   below the root centre (3.1). v01 and the stand-in have 2.50, 0.6 below.
   The plush body reaches lower between the legs, as on her card, so the
   seat offset is 1.085 with the mesh, not 0.6 (the mesh entry's `seatHeight`
   1.685, table below), or she would sink 0.48 into the seat.
7. Diamond Stellina's texture: select the imported mesh, click its
   `TextureContent` in Properties, **Add image...**, pick
   `Stellina_Diamond_Atlas_v02.png`. In a group's game it uploads to the group.
8. Read the ids off the model (`MeshId`, `TextureID`), put them in the sheet
   and delete the model: the game loads the mesh by its id, so nothing is saved
   in the place.

### The Studio import (2026-12-25)

Done by Claude in Andres's Studio (his yes: 08:56 UTC), gold mesh first, then
the Diamond texture. The numbers are the FBX's, so nothing had to be turned,
scaled or moved.

| Check | Result |
| --- | --- |
| Mesh | asset `79782465853762`, owned by the game's group, private, not for sale |
| Gold texture | asset `139311320497947`, the same |
| Diamond texture | asset `76414947529163`, the same (uploaded as an image, step 7) |
| Size, centre | 4.971 x 7.849 x 2.348 studs, centre 0, 3.924, -0.2: feet at 0, front at -1.373 |
| Facing | -Z, like an avatar's face, with World Forward **Front**: no second import |
| Bones | 11, at the joints' pivots; `Root` turned 180 degrees round Y, the others not turned against it |
| Left in the place | nothing: the ids were read off the models, then the models were deleted and the place was not saved |

![In Studio after the import: gold Stellina, then the Diamond texture on Plastic and on Glass, which the game uses](img/gameready/Stellina_v02_studio.jpg)

Her sheet's `mesh` entry, in `src/shared/Creatures/MuahMuahStellina.luau`:

| Field | Value |
| --- | --- |
| `meshId`, `textureId` | `79782465853762`, `139311320497947` |
| `size`, `center` | 4.971, 7.849, 2.348 and 0, 3.924, -0.2 |
| `boneTurn` | 180: the client turns the model-axes poses, the peek included, into the bones' frames |
| `seatHeight` | 1.685: the belly is 2.015 above the feet, 1.085 below the root centre (3.1), plus `sitDrop` 0.6 |
| `points` | `BeakTip` 0, 5.032, -1.184 on `Mouth`; `AboveHead` 0, 8.779, 0 on `Head`; `ChestFx` 0, 4.0, -1.25 on `Spine`; `Palm` 2.105, 5.76, 0 on `RightHand`, the top of her glove, where her popcorn stands |
| `shown` | `Photo`, `Picture`: her signed photo, which the mesh leaves out, stays in her left glove from the stand-in |

Diamond Stellina's `mesh` look is `textureId` `76414947529163` and `material`
`Glass`: the same mesh, glossy like cut glass, with no colour over it.

## In the game (D-081, D-087)

**Status: PROPOSED, [Release] built early** (Claude's round 3 playtest,
finding 5: both early stars were the same Pellicano). Every Legendary guest
is now Ciak Ciak Pellicano or Muah Muah Stellina, and every Mythic the Golden
Pellicano or Diamond Stellina, at the same odds and pay (D-045). The
Pellicano stays the headliner: the icon, the statue (D-024). No save change.
Since D-103 (PROPOSED) she is every new save's second star, and he only
visits a cinema with 3 cinema stars ([STAR-GUESTS.md](STAR-GUESTS.md),
section 7); before it he was the very first star.

![Stellina's moments in the game: the red-carpet pose, the wink, the kiss](img/roster/MuahMuahStellina_MOMENTS.jpg)

| Piece | Where | What it does |
| --- | --- | --- |
| Her model | `src/shared/Creatures/MuahMuahStellina.luau`, `mesh`; `src/shared/Creatures/init.luau` | What players see since D-087: the v02 mesh above, loaded by its id and rigged in code like the Pellicano (D-066). Until a player has its texture it is drawn in her own gold (Diamond in ice-blue), not grey. Her signed photo stays a Part in her glove (`shown`) |
| Her stand-in | The same sheet, `parts` | 69 blocky parts: 7.90 tall, 5.13 wide, on the model's 10 joints (the 8, `Mouth` at 0, 5.03, -0.72, and `Shades` at v02's 0, 5.78, -0.862), belly on the cushion. The game shows it only if Roblox can't load the mesh |
| Diamond Stellina | `src/shared/Creatures/DiamondStellina.luau` | The Mythic: the same mesh in her diamond texture, on Glass; shades, lips, pearls, boa, gloves and heels stay, so she still reads as Stellina. Not gold, which is the Golden Pellicano's. She takes a quarter of a Mythic's pink and gold glow (`Logic/StarLook` `GLOW`): in all of it her body washed out to white. Her stand-in turns the gold to ice-blue glass and the freckles to glowing white |
| Gags | Each sheet's `gags`; `Logic/CreatureSpec` (rules), `Logic/CreaturePose` (poses), `CreatureController` (words, sounds, bursts) | A creature's two moments are data now: the pose, the word, its colour, where it pops up and a burst. The Pellicano's are its honk and CIAK! as before. A new creature with existing poses needs no client code |
| A served star's moment | `GuestNpcs` (`starMoment`), `Creatures.playServed` | A served star stays at the snack counter until its gag ends (the length of its pose: 0.6 s for CIAK!, 1.2 s for the kiss), the line waiting behind it; then it takes its snacks and walks to its seat. Served by a quick snack worker while it still walks up, it gets to the counter first. A gag with `atYou` (the kiss) is played facing the cinema's owner, if they are within 30 studs |
| Which one comes | `Logic/SpeciesPick`, `BoxOffice` | Picked when the guest is rolled, so the banner names it ("Muah Muah Stellina is arriving!"): a new save's stars in their order (the walrus, Stellina, and the Pellicano once the cinema has 3 stars: D-103), then the creatures this session hasn't met, never the same one twice in a row. Each rarity keeps its own list |
| Dev commands | `DevCommands` | `/legendary stellina`, `/legendary 3 pellicano`, `/mythic diamond` (any part of a name); `/luck new` forgets who came |

**Her arrival (StarPose, 2.6 s).** As she walks in she strikes a red-carpet
pose, one hip out, one glove up, the other on her hip ("MUAH MUAH!" pops over
her head, with a lip smack). At 0.7 s her heart shades slide down her nose
and tip out, her chin dips, and her eyes show over them: the left one open,
the right one winking. They slide back up by 1.85 s. The red carpet's
flashes and cheer play as for every star.

**Served (Kiss, 1.2 s).** At the counter she turns to you, her glove goes to
her puckered lips (the `Mouth` bone pushes them out), then she throws the kiss
to you: "MUAH!" in pink from her lips, five hearts float out toward you, a
second lip smack. Her left glove holds the signed photo out at the same time.
Only then does she take her popcorn, standing on top of her right glove like
on a waiter's tray, and walk to her seat with it. EFFECTS LOW skips the
hearts.

**Sounds** (Pro Sound Effects, picked by name: swap them if they sound
wrong): arrival "Mouth Pop Thudding Airy Lip Smacks 6" (0.6 s), served
"... Lip Smacks 4" (0.7 s). Not a camera click: the carpet clicks one with
every flash. Table in [docs/29](../29-SOUND-AND-MUSIC.md), section 3.

**Who meets her.** Simulated with the real luck rules
(`tests/SpeciesPick.spec.luau`): 286 of 300 new saves meet the Pellicano
(about minute 4) and then Stellina (about minute 20); the other 14 get a
1-in-4,000 Mythic as one of the two. A player who comes back past 100
tickets meets either first, about half and half.

Still to do [Release]: the six animations (procedural poses stand in, as for
the Pellicano); a favourite genre and snack (ROSTER.md).

## Score

**8/10, honestly** (v01 was 7). On budget, one mesh, v01's exact joints plus
`Shades`, and she finally reads as the star on her card: one smooth plush
shape, warm gold, glints all round, white gloves. MUAH! and the peek-and-wink
both work with bones alone, and the Diamond texture is a free Mythic. Weak
spots: the gold is painted, so it has none of the card's metal shine (a
SurfaceAppearance with a metalness map could add it later, [Release]); the boa
is still one chunky tube; the heart frames are a little faceted up close. It
gets a **9** once it is in Studio with the peek-and-wink arrival playing on a
phone.

DECISION (D-087, PROPOSED): Game-ready Muah Muah Stellina v02 (4,666 tris,
v01's 10 bones plus `Shades` at 0, 5.78, -0.862) replaces v01 (D-060) as the
second Legendary's model, [Release], with the peek-and-wink arrival and a
Diamond Stellina texture on the same layout; seated, her belly sits 1.085 below
the root centre (mesh `seatHeight` 1.685). Imported on 2026-12-25 with Andres's
yes (one mesh, two textures, owned by the game's group) and in the game: her
signed photo stays a Part in her glove, and Diamond Stellina is the same mesh in
the diamond texture on Glass. A served star (every creature) stays at the
counter for its gag, then takes its snacks; Stellina turns to you for her kiss.
