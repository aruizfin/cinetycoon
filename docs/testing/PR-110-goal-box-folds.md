# PR #110: The goal box folds to its icon while you watch a film

| | |
| --- | --- |
| PR | [#110](https://github.com/aruizfin/cinetycoon/pull/110) |
| Follows | Claude's playtest round 5 (2026-12-26), finding 2, and Andres's card "Fold it during films" (2026-12-26 04:17 UTC) |
| Tag | [MVP] |
| Decision | D-098 (DECIDED). It adds a case to D-054 |
| Save | No change |
| Code tested | Commit `d15c0c1` (its scripts = `70f1678`): main `66aa26d` + this PR's 4 scripts, 162 scripts, listing `3590042568` |
| Tested | Offline 2026-12-26: unit tests, the game's own UI code on ten screen sizes, and the whole game (server and client) outside Studio. Studio 2026-12-26 04:33 to 04:46 UTC, by Claude: the test store `PlayerData_fold98`, a simulated iPhone 7 (667 x 375), then a PC's window (1530 x 596) |
| Result | **PASS**: 7 of 7 offline, 9 of 9 in Studio. Not tried on a real phone |
| Score | **4/10**: on a phone the film's title and the crowd show while you watch, and the goal is one tap away; but it only takes something out of the way, and from the back of the room the box sat above the picture anyway |
| Expected score (before the test) | 4/10: the films and the crowd's jokes are the funny part of the game, and small phones could not see them; but it takes something out of the way, it adds nothing to do |

## What was wrong

On an 800 x 360 phone the NEXT GOAL chip lies over the top of the picture
for the whole film: over the title card, and over what the characters say.

## What changed

| When | Before | Now |
| --- | --- | --- |
| You stand in a room and its film plays | The whole chip, 313 x 56 px of a 667 px wide screen | Its icon, 56 x 56 px, at the chip's right end |
| The film ends, or you walk out | The same chip | It opens |
| You tap it while it is folded | | It opens for about 5 seconds; a tap on the open chip goes to the goal |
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
| S1 | Copy and listing | The build is main + this PR, by its fingerprints | PASS. `42d1bcb` to `66aa26d` (161, `1563458798`), then this PR (162, `3590042568`), both exact |
| S2 | Stand in the room as the film starts | The chip folds to its icon; the film's title can be read | PASS. An icon 1.4 to 1.5 s into the film, in five films; "CAPTAIN SHUSH" reads |
| S3 | Watch until the film ends | The guests' bubbles show; the chip opens again when the lights come up | PASS. Open 1.0 to 1.2 s after the film's end. The audience shows. No speech bubble happened to be up in a picture |
| S4 | Walk out during a film, and in again | It opens outside, folds inside | PASS. Open 0.8 s after leaving, an icon 1.2 s after coming back |
| S5 | Tap the icon, wait; tap it again, then the open chip | It opens for a few seconds and opens no menu; the second time the goal's menu opens | PASS. Open for 5.0 s: the 4 s of the tap and the second before any fold. The STAFF card opens at the Cleaner |
| S6 | Finish a goal during a film | GOAL DONE!, the reward, the coins, NEW GOAL!, then it folds; paid once | PASS. Whole in the first frame; GOAL DONE! 2.2 s, NEW GOAL! 2.6 s, an icon with the next goal's picture 6 s after the cheer began. $4,480 - $400 + $100 = $4,180 |
| S7 | Open and close a menu and build mode in the room | It comes back open, then folds | PASS. An icon 1.2 s after build mode closed. A menu closed one second before the film's end: it folded for 0.7 s and opened again |
| S8 | A PC's size with the chat open | The icon is clear of the chat, the cash and the stars | PASS. The box is 341 px wide in the middle, the icon 61 px at its right end, under the cash. Roblox's chat doesn't show in Studio pictures; the box keeps clear of it as before, and the icon is inside the box's own place |
| S9 | Output | No warnings or errors from the game's scripts | PASS. None, on the client and on the server, in both runs |

2 players: not needed, each player's own screen.

## Problems and rough edges

- **Notices still cover the title.** "Your line is full, so guests walk
  away" lay over the film for its few seconds. With the box folded, a notice
  would fit beside the icon. Idea [Release]: move it up there during a film.
- From the back of the room the box sat just above the picture. It covers
  the film and the crowd's words from closer up, and on shorter screens.
- **Not tried on a real phone.**
- One pair of eyes: does anyone miss the goal while it is folded, or think
  the icon is a new button? For Andres's playtest.
