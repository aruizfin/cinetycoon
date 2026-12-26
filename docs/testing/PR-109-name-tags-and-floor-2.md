# PR #109: Special guests' names stop piling up, and the Floor 2 goal opens on something you can buy

| | |
| --- | --- |
| PR | [#109](https://github.com/aruizfin/cinetycoon/pull/109) |
| Follows | Claude's round 5 playtest, findings 3 and 6 |
| Tag | [Release] |
| Code tested | `claude/project-thread-5xrzc4`: `Systems/GuestNpcs`, `Controllers/SnackBubbleController`, `Controllers/BuildController` |
| Decision | None. No save change, no new remote, no price or rule |
| Tested | 2026-12-26, by Claude: the test suite in Lune, the goal on a stand-in for Roblox, and Studio on main `42d1bcb` plus PR #108 and this PR (161 scripts, listing `418090940`, the test store `PlayerData_tap108`), a simulated iPhone 7. Main then got PR #106 (staff goals), which touches none of these three scripts; the suite ran again with it |
| Result | **PASS**, 9 of 9. Not tried on a real phone |
| Score | **4/10**: the names of the special guests are readable now and no longer cover the film or build mode, which matters most in a busy cinema; it is polish, nobody stays or comes back for it |
| Expected score | **4/10**, written down before the Studio test: it tidies what you see in a busy cinema, it adds nothing to do |

## What changed

| | Before | Now |
| --- | --- | --- |
| A Rare's or an Epic's name tag | 170 x 36 pixels at any distance up to 60 studs | 6 x 1.3 studs, so it shrinks with distance; never more than 170 x 36 pixels; gone past 40 studs, like the staff's |
| The angry face of a guest who gives up | 56 pixels at any distance, on top of the name | 2.4 studs wide, never more than 56 pixels, and above the name |
| The snack bubble over such a guest | A gap in pixels over the tag | A gap in studs, so it stays right over the tag |
| "Put 10 things on Floor 2" | Opens build mode on Seating, where every card says FULL by then | Opens on Decor |

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Two Rares and an Epic in the line, from 30 studs, before and after | PASS | Before: "Occhio Occhio Tarsio", "Mah Mah Volpe" and "Bu Bu Opossum" lie over each other. After: three small names, each on its own |
| 2 | The same from 11 studs | PASS | The names read as well as before. Two guests right behind each other can still touch names |
| 3 | Build mode's normal view with the same guests | PASS | Before: two names across the lobby. After: none |
| 4 | A fox at the snack bar with an order | PASS | The popcorn bubble sits just over "Mah Mah Volpe" |
| 5 | An angry guest, and an angry fox | PASS | The face is a little wider than a head. The first try put it on the fox's name, as the old code did; it now sits above it, near and far |
| 6 | Goal 41 on the four-screen showcase, tap the chip | PASS | Floor 2, the Decor tab, no card says FULL. Before, offline: 18 seat cards, all FULL |
| 7 | A Palm Plant placed there | PASS | The goal goes from 4/10 to 5/10 |
| 8 | Output | PASS | No warning, no error |
| 9 | Whole suite and checks, with PR #106 in main | PASS | 2,255 passed, 0 failed (2 new); StyLua, Selene, luau-lsp strict on both solvers clean |

## Problems and rough edges

- **Not tried on a real phone.** From 30 studs the names are small there; walk
  closer to read them.
- Stars (Legendary and Mythic) keep their big label at any distance. They are
  meant to be seen from the street.
- The goal chip counts a new thing only after DONE: it stays away while you
  build, as before.
