# PR #98: Three finds from the round 4 playtest, run 2

| | |
| --- | --- |
| PR | [#98](https://github.com/aruizfin/cinetycoon/pull/98) |
| Follows | Claude's round 4 playtest, run 2 (2026-12-25) |
| Decision | None in the Decision Log. It changes one rule of docs/19 (PR 47): a hold no longer buys until you let go. No price, pay, speed, save, remote or Vision change |
| Code tested | main 0a9dcd9 (PRs #88 and #97 in) + this PR, 148 scripts, listing 2621117749 |
| Approval | Andres's card "Yes, merge all that pass" (2026-12-25 08:55 UTC) names fixes from the playtests: green checks and a passed Studio test on a test save; his own save untouched; nothing published |
| Tested | 2026-12-25, 16:32 to 16:50 UTC, in Andres's Studio by Claude over the Studio MCP, on the test store `PlayerData_seats1` |
| Result | **Pass, 10 of 10 steps.** No fix needed |
| Score | **5/10** |
| Expected score (before the test) | 5/10: a new player can no longer lose nearly all their cash to one long press, and hears about a slow Cleaner before guests walk away; small fixes, nothing new to do |

## What was wrong

| # | Seen in the playtest | Now |
| --- | --- | --- |
| 1 | Holding TRAIN for 2.6 s took the Cashier from Lv 2 to 8 and spent $29,063 of $30,720, with no warning and no way back | A hold stops once it has spent half the cash there was at the press: Lv 6, $11,985. A notice says "Holding stops at half your cash. Press again to go on." Its first level is always bought, as with a tap |
| 2 | 56 of 72 seats were dirty, and the notice about the Cleaner came minutes later | It comes as soon as the dirty seats would take the Cleaner longer than a 75 s show: "56 dirty seats! Your Cleaner cleans 22 a minute. Train your Cleaner to keep up." |
| 3 | A new screen said "8 SEATS TO CLEAN" before it had a seat: a backwards row in the next room was counted for it | A screen's sign counts only seats that see it. The Cleaner's card still counts every dirty seat |

The playtest's report suggested another rule for find 1: stop when the next
level costs more than half of the cash left. It would have spent $18,955
(62%) in the same press, because the cash left shrinks with each level.
Counting from the press spends 39%, and is easier to say in one line.

## What changed

| Piece | Change |
| --- | --- |
| `Logic/HoldToBuy.withinShare`, `Ui/UpgradesPanel` | The half-of-your-cash limit and its notice. The hold is the client's own; the server still checks and sells one level at a time |
| `Logic/TurnedAway.behind`, `fallingBehind`, `Systems/BoxOffice` | The falling-behind notice. It counts as the "train your Cleaner" advice, so the two together show twice at most until something changes (docs/20) |
| `Logic/Showtimes.trashCount`, `trashTotal`, `Systems/Shows` | The sign's count, and the owner's own count for the Cleaner's card |

Unit tests: `tests/HoldToBuy.spec`, `tests/TurnedAway.spec`,
`tests/Showtimes.spec`. Played through the real `Showtimes` with modeled
staff, the notice comes 94 s after the Cashier's training in the playtest's
cinema instead of 200 s, and never in cinemas whose Cleaner keeps up. The
real UPGRADES and STAFF menu run outside Studio: the same 2.6 s press buys
4 levels for $11,985, a second press goes on.

## Studio steps

Never on `PlayerData_v1` nor `PlayerData_round4a`; the place was not saved.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Copy and listing | The build is main + this PR, by its fingerprints | Pass. 148 scripts, listing 2621117749, as worked out from the branch |
| 2 | $30,720, Cashier Lv 2: hold TRAIN for 2.6 s with the mouse | Stops at Lv 6, $11,985 spent (income aside); one notice | Pass. Lv 3, 4, 5, 6 in 1.3 s for $1,577 + $2,286 + $3,315 + $4,807 = $11,985, then it stopped by itself with the button still held down. One notice: "Holding stops at half your cash. Press again to go on." |
| 3 | Press and hold TRAIN again | It goes on, and stops again at half of the cash left at that press | Pass. $18,945 at the press: Lv 7 for $6,971, then it stopped again (Lv 8 costs $10,107), with the notice |
| 4 | Tap TRAIN with cash for one level only | It buys the level | Pass. A tap bought Lv 8 for $10,107 with $11,991 in hand |
| 5 | Hold BUY on an upgrade that is cheap for the cash | Keeps buying, as before, to MAX or the menu's close | Pass. Popcorn from $500,000: Lv 1 to MAX (10 levels, $4,534) in 3.2 s, no notice |
| 6 | 3 screens, 72 seats, Cleaner Lv 3, Cashier Lv 8 | The falling-behind notice, with the right numbers, before or without guests walking away | Pass, in a bigger cinema than planned: the `/showcase` one, 4 screens and 96 seats. 60 s after the last training: "28 dirty seats! Your Cleaner cleans 22 a minute. Train your Cleaner to keep up." That is 76 s of work, just over a 75 s show. The numbers were the server's own |
| 7 | Train the Cleaner | No notice for a minute; none once it keeps up | Pass. Trained to Lv 4: quiet for 84 s (never sooner than 2 minutes after the last notice), then "89 dirty seats! Your Cleaner cleans 28 a minute...". Trained to Lv 8 (70 a minute): dirty seats fell from 83 to about 50, and in the next 2 min 20 s the only notice was the Cashier's ("Your line is full...") |
| 8 | A dirty backwards row beside a screen just placed with no seat of its own | The sign asks for no cleaning; STAFF's Cleaner card counts the row | Pass. A row of 8 that saw no screen, by the 2nd screen, which had no other seat: with its 8 seats dirty the screen's sign showed no cleaning line, and the Cleaner's card counted them (15 = 8 + 7 of screen 1) |
| 9 | Turn the row round | The sign counts it | Pass. Turned round while dirty: the sign said "8 SEATS TO CLEAN" at once |
| 10 | Output | No warnings or errors from the game's scripts | Pass. No warnings or errors |
| 11 | 2 players | Not needed: each owner's own notices and seats, as before | Not run |

## Seen on the way (not from this PR)

* The first try at step 8 used a row with its back to the 2nd screen but
  turned toward the first one, in the next room: it counts as seeing that
  one, through the wall, and gets its guests and its sign. Walls have never
  counted for who sees what (docs/07-SHOWTIMES.md, rule 3).

## Pictures

`/mnt/project-files/playtest-polish-4/`: `studio-hold-stops-at-half.jpg`,
`studio-cleaner-notice.jpg`.

## Known limits

* A hold that stops this way spends up to half the cash. A player who wants
  all of it presses twice or more.
* There is still no undo for a level.

## Score

**5/10**: One long press can no longer spend nearly all of a new player's cash, and the game says the Cleaner is too slow as soon as a whole show won't be enough to clean up, instead of minutes later. Small fixes that stop two bad moments; nothing new to do, so no reason to play or come back.

**What would raise it:** an undo for the last level bought, and seeing a new
player train the Cleaner because of the notice: about 6.
