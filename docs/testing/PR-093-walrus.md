# PR #93: Glu Glu Tricheco, the walrus with slushie straws, a third Legendary

| | |
| --- | --- |
| PR | [#93](https://github.com/aruizfin/cinetycoon/pull/93) |
| Follows | Andres's card "Yes, use your picks" (2026-12-25 08:55 UTC): "the walrus gets uploaded only if it's good enough to go in the game". Its maker scored the model 7.5/10. His card "Yes, merge all that pass" (08:55 UTC) covers the merge after green CI and a passed Studio test on a test save |
| Code | `claude/walrus-legendary-1798190607`: `Creatures/GluGluTricheco` (new), `Creatures/init`, `Logic/CreatureSpec` (props and cues), `Logic/CreaturePose` (Brrr, BrainFreeze), `CreatureController`, `Systems/GuestNpcs`, `Systems/DevCommands` |
| Decision | D-090. D-010 and D-012 planned one Legendary for the MVP: this is the third, [Release] content built early. No save change. Vision 0.76 |
| Tested | 2026-12-25 by Claude. Lune: locally, and CI on the PR. Studio: Andres's laptop over the Studio tools, 14:46 to 15:07 UTC, one run, store `PlayerData_creatures1` (empty before) |
| Result | Lune **PASS**. Studio **PASS**, 12 of 12, with no code change after it |
| Score | **7/10** |

## Checks in Lune

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The sheet passes every rule: a Legendary, on the floor, 6.88 tall, no wider than a seat and a doorway allow, 74 parts on the stand-in, the model's exact bones | PASS | `tests/Tricheco.spec.luau` |
| 2 | It adds no stars: the rarity is rolled first (1 in 400), and with the same dice the same guests are stars with two Legendaries or three | PASS | same, `tests/SpeciesPick.spec.luau` |
| 3 | 300 new saves with the real luck rules: the first star is always the Pellicano or its golden Mythic; 280 meet the walrus as their second or third star; never the same star twice in a row | PASS | `tests/SpeciesPick.spec.luau` |
| 4 | The timeline: full cups swap for crumpled ones at 0.9 s, the ice cap comes on at 1.2 s, melts at 2.2 s, the cups are full at 2.6 s; only props ever hide | PASS | `tests/Tricheco.spec.luau` |
| 5 | The paws never cross its face: up through the maker's middle key, far out to the side, onto its temples, and back the same way | PASS | `tests/CreaturePose.spec.luau` |
| 6 | Its flippers stay on or above the floor in both gags; it sits on its rump on the cushion | PASS | same, `tests/Tricheco.spec.luau` |
| 7 | Every snack on the menu fits between its slushies, in front of its belly, off the floor | PASS | `tests/Tricheco.spec.luau` |
| 8 | A model with an id missing is refused; with every id at 0 the stand-in shows; `validate` checks props, cues and hidden parts | PASS | same |
| 9 | Its four sounds are its own, and docs/29 lists them | PASS | `tests/Sounds.spec.luau` |
| 10 | Whole suite and checks | PASS | 1,875 passed, 0 failed with main `3fcdb4e` and PR 90 in (main alone: 1,807); StyLua, Selene (stand-in std) and luau-lsp clean |
| 11 | The real model posed offline with the game's own pose numbers: walking and freezing it never goes under the floor, seated it sinks 0.03 studs into the cushion. This found its popcorn stuck halfway into its right cup: fixed before the Studio test | PASS | the uploaded FBX skinned in three.js |

## Studio test

Studio held main `3fcdb4e` byte for byte (141 scripts, listing `307252869`),
handed over by PR 92's thread. A kit put in the nine scripts that this PR and
PR 90 change, from exact text (142 scripts, listing `329152354`, the scripts of
`94cf4a9`). Fresh test store `PlayerData_creatures1`, never `PlayerData_v1`,
in the evening light of PR 91. One watcher on the server timed every served
star and the guests behind it, another on my client its props, bones, words
and sounds.

| # | Check | Result | What I saw |
| --- | --- | --- | --- |
| W1 | A build | PASS | `Mesh`, 11 bones, 17 parts with the body and the full cups in view, 5.022 x 6.880 x 4.589, seat height 1.600; in a line it takes 3.23 in front and 2.02 behind. A build takes 0.39 ms |
| W2 | It walks in | PASS | "LEGENDARY GUEST! Glu Glu Tricheco is arriving! It pays x15."; at 0.21 s "BRRR!" in ice blue over its head, snow, and it shivers. All four meshes welded in place, bones on the sheet's joints, every texture's fetch a Success |
| W3 | The brain freeze, frame by frame | PASS | 193 frames: the cups swap at 0.91 s, the ice cap is on from 1.21 to 2.21 s, the cups are full again at 2.61 s. The paddles swing out to 4.36 studs from the middle and never come nearer than 1.26: they hold its temples and never cross its face |
| W4 | Served by hand at the snack counter | PASS | Four served. Each turned to me (1.00 at 0.3 s, 1 = straight at me), also the one the snack worker served while it still walked up: it got to the counter first. "GLU GLU!" at 0.90 s, its popcorn at 2.82 s, off to its seat at 3.12 s. The guests 4.1 and 6.7 studs behind it stood still until 2.87 s |
| W5 | Its snacks | PASS | Popcorn between the two slushies, in front of its belly (0, 2.40, -2.65), also walking. A second snack stands on the floor under it: seen on a posed copy only, no walrus ordered two |
| W6 | Seated | PASS | Its root is 1.60 over the cushion, its seat height; the cups touch nothing. With the lights down its face, its spots, the straws and both slushies are easy to read |
| W7 | Its four sounds | PASS | All load (2.1, 1.0, 1.4 and 6.3 s long) and start at their moments. Nobody has listened to them yet |
| W8 | A model that can't load | PASS | Tried on copies of the sheet, on the server. The ice cap broken: the blocky walrus after 18.3 s, with one warning that names it. Every id at 0: the blocky one at once, no warning |
| W9 | The blocky walrus's freeze | PASS | The same moments at the same times: the cups swap, the ice cap with its icicles comes on, its eyes squeeze shut |
| T1 | All five stars side by side, and the cost | PASS | They read as one family, each with its own shape. Six walruses in view: 5,606 triangles each as Studio counts them and 5 draw calls each (four meshes); a mixed row of five stars: 4,180 each, 8 draw calls in all. Render time unchanged |
| T2 | Stellina's kiss | PASS | As PR 92 left it: she turns to me (0.12 to 1.00), "MUAH!" at 0.50 s, popcorn on her glove at 1.22 s, off at 1.52 s |
| T3 | The Output | PASS | No error. The only `[Creatures]` lines are W8's and P8's. Roblox's "No asset content representation found" came for three new textures; all three showed |

Pictures (on the project drive, `walrus/screens/studio/`, not in the repo): the
brain freeze at the counter with three people waiting behind it, the whole gag
in one row, seated in the evening and in the dark room, all five stars
together, the blocky one.

## Problems and rough edges

1. The guest behind a served star steps up about 0.25 s before the star walks
   off, for every star (PR 92's timing). Behind a walrus 5 studs wide the two
   overlap for that moment. [Release]
2. Nobody has heard its four sounds yet (Andres, when he plays). They were
   picked by name and length: docs/29, section 3, says how to swap one.
3. It moves with poses in code; the brief's six animations are still to come.
4. It has no favourite genre or snack yet. [Release]
5. Not checked: a phone, 2 players, a real order of two snacks, and a player
   whose textures are still on their way.

## Score

**7/10.** The funniest thing a star does in this game: you serve it and it turns to you, drains both slushies in one slurp, freezes, and holds its head in both paddles while the whole line waits. It reads at a glance, also in a dark room, and in the simulation about half of new players meet it as their second star, around minute 20. Held at 7 because there is still nothing to keep from meeting a star, nobody has heard its four sounds, and it is a third star where the MVP planned one.
**What would raise it:** something to keep from each star (a collection, a signed photo for your wall), guests behind it who laugh, and Andres hearing its sounds: about 8.
