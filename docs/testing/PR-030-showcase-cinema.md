# PR #30: A showcase cinema to test on (`/showcase`)

| | |
| --- | --- |
| PR | [#30](https://github.com/aruizfin/cinetycoon/pull/30) |
| Code tested | `claude/project-thread-eqk21w` @ `993dc0e`: main `ea1be10`'s game code (the city island map, the projector and films, the snack menu and easier building) plus the PR's 2 files, `ShowcaseCinema` (new) and `DevCommands`. Each copied script was checked byte for byte against the branch (length and checksum) |
| Decision | None: a dev command, made for Andres's ask of 2026-12-06 ("create better cinema to test the construction mode") |
| Tested | 2026-12-06, about 04:05 to 04:25 UTC. Claude played solo in Studio (a 1278 x 607 window) on Andres's save: $23,610, his walled-in cinema with 3 seat rows (19 items), all 3 staff hired, 8 land tiles. Plot 1 sits turned 210 degrees on the island, so every step ran on a turned plot. There is no phone or 2-player step: the command has no UI and only changes your own plot |
| Result | **Pass**, no fix to the game needed. The test found one problem in build mode itself (at the 200-thing cap every catalog card says FULL, so a door can't be swapped into a wall), fixed the perf probe's guest count (tool only) and corrected which rooms are on the left and right in the notes (comments only) |
| Score | **2/10**: players never see it (a dev command for the team), but it gives every build-mode and lag test a real 4-screen cinema: on its first run it found that doors can't be swapped into walls at the 200 cap, and showed that a full 4-screen cinema holds 60 fps |

How it was checked:

- I backed up Andres's save first (a JSON copy of his DataStore entry,
  kept in the project files as `showcase/andres-save-before-pr30.json`).
- I copied the 2 files into the DEV place and checked them against
  `993dc0e`, byte for byte. Studio already held main's game code.
- I pressed Play and typed the dev commands in the chat box. I read the
  plot, the layout, the screens' show clocks, the beams and the guests from
  the server and the client, and took screenshots from above.
- For build mode I held a fixed camera over the plot, so each cell had a
  known spot on the screen, and built with Studio's mouse input (press,
  move, release).
- `tools/perf-probe.luau` measured the frame rate: 45 seconds on the
  client with the whole showcase in view, then 45 seconds on the server.
- A server-side watch logged every frame over 25 ms during the build steps.

Afterwards `/showcase off` put his cinema back. Then I put main's
`DevCommands` back and deleted `ShowcaseCinema`. All 76 scripts then
matched the listing I took before the test, byte for byte. His save in the
DataStore holds the same 19 items at the same cells and turns, unpainted,
the same land, upgrades and `nextPlacedId` (144), save v5, no session
lock. His cash is $28,746. His own cinema earns about $4.85 a second, which
over the 17 minutes of play gives about the same, so I left it. The
showcase's extra ticket sales paid for the $355 the test spent. His sales
stats went up with the showcase's sales (tickets 2,140 to 2,409, snacks
1,075 to 1,160).

## Checks

| Step (PR body) | Result | Evidence |
| --- | --- | --- |
| 1. `/showcase` | Pass | The plot owned all 16 tiles and held 159 items: 2 counters, 4 screens, 96 seats (8 rows of 6, 8 sofas, 12 love seats), 4 projectors, the walls, floors and decor, each in its paint. The plot had no `UnreachableSeats`, `UnreachableLines` or `UnreachableExit`, so no amber warning. A green note said "The showcase cinema is here. Type /showcase off to get yours back before you leave." |
| 2. Guests | Pass | Guests came in through the corridor, queued at both counters (popcorn bubbles over the snack line) and sat in all four rooms: 15 counts 3 seconds apart found seated guests in each room. The server gives each seat to a screen by where it stands and faces (`Showtimes.assignScreens`); the same code run on the showcase gives each room's 24 seats to that room's own screen, none left over. A screen showing its film had its projector's beam on, and only those (the VIP Lounge and the Love Room 39 and 58 seconds into their shows: beams on; the Red and Blue rooms with their doors open: beams off). 20 guests drawn the whole time, the cap |
| 3. Build mode on it | Pass (finding 1) | With a fixed camera from above: placed a Plant ($20); moved a Lamp of the showcase; sold the Plant (it asked first: "Sell your plant for $10?"); dragged a wall line ("Wall x3: $45"); dragged a floor area ("Tile Floor x15: $300": 3 big tiles and 12 small). At 177 items a line of 31 Plants said "Plant x23: $460, 8 can't go" and built 23, which made 200; one more Plant then said "Your cinema holds at most 200 things." UNDO took the 23 Plants back with the $460. A Doorway aimed at a VIP Lounge wall snapped on in gold ("Swap in Doorway: $15") and became a doorway in the wall's purple plaster; UNDO put the wall back. At 200 things the Doorway card said FULL like every card (finding 1), so I undid the Plants first. The other actions were not undone one by one: UNDO forgets 2 minutes after the last action, which ran out while I set up the swap, as designed. `/showcase off` put everything back |
| 4. Frame rate | Pass | Client, 45 s with the whole showcase in view from above the street (4 films, 20 guests, 3 staff): 60.0 fps, frame p99 19.1 ms, max 29.9 ms, 3 frames over 25 ms and **none over 33 ms** (the budget); our client scripts 0.041 ms a frame (budget 1 ms); render CPU 13.5 ms average. That view drew 260k triangles and 304 draw calls; the same view with Andres's own cinema drew 250k and 269 (render CPU 11.8 ms), so the showcase adds about 10k triangles and 35 draw calls and the rest is the town in view, under the map's 350k budget. Server, 45 s: 60 Hz, our scripts 0.035 ms a frame, physics 0.87 ms average, max frame 27 ms. During the build steps the server had single frames of 25 to 31 ms, and one of 38 ms when the 23 Plants landed at once (note 2) |
| 5. `/showcase off` | Pass | The same 19 items at the same cells and turns as the backup, unpainted, the same 8 land tiles and `nextPlacedId` 144; the moved Lamp, the walls and the floor tiles were gone with the showcase. No amber warning |
| 6. Output | Pass | No errors or warnings from the game during the whole test: only "[Greybox] built the island in 0.08 s: 776 parts", "[CinemaTycoon] server started" and a line from Studio's assistant about the camera |

