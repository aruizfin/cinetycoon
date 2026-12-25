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
| Glu Glu Tricheco | 7 | "more alive" test: bigger squeezed face, chattering grimace, a jolt-back shiver and a glowing ice burst (6 with blubber alone) |
| Boing Boing Alpaca | 6.5 | "more alive" test: caught in mid-air with flying fleece and floor dust, bigger worried face; the tall hair still keeps the body small on the card (6 before) |
| Ah Ah Iena | 6.5 | real hyena blotches instead of polka dots, a cream ruff up to the chin; the laugh reads well |
| Epics (kit + plush) | 6 | aura, sparkles and seamless bodies add a lot; shapes and poses unchanged |
| Rares (kit + plush) | 5.5 | the blue Rare aura is still weak on the blue card |
| Pellicano game model v02 | 8 | reads as a bird from every side; the head is still a rounded box |

Legendary hand rebuilds (2026-12-25) add shape parts that the plush step fuses into the body: the anteater's shoulder
hump, haunches and cheek; jowls and soft head and back bumps on the gecko suit; satellite spots that turn the hyena's
polka dots into irregular blotches, plus a cream ruff. Next: the Epics the same way, one at a time, while usage allows.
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
run-blender.ps1 -Script render_job.py -Job '{"mode":"cards","tag":"p9","only":[...],"beauty":true,"cpu":true,"threads":4,"low_priority":true,"res":1100,"samples":64,"noise":0.03,"out":"...","blend":"..."}'
compose_beauty.ps1 -Tag p9 -Ids A,B,C -Group Legendaries
```

`cpu`/`threads`/`low_priority` keep the GPU free for Studio (about 100 s a card on 4 threads). `frame_only` frames a
close-up for checking a face. One failing creature no longer stops a batch, and `cards_<tag>.json` keeps the cards of
earlier jobs.

DECISION (D-077, PROPOSED): creature cards use the shared beauty kit (six-flavour popped popcorn, living eyes, star
sparkles, painted materials, rarity aura with no gold below Mythic, warm-white Legendary rims). Shape rebuilds go
creature by creature, Pellicano and Stellina first.
