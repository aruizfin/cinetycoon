# PR #NNN: Three finds from the round 4 playtest, run 2

| | |
| --- | --- |
| PR | [#NNN](https://github.com/aruizfin/cinetycoon/pull/NNN) |
| Follows | Claude's round 4 playtest, run 2 (2026-12-25) |
| Decision | None in the Decision Log. It changes one rule of docs/19 (PR 47): a hold no longer buys until you let go. No price, pay, speed, save, remote or Vision change |
| Code tested | (at the test) |
| Approval | Andres's card "Yes, merge all that pass" (2026-12-25 08:55 UTC) names fixes from the playtests: green checks and a passed Studio test on a test save; his own save untouched; nothing published |
| Tested | Not yet: waiting for Studio's queue |
| Result | Pending |
| Score | Pending |
| Expected score | 5/10: a new player can no longer lose nearly all their cash to one long press, and hears about a slow Cleaner before guests walk away; small fixes, nothing new to do |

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

## Studio steps (plan)

Test store: a new one, never `PlayerData_v1` nor `PlayerData_round4a`. Never
save the place.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Copy and listing | The build is main + this PR, by its fingerprints | |
| 2 | $30,720, Cashier Lv 2: hold TRAIN for 2.6 s with the mouse | Stops at Lv 6, $11,985 spent (income aside); one notice | |
| 3 | Press and hold TRAIN again | It goes on, and stops again at half of the cash left at that press | |
| 4 | Tap TRAIN with cash for one level only | It buys the level | |
| 5 | Hold BUY on an upgrade that is cheap for the cash | Keeps buying, as before, to MAX or the menu's close | |
| 6 | 3 screens, 72 seats, Cleaner Lv 3, Cashier Lv 8 | The falling-behind notice, with the right numbers, before or without guests walking away | |
| 7 | Train the Cleaner | No notice for a minute; none once it keeps up | |
| 8 | A dirty backwards row beside a screen just placed with no seat of its own | The sign asks for no cleaning; STAFF's Cleaner card counts the row | |
| 9 | Turn the row round | The sign counts it | |
| 10 | Output | No warnings or errors from the game's scripts | |
| 11 | 2 players | Not needed: each owner's own notices and seats, as before | |

## Known limits

* A hold that stops this way spends up to half the cash. A player who wants
  all of it presses twice or more.
* There is still no undo for a level.

## Score

Pending (expected 5/10).
