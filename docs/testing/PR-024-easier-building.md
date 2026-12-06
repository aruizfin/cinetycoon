# PR #24: Easier building (drag lines and floor areas, doors into walls, undo)

| | |
| --- | --- |
| PR | [#24](https://github.com/aruizfin/cinetycoon/pull/24) |
| Code tested | `claude/project-thread-eqk21w` @ `e4a4ed9` (main `599ea94`'s game code, the city island map included, plus the PR's 7 files), then with the two fixes from `b70ce07` (BuildController) and `d43ee19` (BuildGrid). Each copied script was checked byte for byte against the branch (length and checksum). Studio held `599ea94`, from before PR #28, so the test ran without the projector: #28 doesn't touch drags, swaps or undo, and copying it would have moved Andres's save to v5 ahead of the queue. The save stayed v4 |
| Decision | D-031 (DECIDED 2026-12-06 by Andres's card "Drag, undo, doors first"): slice 1 of easier building on the same 2-stud grid. Plan in [docs/10-EASIER-BUILDING.md](../10-EASIER-BUILDING.md), UI in [docs/05-UI.md](../05-UI.md) section 5.9 |
| Tested | 2026-12-06, about 02:16 to 02:52 UTC. Claude played solo in Studio (a 1278 x 607 window) on Andres's save: $11,533, his walled-in cinema with 3 seat rows and one Doorway, 19 placed items, guests coming and going. Plot 1 sits turned 210 degrees on the island, so every step ran on a turned plot. The phone and 2-player steps are Andres's |
| Result | **Pass** after two fixes. The first Play found that the client didn't load at all: BuildController had grown past Luau's limit of 200 locals in one function. Step 6 found that a wall line short on cash left a hole: a red wall, then a cheaper Short Wall built after it. Both fixed and re-checked. Two steps expected the wrong thing (steps 2 and 4, see the notes) |
| Score | **7/10**: building is the core of the game and now takes a fraction of the clicks: drag a whole wall line or floor area at once, swap a wall for a door in place, and take back mistakes with UNDO and your money back, all checked by the server; held back by boxes instead of the real items while you drag, no room tool or copy yet, long labels that wrap onto two lines, and a phone layout nobody has checked yet |

How it was checked:

- I backed up Andres's save first (a JSON copy of his DataStore entry,
  kept in the project files as `easier-building/andres-save-before-pr24.json`).
- I copied the 5 changed scripts into a backup folder, applied the PR's
  changes to them, added the 2 new modules (`DragPreview`, `BuildJournal`)
  and checked all 69 scripts against `e4a4ed9`, byte for byte.
- I pressed Play and opened build mode on plot 1 with a fixed camera from
  above, so each cell has a known spot on the screen. I dragged with
  Studio's mouse input (press, move, release) and typed the dev commands
  in the chat box.
- I read the drag's boxes and label, the cash, the layout and the undo
  journal's end time (`UndoUntil`) from the client and the server.
- The drag label and the gold swap label are BillboardGuis drawn on top
  (`AlwaysOnTop`), which Studio's screen capture leaves out: I read their
  text from the client and turned `AlwaysOnTop` off for a moment to see
  them. No screenshots were kept.
- The fixes went in the same way and were checked byte for byte.

Afterwards I sold the 51 test items, put the cash back with `/setcash`
($15,838 at the end: the $14,070 he had before the test's first
`/setcash`, plus about $2.75 a second of income since), put main's 5
scripts back and deleted the 2 new modules. All 67 scripts then matched the
listing I took before the test, byte for byte. His save in the DataStore
then held the same 19 items at the same cells and turns as the backup,
nothing painted, the same land and upgrades, still v4.

## Checks

| Step (PR body) | Result | Evidence |
| --- | --- | --- |
| Load: Play opens with the PR's code | Pass after fix 1 | The first Play failed: the client stopped loading (finding 1). After the fix the HUD and build mode open and the Output is clean |
| 1. Wall line | Pass | Wall picked, pressed on the floor and dragged: green boxes grew from the ghost along the plot's own grid lines (the plot is turned 210 degrees) and sat on the cells the walls then landed on. The label over the last box gave the count and the total; on release the walls were built, the cash dropped by that total and the gold square spread |
| 2. Turns, corners, gaps | Pass (the step's text was wrong) | Dragging down from a Wall turned the walls to run that way; a line started at a wall's end joined it without overlapping; dragging across a wall with a gap filled only the gap. A seat in the way did not show red: a wall line steps over every taken cell (that is how it fills gaps), so the line simply left out the seat's cells. Red shows on seat and decor lines instead (note 1) |
| 3. Seats | Pass | Rows of 4 Seats dragged sideways stood side by side, facing the same way; R during the drag turned them all. Turned rows dragged along their depth stand back to back (note 3) |
| 4. Floor area | Pass (the step's text was wrong) | Carpet dragged as a rectangle: big 8 x 8 tiles inside, small 2 x 2 tiles at the edges. Over land he doesn't own the area just stops at the edge of his land, with no red there (note 2) |
| 5. A click is still a click | Pass | With Wall picked, a click without dragging placed one wall where the ghost was, on release |
| 6. Cash | Pass after fix 2 | `/setcash 40` and a wall line ending in a Short Wall and a Pillar: 2 walls green, the 3rd red, but the cheaper Short Wall after it was green again, and letting go built a hole into the line (finding 2). After the fix, everything after the first item the cash can't pay for is red, and letting go built exactly 2 walls |
| 7. Swap | Pass | Doorway picked and aimed at a Wall: the ghost snapped onto it in gold, "Swap in Doorway: $15"; the click turned the wall into a doorway in the same paint and took $15. A Wall aimed at that Doorway said "+$15 back". Guests walking through the swapped doorway was not watched: it is the same item as a placed Doorway, which guests walk through since PR #14 |
| 8. Undo | Pass | After a line of walls, a sale, a move, a paint and a swap, UNDO (and Ctrl+Z) took each back, newest first, with the money, and the note said what it did. With nothing left: "Nothing to undo." and UNDO dims. Left alone, UNDO dimmed by itself: 125.8 s after placing a wall it was dimmed without a press and `UndoUntil` had passed; Ctrl+Z then did nothing and the wall stayed |
| 9. Undo needs the cash to buy back | Pass | After a sale and `/setcash 0`, UNDO said "You need more cash to buy it back."; with `/setcash 100` it came back |
| 10. Phone emulator | Not run | Andres's step (LINE and AREA in the action bar) |
| 11. 2 players | Not run | Andres's step (each player's undo only touches their own cinema; the unit tests keep one journal per player) |
| 12. No errors in the Output | Pass | Clean after the fixes, through the re-checks, the 2-minute wait and the clean-up |

## Findings

1. **The client didn't load: BuildController went past 200 locals.** Luau
   allows at most 200 local variables in one function, and a file's main
   chunk counts as one. This PR added about 25 more at the top of
   BuildController, which took its main chunk past the limit. Studio refused to compile the file, and the
   client's Main requires every controller before it starts any, so nothing
   loaded: no HUD, no build mode. The Lune tests passed because no test
   loads BuildController.

   **Follow-up:** fixed in `b70ce07`. The D-031 functions now live in three
   tables (`Drags`, `Swaps`, `Undo`) instead of a local each, which leaves
   room under the limit. A new test, `tests/Compile.spec.luau`, compiles
   every file under `src` with Luau's own compiler, so this fails in CI
   from now on. Lune's compiler is a few locals stricter than Studio's, so
   it fails first. Re-checked: Play loads, the HUD and build mode open,
   the Output is clean.
2. **A wall line short on cash left a hole.** A drag builds the green items
   and skips the red ones. With $40, a line of 3 Walls ($15 each), then a
   Short Wall and a Pillar showed the 3rd Wall red. But the cheaper Short
   Wall after it fit in what was left, so it showed green, and letting go
   built two walls, a gap and a short wall.

   **Follow-up:** fixed in `d43ee19`. Once the cash runs out, every entry
   after that is red too, even a cheaper one, so a line is always built
   from its start with no hole (`BuildGrid.fitMany`). A unit test lays that
   line with $40 and expects exactly 2 built. Re-checked in Studio: the red
   boxes only come at the end of the line, and letting go after
   `/setcash 40` built exactly 2 walls.

Notes, not bugs:

1. Step 2 expected a seat in a wall line's way to show red. A wall line
   steps over every taken cell instead (items, the counters' lanes, the
   cells kept free by the entrance and exit), which is what lets a drag
   over a wall fill only its gaps. Red shows on seat and decor lines, which
   are copies laid side by side: a copy that overlaps something, or a seat
   past a screen's 24, is red. The PR body now says so.
2. Step 4 expected red over land he doesn't own. A floor area only lays
   tiles on free cells of land you own, so it stops at the edge of your
   land. The PR body now says so.
3. Rows of seats turned and dragged along their depth stand back to back.
   Guests could still reach every seat (the server found none cut off) and
   sat in them. Leaving a walkway between rows is up to the player.
4. Long labels wrap onto two lines: the label is 320 pixels wide and its
   text scales to fit. Polish for the UI restyle (PR #26).
5. Whether the labels read well on a real screen needs Andres's eyes, since
   the screen capture leaves out labels drawn on top.

## Re-checks

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| R1 | Play with `b70ce07`'s BuildController | The client loads: HUD, build mode, a clean Output | Pass |
| R2 | `/setcash 40`, drag a wall line that ends in a Short Wall and a Pillar, let go | Red boxes only at the end; exactly 2 walls built | Pass |
| R3 | Phone emulator: LINE and AREA | A finger on the ghost draws the line or area; PLACE builds it, CANCEL drops it | Not run (Andres) |
| R4 | 2 players: each one builds and presses UNDO | Each undo only touches its own cinema | Not run (Andres) |

## Score

**7/10.** Building is the core of the game and now takes a fraction of the
clicks: drag a whole wall line or floor area at once, swap a wall for a
door in place, and take back mistakes with UNDO and your money back, all
checked by the server; held back by boxes instead of the real items while
you drag, no room tool or copy yet, long labels that wrap onto two lines,
and a phone layout nobody has checked yet.

Expected before the test: 7/10. It held. Once the two bugs were fixed,
lines, areas, swaps and undo did what they promise on a turned plot, and
the money added up after every undo. Nothing lifted it past what slice 1
is: a faster way to build the same things.

What would raise it: slice 2 (the real item as the ghost while you drag, a
room tool that draws four walls and a door, and copy) and a phone check:
about 8.
