# PR #120: A small photo notice while you build, and no outline over the Star Wall

| | |
| --- | --- |
| PR | [#120](https://github.com/aruizfin/cinetycoon/pull/120) |
| Follows | The last look at the star photos in Studio, 2026-12-28 ([PR-119](PR-119-star-photos.md)): the photo invitation lay as a wide bar over the cinema in build mode, and the gold outline of a star that sat behind the Star Wall ran over its photos |
| Tag | [Release] |
| Code tested | `claude/project-thread-q7ntrx`: `Controllers/ToastController`, `Controllers/PhotoController`, `Logic/PhotoWords`, `Systems/GuestNpcs` |
| Decision | None. No save change, no new remote, no price or rule, no upload |
| Tested | 2026-12-28, by Claude, outside Studio: the test suite, the game played offline, the notice drawn on five screen sizes by the same tool that drew the photo screens |
| Result | **PASS outside Studio**, 7 of 7. **Its look in Studio is still to come**, in the build that joins all open work for Andres's playtest |
| Score | **3/10** (expected 3): you see more of your cinema while a star waits for you, and your photos without a line over them; it is polish on the photos (PR #119), nobody stays or comes back for it |

## What changed

| | Before | Now |
| --- | --- | --- |
| A star poses while you build or read a menu | "Ciak Ciak poses for you! Tap to take a photo." in a bar over 56% of the screen's width (49% on the smallest phone) | "📷 Take Ciak Ciak's photo!", as wide as its words: 18 to 27% |
| "Guests can't reach 4 seats. Tap to show them." | The same bar | As wide as its words too: 32 to 46% |
| Where a tap counts | On the bar, 28 px high on a phone, 39 on a PC | On the notice and right under it, 44 px in all, what a finger needs (`Theme.MIN_TAP`) |
| A star's gold outline | Through walls, seats and the Star Wall | Only where you see the star, as its design says (docs/creatures/PELLICANO-AURA.md) and as the Golden Pellicano's already did. Its name still shows through walls |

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
| 7 | Whole suite and checks | PASS | 2,685 passed, 0 failed (2 new); StyLua, Selene and luau-lsp clean |
| 8 | In Studio | To do | Build mode with a star on the carpet, and a star that sits behind the Star Wall |

Pictures: `/mnt/project-files/star-ideas/photo-notice/before-after.jpg`; what
it looked like in Studio before: `star-ideas/last-look/pictures/`, 08 and 11.
