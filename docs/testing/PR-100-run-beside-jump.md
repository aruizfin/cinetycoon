# PR #100: RUN beside JUMP on phones

| | |
| --- | --- |
| PR | [#100](https://github.com/aruizfin/cinetycoon/pull/100) |
| Follows | Claude's playtest, round 4 run 3, finding 1: on every phone size in Studio the RUN button lies under Roblox's JUMP button, fully on 5 of 16, so a tap on RUN jumps (confirmed with taps on two sizes) |
| Tag | [MVP]: most Roblox players are on phones, and running is how they cross their plot |
| Decision | None: the same button with the same job (D-049). No save, server, remote or rule change |
| Code tested | main 2ddcd18 + this PR's code (5aefd82), 153 scripts, listing 1745564932 |
| Tested | 2026-12-25, 23:33 to 23:46 UTC, in Andres's Studio by Claude over the Studio MCP, on the new test store `PlayerData_polish5a` |
| Result | **Pass, 10 of 10 steps.** No fix needed |
| Score | **5/10** |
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
| 1 | Copy and listing | The build is main + this PR, by its fingerprints | Pass. 153 scripts, listing 1745564932, as worked out from the branch |
| 2 | RUN's and JUMP's boxes on all 16 phones and 12 tablets | Never touching, RUN at least 44 px and on the screen | Pass on all 28. Phones: RUN 56 px, 11 or 12 px from JUMP (70 px). Tablets: 96 px, 18 or 19 px from JUMP (120 px) |
| 3 | iPhone 7 and Galaxy A06: tap RUN in its middle and near each edge | Gold, the walk goes to 36, no jump; a second tap: 24 | Pass. 8 taps on the iPhone 7, 2 on the Galaxy A06, the nearest 1 px from RUN's edge: each switched 24 and 36, none jumped |
| 4 | The same sizes: tap JUMP in its middle and at the side next to RUN | Jumps; running doesn't change | Pass. 6 taps, 6 jumps, the nearest 3 px from JUMP's edge; the walk stayed as it was |
| 5 | Walk (with S held: one simulated finger can't hold the thumbstick too) and tap RUN, then JUMP | Runs on, faster; jumps while running | Pass. From 24 to 36 while walking, then a jump at a run |
| 6 | Open build mode while running, close it | RUN goes away and comes back beside JUMP, white; the walk is 24 | Pass |
| 7 | Change the size with the game running (phone, tablet, phone), and a new character | RUN follows JUMP each time | Pass, through all 28 sizes in one Play, and after a respawn |
| 8 | A new save's guide on an iPhone 7 | RUN clear of the guide's card and its SKIP | Pass on every size: 21 px from the card on the iPhone 7, the closest |
| 9 | "default" (the PC window) | No RUN button; Shift runs, letting go walks | Pass, with both Shift keys, and after a respawn |
| 10 | Output | No warnings or errors from the game's scripts | Pass. None |
| 11 | 2 players | Not needed: one player's own screen only | Not run |

## Known limits

* A simulated phone is not a phone: thumbs need the real one.
* A PC window turned into a phone while the game runs (Studio's simulator, not
  a real device) has no RUN button until build mode has been opened and closed
  once: Roblox makes touch buttons only for actions bound on a touch screen.
  It was so before this PR too. Set the phone before Play.
* Only the way the game is played, sideways, is covered: held upright, RUN
  would lie over the end of the guide's card.

## Pictures

Drawn from the game's code outside Studio, before and after:
`/mnt/project-files/playtest-polish-5/pictures/run-before-after-drawn.jpg`
In Studio, with the PR: `/mnt/project-files/playtest-polish-5/studio/run-iphone7.jpg`
and `run-galaxy-a06.jpg` (gold: running).
