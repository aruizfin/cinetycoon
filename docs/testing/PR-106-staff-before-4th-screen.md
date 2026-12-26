# PR #106: Train the staff before the 4th screen

| | |
| --- | --- |
| PR | [#106](https://github.com/aruizfin/cinetycoon/pull/106) |
| Follows | The offline results of playtest round 5 (2026-12-26), part 2, and Andres's card "Train staff first" (2026-12-26 01:19 UTC) |
| Tag | [Release]: from the 3rd screen on, after about an hour of play |
| Decision | D-097 (DECIDED). It changes the goal order of D-093 and moves D-095's goal |
| Save | v21, a version bump only |
| Code tested | Not in Studio yet |
| Tested | Offline 2026-12-26: unit tests, the economy simulation, and the game's own server and client code outside Studio |
| Result | Offline: PASS, 8 of 8. Studio: waiting for its turn |
| Score | Not scored yet |
| Expected score (before the test) | 5/10: the biggest purchase in the game earns money the day it is made; but only players past the first hour meet it, and it is an order of goals, not a new thing to do |

## What was wrong

With nobody helping, the 4th screen ($86,274 with its land) earned nothing.
The chip asked for it with the Cashier at Lv 5 and the Cleaner at Lv 6: the
staff was the limit, not the seats.

| # | The late goals before | Now |
| --- | --- | --- |
| 33 | All 3 staff to Lv 5 | All 3 staff to Lv 5 |
| 34 | 12 land tiles | **Cashier to Lv 8**, +$1,500 (new) |
| 35 | Land for a 4th screen | **Cleaner to Lv 8**, +$1,500 (was goal 38) |
| 36 | The 4th screen | 12 land tiles |
| 37 | 96 seats | **Cashier to Lv 9**, +$2,000 (new) |
| 38 | Cleaner to Lv 8 | **Cleaner to Lv 9**, +$2,000 (new) |
| 39 | Wings | Land for a 4th screen |
| 40 | 5 cinema stars | The 4th screen |

## Checked offline

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The chain: 51 goals, $50,225, each level of a role asked once, the land right before the screen | PASS | `tests/GoalChain.spec.luau` |
| 2 | The staff asked for before the 4th screen sells more than 3 screens bring (read from Config: it fails if a rate or the order changes) | PASS | `tests/GoalChain.spec.luau` |
| 3 | A v20 save keeps every goal, award and dollar, and "Cleaner to Lv 8" done stays done at its new place | PASS | `tests/ProfileSchema.spec.luau` |
| 4 | The server asks for the staff, then the land, then the screen; a save past the screen gets each new goal once and nothing again after a rejoin | PASS | `tests/GoalsSystem.spec.luau` |
| 5 | A save made by main's code (v20, 40 goals done, 4 screens, staff at Lv 8) loaded in the new code, server and client | PASS | It became v21 with its 5 awards. "Cashier to Lv 8" was met: +$1,500 at once. The chip then asked for the Cashier at Lv 9 ($14,656) and the Cleaner at Lv 9 ($7,816), +$2,000 each, and went back to "Put 10 things on Floor 2". Nothing paid again after leaving and coming back |
| 6 | An older server meets a v21 save | PASS | It refuses to load it and leaves it as it is |
| 7 | Tickets a minute with nobody helping | PASS | The table below |
| 8 | When the 4th screen comes | PASS | `tools/economy-sim`: 10 to 12 minutes of play later in one sitting, the same day at 40 minutes a day (docs/24-GOALS.md, "D-097") |

Tickets a minute and dollars a minute from ordinary guests, the game's own
server code outside Studio with the staff walking, showcase cinema, nobody
helping, 15 minutes after the first 5:

| When the 4th screen opens | Cashier / Snack Worker / Cleaner | 3 screens | 4 screens |
| --- | --- | --- | --- |
| D-093's order | Lv 5 / 5 / 6 | 30.0, $198 | 30.0, $197 |
| All three to Lv 8 first | Lv 8 / 8 / 8 | 57.5, $380 | 57.5, $375 |
| **D-097** | **Lv 9 / 5 / 9** | **57.5, $344** | **68.2, $397** |
| Later, all Lv 9 | Lv 9 / 9 / 9 | 57.6, $379 | 66.3, $430 |

## Studio steps

About 10 minutes, on a test store. Never on `PlayerData_v1`,
`PlayerData_round4a` nor `PlayerData_thumbs1`. Never save the place.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| S1 | Copy and listing | The build is main + this PR, by its fingerprints | |
| S2 | A v20 test save past the 4th screen loads | v21, same cinema, cash and awards; the chip shows the first new goal | |
| S3 | iPhone 7: the chip on goals 34 to 38 | Text on one line, "NEXT GOAL 34/51", the reward in its pill | |
| S4 | Tap the chip, train | Staff opens on that card, in gold; the goal is done once, the next one shows | |
| S5 | Build mode, Awards | The Pellicano says GOAL 40 while locked | |
| S6 | 4 screens, 96 seats, Cashier Lv 9, Snack Worker Lv 5, Cleaner Lv 9, nobody helping, 6 minutes | 66 to 70 tickets a minute after the first two | |
| S7 | Leave and come back | Nothing paid again | |
| S8 | Output | No warnings or errors from the game's scripts | |

2 players: not needed, each owner has their own goals and staff.
