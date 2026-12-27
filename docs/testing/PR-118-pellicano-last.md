# PR #118: Glu Glu first, Stellina second, and the Pellicano once your cinema has 3 stars

| | |
| --- | --- |
| PR | [#118](https://github.com/aruizfin/cinetycoon/pull/118) |
| Follows | Andres's playtest of the beta, 2026-12-27: "Chuck Pelican, the best one, has already came into my cinema", and how the game should start instead: "a legendary guest arriving, but not the main one that you have statues at the middle of the city". The walrus walked in while Andres was placing walls |
| Tag | [MVP] |
| Code tested | `pellicano-last` at 8ddde63 on top of PR #112 (170 scripts). Three later things were checked outside Studio: `/resetdata`, the join with the early game (PR #116), and who takes a waiting star's place |
| Decision | D-103, first part (DECIDED by Andres's card, 2026-12-27 10:08 UTC). Changes D-081's first rule and what D-024 and D-039 gave a new player. No save change, no price or rate |
| Tested | 2026-12-27, by Claude: the test suite, the whole game played outside Studio, then Studio on a new test cinema (store `PlayerData_pell1`), desktop view and the iPhone 7 simulator |
| Result | **PASS**, 10 of 10 |
| Score | **7/10** (expected 7): the star on the plaza is now something you earn, and everything on the way there says so; but once he comes there is still nothing to do with him |

## What changed

| | Before | Now |
| --- | --- | --- |
| A new cinema's first Legendary | Always Ciak Ciak Pellicano, about minute 8 to 10 (D-100) | Glu Glu Tricheco, at the same time |
| The second | Whoever luck picks | Muah Muah Stellina, about minute 23, as before |
| Ciak Ciak Pellicano | The gift every new player got | Visits a cinema with 3 cinema stars; the third star brings him |
| Who tells you | Nobody | The banner of each cinema star, the CINEMA STARS card, a PELLICANO tag on the goal, the plaque of his statue |
| A star while you build | Walks in behind the building grid | Waits outside, 2 minutes at most; a bell and a notice name the button that lets it in |
| Two big banners | Could land on each other | Each has 20 seconds |

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The game as it stands in Studio | PASS | 24 of 24 changed scripts right, 170 in all; a new cinema of 61 things loads its v21 save, no errors |
| 2 | The statue's plaque in a new cinema | PASS | "YOUR CINEMA" with three faint stars; he is away |
| 3 | A star comes while you build | PASS | It is rolled at 107.5 s, the notice "LEGENDARY guest outside! Press DONE to let them in." comes at 107.8 with a bell, nobody walks in until DONE at about 156 s, and Glu Glu's banner is up 3 seconds later |
| 4 | The second star | PASS | Muah Muah Stellina, 1.3 s after its ticket |
| 5 | The first two cinema stars | PASS | "Sales +5%. Earn 3 stars and Ciak Ciak Pellicano visits!", then "Sales +10%. One more star and Ciak Ciak Pellicano visits!" |
| 6 | iPhone 7: the goal and the card | PASS | The PELLICANO tag is 78 x 15 and fits; so does every line of the CINEMA STARS card |
| 7 | The third star, earned in build mode | PASS | The notice "Ciak Ciak Pellicano is on the way! Press DONE.", the plaque says ON THE WAY TO YOU!; after DONE "3-STAR CINEMA!", and 20 seconds later "Ciak Ciak Pellicano came for your 3 stars! It pays x15." |
| 8 | Once he came | PASS | The plaque says A FAN OF YOUR CINEMA, no tag is left |
| 9 | Leave and come back, start over | PASS | He still visits; after `/resetdata` he is away again |
| 10 | Output | PASS | No error of ours |
| 11 | Whole suite and checks | PASS | 2,474 passed, 0 failed (63 new) on the joined code; StyLua, Selene and luau-lsp clean |
| 12 | The whole game outside Studio | PASS | Joined with the early game, a bot plays all 57 goals with a mouse and on a phone, 0 wrong; the Pellicano's own script (20 checks: a full line, a builder who never stops, a star sold and bought again, his Mythic) passes |

`/resetdata` started a new cinema without starting the stars over: Glu Glu
didn't come first again. Fixed after Studio (d6ef028) and checked outside it.

Found while joining it with the early game (PR #116): while a star waits
outside, somebody without a banner comes in its place, and that could be an
Epic before the first Legendary (about 1 new cinema in 57). Those come once
it has left (D-100), so that roll follows the same rule now (f9caa10).

Seen and left alone: once the goal "Earn 3 cinema stars" is done, a session
starts with any of the three. That is on purpose: the order is for new players.

Still to do: a last look in Studio at this and the early game together, with
the star photos.

Pictures: `/mnt/project-files/star-ideas/pellicano-last/studio/`, 01 to 11.
