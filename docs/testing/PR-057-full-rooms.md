# PR #57: Full rooms: every sold seat shows someone during its film

| | |
| --- | --- |
| PR | [#57](https://github.com/aruizfin/cinetycoon/pull/57) |
| Follows | Claude's new-player playtest (2026-12-09), finding 2: a sold-out second screen played its film to empty seats, because a plot draws 20 guests and the first screen's audience had them all. The "real cure" PR #52's log named: cheaper seated guests |
| Code to test | `claude/project-thread-aqleiv` @ `de182eb`: main `e00ffe1` (PR 56 merged in at `0ffe406`) plus the PR: 6 scripts (`Logic/Audience` new, `Logic/GuestDrawing`, `Systems/SeatedFigures` new, `Systems/GuestNpcs`, `Systems/Shows`, `Controllers/GuestFadeController`). First run on `0ffe406`; re-check on `40e7dd9` (fixes 1 and 2), `a7f4434` (fix 3) and `de182eb` (fix 4). Main `94f283a` (PR 53: docs, art and tools only) was merged in after the test, at `0a3e76f` |
| Decision | D-055, PROPOSED (docs/20 "Full rooms"). No save change |
| Tested | First run 2026-12-23 20:14 to 20:40 UTC on `0ffe406`; re-check 21:56 to 22:38 UTC on `40e7dd9`, then `a7f4434`, then `de182eb`, 3 Plays. Both on the test store `PlayerData_fullrooms1` (Andres's save never loaded) |
| Result | Pass, after 4 fixes (2 from the first run, 2 from the re-check), all re-checked. Every sold seat shows someone through its film, the swap from a person to a figure never empties a seat, figures follow, leave and hide with their seats in build mode, and a figure costs a phone about a tenth of a drawn guest. Step 9 (a small cinema) not run; phone and 2 players are Andres's |
| Score | **7/10**: A busy cinema finally looks busy: a room mid-film showed all 18 of its sold seats filled, where before the second screen played to empty seats, and on the final code every one of 76 swaps from a sitting guest to their figure kept the seat filled. From the tycoon camera figures pass for guests (faces upright, the same pose within 0.06 studs), and a figure costs a phone about 450 triangles with its snacks against a drawn guest's 5,100, so a full 4-screen cinema stays under the 200k budget. Held back because figures fade at the film's end while the people walk out, a figure's flat-topped head and square hands show up close, rooms are only as full as a Cashier sells (about half at the top level), and phone and 2 players aren't tried |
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
| 1 | Studio holds main `b7454c0`; copy the 5 scripts; point `PlayerData` at the test store | Every script equal by length and checksum | Pass (first run): Studio held main `b7454c0` byte-exact (107 scripts); PR 56 and the PR copied (16 scripts), 109 scripts equal to `0ffe406`; `PlayerData_fullrooms1`. Re-check: Studio held `0ffe406` exactly as left; `40e7dd9`, `a7f4434` and `de182eb` copied in turn, each listing equal (109 scripts) |
| 2 | Shape: let a guest sit, measure their parts against the figure that takes their seat (head, torso, hands, knees, feet, snacks); screenshots side by side | Within about 0.2 studs, or tune `Audience` numbers in a fix and re-check | Finding 2 (first run): hands and feet off; fixed in `40e7dd9`. Re-check: arms and head still a little off, faces sideways (finding 3), fixed in `a7f4434`; then every joint within 0.06 studs of 13 sitting guests (17 figures). Pass |
| 3 | Full rooms: sample each room through films | Sitting guests = people seated + figures, every sample (but a 1 s fade-in) | Pass (first run): 478 samples, 0 missing. Re-check: a room mid-film with all 18 sold seats filled (picture `recheck-04`) |
| 4 | The swap: screenshots just before and after a guest becomes a figure | No blink, same colours and snacks, same place | Finding 1 (first run): the seat showed empty for 1 frame or more on every swap; fixed in `0271de4`. Re-check: 76 of 76 swaps of a sitting guest on `de182eb` (231 of 231 on `a7f4434`, 134 of 134 on `40e7dd9`) had the figure there first and the person hidden on its first frame. Pass |
| 5 | Film end | Figures fade as the trash appears; no figure left on a trash seat | Pass (first run): 0 figures on a trash seat, 0 figures without a sitter. Re-check picture: a room just after its film, trash and no figures (`recheck-05`) |
| 6 | Build mode: move a row with figures on it, sell one; view the ground floor with figures upstairs | Figures follow, fade with a sold row, hide above the floor you view | Pass: a row moved one square and back, its 2 figures followed exactly both times; a row sold with 3 figures, all 3 gone within 1 s, and UNDO brought the row back (166 items); build mode on the ground floor hid the 3 figures upstairs and kept the 23 below, and showed all again on leaving; afterwards 0 of 11 figures off a seat |
| 7 | `/legendary` at the limit | Never a figure | Pass (first run): 3 stars, 0 star figures |
| 8 | Cost: `tools/perf-probe.luau` (Client, then Server) with every seat taken | Triangles in view under 200k (one full cinema), 60 fps in Studio, server heartbeat as before | Finding 4: Roblox's classic head (fix 3) was 1,692 triangles, enough to put a full 4-screen cinema over 200k; fixed in `de182eb`. Then: 60 fps, our scripts 0.15 ms a frame (client) and 0.10 ms (server), heartbeat 0.43 ms; a figure about 450 triangles with its snacks, a drawn guest 5,117. Pass on the estimate (a full showcase about 170k); every seat never filled at once |
| 9 | A small cinema below the limit (level 3, starter size) | Nothing changes: people sit through their films | Not run: the Studio time went to fixes 3 and 4. Below the limit every guest is drawn, so no figure is made (unit tested in `Audience.spec`) |
| 10 | Output | No game errors | Pass: every Play's output held only the island and server start lines |
| 11 | Put main `e00ffe1` back (PR 56 merged while this waited) | Byte-exact, `PlayerData_v1`, Edit mode | Pass: main `e00ffe1` byte-exact (107 scripts), `PlayerData_v1`, no other scripts, Edit mode, the place not saved |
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

## Re-check: 2026-12-23, 21:56 to 22:38 UTC

Studio was in front this time (60 frames a second), so this run has
pictures. Studio held `0ffe406` and the test store exactly as the first run
left them. Three Plays: `40e7dd9` (fixes 1 and 2), `a7f4434` (fix 3) and
`de182eb` (fix 4), each copied in and its listing checked first. The busy
cinema again: the showcase (4 screens, 96 seats) and `/staff 10`. The plot
sign, the player list and the chat were hidden on the client before any
picture. Pictures are in `/mnt/project-files/full-rooms/screens/`.

| What | Result |
| --- | --- |
| Swaps (client, `de182eb`, 167 s) | 76 swaps of a sitting guest: the figure arrived first on all 76, the person was hidden on the figure's first frame every time and removed 118 to 121 frames later. 0 seats empty |
| Swaps (earlier code) | `40e7dd9`: 134 of 134 figure first. `a7f4434`, 1,292 s: 231 of 231 swaps with the person still there were figure first; 15 times a figure came within 3 s after its guest's person had gone (see note 1) |
| Pose (client, `a7f4434`, 13 sitting guests, 17 figures; figure minus guest, scaled to height 1) | Elbow 0.06, hand 0.05, knee 0.04, ankle 0.03, foot 0.03, head 0.02 studs. Fix 4 changed only the head's mesh, not where it is |
| A room mid-film | 18 of 18 sold seats filled, all figures by then (`recheck-04`); on `de182eb`, 15 seated, 8 of them figures, hard to tell apart from the tycoon camera (`recheck-07`) |
| Build mode | Row moved and back: its figures followed exactly. Row sold: its 3 figures gone within 1 s; UNDO put the row back. Floor view: upstairs figures hidden, the rest shown. 0 figures off a seat |
| Client cost | 60 fps steady with 12 to 25 figures and 20 people; render CPU 10.6 to 11.4 ms; our scripts 0.15 ms a frame (`GuestFadeController` 0.04 ms) |
| Server cost | Heartbeat 0.43 ms on average; our scripts 0.10 ms a frame; physics 1.8 ms. Frame times jitter (18.8 ms on average, 4 frames over 50 ms in 10 s) with both the client and the server in one Studio and the profiler running in both; our part is the 0.10 ms |
| Triangles (A/B: hide a set, count the difference) | A drawn guest 5,117 and 2.6 draw calls. A figure with Roblox's classic head (fix 3) about 1,900, of which the head 1,692; with the cylinder head (fix 4) about 400 to 650 with its snacks (noisy; about 230 without snacks). Figures add no draw calls worth counting |
| Head shapes (200 of each, sky behind) | Block 14 triangles, Cylinder part 108 (its face sideways), cylinder mesh 108 (face upright), Ball 505, sphere mesh 374, classic head mesh 1,692 |
| Output | No errors in any Play |

### Finding 3: the faces lay on their side

The first close-up showed every figure's face turned 90 degrees. A
Cylinder part's round side runs along its x axis, so to stand it up the
head was turned on its side, and the face decal on its front turned with
it. The pose measurement in the same Play (16 sitting guests, their rig
joints) also had the elbows 0.13 too low, the head 0.19 too far forward
and the feet 0.13 too high.

Follow-up: fixed in `a7f4434`. The head became Roblox's classic head mesh
(upright face), and the figure hangs its parts on the joints measured on
the guests (`Audience.joints`): the upper body leans back 3.7 degrees, the
upper arms 12 degrees forward, the forearms 36, the shins 22, the feet
under the ankles. Re-checked: every joint within 0.06 studs (table above).

### Finding 4: the classic head cost a phone too much

With fix 3 a figure cost about 1,900 triangles, 1,692 of them the head
mesh. A full 4-screen cinema (about 76 figures, 20 people and the
building's 33k) would come to about 280k triangles in view, over the 200k
budget for one cinema (docs/15).

Follow-up: fixed in `de182eb`. The head is an upright cylinder mesh
(`SpecialMesh` Cylinder, 108 triangles), the face still upright on its
front. Re-checked: a figure about 450 triangles with its snacks, so the
same cinema comes to about 170k. Up close the head has a flat top where a
guest's is rounded (`recheck-06`); from the tycoon camera they read alike
(`recheck-07`).

### Notes

1. The 15 times on `a7f4434` that a figure came after its guest's person
   had gone: the probe then counted any figure within 3 s of the person
   going, sitting or not. 14 came in a stretch that included moving and
   selling rows; 1 in a later 326 s. On `de182eb` the probe told apart a
   guest who was sitting: 76 sitting swaps, all clean, and 0 of the other
   kind. Most likely these were guests who faded out while waiting by
   their seat (they make room first) and then sat down unseen, so their
   figure faded in on an empty seat: no seat went empty. Not proven: watch
   it in the next busy playtest.
2. Rooms ran about half full again: a top Cashier sells about 50 tickets a
   minute and the showcase seats about 77. Every seat sold showed someone;
   the empty ones were never sold. A second ticket booth would fill them
   ([Release]).
3. The figures fade at the film's end while the people stand up and walk
   out; a room that was all figures empties in a fade (`recheck-05` shows
   the trash just after).
4. Step 9 (a small cinema below the limit) was not run. Phone and 2
   players are Andres's.
