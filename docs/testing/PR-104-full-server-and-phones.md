# PR #104: Nobody stays without a cinema on a full server, and phones get the right buttons

| | |
| --- | --- |
| PR | [#104](https://github.com/aruizfin/cinetycoon/pull/104) |
| Follows | Claude's round 5 playtest, offline part (a player without a cinema), and the list of what is left before the first beta (docs/17 sections 5 and 7) |
| Tag | [MVP] |
| Code tested | `claude/project-thread-5xrzc4`: `Systems/Plots`, `Systems/PlayerData`, `Systems/IslandGreybox`, `Controllers/BuildController` |
| Decision | None. No save change (v20), no new remote, no price or rule |
| Tested | 2026-12-26, by Claude: the test suite in Lune, several players at once on a stand-in for Roblox, and Studio on main `4879c12` plus PR #102 and this PR (156 scripts, listing `1598067101`, the new test store `PlayerData_full1`). Main then got PR #99 (new guests), which touches none of these four scripts; the suite ran again with it |
| Result | **PASS**, 12 of 12. Not tried on a real phone |
| Score | **4/10**: a player without a cinema leaves for good, but it is rare; nobody comes back because of these fixes |
| Expected score (before the test) | 4/10: a player without a cinema leaves for good, but it is rare; nobody comes back because of these fixes |

## The fixes

| Problem | Before | Now |
| --- | --- | --- |
| One player too many for a moment (Roblox fills a place while somebody is still leaving) | No cinema for the whole visit | `Plots.release` gives the freed cinema to the first player without one |
| Leaving and coming back twice within seconds | The two visits waited for each other: 31.6 s | 3.4 s: a visit that has left again stops waiting |
| A phone that reports a mouse it doesn't have | Build mode hid LINE and said "click" | Also asks `UserInputService.PreferredInput` |
| The place's own DepthOfField | On or off as the place was saved | `IslandGreybox` turns it off |

A rule for every system: a `Plots.onReleased` callback clears the plot
**without waiting**. The next owner can get it the moment every callback has
run. All callbacks were read for this PR, and all of them do.

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | A freed cinema goes to the first player still waiting, and only one of them | PASS | `tests/PlotOwners.spec.luau`, 4 tests |
| 2 | A player who has left again doesn't hold up their own next visit | PASS | `tests/PlayerData.spec.luau`; with check 1, 4 of these 5 tests fail on the old code |
| 3 | A grown cinema that had to wait is the same as one that didn't | PASS | Offline: the same 166 items, staff, stars, land and goals, and the same tickets a minute for 4 minutes |
| 4 | A busy server with saves that fail, 3 runs | PASS | Offline: 0 wrong cinemas, 0 lost saves |
| 5 | Whole suite and checks | PASS | 2,232 passed, 0 failed on main `63a9084` plus this PR; StyLua, Selene, luau-lsp strict on both solvers clean |
| 6 | Studio, two players and one cinema: player 2 waits, player 1 leaves | PASS | Player 2 had the cinema 0.00 s after it was free, with 57 of 57 of their own things and none of player 1's, their own name on the sign, 4 studs from its start |
| 7 | The same: guests come | PASS | In line at player 2's counter. 0 checks wrong in the whole run |
| 8 | Studio: DepthOfField switched on by hand, then Play | PASS | Off once the game runs; Bloom, SunRays and the colours on; no warning or error |
| 9 | Studio, a computer: build mode's hints | PASS | "click" |
| 10 | Studio, a simulated iPhone 7 and Samsung A06 | PASS | Roblox says Touch; "tap"; the LINE button is there |
| 11 | Studio, a simulated iPad 6 | PASS | The same |
| 12 | Studio, a simulated handheld with touch, a mouse and a gamepad | PASS | Roblox says Gamepad, so it isn't taken for a phone |

## Problems and rough edges

- **No phone that reports a mouse was tried.** Studio can't simulate one. That
  `PreferredInput` says Touch there comes from Roblox's documentation.
- That a computer shows no LINE button was not looked at in Studio this time.
  The hints and the button ask the same function.
- Max Players must still be 6 (Andres, 1 minute). This fix is for the moment
  between two players. With 7 or more allowed, a player still waits in the
  street until somebody leaves.
- In Studio "no free plot for ... set max players to 6" shows while a player
  waits. That is meant.
