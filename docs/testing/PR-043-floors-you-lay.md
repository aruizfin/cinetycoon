# PR #43: Floors you lay (unlock, then lay; walls on walls; floors rest on something)

| | |
| --- | --- |
| PR | [#43](https://github.com/aruizfin/cinetycoon/pull/43) |
| Code tested | `claude/project-thread-eqk21w` @ `5b75364` (main `19de6d3` plus floors you lay and "what holds a floor up stays"), then the fix `850f080`. After each copy every script was checked byte for byte against the branch (length and checksum): 85 of 85 matched, with `PlayerData` different only in its store name (the test store, below) |
| Decision | D-044 (DECIDED 2026-12-07 04:50 UTC on Andres's card: plan A, "floors you build"). Plan in [docs/16-FLOORS.md](../16-FLOORS.md) ("Floors you lay"), UI in [docs/05-UI.md](../05-UI.md) sections 5.10 and 5.11 |
| Tested | 2026-12-07, about 11:08 to 11:50 UTC (Andres approved the test on his card at 05:49 UTC). Claude played solo in Studio (a 1530 x 607 window) on a new test store, `PlayerData_layfloors1` (Studio only, never committed): a copy of the v6 showcase profile in `PlayerData_floorstest`, so the v6 to v7 step ran on real data. Andres's save was never read or written. The phone and 2-player steps are Andres's |
| Result | **Pass** after 2 fixes, both re-checked in Studio (`850f080`): a land price tag floating over the next tile took a click meant for a room's floor, and a preview with some red squares didn't say why they can't |
| Score | **7/10**: Building up now works the way Andres asked after his playtest: unlocking a tile lays nothing, a walled room floors in one click (60 squares in the test), + WALLS and UP put walls right on top of walls, a floor reaches at most 3 squares past a wall or pillar, and what holds it can't be sold or moved out from under it (the server refuses it too); held back because floors still add no income by design, there are no roofs or railings yet, the 3-square rule only shows once red squares appear, and nobody has tried it on a phone or with 2 players |

![A wall under the balcony that holds its floor up: SELL is grey and says why](../img/floors-you-lay-holds-in-studio.jpg)

How it was checked:

- Studio held main `19de6d3` (82 scripts, byte-exact). I copied the v6
  showcase profile into the new test store (lock cleared), pointed Studio's
  `PlayerData` at it, and copied the PR's files in five patches that check
  each script before and after (3 new ModuleScripts: `FloorAreas`,
  `FloorSupport`, `FloorPreview`). The kit is in the project files,
  `floors-build/studio-kit-pr43-5b75364/` (with `to-850f080/`,
  `from-850f080/` and the client helpers `ft-helpers.luau`).
- I drove build mode with Studio's mouse input (clicks, drags, the floor
  switch, a top-down camera held for exact squares), read the state from
  the client and the server (the `Areas` attribute on the plot's `Floors`
  folder, slab parts, items by level, the floor tool's label and squares,
  the ghost's tint), and sent a few requests straight from the client to
  check the server's answers. Screenshots for the looks.
- Server frames: a Heartbeat log on the server and the arrival time of each
  floor request.
- Afterwards I put main `19de6d3` back: all 82 scripts byte-exact, with
  `STORE_NAME = "PlayerData_v1"` and no test scripts left anywhere. The
  place itself is not saved; Andres saves it (Ctrl+S).

## Checks

| Step (PR body) | Result | Evidence |
| --- | --- | --- |
| 0. Setup | Pass | Studio on main `19de6d3` (82 scripts), the v6 showcase copied into `PlayerData_layfloors1`, PR files in: 85 scripts byte-exact |
| 1. The save step | Pass | The profile loaded as v7; the balcony's floor was laid where it stood (one area over its two tiles, 5 slab parts), its two seat rows and lamps still on it, and guests sat up there through the test |
| 2. Unlock | Pass | A $1,000 tag on another tile unlocked it: no slab, the faint white wash over it, the note says to press FLOOR |
| 3. Floor a room | Pass after fix 1 | The old showcase has no walled room on the ground, so I walled two test rooms first. Pointing at one: "Floor this room: 60 squares"; a click: "Floor laid: 60 squares!". My first click on it opened "Unlock Floor 2 over this tile for $1,000?" instead (finding 1) |
| 4. + WALLS | Pass | The second room: "36 squares, 7 walls up: $106"; LAY: "Floor laid: 36 squares! 7 walls copied up -$106."; UNDO took the walls back (+$106), UNDO again the floor ("Floor back as it was!") |
| 5. Support | Pass after fix 2 | A drag from inside the first room past its wall: "Floor: 19 squares, 16 can't", 19 green within 3 squares of a wall, 16 red beyond; letting go laid exactly the 19 green squares. The label didn't say why the 16 can't (finding 2) |
| 6. ERASE | Pass | A 4 x 4 drag over the end of a balcony seat row: "Take up 10 squares, 6 can't" (red under the seats); letting go: "Floor taken up: 10 squares." and exactly those 10 came up. Over the seats alone: "Something stands on that floor: move it first." UNDO: "Floor back as it was!", the balcony one area again |
| 7. UP | Pass | A wall of the first room: UP: "Wall copied up to Floor 2!", the same wall on the same squares and turn upstairs. A wall under unlocked floor with nothing laid: "Lay the floor on Floor 2 over it first: ▲, then FLOOR." and nothing sent |
| 7b. What holds stays | Pass | The old showcase has no pillars under its balcony, so its walls hold it; the wall at its corner was the only thing holding 4 squares. SELL grey, a click: "It holds up the floor above. Add a pillar near it first, or take that floor up." (picture above). MOVE far: the ghost red with the same words, PLACE grey. MOVE one square: "Move here", green, "Wall moved!". A Half Wall aimed at it: red, the same words, a click refused. The server answered `HoldsFloor` to a sale, a swap and a far move sent straight from the client. A pillar next to it: SELL still grey, rightly (note 1); a second pillar: SELL +$7, "Wall sold!", the floor unchanged |
| 8. Items and stairs | Pass | A Plant on unlaid Floor 2 squares: red, "Lay a floor here first: press FLOOR." (the server says `FloorNotLaid`). Stairs whose top lands under unlaid floor: "Stairs need floor laid above where they arrive." (server: `NoFloorAbove`). Every seat card said FULL (the showcase's screens are full), so a plant stood in for the seat |
| 9. Phone | Not run | Andres's phone |
| 10. Save and load | Pass | Stop saved v7 to the test store (167 things, the 3 laid areas, the 3 unlocked tiles, lock let go); Play: the same `Areas`, 167 things, and the white wash still over the unlocked tile's unlaid squares |
| 11. Server frames | Pass (note 2) | One server frame per floor action, idle at most 20.5 ms: a lay over a whole tile (86 squares laid) 32 ms, + WALLS on a room (6 walls) 34 ms, undos 30 to 37 ms, taking up the whole balcony (456 squares) 43 ms and its undo 38 ms. Other build actions before: 29 to 33 ms ([PR #34](PR-034-floors.md)) |
| 12. Main back | Pass | All 82 scripts match main `19de6d3` byte for byte; `STORE_NAME = "PlayerData_v1"`; no other scripts anywhere |
| 2 players | Not run | Andres |

Re-checks of the fix `850f080` (copied in, 85 scripts byte-exact, Play on
the `/showcase` cinema):

- **R1 (finding 1).** On Floor 2 in Browse 2 of the 14 price tags show;
  with the floor tool open, 0 show; BACK brings the 2 back. Pointing the
  floor tool at a tile not unlocked: "Unlock this floor first: press BACK,
  then tap a price tag." Pass.
- **R2 (finding 2).** A drag over unlocked, unlaid squares 3 to 8 squares
  from the wall below: "Floor: 15 squares, 25 can't: no wall or pillar
  near", the 15 green squares exactly those within 3 of the wall. Pass.

PR #40's re-checks, played here too (this branch holds main's PR #40
code):

- **R1.** The player stands 5.88 studs, 5.89 after a reset, walk speed 24;
  Output has no "[Plots] could not scale". Pass.
- **R2.** `/showcase`, then a wall at (16, 2) inside the street entrance:
  "Guests can't walk to 99 places in your cinema. Leave a way in, or build
  a Doorway." (96 seats, 2 counter lines and the exit). UNDO cleared it.
  Pass.

## Findings

1. **A price tag took the floor tool's click.** A land price tag floats
   8.5 studs over its tile, so from the build camera it sits over the
   rooms beside it: a click meant to floor a room asked "Unlock Floor 2
   over this tile for $1,000?" instead.
   Follow-up: fixed in `850f080`. The tags hide while the floor tool is
   open (the gold dashes still mark the tiles to unlock, BACK shows the
   tags), and on a tile not unlocked the label says "Unlock this floor
   first: press BACK, then tap a price tag." Re-checked (R1).
2. **"16 can't" didn't say why.** With some green squares the label only
   counted the red ones; the reason showed only when nothing could go.
   Follow-up: fixed in `850f080`: "N can't: no wall or pillar near" (or
   "not unlocked", "something stands there", "the stairs need them").
   Re-checked (R2).

## Notes

1. **Holding up can grow.** A v6 save's floor was laid over whole tiles,
   so parts of it rest on nothing; those squares never block a sale. But
   moving a wall can make it the only thing under some of them, and from
   then on they count: the wall moved one square in step 7b then needed a
   second pillar before it could be sold. That follows the rule (only
   floor held up now counts), and the message says what to do. A [Release]
   idea: when SELL is grey, flash the squares the piece keeps up.
2. **Taking up a whole balcony at once** is the heaviest action, one 43 ms
   server frame (about two and a half frames at 60 Hz) for 456 squares:
   fine for something rare. Measure again when floor paint lands.
3. **One reason for all the red squares.** A drag that crosses into a tile
   not unlocked and also has squares out of reach says "not unlocked" for
   all of them. Rare, and the dashed outline shows which tiles aren't
   unlocked.
4. The two test rooms for steps 3 and 4 closed the doorway of a back room
   in the old showcase, so "Guests can't reach 24 seats" stayed up during
   the test, as expected.
