# Creature glow-up: concept pass 3

**Status:** PROPOSED. Concept art only: nothing here is in game code.
Made 2026-12-06 with headless Blender 5.3 scripts on Andres's PC (Cycles, GPU),
in three passes.
**Tags:** the 7 new species are [Release] content (D-010: Rare and Epic come
at Release; D-012: MVP creature work = 1 Legendary). The Pellicano changes are
optional tweaks to an approved design (D-024): keep or drop them.

![Before and after: the PR #35 blocky sheets on top, glow-up pass 3 below](img/glowup/BEFORE_AFTER_LINEUP_p3.jpg)

## 1. Scores (D-026 scale: how much this helps the game be good and popular)

The score is for the designs as shown, if they were built at budget.

| Pass | Score | Why | What would raise it |
| --- | --- | --- | --- |
| 1 | **6/10** | Rounder, brighter, bigger eyes, but 3 creatures broke the size rules (Falena 7.0 wide, Stellina 6.0 wide, Pecorcorn 3.55 tall) and 4 gags did not read (Bradipo looked angry, Lucciola's flash hid behind it, Stellina's boa read as a tutu, Tarsio's springs were invisible) | Fixed in pass 2 |
| 2 | **7/10** | Every creature has its own colour family, a readable silhouette and one gag you get in a second. All 8 pass the size rules. The cards show what a rarity reveal could feel like. Creatures you want to collect are a real reason to play (Guestbook, D-013) | Held back by: (1) concept meshes far over the 5,000-triangle cap, so none is game-ready; (2) static poses: springs, curtains, flash and screens only pay off when animated; (3) not yet seen in Roblox lighting on a phone; (4) weak reads: Lucciola's flash looked like a head lamp, Stellina's boa like a balloon tube, Pecorcorn's face was plain, Falena was pale, Pellicano's body a white block |
| 3 | **7/10** (a stronger 7) | Fixed the weak reads with props you see from the front: a press camera for Lucciola, a striped popcorn bucket hat for Pecorcorn, a top hat and warmer fluff for Falena, a soft feather boa for Stellina, black-tipped stepped wing feathers for Pellicano. Still all inside the size rules | Same blockers (1) to (3), and the new props add triangles (now 12k to 34k). **To reach 8:** build one creature at budget in Studio with its gag animation and look at it on a phone |

## 2. What makes creatures appealing (ideas adopted, nothing copied)

Patterns that hit creature and pet games share, used here as general design
rules. No characters, art, names or models from other games were used (D-011);
every creature is built from primitives by script.

| Principle | Why it works | How we used it |
| --- | --- | --- |
| Big head, small body | Reads as cute and young; the face reads at phone distance | Heads scaled up on every creature, inside the size rules |
| Big eyes with two catchlights, plus blush | Looks alive and friendly at a glance | Every creature (Tarsio's are its 3D glasses) |
| One saturated colour family per creature | Players recognise each one in a crowd and in the Guestbook; no two share a main colour | Mint sloth, navy firefly, gold star, butter-popcorn sheep, cream moth with red velvet, orange squirrel with a sky-blue scarf, caramel tarsier with cyan and red lenses |
| One cinema prop, exaggerated | Ties the species to the theme and IS the gag | Clapperboard beak, 3D-glasses eyes, film-strip eye patches, press flash, popcorn wool, curtain wings, screen wings, heart shades |
| Silhouette test | Must be recognisable as a black shape | Each has a different outline: beak, coil eyes, nightcap, tail-flash arc, wool blob, curtains, screens, star |
| One gag moment per species | The moment players film (like "CIAK!") | A gag word per creature (RONF..., OCCHIO!, CLIC!, BÈÈ!, TADÀ!, HOP!, MUAH!) |
| Rarity you can read instantly | Rarity colour, stars and size tell you how lucky you were | Card colours blue (Rare), purple (Epic), gold (Legendary); rarer = taller |
| Suspense, then reveal | Hatch games build up before the reveal and show odds up front | The "Premiere Reels" proposal in section 6 |

## 3. Per creature

Sizes are in studs, measured from the mesh. Rules: Rare 4 to 6.5 tall, Epic 5
to 7.5, Legendary 6.5 to 8.5, at most 5.2 wide (seats are 4 apart, doors 6).

| Creature | Tier | Tall x wide | Concept triangles | Glow-up | Still weak |
| --- | --- | --- | --- | --- | --- |
| Ciak Ciak Pellicano | Legendary | 8.3 x 4.1 | 28,840 | Same approved director pelican: head and beak 14% bigger, big eyes with catchlights under the grumpy brows, popcorn stuck in the beak. Pass 3: three stepped, black-tipped wing feathers (as the Blender brief asks) and a warm cream-to-white body | The wing is still a big white panel. 0.35 taller than the blocky one (7.95), so the `AboveHead` point moves up |
| Occhio Occhio Tarsio | Rare | 5.4 x 3.1 | 12,152 | Its 3D glasses ARE its eyes, cross-eyed. Served: they spring out on coils, and behind them sit two tiny beady eyes. Leaf-shaped ears | The gag needs a side view: from the front the springs vanish |
| Ronf Ronf Bradipo | Rare | 5.6 x 3.4 | 13,204 | Mossy-mint sloth (real sloths grow algae), droopy film-strip eye patches, striped nightcap, hugs its own seat pillow (F7) | Best read of the set. At phone distance the patches may read as sunglasses |
| Clic Clic Lucciola | Rare | 5.6 x 2.6 | 14,376 | Navy firefly paparazzo: its glowing tail arcs over its shoulder into a press-camera flash; winks, aims, CLIC! Pass 3: an old press camera on a blue strap with a PRESS card, held up in both hands when served | The flash still sits over its head; the camera now tells you what it is |
| Bè Bè Pecorcorn | Rare | 5.4 x 3.9 | 34,208 | Wool of buttered popcorn, toffee face, sideways sheep ears; scaled up 1.25x to reach Rare height. Pass 3: a red-and-white striped popcorn bucket for a hat, overflowing, and bigger eyes | About 200 popcorn pieces: one of the two heaviest models |
| Tada Tada Falena | Epic | 6.5 x 4.9 | 24,708 | Fluffy moth showman; its wings are red velvet curtains with gold fringe. Served: TADÀ! and the curtains sweep open. Pass 3: warmer apricot fluff and a black top hat with a red band | Small in its card because the open curtains are so wide |
| Hop Hop Scoiattolo | Epic | 5.5 x 4.3 | 14,792 | Stunt flying squirrel: its gliding skin is two pull-down cinema screens with posters; sky-blue scarf, one cocky brow | Standing still, the screens read as signs; they need the glide animation |
| Muah Muah Stellina | Legendary | 7.8 x 5.1 | 33,488 | Gold movie-star starfish: ruby heart shades, red lips, red-heart air kisses. Never pink. Pass 3: the boa is now soft lilac and violet feathers all round, not a tube | About 450 feather pieces: at budget the boa must become a textured tube with feather cards. The face is small for the star |

Each creature also has a big reveal card: `img/glowup/cards/<Id>_card_p3.jpg`.

![Lineup to scale](img/glowup/LINEUP_p3_labeled.jpg)

## 4. Originality check (D-011)

| Risk | What we did |
| --- | --- |
| Animals other games already use (kangaroo, giraffe, toucan, flamingo) | None of ours are those animals |
| A famous claymation sheep has a black face | Pecorcorn's face is toffee, not black |
| A famous cartoon starfish is pink and wears shorts | Stellina is gold with ruby and violet, never pink, no shorts |
| Famous cartoon flying squirrels wear a helmet and goggles | Scoiattolo wears a scarf only |
| Three round circles read as a famous mouse silhouette | Tarsio's ears are leaf-shaped |

## 5. Can we build these in Roblox?

| Path | Tag | What it takes |
| --- | --- | --- |
| Blocky species sheets (what the game builds today, D-025) | [Release] | Copy the cheap wins into each sheet: palette, bigger eyes with a white catchlight Part, blush Parts, a bigger head inside the size rules, the one gag prop. About 1 to 2 hours per species |
| Blender models (per [PELLICANO-BLENDER-BRIEF.md](PELLICANO-BLENDER-BRIEF.md)) | [Release] | The concept `.blend` files are about 50 to 550 separate primitives at 12k to 34k triangles. They are look targets, not exports: each must be rebuilt as one mesh under budget (Legendary under 5,000; Rare under 2,000 and Epic under 3,000 per the roster), textured, and weighted to the shared skeleton. The pivots already follow the shared skeleton, so the poses carry over |
| Pecorcorn and Stellina at budget | [Release] | The popcorn wool must become a few big lumpy blobs with a popcorn texture, not about 200 pieces; Stellina's boa a tube with a feather texture and a few feather cards, not about 450 feathers |

## 6. The egg-hatch idea, our way: "Premiere Reels"

**Contradiction check first.** D-010 and D-012 make creatures *guests* that
the server rolls, not pets you own. A straight hatch-a-pet loop would be a
second core loop and would break that. So we borrow only the hype (suspense,
then a rarity reveal) and point it at guests: a reel reveals which creature
comes to *your* cinema.

**How it plays.** You open a film canister (our "egg"). The auditorium screen
runs a film-leader countdown, 3, 2, 1, shaking harder on each number; the
projector beam turns the rarity colour (blue, purple, gold); the creature
bursts out of the screen with its gag (CIAK!, MUAH!) and a reveal card like
the ones in this pass. Then it walks into your guest line, pays its tier price
(x2, x5 or x15, D-010) and stamps its Guestbook page (D-013). A reel is worth
one guest, so it cannot break the economy: it is about the moment and the
collection.

| Slice | Tag | What | Rough cost |
| --- | --- | --- | --- |
| Premiere arrival | [MVP], only once the Pellicano is in the guest line | The first Legendary of a save arrives through the screen: countdown, gold beam, the Pellicano steps out and joins the line. Same server roll as today, no new item, no shop. Reuses the D-018 gold burst | 4 to 6 hours |
| Earned Premiere Reels | [Release], after the Guestbook and 3+ Rare or Epic species exist | Reels earned from play (finishing onboarding, Guestbook milestones, first show of the day). Odds printed on the reel before opening even though it is free (example: Rare 75%, Epic 20%, Legendary 5%; tune in ECONOMY.md). Pity: Epic or better within 10 reels. Skip button after your first reveal | 15 to 25 hours |
| Variants (gold, neon recolours) | [Post-release] | Very rare recolours of a species, shown as a special Guestbook stamp | Small per species |
| Robux reels or paid luck boosts | [Post-release], and recommend **not** at launch | Only if the game ever needs it, and then: every outcome and its numeric odds shown before purchase, boosts included, also for in-game currency bought with Robux; block players where `PolicyService` says `ArePaidRandomItemsRestricted`; never let restricted players trade the results. Launch monetization stays convenience gamepasses (Game Vision section 8) | Compliance work, not art |

**Risks.**
- Scope: the [Release] version needs the Guestbook and several Rare or Epic species built first. Do not start it before those.
- "Gambling" feel for kids: keep odds visible even on free reels, and never sell reels at launch.
- Reveal fatigue: allow skipping after the first time.
- Security: the server rolls the result before the animation starts; the client only plays it.

## 7. Files

| What | Where |
| --- | --- |
| Reveal cards (8) | `docs/creatures/img/glowup/cards/<Id>_card_p3.jpg` |
| Lineup to scale, and before/after | `docs/creatures/img/glowup/` |
| Render and card scripts | `tools/creature-glowup/` (see its README) |
| `.blend` files, one per creature plus the lineup | Not in Git (docs/03-ART-PIPELINE.md): art drive, and on Andres's PC in `Documentos/cinematycoondev/creature-glowup/blend/p3/` (pass 2 in `blend/p2/`). New files only; no existing `.blend` was touched |

## 8. Decisions to make

DECISION (PROPOSED, needs Andres): The glow-up look is the target for every
creature: big head, big eyes with catchlights, blush, one colour family and one
exaggerated cinema prop each. Blocky sheets adopt palette and eyes; Blender
models match the concepts under budget.

DECISION (PROPOSED, needs Andres): Borrow egg-hatch hype as "Premiere Reels":
a reel's countdown ends with the creature bursting out of the screen into your
guest line, never as a pet you own. [MVP] only the first Legendary's arrival;
[Release] free earned reels with odds and pity; [Post-release] paid reels only
with full odds and PolicyService checks.

## Sources

- Roblox Creator Hub, [Paid random items policy](https://create.roblox.com/docs/production/monetization/paid-random-items)
- Roblox DevForum, [Guidelines around users paying for random virtual items](https://devforum.roblox.com/t/guidelines-around-users-paying-for-random-virtual-items/307189)
- Roblox Creator Hub, [PolicyService](https://create.roblox.com/docs/reference/engine/classes/PolicyService)
- creation.dev, [How to make a pet simulator on Roblox](https://www.creation.dev/learn/how-to-make-pet-simulator-roblox) (reveal structure, odds in the egg preview)
- Roblox DevForum, [Pet Hatching Framework, part 1](https://devforum.roblox.com/t/pet-hatching-framework-part-1/1480291)
