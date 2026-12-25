# Beauty pass (p9, 2026-12-24) — D-077 PROPOSED

Andres asked for every creature to be "more beautiful, more alive, more aura, more everything", with popcorn drawn
as plain circles in a line as his example of too simple. This pass adds a shared beauty kit to the card renderer and
rebuilds the two creatures closest to the game (Ciak Ciak Pellicano, Muah Muah Stellina). [Release] for the cards;
the in-game Pellicano mesh is unchanged (a v02 mesh needs Andres's yes and a Studio import test).

Renders: `creature-glowup/renders/p9/` (hero cards), `renders/p9/ba/` (before/after pairs and group sheets),
`blend/p9/` (scenes). Every earlier pass still rebuilds exactly: the kit only runs with the job key `"beauty": true`.

## What the kit does (all 24 creatures)

| Piece | Before | Beauty pass |
|---|---|---|
| Popcorn (`popcorn_b`) | 3 to 4 balls in a cluster, 4 creams | one lumpy popped kernel (5 to 8 puffs, creases, wrinkles), a brown hull fleck, six flavours: cream, butter, caramel, cheese, pink and blue candy; 25 % bigger. Popcorn that is a body part (Pecorcorn's wool) stays cream/butter |
| Eyes (`eye_b`) | white ball, black pupil, two shine dots | shaded sclera, coloured iris with a dark limbal ring and fibres, smaller pupil, wet clear cornea, lids that hug the eye |
| Sparkles (`star4`) | two crossed balls | flat 4-point stars with curved sides |
| Materials (`beautify_materials`) | flat colour | soft colour variation, painted volume (darker low, lighter high), fine bump, velvet sheen and a little subsurface on matte materials; metal, glass, glow and eye materials untouched |
| Aura (`add_aura`) | none | floor ring and pool centred under the body, star sparkles and motes in the rarity colour; Epic: soft halo behind; Legendary: D-047 sky-blue light shaft behind the creature plus a warm-white FFF4D6 spotlight from above. No gold anywhere (gold stays Mythic) |
| Card rim lights | Legendary rims were gold FFC93C | Legendary rims are the warm white FFF4D6 of D-047's projector light (sky blue was tried first and turned yellow bodies olive); the sky blue lives in the aura. In game the thin gold Highlight outline stays the Legendary marker (D-047) |
| Props | ball clusters | `dust_puff` (one cloud mesh), `quill_pts` (tapered feathers), `blob_mesh` (smooth metaball bodies) |

## Rebuilt creatures

- **Ciak Ciak Pellicano**: smooth pear body instead of two boxes, a scalloped wing with coverts and five black-tipped
  primaries tucked under it, fanned tail, chunky orange legs with webbed feet and claws, eyes high on the head so the
  opened clapper never hides them, amber irises, heavy orange lids, thick brows, felt beret, gold film-reel medal on a
  chain, a chalk-dust cloud and a fountain of six-flavour popcorn on "CIAK!". Same pivots and size.
- **Muah Muah Stellina**: one smooth plush star (metaball body) instead of a ball with five cones stuck in it, glossy
  non-metal gold running from warm orange at the feet to butter yellow at the tips (the old metal gold looked olive),
  white star freckles instead of starfish bumps, gradient heart lenses with star glints, graded
  iridescent pearls on a gold chain with a ruby heart pendant.

## The other 22: plush step and palettes

- `plush_merge(c)` runs in beauty mode for every creature except the two hand rebuilds (`PLUSH_DONE`). After posing,
  each group of big parts that share one plain material (closed meshes at least 0.3 studs thick; faces, eyes, claws,
  popcorn, glass, metal and glowing materials excluded) is voxel-remeshed (0.035) and smoothed into ONE mesh, so the
  joints read like a single sculpted toy instead of stacked balls and tubes. Job key `"plush": false` turns it off.
- `BEAUTY_PALETTES[cid]` recolours a creature through `hexcol()` while it is built (warmer sand fur for the
  anteater, candy-pink warts for the gecko suit).
- `skin_folds(material)` adds soft horizontal fat rolls to a bump; the walrus also gets shoulder and side blubber
  balls that the plush step fuses into one fleshy body.

## "More alive" test (2026-12-25) [Release]

New body shapes add only about half a point, so the "more alive" part of Andres's ask was tried on two creatures first
(the lowest Legendary and the favourite Epic), to be repeated on the rest only after he has seen them. Each gets a
bigger, readable face, a pose caught in the middle of its joke and ONE strong effect:

- Glu Glu Tricheco: a 12% bigger head, a harder squeeze (bigger chevron eyes, strained ice brows) and a wide
  chattering grimace. The body jolts back and sways as the freeze hits (spine pose; the straws are now built after
  the pose, in world space, so they still run from the mouth into the cups). The effect: a crown of glowing ice shards
  bursting out of the back of its head, fanned in the camera's picture plane, with a cold halo behind and shiver marks
  at its sides.
- Boing Boing Alpaca: head x1.42 (was 1.3) and bigger worried eyes. It is caught in mid-air as the hairdo springs
  back (hips lifted, legs dangling, mouth open), the spring whipping over to one side, which also makes the card less
  tall so the face stays big. The effect: little clouds of fleece flung off both sides of the spring, and soft dust
  puffs on the floor where its hooves were.
- `render_job.py` leaves objects named `*_aura_*` out of the camera framing, so a builder's own soft glow doesn't
  zoom the camera out.

## Pellicano eye options (2026-12-25, D-080 PROPOSED)

Andres liked the new Pellicano "but the eyes not so much" and did not know what he would change, so there are five
eye options side by side, on the card AND on game model v02, with everything else unchanged. He picks one later.
Sheet: `creature-glowup/renders/pell_eyes/Pellicano_eye_options.jpg` (full cards, face close-ups, game models).

| Option | Look | Score |
|---|---|---|
| A amber | the D-077 eyes: amber irises, heavy orange lids | 6.5 |
| B big and friendly | bigger, rounder, friendlier eyes | 7.5 (recommended) |
| C plush buttons | glossy black button eyes, like a plush toy | 6.5 |
| D starstruck | glowing gold star eyes | 7 |
| E cool director | a teal iris and one raised brow | 6 |

- Card: job key `"pell_eyes"` (`amber`, `bright`, `button`, `stars`, `cool`), built by `pell_eyes_b()` in glowup.py.
- Game model: `lowpoly_pellicano_eyes.py` (imports `lowpoly_pellicano.py` and `lowpoly_pellicano_v02.py`; `amber` is
  v02 exactly) and `paint_eye_styles.ps1`, which repaints only the eye square on a copy of the atlas. Options B to E
  have 3,768 triangles (amber 3,880), the same 11 bones, size and atlas layout. Outputs
  `gameready/v02_eyes/<style>/` (atlas, FBX, .blend, renders). Nothing is uploaded: a Studio import uploads, so the
  chosen eyes go in game only after Andres's pick and his yes.

## "More alive" pass, all creatures (p10, 2026-12-25, D-080 PROPOSED) [Release]

After the two-creature test the same recipe went on the other 21 cards (the Pellicano got the eye options instead):
a bigger face (head x1.12 to x1.42, or a bigger hidden character), the pose caught in the middle of its joke, and ONE
strong effect built across the camera's picture plane. Job key `"alive": true` (`glowup.ALIVE`); without it every
builder rebuilds p9 exactly, so the current cards stay available and Andres can choose per creature. Renders
`creature-glowup/renders/p10/`, before/after sheets `renders/p10/ba/`, scenes `blend/p10/`.

| Creature | Livelier version | p9 | p10 |
|---|---|---|---|
| Muah Muah Stellina | shades slid down so she winks over them; a trail of glowing hearts from her lips to a big heart | 7 | 7.5 |
| Slurp Slurp Formichiere | a bigger, blissful face; a popcorn vortex spinning up off the carpet into its snout | 6.5 | 7 |
| Grr Grr Geco | the tiny gecko grows 1.55x and pops further out of the zipper; a glowing ray burst behind it | 6.5 | 7.5 |
| Ah Ah Iena | laughing eyes; glowing soda jets from its nose with splash crowns | 6.5 | 7 |
| Glu Glu Tricheco | the test above: ice-shard burst, chattering grimace, shiver | 6 | 7 |
| Tada Tada Falena | a confetti burst round its head | 6.5 | 7 |
| Ssst Ssst Lemure | the sneeze as a blast with rings and streaks | 6 | 7 |
| Zap Zap Mantide | its head dissolving into green pixels as it gets keyed out | 6 | 6.5 |
| Ops Ops Pipistrello | its popcorn pouring out as a waterfall with a splash | 6.5 | 7 |
| Hop Hop Scoiattolo | the wind of the glide blowing popcorn out of its stuffed cheeks | 6 | 7 |
| Mah Mah Volpe | gold stars flying off the tip of its pencil as it writes its review | 6 | 7 |
| Boing Boing Alpaca | the test above: mid-air hop, flying fleece | 6 | 6.5 |
| Occhio Occhio Tarsio | a red, cyan and cream comic burst behind the 3D glasses | 6 | 7 |
| Ronf Ronf Bradipo | the snot bubble swells into a big rainbow soap bubble | 5.5 | 6.5 |
| Clic Clic Lucciola | a camera-flash burst of white rays from its tail light | 6.5 | 7 |
| Bè Bè Pecorcorn | popcorn shaken out of its fleece, with streaks and shake arcs | 5.5 | 6.5 |
| Plin Plin Coccinella | the blown bulb bursting, glass shards and sparks | 5.5 | 6.5 |
| Bu Bu Opossum | playing dead so well that its little ghost floats out, with a halo | 6 | 7 |
| Puf Puf Binturong | the smell lifts it off the floor; golden scent ribbons curl into its nose | 6 | 6.5 |
| Fiù Fiù Lontra | the whistle as a glowing music staff curling round its head, notes on it | 6 | 6.5 |
| Tonf Tonf Scarabeo | dizzy stars circling its head | 5.5 | 6 |
| Ciomp Ciomp Fregata | torn shreds of the burst bubble flying off in every direction | 6 | 6.5 |
| Bleah Bleah Scinco | the soppy heart cracks in two on its STOP paw | 6.5 | 7 |

About +0.7 a card: Legendaries 6.5 to 7.2 on average, Epics 6.1 to 6.9, Rares 5.9 to 6.6. None reaches 8; that still
needs hand-rebuilt shapes. What did not work, so later builders skip it:

- `c.lift()` moves the root, and the floor ring with it: to float a creature, raise the `hips` pivot instead.
- A Cycles transmission + thin-film bubble renders as a dark crystal ball on a card; `soapfilm_mat()` (rainbow
  emission on the rim, see-through in the middle) reads as a soap bubble.
- An effect behind a wing, a shell or the glasses frame is hidden; one that crosses the face hides the joke. Start the
  effect at its source (pencil tip, lips, cheeks) and keep it beside the face.
- Full spiral tubes read as a coil spring (short tapered arcs read as a spin); rings round a head read as a target.
- `plush_merge` fuses plain-material parts into the body: give effect parts an emissive material or a name with
  `pop`, `eye`, `aura_` and so on in it.

## Epic hand rebuilds (p11, 2026-12-25, D-084 PROPOSED) [Release]

One Epic first as a pilot, then the others one at a time, each kept only if its honest score clearly went up. Job key
`"rebuild": true` (`glowup.REBUILD`, on top of `"alive": true`); without it every builder rebuilds p10 (and p9)
exactly, so the current, livelier and rebuilt cards all stay available and Andres can choose per creature. Renders
`creature-glowup/renders/p11/`, sheets `renders/p11/ba/`, scenes `blend/p11/`.

New kit in `glowup.py`: `sculpt_mesh()` sculpts a head or body as one dense mesh (an ellipsoid or a soft box pushed out
by smooth lobes, oval lobes for snouts) and `mask_mat()` paints markings into it through per-vertex `vmask`
attributes, with crisp edges and up to four colours. Its `on_surface()` seats eyes, mouths and tears on the sculpted
skin. `plush_merge` leaves painted meshes alone.

| Creature | What changed | p10 | p11 | Kept |
|---|---|---|---|---|
| Mah Mah Volpe (pilot) | one sculpted head with painted fox markings (orange mask, white cheeks and muzzle) instead of a ball head with a cream muzzle that read as a raccoon; haunches, tapered legs and toed paws; a fuller brush tail with a flame-shaped white tip | 7 | 7.5 | yes |
| Hop Hop Scoiattolo | the beveled boxes are gone: a smooth body with a painted cream belly, a sculpted head with stuffed cheeks, upright tufted squirrel ears (they were round bear ears), round haunches with toed feet, one bushy tail with a cream tip instead of a string of beads | 7 | 7.5 | yes |
| Ssst Ssst Lemure | a sculpted head with a long dark snout and painted teardrop eye patches, thicker legs | 7 | 7 to 7.25 | no: at card size it looks almost the same |
| Tada Tada Falena | a round body with a painted belly, the ruff fused into one ring, a sculpted head | 7 | 7 | no: the curtains and the ruff hide the body |
| Boing Boing Alpaca, Ops Ops Pipistrello, Zap Zap Mantide | not tried: the fleece, the cinema seat and the green-screen dissolve carry these cards, and most of the Mantide is keyed out by design | 6.5, 7, 6.5 | | |

What did not work, so later rebuilds skip it: cheek tufts read as floppy spaniel ears, chest tufts as a diaper, tail
clumps as lumps and big haunches as bloomers; a dark eye band reads as a raccoon mask (a fox needs the white cheeks
and muzzle). Rebuilds pay off where the old shape was boxy or misread the animal; a face that already reads right
gains little.

## Rare hand rebuilds (p12, 2026-12-25, D-089 PROPOSED) [Release]

The 11 Rares averaged 6.6 after the livelier pass, the lowest group, so each got a hand rebuild, weakest first. Same
job key as p11 (`"alive": true, "rebuild": true`), render tag p12. A rebuild was kept only if its honest score clearly
went up; all 11 did, by half a point to a point, so the Rares now average 7.2 (p9 5.9, p10 6.6). Without `"rebuild"`
every Rare rebuilds p10 and p9 exactly: a fingerprint of every Rare's parts, vertex counts, positions and materials,
hero and game pose, matches the p11 scripts, and the p11 Volpe and Scoiattolo rebuilds are unchanged. Renders
`creature-glowup/renders/p12/`, sheets `renders/p12/ba/Rebuilt_Rares_current_livelier_rebuilt_1.jpg` to `_3.jpg`
(current, livelier and rebuilt cards side by side, each with its score), scenes `blend/p12/`.

| Creature | What changed | p9 | p10 | p12 | Kept |
|---|---|---|---|---|---|
| Tonf Tonf Scarabeo | a jewel scarab instead of two green balls with pins stuck in: an iridescent shell (emerald to blue-violet, fine ribs), a copper shield, a bronze belly in plates with dark seams, six real insect legs (thick femur, toothed tibia, beaded foot, hooked claws) kicking in the air, copper clubbed antennae, bigger dizzy eyes, the beetle 1.2x bigger against its reel | 5.5 | 6 | 7 | yes |
| Ronf Ronf Bradipo | a round sloth head with a painted pale face mask instead of a rounded box, the film-strip eye patches bent round it, hooked claws | 5.5 | 6.5 | 7 | yes |
| Bè Bè Pecorcorn | a lamb's face with a long cream muzzle and an open bleat, knees and split hooves | 5.5 | 6.5 | 7 | yes |
| Ciomp Ciomp Fregata | one feathered body with a full chest and a neck flowing into the head, a frigatebird's oil-slick purple-green sheen, five long primaries fanning off each raised wing, feathered thighs | 6 | 6.5 | 7 | yes (the smallest gain) |
| Puf Puf Binturong | a shaggy grizzled coat and head, a painted grey face and white muzzle, pale claws | 6 | 6.5 | 7 | yes (the smallest gain) |
| Fiù Fiù Lontra | one pear body with heavy shoulders, the pale sea-otter head flowing into a pale neck and chest | 6 | 6.5 | 7 | yes |
| Plin Plin Coccinella | a candy-apple shell that deepens to dark red at its rim, bigger spots (still bulbs in gold sockets), chaser bulbs down the seam, a cream belly painted on in plates, a sculpted head with a short snout and cream muzzle, jointed legs with gold claws | 5.5 | 6.5 | 7 | yes |
| Occhio Occhio Tarsio | a round head and a pear body with a painted belly instead of boxes, long tarsier toes with round pink pads | 6 | 7 | 7.5 | yes |
| Bu Bu Opossum | a scruffy grey coat with a white belly and a ring of tufts on its outline, a white face, dark legs, little pink hands and feet stuck up in the air | 6 | 7 | 7.5 | yes |
| Bleah Bleah Scinco | one body with banded scales and its cream belly scales painted on, haunches, a sculpted head with jowls and brow ridges, long splayed clawed toes, clawed fingers on the STOP paw | 6.5 | 7 | 7.5 | yes |
| Clic Clic Lucciola | a round bug head and a round body with an orange belly, knees, and on the card the wing cases flicked open with see-through rainbow wings buzzing out | 6.5 | 7 | 7.5 | yes |

New kit in `glowup.py` (section "Rare hand rebuilds (p12) kit", after the p11 sculpt helpers): `jewel_mat()` (a
jewel beetle's colour-shifting, clear-coated shell, optional ribs), `fur_strokes()` (combed fur streaks in a bump),
`scale_belly_mat()` (banded scales with a painted belly through `vmask`), `wing_mat()` (a see-through iridescent insect
wing), `claw_tip()`, `displace_mesh()` (grooves such as belly-plate seams), `surface_box()` (a flat strip bent onto a
sculpted head), `surface_frame()` (a frame seated on the skin, facing out) and `insect_leg()`. Tools:
`compose_three.ps1` makes the three-way sheets; `run-blender-own.ps1` waits for, and on timeout stops, only the
Blender process it started (`run-blender.ps1` takes any new blender.exe for its own, so with two threads rendering on
one laptop it could wait for or kill the other thread's job).

What did not work, so later rebuilds skip it:

- Fur clumps all over a body with paler tips read as bubble wrap or polka dots; a ring of tufts on the outline reads
  as fur.
- A painted streak on the forehead reads as a crease or a headband.
- Pale patches beside a bug's eyes read as a second pair of eyes.
- Black fan-shaped antenna tips read as little gloved hands at card size; one glossy club reads as a beetle's.
- A limb tube that starts at the body's surface shows its round cap at the hip: start it deep inside the body.
- A marking on the side away from the camera is wasted: widen the mask toward the camera.
- `soapfilm_mat()` is nearly invisible on a flat wing (hence `wing_mat()`), and a wing spread behind the head is
  hidden, so the far wing goes out sideways under the head's edge.
- `sculpt_r()` needs lobe directions that are already normalized (`sculpt_mesh()` normalizes its own).

All 11 gained, but none reaches 8: with the bodies fixed, the faces, props and jokes (kept as they were) now cap these
cards.

## In-game Pellicano v02 [MVP]

`tools/creature-glowup/lowpoly_pellicano_v02.py` (imports `lowpoly_pellicano.py`), output `gameready/v02/`:
3,880 triangles (v01: 3,988), the same 11 bones and bone heads, height 8.408, the same atlas UV layout and 1024
texture, so in Roblox only the mesh would change. Round pear body (two lathes and a cream bib) instead of two boxes,
plump folded wings that wrap the body with four fanned black-tipped primaries and a hem of coverts, a five-feather
tail fan, a rounder head. The FBX re-imports as 1 mesh, 11 bones, 1 influence per vertex. Not uploaded: Studio's 3D
Importer uploads the mesh and texture even with "Upload to Roblox" off (import-test log, 2026-12-24), so a Studio
import test is an upload and needs Andres's yes. Score 8/10 (the head is still a rounded box).

## Honest scores (Andres's 1-10 "good and popular" rule)

| Group | Score | Why |
|---|---|---|
| Ciak Ciak Pellicano | 7 | clearly better shape, face and aura; popcorn still a little dull at card size |
| Muah Muah Stellina | 7 | seamless plush star reads far better; pearls hide behind the boa |
| Slurp Slurp Formichiere | 6.5 | shoulder hump, haunches and a head that flows into the snout, warm sand fur; the face is still small |
| Grr Grr Geco | 6.5 | chunkier, cuter rubber suit with jowls and soft bumps; the tiny gecko is still small at card size |
| Glu Glu Tricheco | 6 | blubber rolls; 7 with the "more alive" pass (bigger squeezed face, chattering grimace, a jolt-back shiver and a glowing ice burst) |
| Boing Boing Alpaca | 6 | 6.5 with the "more alive" pass (caught in mid-air with flying fleece and floor dust, bigger worried face); the tall hair still keeps the body small on the card |
| Ah Ah Iena | 6.5 | real hyena blotches instead of polka dots, a cream ruff up to the chin; the laugh reads well |
| Epics (kit + plush) | 6 | aura, sparkles and seamless bodies add a lot; shapes and poses unchanged |
| Rares (kit + plush) | 5.5 | the blue Rare aura is still weak on the blue card |
| Rares, hand rebuilt (p12) | 7.2 on average | real anatomy (one sculpted body and head, knees, claws, toes, wings) on top of the livelier pass; faces and jokes unchanged |
| Pellicano game model v02 | 8 | reads as a bird from every side; the head is still a rounded box |

Legendary hand rebuilds (2026-12-25) add shape parts that the plush step fuses into the body: the anteater's shoulder
hump, haunches and cheek; jowls and soft head and back bumps on the gecko suit; satellite spots that turn the hyena's
polka dots into irregular blotches, plus a cream ruff. The Epics followed with sculpted heads and bodies (p11, above):
Volpe and Scoiattolo kept, Lemure and Falena not.
These cards are [Release]; the [MVP] creature work is the Pellicano v02, which waits on Andres's yes and a Studio import.

## What Roblox can and cannot show

| Card effect | In Roblox | Verdict |
|---|---|---|
| Floor ring and pool | a flat Part with a SurfaceGui/Decal glow image | can |
| Star sparkles, motes | ParticleEmitter with a star texture, LightEmission 1 | can |
| Epic halo | BillboardGui glow image behind the creature | can |
| Legendary light shaft | StarLook's Neon pillar (transparency 0.78) or a Beam; in 3D it surrounds the creature | can |
| Projector spotlight | SpotLight, but no visible light cone | partly |
| Coloured rim light | no per-object rim; Highlight outline (limited count) or a PointLight | partly |
| Painted shading, colour variation | baked into the texture atlas | can, baked |
| Fine bump | SurfaceAppearance normal map (baked) | can, baked |
| Sheen, subsurface, wet cornea, iridescence | no such shading | cannot; fake with baked highlights |
| Bloom on one object | Bloom is global only | cannot |
| Smooth metaball bodies | bake to a mesh inside the triangle budget | can, after retopology |
| Changing SurfaceAppearance maps at runtime | Studio beta: EditableImage + `AssetService:CreateSurfaceAppearanceAsync` (no mipmaps) | not for the MVP |

Sources: [SurfaceAppearance reference](https://create.roblox.com/docs/reference/engine/classes/SurfaceAppearance),
[EditableImage support for SurfaceAppearance (DevForum)](https://devforum.roblox.com/t/in-experience-build-a-texture-editableimage-support-for-surfaceappearance/3866947).

## How to run

```
run-blender-own.ps1 -Script render_job.py -Job '{"mode":"cards","tag":"p9","only":[...],"beauty":true,"cpu":true,"threads":4,"low_priority":true,"res":1100,"samples":64,"noise":0.03,"out":"...","blend":"..."}'
compose_beauty.ps1 -Tag p9 -Ids A,B,C -Group Legendaries
compose_three.ps1 -Tag p12 -Root <creature-glowup> -Ids A,B -Scores "A:5.5:6:7,B:6:7:7.5" -Title "..." -Out <jpg>
```

`cpu`/`threads`/`low_priority` keep the GPU free for Studio (about 100 s a card on 4 threads). `frame_only` frames a
close-up for checking a face. One failing creature no longer stops a batch, and `cards_<tag>.json` keeps the cards of
earlier jobs. Add `"alive": true` (tag p10) for the livelier cards, `"alive": true, "rebuild": true` for the
hand-rebuilt Epics (tag p11) and Rares (tag p12), and `"pell_eyes": "bright"` (or `button`, `stars`, `cool`) for a
Pellicano eye option. `run-blender-own.ps1` works like `run-blender.ps1` but only waits for (and on timeout stops) its
own Blender process, so it is safe when another job is rendering on the same machine.
`low_priority` really lowers the priority only since 2026-12-25: the old call failed silently because ctypes cut the
64-bit process handle; `render_job.py` now declares the handle types and checks the result.

DECISION (D-077, PROPOSED): creature cards use the shared beauty kit (six-flavour popped popcorn, living eyes, star
sparkles, painted materials, rarity aura with no gold below Mythic, warm-white Legendary rims). Shape rebuilds go
creature by creature, Pellicano and Stellina first.

DECISION (D-080, PROPOSED): the "more alive" pass (p10: bigger face, pose mid-joke, one strong
effect) is offered for all 23 cards beside the p9 versions, and the Pellicano gets five eye options (B recommended);
Andres picks per creature and picks the eyes before anything goes in game.

DECISION (D-084, PROPOSED): Epic hand rebuilds (p11) are kept only where they clearly beat p10:
Mah Mah Volpe and Hop Hop Scoiattolo (7 to 7.5). The p9, p10 and p11 cards stay side by side for Andres to pick.

DECISION (D-089, PROPOSED): Rare hand rebuilds (p12) are kept for all 11 Rares (6.6 to 7.2 on
average). The p9, p10 and p12 cards stay side by side for Andres to pick per creature.
