# PR #26: UI restyle "Marquee Night" (menus, fonts, icons)

| | |
| --- | --- |
| PR | [#26](https://github.com/aruizfin/cinetycoon/pull/26) |
| Code tested | `claude/project-thread-6a89d0` @ `07e84a9` first (main `f35453b`'s game code, with #28's projector and #23's snack menu, plus the PR's files), then @ `4d8621d` once main `ea1be10` (#24 easier building) was merged in, then with `2b72149`'s Theme fix. Each copied script was checked byte for byte against the branch (length and checksum). The 62 drawn icons were not uploaded yet, so every icon showed its emoji stand-in. Step 11 and R4: PR [#32](https://github.com/aruizfin/cinetycoon/pull/32) @ `874b8ca` (main `cefe794` with the 4 uploaded pages' ids), its one game file copied and checked byte for byte |
| Decision | D-035 (DECIDED 2026-12-06 by Andres's card "A: Marquee Night"). Style rules in [docs/14-UI-STYLE.md](../14-UI-STYLE.md) |
| Tested | 2026-12-06, about 03:00 to 03:35 UTC. Claude played solo in Studio (a 1278 x 607 window) on Andres's save: $15,838, his walled-in cinema with 19 placed items, guests coming and going. Step 11 and R4: 2026-12-06, 07:37 to 07:40 UTC, same window and save. The narrow-screen, phone and 2-player steps are Andres's |
| Result | **Pass** after one fix. Three stand-in icons drew nothing: the X that closes a panel (also the red toast's icon) and the build top bar's turn arrows. Roblox's Fredoka One has no ✕ ↺ ↻. Fixed in `2b72149` and re-checked. Step 11 (the uploaded icons) passed later with PR #32. Step 8 (narrow screen) not run |
| Score | **7/10** (6 until the icons were uploaded): every menu now looks like a Roblox tycoon with a cinema theme instead of a flat dashboard (purple boards under a red marquee with chasing bulbs, chunky candy buttons whose colour says what they do, Luckiest Guy titles, and our own drawn icons in place of the emoji ones), at no measurable cost to the frame rate; held back by world signs and "+$" pop-ups in the old font, and a phone layout nobody has checked yet |

![The restyled UI in Studio](../img/ui-restyle-in-studio.jpg)

*Crops from the test's screenshots (session 2, at `4d8621d`; the X and the
turn arrows after the fix). The toasts, and the LINE ON / AREA OFF bars on
the left of the action bar row, are previews drawn on my client only (see
below). Icons are the emoji stand-ins.*

![The drawn icons in Studio](../img/ui-icons-in-studio.jpg)

*Step 11, after the upload (PR #32 at `874b8ca`): build mode's top bar, the
rail, the Upgrades panel at the top and the bottom of its list, and the
Seating, Walls, Floors and Decor tabs. Every picture here is a drawn icon.*

How it was checked:

- I backed up Andres's save first (a JSON copy of his DataStore entry, kept
  in the project files as `ui-restyle/andres-save-v4-before-pr26.json`) and
  listed every script in Studio (67, main `599ea94`'s code as the easier
  building test left it).
- I copied the scripts that differ from the branch (35 in the first round,
  the #24 merge in the second, the Theme fix last) and checked each one
  against the branch, byte for byte.
- I pressed Play and opened each screen, typing the dev commands in the chat
  box (`/setcash`, `/legendary`, `/tutorial`). Build mode ran with a fixed
  camera from above.
- States his save can't reach without spending his money or changing his
  cinema I drew on my client only: a few toasts (an upgrade note, the sticky
  "seats can't be reached" warning) and the touch layout of the action bar
  (LINE ON, AREA OFF, PLACE 4). They never reached the server or the save.
- Nothing was built, bought, sold or painted: the wall drag was cancelled
  with a right click and the land question with CANCEL. `/setcash` dips were
  put back.
- Studio's screen capture leaves out labels drawn on top (`AlwaysOnTop`): I
  turned that off for a moment to see the land tags and the drag total.

Afterwards I put main `ea1be10`'s 15 scripts back and deleted `IconAtlas`.
All 76 scripts then matched git `ea1be10` byte for byte, except
StaffAnimationController (a Studio-only difference from before this test).
ToastController is now git's exact file: Studio's old copy differed only in
writing `UDim2.new` for `UDim2.fromScale` on two lines. His save is now v5
(main's code since #28 moves it there, with no change to his data): $19,128
(his $15,838 plus the income while the test played), the same 19 items at
the same cells and turns as the backup, nothing painted, the same land and
upgrades, no session lock.

Step 11 (PR #32, the 4 page ids): I copied its one game file, `IconAtlas`,
into Studio in Edit mode and checked it byte for byte, pressed Play, opened
the Upgrades panel and every build tab, and read the Output. Nothing was
built, bought, sold or changed; his save only gained the income of the 3
minutes it played. Then I put main `cefe794`'s `IconAtlas` back (byte for
byte) with Studio in Edit mode and the same 78 scripts as before.

## Checks

| Step (PR body) | Result | Evidence |
| --- | --- | --- |
| Load: Play opens with the PR's code | Pass | The HUD, the panels and build mode open on both rounds of code |
| 1. HUD | Pass | The cash pill has a gold ring, the money-bag stand-in and the amount in Luckiest Guy, and it counted up as tickets sold. The rail shows BUILD, UPGRADES and SHOP as purple candy buttons with their stand-in icons and captions; SHOP is greyed with a padlock; UPGRADES had the red "!" badge while an upgrade was affordable |
| 2. Upgrades panel | Pass after the fix | Purple board, red velvet "UPGRADES" plate with two rows of gold bulbs, rows with a white icon tile, the name, "LV 6" in gold and a green BUY with the price in Fredoka. `/setcash 17`: the buttons turned grey with the price in red; tapping one said "You need $797 more for that." The panel's X drew nothing (finding 1); after the fix it is a white X on red. A maxed row was not seen: nothing in his save is maxed |
| 3. Toasts | Pass (previews) | Green with a check, purple with sparkles, red for can't afford (its icon was blank before the fix: finding 1), and the sticky warning in gold with a pin. Tapping the sticky to flash the items was not re-checked: walling off a seat would have changed his cinema, and that code is unchanged |
| 4. Legendary banner | Pass | `/legendary`: the purple banner with a gold ring, bulbs and two stars, "LEGENDARY GUEST!" in Luckiest Guy, slid in and left |
| 5. Guide | Pass | `/tutorial`: a cream card at the bottom with the purple "STEP 1 OF 5" tab, the hint in dark Fredoka, a purple SKIP, and the gold line toward the ticket booth |
| 6. Bubbles | Pass | "7 waiting" over the ticket booth and "3 orders" over the snack bar, in dark pills with a gold ring and their stand-in icons. A guest who wanted a hot dog (he doesn't sell them) showed it with a red "?" in a red ring. The MENU header reads "56% of guests buy a snack" in Fredoka. His cinema has a cashier, so the counts came from real arrivals instead of `/guests 3` |
| 7. Build mode | Pass after the fix | Top bar: UNDO grey with its icon (nothing to take back), the turn arrows (blank before the fix: finding 1; white ⬅ ➡ after) and a gold DONE with a check. Drawer: gold bulbs along its top edge, tabs with stand-in icons (the picked one gold), light cards with green price pills and dark "1/1" ribbons. Action bar: CANCEL and ROTATE (R) purple, PLACE grey while the ghost was red and green once it fit. Paint: the picked colour's chip has a check and the picked material is gold. Land: dark tags "$2,531 CLICK TO BUY"; the asked tile's tag turned gold with CANCEL and BUY $2,531 (cancelled). A wall drag showed "Wall x2: $30" with the plum outline (cancelled). The touch bar (a preview): LINE ON gold, AREA OFF purple, PLACE 4 green. Not seen: a picked card's gold outline (the drawer folds away while you place), SELL (no built item was picked, to leave his cinema alone), a red price pill, and UNDO turning purple after building |
| 8. Narrow screen | Not run | Andres's step: Studio's device emulator can't be driven from here |
| 9. Cost | Pass | `tools/perf-probe.luau`, Upgrades panel open: 59.9 fps, our client scripts 0.036 ms a frame, 27 UI draw calls. Build mode open: 59.9 fps, our client scripts 0.074 ms a frame (other scripts 0.210 ms), 180 UI draw calls. The budget is 1 ms a frame ([docs/15-PERFORMANCE.md](../15-PERFORMANCE.md)) |
| 10. No errors in the Output | Pass | Clean through the second session (every step on `4d8621d`, the fix and the re-check). The first session's Output was only read after it loaded |
| 11. The uploaded icons | Pass (PR #32) | All 4 pages loaded (`ContentProvider` says Success for each). The rail (hammer, star, a bag with its padlock), the cash pill's coin, the Upgrades rows (ticket, soda, popcorn, wings, broom, cutlery), the panel's X, build mode's tabs, UNDO, the turn arrows, DONE's tick, every card in the Seating, Walls, Floors, Decor and Screens tabs showed their drawn pictures, each from its own cell (none cut off, none showing a neighbour); so did the popcorn bubble over the snack bar (the ticket bubble is a picture too, but was off screen). All 50 icons in the game were pictures (none fell back to emoji text) and every one on screen had loaded. No errors in the Output. Not seen in this short run: a toast, the guide, the Legendary banner and a guest's snack order (same `Kit.icon` code, page 1 and 4 icons that showed elsewhere) |

## Findings

1. **Three stand-in icons drew nothing.** Until the 4 icon pictures are
   uploaded, every icon is its emoji stand-in written in Fredoka One. Roblox
   draws nothing for ✕ (the X that closes every panel, and the icon of red
   toasts) or ↺ ↻ (the turn buttons on build mode's top bar), so those were
   empty red and purple buttons. The Lune tests can't see which symbols a
   Roblox font has. I drew the candidates side by side in Studio: the letter
   X and ⬅ ➡ draw in white.

   **Follow-up:** fixed in `2b72149`. Theme's stand-ins are now `X` for
   close and ⬅ ➡ for the turns, and a comment says which symbols Roblox
   can't draw. Re-checked in Studio (R1): the panel's X is white on red and
   the turn buttons show white arrows.

Notes, not bugs:

1. ✔ draws as a dark emoji tick, not a white one (DONE, the success toast,
   the picked paint chip). It reads fine, so it stays until the drawn icons
   replace it.

   **Follow-up:** PR #32's upload replaced it with the drawn green tick.
2. Step 7's text said CANCEL is red. CANCEL is purple ("plain"), like BACK
   and KEEP: red is kept for X, SELL and a price you can't afford. The PR
   body and docs/14-UI-STYLE.md now say so.
3. `tools/perf-probe.luau` looked for guests in `workspace.Plots`, which
   moved to `workspace.Map.Plots` with the island map (#25), so it printed
   "no guests or staff drawn". The frame and script numbers above are not
   affected. PR #30 has since fixed the probe (it finds `Plots` anywhere
   under the workspace).
4. The world's own text (FOR SALE and plot signs, staff and guest labels,
   the "+$" pop-ups) keeps the old font: other PRs change those, and a world
   sign pass is [Release].

## Re-checks

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| R1 | Play with `2b72149`'s Theme: open Upgrades, then build mode | A white X on the red close button; white ⬅ ➡ on the turn buttons | Pass |
| R2 | Narrow screen or phone emulator | The drawer's tabs show only icons, the panel fits, nothing covers the rail or the cash | Not run (Andres) |
| R3 | 2 players | Each player sees only their own HUD and panels | Not run (Andres) |
| R4 | After the 4 pictures are uploaded and their ids are in `IconAtlas.PAGES` | Every icon shows the drawn picture instead of its emoji, crisp at phone size | Pass at desktop size (PR #32, step 11): crisp in the 1278 x 607 window, where a card's icon is about 40 px. Phone size not run (Andres, with R2) |

## Score

**7/10** (6 until the icons were uploaded). Every menu now looks like a
Roblox tycoon with a cinema theme instead of a flat dashboard (purple boards
under a red marquee with chasing bulbs, chunky candy buttons whose colour
says what they do, Luckiest Guy titles, and our own drawn icons in place of
the emoji ones), at no measurable cost to the frame rate; held back by world
signs and "+$" pop-ups in the old font, and a phone layout nobody has
checked yet.

Expected before the test: 7/10. It came in one lower because the icons, a
third of what Andres asked for, still show as emoji in the game: the drawn
set exists but can't appear until the pictures are uploaded. A style is
needed for a game to look finished, but players don't come back for menus.

With the icons uploaded (PR #32), no emoji stand-in is left: the rail, the
panels, the catalog and the counters' bubbles now read as one drawn set.
That was the gap that kept this at 6, so it moves to the 7 expected before
the test. The phone check is still open; if the layout breaks on a phone, the
score goes back down until it is fixed.

What would raise it: the world signs in the same style and a tap sound on
every button [Release]: about 8.
