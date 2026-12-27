# PR #116: A slow, clear first half hour

| | |
| --- | --- |
| PR | [#116](https://github.com/aruizfin/cinetycoon/pull/116) |
| Follows | Andres's playtest of the beta (2026-12-27, 07:47 to 08:24 UTC): "it's too fast", "I can't understand what's happening" |
| Tag | [MVP] |
| Decision | D-100 (DECIDED by Andres's card "Merge it", 2026-12-27 21:55 UTC). It changes many earlier ones, D-023's 20% offline earnings among them: [37-EARLY-GAME.md](../37-EARLY-GAME.md) section 10 |
| Save | A version bump only (v22 in this branch), no new field |
| Code tested | First session: main `d91a688` + this PR's 26 scripts as of `2679d95` (166 scripts, listing `2462758834`). Second session, with five fixes: the code of `e6810a0` (166 scripts, listing `1360212334`) |
| Tested | Offline 2026-12-27: unit tests, the economy simulator, 15 games of a newcomer bot on the game's real code (8 of this version, 7 of the beta). Studio 2026-12-27, by Claude: 14:46 to 15:12 UTC (stores `PlayerData_early1` to `early4`) and 15:32 to 15:55 UTC (`PlayerData_early5`), a PC's window (1530 x 596) and a simulated iPhone 7 |
| Result | **PASS**: 12 of 12 in the first session, 8 of 8 in the second. Not tried with two players, on a real phone or by a person |
| Score | **7/10**: calm is an 8, because jobs, guests and buttons come one at a time and nobody walks away; clear is a 7, because fifteen new things in fifteen minutes is still a lot, a slow reader is still busy until the Cashier comes, and no person has played it yet |
| Expected score (before the test) | 7/10, from the bot's offline games |

## What was wrong

In the beta tickets, snacks and dirty seats all waited for the player at the
same time 59% of the first ten minutes and 78% of the next twenty, with 7
guests in line on average. The first film, the first star, the first helper
and the first Legendary all came before minute 8.

## What changed

[37-EARLY-GAME.md](../37-EARLY-GAME.md) has all of it. In short: a new cinema
draws half its crowd and grows with every ticket sold; jobs, buttons, helpers,
films and stars come one at a time; the third guest is a small creature; every
price is round; staff cost $200 to $400 and land from $1,000; a night away
pays 5%, not 20%.

## Checked offline

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The rules: crowd, patience, buttons, guide, goals, luck, prices, saves | PASS | `tests/Crowd`, `HudReveal`, `Tutorial`, `GoalChain`, `Rarity`, `Balance`, `ProfileSchema` and the rest of the suite |
| 2 | Three newcomers, 30 minutes each, against three in the beta | PASS | All three jobs waiting: 59% to 7% of minutes 1 to 10, 78% to 10% of minutes 11 to 30. Nobody leaves the line |
| 3 | Three slow readers, 30 minutes each, against three in the beta | PASS, with a limit | 41% to 34% of minutes 1 to 10, with 1 guest in line instead of 8; 76% to 19% after that |
| 4 | A quick person; the 2x pass for 40 minutes; one game of 65 minutes | PASS | 0% and 2%; 13% and 33% (beta 69% and 89%); nobody leaves before minute 55 |
| 5 | The long game | PASS | The 4th screen at about 1:50 of play (1:54), $787,500 after four hours ($750,000) |
| 6 | StyLua, Selene and both type checks | PASS | Clean |

## Studio, first session

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| S1 | The build | Main + this PR by its fingerprints | PASS. Exact, and exact again after it was taken out |
| S2 | The first second | No button but the settings gear; "STEP 1 OF 5 · 0/3" | PASS |
| S3 | The first minute | The third guest is a small creature that only wants a ticket | PASS. Bu Bu Opossum on the pavement at 0:26, sold to at 0:42, no banner |
| S4 | Buttons one by one | UPGRADES, BUILD, STAFF, the stars and SHOP when they are needed | PASS. 1:27, 2:45, 6:04, 10:11, 12:41 |
| S5 | Minutes 1 to 10 | Near the offline game | PASS. All three jobs waited 2.6% of the time, nothing to do 20%, 0.4 in line; Cleaner 7:44 (offline 7:42), Cashier 9:36 (9:11) |
| S6 | First Legendary, film and star | About minutes 8 to 10, 13 and 15 | PASS with findings. 9:20, 13:35, 14:53; findings 1 to 4 below |
| S7 | Every price on screen | Round | PASS. All menus, the build catalog and the land tags |
| S8 | `/pass DoubleCash on`, then off | Double only while it is on | PASS. +13/+14 a ticket, +27/+28 with it |
| S9 | Leave and come back | All its buttons at once, the same goal | PASS |
| S10 | A copy of an older save (goal 45, 4,508 tickets) | The full crowd, the new goals paid once, then its old goal | PASS. Paid 8.2 s apart, then its old goal |
| S11 | Nights away | 5% of what the staff earns, for 4 hours at most | PASS. `/away 300`: $2,816 for the new cinema, $47,548 for the old one (about $190,000 before) |
| S12 | iPhone 7: the first screen, UPGRADES, BUILD, SKIP | Everything fits; SKIP brings both buttons | PASS |

No error and no warning from the game's scripts in six runs.

**What it showed, and what changed after it:**

1. A second Legendary walked in 30 seconds after the first, by luck. Now none
   comes by luck between the first and the planned second one.
2. From 10:50 to 13:35 there was nothing to do: the only goal was "Sell 100
   tickets", and the Cashier sells them. Now "Hire a Snack Worker" comes
   first, then the tickets, then the star.
3. Eleven guests gave up on their snack in minutes 11 and 15, while the goals
   had the player in build mode. Now they wait 90 seconds in a new cinema,
   and the Snack Worker is there before the star.
4. "Earn your first cinema star" said "0/1 stars" until the end. Now
   "160/250 appeal".
5. SHOP now comes between the first film and the first star.

## Studio, second session, with the five fixes

One game in real time, from the first second to 16:20, played by the bot.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| T1 | The build | Main + this PR by its fingerprints, and back | PASS. Exact both ways |
| T2 | One Legendary | The first between tickets 45 and 60, no second one in this game | PASS. Ticket 54, at 8:54; none after it |
| T3 | After Soda | "Hire a Snack Worker" with the cash bar | PASS. "$142 / $400" at 11:34, hired at 12:53 (15:07 before) |
| T4 | Guests at the snack bar | Nobody gives up while the player builds | PASS. 0 in 16 minutes (11 before), with five orders waiting at 11:17 |
| T5 | The film, SHOP and the star | One at a time | PASS. 13:32, 14:25, 14:48 |
| T6 | The star goal's bar | Moves with each decoration | PASS. 160, then 210, then the star at 250 |
| T7 | The Welcome Back card | Its rule on one line | PASS. `/away 60` paid $838, 5% of $279 a minute |
| T8 | Output | No warnings or errors from the game's scripts | PASS. None, on the client and on the server |

Minutes 1 to 10: all three jobs waited 5.6% of the time, nothing to do 34%.
Minutes 11 to 16: 1.1% and 25%. The longest time without anything new or
bought was 1:59.

## Problems and rough edges

- **No person has played it.** A bot never gets bored and never misreads.
  Three or four new players, without help, would say more than all of this.
- **A slow reader is still busy** from about minute 7 until the Cashier comes
  at about 10:40.
- **The first minute is quiet**: a guest every 12 seconds.
- **With the 2x pass** "Sell 100 tickets" stands for almost five minutes.
- Not tried with two players: the crowd, the goals and the buttons are each
  player's own.
