# PR #108: On a phone, a tap moves the seat, and the next one hops into place

| | |
| --- | --- |
| PR | [#108](https://github.com/aruizfin/cinetycoon/pull/108) |
| Follows | Claude's round 5 playtest, finding 1: "on a phone, tapping where the next seat goes does nothing" |
| Tag | [MVP] |
| Code tested | `claude/project-thread-5xrzc4`: `Controllers/GhostTouch` (new), `Controllers/StartAim`, `Controllers/BuildController`, `Controllers/BuildCamera`, `Logic/StartSpot`, `Logic/BuildView` |
| Decision | None. No save change, no new remote, no price or rule: the server checks every placement as before |
| Tested | 2026-12-26, by Claude: the test suite in Lune, and the whole game on a stand-in for Roblox, played by touch on five screen sizes. **Studio: still to do** |
| Result | Offline **PASS**. Studio open |
| Score | After the Studio test |
| Expected score | **6/10**, written down before the Studio test: every phone player places seats in their first minutes, and the most natural way to do it did nothing. It takes a snag away; it isn't a new reason to play |

## What changed

| | Before | Now |
| --- | --- | --- |
| A short tap within 48 pixels of the ghost | Counted as holding it: nothing | The ghost goes there |
| PLACE on a seat | The ghost stays on the seat just placed, red | It hops beside it, else to the next row, else to the next screen with room |
| Aisles | Up to the player | The hop never closes the way to a seat, a stair or a counter's line |

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Offline, a new cinema on a phone (844 x 390), PLACE 12 times | PASS | 12 seats, all accepted by the server. On the old code: 1 seat, then 11 presses that do nothing |
| 2 | Taps 18, 22, 32 and 42 pixels from the ghost's middle | PASS | The ghost goes to the square tapped each time. On the old code: none of them moves it |
| 3 | A drag that starts on the ghost, 80 pixels | PASS | The ghost moves by the same squares as before, the camera stays |
| 4 | A finger resting 0.6 s near the ghost | PASS | Nothing moves, as before |
| 5 | A drag from 120 pixels away | PASS | Pans the camera, as before |
| 6 | The same on 568 x 320, 667 x 375, 932 x 430 and 1180 x 820 | PASS | The same results |
| 7 | MOVE on a screen: a tap up on its picture, then one on the floor before it | PASS | The first leaves it, the second moves it |
| 8 | LINE by finger | PASS | Draws and places as before |
| 9 | A computer: PLACE with the mouse, then clicks on the floor | PASS | The button hops, a click places where the mouse is and doesn't hop |
| 10 | The room full (24 guests) | PASS | The ghost stays; the line above the bar says "Each screen seats 24. Add a screen for more seats." |
| 11 | Aisles, in the starter cinema and the four-screen showcase | PASS | `tests/StartAim.spec.luau`. With the rule switched off the test fails: a row shuts 4 seats off |
| 12 | Whole suite and checks | PASS | 2,248 passed, 0 failed (16 new); StyLua, Selene, luau-lsp strict on both solvers clean. Trial merges with PR #106 and PR #107: no conflicts, 2,253 and 2,284 passed |
| 13 | Studio, a simulated small phone: checks 1 to 5 by touch, with a picture | To do | |
| 14 | Studio: the camera follows when the next seat is off the screen or under a button | To do | Offline there is no layout, so buttons have no size there |
| 15 | Studio, a computer: check 9 | To do | |
| 16 | Studio: how long a hop takes, and no warnings or errors | To do | |

## Problems and rough edges

- **Not tried on a real phone.** That is for the phone hour.
- A quick double tap on PLACE now buys two seats, where the second press used
  to be refused. UNDO gives the money back.
- Only seats hop. Ropes, plants and lamps stay where you put them; LINE is
  there for a row of those.
