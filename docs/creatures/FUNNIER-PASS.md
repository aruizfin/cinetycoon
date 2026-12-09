# Creature funnier pass: wave 1 gets a second comic beat (PROPOSED, D-051)

**Status: PROPOSED, 2026-12-09, for Andres's review.** Concept art only, all
**[Release]**: nothing here is in game code, and nothing goes in before the MVP
playtest (D-010). Andres asked for creatures that are "funnier and prettier".
Each wave-1 reveal card now shows the frame right **after** the gag: the gag
lands, then the creature reacts. The MVP Pellicano (D-024, D-046) is untouched.
Earlier passes: [GLOWUP.md](GLOWUP.md). Wave 2: [WAVE-2.md](WAVE-2.md).

![Before (glow-up pass 3) and after (funnier pass) for the 7 wave-1 creatures](img/funnier/BEFORE_AFTER_FUNNIER.jpg)

## 1. What changed, and how it would play

| Creature | The new beat on its card | Why it is funnier | In game ([Release], blocky stand-in) | Score |
| --- | --- | --- | --- | --- |
| Occhio Occhio Tarsio (Rare) | The 3D glasses boing out on springs, and it jumps out of its own fur: tiny shocked eyes, hair on end, mouth open in an "AAH", hands up | Pass 3 only read from the side, with its face hidden behind the glasses; now you see the fright | Glasses tween out on the `Mouth` bone as planned, plus 3 wedge Parts that pop up as hair and tiny-eye decals | 7/10 |
| Ronf Ronf Bradipo (Rare) | Falls asleep mid-yawn: a snot bubble swells from its nose, a drop of drool | A classic sleepy gag that kids know at a glance | A glassy sphere Part on the nose that grows for half a second and pops | 8/10 |
| Clic Clic Lucciola (Rare) | CLIC! The flash goes off right over its own eyes: spiral eyes, stars circling its head, tongue out | The pass-3 weak spot ("the flash sits over its head") is now the joke | Swap the eye decals to spirals for a second; 3 star Parts orbit the head | 8/10 |
| Bè Bè Pecorcorn (Rare) | BÈÈ! A kernel lands on its nose and it goes cross-eyed at it; a pat of butter melts on its head | A small, cute beat; the butter says "buttered popcorn" better than the old hat | One kernel Part drops onto the nose and the eye decals go cross-eyed; the butter is a static yellow Part | 7/10 |
| Tada Tada Falena (Epic) | TADÀ! The curtains sweep open: a showman's wink, a rose between its teeth, roses thrown at its feet | Gives the moth a personality: a ham who loves the applause | A wink decal on one eye and a rose Part on the `Mouth` bone; rose Parts dropped at its feet | 7/10 |
| Hop Hop Scoiattolo (Epic) | HOP! It glides straight at you, screens spread, cheeks stuffed with popcorn, speed lines behind | Pass 3 stood still and its screens read as signs; gliding, they finally read as wings | A glide pose with the screens out and two Trails for the speed lines | 7/10 |
| Muah Muah Stellina (Legendary) | MUAH! An air kiss, then it hands you a signed photo of itself: a gold star in heart shades, a lipstick kiss, "xoxo" | Pure star vanity, and it previews its Release quirk (autographs) | A photo Part with a SurfaceGui on its hand; the same photo can be the autograph it gives a guest | 8/10 |

**Pass score: 7/10, the strongest 7 so far.** Every card now lands a joke you
get in a second, and two weak reads from pass 3 (Tarsio's hidden face,
Scoiattolo's sign-like screens) are fixed. It stays a 7 for the reasons
GLOWUP.md gives: these are concept meshes far over the triangle budgets, the
beats only pay off once animated, and none has been seen in Roblox on a phone.
To reach 8: build one creature at budget in Studio with its gag and its beat.

## 2. Notes

- **Pecorcorn's hat is gone.** The pass-3 red-and-white striped popcorn-bucket
  hat drifted toward what the roster says to avoid ("no bucket or red and white
  stripes: a popcorn-bucket body is the idea that already exists"). A pat of
  butter on a popcorn tuft replaces it. The sheep is now 4.5 studs tall (was
  5.4), still inside Rare's 4 to 6.5.
- **Rares stay short.** The roster wants Rare gags under a second; the beat
  replaces the hold at the end of the gag instead of adding to it.
- **Scoiattolo:** an upside-down flip was tried first and read as a jumble of
  limbs, so the card shows the glide. The served animation can still be the
  roster's backflip.
- All 12 creatures still pass the size rules (measured from the new lineup).
- Every change sits behind one switch, `FUNNIER` in `glowup.py`: a render job
  with `"funnier": false` rebuilds the pass-3 look exactly.

![All 12 creatures to scale, with the buttered Pecorcorn](img/funnier/LINEUP_funnier.jpg)

## 3. Files

| File | What it is |
| --- | --- |
| `img/funnier/<Id>_card.jpg` | The 7 new reveal cards (1200 x 1600) |
| `img/funnier/BEFORE_AFTER_FUNNIER.jpg` | Pass 3 above, the funnier pass below |
| `img/funnier/LINEUP_funnier.jpg` | All 12 creatures to scale next to a 5-stud avatar |
| `tools/creature-glowup/glowup.py` | The `FUNNIER` switch and its helpers (`spiral_eye`, `orbit_stars`, `rose`, `kiss_print`, `clear_mat`, `speed_arc`) |
| Library: `Funnier_pass_art.zip` | Hero renders (PNG, transparent) and the `.blend` scenes |

DECISION (PROPOSED, D-051): Every wave-1 reveal card shows its second comic
beat (the frame after the gag), and Bè Bè Pecorcorn wears a pat of butter
instead of the striped popcorn bucket. [Release] concept art only.
