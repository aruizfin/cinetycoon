# PR #22: Performance check: why the game felt laggy

| | |
| --- | --- |
| PR | [#22](https://github.com/aruizfin/cinetycoon/pull/22) |
| Code tested | `main` @ `4e6624a`, as Studio held it. All 65 scripts were checked against `main` (length and checksum): 63 match, and 2 differ only in a comment (StaffAnimationController) and in `UDim2.new` versus `UDim2.fromScale` with the same values (ToastController) |
| Tested | 2026-12-06, 00:14 to 00:29 UTC, Claude solo in Studio on Andres's laptop (HP Omen, Windows, a 1278 x 607 game view), on Andres's save (1 screen, 12 seats, all 3 staff). Guests added with `/guests 16`, a film end with `/skip` |
| Result | **Pass**: with Studio's window in front the game holds Studio's 60 fps cap with a full cinema, and our scripts use under 0.1 ms of each frame. The lag Andres felt matches Studio drawing 15 fps while its window is in the background. No game code changed |
| Score | **2/10**: players notice nothing, because no game code changed; it shows the game already holds 60 fps with a full cinema, that the lag was Studio drawing 15 fps in the background, and it sets the budget that keeps the island map and bigger cinemas smooth |

How it was checked: I played on Andres's save and read the engine's own
numbers every frame on the client and the server (`Stats`), profiled every
script with `ScriptProfilerService`, and turned groups of things off on my
client one after another to see what costs what. The numbers, the budget and
how to check are in [docs/15-PERFORMANCE.md](../15-PERFORMANCE.md);
`tools/perf-probe.luau` repeats the measurements in one run (see the
follow-up below).

## Checks

| Check | Result | Evidence |
| --- | --- | --- |
| 1. Studio in the background | **15.0 fps** | 150 frames in 10 s, every one 66.7 to 68.4 ms, while the client's own work was under 7 ms a frame (render CPU 5.6 ms, scripts 0.66 ms, physics 0.25 ms): Studio was waiting, not busy. The server ran at 60 Hz the whole time |
| 2. Full cinema (20 guests, 3 staff), window in front | Pass | Client 60.0 fps over 12 s: frame p95 18.1 ms, p99 19.0, max 20.0. Render CPU 9.9 ms avg (p95 15.6, max 18.4), physics 0.84 ms, 134k triangles, 72 draw calls |
| 3. A film ends and new guests arrive (45 s) | Pass | `/skip` at 5 s: 12 trash items, about 10 guests out and 10 in, sale and cleaning effects. 2,701 frames, 60.0 fps, p99 19.2 ms, max 24.4 ms, **none over 25 ms** |
| 4. Server with a full cinema | Pass | 60 Hz over 50 s; heartbeat 0.16 ms p50, 0.37 ms p99, 0.56 ms max; physics 0.61 ms avg. 5 single frames of 25 to 31 ms, around the film's end and the guest swaps, none longer |
| 5. Script time | Pass | Client: all scripts 0.29 ms a frame, ours under 0.1 ms (the busiest: the show signs' countdown, the HUD's chat check and the counter bubbles). Most of the rest is Roblox's own camera (its raycasts) and voice chat scripts. Server: ours about 0.03 ms a frame, the biggest being the routes guests walk to their seats (6.5 ms in 12 s) |
| 6. Build mode open | Pass | 60.0 fps, frame max 26.3 ms. Our build mode loop costs 0.05 ms a frame (drawing the land 0.03 ms); render CPU 11.2 ms avg |
| 7. What the render time depends on | Not ours | Hiding all 20 guests cut the triangles from 135k to 33k and the draw calls from 77 to 34, but render CPU stayed at 8.1 to 8.5 ms. Then hiding the staff, our world signs and bubbles, our screens of UI, the post effects (and the atmosphere) and Roblox's own UI changed nothing either (8.5 to 10.5 ms, within the noise) |
| 8. Six busy plots | Pass | 115 avatars cloned onto the 5 empty plots on my client: 265k triangles, 144 draw calls, render CPU 11.6 ms avg (p95 19.0), still 60.0 fps with a frame max of 20.9 ms |
| 9. Nothing piles up | Pass | Client instances 65,105 with 20 guests, 65,141 six minutes later, 64,783 with 17 guests; no effect parts left in Workspace |
| 10. Network | Pass | Studio's incoming replication lag is 0 and the ping about 3 ms, so nothing waits on the network |
| 11. Guests move smoothly | Pass | A guest is one assembly with 15 AnimationConstraint joints (Roblox's new avatar joints). Over 4 s of 9 walking guests the body moved in 55 of 57 walking frames and the legs every frame |
| 2 players | Not run | Andres's step. Check 8 stands in for the drawing side; the server side of six full plots is about six times check 4 by arithmetic |
| Phone | Not run | Andres's step, with Studio's device emulator or a phone |

## Problems and rough edges

1. **Studio's background throttle.** Studio draws 15 frames a second while
   its window is not the active one, and code can't change that. Fix on
   Andres's side: keep the game view clicked while playing; tips in
   [docs/15-PERFORMANCE.md](../15-PERFORMANCE.md) section 4.
2. **Studio's own drawing cost.** About 8 to 11 ms of each 16.7 ms frame is
   the engine drawing in Studio on this laptop, whatever the game shows. That
   leaves room at 60 fps but not much above it. The Roblox app has no editor
   to draw beside the game.
3. **Guests are the heaviest thing on screen.** Each is a full Roblox avatar:
   about 5,000 triangles and 186 instances. 20 guests are 103k of the 135k
   triangles in view. Fine on this laptop; the number to watch on phones and
   before raising the 20-guest cap (levers in section 5 of the doc).
4. **Not measured yet:** a phone, a real 6-player server, and the GPU (Studio
   reports 0 for GPU time).
5. **The measuring script had not run in one go** when this PR merged.

   Follow-up (2026-12-06, 00:59 to 01:04 UTC, main @ `fe5704b`, Andres's save,
   full cinema of 20 guests and 3 staff): its first whole run printed every
   number but said the profiler's call tree was not readable, so the line
   "ours against Roblox's and Studio's" was missing. `DeserializeJSON` gives
   each node `Duration` and `Children = { [functionId] = nodeId }`, while the
   script read the raw JSON's `FunctionIds` and `NodeIds`. Fixed in
   [#27](https://github.com/aruizfin/cinetycoon/pull/27) (`f8b3bd0`); anonymous functions now
   print as "(anonymous)" instead of "nil", and slow frames come with the
   second they happened. Re-run of the fixed script:

   | Side | Result |
   | --- | --- |
   | Client | 60 fps, frame p99 19.5 ms, max 20.5 ms, none over 25 ms; render CPU 11.4 ms avg; 137k triangles, 80 draw calls; **our scripts 0.027 ms a frame, Roblox's and Studio's 0.29 ms** (busiest: the controllers' own loops, the show screens, the creature poses) |
   | Server | 60 Hz, frame max 21.0 ms, none over 25 ms; heartbeat 0.28 ms avg, physics 0.61 ms; **our scripts 0.017 ms a frame, Roblox's and Studio's 0.096 ms** (busiest: the staff tick, guest routes) |

   Both agree with checks 2, 4 and 5. The first whole run also had 3 frames
   over 25 ms (2 over 50 ms, render CPU up to 78 ms) on the client; they did
   not come back in the next 67 seconds of client frames (five runs, with and
   without the profiler), so their cause is unknown.

## Score

**2/10**: players notice nothing, because no game code changed; it shows the
game already holds 60 fps with a full cinema, that the lag was Studio drawing
15 fps in the background, and it sets the budget that keeps the island map and
bigger cinemas smooth.

What would raise it: a phone test and a 6-player test against the budget, then
a cheaper guest so a 4-screen cinema can look full without slowing phones
(that work gets its own score).
