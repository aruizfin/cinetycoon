# PR #20: Build mode UI slices 3, 4a and 4b: placing, the action bar, land, warnings

| | |
| --- | --- |
| Code tested | `feature/build-ui` @ `10dda19` (the catalog's code plus the action bar, the land in build mode and the warnings that stay); all 61 scripts byte-for-byte match |
| Decision | D-020 (the UI plan), docs/05-UI.md 5.5, 5.6 and 5.7; D-016, D-017 |
| Tested | 2026-12-05, Claude solo in Studio (a 1278 x 607 window, chat open), on Andres's save (7 land tiles, 1 screen, 12 seats walled in with one Doorway). Step 12 skipped (optional; it needs Andres's Studio network setting changed). C5 skipped: it buys a land tile for real and land can't be sold back. Step 13 and C6 (phone emulator) are Andres's |
| Result | Part B (placing): **Pass** on steps 1 to 11. Part C (land): C1, C2 and C4 pass, C3 **fails** its last check: the price tags can't be clicked (finding 1). Part D (warnings): **Pass** on D1 to D5. No errors or "Infinite yield" warnings in Output |
| Score | **6/10** overall. Placing **7/10**: it now feels like a real game's builder (the ghost starts where you can see it, PLACE only lights when it's legal, red says why, selling asks first in a way a double tap can't trigger); land **5/10**: the grid and the price tags make land easy to read, but the tags themselves can't be clicked and crowd together from far away; warnings **6/10**: a clear note that stays, names what guests can't reach, flashes it and goes away by itself once fixed |

How it was checked: a client probe logged the ghost (where, which colour, its
label), the action bar's buttons (text, position, dimmed or not), the hint
above the tabs, every note at the top, the cash, the layout, the land drawing
(grid lines, dashes, tags) and the plot's warning marks, while I pressed the
real keys and clicked the real cards, buttons, floor and tags. The ghost's
label and the price tags are drawn on top of everything (AlwaysOnTop), which
Studio's screenshot tool skips, so for the land screenshots I switched that
off for the capture only.

## Part B: placing and the action bar

| Step | Result | Evidence |
| --- | --- | --- |
| 1. Browsing has no bar | Pass | B on the plot: the catalog slid up, `<`, `>` and DONE top right, and the action bar's frame was there with no buttons in it. The land showed too: 98 grid lines, 112 gold dashes and 7 price tags. No errors in Output |
| 2. A new ghost starts in the middle | Pass | Seating, Seat, mouse left on the card: the catalog slid down to its tabs and a green seat ghost appeared at (-386, -28), the grid square at the screen's middle (45% down), not under the mouse; its label "Seat: $50". The bar, top to bottom: CANCEL, ROTATE (R), PLACE (green), each 170 x 71 px, the bottom one ending at y 483 just above the tabs (y 491). "Point where it goes and click. R turns it." above the tabs (x 260 to 1017), clear of the bar (x 1100 on) and of DONE. Screenshot `placing-new-ghost-in-the-middle.jpg` |
| 3. The mouse takes over | Pass | Moving the mouse onto the floor: the ghost jumped under it and followed it square by square. A click placed a seat ("Seat placed!", $50), and I was still placing: the same ghost, red with "Something is already there." on the new seat, PLACE dimmed. Then I slid the mouse across the floor and straight onto PLACE: the ghost followed up to the bar's edge (its last square at mouse x 1097, the bar starts at 1100) and stayed there while the mouse moved over PLACE. Clicking PLACE put a seat exactly there. Screenshot `placing-place-button-at-bar-edge.jpg` |
| 4. Red means no | Pass | On the seat I had just placed: the ghost red with "Something is already there." over it and PLACE dimmed (45% see-through). Clicking PLACE: "Something is already there." in red above the tabs, nothing placed. Clicking the floor on the seat: the same, nothing placed |
| 5. Turning | Pass | R turned the ghost 90 degrees (its white front bar moved from one side to the next), and ROTATE turned it 90 more. A second seat placed with that turn. A right click: browsing, the catalog up and the bar empty. Seat again: the ghost had the same turn. Right click to stop |
| 6. Screens go back to the catalog | Pass | Cinema Screen placed on free land of mine ($2,500): "Cinema Screen placed!" and the catalog slid straight back up (0.18 s), no ghost, unlike seats |
| 7. Selected | Pass | Clicking a seat I placed: a gold outline round it, the catalog down to its tabs, and the bar BACK, SELL +$25, ROTATE (R), MOVE (green, bottom). Screenshot `placing-seat-selected.jpg` |
| 8. Selling asks first | Pass | SELL +$25: "Sell your seat for $25?" above the tabs, still there 5.5 s later; the bar showed only KEEP and SELL +$25, in the two bottom spots, with nothing where BACK and SELL were. KEEP: the four buttons back, the seat still selected, the question gone. SELL then a right click: the same as KEEP. SELL then the bottom SELL +$25: "Seat sold!", the seat gone, browsing, cash +$25. A fast double click (80 ms apart) on SELL of another seat did not sell it: the second click landed on the floor where SELL had been and deselected the seat. The screen: "Sell your cinema screen for $1,250?" and no warning line (14 seats, one screen shows 24), then sold, +$1,250. Screenshot `placing-sell-question.jpg` |
| 9. What can't be sold says why | Pass | The ticket booth: SELL dimmed and reading just "SELL". Clicking it: "Your cinema needs this. You can move it, not sell it." in red; still selected, nothing else |
| 10. Moving | Pass | A seat, then MOVE: the ghost sat exactly on the seat ("Move here"), the seat faded (see-through on my screen only), and the bar showed CANCEL, ROTATE (R), PLACE. A click on a free spot: "Seat moved!", the seat solid again at its new spot and still selected. MOVE again, then a right click: the seat solid where it was, still selected |
| 11. Leave in the middle | Pass | Seat, then DONE with the ghost out: the ghost, the bar, the catalog, the grid and the tags all went at once, the camera came back behind my character, and W walked 9.8 studs in 0.6 s (normal speed). B: browsing, no ghost |
| 12. Waiting for the server | Not run | Optional; it needs Studio's Incoming Replication Lag changed on Andres's Studio, which I left alone |
| 13. Phone | Not run | Andres's step |