Screenshots (project files, not in the repo): `showcase/screens/`
`01-showcase-from-street.jpg` (the whole showcase, two films playing),
`02-showcase-from-above.jpg` and `03-showcase-toast.jpg` (the note after
`/showcase`).

## Findings

1. **At 200 things every catalog card says FULL, so a door can't be
   swapped into a wall.** A swap replaces one thing with another, so it
   never adds to the count, and the server already allows it at the cap
   (`Build`'s swap only checks an item's own limit, like 1 ticket booth).
   But the catalog marks every card FULL once the cinema holds 200 things,
   so the Doorway can't be picked to aim at a wall. A player at the cap has
   to sell something first. Build mode bug, client only, not this PR's.

   **Follow-up:** for the easier-building slice 2 PR: at the cap, let the
   pieces that swap (Doorway, Window Wall, Glass Wall, Half Wall, Wall) be
   picked, with a ghost that turns gold on a wall it can swap and red
   elsewhere, saying "Your cinema holds at most 200 things."
2. **The perf probe counted no guests.** `tools/perf-probe.luau` looked for
   the plots at `workspace.Plots`, but since the island map (#25) they sit
   under `workspace.Map`, so it reported "no guests or staff drawn". The
   numbers above came from a copy that looks anywhere under the workspace
   and reported "Plot1: 20 guests, 3 staff".

   **Follow-up:** fixed in `218a2f8` (tool only, no game code): the probe now
   finds the plots wherever they sit (`FindFirstChild("Plots", true)`).
3. **The room names had left and right swapped.** The file and the PR body
   said "Red Room (back left)" as on the cell map, where x grows to the
   right. Standing in the street facing the cinema, x = 0 is on your right,
   so the Red Room is at the back right.

   **Follow-up:** fixed in `218a2f8` (comments only): the file and the PR body
   now name each room as you see it from the street: the Red Room back
   right, the VIP Lounge back left, the Love Room front right, the Blue Room
   front left.

Notes, not bugs:

1. The showcase has no outer walls on the sides and back, so from the
   street the rooms are open at the sides. Closing them takes about 48 more
   walls, which would pass the 200 cap with the floors and decor it has.
   Fine for a test cinema, and it leaves 41 things free to build with.
2. A build action on a full cinema costs the server a single frame of 25
   to 38 ms (the 38 ms when 23 Plants landed at once), while the rest of
   the time it averages 0.14 ms a frame. Nobody notices one frame. Floors
   will make Build's redraw bigger (three levels), so the floors test
   measures it again, on this showcase.
3. UNDO forgets 2 minutes after your last action. That's the design
   (D-031), but it means a slow test can't undo everything at the end.

## Score

**2/10.** Players never see it (a dev command for the team), but it gives
every build-mode and lag test a real 4-screen cinema: on its first run it
found that doors can't be swapped into walls at the 200 cap, and showed that
a full 4-screen cinema holds 60 fps.

Expected before the test: 2/10. It held: it loads in a second, plays like a
real cinema, takes building, and gives the save back as it was.

What would raise it: nothing in this PR. It pays off through what it finds,
starting with the floors test, which will run on it.
