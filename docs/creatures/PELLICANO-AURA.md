# Ciak Ciak Pellicano: epic aura mock-up v01

**Status:** look DECIDED (D-047, Andres, 2026-12-07); the MVP code is
[PR #45](https://github.com/aruizfin/cinetycoon/pull/45), opened once the star moments
PR (#39) merged, and waits for its Studio test. Built on the
[game-ready model v01](PELLICANO-GAMEREADY.md), which is unchanged (3,988 triangles).
Every piece below is named after the Roblox effect that would build it in game.

![Aura mock-up: hero view, 3/4 left and back](img/aura/Pellicano_aura_v01_sheet.jpg)

The Legendary's "star entrance" look: a projector beam from above, a glowing floor
ring, star sparkles rising round it, a film strip spinning round its belly, a thin
gold outline, and a hero pose (wings up, head back, clapper beak open on "CIAK!").

## Colours: no clash with the Mythic (PR 39)

| Who | Look |
| --- | --- |
| **Legendary** Pellicano (this mock-up) | "Projector light": warm white `FFF4D6` + sky blue `96D2FF`, the same pair PR 39 gives the Legendary's searchlights. Thin gold outline `FFC828` and the gold LEGENDARY tag stay as the rarity marker |
| **Mythic** Golden Pellicano (PR 39) | Foil-gold body, magenta outline and head light `FF50C8`, gold chest sparkles and body glow, gold arrival pillar, rainbow MYTHIC tag |

Rule: gold glow and gold particles belong to the Mythic only.

## Mock-up piece to Roblox effect

| Mock-up piece | Roblox build | Settings to start from | Replaces on main | Tag |
| --- | --- | --- | --- | --- |
| Gold outline | `Highlight`, `Adornee` = the creature mesh only (not the effects) | OutlineColor `FFC828`, OutlineTransparency 0, FillTransparency 1, DepthMode Occluded | stays as it is | [MVP] (exists) |
| Spotlight from above | `SpotLight` in an attachment about 12 studs above the head, Face Bottom | Color `FFF4D6`, Brightness 3, Range 18, Angle 50 | the gold head PointLight `FFC828` | [MVP] |
| Sky rim light | `PointLight` behind and above the head | Color `96D2FF`, Brightness 1.5, Range 10, Shadows off | | [MVP] |
| Light pillar | One `Beam` from a floor attachment to one 12 studs up, FaceCamera on | LightEmission 1, LightInfluence 0, Width0 6.5, Width1 5, Transparency 0.35 at the floor to 1 at the top, Color `96D2FF`, a texture with bright edges | the gold arrival pillar | [MVP] |
| Rising star sparkles | `ParticleEmitter` on an invisible flat part under the feet: Shape Disc, ShapePartial 0.7 (emits from a ring), EmissionDirection Top | White 4-point star texture, Color `FFF4D6` to `96D2FF`, LightEmission 1, Size 0 to 0.35 to 0, Lifetime 1.5 to 2.5, Speed 2.5 to 4, Rate 20, RotSpeed -90 to 90 | the 40 gold sparks | [MVP] |
| Floor glow | `SurfaceGui` (Face Top) on an invisible flat part, with an `ImageLabel` ring glow | LightInfluence 0, Brightness 2, AlwaysOnTop off (Brightness only works that way) | | [Release] |
| Spinning film ring | 4 curved `Beam`s in a circle round the belly, tilted about 12 degrees | Film texture (lit frames and sprocket holes), TextureSpeed for a "running film", LightEmission 1; CurveSize about 0.55 x radius makes each quarter a circle arc | | [Release] |
| "CIAK!" burst | `ParticleEmitter` at `BeakTip`, `:Emit(12)` on each snap | Star texture, Speed 6 to 10, Lifetime 0.4 to 0.7, SpreadAngle 180 | | [Release] |
| Hero pose | End pose of the arrival (or CIAK snap) animation | Mouth +32 degrees, Head 12 back and 6 tilted, wings 108 out and up and 24 forward, tail up | | [MVP], inside the six planned animations |

Budget, per Legendary on screen: the creature stays at **3,988 triangles** (no effect
adds mesh; the film ring is beams), 1 Highlight, 2 lights, 1 Beam (5 with the film ring),
1 or 2 ParticleEmitters (about 40 live particles), 1 SurfaceGui. Roblox only draws a
limited number of Highlights at once (one doc page says 31, another 255), which is
no problem for a 1-in-400 guest.

Code ([PR #45](https://github.com/aruizfin/cinetycoon/pull/45)): the [MVP] pieces replace
the gold ones in `CreatureController` (`addProjectorLight` for the whole visit,
`projectorArrival` for the pillar) and `GuestNpcs.decorate` (no gold head light). The
settings above live in `Shared/Logic/StarLook.luau`, with one change: the spotlight hangs
11 studs over the floor under the creature, not 12 over its head, so it stays under a
room's 14-stud ceiling (the Pellicano is 7.95 tall). It is visual only and runs on the
client; the server still only decides which guest is Legendary.

Tuned in the Studio test ([PR #45's log](../testing/PR-045-legendary-aura.md)), because
the island's sunny afternoon swallowed the values above: the spotlight is Brightness 16 and
the rim light 4 (3 and 1.5 did not show); the sparkles rise from a 6.6-stud ring
(ShapePartial 0.8), just outside the Pellicano's body, at Size 0.5, 10 a second the whole
visit and 20 while the pillar is up, plus 30 thrown out at once on arrival (Roblox thins a
steady rate on low graphics quality, but not a burst); and the pillar is a glowing sky-blue
Neon tube, 0.78 transparent, outside the model so the gold outline leaves it alone (the
untextured Beam read as a flat white panel). So the budget is 1 part for about 3 s instead
of the Beam, and about 70 sparkles alive as it arrives, 20 after.

Softened after Claude's playtest of 2026-12-24 (finding 6): seated among guests, the
guests in the next seats and the Pellicano's own white head glowed pure white. The
spotlight is now Brightness 8 with a Range of 22 (was 16 and 18): a longer reach lights
what stands close under it more like the floor, so half the brightness keeps about the
same pool, and 22 still dies out at the heads of guests on the floor below (it has no
shadows, so it shines through the floor). The rim light keeps Brightness 4 but reaches 6
studs, not 10: enough for its own head, short of the next seat's guest about 6 studs away.
`Logic/StarLook` holds the values; check them in Studio by eye, seated and walking.

## Honest caveats

- The mock-up gets part of its glow from Blender's bloom and soft area lights.
  Roblox lights are simpler and bloom is one global `BloomEffect` in Lighting, so
  in game the aura will look flatter unless the cinema already uses bloom. Do not
  add global bloom just for this creature.
- Raised wings show off the flat-slab wings of model v01: from the side they read
  a bit like planks. A tapered wing with fanned black tips would fix it in model
  v02, inside the same triangle budget.
- The sparkles and floor glow need two small textures uploaded (a 4-point star, a ring glow).

## Files

| File | What |
| --- | --- |
| `Pellicano_aura_mockup_v01.blend` | The mock-up scene (a new file; the game-ready files are untouched) |
| `Pellicano_aura_v01_hero.png`, `_left34.png`, `_back34.png` | Stills, 1600 x 900 |
| `Pellicano_aura_v01_sheet.jpg` | The three stills on one review sheet |
| `Pellicano_aura_v01_orbit_0001-0150.mp4` | 5-second camera orbit, film ring spinning, sparkles rising |
| `tools/creature-glowup/aura_mockup.py` | Builds the mock-up live in an open Blender |
| `tools/creature-glowup/render_aura.py` | Renders the stills and the orbit video from the saved copy, in the background |
| `tools/creature-glowup/compose_aura.ps1` | Makes the review sheet |

In Git: the review sheet (`img/aura/`) and the three scripts. The .blend, the three
stills, the film strip tile (`FilmStrip_tile.png`) and the orbit video stay out of Git
([03-ART-PIPELINE.md](../03-ART-PIPELINE.md)): they are in `Pellicano_aura_v01_art.zip`
in the project files, for the art drive next to the game-ready files.

## Score

**8/10 for the aura, honestly.** It reads as a special guest at a glance, it is on
brand (a projector beam and a running film strip for a director pelican), it stays
clear of the Mythic's gold, and every piece is a cheap built-in Roblox effect. It is
not a 9 because the model under it is stiff: raised, the slab wings look like planks,
and from straight in front the open slate hides the face. Built in game and checked
on a phone, expect 7 to 8 until the model gets tapered wings (v02).

DECISION (DECIDED, D-047, Andres on the aura card, 2026-12-07): The Legendary Pellicano's aura is "projector
light" (warm white FFF4D6 + sky blue 96D2FF, thin gold Highlight outline); gold glow
and gold particles are reserved for the Mythic. MVP: SpotLight, sky rim light, one
Beam pillar, rising star sparkles. Release: film ring, floor glow, CIAK burst.
