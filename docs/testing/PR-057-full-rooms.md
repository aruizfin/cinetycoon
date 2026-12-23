# PR #57: Full rooms: every sold seat shows someone during its film

| | |
| --- | --- |
| PR | [#57](https://github.com/aruizfin/cinetycoon/pull/57) |
| Follows | Claude's new-player playtest (2026-12-09), finding 2: a sold-out second screen played its film to empty seats, because a plot draws 20 guests and the first screen's audience had them all. The "real cure" PR #52's log named: cheaper seated guests |
| Code to test | `claude/project-thread-aqleiv` @ `1d50812`, which is main `b7454c0` (PR 55, the goal chain) plus the PR: 5 scripts to copy (`Logic/Audience` new, `Logic/GuestDrawing`, `Systems/SeatedFigures` new, `Systems/GuestNpcs`, `Systems/Shows`) |
| Decision | D-055, PROPOSED (docs/20 "Full rooms"). No save change |
| Tested | Not yet: waiting for Studio. Plan below. A fresh test store, `PlayerData_fullrooms1`; Andres's save is never loaded |
| Result | To come |
| Score | To come |
| Expected score | 7/10: a packed cinema finally looks packed (every seat you sold shows someone through its film), which is what a tycoon player wants to see; held back from 8 because a figure is plainer than a person up close and the figures fade at the film's end instead of walking out |

## Plan

How it will be checked:

- **Code and save.** List every script (main `b7454c0`: 107), copy in the
  5 scripts and check each by length and checksum, then point
  `PlayerData` at the new test store `PlayerData_fullrooms1` (a fresh
  store is a brand-new save).
- **A busy cinema.** `/showcase` (4 staggered screens, 96 seats) with
  `/staff 10` (a top Cashier, a ticket about every 1.2 s), after a
  warm-up. Then a small cinema below the limit on a fresh Play.
- **The probe** (server, read-only): every 0.2 s, for each room, the
  seats Shows says are taken by a sitting guest, the people drawn sitting
  there and the figures there; each swap from a person to a figure with
  the person's last part positions and the figure's; the figure count
  through a film's end.

| # | Step | Pass when | Result |
| --- | --- | --- | --- |
| 1 | Studio holds main `b7454c0`; copy the 5 scripts; point `PlayerData` at the test store | Every script equal by length and checksum | |
| 2 | Shape: let a guest sit, measure their parts against the figure that takes their seat (head, torso, hands, knees, feet, snacks); screenshots side by side | Within about 0.2 studs, or tune `Audience` numbers in a fix and re-check | |
| 3 | Full rooms: sample each room through films | Sitting guests = people seated + figures, every sample (but a 1 s fade-in) | |
| 4 | The swap: screenshots just before and after a guest becomes a figure | No blink, same colours and snacks, same place | |
| 5 | Film end | Figures fade as the trash appears; no figure left on a trash seat | |
| 6 | Build mode: move a row with figures on it, sell one; view the ground floor with figures upstairs | Figures follow, fade with a sold row, hide above the floor you view | |
| 7 | `/legendary` at the limit | Never a figure | |
| 8 | Cost: `tools/perf-probe.luau` (Client, then Server) with every seat taken | Triangles in view under 200k (one full cinema), 60 fps in Studio, server heartbeat as before | |
| 9 | A small cinema below the limit (level 3, starter size) | Nothing changes: people sit through their films | |
| 10 | Output | No game errors | |
| 11 | Put main `b7454c0` back | Byte-exact, `PlayerData_v1`, Edit mode | |
| 12 | Phone, 2 players ("Other cinemas: Hide" on another player's figures) | Andres's | |
