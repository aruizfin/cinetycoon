# PR #100: RUN beside JUMP on phones

| | |
| --- | --- |
| PR | [#100](https://github.com/aruizfin/cinetycoon/pull/100) |
| Follows | Claude's playtest, round 4 run 3, finding 1: on every phone size in Studio the RUN button lies under Roblox's JUMP button, fully on 5 of 16, so a tap on RUN jumps (confirmed with taps on two sizes) |
| Tag | [MVP]: most Roblox players are on phones, and running is how they cross their plot |
| Decision | None: the same button with the same job (D-049). No save, server, remote or rule change |
| Code tested | |
| Tested | Not yet |
| Result | |
| Score | |
| Expected score (before the test) | 5/10: every phone player crosses their plot all day, and the button for it jumped instead; nobody comes back for a working button, but a broken one on the first minute's screen looks careless |

## What was wrong

| Button | Placed by | Counted from | On an iPhone 7 |
| --- | --- | --- | --- |
| JUMP | Roblox's PlayerModule | the bottom right corner: 95 px in, 90 px up, 70 px big (170, 210 and 120 on a tablet) | right under the thumb |
| RUN | `ContextActionService`'s first spot | the middle: 70% of the width + 123 px, half the height + 70 px | the same place |

## What changed

| Piece | Change |
| --- | --- |
| `Logic/TouchButtons` (new, pure) | RUN's box from JUMP's: 0.8 of its size, left of it, a little higher; and where JUMP is when it can't be measured |
| `SprintController` | Measures Roblox's jump button, puts RUN beside it, and does it again when the jump button or the screen moves, changes size or is made anew. RUN's letters grow with it |

Unit tests: `tests/TouchButtons.spec` (6): on every screen from 640 x 280 to
1400 x 1000 px RUN is at least 44 px, 10 to 20 px from JUMP, 4 px clear of the
guide's card and on the screen. The controller itself ran outside Studio at 7
sizes in the phone lab: placed, taken away in build mode, brought back, and
following a jump button that is made anew or moved.

## Studio steps

Test store: `PlayerData_seats1` or a new one (never `PlayerData_v1` nor
`PlayerData_round4a`). Never save the place. Sizes from code as in
docs/testing/README.md, "Phone sizes".

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Copy and listing | The build is main + this PR, by its fingerprints | |
| 2 | RUN's and JUMP's boxes on all 16 phones and 14 tablets | Never touching, RUN at least 44 px and on the screen | |
| 3 | iPhone 7 and Galaxy A06: tap RUN in its middle and near each edge | Gold, the walk goes to 36, no jump; a second tap: 24 | |
| 4 | The same sizes: tap JUMP in its middle and at the side next to RUN | Jumps; running doesn't change | |
| 5 | Hold the thumbstick and tap RUN | Runs on, faster | |
| 6 | Open build mode while running, close it | RUN goes away and comes back beside JUMP, white; the walk is 24 | |
| 7 | Change the size with the game running (phone, tablet, phone) | RUN follows JUMP each time | |
| 8 | A new save's guide on an iPhone 7 | RUN clear of the guide's card and its SKIP | |
| 9 | "default" (the PC window) | No RUN button; Shift runs, letting go walks | |
| 10 | Output | No warnings or errors from the game's scripts | |
| 11 | 2 players | Not needed: one player's own screen only | |

## Known limits

* A simulated phone is not a phone: thumbs need the real one.
* Only the way the game is played, sideways, is covered: held upright, RUN
  would lie over the end of the guide's card.

## Pictures

Drawn from the game's code outside Studio, before and after:
`/mnt/project-files/playtest-polish-5/pictures/run-before-after-drawn.jpg`
