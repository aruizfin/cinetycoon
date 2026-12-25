# Creature roster: wave 1 (PROPOSED, D-038)

**Status: PROPOSED, 2026-12-06, waiting for the team.** In the game so far: the
MVP Legendary, Ciak Ciak Pellicano (DECIDED, D-024), and, built early, Muah
Muah Stellina (D-081) and wave 4's Glu Glu Tricheco (D-090). The rest are
concepts. Research behind this page, including every name and idea checked:
[ROSTER-RESEARCH.md](ROSTER-RESEARCH.md).

![The creatures in the game (the Pellicano, Stellina, Diamond Stellina and the walrus, all as blocky stand-ins) and wave 1's concepts next to a 5-stud avatar](img/roster/LINEUP.jpg)

Concept art pass 3, the glow-up (rounder, brighter, one readable gag each; PROPOSED): [GLOWUP.md](GLOWUP.md).

Game-ready Pellicano v01 (3,988 triangles, one mesh, the brief's skeleton; PROPOSED D-046 as the MVP Legendary model, not in Studio yet): [PELLICANO-GAMEREADY.md](PELLICANO-GAMEREADY.md).

Legendary aura mock-up v01 on that model ("projector light" in warm white and sky blue, gold kept for the Mythic; D-047 DECIDED, Blender only so far, 8/10): [PELLICANO-AURA.md](PELLICANO-AURA.md).

Wave 2 concepts, 4 more creatures with bigger gags (a marquee ladybug, an opossum that plays dead, a film-critic fox, an anteater whose tongue is a red carpet; PROPOSED D-050, all [Release], concept art only): [WAVE-2.md](WAVE-2.md).

Funnier pass on wave 1, a second comic beat on every reveal card (spiral-eyed Lucciola, snot-bubble Bradipo, a butter pat instead of Pecorcorn's popcorn-bucket hat; PROPOSED D-051, concept art only): [FUNNIER-PASS.md](FUNNIER-PASS.md).

Wave 3 concepts, 4 more creatures, plus the second comic beat on wave 2 (a sound-crew lemur whose ringed tail is a boom mic, a green-screen mantis that gets keyed out, a binturong whose tail puffs popcorn scent, a rubber monster suit with a tiny gecko inside; PROPOSED D-052, all [Release], concept art only): [WAVE-3.md](WAVE-3.md).

Wave 4 concepts, 4 more creatures whose joke lands at first sight (a sea otter sneaking its own snacks in under its arms, a dung beetle that rolls a film reel instead of a dung ball, an upside-down bat whose popcorn pours out, a walrus whose tusks are bendy straws in two mega slushies; PROPOSED D-057, all [Release], concept art only): [WAVE-4.md](WAVE-4.md).

Wave 5 concepts, 4 more creatures whose joke reads at a glance (a frigatebird whose throat pouch is a bubble-gum bubble, a blue-tongued skink that goes BLEAH at the kiss scene, an alpaca whose hairdo springs back up twice as tall, a hyena that laughs its soda out of its nose; PROPOSED D-061, all [Release], concept art only). Its check found six of our earlier animals already in Steal a Brainrot or Plants vs Brainrots, with different ideas: [WAVE-5.md](WAVE-5.md).

## In one minute

1. **The starter roster in the Game Vision (section 6) has to go.** All five
   of its creatures echo something that already exists in Steal a Brainrot,
   Plants vs Brainrots or the Italian brainrot lists (a soda frog, a dinosaur,
   a spider, an owl with a TV-like face, a giraffe). D-011 says original only,
   so they are retired. That includes **Il Grande Popcornasso**, which D-024
   kept as a [Release] Legendary candidate: that note of D-024 is replaced,
   the rest of D-024 (the Pellicano) stands.
2. **Wave 1 is 7 new creatures**: 4 Rare, 2 Epic and a second Legendary, all
   built on the Pellicano's formula: **an animal whose body part IS a cinema
   object**. Each one is already a working species sheet in the Pellicano's
   format (`tools/creature-render/concepts/`), passes every check a game
   creature must pass, and has a concept sheet in `img/roster/`.
3. **All of wave 1 is [Release].** D-010 says the MVP is Common guests plus
   one Legendary, and the scope rule (Vision section 4) says nothing [Release]
   gets built before the MVP is done and playtested. A second creature in game
   code does not fit the MVP.
4. **One cheap MVP change is worth a yes or no:** with one Legendary at 0.5%,
   62% of new players see no Legendary in their first 10 minutes. Making the
   first Legendary arrive early for new saves, plus a bad-luck cap, costs no
   art and no save change ([section 7](#7-the-mvp-question)). Andres picked
   it: D-039, built and merged in PR #36.

## 1. Rules every creature follows

| Rule | Where it comes from |
| --- | --- |
| Rare pays x2, Epic x5, Legendary x15; the server rolls rarity | D-010 |
| Original only: check the idea, not just the name | D-011 |
| Commons are avatar people, so creatures start at Rare | D-012 |
| One shared skeleton (Hips, Spine, Neck, Head, Mouth, arms, legs, Tail); blocky Part stand-in until a Blender model exists | D-024, D-025 |
| **Formula:** a body part IS a cinema object (the Pellicano's beak is a clapperboard) | this page |
| **Name:** an Italian comic sound twice + the Italian animal; the sound is the creature's gag ("Ciak Ciak Pellicano") | this page |
| Size: Rare 4 to 6.5 studs tall, Epic 5 to 7.5, Legendary 6.5 to 8.5 (an avatar is about 5); at most 5.2 wide, because seats are 4 studs apart and doorways 6 | checked by `export.luau` |
| Blocky stand-in: at most 80 Parts (about 12 triangles a block) | checked by `export.luau` |
| Blender model, if any: Rare under 2,000 triangles, Epic under 3,000, Legendary under 5,000, one material, texture 1024 or less | Pellicano brief, scaled by how many can be on screen |

**What each tier is for.** At the [Release] weights (Rare 11%, Epic 3.5%,
Legendary 0.5%), a busy cinema of 38 guests a minute sees about 4 Rares a
minute, 1 Epic and a Legendary every 5 minutes. So:

| Tier | Its job | Gag length | Sound | Effect |
| --- | --- | --- | --- | --- |
| Rare | Variety in the crowd | under 1 second | short and quiet | small, on the creature only |
| Epic | A little moment | 1 to 2 seconds | its own sound | sparkle, a small burst |
| Legendary | An event players film | 2 to 3 seconds, plus the arrival | fanfare | spotlight, server-wide message, the crowd reacts |

## 2. Wave 1 at a glance

| Creature | Tier | The cinema object | Served gag | Seated | Favourite film / snack | Size (studs), Parts |
| --- | --- | --- | --- | --- | --- | --- |
| [Occhio Occhio Tarsio](#occhio-occhio-tarsio-rare) | Rare | its huge eyes are 3D glasses | "OCCHIO!": the glasses pop out at you | ducks what flies out of the screen | Popcorn Planet 3 / Soda | 6.3 x 3.1, 32 |
| [Ronf Ronf Bradipo](#ronf-ronf-bradipo-rare) | Rare | its eye stripes are strips of film | a huge yawn, "RONF..." | asleep before the film starts | Love in Row F / Popcorn | 5.8 x 3.5, 44 |
| [Clic Clic Lucciola](#clic-clic-lucciola-rare) | Rare | its glowing tail is a camera flash | "CLIC!": the flash goes off | snaps the screen | whatever a star is in / Soda | 6.5 x 2.4, 33 |
| [Bè Bè Pecorcorn](#bè-bè-pecorcorn-rare) | Rare | its wool is popcorn | "BÈÈ!": shakes a few kernels loose | snacks on its own wool | Revenge of the Nachos / Nachos | 6.2 x 3.4, 41 |
| [Tada Tada Falena](#tada-tada-falena-epic) | Epic | its wings are red velvet theatre curtains | "TADÀ!": the curtains swing open | turns to the projector's light | Night of the Sticky Floor / Wings | 7.5 x 3.1, 34 |
| [Hop Hop Scoiattolo](#hop-hop-scoiattolo-epic) | Epic | its gliding skin is a pull-down cinema screen | "HOP!": a backflip | front row, always | The Popcorn Heist / Hot Dog | 6.9 x 4.3, 35 |
| [Muah Muah Stellina](#muah-muah-stellina-legendary) (in game, D-081) | Legendary | it is a movie STAR (a starfish) | "MUAH!": an air kiss and hearts | the middle seat, sunglasses on | Love in Row F / Soda | 7.9 x 5.1, 69 |
| [Glu Glu Tricheco](#glu-glu-tricheco-legendary-from-wave-4) (in game, D-090) | Legendary | its tusks are bendy straws in two mega slushies | "GLU GLU!": both gone in one go... BRAIN FREEZE | on its rump, its slushies in front of it | not picked yet / Soda | 6.9 x 5.0, 74 |
| Ciak Ciak Pellicano (in game) | Legendary | its beak is a clapperboard | "CIAK!": the beak snaps | munches popcorn | Action / Nachos (docs/03) | 8.0 x 4.0, 44 |

Films are the game's own (`FilmReels`); snacks are the D-032 menu. Sizes and
part counts are measured from the sheets by `tools/creature-render/export.luau`.

## 3. Design cards

Each card: the look, what it does, and why it is safe. "Release quirk" is the
one small rule that makes it play differently once favourites and the
Guestbook (D-013) exist. Sounds are search terms for the Creator Store, picked
the way the Pellicano's were.

### Occhio Occhio Tarsio (Rare)

![Occhio Occhio Tarsio concept sheet](img/roster/OcchioOcchioTarsio.jpg)

- **Look:** a tiny tarsier, mostly head. Its huge eyes ARE a pair of white
  cardboard 3D glasses, red lens on the left, cyan on the right, a little
  cross-eyed. Big ears, long feet, a thin tail with a tuft. Brown, cream, pink.
- **Arrival:** blinks the lenses (a quick pop of the glasses).
- **Served:** "OCCHIO!" (Italian for "watch out!"): the glasses jump out
  toward the camera like a 3D effect, then snap back. The glasses are the
  `Mouth` bone, so this is one action like the Pellicano's Snap.
- **Seated:** ducks and covers its head when the film gets loud.
- **Release quirk:** tips 10% more when its favourite film is on its screen
  (the shared favourite-film rule, section 5).
- **Guestbook line:** "Saw Popcorn Planet 3 in 3D eleven times. Still ducks."
- **Sounds:** a cartoon "pop", a short boing.
- **Why it is safe:** no tarsier and no 3D-glasses creature in the lists we
  checked; 3D glasses are cinema-only.

### Ronf Ronf Bradipo (Rare)

![Ronf Ronf Bradipo concept sheet](img/roster/RonfRonfBradipo.jpg)

- **Look:** a round, shaggy sloth with a pale face. Its dark eye stripes ARE
  two strips of film, sprocket holes and all, with sleepy half-closed eyes in
  the middle. Long arms, three big claws on each hand. No clothes.
- **Arrival:** shuffles in, slowly.
- **Served:** a huge yawn, "RONF...", arms out in a stretch. The jaw is the
  `Mouth` bone.
- **Seated:** asleep before the film starts, head tipped over; "Z" bubbles.
- **Release quirk:** the one Rare that is **patient**: it waits twice as long
  in line. This is a deliberate exception to the Vision's "Rares are more
  demanding" rule (section 6); one exception makes it memorable.
- **Guestbook line:** "Bought a ticket for the 7:00 show. Arrived for the
  9:00. Slept through both."
- **Sounds:** a yawn, a soft snore.
- **Why it is safe:** no sloth in the lists. Kept naked and round so it never
  reads as the famous film sloth who works at a counter in a shirt and tie.

### Clic Clic Lucciola (Rare)

![Clic Clic Lucciola concept sheet](img/roster/ClicClicLucciola.jpg)

- **Look:** a firefly paparazzo: dark body, orange thorax, red wing covers,
  big white eyes, a PRESS pass on a blue lanyard. Its glowing tail IS an old
  press-camera flash: it curls up over its head and ends in a silver
  reflector dish and a bulb.
- **Arrival:** the bulb blinks twice.
- **Served:** "CLIC!": arms up like holding a camera, the flash goes off
  (a white flash on the creature only; Rares stay small).
- **Seated:** snaps the screen now and then.
- **Release quirk:** when a Legendary arrives, **every Lucciola in the cinema
  turns and flashes it**: a free red-carpet moment that makes Legendaries
  bigger without new art.
- **Guestbook line:** "Has 4,000 photos of the Pellicano. None in focus."
- **Sounds:** a camera shutter, a flash charge whine.
- **Why it is safe:** the camera is a flash on a firefly's tail, not a camera
  for a head (the TV and camera heads in the lists are what to avoid).

### Bè Bè Pecorcorn (Rare)

![Bè Bè Pecorcorn concept sheet](img/roster/BeBePecorcorn.jpg)

- **Look:** a black-faced sheep whose wool IS popcorn, plain and buttered,
  floppy ears, dark legs, hooves.
- **Arrival:** a little hop that shakes the wool.
- **Served:** "BÈÈ!": shakes a few kernels loose (3 small Parts that fall and
  vanish after 3 seconds; they are not mess for the cleaner).
- **Seated:** turns and nibbles its own wool.
- **Release quirk:** never orders popcorn ("it's family"): it always orders
  Nachos, so it pushes players to run the nacho counter.
- **Guestbook line:** "Will not eat popcorn. It's family."
- **Sounds:** a sheep "baa", popcorn popping.
- **Why it is safe:** no sheep in the lists, and no bucket or red and white
  stripes: a popcorn-bucket body is the idea that already exists.

### Tada Tada Falena (Epic)

![Tada Tada Falena concept sheet](img/roster/TadaTadaFalena.jpg)

- **Look:** a fluffy cream moth with big dark eyes, pink cheeks and feathery
  gold antennae. Its wings ARE red velvet theatre curtains with gold fringe
  and tie-back knobs, hanging from a velvet valance that says "TADÀ!". Closed,
  they hang in front of it like a stage before the show.
- **Arrival:** a deep stage bow, curtains swept wide.
- **Served:** "TADÀ!": the curtains swing open (the arms roll out). The gold
  knob on the right curtain holds the snack.
- **Seated:** like any moth it turns toward the projector's light (D-033's
  beam) instead of the screen.
- **Release quirk:** while it is seated, the films in its auditorium earn 10%
  more ("the show must go on"). An Epic that is worth seating.
- **Guestbook line:** "Takes a bow before the film, after the film, and
  during the film."
- **Sounds:** a short "ta-da" fanfare, a curtain swish.
- **Why it is safe:** no moth in the lists; velvet curtains are theatre-only.

### Hop Hop Scoiattolo (Epic)

![Hop Hop Scoiattolo concept sheet](img/roster/HopHopScoiattolo.jpg)

- **Look:** a flying squirrel stunt double with huge night eyes and buck
  teeth. Its gliding skin IS a pull-down cinema screen on each side: white
  with a black border, a roller bar on top and a pull tab below. A tall bushy
  tail rises behind its back.
- **Arrival:** glides in with the screens open.
- **Served:** "HOP!": a backflip on the spot.
- **Seated:** always takes the front row.
- **Release quirk:** its screens show a tiny poster of the film it came for
  (one SurfaceGui, the same posters as D-033).
- **Guestbook line:** "Does its own stunts. And everyone else's."
- **Sounds:** a whoosh, a cartoon swish.
- **Why it is safe:** the kangaroo stunt double we first wanted already exists
  (Cangurato Gelato), so this is a flying squirrel. No helmet, goggles or
  headband: those belong to famous stunt heroes.

### Muah Muah Stellina (Legendary)

**In the game since D-081 (PROPOSED)** as the second Legendary, with Diamond
Stellina as the second Mythic, and since D-087 (PROPOSED) as her game-ready
model v02, imported on 2026-12-25; the blocky stand-in below is what the game
falls back on: [STELLINA-GAMEREADY.md](STELLINA-GAMEREADY.md), "In the game".
As built, her arrival is a red-carpet pose and a wink over her shades ("MUAH
MUAH!") and her served gag an air kiss with hearts ("MUAH!"); the Lucciola
flashes and the autograph tip wait for the Lucciola and the Guestbook.

![Muah Muah Stellina in the game (blocky stand-in)](img/roster/MuahMuahStellina.jpg)

![Diamond Stellina, the Mythic](img/roster/DiamondStellina.jpg)

- **Look:** a gold starfish who is a movie STAR ("stella" = star): ruby heart
  sunglasses (pink on the first concept), red lips, a beauty mark, a pearl
  necklace, a violet feather boa, white gloves, red wedge heels and a signed
  photo in her left glove.
- **Arrival:** the red-carpet moment: stops at the door, a hand-on-hip pose
  under the spotlight, every Lucciola flashes, server message
  "MUAH MUAH STELLINA has arrived!".
- **Served:** "MUAH!": an air kiss with a little heart effect.
- **Seated:** takes the middle seat of the row; keeps its sunglasses on.
- **Release quirk:** signs an autograph for the nearest Common guest (a
  speech bubble), and that guest pays its ticket again as a tip.
- **Guestbook line:** "Signs autographs for anyone who asks. And for those
  who don't."
- **Sounds:** a kiss, a burst of camera clicks.
- **Why it is safe:** gold, not pink, and no shorts, so it never reads as the
  famous cartoon starfish; its star is a starfish, not the Walk of Fame's.
  Name and look checked against the lists.

### Glu Glu Tricheco (Legendary, from wave 4)

**In the game since D-090** as the third Legendary, as its game-ready model with
props: [TRICHECO-GAMEREADY.md](TRICHECO-GAMEREADY.md), "In the game". Below, the
blocky stand-in behind the model. Its card, look and why it is safe:
[WAVE-4.md](WAVE-4.md). As built, it shivers in ("BRRR!") instead of sliding in
on its belly, and the +20% slushie sales wait for [Release].

![Glu Glu Tricheco in the game (blocky stand-in)](img/roster/GluGluTricheco.jpg)

## 4. Bench (ideas not drawn yet)

Four bench ideas became wave 2 on 2026-12-09 (PROPOSED D-050): Plin Plin Coccinella, Bu Bu Opossum, Mah Mah Volpe and Slurp Slurp Formichiere, see [WAVE-2.md](WAVE-2.md). The gecko in a rubber monster suit became wave 3's Grr Grr Geco the same night (PROPOSED D-052, [WAVE-3.md](WAVE-3.md)). The bench is empty.

Dropped on the way: silent-film walrus (too close to Chaplin's look), stunt
kangaroo (taken), chameleon, peacock, crab, parrot, hamster, armadillo and
hot-dog dog (all taken). Full list: ROSTER-RESEARCH.md, section 3. Dropped on
2026-12-09: the scorpion with a boom-mic tail (Steal a Brainrot has Scorpino
Coasterino), and two wave-3 drafts, an anglerfish (Peschito Machito) and a
skunk (Ski Ski Skunki); their gags moved to the lemur and the binturong.

## 5. What wave 1 needs in code ([Release])

| Change | Size |
| --- | --- |
| Move each concept sheet from `tools/creature-render/concepts/` into `src/shared/Creatures/` and list it in `init.luau` (`SPECIES`, `BY_RARITY`) | minutes each |
| ~~Pick the species when the server rolls the guest (BoxOffice), so the arrival message names it~~ | DONE in D-081 (`Logic/SpeciesPick`) |
| ~~Per-species texts and effects in the sheet~~: each sheet's `gags` names its arrival and served pose, word, colour, point and burst (`chalk`, `hearts`), and with `atYou` the star turns to you for it (D-087) | DONE in D-081; a new burst is a few lines in `CreatureController` |
| Per-species actions in `CreaturePose`: D-081 added Stellina's `Kiss` and `StarPose` beside Snap and Honk, D-090 the walrus's `Brrr` and `BrainFreeze`; each new creature's gag adds its own curve; the numbers in `tools/creature-render/poses.luau` are the peaks | medium each |
| ~~Props that come and go in a gag~~ (cups that crumple, an ice cap) and more than one beat per gag: `MeshSpec.props` and `Gag.cues` in the sheet | DONE in D-090 |
| ~~Per-species seat height~~: `GuestNpcs` seats each creature at its sheet's `seatHeight` (the model's `SitHeight`) | DONE |
| `ServiceFxController` treats any multiplier above 1 as Legendary (gold coins): give Rare and Epic their own smaller effect | small |
| The shared favourite-film rule: a creature tips 10% more when its favourite film plays on its screen | small, needs D-033's films |
| Turn on the weights in `Config.RarityTiers`: Rare 110, Epic 35 (Common 850, Legendary 5) | one line |

**Art cost.** Rares and Epics can ship as their blocky stand-ins: they match
the game's blocky look, cost no Blender time and stay under 50 Parts. Spend
Blender time on Legendaries only (the Vision's art rule): Muah Muah Stellina
is the second game-ready model after the Pellicano (v01 built 2026-12-23,
D-060; v02 with the beauty-pass look and a `Shades` bone for her wink,
2026-12-25, D-087: [STELLINA-GAMEREADY.md](STELLINA-GAMEREADY.md)), and Glu Glu
Tricheco (wave 4) the third (v01, 2026-12-25, D-090:
[TRICHECO-GAMEREADY.md](TRICHECO-GAMEREADY.md)).

**Collection pace (for the Guestbook, D-013).** A starter cinema (about 9.6
guests a minute) meets all 4 Rares in about 8 minutes on average, both Epics
in about 9, and all three Legendaries in about an hour (a new save's first two
come by minute 20, D-067, and none repeats before all are met, D-081); a
38-guest cinema needs a quarter of that. More Legendaries can join when the
hour gets too short: they share the same chance, so each makes the set longer to
finish, not the stars more common.

## 6. How to see and change them

Everything on this page was built and checked with
[`tools/creature-render`](../../tools/creature-render/README.md): the sheets are
real species sheets, the poses come from the game's `CreaturePose`, and the
renderer joins the parts the way Roblox's Motor6Ds do. Change a number in a
concept sheet, run the two commands in the README, and the pictures update.

## 7. The MVP question

The roster above is all [Release]. The question for the MVP is only this:
with one Legendary at 0.5%, a starter cinema (9.6 guests a minute) gives
**62% of new players no Legendary in their first 10 minutes**, and 29% still
none after 250 guests (20 to 25 minutes). The Pellicano is the game's best
moment, and most first sessions never see it.

| Option | What it costs | What it does |
| --- | --- | --- |
| **Early Legendary for new players (picked: D-039)** | A pure function in `Rarity` + 5 lines in BoxOffice + tests; no art, no save change | Saves under 100 tickets sold get one Legendary between ticket 30 and 60 if none came yet this session; and never more than 400 guests between Legendaries (the average gap is 200). Every new player meets the Pellicano by about their 6th minute |
| Two Rare creatures now | 1 to 2 days: the species pick, per-species texts and actions, seat heights, tests, a Studio test | More variety, but breaks D-010's MVP scope and the scope rule |
| No change until Release | nothing | Most first sessions never see a creature |

**DECIDED (D-039, 2026-12-06):** Andres picked the early Legendary. It is
built and merged (PR #36): the Studio test met the Pellicano at the 53rd
ticket of a brand-new save, 5½ minutes in
([log](../testing/PR-036-early-legendary.md)).

DECISION (PROPOSED, D-038): Replace the Vision's starter roster (all five clash
with existing brainrots) with wave 1: Occhio Occhio Tarsio, Ronf Ronf Bradipo,
Clic Clic Lucciola and Bè Bè Pecorcorn (Rare), Tada Tada Falena and Hop Hop
Scoiattolo (Epic), Muah Muah Stellina (Legendary), all [Release]; the MVP keeps
only the Pellicano.
