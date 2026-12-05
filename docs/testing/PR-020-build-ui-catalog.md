# PR #20: Build mode UI slice 2: the catalog drawer and cards

| | |
| --- | --- |
| Code tested | `feature/build-ui` @ `6d9198c` (the build camera's code plus the catalog drawer, its cards and the WASD fix `1bdbb68`); all 59 scripts byte-for-byte match |
| Decision | D-020 (the UI plan), docs/05-UI.md 5.3, 5.4 and 5.1 step 4 |
| Tested | 2026-12-05, Claude solo in Studio (a 1278 x 607 window), on Andres's save (7 land tiles, 1 screen). Step 12 (phone emulator) is Andres's |
| Result | **Pass** on steps 1 to 11, with 1 small finding: the note at the top centre covers part of the build camera's turn-left button. No errors or "Infinite yield" warnings in Output |
| Score | **6/10**: the catalog now reads like a real game's build menu (big tabs, cards with a picture, name and price) and shows what stops you before you try, with one clear line when you tap; held back by emoji pictures, the placeholder action bar, and a phone layout nobody has checked yet |

Part A (the build camera's WASD re-check) passes: the result is R1 in
[PR-020-build-ui-camera.md](PR-020-build-ui-camera.md).

How it was checked: a client probe logged the drawer's position every
frame, each card's texts, colours and transparency, every note at the top
centre, the cash pill's moves and colours and the cash, while I pressed the
real keys and clicked the real tabs, cards and buttons.

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. It slides up | Pass | B on the plot: as the camera flew in, the drawer slid up from below the screen in 0.18 s. A dark panel across the bottom, 1262 x 164 px (30% of the 549 px game area under Roblox's top bar), 8 px from the bottom edge. Six tabs of 203 x 37 px (Counters gold, Seating, Screens, Walls, Floors, Decor) and the Counters cards. "Pick something to build, or click something you built." just above it (it goes after 3 s, like every hint there). Screenshot `catalog-open-counters.jpg`. No errors or "Infinite yield" in Output |
| 2. Cards | Pass | Each tab turned gold when clicked and showed its cards: Counters (🎟 Ticket Booth, 🍿 Snack Bar), Seating (💺 Seat $50, 💺 Row of 4 Seats $200), Screens (🎬 Cinema Screen $2,500), Walls (🧱 Wall $15, 🚪 Doorway $30, 🔲 Window Wall $25), Floors (🟥 Red Carpet $5, 🟦 Blue Carpet $5), Decor (🌿 Plant $20, 🎞 Film Poster $25, 🗑 Bin $10, 💡 Lamp $35). Cards are 93 x 103 px; every name fits on one line ("Row of 4 Seats" at a smaller size), nothing is cut off or overlapping. One screenshot per tab (`catalog-tab-*.jpg`) |
| 3. At the limit | Pass | Counters: both cards dimmed to half, a "1/1" ribbon across the top, no price. Clicking Ticket Booth: a note at the top centre, "Your cinema has its ticket booth. Tap it to move it."; no ghost, and the drawer stayed open. Screenshot `catalog-limit-note.jpg` |
| 4. Too expensive | Pass | `/setcash 10`: the cash changed 0.07 s after the command, and 0.42 s later both Seating prices turned red and their 💺 went 40% see-through. Clicking Seat: a red note "Seat: you need $40 more.", the cash pill flashed red and shook (back in place after 0.35 s), and no ghost. `/setcash 7925`: the prices were white again 0.39 s after the cash changed. Screenshot `catalog-too-expensive.jpg` |
| 5. Placing | Pass, see note 1 | Clicking Seat: the drawer slid down to its tab strip in 0.2 s with the Seat card's gold outline showing as it went, the green ghost followed the mouse, "Aim at the floor, then click or press PLACE." showed just above the tabs, and ROTATE (R), PLACE and CANCEL showed on the right. A click placed the seat ($50). A right click: the ghost went and the drawer slid back up. Clicking the seat: the drawer slid down again, "Seat" above the tabs, and MOVE, ROTATE (R), SELL +$25 and BACK on the right (y 93 to 351), well clear of the tabs (y 491). Two presses on SELL sold it and the drawer came back up. Cash: $7,925, minus $50, plus $25, plus two ticket sales in between. Screenshots `catalog-placing-seat.jpg`, `catalog-seat-selected.jpg` |
| 6. A tab while placing | Pass | With a Seat ghost out, the Decor tab: the ghost went and the drawer opened on Decor (gold). Plant: the drawer slid down with a 2 x 4 x 2 plant ghost and the Plant card outlined. Right click: browsing again, the drawer open on Decor, nothing placed |
| 7. Needs more land | Pass | 7 land tiles and 1 screen: the Cinema Screen card was a normal "$2,500" card (white price, no ribbon, not dimmed) |
| 8. The 3rd screen's card | Pass | Placed a 2nd screen on free land of mine, behind the first ($2,500). The card then showed "$12,000", dimmed, with a "📍 10 tiles" ribbon. Clicking it: "Own 10 land tiles to add Cinema Screen #3 (you own 7)." Then I selected the 2nd screen and sold it with two presses ($1,250 back), the card went back to "$2,500", and `/setcash 7925`. Screenshot `catalog-third-screen-card.jpg` |
| 9. Leave and come back | Pass | DONE: the drawer went in the same frame and the camera flew back behind my character. B again: the drawer slid up from the bottom in 0.18 s, on the Counters tab |
| 10. Away from your plot | Pass | On the next plot, 56 studs past my plot's edge, B showed a note at the top centre, "Go back to your cinema to build.", and build mode stayed closed. Screenshot `catalog-away-from-plot.jpg` |
| 11. Mouse over the drawer | Pass | With the ticket booth and the snack bar behind the open drawer, clicks on the drawer's empty space in front of them and on its background selected nothing (no selection outline, no action bar, the drawer stayed open). With a Plant picked and a green ghost on free land of mine behind the tab strip, a click on the strip's background between two tabs placed nothing (layout and cash unchanged). Six wheel notches over the drawer left the camera exactly where it was; one notch over the floor zoomed 17.8 studs as usual |
| 12. Phone | Not run | Andres's step, with Studio's device emulator. See note 3 |

No errors in Output from the game (one line from my own probe script).

The slide feels right: 0.18 s up and 0.2 s down, eased, with no jump at
the end, and the cards stay visible while the drawer goes down, so you see
the picked card's gold outline go with it.

## Findings

1. **The note at the top centre covers part of the turn-left button in
   build mode.** The notes this slice shows at the top centre (a card you
   can't add yet, and B away from your plot) are 715 px wide in the 1278 x
   607 window, and the build top bar's `<` starts 28 px before the note's
   right end (the note runs from x 281 to 996, the `<` from x 968 to 1039,
   both from y 8). The notes' screen is drawn above build mode's
   (DisplayOrder 5 against 2), so for the 3 s a note shows, its end hides
   the top left of the `<` button, right up to the arrow. Seen with all
   three card notes; screenshot `catalog-toast-over-turn-button.png`. Idea:
   in build mode, keep the note left of the top bar (a narrower note, or
   the top bar a little lower).

   **Follow-up:** fixed in `c976a98`: while you build, the notes sit under
   the top bar (`ToastController.setTopOffset`), so none covers < > DONE.
   Re-check R1.

Notes, not bugs:

1. SELL's "SURE?" does not go back to "SELL" when its 3 s to confirm run
   out. The button keeps saying "SURE? +$25", but a press after that only
   starts a new 3 s window, so it seems to do nothing. I hit it in step 5
   (my second press came about 4 s after the first); two presses 0.4 s
   apart sold the seat. This is the placeholder action bar, which the next
   slice replaces: worth checking there.
   **Follow-up:** replaced in `363d766` (slice 3): SELL now asks "Sell your
   seat for $25?" with KEEP and SELL +$25, and the question has no time
   limit. Checked by the placing test, step 8.
2. The ribbons ("1/1", "📍 10 tiles") sit over the top of the card's
   picture: the ribbon takes the top 20% of the card and the picture starts
   at 6%, so they hide the top of 🎟, 🍿 and 🎬. Fine with emoji, but real
   item pictures would lose their top.
   **Follow-up:** fixed in `c976a98`: on a card with a ribbon the picture
   moves down under it, a little smaller. Re-check R2.
3. For step 12: by the code, on an iPhone SE in landscape (about 340 px of
   game height) the drawer sits at its 136 px minimum and the tab strip at
   its 44 px minimum, but the strip's 6 px padding at the top and bottom
   leaves the tab buttons 32 px tall, under the 44 px the code aims for. In
   this window they are 37 px, which is fine for a mouse.
   **Follow-up:** fixed in `c976a98`: the tab strip is at least 56 px (44
   px buttons plus the 6 px above and below) and the drawer at least 144
   px. Re-check R3 (phone emulator: needs Andres).
4. The hint above the drawer goes after 3 s, "Aim at the floor, then click
   or press PLACE." included, even while you are still placing. A slow
   reader loses it.
   **Follow-up:** fixed in `c976a98`: while you place or move, the hint
   stays, and comes back 3 s after any other note. Re-check R4.
5. The ghost keeps following the mouse while the pointer is over the
   drawer, so it shows behind the tabs. Clicks there are ignored (step 11),
   so it does no harm.
   **Follow-up:** changed in `363d766` (slice 3): the ghost stays where it
   is while the mouse is over the catalog or any of build mode's buttons.
   Checked by the placing test, step 3.

## Re-checks after `c976a98`

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| R1 | In build mode, tap a dimmed card (Ticket Booth) so a note shows at the top | The note sits just under the top bar: <, > and DONE stay fully visible while it shows | **Pass** (2026-12-05, on `feature/build-ui` @ `02fba95`, which holds `c976a98`). In build mode the notes now start at y 86, below the top bar's buttons (which end at y 79): "Your cinema has its ticket booth. Tap it to move it." showed with `<`, `>` and DONE fully visible. The warning that stays sits there too: with the Doorway walled off, "⚠ Guests can't reach 12 seats. Click to show them." ran from y 86 to 124, clear of the `<` button. Screenshots `recheck-r1-note-under-top-bar.jpg`, `recheck-r1-warning-under-top-bar.jpg` |
| R2 | Counters tab (Ticket Booth and Snack Bar at "1/1"), then Screens (the 3rd screen's "📍 10 tiles", or any card with a ribbon) | The whole emoji shows under the ribbon (a little smaller than on the other cards); nothing overlaps the name or the price | **Pass** (same build, checked on the Counters cards). The "1/1" ribbon runs from y 441 to 460, the 🎟 and 🍿 from 462 to 489 (whole, smaller than on cards without a ribbon), the name from 490 and the price from 511: nothing overlaps (same screenshot as R1) |
| R3 | Phone emulator, iPhone SE (needs Andres): open build mode | The tab buttons are at least 44 px tall and the cards still readable | Not run: Andres's step |
| R4 | Click Seat and wait 10 s without moving the mouse; then place a seat; then right click | The hint "Point where it goes and click. R turns it." stays the whole 10 s; "Seat placed!" shows, and 3 s later the hint is back; after the right click it goes | **Pass** (same build). The hint stayed for the whole wait (18.8 s in all before I placed), "Seat placed!" showed, the hint came back 3.0 s later, and the right click took it away |

## Score: 6/10

The catalog is what you look at most while building (D-016), and it now
reads like a real game's build menu: big tabs, cards with a picture, the
name and the price, and before you try anything it shows what stops you (a
red price, "1/1", "📍 10 tiles"), then says why in one clear line when you
tap. The drawer slides quickly, gets out of the way while you place, and
clicks and the wheel on it never reach the floor or the camera behind it.
It's a 6 rather than a 7 because the pictures are still emoji, the action
bar is still the placeholder (with the stale SURE?), and nobody has seen it
on a phone yet, where the tabs may come out small. With item pictures and
the new action bar: about 7.

## State left behind

Andres's save: the cashier at level 1 (snack worker and cleaner not hired),
$7,925 (set back to what it was before step 4), layout unchanged (the test
seat and the 2nd screen were sold), 7 land tiles. DEV place saved as
version 36, not published.
