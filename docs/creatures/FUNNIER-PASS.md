# Creature funnier pass: every card gets a second comic beat (PROPOSED, D-051, D-052)

**Status: PROPOSED, 2026-12-09, for Andres's review.** Concept art only, all
**[Release]**: nothing here is in game code, and nothing goes in before the MVP
playtest (D-010). Andres asked for creatures that are "funnier and prettier".
Each wave-1 reveal card now shows the frame right **after** the gag: the gag
lands, then the creature reacts. The MVP Pellicano (D-024, D-046) is untouched.
Earlier passes: [GLOWUP.md](GLOWUP.md). Wave 2: [WAVE-2.md](WAVE-2.md). Wave 2
got the same treatment later that night (section 4), and wave 3 was drawn
with it from the start ([WAVE-3.md](WAVE-3.md)).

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
| `img/funnier/<Id>_card.jpg` | The new reveal cards (1200 x 1600): the 7 of wave 1, and since section 4 the 4 of wave 2 |
| `img/funnier/BEFORE_AFTER_FUNNIER.jpg` | Pass 3 above, the funnier pass below (wave 1) |
| `img/funnier/BEFORE_AFTER_FUNNIER_WAVE2.jpg` | Wave 2 as first proposed above, with its beat below |
| `img/funnier/LINEUP_funnier.jpg` | All 12 creatures to scale next to a 5-stud avatar (the 16-creature lineup is in [WAVE-3.md](WAVE-3.md)) |
| `tools/creature-glowup/glowup.py` | The `FUNNIER` switch and its helpers (`spiral_eye`, `orbit_stars`, `rose`, `kiss_print`, `clear_mat`, `speed_arc`) |
| Library: `Funnier_pass_art.zip`, `Wave3_concepts_art.zip` | Hero renders (PNG, transparent) and the `.blend` scenes (the second holds wave 2's beats) |

DECISION (PROPOSED, D-051): Every wave-1 reveal card shows its second comic
beat (the frame after the gag), and Bè Bè Pecorcorn wears a pat of butter
instead of the striped popcorn bucket. [Release] concept art only.

## 4. Wave 2 gets its beat too (D-052)

Added 2026-12-09, together with [wave 3](WAVE-3.md). Same rule: each wave-2
card shows the frame right after the gag. Slurp Slurp Formichiere also got the
second Blender pass that WAVE-2.md asked for.

![Wave 2 as first proposed (top) and with its second beat (bottom)](img/funnier/BEFORE_AFTER_FUNNIER_WAVE2.jpg)

| Creature | The new beat on its card | Why it is funnier | In game ([Release], blocky stand-in) | Score (was) |
| --- | --- | --- | --- | --- |
| Plin Plin Coccinella (Rare) | PLIN! Every bulb snaps on... and one blows: a puff of smoke, sparks, a nervous grimace | A light show that goes slightly wrong beats one that just works | One bulb Part goes dark with a small smoke ParticleEmitter | 7/10 (7) |
| Bu Bu Opossum (Rare) | It plays dead, tickets everywhere... but one eye peeks at a "THE END" ticket: is the film over yet? | It is faking, and now you can see it faking | One X-eye decal swaps to an open eye for half a second | 8/10 (8) |
| Mah Mah Volpe (Epic) | MAH! A shrug and one star... then a secret sniffle into a lace hanky, a big tear, and both rating-card ears now show five gold stars, like the notepad it dropped | The grumpy critic secretly loved the film: a joke with a heart | A hanky Part on one hand, a tear decal, the grey stars on one ear turn gold, a notepad Part with 5 stars | 8/10 (8) |
| Slurp Slurp Formichiere (Legendary) | SLURP! The carpet rolls out to you, then it slurps up the popcorn on it: the popcorn marches up the carpet into its snout like ants, lumps go up the snout, eyes shut in bliss | The carpet gag gets a punchline | Popcorn Parts along the carpet tween into the snout as it rolls back | 8/10 (7) |

**The Formichiere's glow-up.** WAVE-2.md scored it 7 because its tail read as
a pom-pom and its tux collar as a ruff. Now it wears a slimmer collar and a
real tuxedo front (white shirt, black lapels, two buttons), its legs have real
thighs, tapered shins and gold toe claws, and its tail is a long hair flag like
a real giant anteater's instead of the pom-pom.
From the card's angle the tail can still read a little like a wing.

**Pass score: still 7/10.** Three 8s and a 7: the best set of wave-2 cards so
far, with the same ceiling as every concept pass (over budget, not animated,
not seen on a phone).

- The `FUNNIER` switch covers wave 2 too: `"funnier": false` rebuilds the
  D-050 look (checked; only the card framing is a little tighter now, after a
  fix in `render_job.py`).
- All 16 creatures pass the size rules. The new tail left the Formichiere
  at 6.496 studs, a hair under the Legendary minimum of 6.5, so it is scaled
  up 3% to 6.7 tall, 3.9 wide.
