# Performance: how smooth the game runs, and the budget for new work

How fast the game runs today, how much room new work may take, and how to
check. Measured on 2026-12-06 in Studio on Andres's laptop (HP Omen, Windows)
with the code of `main` @ `4e6624a`. Full log:
[docs/testing/PR-022-performance-check.md](testing/PR-022-performance-check.md).

## 1. Verdict: the lag was Studio, not the game

Andres (2026-12-06): "the game feels laggy idk if it is because its studio".

- **With Studio's window in front, the game holds Studio's 60 fps cap** with a
  full cinema (20 guests, 3 staff): 2,701 frames in 45 seconds, through a film
  ending and new guests walking in, and not one frame over 25 ms.
- **Our scripts are a small part of each frame**: under 0.1 ms of the 16.7 ms
  a frame has on the client, and the server's whole heartbeat, our scripts
  included, takes 0.3 ms. Most client script time is Roblox's own camera and
  voice chat scripts.
- **Studio draws only 15 frames a second while its window is in the
  background.** In two runs every frame took 66.7 ms while Studio's own work
  per frame was under 7 ms, so it was waiting, not busy; with the window in
  front the same game ran at 60. Clicking into another app while the game
  plays makes it feel laggy. Other developers report the same
  ([DevForum](https://devforum.roblox.com/t/disable-fps-drop-when-tabbed-out-of-roblox-studio/3810120)).

Nothing in the code needed a fix. Section 3 is the budget that keeps it this
way as the island map, the projector and bigger cinemas arrive.

## 2. Baseline (2026-12-06)

Studio in front, 60 fps cap, Andres's save (1 screen, 12 seats), one player.
"Render CPU" is the engine's own drawing time on the CPU (`Stats.RenderCPUFrameTime`).

| Scene | Frames | Client | Server | Drawn |
| --- | --- | --- | --- | --- |
| Full cinema: 20 guests, 3 staff | 60.0 fps; p99 19.0 ms, max 20.0 ms | our scripts under 0.1 ms; physics 0.84 ms; render CPU 9.9 ms avg | heartbeat 0.30 ms avg (max 0.66); physics 0.61 ms | 134k triangles, 72 draw calls |
| Film ends, about 10 guests leave and 10 arrive (45 s) | 60.0 fps; p99 19.2 ms, max 24.4 ms, none over 25 ms | | 5 single frames of 25 to 31 ms in 50 s, around the film's end and guest swaps | |
| Build mode open | 60.0 fps; max 26.3 ms | our build mode code 0.05 ms; render CPU 11.2 ms avg | | |
| Six busy plots (115 extra avatars) | 60.0 fps; max 20.9 ms | render CPU 11.6 ms avg, p95 19 ms | (not measured: one player) | 265k triangles, 144 draw calls |
| Studio in the background | **15.0 fps**, every frame 66.7 ms | render CPU 5.6 ms | 60 Hz, unaffected | |

What the numbers depend on:

- **Guests are most of what gets drawn**: each is a full Roblox avatar of about
  5,000 triangles and 186 instances, with 15 animated joints (Roblox's new
  AnimationConstraint joints; still one assembly, and they move smoothly).
  Hiding the 20 guests cut the triangles from 135k to 33k.
- **The 8 to 11 ms of render CPU is Studio's base cost on this laptop**, not
  ours: it stayed the same as the guests, the staff, our signs and bubbles, our
  screens of UI, the post effects and Roblox's own UI were turned off one after
  another.
- **Nothing piles up**: the client held 65,105 instances with 20 guests, 65,141
  six minutes later, and 64,783 with 17 guests, while guests, trash and effects
  came and went.
- Not measured yet: a phone, a real 6-player server, and the GPU (Studio
  reports 0 for GPU time).

## 3. Budget for new work

Our targets, set from the baseline. A change that goes over one says so in its
test log, with numbers from `tools/perf-probe.luau` (section 4).

| What | Budget | Today |
| --- | --- | --- |
| Frame rate in Studio, window in front, full cinema | 60 fps, no frame over 33 ms in a 45 s run | 60 fps, max 24 ms |
| Our client scripts | under 1 ms a frame, build mode included | about 0.1 ms |
| Server, per busy plot (scripts + physics) | under 1.5 ms a frame, so 6 full plots stay under 9 ms | about 0.9 ms |
| Guests drawn per plot | 20 people (`Config.MAX_GUEST_NPCS_PER_PLOT`); raise it only with a cheaper guest (section 5). Seated figures (D-055: 9 still parts each, one per sold seat with no person) are on top of it, up to the plot's seats (96 with 4 screens) | 20 people; a figure about 230 triangles (450 with its snacks) against a person's 5,100: about 170k in view for a full 4-screen cinema (PR 57 Studio test). A seated Rare or Epic keeps its own model (D-094): 2,219 to 2,945 triangles each (PR 99 Studio test; the squirrel, D-096, is 2,748 in its seat, drawn from the same turns as the fox), about 7 of them in a full 96-seat cinema, some 14k more than figures, so about 184k (worked out from those; the whole room not measured yet) |
| Triangles in view, one full cinema | under 200k | 135k |
| Triangles in view, the busiest view of the map | under 350k | 265k with six busy plots |
| Map scenery (the island) | under 1,500 parts, merged meshes over many small parts, CastShadow off on small props, no more than a few lights | Greybox island: 776 parts, at most +12k triangles and +26 draw calls in view ([13-CITY-ISLAND-MAP.md](13-CITY-ISLAND-MAP.md), measured 2026-12-06). With round 2 (PR 29): 1,329 parts; round 2 adds at most +7.6k triangles and +12 draw calls in view, no change in frame time, clouds cost nothing measurable. Round 3 (D-074, [13-CITY-ISLAND-MAP.md](13-CITY-ISLAND-MAP.md) section 11): 1,454 parts in Studio (main 1,344; PR 76's test), at most about +7.5k triangles and +7 draw calls in a view; with PR 77's 14 films at most 1,469, and the 6 plots' stars boards (D-082) make that 1,475. Little room left: a new map piece must pay for itself |
| Effects | bursts of 40 particles or fewer; lights only on Rare and better guests | the same |
| The game's own memory on the player's side (Luau) over a long visit | level: at minute 60 of a full cinema within 1 MB of minute 5 | 8.4 MB at minute 5, 8.9 at minute 60 (PR 111; what is left is `ScreenOff`'s, see its log). Before PR 111 every screen animation stayed in memory: 1.2 MB more a minute, 54 MB after an hour |

Phones are the real limit (the UI plan is mobile-first, D-020). The art plan's
phone target (30 fps with 40 guests on screen) and its per-model budgets
(creature under 5,000 triangles, props under 1,500, textures 1024 max) are in
[docs/03-ART-PIPELINE.md](03-ART-PIPELINE.md); this table adds the numbers for
the whole scene. The first phone test will set a phone row in this table; until
then, treat triangles and guests as the numbers to watch.

## 4. How to check

**For Andres (no code):**

1. Keep Studio's window in front while you play: click into the game view
   first. In the background Studio draws 15 frames a second.
2. Close the Roblox app while you test in Studio: some developers find Studio
   slows its test sessions while the app runs a game
   ([DevForum](https://devforum.roblox.com/t/studio-test-session-framerate-heavily-throttled-when-a-live-game-instance-is-running/4080270)).
3. On the laptop: plug in the charger, set Windows' power mode to Best
   performance, and give Studio the NVIDIA graphics card (Windows Settings,
   System, Display, Graphics, Roblox Studio, High performance).
4. Ctrl+F6 opens the MicroProfiler in Studio and in the Roblox app: one bar per
   frame, so short even bars are smooth and tall spikes are hitches. Its Dump
   menu saves a file in `%LOCALAPPDATA%\Roblox\logs` that Claude can read
   ([docs](https://create.roblox.com/docs/performance-optimization/microprofiler)).
5. For the real feel, play the published game in the Roblox app: no editor
   running beside it, and it can go above 60 fps (the Maximum Framerate
   setting in the app's settings).

**For Claude, through the Studio MCP:**

- `tools/perf-probe.luau`: run it with `execute_luau` while the game plays,
  once with `datamodel_type` Client and once Server. It prints the numbers in
  the baseline table (frame times, render CPU, physics, triangles, our script
  time against everyone else's, guests drawn) and changes nothing. About 15 fps
  on the client means Studio was in the background: run it again. A full
  cinema on 2026-12-06 gave: client 60 fps, our scripts 0.027 ms a frame
  against 0.29 ms for Roblox's and Studio's; server 60 Hz, heartbeat 0.28 ms,
  our scripts 0.017 ms. It lists when each slow frame happened, so a hitch can
  be matched to what the game did at that moment.
- Readable from `execute_luau`: `Stats.HeartbeatTimeMs`, `PhysicsStepTimeMs`,
  `RenderCPUFrameTime` (seconds), `SceneTriangleCount`, `SceneDrawcallCount`,
  `UI2DDrawcallCount`, `MovingPrimitivesCount`, `InstanceCount`.
  `RenderGPUFrameTime` reads 0 in Studio, and `Lighting.Technology` can't be
  read at all.
- `ScriptProfilerService`: on the client `ClientStart(player, 1000)` (the
  player is required), `ClientStop(player)`, `ClientRequestData(player)`; on the
  server `ServerStart(1000)`, `ServerStop()`, `ServerRequestData()`. The data
  arrives on `OnNewData(player, json)`; `DeserializeJSON` turns it into tables
  with durations in seconds: `Categories` (`Name`, `NodeId`), `Nodes`
  (`TotalDuration`, `Duration` = the node's own time, `Children` =
  `{ [functionId] = nodeId }`) and `Functions` (`Name`, `Source`, `Line`,
  `TotalDuration`). The raw JSON is different (microseconds, parallel
  `FunctionIds` and `NodeIds` lists): read the deserialized tables.
- `HeapProfilerService`, from the server: `ClientRequestDataAsync(player)` (or
  `ServerRequestDataAsync()`) returns JSON. `Report.TagBreakdown` counts tables,
  functions and threads with their bytes, `Report.UserdataBreakdown` counts
  instances and tweens held by scripts, and `Report.Graph` names who holds what.
  `Refs.Roots` lists the things that have left the game but are still held, with
  the line of code that holds them.
  Two snapshots five minutes apart in a full cinema: a count that only goes up
  is a leak. For a quick look, the lowest `gcinfo()` of each half minute, read
  by a script of the game (a plugin has its own memory).
- A function connected to a tween's own `Completed` that also uses that tween
  must use `:Once`, or both stay in memory for good (PR 111).
- To see what a group of things costs to draw, set `LocalTransparencyModifier`
  to 1 on its parts on the client, measure, and set it back.

## 5. Levers, cheapest first

When something goes over budget:

1. **Fewer guests drawn**: `Config.MAX_GUEST_NPCS_PER_PLOT`. The economy keeps
   counting the guests who aren't drawn.
2. **A cheaper guest**: a seated guest is anchored and only needs to be seen.
   Done for sitting guests (D-055, docs/20 "Full rooms"): a guest sitting
   with no person drawn is a seated figure of 9 plain parts, so a 4-screen
   cinema looks full while the limit stays at 20 people. Next, if a phone
   needs it: fewer people (lever 1) and more figures, since a guest can
   turn into a figure sooner than 20 s after sitting down
   (`GuestDrawing.SEAT_MIN_SECONDS`).
3. **Less detail far away**: on each client, guests on other players' plots
   far from the camera stop animating, or hide.
4. **Streaming**: a smaller `Workspace.StreamingTargetRadius`, with
   `StreamOutBehavior` set to Opportunistic, keeps far plots off phones.
5. **Post effects**: Bloom and SunRays are on. Turning them off changed
   nothing on the laptop, but they cost a phone's GPU. The place's own
   DepthOfField does little for a tycoon camera, so `Systems/IslandGreybox`
   turns it off when the server starts.
6. **The projector**: its film frame rate and the cap on animated screens
   (Config, from the projector thread).
