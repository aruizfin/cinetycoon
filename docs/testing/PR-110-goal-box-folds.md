# PR #110: The goal box folds to its icon while you watch a film

| | |
| --- | --- |
| PR | [#110](https://github.com/aruizfin/cinetycoon/pull/110) |
| Follows | Claude's playtest round 5 (2026-12-26), finding 2, and Andres's card "Fold it during films" (2026-12-26 04:17 UTC) |
| Tag | [MVP] |
| Decision | D-098 (DECIDED). It adds a case to D-054 |
| Save | No change |
| Code tested | Not in Studio yet |
| Tested | Offline 2026-12-26: unit tests, the game's own UI code on ten screen sizes, and the whole game (server and client) outside Studio |
| Result | Offline: PASS, 7 of 7. Studio: waiting for its turn |
| Score | Not scored yet |
| Expected score (before the test) | 4/10: the films and the crowd's jokes are the funny part of the game, and small phones could not see them; but it takes something out of the way, it adds nothing to do |

## What was wrong

On an 800 x 360 phone the NEXT GOAL chip lies over the top of the picture
for the whole film: over the title card, and over what the characters say.

## What changed

| When | Before | Now |
| --- | --- | --- |
| You stand in a room and its film plays | The whole chip, 313 x 56 px of a 667 px wide screen | Its icon, 56 x 56 px, at the chip's right end |
| The film ends, or you walk out | The same chip | It opens |
| You tap it while it is folded | | It opens for 4 seconds; a tap on the open chip goes to the goal |
| You finish a goal during a film | It cheers | It opens at once and cheers, then the next goal shows, then it folds |

`Logic/GoalFold` holds the rule; `GoalController` asks it four times a
second. `CinemaLightController.isWatching()` says "in a room whose film is
on": the same rule that turns the lights down.

## Checked offline

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The rule: a second to fold, half a second to open, news opens it at once, no flapping at a door | PASS | `tests/GoalFold.spec.luau` |
| 2 | "In the room" holds with the camera high over the walls, and not on the plaza or in a room without a film | PASS | `tests/CinemaLightController.spec.luau`, 3 new tests on the real controller |
| 3 | The real chip: folds, opens, a tap shows the goal and opens no menu, a second tap opens the right card, stays open for the guide's last card, comes back open after a menu, no sliding with Reduced Motion | PASS | `tests/GoalController.spec.luau`, new, 8 tests |
| 4 | A goal done during a film cheers at full size with its reward from the first frame, also when the next goal arrives first | PASS | The same tests. The whole-game run found this one: the chip was still sliding open when the coins flew. Fixed |
| 5 | Ten screen sizes, from a 568 x 320 phone to a PC, with and without Roblox's chat | PASS | The icon lies at the chip's own right end, at least 80 px right of the middle, and clear of the chat |
| 6 | The whole game: a new player skips the guide, stands in the room through three films, walks out during one, taps the icon, hires the Cleaner during a film | PASS | Folded 1.4 s after each film began and opened 1.1 s after it ended; the +$100 cheered in full; no errors |
| 7 | Everything else | PASS | The whole suite passes; StyLua, Selene and both type checks clean |

## Studio steps

About 10 minutes, on a test store, simulated iPhone 7. Never on
`PlayerData_v1`, `PlayerData_round4a` nor `PlayerData_thumbs1`. Never save
the place.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| S1 | Copy and listing | The build is main + this PR, by its fingerprints | |
| S2 | Stand in the room as the film starts | The chip folds to its icon; the film's title can be read | |
| S3 | Watch until the film ends | The guests' bubbles show; the chip opens again when the lights come up | |
| S4 | Walk out during a film, and in again | It opens outside, folds inside | |
| S5 | Tap the icon, wait; tap it again, then the open chip | It opens for 4 seconds and opens no menu; the second time the goal's menu opens | |
| S6 | Finish a goal during a film | GOAL DONE!, the reward, the coins, NEW GOAL!, then it folds; paid once | |
| S7 | Open and close a menu and build mode in the room | It comes back open, then folds | |
| S8 | A PC's size with the chat open | The icon is clear of the chat, the cash and the stars | |
| S9 | Output | No warnings or errors from the game's scripts | |

2 players: not needed, each player's own screen.