## Part C: land in build mode

| Step | Result | Evidence |
| --- | --- | --- |
| C1. The grid | Pass | 98 straight lines, 0.08 studs wide, just over the floor, joined across tile edges (32 to 96 studs long). I checked every line against the tiles: all are on land I own or its edge, none on grass I don't own. They run under the seat rows. Thin and steady at full zoom-out and zoomed in (no flicker in the stills; worth a glance while zooming). Screenshots `land-tags-and-grid.jpg`, `land-grid-zoomed-in.jpg` |
| C2. Price tags | Pass, see finding 2 | 7 tags, exactly on the 7 tiles that touch my land (none on the two corner tiles that only touch diagonally), each with a gold dashed outline (16 dashes). Each tag: "$1,688" in gold over "CLICK TO BUY", the same price as its FOR SALE board. 136 x 62 px at every zoom and after a turn, so they stay readable. But the far ones overlap each other and the top of the screen (finding 2). Screenshot `land-tags-after-turn.jpg` |
| C3. Asking | Fail, see finding 1 | Clicking a tag while browsing: the tile turned gold, its tag got a gold outline, the catalog slid down, "Buy this land for $1,688?" showed (still there 4 s later) and the bar showed CANCEL and BUY $1,688. CANCEL: all back, nothing bought. Clicking the tile's grass: the same question. Right click: browsing. **Seat, then a tag: the question did not open.** "Buy this land first." showed instead (the click went to placing the seat on the land for sale) and the ghost stayed. Screenshot `land-buy-question.jpg` |
| C4. Not enough cash | Pass | `/setcash 10`: every tag's price turned red at once. Clicking a tag: "This land costs $1,688. You need $1,678 more." in red, BUY dimmed. Clicking BUY: a red note at the top, "You need $1,678 more for this land.", and the cash pill shook; nothing bought (still 7 tiles). `/setcash` back with the question open: BUY lit up and the text became "Buy this land for $1,688?" 0.47 s after the cash changed. CANCEL. Screenshot `land-not-enough-cash.jpg` |
| C5. Buying | Not run | It buys a land tile for real on Andres's save, and land can't be sold back |
| C6. Phone | Not run | Andres's step |

## Part D: warnings that stay

| Step | Result | Evidence |
| --- | --- | --- |
| D1. All clear | Pass | No amber note and no unreachable marks on the plot |
| D2. Block it | Pass | A Wall right in front of the Doorway, outside ($15): "Wall placed!", the passing amber note "Guests can't walk to 12 places in your cinema. Leave a way in, or build a Doorway.", and above it a note that stays: "⚠ Guests can't reach 12 seats. Click to show them." It came 0.13 s after the server marked the seats (0.52 s in a second run). 6 s later only the note that stays was left. Screenshot `warning-blocked-doorway.jpg` |
| D3. Show them | Pass | Clicking the note: red boxes on the three rows inside the walls flashed three times (0.26 s on, 0.26 s off, 1.6 s in all), then went. Clicking again flashed them again. Screenshot `warning-flash.jpg` |
| D4. Leave and come back | Pass | DONE: the note went with build mode. B: it came back |
| D5. Fix it | Pass | Selected the wall and sold it (SELL +$7, then SELL +$7): "Wall sold!", and the note went in the same frame the server cleared the mark. No errors in Output |

