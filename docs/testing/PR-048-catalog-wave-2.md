# PR #48: Catalog wave 2: 30 more things to build, 95 in all (D-043)

| | |
| --- | --- |
| PR | [#48](https://github.com/aruizfin/cinetycoon/pull/48) |
| Code tested | `claude/project-thread-21r9x7` @ `76f1352`, which is main `0918057` plus wave 2, then the fix `cd2f2b2`. Before the test Studio held main `73a454d` exactly (90 scripts, checked by length and checksum). Main `0918057` was copied in first (91 scripts), so the old save in step 1 was made by main's own code. Then the PR's 7 scripts were patched in: `BuildController`, `CatalogDrawer`, `BuildCatalog`, `BuildItems`, `CardPictures`, `IconAtlas` and `ProfileSchema`. The fix patched `BuildController` and `CatalogCards`. Every patch checked its file before and after |
| Decision | D-043, the catalog waves. There is no new decision. The item list stays PROPOSED until Andres plays it. Save v9 is a no-op migration, so an older server refuses a save that holds wave 2 items instead of dropping them |
| Tested | 2026-12-07 22:26 to 22:48 UTC and 2026-12-08 00:50 to 01:42 UTC. The pause in between was a usage limit; Studio stayed in Play on the test store. Claude played solo in Studio on two new test stores, never on Andres's save. `PlayerData_catalogw2` held a save made by main's code and loaded by this PR's code. `PlayerData_catalogw2b` held a brand-new v9 save. Andres approved the test and the picture upload on his card "Yes, test it and upload" (2026-12-07 21:23 UTC). The 2-player and real-phone steps are Andres's |
| Result | **Pass**, with 1 finding (fixed and re-checked in Studio) and 6 notes. All 30 new things were built. Guests sat on all 10 seats of the 4 new seat items. The 5 new styles swapped in place for the difference, and UNDO gave the money back. The film played on the Curtain Screen. The new walls held up a laid floor. A 200-thing cinema came back exactly after a rejoin. Output showed no errors from the game |
| Score | **7/10**: 95 things to build now. Wave 2 adds the Curtain Screen and Old Projector styles, 4 new seat items (a Cinema Bed among them), new walls, doors, a slim window, stone and grass floors, neon signs and decor, each with its own card picture. That is more ways to make a cinema look like yours, the core of the game (D-016). Held back by the same things as wave 1: decor still brings no guests or money (appeal is [Release]), the models are simple part-built shapes, and nobody has tried it on a real phone |

How it was checked:

- **Code and saves.** I listed every script before and after each copy. For each store, `PlayerData`'s store line was changed in Studio only, never committed.
- **Building.** I built the styles, swaps, floors and card taps by hand in build mode. For one of every other new item I used `place-each-w2.luau`. It runs on the client and sends the same `RequestPlace` remote build mode uses. A few quick sells, swaps and undos went through the same remotes from the client, so the server checked and charged each one as usual.
- **Reading state.** Card text, ghost labels and the status line were read from the client's GUI. The layout was read from the placed models' attributes, and the saves from the DataStore in Edit mode, test stores only.
- **Pictures.** Pages 5 and 6 were uploaded with Open Cloud as Image assets of the game's group, from the copies on Andres's PC. Those copies were checked pixel for pixel against the repo's pages first.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | **Old save**: main's code makes a save with `/showcase` (its balcony floor laid); PR 48's code loads it as v9 | **Pass.** The save loaded as v9 with all 166 things in 22 kinds, 2 floor tiles and 1 laid area. It had no lock and Output showed no errors. The balcony seats stayed on their floor |
| 2 | **Tabs, chips and cards** | **Pass.** Counters shows 9 cards and the chips ALL, TICKETS and SNACKS. Lights shows 8 cards and ALL, LAMPS, WALL and SIGNS. Screens shows 5 cards and no chips. All 30 new cards show their own picture, with no piece of a neighbour. The style you have says "1/1" where the price goes. At the 200-thing cap, cards say FULL or SWAP there. In a drawer forced to phone size (651 x 200 px, an iPhone SE held sideways), every card is 68 x 76 px. Every price pill, "1/1", FULL and SWAP fits its box, and both the chips and the cards scroll to their ends (note 2; crops `/mnt/project-files/catalog/wave2/screens/pr48-phone-drawer-*.jpg`) |
| 3 | **Styles**: Marquee Booth, Neon Booth, Neon Snacks, Curtain Screen, Old Projector | **Pass, with finding 1 (fixed).** Each counter style swapped in place and cost the difference between the two styles, and UNDO refunded it. The counters kept their 8 x 3.5 x 4 size with the top at 3.5, and each has one light. Staff kept selling at them: in 75 s, 8 tickets at the Marquee Booth and 7 snacks at Neon Snacks. The Old Projector swapped in for $450. It kept the projector's tag and parts, and its beam reaches the screen. The film played on the Curtain Screen and guests watched it. Swapping back refunded $1,500 |
| 4 | **Every other new item once** (25, `place-each-w2.luau`) | **Pass.** All 25 were placed. Guests sat on all 10 seats of the 4 new seat items: Recliner Row, Bench Row, Gamer Chair and Cinema Bed. On the bed, guests sit at the pillows. Walking through the 2 new doors was not watched (note 5) |
| 5 | **Wall swaps** and the hint's partner | **Pass.** The new walls swap with walls of the same width, at the right price. A wall of the wrong size is refused. At the 200-thing cap, the Slim Window's hint says "Aim at a short wall to swap this in." The Arch Doorway's says "Aim at a wide doorway to swap this in." |
| 6 | **Upstairs (D-044)** | **Pass.** A floor laid over the new walls holds. SELL on a wall under it is refused ("HoldsFloor"). A Hedge or Queue Belt on its own gives "NeedsSupport". A new seat item on the laid floor was not tried |
| 7 | **Save and rejoin** | **Pass.** I stopped with 200 things in 30 kinds. The save read back as v9 with 3 floor tiles, 1 laid area, $25,219 and no lock. After Play, all 200 things came back exactly, with the same layout checksum (2097182398) over every id, item, spot, turn, level, colour and finish. The laid area came back, and so did the cash. Output was clean |
| 8 | **Performance**, with 200 things | **Pass.** The server frame that runs a build action took 25.8 to 31.9 ms (sell 25.9, undo 25.8, swap 31.9). The median frame was 16.6 ms and the 95th percentile 18.0, over 1,577 frames. That is in line with wave 1's 27 to 28 ms. On the client, RenderCPUFrameTime averaged 13.9 ms (worst 20.2), with 190.6k triangles and 227 draw calls. Hiding wave 2's 198 models (670 parts) cut about 8k to 13k triangles and 12 draw calls, and render time stayed the same (note 4). Studio was in the background, drawing about 15 fps (#22) |
| R1 | **Pictures** after the upload | **Pass.** Page 5 (drawn again) is 139016569939603 and page 6 is 107319373171044. Their ids and SHA-256 are in `art/cards/atlas/uploaded.json` (`76f1352`). Every card on every tab shows its own picture |
| R2 | **Finding 1's fix** (`cd2f2b2`) | **Pass.** See finding 1 |
| 9 | **2 players and a real phone** | Not run: needs Andres. Extra test windows can't be driven remotely |

Afterwards I put main's 8 scripts back (the PR's 7 plus `CatalogCards`) and pointed `PlayerData` back at "PlayerData_v1". Listing every script again showed all 91 equal to main `0918057`, byte for byte, with nothing left in ServerStorage. Studio was left in Edit mode. Andres's own save was never loaded. The test saves stay in `PlayerData_catalogw2` and `PlayerData_catalogw2b`.

## Findings

1. **The Curtain Screen card asked for land instead of offering a swap** (fixed in `cd2f2b2`). On the 4 start tiles, the card showed the "6 tiles" pin of a 2nd screen, and a tap only said to buy land. But swapping a style onto your one screen takes no land, and the server allows it. So a new player with one screen could not try the Curtain Screen from its card. The same went for the plain Cinema Screen card when the Curtain Screen was the one placed.

   Now a style's card says SWAP whenever one more of its kind can't go in (all are in, or the next needs land) and another style is placed to swap with. It shows its price on that screen's spot of the ladder. The style you have still shows the land a 2nd screen needs. 5 new unit tests cover it (911 pass).

   Re-checked in Studio (store B, 198 things, 4 tiles; crop `/mnt/project-files/catalog/wave2/screens/pr48-fix1-screen-cards.jpg`):
   - With the Curtain Screen placed, the Cinema Screen card says SWAP, FREE.
   - A tap says "Aim at your cinema screen to swap in the Cinema Screen." Over the screen, the ghost says "Swap in Cinema Screen: +$1,500 back". The click swapped it, and the cash went up $1,500.
   - Then the Cinema Screen card shows "6 tiles", dimmed, and the Curtain Screen card says SWAP, $1,500.
   - Over empty ground, the Curtain Screen ghost says "Own 6 land tiles to add Curtain Screen #2 (you own 4)." Over the screen it says "Swap in Curtain Screen: $1,500". The click swapped it for $1,500, and UNDO gave the $1,500 back.

## Notes

1. **A swap's hint names a partner only at the cap.** Below 200 things, a wall piece places like any other. The partner hint ("a short wall", "a wide doorway") shows only when the cinema is full and a swap is the only way in. That is the design (D-031).
2. **Phone-size text is small but fits.** At phone size the SWAP ribbon's text is 10 px. The longest names (Wide Doorway, Arch Doorway, Sliding Doors) shrink to 10 or 11 px, and a picture under a ribbon is 50 x 25 px. Everything fits its box, but whether it reads well in the hand is the real phone check.
3. **Studio's own cloud save hit a rate limit.** The Output showed "Server Save Failure: PublishService AssetUpload ... 429 Rate limit exceeded for Place uploads". That is Studio saving the place to Roblox, not the game's code. The place itself was never saved during the test; that stays Andres's Ctrl+S.
4. **The triangle count sits near its budget.** 190k triangles for one full cinema is under the 200k budget (docs/15), but close. Most of it is the 20 drawn guests (about 5k each) and the island. Wave 2's own things add about 4 to 7% of it.
5. **Not watched in this test:** guests walking through the Arch Doorway and the VIP Door, and a new seat item on a laid floor. Both doors keep a 4-cell opening (`walkway = 4`), the same rule as the Doorway, and the floors tests list them with the walls that reach the ceiling. They are worth a look in Andres's playtest.
6. **The drawer drops to its tabs while you place.** The first click on the Arch Doorway card missed in this test because the drawer was down to its tabs while placing. That is how the drawer works (docs/05 5.3: down while you place, open while you browse), not a bug.

## Score

**7/10.** 95 things to build now. Wave 2 adds the Curtain Screen and Old Projector styles, 4 new seat items (a Cinema Bed among them), new walls, doors, a slim window, stone and grass floors, neon signs and decor, each with its own card picture. That is more ways to make a cinema look like yours, the core of the game (D-016). It is held back by the same things as wave 1:

- decor still brings no guests or money (appeal is [Release]);
- the models are simple part-built shapes;
- nobody has tried it on a real phone.

What would raise it: a reason to decorate (appeal that brings guests, [Release]), real meshes for the showpiece items (screens, counters, the Cinema Bed) and a real phone check: about 8.
