# PR #103: The Cleaner keeps up, and land and statues are easy on a phone

| | |
| --- | --- |
| PR | [#103](https://github.com/aruizfin/cinetycoon/pull/103) |
| Follows | Claude's playtest, round 4 run 3 (2026-12-25), findings 2 to 5. Finding 1 (RUN under JUMP) is [PR #100](PR-100-run-beside-jump.md) |
| Tag | [Release]: from the 3rd screen on, after about an hour of play |
| Decision | D-095 (DECIDED on Andres's card, 2026-12-26): the Cleaner's walks count toward the next seat, and one more late goal, "Train your Cleaner to Lv 8". It changes D-093 (47 goals to 48). D-068, D-071 and D-072 stand |
| Save | v20, a version bump only |
| Code tested | `40cfcbb` (156 scripts, listing 2308803931); steps 9 and 16 again with the shorter hint (4126702687) |
| Tested | 2026-12-25 23:47 to 2026-12-26 00:13 UTC, 4 plays, stores `PlayerData_polish5a` and `PlayerData_seats1`, real taps on simulated devices |
| Result | **PASS, 17 of 17.** One small fix: the won statue's hint broke over two lines on an iPhone 7 |
| Score | **5/10** |
| Expected score (before the test) | 5/10: the priciest thing a player buys does something at last, and the phone shows what the chip asks for; but only players past the first hour meet any of it |

## What was wrong

| # | Seen in the playtest | Now |
| --- | --- | --- |
| 1 | The 4th screen ($86,274 with its land) earned nothing: 49 tickets a minute before it, 42 after, 54 to 59 of 96 seats dirty. The game said "train your Cashier" | A walk to another room counts toward the next seat; the notice says "Train your Cleaner"; the chip asks for it right after the 96 seats |
| 2 | Land goals on a phone: the catalog and the hint covered most price tags | The catalog waits at its tabs: 4 or 5 of 6 tags instead of 1 or 2 |
| 3 | "Earn 5 cinema stars" opened the locked Awards shelf after a statue was placed | It opens Decor on ALL |
| 4 | Statues and new seats started red, on a wall or another seat; a won statue was forgotten once its card went | They start where they fit; BUILD wears a "!" and opens on the Awards shelf once |

Unit tests: `tests/StaffWork.spec`, `tests/TurnedAway.spec`,
`tests/BuildHud.spec`, `tests/BuildView.spec` (tags on four phone sizes),
`tests/StartSpot.spec`, `tests/StartAim.spec` (the real controller in the
starter cinema), `tests/AwardReminder.spec`, `tests/GoalChain.spec`,
`tests/GoalsSystem.spec`, `tests/ProfileSchema.spec`. The real build mode ran
outside Studio on an iPhone 7's size: land goal, buy, tab, shelf, stars.

## Studio steps

Never on `PlayerData_v1`, `PlayerData_round4a` nor `PlayerData_thumbs1`. Never
save the place.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Copy and listing | The build is main + PR #100 + this PR, by its fingerprints | **PASS.** 156 scripts, listing 2308803931 |
| 2 | A v18 test save (`PlayerData_seats1`) loads | v20, the same cinema and money, no reward paid for nothing | **PASS.** v18 to v20, 4 screens, 96 seats, its cash plus 4 hours of Welcome Back; the chip starts at goal 1, nothing paid for nothing |
| 3 | iPhone 7, a land goal: tap the chip | Catalog down at its tabs, at least 4 tags to tap, none under the hint | **PASS.** Catalog down at 253 of 375 px, 5 of 6 tags to tap, none under the hint |
| 4 | Buy a tile by its tag, then a second | "Land bought!", and the view shows the tags left | **PASS.** Both bought with one tap on the tag and one on BUY, goal done +$150. After the first 4 of 5 tags, after the second 4 of 5 |
| 5 | Tap a tab, then DONE and BUILD again | The catalog opens; BUILD opens as always | **PASS.** The Decor tab opened the catalog on its cards; DONE, BUILD: Seating, as always |
| 6 | The same goal on a Galaxy A06 (the shortest) and an iPad | As in step 3; on the iPad too | **PASS.** A06: 3 of 5 tags in the first view, all 4 after buying one. A tag the hint would cover sits above it and drops back when the hint goes. iPad: 4 of 4 |
| 7 | Seats goal with a 2nd screen without seats: pick a Row of 8 | Its ghost starts green in front of the empty screen, facing it; PLACE works at once | **PASS.** The new screen itself started green on the free land, and the row green in front of it, facing it, though the camera looked at the old room. PLACE at once |
| 8 | A lamp and a plant picked while looking at a wall | Green on the nearest free spot | **PASS.** Lamp: green right behind the new row. Plant: aimed at the wall itself, green on the square beside it, placed |
| 9 | Win an award, press LATER on its card | "!" on BUILD; BUILD opens Decor on AWARDS with the statue first and says to tap it | **PASS.** Golden Broom: "!" on BUILD while the card still stood; BUILD opened AWARDS, the broom first, "Golden Broom is yours" |
| 10 | Tap its card, PLACE | The ghost starts green in the lobby, off the lines; placed at once, "!" gone | **PASS.** Green in the middle of the lobby between the two lines, placed, "!" gone |
| 11 | BUILD again; then the chip for "Earn 5 cinema stars" | Opens as always; the chip opens Decor on ALL | **PASS.** Seating, as always; the stars chip opened Decor on ALL, with three statues waiting too |
| 12 | Rejoin with a statue not placed | "!" until the first BUILD | **PASS.** "!" on BUILD after the rejoin; the first BUILD opened AWARDS and cleared it, the second opened Seating |
| 13 | 4 screens, 96 seats, Cleaner Lv 7, Cashier Lv 8, nobody helping | The notice says "Train your Cleaner", not the Cashier |  **PASS.** At 201 s "54 of your 96 seats are dirty! Train your Cleaner to keep up." In the first minute, with every seat still clean and the line full, it said "Train your Cashier" once: right at that moment |
| 14 | Goal 38: tap the chip, train to Lv 8 | Staff menu at the Cleaner, "7 / 8"; +$1,500 once; goal 39 is Wings |  **PASS.** The chip opened Staff with the Cleaner ringed at LV 7; one tap trained them, goal done, goal 39 is Wings |
| 15 | Tickets a minute with Cleaner Lv 8 and Lv 10, 4 screens | Lv 8 about 57 (the sim), Lv 10 at least the 75 of PR #72 |  **PASS.** Lv 8: 60 a minute for 5 minutes in a row, as fast as a level 8 Cashier sells, with about 60 dirty seats, not growing. Lv 10: 80, 73, 77, 71, a mean of 75, with about 30 dirty |
| 16 | A save past the new goal (goal 40 done before) | Gets goal 38 once, then goes on where it was |  **PASS.** My own test save set back to v19 with Wings done and the new goal missing: goal 38 at 6/8, exactly +$1,500 once at Lv 8, then straight to goal 40 |
| 17 | Output | No warnings or errors from the game's scripts |  **PASS.** No warnings or errors on the server or the client in 4 plays |
| 18 | 2 players | Not needed: each owner's own staff, goals and build mode, as before |  Not run |

## Known limits

* A simulated phone is not a phone: thumbs need the real one.
* On the shortest phone (Galaxy A06) the first view shows 3 of 5 price tags:
  tags that would lie on each other wait until you drag or buy one.
* After PLACE the seats' ghost stays on the row just placed until you drag it.
* The rates of step 15 are from the showcase cinema (4 rooms, 96 seats), the
  42 a minute of the playtest from the cinema it built itself.
* The 4th screen itself still earns nothing extra at level 8: with nobody
  helping, 3 and 4 screens both sell 57.5 tickets a minute (the game's code run
  outside Studio, 2026-12-26; step 15's 60 is the same within a few tickets).
  It earns extra once the Cashier and the Cleaner are both at level 9 (66), and
  fills at level 10 (77). The first text of this PR said "the 4th screen pays":
  that was too strong. The expected score above still says so.

## Pictures

Drawn from the game's code outside Studio:
`/mnt/project-files/playtest-polish-5/pictures/polish5-drawn-iphone7.jpg`

From Studio: `/mnt/project-files/playtest-polish-5/studio/`
