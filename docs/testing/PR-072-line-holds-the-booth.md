# PR #72: The line holds the booth, the cleaner cleans where guests wait and the top cleaner walks faster (D-070, D-071, D-072)

| | |
| --- | --- |
| PR | [#72](https://github.com/aruizfin/cinetycoon/pull/72) |
| Follows | Finding 1 of PR #67's Studio test: a 4-screen cinema with level 10 staff took in about 51 guests a minute of the 76.8 its 96 seats bring, because the 12-place ticket line also counted guests still walking in from the street |
| Decisions | All three DECIDED by Andres's card "Merge both" (PR 71 and PR 72), 2026-12-24 22:58 UTC. D-070: only guests at the booth take the line's places; guests set off from the street as the booth's pace makes room (at most 32 on their way); a guest who walks in to a full line walks out (a star never); "Train your Cashier" only while the booth's line is full. D-071 (added after run 1): of the seats guests hold, the cleaner cleans the nearest first; a held seat whose trash is two shows old goes first. D-072 (added after run 2): the cleaner walks 1.6 studs a second faster a level from level 6, up to 24 at level 10; levels 1 to 5 keep 16. No save change |
| Approval | Andres's message of 2026-12-24 08:55 UTC ("Approve everything ... go"), passed on by the coordinator with each Studio handover (10:13 UTC run 1, 11:24 UTC run 2, 11:50 UTC run 3): test on a fresh test store, never save or publish, don't merge until Andres decides on D-070, D-071 and D-072. Merge: Andres's card "Merge both" (PR 71 and PR 72), 2026-12-24 22:58 UTC |
| Tested | Run 1: 2026-12-24 10:16 to 10:40 UTC; run 2: 11:27 to 11:47 UTC; run 3: 11:58 to 12:22 UTC. By Claude, solo, on fresh test stores (`PlayerData_line1`, `PlayerData_line2`, `PlayerData_line3`; never `PlayerData_v1`) |
| Result | **Pass on run 3** (D-070 + D-071 + D-072): a 4-screen cinema with level 10 staff sold **75.2 tickets a minute from minute 10 to 16** (pass bar about 67 of the 76.8 its seats bring; run 2 58.6; main's code 49.9 in run 1) and was never SOLD OUT in 16 minutes; 60 fps on the client and the server; 0 errors. Runs 1 and 2 missed the bar after a good start, and each led to a fix: D-071 after run 1, D-072 after run 2 |
| Score | **5/10**: a 4-screen cinema with top staff now sells nearly every seat it has, so the 4th screen and a fully trained staff pay off as the economy promised (cash +$1,581 a minute against $1,097 for main's code in run 1), but players only get there after about 2.5 hours (the 4th screen) and top staff later still, and nothing changes in the first hour |
| Expected score | **5/10**, given before the test (in the PR) |
| Why not higher | It fixes a late-game number, which players feel as "my cinema works", not as a reason to play or share. The one change they can see, a top cleaner walking as fast as they do, may look like skating: its walk animation doesn't speed up (not checked here). To raise it: speed up the staff walk animation with the walk, and show which worker is the hold-up before players have to read a notice |

How it was checked:

- **Code and saves.** The scripts went in as segments checked against their
  base text and the result's length and checksum (kit
  `/mnt/project-files/staff-four-screens/studio-kit-72/`). The whole script
  listing was checked before and after against git's merge of the build with
  this PR. Each test store was empty (0 keys) before its Play.
- **Driving it.** Dev commands sent through the chat: `/showcase` (a finished
  4-screen cinema, 96 seats, with a balcony on Floor 2), `/menu 5`,
  `/staff 10`. The avatar was parked, anchored, 300 studs above the plot, so
  nothing was sold or cleaned by hand.
- **Probe** (`probe/sp72-client.luau`, Client): counts every sale effect
  (`ServiceFx`, `actorUserId` 0 = staff), every seat cleaned (`CleanFx`, 0 =
  the cleaner), every notice and every grumpy face (a walk-out), and once a
  second samples the guests at the booth (`GuestsWaiting`), the dirty seats
  (`SeatsToClean`), SOLD OUT and the cash. A second probe followed the
  Cleaner's model once a second (studs walked, seconds moving). Frame rate:
  `tools/perf-probe.luau` on the client and the server.

## Run 1: D-070 alone (main `0ed747b` + the branch at `aa6635a`)

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Start state, copy, listing | Studio as the coordinator said; 5 scripts written; listing = git's merge | **Pass.** Edit, nobody playing: 128 scripts, listing hash 3054067608 on the empty `PlayerData_playtest3`, as the coordinator said. BoxOffice, GuestNpcs, Config, GuestQueue and TurnedAway written; 3143711532 = git's merge (`c8cd1e5`) on `PlayerData_playtest3`; store switched to the empty `PlayerData_line1` (1637921177) |
| 2 | `/showcase`, `/menu 5`, `/staff 10`, avatar parked | 4 screens, 3 staff at work | **Pass** |
| 3 | Level 10, the first 186 s after warm-up | Tickets toward 76.8 a minute | **Pass.** **76.3 tickets** a minute (PR 67: 51.0), 55.6 snack orders, 40.4 seats cleaned; guests at the booth 4.0 on average (10 at most); 0 walk-outs; cash +$1,420 a minute. Dirty seats climbed from 16 to 87 |
| 4 | Frame rate with the most guests on their way | Same as before | **Pass.** Client 59.9 fps, frame p99 19.9 ms (max 23.9, none over 25 ms), render CPU 12.4 ms, 224k triangles, 20 guests + 31 seated figures + 3 staff drawn, this game's scripts 0.055 ms a frame. Server 59.9 Hz, heartbeat 0.21 ms, ours 0.084 ms, worst frame 21.1 ms |
| 5 | Level 10, the next 5 minutes | Holds | **Fail.** The cleaner fell behind (33.6, 27.8, 31.1 seats a minute in three windows of about 100 s); the cinema went SOLD OUT on dirty seats 55, 80 and 72 s of each ~110; tickets 39.0, 27.8, 31.1 a minute; 2 walk-outs. Over 506 s: 48.5 tickets and $971 a minute |
| 6 | Main's code, same scene (copied back, same store) | The baseline | 54.1, 46.7, 52.2, 49.2, 48.5 tickets a minute over 626 s (49.9 average, $1,097 a minute), never SOLD OUT. Its cleaner also slid: 48.7 to 24.3 seats a minute, dirty seats 70 to 91 after 8 minutes. Cleaner probe (60 s): 24 seats, 811 studs walked (34 a seat), moving 51 of the 60 s |
| 7 | Output | No errors | **Pass.** 0 client warnings or errors |
| 8 | End | Studio back to the start build | **Done.** `PlayerData_playtest3` 0 keys; 128 scripts, 3054067608 (main `0ed747b`); Edit, never saved, the kit's pieces cleared |

**Run 1 finding: the cleaner can't keep up with a full 4-screen cinema**
[MVP]. Level 10 is rated 94 seats a minute (D-068) but a seat takes about
2 s of walking at 16 studs a second: it walked 34 studs a seat because
`Showtimes.nextToClean` sent it to the seat of each guest who held a ticket,
oldest trash first, across rooms and up to the balcony. With D-070 letting in
all 76.8 guests a minute, the trash outran it within 3 minutes and the screens
went SOLD OUT on dirty seats. Main's code hides it only because fewer guests
get in. Fix: D-071 (order only, no speed change), tested in run 2. A cleaner
sim of the showcase (real rules, walking cleaner; project files
`staff-four-screens/cleaner-sim/`) matched run 1 (35.5 tickets a minute) and
gave 66.7 with D-071.

## Run 2: D-070 + D-071 (main `0ed747b` + PR 71 `b17da2d` + the branch at `c910f14`)

Same scene and probes as run 1, plus the cleaner probe from the start
(`probe/cleaner-client.luau`: the Cleaner's position every 0.5 s).

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Start state, copy, listing | Studio as the coordinator said; 8 scripts written; listing = git's merge | **Pass.** Edit, nobody playing: 128 scripts, 4143051731 (main `0ed747b` + PR 71 `b17da2d`) on the empty `PlayerData_playtest3`. BoxOffice, GuestNpcs, Shows, Staff, Config, GuestQueue, Showtimes and TurnedAway written; 3334541657 = git's merge on `PlayerData_playtest3`; store switched to the empty `PlayerData_line2` (1940297199) |
| 2 | Level 10, the first 6.7 minutes | Tickets toward 76.8 a minute, the cleaner keeps up | **Pass.** 75.9, 75.6 and 75.9 tickets a minute in three windows of about 115 s (75.8 over 6.7 min); 53.7, 52.3 and 59.3 seats cleaned a minute; the cleaner walked **11.3 studs a seat** (run 1: 34) and was moving 98 to 100% of the time; SOLD OUT 1 s of 114 in the third window |
| 3 | Level 10, minutes 6.7 to 14.4 | Holds about 67 tickets a minute (the pass bar) | **Fail.** The trash outran the cleaner once the dirty seats passed about 64: 53.0, 64.5, 53.0 and 62.3 tickets a minute in four windows of 90 to 145 s, SOLD OUT on dirty seats 49, 10, 35 and 31 s of them; 1 walk-out. From minute 10: **58.6 tickets a minute**, SOLD OUT 27% of the time. The whole level 10 run: 65.8 tickets and 57.1 cleans a minute |
| 4 | Level 8 (`/staff 8`), 209 s | Fair notices | **Pass.** 51.1 tickets and 51.7 cleans a minute; 11 walk-outs (10 in the first window, while the line settled); the notices said the right thing ("Dirty seats stop sales... train your Cleaner"; "Your line is full... Train your Cashier" with 12 at the booth). A Mythic Golden Pellicano arrived |
| 5 | Frame rate | Same as before | **Pass.** Client 59.9 fps, frame p99 20.96 ms (max 26.3, 2 frames over 25 ms), render CPU 12.17 ms, 227k triangles, 19 guests + 50 seated figures + 3 staff drawn, this game's scripts 0.063 ms a frame. Server 59.9 Hz, heartbeat 0.29 ms, ours 0.090 ms |
| 6 | Output | No errors | **Pass.** 0 client warnings or errors |
| 7 | End | Studio back to the start build | **Done.** Copy-back written for all 8 scripts, store back to `PlayerData_playtest3` (0 keys), 128 scripts, 4143051731; Edit, never saved, the kit's pieces cleared |

**Run 2 finding: at 16 studs a second a top cleaner can't clean 76.8 seats a
minute however short its walks** [MVP]. D-071 cut the walk to about 10 studs
a seat, but every seat still costs its walk at 16 studs a second plus about
0.4 s while the cleaner picks the next one on the server's next tick: about
1.0 s a seat, so about 57 to 60 seats a minute, under the 76.8 its guests
leave. The rate (94 a minute at level 10, D-068) never binds. A cleaner sim
calibrated to this run (same rules, ticked like the server; 75.0 / 63.2 /
58.7 tickets a minute in minutes 1-6 / 6-10 / 10-16, Studio 75.8 / about 60 /
58.6) gave level 10 75.0 tickets a minute from minute 10 at 24 studs a
second (66.3 at 20, 71.5 at 22). Fix: D-072, tested in run 3.

## Run 3: D-070 + D-071 + D-072 (main `0ed747b` + PR 71 `b17da2d` + the branch at `ae2ec32`)

The last run (the coordinator, 11:47 UTC: same pass bar; if it misses, stop
and leave PR 72 out of the build). Same scene and probes as run 2.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Start state, copy, listing | Studio as the coordinator said; 9 scripts written; listing = git's merge | **Pass.** Edit, nobody playing: 128 scripts, 4143051731 (main `0ed747b` + PR 71 `b17da2d`) on the empty `PlayerData_playtest3`; `PlayerData_line3` 0 keys. BoxOffice, GuestNpcs, Shows, Staff, Config, GuestQueue, Showtimes, StaffWork and TurnedAway written; 2659438595 = git's merge (scratch `7998662`) on `PlayerData_playtest3`; store switched to `PlayerData_line3` (1209041536) |
| 2 | `/showcase`, `/menu 5`, `/staff 10`, avatar parked | 4 screens, 3 staff; the cleaner walks 24 studs a second | **Pass.** Tags CLEANER, SNACK BAR and CASHIER Lv 10; the Cleaner's Humanoid WalkSpeed 24, the other two 16 |
| 3 | Level 10, the first 10 minutes | Tickets toward 76.8 a minute, the cleaner keeps up | **Pass.** 72.6 (the first minute), 76.8, 76.7, 76.3, 74.0 and 77.0 tickets a minute in windows of 62 to 137 s: **75.8 over 10 minutes**, never SOLD OUT (0 of 598 s). After the first minute (the first films were still on) the cleaner cleaned 70.5, 63.5, 67.1, 71.1 and 62.3 seats a minute; the dirty seats peaked at 60 around minute 5 (run 2: SOLD OUT from minute 6.7), then fell back; 0 walk-outs |
| 4 | Level 10, minutes 10 to 16 | About 67 tickets a minute held (the pass bar) | **Pass.** 74.9, 74.1 and 76.6 tickets a minute in three windows of about 2 minutes: **75.2 tickets a minute from minute 10** (run 2: 58.6; main's code in run 1: 49.9), never SOLD OUT (0 of 360 s); 70.9 seats cleaned a minute; dirty seats 31 on average (22 to 53, up as each film ends and down again); the cleaner walked 8.9 studs a seat and was moving 97% of the time. The whole level 10 run (16.1 minutes): 75.6 tickets and 65.0 cleans a minute, cash +$1,581 a minute |
| 5 | How the cleaner moves at 24 | | Measured over 30 s at minute 5: standing still 36% of the time (between a clean and its next walk: Staff works in 0.25 s ticks), at 23 to 24 studs a second 29%, speeding up or slowing down the rest; 11.9 studs a second on average, 35 seats in the 30 s |
| 6 | Level 8 (`/staff 8`), 231 s | Tags and walk speed change without a respawn; fair notices | **Pass.** The same three models, tags Lv 8 within 1.5 s, the Cleaner's WalkSpeed 20.8 (the path that runs when a level changes). **56.5 tickets** and 55.7 cleans a minute (run 2 at level 8: 51.1; the sim said 57.3), SOLD OUT on dirty seats 32 of 228 s, 3 walk-outs, and the notice was the right one: "Dirty seats stop sales, so guests walk away. Clean seats, or train your Cleaner." 4 full screens need level 10 staff (D-068), so this is as intended |
| 7 | Frame rate | Same as run 2 | **Pass.** Client 59.9 fps, frame p99 21.5 ms (max 24.8, none over 25 ms), render CPU 12.1 ms, 227k triangles, 20 guests + 68 seated figures + 3 staff drawn, this game's scripts 0.069 ms a frame. Server 59.9 Hz, heartbeat 0.34 ms (max 0.91), ours 0.130 ms (mostly guests finding their way; run 2: 0.090) |
| 8 | Output | No errors | **Pass.** 0 client warnings or errors |
| 9 | End | It passed, so PR 72 stays in the build | **Done.** Play stopped; store back to `PlayerData_playtest3` (0 keys); 128 scripts, 2659438595 (main `0ed747b` + PR 71 `b17da2d` + PR 72 `ae2ec32`); Edit, never saved, the kit's pieces cleared; Studio handed back to the coordinator at 12:22 UTC |

## Findings

1. **Pass: 4 full screens now sell nearly every seat with level 10 staff**
   [MVP]. Run 3 held 75.2 tickets a minute from minute 10 (75.6 over the
   whole 16 minutes), where main's code sold 49.9 (run 1) and PR 67's test
   51.0. Each of the three fixes was needed: D-070 alone (run 1) let every
   guest in until the cleaner fell behind; D-071 (run 2) cut the cleaner's
   walk from 34 studs a seat to about 10, and the trash still outran it
   from minute 7; D-072 (run 3) kept it up at about 71 seats a minute, with
   dirty seats going up as each film ends and back down again (22 to 53
   after minute 10). The calibrated cleaner sim had predicted 75.0 at level
   10 and 57.3 at level 8; Studio gave 75.2 and 56.5.
2. **The cleaner's feet may slide from level 6** [MVP, polish; not
   checked]. `StaffAnimationController` plays Roblox's R15 walk at its own
   pace whatever the speed (Roblox's own Animate script speeds it up with
   the walk), so at 17.6 to 24 studs a second the steps likely fall behind
   the ground. Studio's video capture saves to the laptop, so this run
   couldn't look at it in motion. Fix if it shows: play the walk at
   `speed / 16` in `StaffAnimationController` (client only, a few lines).

   **Follow-up: PR 74.** Measured in Studio, the feet slid 12% at 16
   studs a second while only the walk played (Roblox's walk covers about
   13.8 studs a second at 1x on a staff rig), and 91% while the point after
   each clean played on into the next walk: that was 61% of the cleaner's
   walking. PR 74 stops the point as the cleaner walks off and plays
   Roblox's run as fast as the staff member walks (`Logic/WalkPace`: 1.14x
   at 16 and 1.71x at 24 on a staff rig), as Roblox does for a player's own
   avatar. Its re-check passed: the feet slide 5% at 16 and -1% to +4% at 24
   ([PR-074](PR-074-staff-stride.md)).
3. **The cleaner stands still about a third of the time at 24** [Release,
   only if guests per minute rise]. Staff works in 0.25 s ticks: up to a
   tick to see the cleaner got there, then a tick to pick the next seat.
   It keeps up now, but it is the next limit if a cinema ever brings more
   than 76.8 guests a minute (more screens, shorter films): picking the next
   seat in the same tick as a clean would save about 0.25 s a seat.
4. **Level 8 with 4 screens tells the player what to do** [MVP]. 56.5
   tickets a minute, SOLD OUT on trash 14% of the time, 3 walk-outs and one
   "train your Cleaner" notice: 4 full screens need level 10 staff (D-068),
   and the game says so.

## Local checks

On `ae2ec32` (D-072): StyLua clean, Selene 0 errors and 0 warnings
(stand-in Roblox std), luau-lsp clean on both solvers, 1,459 Lune tests
pass; tools/economy-sim and tools/showtimes-sim print the same as before.
CI green on `ae2ec32`. Trial merge with PR 71 (`b17da2d`, scratch
`7998662`, the build run 3 tested): CHANGELOG only, 1,466 tests pass.

On `c910f14` (main `0ed747b` merged in): StyLua clean, Selene 0 errors and 0
warnings (stand-in Roblox std), luau-lsp clean on both solvers, 1,456 Lune
tests pass. Trial merge with PR 71 (`db054a9`): CHANGELOG only, 1,462 tests
pass.