The bar's place on the right feels right: it sits under the right thumb just
above the tabs, and in this window it covers nothing you need (with four
buttons it reaches up to y 175, well below DONE). The new ghost in the middle
is easy to find: a green box at the centre of the view. SELL's question reads
well: "Sell your seat for $25?" with KEEP and SELL +$25, and the safe button
lands where SELL was.

## Findings

1. **The land price tags can't be clicked.** The tags are BillboardGuis, and
   BuildLand's `makeTag` never sets `billboard.Active = true` (it defaults to
   false), so their buttons get no input at all: no hover, no click. While
   browsing it looks as if they work, because the click goes through to the
   floor behind the tag, which is usually the same tile, and build mode's
   floor click opens that tile's question. But with a Seat ghost out (C3's
   last check), a click on a tag goes to placing instead: "Buy this land
   first." and no question. From other angles the floor behind a tag can be
   another tile or an item. Checked both ways in Studio: with the tag as
   shipped, its button logged no events while the floor click opened the
   question; with `Active` set on that one tag (a test-only change, gone at
   the next redraw), Seat then the tag opened the question and took the
   ghost away, exactly as C3 expects. Fix: `billboard.Active = true` in
   `makeTag`. On a phone, a tap on a tag while placing would move the ghost
   instead.

   Follow-up: fixed in `02fba95` (`billboard.Active = true` in `makeTag`).
   Re-check R7 below.
