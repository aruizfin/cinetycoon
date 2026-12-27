# PR #112: A star's label says its name, not only LEGENDARY

| | |
| --- | --- |
| PR | [#112](https://github.com/aruizfin/cinetycoon/pull/112) |
| Follows | Andres's playtest of the beta, 2026-12-27: "I don't know why I can't see his name, but he seems like una foca." It was Glu Glu Tricheco, the walrus |
| Tag | [MVP] |
| Code tested | `claude/project-thread-q7ntrx`: `Systems/GuestNpcs`, `Controllers/SnackBubbleController` |
| Decision | None. No save change, no new remote, no price or rule |
| Tested | 2026-12-27, by Claude: the test suite in Lune, then in Studio on a copy of a finished test cinema (store `PlayerData_star112`), with the desktop view and the iPhone 7 simulator |
| Result | **PASS**, 9 of 9. Studio found one mistake, the angry face hung over the label up close; fixed and checked again |
| Score | **4/10** (expected 4): you can tell who the star is, which anything you do with a star later needs, but it gives you nothing to do or keep. A fix like this can't reach 7 by itself: what a star is FOR is the next question (D-103) |

## What changed

| | Before | Now |
| --- | --- | --- |
| The label over a Legendary or a Mythic | LEGENDARY, 180 x 40 pixels | Its name in white, LEGENDARY in gold under it (MYTHIC in its rainbow), 220 x 56 pixels of text. It grows upward: LEGENDARY still ends 20 pixels under the label's middle |
| The order bubble over a star | 6 pixels over the label, by a number copied from it | 6 pixels over the label, whatever its height |
| The angry face of a star that gave up on its snack | Placed in studs: from 40 studs half of it was behind the label | On the label's top edge at any distance |

Why nobody saw it before: Studio's screen capture leaves out labels drawn on
top (`AlwaysOnTop`), so no test picture ever showed a star's label. Rare and
Epic guests got their names in PR #99; a star's label was left as it was.

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The text's size, read in Studio | PASS | All five names fit on one line, 28 to 29 pixels tall: "Glu Glu Tricheco" 188 wide, "Ciak Ciak Pellicano" 215, "Muah Muah Stellina" 218, "Golden Pellicano" 192, "Diamond Stellina" 193. LEGENDARY is 27 tall (30 before), MYTHIC 27 in its rainbow |
| 2 | How much of an iPhone 7 (667 x 375) it takes | PASS | 220 pixels, 33% of the width (27% before), 15% of the height (11% before) |
| 3 | Whole suite and checks | PASS | 2,316 passed, 0 failed (4 new); StyLua, Selene, luau-lsp strict on both solvers clean |
| 4 | Studio: all three Legendaries and both Mythics | PASS | From 15 to 103 studs: same size on the screen, never cut |
| 5 | Studio: a star with an order at the snack bar | PASS | Walrus, popcorn: the bubble stands 6 pixels over the label from 13 studs and from build mode's 70 |
| 6 | Studio: a star that gives up on its snack (`/staff 0`, 30 s) | PASS after a fix | Up close the face hung about 60 pixels over the label (it is smaller than the 2.4 studs it was centred in). It now stands on the label: walrus from 14 studs, Stellina from 41 |
| 7 | Studio: build mode's normal view, and a star in its seat with the film on | PASS | Both names easy to read. From right behind a seated star the label covers a part of the picture, as LEGENDARY did before |
| 8 | Studio: iPhone 7 simulator | PASS | Order, angry face near and far, walking to its seat, in its seat |
| 9 | Output | PASS | No error or warning in two sessions |

Seen and left alone: five stars called at once by the dev command pile their
labels up. In play they come one at a time (1 guest in 400).

For the pictures, set the label's `AlwaysOnTop` to false on the client for one
capture (it is then drawn in the world, at the same place and size) and put it
back.
