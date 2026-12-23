# PR #57: Full rooms: every sold seat shows someone during its film

| | |
| --- | --- |
| PR | [#57](https://github.com/aruizfin/cinetycoon/pull/57) |
| Follows | Claude's new-player playtest (2026-12-09), finding 2: a sold-out second screen played its film to empty seats, because a plot draws 20 guests and the first screen's audience had them all. The "real cure" PR #52's log named: cheaper seated guests |
| Code to test | `claude/project-thread-aqleiv` @ `40e7dd9`: main `e00ffe1` (PR 56 merged in at `0ffe406`) plus the PR: 5 scripts (`Logic/Audience` new, `Logic/GuestDrawing`, `Systems/SeatedFigures` new, `Systems/GuestNpcs`, `Systems/Shows`) and, from fix 1, `Controllers/GuestFadeController`. First run on `0ffe406`; fixes `0271de4` (fix 1) and `40e7dd9` (fix 2) wait for the re-check |
| Decision | D-055, PROPOSED (docs/20 "Full rooms"). No save change |
| Tested | First run 2026-12-23 20:14 to 20:40 UTC on `0ffe406`, on a fresh test store, `PlayerData_fullrooms1` (Andres's save never loaded): rooms full of what was sold, 2 findings, both fixed. Re-check of the fixes, pictures and steps 6, 8 to 11 wait for Studio |
| Result | To come after the re-check. First run below |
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
| 1 | Studio holds main `b7454c0`; copy the 5 scripts; point `PlayerData` at the test store | Every script equal by length and checksum | Pass (first run): Studio held main `b7454c0` byte-exact (107 scripts); PR 56 and the PR copied (16 scripts), 109 scripts equal to `0ffe406`; `PlayerData_fullrooms1` |
| 2 | Shape: let a guest sit, measure their parts against the figure that takes their seat (head, torso, hands, knees, feet, snacks); screenshots side by side | Within about 0.2 studs, or tune `Audience` numbers in a fix and re-check | Finding 2 (first run): hands and feet off; fixed in `40e7dd9`, re-check to come |
| 3 | Full rooms: sample each room through films | Sitting guests = people seated + figures, every sample (but a 1 s fade-in) | Pass (first run): 478 samples, 0 missing |
| 4 | The swap: screenshots just before and after a guest becomes a figure | No blink, same colours and snacks, same place | Finding 1 (first run): the seat showed empty for 1 frame or more on every swap; fixed in `0271de4`, re-check to come |
| 5 | Film end | Figures fade as the trash appears; no figure left on a trash seat | Pass (first run): 0 figures on a trash seat, 0 figures without a sitter |
| 6 | Build mode: move a row with figures on it, sell one; view the ground floor with figures upstairs | Figures follow, fade with a sold row, hide above the floor you view | |
| 7 | `/legendary` at the limit | Never a figure | Pass (first run): 3 stars, 0 star figures |
| 8 | Cost: `tools/perf-probe.luau` (Client, then Server) with every seat taken | Triangles in view under 200k (one full cinema), 60 fps in Studio, server heartbeat as before | |
| 9 | A small cinema below the limit (level 3, starter size) | Nothing changes: people sit through their films | |
| 10 | Output | No game errors | |
| 11 | Put main `e00ffe1` back (PR 56 merged while this waited) | Byte-exact, `PlayerData_v1`, Edit mode | |
| 12 | Phone, 2 players ("Other cinemas: Hide" on another player's figures) | Andres's | |

## First run: 2026-12-23, 20:14 to 20:40 UTC, on `0ffe406`

Studio was minimised for the whole run (no frames drawn), so this run has
numbers and no pictures; the pictures come with the re-check. Two read-only
probes: one on the client (every room during its films, each swap, each film
end) and one inside the server's game (every 0.2 s, who Shows says is sitting
against the people and figures on those seats).

The busy cinema: `/showcase` (4 screens, 96 seats) and `/staff 10`.

| What | Result |
| --- | --- |
| Sitting guests shown (server, 100 s, 478 samples) | Every sample: sitting guests = people sitting + figures, 0 missing. On average 39.1 sitting (11.7 people, 27.4 figures), at most 53 |
| Wrong figures (server) | 0 figures on a seat nobody sits on, 0 seats with both a person and a figure |
| Rooms during films (client, 193 s) | Per screen, on average about 1 person, 11 figures, 4 trash, 8 empty seats. The rooms are about half full because a top Cashier sells about 50 tickets a minute and the showcase can seat about 77 a minute: what was sold shows |
| Figures off a seat, on trash | 0 and 0 |
| Fades | 76 to 98 figures faded in (guests sitting down unseen); 196 swaps (a guest who sat 20 s turning into their figure) |
| Film ends | The first ones: 0 figures left 2.5 s after the film. Later ones: 6, 3 and 1 within that time, which the probe can't tell from the next show's sitters; the server probe found no figure without a sitter, so no figure outlives its guest |
| Stars | `/legendary` 3 times: 3 stars drawn as stars, 0 star figures |
| Server | Heartbeat 16.7 ms on average (60 per second), 33.9 ms at worst |

### Finding 1: a seat looked empty while its figure was on its way

At every swap the server made the figure and removed the person at once, and
the client got the removal first: of 56 swaps, the figure arrived 1 frame
later on 30, 2 frames on 7, 3 frames or more on 19 (mean 0.09 s, worst
0.91 s). For that long the seat showed nobody. A test in Studio with models
made and removed together never reproduced the delay, so the fix does not
rely on its cause.

Follow-up: fixed in `0271de4`. The person stays 2 s after their figure is
made (`GuestNpcs` `HANDOVER_SECONDS`), and each client hides the person in
the frame the figure arrives there (`GuestFadeController`), so the seat
always shows one of them. The figure gets a still copy of the snacks they
held, so their hands never empty either. Re-check: `watch-swaps-v3.luau`,
the person hidden on the figure's first frame and never gone before it.

### Finding 2: hands and feet in the wrong place

Each part of a person measured against the figure that took their seat
(3 swaps, all alike; figure minus person, studs, forward positive):

| Part | Difference | Verdict |
| --- | --- | --- |
| Root | 0.00 | Same place |
| Head | 0.07 lower, 0.19 forward | Close |
| Torso | Same (the 0.28 is the person's two torso parts averaged) | Same |
| Arms (hand) | The figure's straight arm ended 0.37 below the person's hand and 0.57 behind it | Off: a sitting guest's forearms reach forward and their hands rest beside the thighs |
| Thighs | 0.03 | Same |
| Shins | 0.16 lower | Close |
| Feet | The person's feet reach 0.32 past the figure's shins | Off: the figure had no feet |
| Snacks | Kept, moved 0.00 | Same |

With the arms hanging straight, a snack the person held stayed where their
hand was, so it floated in front of the figure.

Follow-up: fixed in `40e7dd9`. A figure is 9 parts: the upper arms hang from
the shoulders and the forearms reach forward and down (42 degrees), so the
hands rest where a sitting guest's are, and feet point forward under the
knees. Snacks sit in the hands, turned with them as a person's are. Re-check:
the shape again, then `measure-pose.luau` (every part of sitting guests) to
fine-tune `Audience` if a part is still off by more than about 0.15.
