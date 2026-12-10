# PR #54: Wall heights and pieces on top of walls

| | |
| --- | --- |
| PR | [#54](https://github.com/aruizfin/cinetycoon/pull/54) |
| Decision | D-053 ([docs/23-WALL-HEIGHTS.md](../23-WALL-HEIGHTS.md)), save v12 (`tall` on layout entries) |
| Code tested | `claude/project-thread-8o08n7` @ `e99fce5` on main `5f6490a`, then the 3 fixes the test found: `e03ca5f`, `d3fd606`, `d4de585` (the PR head). Before the test Studio held main `5f6490a` exactly (104 of 104 scripts, listing hash 1605065764). The PR's 7 scripts were copied in and every script checked by length and checksum after each copy: `BuildController`, `Systems/Build`, `Systems/Remotes`, `BuildCatalog`, `Logic/BuildGrid`, `Logic/BuildJournal`, `Logic/ProfileSchema` |
| Tested | 2026-12-10, about 05:42 to 06:23 UTC, on a new test store `PlayerData_wallheights1` (Andres's card "Test, merge, load in Studio"; his own save was never loaded). 5 Plays: each after the first loads the save back. A real phone and 2 players are Andres's |
| Result | **Pass after 3 fixes.** Walls stand any whole height from 2 to 16 studs ("15 studs tall: 1.5 walls"), lines, the Room card, MOVE and COPY keep it, and a wall, glass wall, pillar or slim window pointed at a wall sits on top of it up to the ceiling, with no Floor 2 bought. Lights hang over walls, nothing can be pulled out from under a piece on top, undo gives the money back, and heights and stacks load back after a rejoin. Found and fixed: a press on a far wall top laid a line behind the wall; the Room card stacked on walls; a piece on top of a wall was left out on rejoin when a floor was laid over that wall afterwards |
| Score | **7/10**: It does what Andres asked: on the ground floor, with no Floor 2, a wall can be 1.5 walls tall (any whole height from 2 to 16 studs) and a glass strip, pillar, window or poster can sit on top of a wall, so fronts and rooms get real shape (half-height partitions, clerestory glass, a pillar on a low wall). Held back because it goes one piece at a time (no line or room along wall tops, one piece on top of a wall), a placed wall's height changes only through MOVE, and phone and 2 players aren't tried |
| Expected score | 7/10: building freedom is a reason builders play a tycoon like this, and this answers the ask directly; 8 needs lines along wall tops and a quick height change on a selected wall (from the plan, before the test) |
| Why not 8 | The fiddly part of a nice front is a row of pieces on top of a row of walls, and today that is one click per piece. Changing a placed wall's height means MOVE, then ▲ ▼, then placing it again |

How it was checked:

- **Code and save.** I listed every script (104, all equal to main
  `5f6490a`), copied in the PR's 7 scripts in 4 calls, pointed
  `PlayerData` at the new test store, and checked the whole listing again:
  only `PlayerData` differed (the store's name). Each fix was copied the
  same way and checked against the fixed branch's listing (after
  `d4de585`: 104 of 104 equal but `PlayerData`).
- **Driving it.** Real clicks and keys in build mode (cards, ▲ ▼ and T G,
  placing, MOVE, COPY, SELL, R, UNDO), with the build camera's own 55
  degree view and with a camera held over the walls. The server rules
  were also hit straight through the build remotes (place, move, sell,
  turn, lay floor) to check each refusal and its reason code. A client helper read each placed model's attributes
  and the studs it is drawn over (`wh-helpers.luau` in the kit).
- **Saves.** Rejoins (Stop, Play) re-load the layout through
  `BuildGrid.sanitize`; the test store's save was read once: version 12,
  `tall` and `lift` saved.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | Studio holds main `5f6490a`; copy the PR in, test store on | Pass: 104 of 104 equal to `e99fce5` but `PlayerData` |
| 2 | Heights: pick a Wall: HEIGHT 10; T to 15; T at 16; G down to 2 | Pass: "15 studs tall: 1.5 walls.", "That's as tall as it goes: the top of the floor.", "That's as short as it goes." A Wall placed at 15 is drawn 0 to 15 |
| 3 | A line at 13, the Room card at 12, MOVE, COPY | Pass: the line's 4 pieces (wall, wall, short wall, pillar) all 13; the Room card's 8 pieces all 12; MOVE starts from the wall's 15 and G while moving placed it at 14; COPY of a 13 short wall kept 13 |
| 4 | On top: a Wall pointed at a 13 wall | Pass: "Wall on top: $15", drawn 13 to 16, placed with lift 13 |
| 5 | A Glass Wall at a Wall; T; G | Pass: "Swap in Glass Wall: $15 (T: on top)"; T: "Glass Wall on top: $30" and "On top of that wall, up to the ceiling. G swaps it in instead."; G: back to the swap and "It swaps in for that wall. T puts it on top instead." |
| 6 | A Slim Window on a Short Wall made 4; a Window Wall on a 10 wall | Pass: the window sits from 4 to 16; the Window Wall's ghost is red: "Too tall to fit on top of that wall. Make the wall shorter, or use a smaller piece." |
| 7 | A piece set ON TOP, pointed at a wall top away from the middle of the screen | **Finding 1**, fixed in `e03ca5f`: the press put a piece down on the floor beside the wall instead of on top. Re-check: Glass Wall on a 13 wall (lift 13), and with the build camera's own view a Wall on a 14 wall (lift 14) |
| 8 | The Room card over a wall | **Finding 2**, fixed in `d3fd606`: it showed ON TOP. Re-check: HEIGHT 10 and a ghost on the floor |
| 9 | Server rules through the remotes | Pass: sell, move, turn or resize a wall holding a piece: `HoldsUp`; moving it to the same spot: fine; the piece on top moved down to the floor and back up: fine; a wrong lift: `NotOnWall`; a piece on top with a height: `Invalid`; a Window Wall on a 10 wall: `TooTall`; a doorway on top: `Invalid`; heights 17, 1 and 12.5: `Invalid` |
| 10 | A Glass Wall swapped into a wall holding a piece; SELL and R on it | Pass: swapped as tall (13), the piece on top stayed; SELL and R say "Something stands on top of it. Move or sell that first." and send nothing |
| 11 | Lights: a Poster raised to 10 over a wall; a Film Poster pointed at a wall | Pass: both at 10; the second's label "Film Poster on top: $25" |
| 12 | Undo: a wall at 12, a Glass Wall on top, UNDO twice | Pass: "Took it back +$30!", then "+$15!", cash back where it was |
| 13 | Rejoin | Pass: every height and stack loaded; the store's save is version 12 with `tall` and `lift` |
| 14 | Floor 2 bought over one tile and laid over a stacked wall | Pass: the piece on top stops at the floor (10 to 15), the wall under it stays 10; a bare wall under the floor grows to 15 |
| 15 | Rejoin again | **Finding 3**, fixed in `d4de585`: "1 saved item(s) no longer fit and were left out": the piece on top from step 14 |
| 16 | Re-check 3: a Wall on top of a wall under the laid floor; a Poster over another one; then a wall and a Poster over it in the open, Floor 2 laid over them and over 3 stacked walls; rejoin | Pass: all placed (each wall under drops to its own height, the piece on top fills up to the floor); after the rejoin 38 of 38 items, the same lifts, heights and drawn heights, both floor areas, no "left out" line |
| 17 | Guests and output | Pass: no unreachable warnings; with `/staff 3` guests sat (8, then 12 seated) and cash rose; no game errors |
| 18 | Phone, 2 players | Andres's |

## Findings

1. **A press on a far wall top put a piece on the floor.** With a piece
   set ON TOP pointed at a wall's top away from the middle of the screen,
   the press aimed at the wall (right) but the drag that starts on every
   press followed the floor under the pointer, which is a few squares
   behind a tall wall in the 55 degree view, so it counted as a drag and
   laid a line on the floor there instead.
   Follow-up: fixed in `e03ca5f`: a press aimed at a wall puts one piece
   on top or swaps one in, never starts a line. Re-checked (step 7).
2. **The Room card stacked on walls.** Over a wall it showed the ON TOP
   ghost, so a press there would put one wall on top instead of starting a
   room.
   Follow-up: fixed in `d3fd606`: the Room card always draws from the
   floor. Re-checked (step 8).
3. **A piece on top of a wall was left out on rejoin.** It went on top in
   the open; Floor 2 was laid over the wall afterwards (allowed: the wall
   kept its height and the piece filled up to the floor). On the next load
   the rule "a wall that grows to a floor takes nothing on top"
   (`NoRoomOnTop`) refused it, and it couldn't go back on the floor. A
   light hung over a wall had the same trap.
   Follow-up: fixed in `d4de585`: one rule everywhere, whichever came
   first: a wall with something on top of it or hung over it keeps its
   own height (it was already drawn that way). So a piece can go on top of
   a wall under a floor or a wall above too, lights hang over such a
   wall, and a wall goes in under a hung light at its own height.
   `NoRoomOnTop` is gone. New Lune test: a save in any order with a floor
   laid over a piece on top and two hung posters loads all 6. Re-checked
   (step 16).

## Notes

1. **Not fixed, polish:** "(T: on top)" also shows on a swap at a wall
   that already holds a piece on top (T then shows a red ghost,
   `Overlap`); tall walls near the camera hide floor squares behind them
   in the 55 degree view (since D-049).
2. **Under a floor, a wall made 14 or 15 tall** with a piece on top: the
   piece is drawn its least height (2 for a Wall) from the wall's top, so
   half of it sits inside the slab. Harmless.
3. **Finding 3's client side** (a light pointed at a wall under a floor
   now sits on its top) was not clicked in Studio; its server rule was
   re-checked through the remotes and in Lune.
4. Screens (the plot sign kept out):
   `/mnt/project-files/wall-heights/screens/pr54-stacks-side.jpg` (walls
   at 13 and 15 with pieces on top) and `pr54-stacks-seats.jpg`.

## Re-checks

All three findings re-checked (steps 7, 8 and 16). Phone and 2 players
are Andres's. After the merge Studio gets main with `PlayerData_v1` back
(Andres's card).
