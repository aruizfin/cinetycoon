# PR #112: A star's label says its name, not only LEGENDARY

| | |
| --- | --- |
| PR | [#112](https://github.com/aruizfin/cinetycoon/pull/112) |
| Follows | Andres's playtest of the beta, 2026-12-27: "I don't know why I can't see his name, but he seems like una foca." It was Glu Glu Tricheco, the walrus |
| Tag | [MVP] |
| Code tested | `claude/project-thread-q7ntrx`: `Systems/GuestNpcs`, `Controllers/SnackBubbleController` |
| Decision | None. No save change, no new remote, no price or rule |
| Tested | 2026-12-27, by Claude: the test suite in Lune, and the label drawn with the game's font at phone and PC size. **Not in Studio yet** |
| Result | Waiting for its Studio check |
| Expected score | **4/10**, written down before the Studio test: you can tell who the star is, which anything you do with a star later needs, but it gives you nothing to do or keep |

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
| 1 | The label's text size with the game's font | PASS | "Muah Muah Stellina", the longest: 22 pixels tall. "Glu Glu Tricheco": 27. LEGENDARY: 27 (30 before) |
| 2 | How much of an iPhone 7 (667 x 375) it takes | PASS | 220 pixels, 33% of the width (27% before), 15% of the height (11% before) |
| 3 | Whole suite and checks | PASS | 2,316 passed, 0 failed (4 new); StyLua, Selene, luau-lsp strict on both solvers clean |
| 4 | Studio: all three Legendaries and both Mythics, from 10, 40 and 100 studs | To do | |
| 5 | Studio: a star at the snack bar with an order, near and far | To do | |
| 6 | Studio: a star that gives up on its snack (`/staff 0`, wait 30 s), near and far | To do | |
| 7 | Studio: build mode's normal view, and a star in its seat with the film on | To do | |
| 8 | Studio: the same on the iPhone 7 simulator | To do | |
| 9 | Output | To do | |

For the pictures, set the label's `AlwaysOnTop` to false on the client for one
capture (it is then drawn in the world, at the same place and size) and put it
back.