2. **The far price tags crowd together and run under the HUD.** Every tag is
   136 x 62 px at any distance, so from the street view the two tags on the
   far row overlap (one hides half of the other's text), and after a turn
   (E) three far tags crowd along the top edge, partly under the cash pill
   and Roblox's top bar. A tag under the open chat window (top left) can't
   be clicked either: the chat takes the click. Screenshots
   `land-tags-and-grid.jpg`, `land-tags-after-turn.jpg`. Idea: shrink or
   hide tags far from the camera, or ones that would land under the HUD.

   Follow-up: fixed in `da3f769`. Tags keep their tappable size (shrinking
   them would make them too small to tap), but each frame, from the nearest
   tag out, a tag hides when it would reach above the top bar's row, sit
   over the open chat window, or come within 4 px of a nearer tag
   (`BuildView.visibleTags`, unit tested). Its tile keeps the gold dashes
   and a tap on its floor still asks. Re-check R8 below.
3. **The notes at the top still cover the left of the `<` button** (catalog
   finding 1), now also the warning that stays and "You need $1,678 more for
   this land." (`land-not-enough-cash.jpg`).

   Follow-up: already fixed in `c976a98`, which this test's code (`10dda19`)
   didn't have yet: in build mode the notes at the top sit under the top bar
   (`ToastController.setTopOffset`), and the warning that stays is in the
   same stack. Re-check: R1 in [PR-020-build-ui-catalog.md](PR-020-build-ui-catalog.md),
   run in the same round as the re-checks below, watching the warning too.

Notes, not bugs:

- With a mouse, reaching for ROTATE or CANCEL drags the ghost along to the
  bar's edge (it follows the pointer until the pointer is on a button), so a
  click on ROTATE turns the ghost there, not where you aimed. R on the
  keyboard doesn't have this. For PLACE this is what the step asks for.

  Follow-up: changed in `da3f769`. When the mouse reaches build mode's
  buttons, the ghost goes back to where the mouse last rested (still within
  4 px for 0.15 s, in the last 1.5 s), so ROTATE turns it, and PLACE puts
  it, where you were aiming. Re-check R9 below.
- A new ghost starts at the screen's middle, so after panning it can start on
  land you don't own and show red (it did once in step 5); it turns green as
  soon as you point at your floor.
- In D2 the note that stays came 0.13 s after the server marked the seats
  the first time and 0.52 s the second time, so "within half a second" holds
  only just.

## Re-checks after `02fba95`

Code: `feature/build-ui` @ `02fba95`, run together with the catalog log's
re-checks (/mnt/project-files/build-ui/RECHECK-c976a98.md).

| Check | How | Expect | Result |
| --- | --- | --- | --- |
| R5 | Place a seat on free floor. Click it, MOVE, put it one square over, PLACE. With it still selected, press R | Each time the server says yes: a gold square spreads out on the floor from under the seat and fades (about half a second), and the seat flashes white with a gold edge for about a third of a second. Nothing stays behind (Workspace > BuildFx is empty), no errors in Output | **Pass** (2026-12-05, on `feature/build-ui` @ `02fba95`). All three times (placed, moved one square, turned with R): a gold square (the seat's 4 x 4 footprint) appeared under the seat in the same frame as the answer and spread to 8 x 8 as it faded, gone after 0.43 to 0.45 s, and a white-and-gold Highlight on the seat, gone after 0.33 to 0.35 s. Workspace > BuildFx was empty afterwards, and Output had no errors. Screenshot `recheck-r5-pop-after-move.jpg` (the gold square round the moved seat) |
| R6 | Optional, only if Andres says buying a tile on his save is fine: buy a tile from build mode (C5) | The new tile flashes gold for about 0.7 s as the grid grows onto it | Not run: it buys land for real on Andres's save |
| R7 | C3 again: click a land price tag while browsing; then pick Seat and, with its ghost out, click a tag | Both times the tile turns gold and "Buy this land for $X?" shows with CANCEL and BUY $X; with the ghost out, the ghost goes and nothing is placed. CANCEL closes it | **Pass** (same build). The tags' BillboardGuis are now Active, and the tag's own button took the click both times (hover and press logged, the click marked as handled, so it no longer reaches the floor). Browsing: tile (1, 1) turned gold, "Buy this land for $1,688?", CANCEL and BUY $1,688. With a Seat ghost out: the same question, the ghost went, nothing placed (layout unchanged). CANCEL closed it both times; nothing bought (still 7 tiles). Screenshot `recheck-r7-tag-with-ghost-out.jpg` |

## Re-checks after `da3f769`

Code: `feature/build-ui` @ `da3f769` (`02fba95` plus far tags hidden and the
ghost going back to where the mouse rested), run right after the round above
(/mnt/project-files/build-ui/RECHECK-da3f769.md). All 62 scripts
byte-for-byte match.

| Check | How | Expect | Result |
| --- | --- | --- | --- |
| R8 | With the chat open: zoom all the way out from the street view, then turn with E three times, then zoom back in | No two tags overlap, and no tag reaches above the `<` `>` DONE row or sits on the chat window; the hidden ones come back as you zoom in. Click the floor of a tile whose tag is hidden: "Buy this land for $X?" (CANCEL, don't BUY) | **Pass**, see the note below. I measured every tag's box on screen in each view: from the street view zoomed all the way out 2 of the 7 tags showed (the far ones would reach above the top row, one would sit on the chat's corner), after each E turn 1, 4 and 4 showed, and never did two shown tags overlap, reach above the top row (y 137 on screen) or touch the chat window. Zooming in from the third turn brought back the tag that had been hidden behind its neighbour (5 shown). Clicking the floor of tile (4, 2), whose tag was hidden: "Buy this land for $1,688?"; CANCEL. Screenshot `recheck-r8-far-tags-hidden.jpg` (tags drawn without always-on-top for the capture only) |
| R9 | Seat: rest the mouse on a floor spot for a moment, then move it straight to ROTATE and click; rest on another spot, move straight to PLACE and click. Then rest, and move slowly to CANCEL taking more than 2 s | The ghost jumps back to where the mouse rested as the pointer reaches the bar: ROTATE turns it there, and PLACE puts the seat there. After the slow move it stays at the bar's edge (as before) | **Pass**. The ghost still follows the pointer across the floor to the bar (as the design says), then, in the next frame after the pointer reached ROTATE, jumped back to where the mouse had rested, and ROTATE turned it there. Resting on another spot and going straight to PLACE put the seat exactly on the rested spot. After a slow move (over 2 s, never pausing), the ghost stayed at the bar's edge. Also R7 again on this build (BuildLand changed): with a Seat ghost out, a tag opened its question and the ghost went |

Notes from these rounds, not bugs:

- On the way from ROTATE down to PLACE the pointer crosses the 8 px gap
  between the buttons, and for that one frame the ghost jumps to the bar's
  edge, then back. It flickers once; nothing else.

  Follow-up: fixed in `78eb3ca`: the box round the bar's buttons, gaps
  included, counts as over the buttons. Re-check R10 below.
- Tags that land behind the open catalog drawer at the bottom still count as
  shown (zoomed in from the third turn, three tags sat under the drawer, seen
  faintly through it). They can't be clicked there (the drawer takes the
  click); their tiles' floor still asks. Screenshot
  `recheck-r8-tags-behind-drawer.jpg`. Hiding tags whose box reaches the
  drawer's top edge, as for the top row, would tidy it.

  Follow-up: done in `78eb3ca`: a tag that reaches the catalog (open or
  down to its tabs) or the action bar hides too. Re-check R11 below.
- From the street view zoomed all the way out, with the chat open, only 2 of
  the 7 tags show; the gold dashed outlines still mark every tile for sale.
- The grid lines now sit 0.05 studs over the floor; in captures at full
  zoom-out they looked steady (a live glance while zooming is the real test).

Both rounds left Andres's save as it was: 19 layout items (the test seats and
walls sold), 7 land tiles (nothing bought), cash set back each time ($7,939,
then $7,960). DEV place saved as version 40 after `02fba95` and 41 after
`da3f769`, not published.

## Re-checks after `78eb3ca`

Code: `feature/build-ui` @ `78eb3ca` (`da3f769` plus the two notes above
fixed), run with /mnt/project-files/build-ui/RECHECK-78eb3ca.md. All 62
scripts byte-for-byte match.

| Check | How | Expect | Result |
| --- | --- | --- | --- |
| R10 | Seat: rest the mouse on the floor, move to ROTATE, then slowly down to PLACE across the gap, then back up | The ghost stays where the mouse rested the whole time, with no jump to the bar's edge between the buttons | **Pass** (2026-12-05). The ghost went back to the rested spot as the pointer reached ROTATE (one frame after it entered the bar, as before), and then stayed there while the pointer crept down across the 8 px gap to PLACE (paused twice in the gap) and back up: not one more change of position logged |
| R11 | Browsing, catalog open: zoom in and turn until a tag would sit behind the catalog; then pick Seat (the catalog slides down to its tabs) and look again; also put a tag behind the action bar | No tag shows behind the catalog, its tabs or the action bar; tags elsewhere still show. A tile whose tag is hidden still asks when you click its floor (CANCEL, don't BUY) | **Pass**. In the view where three tags had sat behind the open catalog (one turn, zoomed in a little), those three were hidden and the two others showed. With Seat picked (catalog down to its tabs, which now start 56 px from the bottom), the three were still hidden, as they would reach the tabs. Panning until a tag's box overlapped the action bar (x 1010 to 1146 against the bar from x 1100) hid that tag; browsing again (no bar) brought it back. Clicking the floor of a tile whose tag was hidden asked "Buy this land for $1,688?"; CANCEL. Screenshot `recheck-r11-tag-hidden-by-bar.jpg` |
| R7, R8, R9 again | Quick repeats on this build | As before | **Pass**. R7: with a Seat ghost out, a tag opened tile (3, 4)'s question, the ghost went, nothing placed. R8: in every view I measured (street view zoomed all the way out, one turn, zoomed in, with the bar up), no two shown tags overlapped and none reached above the top row, onto the chat window, the catalog or the bar. R9: resting on a spot and going straight to PLACE put the seat on the rested spot |

This round also left Andres's save as it was: 19 layout items (the test seat
sold), 7 land tiles (nothing bought), $7,974 (set back). DEV place saved as
version 42, not published.

## Scores

- Placing (Part B): **7/10**. Placing is the part of build mode players
  touch most (D-016), and it now behaves like a real builder: the ghost
  starts where you can see it, follows the mouse but stays put on the
  buttons, PLACE only lights when the spot is legal, red tells you why, and
  selling asks first with the buttons arranged so a double tap can't sell.
  Not higher yet: no pop or sound when something lands, and emoji pictures.
- Land (Part C): **5/10**. The grid and the gold outlines make it obvious
  where you can build and what you can buy next, but the tags themselves
  can't be clicked (finding 1) and crowd the top of the screen from far away
  (finding 2). With both fixed: about 6 to 7.
- Warnings (Part D): **6/10**. A walled-in cinema now says so, says exactly
  what is cut off, flashes it when asked, and the note goes by itself once
  fixed, so a broken layout can't go unnoticed. A sound with the warning and
  a pointer to the blocked doorway would make it a 7.
- Overall: **6/10**, as expected. Fix the tags and it's close to 7.

## State left behind

Andres's save as it was: the cashier at level 1, 7 land tiles (nothing
bought), 19 layout items (all test seats, the test screen and the test walls
sold), $7,932 (set back to what it was before the test). DEV place saved as
version 38, not published.
