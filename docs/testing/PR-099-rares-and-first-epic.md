# PR #99: the fox, the tarsier and the opossum, the first Epic and the first two Rares

| | |
| --- | --- |
| PR | [#99](https://github.com/aruizfin/cinetycoon/pull/99) |
| Follows | Andres's card "Upload all three" (2026-12-25 20:38 UTC): the three models go to the game's group as private assets, and in the game after a Studio test. The merge has its own card |
| Code | `claude/project-thread-m0jp3u`: `Creatures/OcchioOcchioTarsio`, `Creatures/BuBuOpossum`, `Creatures/MahMahVolpe`, `CreatureFx` (new), `Creatures/init`, `Logic/CreatureSpec`, `Logic/CreaturePose`, `CreatureController`, `ServiceFxController`, `AudienceController`, `Systems/GuestNpcs`, `Systems/DevCommands`, `Config` |
| Decision | D-094. It turns Rare and Epic on at half of D-045's odds. [Release], built early. No save change. Vision 0.80 |
| Tested | 2026-12-26 by Claude. Lune: locally, and CI on the PR. Studio: Andres's laptop over the Studio tools, 00:22 to 01:05 UTC, two plays, store `PlayerData_rares1` (empty before) |
| Result | Lune **PASS**. Studio **PASS**, 19 of 19, after three small fixes (`19dba4e`), re-checked |
| Score | **7/10** |

## Checks in Lune

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Each sheet passes every rule: on the floor, no wider than a seat and a doorway allow, the model's exact bones, the ids all set or all 0 | PASS | `tests/Tarsio.spec.luau`, `tests/Opossum.spec.luau`, `tests/Volpe.spec.luau` |
| 2 | The odds: 1 guest in 18 is a Rare, 1 in 57 an Epic; Legendary 1 in 400 and Mythic 1 in 4,000 as before; the average guest pays x1.17 | PASS | `tests/Rarity.spec.luau` |
| 3 | The two Rares take turns; a new save's first star is still the Pellicano, on time, whatever Rares came before it | PASS | `tests/SpeciesPick.spec.luau` |
| 4 | The gags, frame by frame: no part jumps, nothing goes under the floor or through its own body, every prop and face is back at the end | PASS | the three creatures' specs, `tests/CreaturePose.spec.luau` |
| 5 | The notepad: in the paw, on the floor face up beside its foot, back in the paw; where the model has it | PASS | `tests/Volpe.spec.luau` |
| 6 | Snacks: upright on raised paws, clear of the face, belly and legs; the opossum isn't drawn with a second popcorn box | PASS | the three creatures' specs |
| 7 | A full room: a Rare or an Epic is its own seated figure; stand-ins at the counters are the same creature | PASS | `tests/CreatureGuests.spec.luau` |
| 8 | Ten new sounds, each creature's its own, all in docs/29 with their licence | PASS | `tests/Sounds.spec.luau` |
| 9 | The older creatures move exactly as before | PASS | renders before and after are the same, pixel for pixel |
| 10 | Whole suite and checks | PASS | 2,183 passed, 0 failed on `19dba4e`, the code Studio ran; 2,220 with main `4879c12` (PR #103) in. StyLua, Selene and luau-lsp clean |
| 11 | The real models posed offline with the game's own pose numbers: every gag, walking, sitting, carrying | PASS | the FBX files skinned in three.js; the picture in the PR |

## The import

2026-12-25, 23:19 to 23:30 UTC. Andres allowed Studio and full-screen control
at the laptop; each file went in once, with the walrus's settings (the
[tarsier's page](../creatures/TARSIO-GAMEREADY.md#the-import-2026-12-25) has them).
A read-only script then compared every box, centre and bone with the three
sheets, and asked Roblox who owns each asset.

| File | Boxes and bones against the sheet | Asset ids |
| --- | --- | --- |
| `Creature_Tarsio_v02.fbx` | the same to 0.01 studs, 12 bones on their pivots | mesh `105681672940590`, texture `139264187746265` |
| `Creature_Opossum_v02.fbx` | the same, 11 bones | mesh `90741404977313`, texture `83118583386959` |
| `Creature_Volpe_v01.fbx` | the same, 11 bones | mesh `120499883457615`, texture `95428480580655` |
| `Volpe_Props_v01.fbx` | the same, three props without bones, on the fox's texture | `Notepad` `109153809210516`, `Loved` `71099296558675`, `Hanky` `100571161141627` |
| `Opossum_Dead_Atlas_v02.png` | | image `71975026299616` |

All ten belong to the game's group, are not for sale and not public. The
imported models were then removed from the place (the game loads them by id),
which was not saved or published.

## Studio test

Studio held main `1e19a57` byte for byte (153 scripts, listing `1745564932`). A kit
put in the 18 scripts this PR changes (157 scripts, listing `425308055`, the
scripts of `f5e0a9c`), and later the two of `19dba4e` (listing `4108487992`).
PR #103 was merged after this test. The two share one script, `BoxOffice`, where
this PR changes only comments; both together ran in the unit tests, not in Studio.
Fresh test store `PlayerData_rares1`, never `PlayerData_v1`. Watchers on the
server and on the client timed every gag, word, prop and sound.

| # | Check | Result | What I saw |
| --- | --- | --- | --- |
| M1 | A build of each | PASS | Tarsier 0.36 ms, 3.024 x 5.390 x 3.591, seat height 0.593, 15 parts, 12 bones. Opossum 0.36 ms, 2.363 x 4.365 x 5.003, 1.033, 14 parts, 11 bones, its second face right. Fox 0.42 ms, 3.323 x 6.290 x 4.413, 0.676, 17 parts, 11 bones. The older stars build as before |
| M2 | A model that can't load | PASS | A broken tarsier mesh and a broken hanky: the blocky stand-in after 18.2 and 18.3 s (3 tries), one warning that names it. Every id at 0: the stand-in at once, no warning |
| M3 | The cost | PASS | `/showcase`, `/staff 5`, `/rare 6`, `/epic 3`, `/guests 20`: 17 creatures in view, scripts and physics 0.62 ms, 58 fps; another room, 15 creatures, 0.58 ms, 60 fps. Posing one: 0.007 to 0.011 ms. Triangles each, as drawn: tarsier 2,344, opossum 2,219, fox 2,945; draw calls for six copies 10.4, 6.1, 12.9 |
| S1 | The ten sounds and eight textures | PASS | All load. Two began late, because the recordings start with silence: the opossum's thud 0.12 s, "MAH!" 0.19 s. Fixed; now heard 0.01 to 0.04 s after their moment. Loudness peaks: boink 179 and 92, squeaks 104 and 131, thud 191, "HMM" 24, "MAH" 55, scribble 27, slap 206, sniff 46: the fox's voice is the softest |
| L1 | The tarsier's moments | PASS | Glasses 1.5 to 1.7 studs off its face on two springs about 2 studs long |
| L2 | The opossum's | PASS after a fix | "BU!" hung from its head, so it fell to the floor with it. It hangs over the body now and stays up |
| L3 | The fox's | PASS after a fix | Its five stars flew off in one clump. They open like a fan now, each one readable |
| L4 | Beside the stars: sizes, snacks, from behind, seated and munching | PASS | They read as one family. Lower jaws open when they munch (`habits.munch`) |
| D1 | The tarsier walks in | PASS | The gag starts in the doorway while it walks on at 9 to 10 studs/s; its glasses hop 0.4 then 0.2 studs; bonk on time |
| D2 | The opossum walks in | PASS | The same, a glance over each shoulder, squeak on time |
| D3 | The fox walks in | PASS | "HMM..." and the scribble at 0.45 s, five stars from 0.47 to 0.72 s |
| C1 | The tarsier served by hand | PASS | Turned to me (1.00) at 0.3 s; "OCCHIO!" and the springs at 0.13 s; glasses back at 0.86; popcorn on its hand 0.96; off at 1.27 |
| C2 | The opossum served by hand | PASS | "BU!" 0.10; X eyes 0.39 to 1.20; on its back 0.4 to 1.2; 27 popcorn bits up to 5.8 studs, then on the floor; ghost from 0.55, 2.6 studs over its mouth; no second popcorn box drawn; off at 1.70 |
| C3 | The fox served by hand | PASS | "MAH!" 0.20; notepad on the floor 0.8 to 2.1; big wet eyes and hanky 1.20 to 1.92; five stars 1.22 to 1.45; popcorn 2.51; off at 2.80. The next guest steps up at 2.55 to 2.61 (1.03 behind a tarsier, 1.69 behind an opossum) |
| P1 | Seated | PASS | Right on the cushion, snacks in hand, tails clear of the backrests, no name tag. The ones past 20 people have no Humanoid and keep their snacks |
| P2 | With the film on | PASS | All three stay easy to read (the starter room is open to the sky, so not truly dark) |
| O1 | The odds, and the coins of a sale | PASS | 400,000 guests: Rare 1 in 18.0, Epic 1 in 56.8, Legendary 1 in 384, Mythic 1 in 3,883; x2, x5, x15, x50. A Rare's sale throws 6 coins, an Epic's 15, a Legendary's 24; only the Legendary's plays the fanfare |
| R1 | The stars' own shows | PASS | Stellina, walrus and Pellicano: words, times, volume and carpet as before; Stellina's word and five hearts again after the fix |
| R2 | The Output | PASS | No error. The only `[Creatures]` lines are M2's |

Real guests from the street: nine came during the second run (four tarsiers, three
opossums, two foxes). Each did its gag at the door 4.7 to 5.1 s after it appeared,
fully drawn.

![The three in the game: at the door, being served, and in their seats](../creatures/img/gameready/Rares_and_fox_in_game.jpg)

The other pictures are on the project drive (`rare-epic-creatures/screens/`).

## Problems and rough edges

1. Fixed during the test, in `19dba4e`: "BU!" fell with the opossum's head, two
   sounds began late, the fox's stars clumped.
2. `/rare` and `/epic` put a guest right in the doorway, where it is still fading in
   when its gag starts, and a half-faded model shows its inside (the tarsier's
   glasses look inside out for 0.3 s). Only the test commands do this.
3. Three creatures repeat soon: with 48 seats, two Rares a minute walk in. More
   species would help most ([Release]).
4. Nobody has heard the ten sounds yet; the fox's voice may be too soft.
5. The next guest steps up 0.2 s before the served one walks off, as with the stars.
6. Not checked: a phone, 2 players, Effects on Low, textures still on their way, and
   the triangles of a full 96-seat cinema (docs/15's 184k is worked out from the
   measured creatures).

## Score

**7/10.** Every couple of minutes, from the first minute on, something funny walks into
your own line, and you find it by looking at your guests, not at a banner: glasses that
jump at you, an opossum that plays dead, a critic that cries in secret. Held at 7
because there are only three, so a busy cinema repeats them soon, there is nothing to
keep from meeting one, and nobody has heard their sounds.
**What would raise it:** more of the Rares already drawn, a book to collect them
(D-013), and Andres hearing them: about 8.
