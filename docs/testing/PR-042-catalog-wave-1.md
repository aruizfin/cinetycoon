# PR #42: Catalog wave 1: 30 new items, counter styles, Lights tab, chips and card pictures (D-043)

| | |
| --- | --- |
| PR | [#42](https://github.com/aruizfin/cinetycoon/pull/42) |
| Code tested | `claude/project-thread-21r9x7` @ `2cde7e9`, which is main `19de6d3` plus wave 1. Then each fix was added as it was made: `4f5a231`, `f06e6e0`, `9adf983` (the picture ids) and `e8d716d`. Before the test Studio held main `19de6d3` exactly (82 of 82 scripts, checked by length and checksum). The PR's 10 scripts were patched in: 9 changed, plus the new `Shared.Logic.CardPictures`. The fixes added `FloorSwitch`, `Staff` and `PaintPalette`, so 13 scripts in all at `e8d716d`. Every patch checked its file before and after. For the test only, `PlayerData` saved to a new store, `PlayerData_catalogtest` |
| Decision | D-043, the catalog waves. The item list stays PROPOSED until Andres plays wave 1. Counter styles were DECIDED 2026-12-07 04:50 UTC on Andres's card "Styles now, more counters later". Plan: [docs/21-CATALOG-EXPANSION.md](../21-CATALOG-EXPANSION.md) |
| Tested | 2026-12-07, about 10:15 to 11:06 UTC. Claude played solo in Studio on a brand-new test save. Andres approved the test and the picture upload on his card "Yes, test it and upload" (05:26 UTC). The 2-player and real-phone steps are Andres's |
| Result | **Pass**, with 4 findings, all fixed and re-checked in Studio, and 6 notes. Every new item was placed. Guests sat in all 6 new seat types. The 4 counter styles swapped in place for the right price. They refunded and came back with UNDO, and they survived a rejoin. The 5 picture pages were uploaded and approved, and all 65 cards show their own picture. Output showed no errors |
| Score | **7/10**: Building is the core of the game (D-016), and this wave nearly doubles what you can build: 65 items, each card showing a picture of the real item, counter styles that swap in place, a Lights tab, and chips that keep the big tabs tidy. A cinema can now look like its owner's. Held back by blocky part-built models, decor that doesn't pay yet (appeal is [Release]), small pictures on cards with a ribbon, and a phone check nobody has done |

How it was checked:

- **Code and save.** I listed every script, then patched in the PR's scripts. I pointed `PlayerData` at the test store, so the first Play made a brand-new v7 save with the starter cinema.
- **Building.** I built the counters, chips, swaps and drags by hand in build mode. For one of every other new item I used `place-each.luau`. It runs on the client and sends the same `RequestPlace` remote build mode uses.
- **Server checks.** `check-counters.luau` read the snack machines' heights on the swapped counters. A Heartbeat log measured the server's frame time around build actions.
- **Dev commands.** `/setcash 50000`, `/staff 3`, `/menu`, `/guests 20` and `/skip`, typed in the chat box.
- **Upload.** The 5 pages on Andres's PC were checked pixel for pixel against the repo's pages. They were uploaded with Open Cloud as Image assets of the game's group, and their moderation was read back.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | **New save** on the test store | **Pass.** A v7 profile and the starter cinema, with no errors in Output. (The floors PR #43 merged first and took v7, so this PR's save is v8 on main: the same no-op migration, numbered after the floors one.) |
| 2 | **Tabs and chips** | **Pass on PC, with finding 1 (fixed).** There are 8 tabs, and the Lamp is in Lights. Chips show on Seating, Walls, Floors and Decor only. A chip filters the cards, and it stays picked when you switch tabs and back. The device emulator was not driven (note 6) |
| 3 | **Counter styles** | **Pass, with findings 2 and 3 (fixed).** Retro Kiosk swapped into the Ticket Booth in place for $750. A hand sale still paid $5, and a level-3 cashier served from the kiosk. Candy Stand on the snack bar kept its popcorn machine, and after `/menu` the snack machines stood on the counter's top (3.50). UNDO right away gave back the old style and the $750. Glass Booth over the kiosk cost the difference, $1,750, and its label said so. Diner Counter cost $2,500, with its machines at 3.50. Swapping each back to the Ticket Booth and the Snack Bar refunded $2,500. The styles came back after a rejoin |
| 4 | **Every other new item once** (26) | **Pass.** All 26 were placed and look like their card pictures. Guests sat in all 6 new seat types: Row of 8 Seats, Classic Seat, Classic Row, Stadium Seat, Stadium Row and Love Pod. Guests walked through the Exit Door set in a wall line at z = 20 (note 4). Drags worked: Glass Railing (2), String Lights (2) and a Marble area (9) |
| 5 | **Wall swaps** | **Pass.** Panel Wall into a Wall cost $10, and back gave $10. Exit Door into a Wall cost $25. The Sliding Doors are 6 wide, so they don't swap into a 4-wide Wall, as designed (note 5) |
| 6 | **Save and rejoin** | **Pass.** Stop, then Play: the same 53 things (layout checksum 112257866), the same cash ($50,890) and the counter styles. No errors |
| 7 | **Performance**, with everything placed | **Pass.** The server frame that runs a build action took 27.8 ms for a place and 27.0 ms for a sell, against a median frame of 16.9 ms (95th percentile 18.3). That is in line with the 25 to 38 ms measured on the showcase cinema before floors. On the client, RenderCPUFrameTime averaged 14.0 ms (worst 22.2 ms), with 181k triangles and 210 draw calls. Studio was in the background, drawing about 15 fps (#22) |
| 8 | **Upload** of the 5 card picture pages to the group | **Pass.** Page 1 is 74402625767104, page 2 79247574074359, page 3 76875575117598, page 4 71943700636817 and page 5 90758678336197. All 5 passed Roblox's moderation. Each is recorded in `art/cards/atlas/uploaded.json` with the SHA-256 of the repo's page (`9adf983`) |
| R1 | **Pictures** | **Pass, with finding 4 (fixed).** Every card shows its own picture, crisp, none shifted to the next cell: Counters 6, Seating 14, Screens 3, Walls 17 (plus the Room card's icon), Floors 9, Lights 5 and Decor 11, 65 in all. The Walls tab's last 2 cards could not be reached until `e8d716d`. Sheet of every tab: `/mnt/project-files/catalog/screens/pr42-r1-card-pictures.jpg` |
| 9 | **2 players and a real phone** | Not run: needs Andres. Extra test windows can't be driven remotely |

Afterwards I put main's scripts back, removed `CardPictures` and pointed `PlayerData` back at "PlayerData_v1". Listing every script again showed all 82 equal to main `19de6d3`, byte for byte. Andres's own save was only read, after the test: still v6 with 27 items and no lock, last written at 04:28 UTC, before the test began. The test save stays in `PlayerData_catalogtest`, where wave 2's test can load it to check the migration.

## Findings

1. **The floor switch covered the Counters tab when chips showed** (fixed in `4f5a231`). The screen was 549 px tall with the chat open. The chip row makes the catalog taller, and the ▲/▼ floor switch kept its full size, so it hung over the leftmost tab. Now the switch measures the band between the chat and the open catalog's top edge (`CatalogDrawer.openTop`). Its buttons shrink down to the smallest tap size, and below that it lies down in a row. It also stays put while the catalog slides down to its tabs and back. Re-checked: 53 px buttons, sitting at 158 to 311 px, with no overlap. It is full size again on tabs without chips. The row layout was checked by forcing narrow bands.
2. **After a counter swap, build mode stayed in placing** (fixed in `f06e6e0`). The style was still picked, so a second click tried to swap again. Now a counter or screen style that swaps in goes back to browsing, the same as placing a counter (docs/05 5.5). A door or window style stays picked for the next wall. Re-checked.
3. **Staff name tags hid under the tall counter roofs** (fixed in `f06e6e0`). The Glass Booth and the Diner Counter stand taller than the plain counter (the booth is 8.6 studs). The worker's name tag sat inside the roof. Now `Staff` lifts the tag 0.4 studs clear of the counter's top. Re-checked: the cashier's tag shows above the BOX OFFICE sign (note 2).
4. **The card row could not scroll to its last cards** (fixed in `e8d716d`). The cards, the chips and the paint chips are sized by their row's height, as a scale. A ScrollingFrame's `AutomaticCanvasSize` does not count such children, so the canvas stayed as wide as the screen. On the Walls tab, 18 cards on a 1530 px screen hid Round Column and Stairs, with no way to reach them. On a phone it would hide many more cards and chips. The bug has been in the drawer since slice 2 (#20), but no PC tab overflowed until this wave. Now each row's canvas follows its `UIListLayout`. The scroll bars lie over the padding, so a bar that appears never shrinks the cards. Re-checked:
   - the mouse wheel scrolls the Walls cards to Stairs;
   - in a drawer forced to 640 px wide, the chips and the cards both scroll to their ends (`/mnt/project-files/catalog/screens/pr42-finding4-narrow-drawer.jpg`);
   - the Paint tab looks as before;
   - the Upgrades panel's list, which grows in the other direction, already scrolled.

## Notes

1. **Cards show a style's own price; the ghost shows what you pay.** The Glass Booth's card says SWAP $2,500. Over a Retro Kiosk, the ghost says the swap costs $1,750, the difference. That is the design in docs/21.
2. **The raised name tag can touch the sign.** From a low camera, the cashier's tag touches the top of the Glass Booth's BOX OFFICE sign. It is readable, so it is left as is.
3. **Pictures are small on cards with a ribbon.** On cards with a ribbon (SWAP, 1/1, FULL, a land pin), the picture moves under the ribbon at 28% of the card's height: 27 px on this 607 px screen, against 46% without one. That layout comes from the slice 2 test (#20, `c976a98`). With counter styles, every Counters card now has a ribbon. It is readable, and a bigger picture under the ribbon is a small [Release] polish.
4. **Guests took a side path at the Exit Door.** Some guests walked round the end of the test's wall line, over land the cinema doesn't own, instead of through the Exit Door. The guest path code allowed that before this PR. It is not a change here.
5. **Drags and door sizes behave as designed.**
   - A drag that starts at the owned land's edge reports "1 can't go". The first piece is centred on the start cell and reaches into unowned land.
   - The Sliding Doors (6 wide) can't swap into a Wall: only same-size wall pieces swap (D-031).
6. **The phone layout is unchecked.** The emulator was not driven over MCP. Instead, the floor switch's bands and a 640 px drawer were forced from a script. A real phone is Andres's step.

## Score

**7/10.** Building is the core of the game (D-016), and this wave nearly doubles what you can build: 65 items, each card showing a picture of the real item, counter styles that swap in place, a Lights tab, and chips that keep the big tabs tidy. A cinema can now look like its owner's. It is held back by:

- blocky part-built models;
- decor that doesn't pay yet (appeal is [Release]);
- small pictures on cards with a ribbon;
- a phone check nobody has done.

What would raise it: wave 2 (30 more items, 95 in all), a reason to decorate (appeal that brings guests, [Release]) and a phone check: about 8.
