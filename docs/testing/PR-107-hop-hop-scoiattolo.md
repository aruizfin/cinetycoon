# PR #107: Hop Hop Scoiattolo, the flying squirrel, the second Epic guest

| | |
| --- | --- |
| PR | [#107](https://github.com/aruizfin/cinetycoon/pull/107) |
| Follows | Andres's card "Upload and add it" (2026-12-26 01:40 UTC): the squirrel's two meshes and its texture go to the game's group as private assets, and in the game after a Studio test. The merge follows the card "Merge what passes" (10:04 UTC) |
| Code | `claude/project-thread-m0jp3u`: `Creatures/HopHopScoiattolo` (new), `Creatures/init`, `Logic/CreaturePose`, `Logic/CreatureSpec`, `SoundBank`; comments only in `Systems/GuestNpcs` and `Config` |
| Decision | D-096. It shares the fox's 1 guest in 57 and its x5. [Release], built early. No save change. Vision 0.83 |
| Tested | 2026-12-26 by Claude. Lune: locally, and CI on the PR. Studio: Andres's laptop over the Studio tools, two halves: 03:07 to 03:27 UTC on the blocky stand-in, 10:13 to 10:29 UTC on the real model, store `PlayerData_hop1` (empty before) |
| Result | Lune **PASS**. Studio **PASS**, 17 of 17, after a fix to three sounds (`6165c07`), re-checked |
| Score | **6/10** |

## Checks in Lune

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The sheet passes every rule: on the floor, no wider than a seat and a doorway allow, the model's exact bones, the ids all set or all 0 | PASS | `tests/Scoiattolo.spec.luau` |
| 2 | The odds: an Epic is still 1 guest in 57, half of them the fox and half the squirrel, never the same one twice in a row | PASS | `tests/SpeciesPick.spec.luau` (200,000 guests), `tests/Rarity.spec.luau` |
| 3 | The gags, frame by frame: no part jumps, nothing goes under the floor, the popcorn is out only from HOP! to the fall | PASS | `tests/Scoiattolo.spec.luau` |
| 4 | Both posters face a player's camera in the star jump, and HOP! reads the right way round on the front and the back of each | PASS | the same |
| 5 | It fits: 6.93 studs high at the door (the opening is 8), 7.70 in the jump (walls are 10), and between two door posts | PASS | the same, and the finished model outside Roblox, 271 steps |
| 6 | Snacks: upright, in front, clear of its cheeks, belly and legs; its paws rest on the armrests | PASS | the same |
| 7 | Four new sounds, its own, all in docs/29 with their licence | PASS | `tests/Sounds.spec.luau` |
| 8 | A whole visit in an offline copy of the game, with the model and with the stand-in; then 35 gags at random, some cut off half way, four times over | PASS | no errors, nothing left behind |
| 9 | Mistakes planted on purpose in the new code: does a test notice? | PASS | all of them, 26 of 26 |
| 10 | Whole suite and checks | PASS | 2,308 passed, 0 failed on `481a287`, the code Studio ran, with main `b2e2614` (PR #110) in. StyLua, Selene and luau-lsp clean |

## The import

2026-12-26, 10:04 to 10:09 UTC. Andres allowed Studio and full-screen control at
the laptop; each file went in once, with the walrus's settings (the
[squirrel's page](../creatures/SCOIATTOLO-GAMEREADY.md#the-import-2026-12-26) has them).
A read-only script then compared every box, centre and bone with the sheet, and
asked Roblox who owns each asset.

| File | Boxes and bones against the sheet | Asset ids |
| --- | --- | --- |
| `Creature_Scoiattolo_v01.fbx` | the same to 0.01 studs, 11 bones on their pivots | mesh `75548887839163`, texture `107626245667511` |
| `Scoiattolo_Props_v01.fbx` | the same, no bones, on the squirrel's texture | `Popcorn` `119492265451352` |

All three belong to the game's group, are not for sale and not public. The
imported models were then removed from the place (the game loads them by id),
which was not saved or published.

## Studio test

For the second half Studio held main `b2e2614` byte for byte (162 scripts, listing
`3590042568`). A kit put in the seven scripts this PR changes (163 scripts, listing
`1477280715`, the scripts of `481a287`). Test store `PlayerData_hop1`, never
`PlayerData_v1`. Watchers on the server and on the client timed every gag, word,
prop and sound. The first half ran the same steps on the stand-in, with the same
times; where it measured something of its own, the table says so.

| # | Check | Result | What I saw |
| --- | --- | --- | --- |
| M1 | A build of it | PASS | 0.39 ms, 4.857 x 6.319 x 4.267, seat height 0.600, 15 parts, 11 bones. The stand-in: 1.13 ms, 78 parts, 6.312 high, seat height 0.600. The six older creatures build as before |
| M2 | A model that can't load | PASS | A broken squirrel mesh and a broken popcorn: the whole stand-in after 18.3 s each (3 tries), one warning that names it. Every id at 0: the stand-in at once, no warning |
| M3 | The cost | PASS | `/showcase`, `/staff 5`, `/epic 4`, `/guests 20`: 7 creatures in a cinema with 25 guests, 60 fps, scripts and physics 0.57 ms a frame, posing one 0.009 ms. As drawn 2,515 triangles each. On the stand-in, 9 creatures: 60 fps, 0.51 ms |
| S1 | The four sounds and the texture | PASS after a fix | The texture and all four sounds load. Three sounds needed a fix (problem 1). Now each is heard 0.01 to 0.08 s after its moment: the swish and "HOP HOP!" at the door, both bounces, the whistle for half a second, the popping for 1.4 s |
| L1 | Its moments on the stage | PASS | Posters flat and in one piece, HOP! reads left to right on both, from the front and from behind; the word above it; the big eyes keep their shine in the evening light; popcorn beside the face, not over it |
| L2 | Snacks, seated, from behind | PASS | Popcorn, hot dog, soda, wings and nachos stand upright on its paws, clear of the cheeks. Seated, HOP! stays in view between its feet and its arms. From behind, the tail goes through the backrest and shows above it (by design) |
| L3 | Beside the others | PASS | As tall as the fox (6.3 studs), a little under the walrus, well under the Pellicano. They read as one family |
| D1 | It walks in | PASS | Eight times. "HOP HOP!", a puff at each poster and the swish at 0.20 s, bounces at 0.40 and 0.80, two hops (head up to 4.6 studs, twice), the walk never stops (9 to 11 studs/s), feet on the floor |
| N1 | The name tag in the jump | PASS | With PR #109's new tag: its name and EPIC sit over its ears and under the word, go up and down with its head (4.1 to 5.8 studs), 40 studs, not through walls |
| C1 | Served | PASS | Twice by hand and five times by the snack worker, all the same: it turns to me in 0.3 s, "HOP!" at 0.44 s, its head up to 5.8 studs for half a second, 54 bits of popcorn from both cheeks up to 8.2 studs, it lands with a puff at 1.28 s, takes its popcorn at 1.61 s and goes at 1.9 s |
| C2 | The line behind it | PASS | The next guest, 5.5 to 6.2 studs behind, waits until 1.65 to 1.68 s and steps up |
| P1 | Seated | PASS | On the cushion, popcorn in the right paw, no name tag. Beside the fox its free paw meets the fox's on the armrest they share. The ones past 20 people have no Humanoid and keep their look and their popcorn |
| P2 | With the film on | PASS | Easy to read, also in the projector's beam. The showcase's rooms are open to the sky, so not truly dark |
| O1 | The odds, and what it pays | PASS | 200,000 guests rolled with the game's own table: an Epic 1 in 58; a ticket $50 and popcorn $30 with 2x Cash on: x5, as the fox |
| R1 | Fox and squirrel in turns; the fox, the Rares and a star as before | PASS | `/epic 4` four times: always one, then the other. The fox's review and MAH!, the tarsier's and the opossum's gags ran as before; a golden walrus walked in beside it |
| R2 | The Output | PASS | No error or warning from the game in either half. The only `[Creatures]` lines are M2's |
| V1 | What is left behind | PASS | After eight minutes of guests, none of its popcorn or props is left in the world. The first half's save (v20) came in as v21 and got its offline earnings |

![The squirrel in the game: in at the door, served, and in the seats beside the fox](../creatures/img/gameready/Scoiattolo_in_game.jpg)

The other pictures are on the project drive (`rare-epic-creatures/screens-107/`).

## Problems and rough edges

1. Three of its sounds did not fit, found and fixed in this PR (`6165c07`): "Slide
   Whistle 1" slides down for half a second before it goes up, so the jump sounded
   like a fall (it now starts at 0.64 s); "Popping Corn 2" popped three times in
   the 1.2 s we play ("Popping Corn 4" from 6.15 s pops about ten times); the
   swish began with 0.14 s of silence.
2. Nobody has heard its four sounds yet: picked by name, length and description,
   then measured.
3. For the 0.6 s a guest fades in or out, a model made of one mesh looks like glass,
   and the squirrel shows it most: its big tail shines through its face. The fox and
   the walrus do the same. Real guests fade in out on the street; only `/epic` does
   it in the doorway.
4. From below, its two eyebrows look like flat planks.
5. Not checked: a phone, 2 players, Effects on Low.

## Score

**6/10.** The clearest joke of all our guests: you serve it, it ducks, jumps a stud and
a half up with a HOP! poster under each arm, and popcorn flies out of both cheeks. You
get it from across the lobby, and it is the first guest that leaves the ground. With
two Epics taking turns, the next one is a small surprise. Held at 6 because it is one
more of what the fox already does, a new cinema sees it about every 12 minutes, there is
nothing to keep from meeting one, and nobody has heard its sounds.
**What would raise it:** a book to collect them (D-013), guests in line who jump or
laugh along, and Andres hearing its four sounds: about 7.
