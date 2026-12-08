# PR #49: Floor paint upstairs (paint the floors you laid)

| | |
| --- | --- |
| PR | [#49](https://github.com/aruizfin/cinetycoon/pull/49) |
| Code tested | `claude/project-thread-eqk21w` @ `c907f41` (main `cc7138a` with floor paint merged in), then the fix `ebb9c86` for the re-checks. Studio held main `0918057` when it was handed over (01:46 UTC), so I copied in the 23 scripts that differ (main's newer code plus this PR's 5), each checked by length and checksum: afterwards all 95 scripts matched `c907f41` byte for byte, with `PlayerData` different only in its store name (the test store, below) |
| Decision | D-044 (DECIDED 2026-12-07 04:50 UTC on Andres's card: plan A, "floors you build"). This is slice F7 in [docs/16-FLOORS.md](../16-FLOORS.md), a [Release] slice built early; UI in [docs/05-UI.md](../05-UI.md). No new decision |
| Tested | 2026-12-08, about 02:03 to 02:18 UTC (Andres approved the test on his card "Yes, after the queue" at 2026-12-07 22:23 UTC). Claude played solo in Studio (a 1530 x 607 window) on the test store `PlayerData_layfloors1` (Studio only, never committed), which holds the v7 showcase from the [PR #43 test](PR-043-floors-you-lay.md); the v9 code moved it to v9 as it loaded. Andres's save was never read or written. The phone and 2-player steps are Andres's |
| Result | **Pass** after 2 small client fixes (`ebb9c86`), both re-checked in Studio |
| Score | **6/10**: A floor you laid upstairs can now look like the rest of your cinema: tap it in the Paint tab (a walled room, or the floor laid in one go), see the colour or material at once, APPLY it with any items picked, and one UNDO takes it all back; the stairwell stays open and the ceiling below stays grey. Held back because it changes nothing guests do, the gold outline shows seams between the pieces of a pick, footsteps on a painted floor still sound like the bare slab, and nobody has tried it on a phone or with 2 players |

How it was checked:

- Studio held main `0918057` (91 scripts). I pointed Studio's `PlayerData`
  at the test store and copied the 23 scripts in with a segmented kit:
  every new piece of text went up with its own length and checksum, and
  each script was rebuilt from what Studio held plus those pieces and
  checked again before it was written. The kits are in the project files,
  `floors-build/studio-kit-pr49/` (`seg-to-c907f41-from-studio-0156/`, the
  fix `fix-ebb9c86-from-c907f41/`, the way back
  `back-to-main-cc7138a-from-ebb9c86/`, the store scripts).
- I drove build mode with Studio's mouse and keyboard input (the rail's
  Build button, the Paint tab, colour and material chips, clicks on the
  floor and on a seat row, APPLY, UNDO, Page Up and Page Down) under a
  top-down camera held over the balcony. A watcher on the client logged
  the bottom line's text and the paint preview's parts
  (`workspace.BuildFloorPaint`) frame by frame; the server's parts
  (`FloorPaint` in the plot's `Floors` folder) and its `Areas` attribute
  gave what was painted. Screenshots for the looks, with the plot sign's
  name hidden on my screen; they stay in the project files
  (`floors-build/floor-paint/screens/`).
- Setup: the showcase has no walls upstairs, so I built a walled room on
  Floor 2 from 4 Walls (x 9 to 14, z 32 to 37, with a lamp inside), as
  requests from the client. A first room in front of the balcony's seats
  cut one seat row off from the guests (the build warning said so at
  once), so I sold it and built this one in the corner; no seat was cut
  off after that.
- Afterwards I put main `cc7138a` back (the build for Andres's playtest):
  all 95 scripts byte-exact (listing checksum 3809577305), with
  `STORE_NAME = "PlayerData_v1"` and no test scripts left anywhere. The
  place itself is not saved; Andres saves it (Ctrl+S).

## Checks

| Step (PR body) | Result | Evidence |
| --- | --- | --- |
| 0. Setup | Pass | 95 scripts byte-exact with `c907f41` (only `PlayerData`'s store name differs); the walled room built; no warnings |
| 1. Pick | Pass | Teal + Carpet, a click on the open balcony floor at (25, 40): the whole laid floor (x 9 to 31, z 32 to 46) drew in teal carpet with a gold outline, "APPLY (1)" lit green, the line "Teal + Carpet: click more, or press APPLY."; a second click there: left out (no preview parts, APPLY plain). A click inside the walled room at (11, 34): only the room and the floor under its walls (3 rectangles: 4 + 24 + 4 squares, the corners not included). A first try nearer the wall hit the wall's top from this camera and picked the wall (an item comes first, D-030); a second click on it left it out. See finding 2 for the preview over the stairwell |
| 2. APPLY | Pass | The room painted teal carpet on the server: 3 `FloorPaint` parts, 0.04 thick, `CanCollide` off, on the slab's top; the laid floor split into the room's area and the rest's. The success line ("2 things painted!" in step 5) stays 3.0 s, then the hint comes back; the paint stayed after DONE |
| 3. Underneath | Pass | From the ground floor, looking up under the room: the slab's underside is its own grey, no paint. In build mode's ground view the slabs and the paint are both hidden (`LocalTransparencyModifier` 1 on all 21 parts): nothing floats |
| 4. Standing | Pass | The player stood on the painted floor (Floor 2, 19.62 studs up) through 2 paints, one of which split the area under them and made 16 new slab and paint parts: not a stud of movement. A server probe (every 0.1 s) watched every guest: 2 guests were upstairs (1 seated in the balcony) while the floor between the seat rows was split off and painted back, which redrew the slab under the rows; no guest dropped through. (`/guests 10` brought nobody upstairs in 50 s; the balcony fills as shows sell) |
| 5. Items and floor together | Pass | Sky Blue + Tiles, the front seat row and the rest of the floor picked: "APPLY (2)", then "2 things painted!", the seat row in sky blue tiles and 18 paint parts round the stairwell; one UNDO: "Paint taken back on 2 things!", the row red leather again and that floor bare again (the room's teal from step 2 kept) |
| 6. Floor switch | Pass | The floor picked, then Page Down: the pick dropped (no preview parts, APPLY plain). See finding 1 for the line under it |
| 7. Save | Pass | Stop, then Play: the `Areas` text came back character for character (4 areas: sky tiles, the room, a gold marble patch, the aisle) and all 28 paint parts were drawn again |
| 8. Phone | Not run | Andres's phone. A tap goes through the same handler as the click here (`pointAt`), and the line says "tap" on a touch screen |
| 9. Main back | Pass | All 95 scripts match main `cc7138a` byte for byte; `STORE_NAME = "PlayerData_v1"`; no other scripts anywhere |
| 2 players | Not run | Andres |

No errors or warnings in Output during the test.

## Findings

1. **The Paint tab's line didn't follow the floor switch** (fixed in
   `ebb9c86`). Going up to Floor 2 with the Paint tab open, it still said
   "Pick a color or a material, then click what to paint." (not "or a
   floor"); after Page Down had dropped a pick, it still said "Sky Blue +
   Tiles: click more, or press APPLY." with nothing picked and APPLY dim.
   `Floors.go` now shows the paint line again in the Paint tab.
   *Re-check (R1) on `ebb9c86`*: Page Up gave "Pick a color or a material,
   then click what to paint, or a floor." at once; a pick, then Page Down:
   the pick dropped and the line "Pink + Wood: now click what to paint."
   **Pass.**
2. **The floor's preview covered the stairwell** (fixed in `ebb9c86`).
   The picked floor was drawn over the whole laid area, so the stairs
   disappeared under it while picking; APPLY then painted round the
   stairwell (the server lays paint on the slab's pieces), so the preview
   didn't match the result. `FloorTool.showPaint` now leaves stairwells
   out and draws each area's picked squares as few rectangles.
   *Re-check (R2) on `ebb9c86`*: the rest of the floor picked in Pink +
   Wood: 13 preview parts over 265 squares, none over the stairwell's 24
   (x 26 to 28, z 34 to 41), the stairs visible through the gold-edged
   opening. **Pass.**

## Notes

1. **The gold outline shows the seams of a pick.** Each piece of the
   preview has its own outline, so a pick round a stairwell or next to a
   painted room shows gold lines inside it. Readable, but one outline
   round the whole pick would look cleaner (follow-up).
2. **Footsteps on a painted floor sound like the bare slab.** The paint
   layer can't be stood on (so nobody drops through it), so Roblox reads
   the slab's material (`SmoothPlastic`) for footsteps, also on carpet.
   Carpet items placed upstairs still sound like carpet (follow-up).
3. **In a small walled room the walls cover part of its floor** from a
   high camera: a click near a wall hits the wall's top and picks the
   wall (items come first, D-030). The middle of the room picks the room.
4. **Areas with the same paint stay apart.** Painting the room the same
   look as the floor round it keeps two areas (so the room can be
   repainted alone later); the slabs under them are not redrawn.
5. **The first room cut a seat row off.** Building a room upstairs in
   front of a seat row is caught by the existing "Guests can't reach a
   seat" warning, as on the ground.
