# PR #120: Four small fixes of the star photos

| | |
| --- | --- |
| PR | [#120](https://github.com/aruizfin/cinetycoon/pull/120) |
| Follows | The last look at the star photos in Studio, 2026-12-28 ([PR-119](PR-119-star-photos.md)): the photo invitation lay as a wide bar over the cinema in build mode, and the gold outline of a star that sat behind the Star Wall ran over its photos. And the trial build's play on the smallest phone, the same day: the X of the invitation card lay over RUN. And its clean start from minute 0: the first Star Wall, hung the wrong way round, showed the room a plain red back |
| Tag | [Release] |
| Code tested | `claude/project-thread-q7ntrx`: `Controllers/ToastController`, `Controllers/PhotoController`, `Logic/PhotoWords`, `Logic/PhotoLayout`, `Controllers/StarWallController`, `Shared/BuildItems` (the Star Wall), `Systems/GuestNpcs` |
| Decision | None. No save change, no new remote, no price or rule, no upload |
| Tested | 2026-12-28, by Claude. First outside Studio: the test suite, the game played offline, the notice drawn on five screen sizes by the same tool that drew the photo screens. Then by hand in Studio, on a new test save, in the build that joins all open work for Andres's playtest (main, #113, the building rebuild, #114, the booths and this). The X on the simulator's iPhone 7, the wall in Studio's own window |
| Result | **PASS**, 13 of 13 |
| Score | **4/10** (expected 3): you can't hang your photos the wrong way round any more, and a thumb on RUN can't cost you a star's photo; the rest is polish on the photos (PR #119), nobody stays or comes back for it |

## What changed

| | Before | Now |
| --- | --- | --- |
| A star poses while you build or read a menu | "Ciak Ciak poses for you! Tap to take a photo." in a bar over 56% of the screen's width (49% on the smallest phone) | "📷 Take Ciak Ciak's photo!", as wide as its words: 18 to 27% |
| "Guests can't reach 4 seats. Tap to show them." | The same bar | As wide as its words too: 32 to 46% |
| Where a tap counts | On the bar, 28 px high on a phone, 39 on a PC | On the notice and right under it, 44 px in all, what a finger needs (`Theme.MIN_TAP`) |
| A star's gold outline | Through walls, seats and the Star Wall | Only where you see the star, as its design says (docs/creatures/PELLICANO-AURA.md) and as the Golden Pellicano's already did. Its name still shows through walls |
| The X of "Glu Glu poses for you!" on a phone | On the card's right corner, over RUN on 5 of 7 phone sizes and over JUMP on the smallest: a thumb there sent the star on without its photo | On the left corner, over the star's picture. The card stays under RUN: nothing of it is on RUN, JUMP or the thumbstick. PCs and tablets keep the right corner, where nothing is in its way |
| The Star Wall from behind | A plain red panel, and nothing in build mode said which side was the front | The same as from the front: sign, lamps, frames, and your photos. One set of them, on the side the camera is on |

Passing toasts keep their width: they go away by themselves.

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The notice on five screens, 30 pictures before and 30 after | PASS | Its width: Studio's window on a laptop 857 to 282 px, PC 717 to 275, iPad 605 to 275, iPhone 7 374 to 182, the smallest phone 395 to 172. The longest name, "Take Golden Pellicano's photo!", takes 212 to 353. One line everywhere |
| 2 | It hides nothing new | PASS | As high as before, so the sign of the menu under it (STAFF, UPGRADES) can still be read on a phone. A first try was 44 px high and hid it |
| 3 | Tap it in build mode | PASS | Offline: build mode closes and you are behind the camera |
| 4 | Two at once | PASS | The photo's and the seat warning's stand one under the other, and their tap areas don't meet |
| 5 | The seat warning with new words, and its tap | PASS | Offline: the same notice, resized; the tap still marks the seats |
| 6 | The outline of all stars | PASS | Offline: every star's outline on the server is `Occluded`; a test keeps it so |
| 7 | Whole suite and checks | PASS | 2,696 passed, 0 failed (13 new); StyLua, Selene and luau-lsp clean. In the build for Andres's playtest 3,080 passed |
| 8 | In Studio: the notice in build mode | PASS | "📷 Take Glu Glu's photo!" is 275 x 38 px in Studio's window, a tap counts on 275 x 44, and the camera ends 8 px before the words. One click closes build mode and puts you behind the camera with 3 photos left. The seat warning is as wide as its words too. No error of ours in the output |
| 9 | In Studio: stars behind the Star Wall | PASS | Two Glu Glus in the ticket line right behind it: no gold line over the photos. From the other side both have their gold outline, and their name labels are still drawn on top of everything |
| 10 | The invitation card and a thumb, on every screen the photos are drawn for | PASS | New test: nothing of the card is on RUN, JUMP or the thumbstick, and all of the X is on the screen. It fails on the old card on 5 of 7 phones. Drawn on nine screens, before and after |
| 11 | The Star Wall from both sides | PASS | Offline, with all nine photos: 10 canvases (nine photos and the brass plate) on the front, 0.15 seconds after the camera goes round all 10 on the back, the same ones, none drawn twice. Far away none, and coming from behind they go up on the back. Drawn from both sides |
| 12 | In Studio, on the iPhone 7's screen: the X and RUN | PASS | RUN ends at 247 px, the card starts at 248. The X, 44 x 44 px, is over the star's picture on the left. A tap on RUN's lower half: the player runs and the card stays. A tap on the X: the card goes, and Glu Glu walks in and orders popcorn |
| 13 | In Studio: a walk round the Star Wall with all nine photos | PASS | Letters, lamps, frames, photos and the brass plate on both sides, nothing blank, mirrored or flickering. All 10 canvases had changed sides 0.12 seconds after the camera went behind it, none drawn twice. In build mode the wall in your hand has its "?" frames on both sides, turned with R too. No error of ours in the output |

Pictures, in `/mnt/project-files/`: `star-ideas/photo-notice/before-after.jpg`
(drawn), `playtest-2026-12-28-trial/pictures/` `creatures/` 01 to 06,
`phone-x/` and `star-wall/` 03 (before) to 08 (Studio), and
`star-ideas/last-look/pictures/` 08 and 11 (Studio, before).
