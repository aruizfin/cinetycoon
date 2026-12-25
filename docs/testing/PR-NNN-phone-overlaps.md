# PR #NNN: Nothing covers anything on phones (build mode and SETTINGS)

| | |
| --- | --- |
| PR | [#NNN](https://github.com/aruizfin/cinetycoon/pull/NNN) |
| Follows | PR #86's test log, "Seen on the way": at an iPhone 7's size the volume knobs touch "100%" and build mode's hint loses its first word behind the floor switch |
| Decision | None: the same buttons with the same jobs, the main one still at the bottom right. The action bar is a column on tablets and computers as before, and two columns on a phone (docs/05-UI.md 5.3). No save, server, remote or rule change |
| Code tested | (at the test) |
| Approval | Andres's card "Yes, merge all that pass" (2026-12-25 08:55 UTC) names fixes from the playtests: green checks and a passed Studio test on a test save; his own save untouched; nothing published |
| Tested | Not yet: waiting for Studio's queue |
| Result | Pending |
| Score | Pending |
| Expected score | 5/10: most Roblox players are on phones, and there the button that takes a step back was half hidden under the one that closes build mode; nobody comes back for it, but a new player on a phone no longer loses the ghost they were placing |

## What was wrong

Found by running the game's own client UI code outside Studio (every menu,
card and build state, at 9 screen sizes, with a list of what covers what),
then checked by hand in the pictures.

| Where | Sizes | Before | Now |
| --- | --- | --- | --- |
| Build mode: CANCEL, COPY or the floor tool's BACK, the top one of 4 buttons | Phones up to about 390 px of screen height | 6 px under DONE on an iPhone 7, 11 on an iPhone 14, 20 on a phone 360 px tall | Two columns; clear on all of them |
| Build mode, Paint: BACK | The same | 14, 19 and 28 px under DONE | BACK and APPLY side by side |
| Build mode upstairs: FLOOR | A phone 360 px tall | 8 px under DONE | Under DONE where it fits, else beside UNDO |
| Build mode: the hint line | All phones | Its first word behind the floor switch (up to 44 px), its last one behind HEIGHT's ▼ | Moves aside |
| SETTINGS: the volume knobs at 100% | Every size | 4 px over the "1" of "100%" on an iPhone 7, their outlines not counted | 10 px clear, and inside the row at 0% |

Clean before and after, at every size: the top bar row, the rail, the NEXT GOAL chip, the guide's card,
notices, UPGRADES, STAFF, SHOP, NAME YOUR CINEMA, WELCOME BACK!, CINEMA STARS.

## What changed

| Piece | Change |
| --- | --- |
| `Logic/BuildHud` (new, pure) | The catalog drawer's height (moved here from `Ui/CatalogDrawer`), the action bar's columns and corner, each button's spot, HEIGHT's rows, the hint line's box |
| `Ui/ActionBar` | Places its buttons from it, in one column or two |
| `Ui/FloorSwitch` | Lying down, it can go in the top bar's row |
| `Ui/CatalogDrawer` | Says where its top edge is in each state; puts the hint line where nothing stands |
| `BuildController` | Hands the boxes round. The top bar is exactly its buttons' height (it was up to 15 px taller, with the buttons in its middle), so on an iPad it sits 8 px higher |
| `Logic/MenuLayout.volumeTrack`, `Ui/SettingsPanel` | The track ends half a knob short of its number |

Unit tests: `tests/BuildHud.spec` (16): nothing covers anything and all of it is on the screen, in 7 states of build mode at 8 screens (iPhone 7, 14 and 16 Pro Max, two short Androids, iPad 9, two PC windows) and at every height from 280 to 900 px; the columns never change with the state; the main action is always at the bottom right; the hint moves before it shrinks. `tests/MenuLayout.spec` (3 more): the knob clear of its number and of the edge, and still at least 90 px to drag along. Each rule was broken on purpose once: the tests caught all 5.

## Studio steps (plan)

Kit: `/mnt/project-files/phone-fit/studio-kit/` (README there). Its probe `_G.fit` lists every pair of buttons and texts that overlap by 2 px or more, buttons whose taps land on something else, text that doesn't fit and anything off the screen; run outside Studio on the old code it finds all the overlaps above, on the new code none but the two under Known limits. Test store `PlayerData_seats1` (or a new one; never `PlayerData_v1` nor `PlayerData_round4a`). Never save the place. Sizes from code as in docs/testing/README.md, "Phone sizes": iphone_7, iphone_14, iphone_16_pro_max, samsung_galaxy_a06, samsung_galaxy_a16, samsung_galaxy_s25_ultra, ipad_9th_generation, and "default" at the end.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Copy and listing | The build is main + this PR, by its fingerprints | |
| 2 | On each size, the size of the game's area (`BuildMode.AbsoluteSize`) | At least 280 px tall, the shortest the tests cover | |
| 3 | Build mode on each size: browsing (Seating, Counters, Paint), placing a seat row, a wall and a lamp, selecting, SELL's question, moving, a land tile, Floor 2 and its floor tool | `fit.sweep` on each state: clean | |
| 4 | iPhone 7: tap CANCEL, COPY, BACK and FLOOR near their top edges | Each does its own job; build mode stays open | |
| 5 | iPhone 7: place, turn, LINE, HEIGHT ▲ ▼, floor ▲ ▼ | All work from their new places; the ghost can still be dragged | |
| 6 | A price tag on land near the new places | It keeps clear of the buttons, as before | |
| 7 | SETTINGS at 0%, 50% and 100%, a tap at each end of the bar | The knob clear of the number; the ends give 0% and 100% | |
| 8 | Every other screen on each size: HUD with the goal chip and a notice, guide card, UPGRADES, STAFF, SHOP, NAME YOUR CINEMA, WELCOME BACK!, CINEMA STARS, a banner | No overlap (a banner covers the goal chip while it shows, by design) | |
| 9 | "default" (the PC window) | One column, the floor switch standing at the left, as before | |
| 10 | Output | No warnings or errors from the game's scripts | |
| 11 | 2 players | Not needed: one player's own screen only | |

## Known limits

* A simulated phone is not a phone: thumbs need the real one.
* On a screen under 280 px of game height (a phone 320 px tall, like the
  first iPhone SE) BACK and HEIGHT still touch their neighbours, far less
  than before.
* A notice in build mode can cover HEIGHT's ▲ on a phone for the seconds it
  shows, as before (it no longer covers the floor switch too).
* A few phones show fewer Roblox buttons or more in the top bar (voice chat);
  this PR doesn't touch that row.

## Pictures

Drawn from the game's code outside Studio, before and after:
`/mnt/project-files/phone-fit/phone-build-mode-before-after.jpg`

## Score

Pending (expected 5/10).
