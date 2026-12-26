# PR #108: On a phone, a tap moves the seat, and the next one hops into place

| | |
| --- | --- |
| PR | [#108](https://github.com/aruizfin/cinetycoon/pull/108) |
| Follows | Claude's round 5 playtest, finding 1: "on a phone, tapping where the next seat goes does nothing" |
| Tag | [MVP] |
| Code tested | `claude/project-thread-5xrzc4`: `Controllers/GhostTouch` (new), `Controllers/StartAim`, `Controllers/BuildController`, `Controllers/BuildCamera`, `Logic/StartSpot`, `Logic/BuildView` |
| Decision | None. No save change, no new remote, no price or rule: the server checks every placement as before |
| Tested | 2026-12-26, by Claude: the test suite in Lune, the whole game on a stand-in for Roblox, played by touch on five screen sizes, and Studio on main `42d1bcb` plus this PR (161 scripts, listing `3356582059`, the new test store `PlayerData_tap108`) with Studio's phone simulator |
| Result | **PASS**, 21 of 21. Not tried on a real phone |
| Score | **6/10**: every phone player places seats in their first minutes, and filling a room now takes 12 presses of one button instead of 12 careful drags; it takes a snag away, it isn't a reason to come back |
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
| 13 | Studio, a simulated iPhone 7 (667 x 375): PLACE 12 times, from a new cinema | PASS | 12 seats in the first and second row, all facing the screen, money down $600. The room is then full (24): the ghost stays, PLACE goes grey, and one more press says "Each screen seats 24. Add a screen for more seats." |
| 14 | There: taps 18, 22 and 30 pixels from the ghost's middle | PASS | Three taps, three moves, to within a square of the finger. The camera stays |
| 15 | There: a drag of 80 pixels from the ghost, and one from the floor | PASS | The first takes the ghost along (10 squares), the camera stays. The second pans, the ghost keeps its square |
| 16 | There: PLACE while the ghost is hidden under CANCEL | PASS | The camera glides so the next seat is in view. With the ghost in view it doesn't move |
| 17 | There: LINE, a line of 4, PLACE 4 | PASS | 4 seats, and the ghost hops on from the line's end |
| 18 | There: MOVE on the screen, a tap on its picture, then one on the floor | PASS | The first leaves it, the second moves it |
| 19 | A simulated small Android phone (Galaxy A06): PLACE 3 times, one tap | PASS | 3 seats, the tap moves the ghost |
| 20 | A computer: PLACE with the mouse twice, a click on the floor with room left | PASS | The button hops both times, the click places a seat under the mouse and the ghost stays with the mouse |
| 21 | How long a hop takes, and Output | PASS | The slowest frame after a hop is 19 ms (17 ms without one). No warning, no error |

## Problems and rough edges

- **Not tried on a real phone.** That is for the phone hour.
- A quick double tap on PLACE now buys two seats, where the second press used
  to be refused. UNDO gives the money back.
- When the last seat fills the room, the line still says "Seat placed!" under
  the red ghost. The reason comes with the next press on PLACE.
- Only seats hop. Ropes, plants and lamps stay where you put them; LINE is
  there for a row of those.
