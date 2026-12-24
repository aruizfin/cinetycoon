# PR #67: Staff keep up with 4 full screens (D-068)

| | |
| --- | --- |
| PR | [#67](https://github.com/aruizfin/cinetycoon/pull/67) |
| Follows | Item 7 of Claude's MVP gap list (2026-12-24, `/mnt/project-files/playtest-2026-12-24/MVP-GAPS.md`): level 10 staff could not keep up with 4 full screens, so the 4th screen earned nothing with nobody at the counters |
| Decision | D-068 (PROPOSED): levels 1 to 5 unchanged, levels 6 to 10 add twice as much; level 10 = 80 tickets, 61 snack orders and 94 seats a minute (was 55, 41 and 64). Replaces D-022's staff numbers from level 6 up. No save change |
| Code tested | `claude/project-thread-zw38q9` at `5623892` (only `Shared.Config` and `Shared.Logic.StaffWork` change), copied onto the build Studio held at the handover: main `614d9bd` + PR 65 (code of `9e9218c`). That is main `2497f38`'s code once PR 65 merged, so the code tested equals this branch after main `2497f38` was merged in (`6441a0c`) |
| Approval | Andres's card "Test tonight, merge if it passes" (2026-12-24 08:57 UTC): copy the PR into his Studio, test on a fresh test store, never save or publish, merge once CI is green and the test passes. The coordinator handed Studio over at 09:15 UTC |
| Tested | 2026-12-24 09:18 to 09:37 UTC, by Claude, solo, one Play, on the new test store `PlayerData_staff1` (never `PlayerData_v1`) |
| Result | **Pass, with one finding from before this PR.** The new speeds show in the Staff panel and the staff work at them: at level 10 they were never the holdup on the 4-screen showcase. But only about 51 guests a minute got in, not the 76.8 that 96 seats can bring: the 12-guest ticket line also counts guests who are still walking in from the street, so it turns guests away while about 2 stand at the booth (finding 1, follow-up PR) |
| Score | **4/10**: a level 9 or 10 hire now visibly pays (51 tickets and $1,104 a minute against 45 tickets and $890 at level 8, which is about the old level 10), but on its own it does not make a 4th screen fill: the line turns a third of its guests away first |
| Expected score | None was given before the test |
| Why not higher | The fix it was for, a 4th screen that pays, only half lands until the ticket line stops counting guests on the street (finding 1); and staff speed is tuning players feel late in a session, not a reason to play |

How it was checked:

- **Code and saves.** The two scripts went in as segments checked against
  their base text (main's) and the result's length and checksum. The whole
  script listing was checked before and after against git's merge of the
  build with this PR. `PlayerData_staff1`, `PlayerData_staff2` and
  `PlayerData_playtest3` were empty (0 keys) before the test.
- **Driving it.** Dev commands sent through the chat: `/showcase` (a
  finished 4-screen cinema, 96 seats, with a balcony on Floor 2), `/menu 5`
  (every snack on the menu), `/staff 10`, later `/staff 8`. The avatar was
  parked, anchored, 300 studs above the plot, so nothing was sold by hand.
- **Probe** (Studio kit, `/mnt/project-files/staff-four-screens/studio-kit/`,
  `probe/sp-client.luau`, Client): counts every sale effect (`ServiceFx`,
  `actorUserId` 0 = staff), every seat cleaned (`CleanFx`, 0 = the cleaner)
  and every notice, and once a second samples the guests at the booth
  (`GuestsWaiting`), the snack orders, the dirty seats of all screens
  (`SeatsToClean`), SOLD OUT and the cash. Rates are a minute over a window
  between two marks.

## Steps

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Start state, copy, listing | Studio as the coordinator said; both scripts "written" from main's text; listing equals git's merge | **Pass.** Edit mode, nobody playing, no kit leftovers: 124 scripts, listing hash 837628866 on the empty `PlayerData_playtest3`, exactly as the coordinator said. `Shared.Config` written (24,122 to 24,688 bytes) and `Shared.Logic.StaffWork` written (2,402 to 2,570); store switched to the empty `PlayerData_staff1`: 124 scripts, 2122500270 = git's merge of the build with PR 67 |
| 2 | `/showcase`, `/menu 5`, `/staff 10`, avatar parked | 4 screens, 3 staff at work | **Pass.** 4 screens, 3 staff models, cash counting up |
| 3 | First 129 s at level 10 (the empty cinema filling) | Staff keep the line short | **Pass.** 59.4 tickets and 45.5 snack orders a minute, all by staff; guests at the booth 2.0 on average (8 at most), snack orders 0.5; never SOLD OUT; a Legendary arrived (the early-Legendary rule) |
| 4 | Level 10, steady (212 s, from about 2 minutes in) | Staff are never the holdup: short line, few orders, seats cleaned, never SOLD OUT | **Pass for the staff.** 51.0 tickets, 38.3 snack orders (75% of the tickets, the menu's hungry share) and 47.3 seats cleaned a minute; guests at the booth 2.2 on average (10 at most), snack orders 0.3 (2 at most), dirty seats 25.6 on average (43 at most), SOLD OUT 0 of 209 s; cash +$1,104 a minute. **But** 51 is two thirds of the 76.8 guests a minute that 96 seats bring: see finding 1 |
| 5 | Staff panel at level 8 | The new numbers | **Pass.** "Sells 60 » 70 tickets a minute", "Serves 45 » 53 orders a minute", "Cleans 70 » 82 seats a minute": `Config` levels 8 and 9 (picture 01) |
| 6 | `/staff 8` (193 s; about the old level 10 speeds, 55, 41 and 64) | Fewer sales than level 10 | **Pass.** 45.2 tickets, 33.0 snack orders and 43.3 seats a minute; guests at the booth 2.4 on average (11 at most), dirty seats 43.6 (59 at most), never SOLD OUT; cash +$890 a minute. About a minute in came "Your line is full, so guests walk away. Train your Cashier to sell faster." while about 2 guests stood at the booth (finding 1) |
| 7 | Output | No errors from the PR's scripts | **Pass.** The probe saw no warnings or errors on the client; the Play's server log held only its 3 start lines |
| 8 | End | Test store dropped, PR 67 kept on the empty `PlayerData_playtest3`; listing as computed | **Done.** `PlayerData_playtest3` 0 keys; 124 scripts, listing hash 1186780259 = main `2497f38` + PR 67 from git; Edit mode, the place never saved, the kit's pieces cleared |
| 9 | Phone, 2 players | | Andres's (nothing in this PR draws or sends anything new) |

Pictures: `/mnt/project-files/staff-four-screens/screens/` (never in the
repo). 01 the Staff panel at level 8.

## Findings

1. **A 4-screen cinema takes in only about 51 guests a minute, not 76.8**
   [MVP, from before this PR]. The ticket line holds 12 (or less in a small
   lobby), and `GuestQueue.tick` counts every guest in it, including those
   still walking in from the street. A guest drawn walking in can't buy
   until they could have walked to the booth (`GuestNpcs.holdWhileWalking`,
   10 studs a second), which on the showcase is about 12 s. So the line
   reads as full with about 12 guests on the street and 2 at the booth, and
   the rest walk away: 12 places / about 14 s each = 0.86 guests a second =
   51 a minute, as measured. The booth also sells only to the guest at the
   front, so a guest still walking holds up ready guests behind them. The
   staff stood idle part of the time, and at level 8 the notice told the
   player to train the Cashier, which helps little. The sims never saw it:
   their line holds only the guests at the booth. **Follow-up:** its own PR
   (D-070): count only the guests at the booth, keep a separate limit for
   the street, fix the notice's advice, and check the first hour with
   tools/economy-sim. The coordinator asked for it on 2026-12-24 at 09:31 UTC.
2. **The cleaner runs behind on the showcase** [watch]. Level 10 is rated 94
   seats a minute but cleaned 47 (the seats it was given: 51 guests); dirty
   seats averaged 26 (level 8: 44). It never caused a SOLD OUT here, but at
   76.8 guests a minute (after finding 1) its walking between rooms and up
   to the balcony may be the next wall. Re-measure in finding 1's test.

## Local checks

On `6441a0c` (this branch with main `2497f38` merged in): StyLua clean,
Selene 0 errors and 0 warnings (stand-in Roblox std), luau-lsp clean on both
solvers, 1,392 Lune tests pass.
