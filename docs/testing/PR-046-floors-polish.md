# PR #46: Floors you lay, polish (see where a floor can go and what holds it up)

| | |
| --- | --- |
| PR | [#46](https://github.com/aruizfin/cinetycoon/pull/46) |
| Code tested | `claude/project-thread-eqk21w` @ `73cdec9` (main `a03c46e` plus the polish), because Studio held main `a03c46e`. After the copy every script was checked byte for byte against that commit (length and checksum): 89 of 89 matched, with `PlayerData` different only in its store name (the test store, below). The PR head `649bfa2` is the same commit with main `73a454d` (PR #42, catalog wave 1) merged in: a clean merge, the polish lines in `BuildController` and `BuildGrid` are the same before and after it, and 888 tests pass on it |
| Decision | D-044 (DECIDED 2026-12-07 04:50 UTC on Andres's card: plan A, "floors you build"). This is slice F6 in [docs/16-FLOORS.md](../16-FLOORS.md); UI in [docs/05-UI.md](../05-UI.md) sections 5.10 and 5.11. No new decision |
| Tested | 2026-12-07, about 21:23 to 21:37 UTC (Andres approved the test on his card at 20:11 UTC). Claude played solo in Studio (a 1530 x 607 window) on the test store `PlayerData_layfloors1` (Studio only, never committed), which holds the v7 showcase from the [PR #43 test](PR-043-floors-you-lay.md). Andres's save was never read or written. The phone and 2-player steps are Andres's |
| Result | **Pass**, no fixes needed |
| Score | **7/10**: Building up now shows its one hard rule before you run into it: a brighter wash marks the squares a floor can rest on (a drag's green stopped exactly at its edge), and a grey SELL, or a refused move, turn or swap, paints the squares it holds up in red with a count, so "it holds up the floor above" finally says which floor; held back because it explains floors rather than adding a new reason to build them, there are still no roofs or railings, and nobody has tried it on a phone or with 2 players |

How it was checked:

- Studio held main `a03c46e` (89 scripts, byte-exact). I pointed Studio's
  `PlayerData` at the test store and copied the PR's 2 scripts in as
  patches that check each script before and after. The kit is in the
  project files, `floors-build/studio-kit-pr46/` (`to-pr46-from-a03c46e/`,
  `from-pr46-to-a03c46e/`, the store scripts and the client helpers
  `ft-helpers.luau`).
- I drove build mode with Studio's mouse and keyboard input (clicks, a
  drag, R, F, the floor switch, a top-down camera held for exact squares).
  A watcher on the client logged, frame by frame, the red squares' parts
  and label (`workspace.BuildFloorPreview`) and the bottom line's text and
  colour, so each step has times to the hundredth of a second. The guides'
  parts (`workspace.BuildGuides`) gave the wash. Screenshots for the looks;
  they stay in the project files (`floors-build/floors-polish/screens/`).
- Setup: in the showcase no wall is ever the only thing under a square
  (the pillars and the stairs share them), so for steps 3 and 4 I built a
  Wall at (25, 45) under the balcony's edge and sold the pillar beside it
  at (25, 44), both as requests from the client; that wall then held 10
  squares alone. Afterwards I put a pillar back at (25, 44) and sold the
  test wall: the store's layout is as it was (166 things, the same 6
  holders; the pillar has a new id).
- Afterwards I put main `a03c46e` back: all 89 scripts byte-exact, with
  `STORE_NAME = "PlayerData_v1"` and no test scripts left anywhere. The
  place itself is not saved; Andres saves it (Ctrl+S).

## Checks

| Step (PR body) | Result | Evidence |
| --- | --- | --- |
| 0. Setup | Pass | Studio on main `a03c46e` (89 scripts), `PlayerData` on `PlayerData_layfloors1`, the 2 scripts patched: 89 scripts byte-exact with `73cdec9` |
| 1. The wash | Pass | On Floor 2 the unlocked squares with no floor show two washes: brighter (`CanLay`, white at 0.75) on the 9 x 4 squares within 3 of the walls below and on the row along the balcony's edge, which the pillars and the wall below reach; faint (`Unlaid`, 0.92) on the 9 x 12 squares nothing below reaches. A floor-tool drag from (3, 33) to (5, 40): "Floor: 9 squares, 15 can't: no wall or pillar near", the 9 green squares exactly the bright ones and the 15 red ones exactly the faint ones. A right click cancelled the drag; nothing was laid |
| 2. Grey SELL | Pass | The balcony pillar at (12, 39): SELL grey. A click: the bottom line "It holds up the floor above. Add a pillar near it first, or take that floor up." in red for 3 s, and 35 red squares on Floor 2 (the 7 x 5 only that pillar holds, at Floor 2's height) labelled "It holds up these 35 squares of Floor 2"; gone after 4.06 s. Again, then a click on the next pillar: gone at that moment, 1.5 s in (that pillar selected, its SELL grey too) |
| 3. MOVE | Pass | The pillar at (19, 39), MOVE to (5, 37): the ghost red; a click to place it: refused before anything was sent (no request reached the server), the red line for 3 s, and its 35 squares in red, "these 35 squares", for 4.06 s |
| 3. ROTATE | Pass | The test wall, R: its next turn that fits would leave 2 squares with nothing under them: "It holds up these 2 squares of Floor 2" on those 2 squares, the red line; the wall didn't turn and nothing was sent |
| 4. Swap | Pass | Half Wall picked and aimed at the test wall: the ghost snapped onto it, red, its label already saying "It holds up the floor above..."; a click: refused, "It holds up these 10 squares of Floor 2" on the 10 squares it holds alone; still a Wall, nothing sent |
| 5. Floor tool after | Pass | A grey SELL on the pillar at (12, 39), ▲ to Floor 2 1.3 s later (the squares went with the mode change, "Building on Floor 2."), F 0.5 s after that: the floor tool opened with its own preview ("Floor laid here" on the middle square), still showing 11.5 s after the grey SELL, well past the red squares' 4 s timer |
| 6. Phone | Not run | Andres's phone. A tap on the grey SELL goes through the same button handler as the click here (the action bar's blocked press) |
| 7. Main back | Pass | All 89 scripts match main `a03c46e` byte for byte; `STORE_NAME = "PlayerData_v1"`; no other scripts anywhere |
| 2 players | Not run | Andres |

No errors or warnings in Output during the test. Client only: no server,
save or remote change, so no server frames to measure.

## Findings

None.

## Notes

1. **Any mode change hides the red squares**, going up a floor too. They
   are drawn at the height of the floor they belong to, so the ground
   view shows them where they are; nothing to fix.
2. **The red line goes after 3 s, the squares after 4 s.** The squares'
   own label still says what they are once the bottom line is back to
   its hint.
3. **A refused move or swap already says why before the click** (the
   ghost's label, from PR #43); the click adds the squares. A grey SELL
   had only the words before this PR.
4. **Phones turn a wall with MOVE, ROTATE (R), PLACE**, because a wall or
   pillar's bar shows UP where ROTATE was (D-044). That PLACE is the MOVE
   case in step 3, so a phone gets the squares there too.
