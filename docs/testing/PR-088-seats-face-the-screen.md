# PR #88: New seats face the screen they can see, amber hint when they can't (round 4 playtest)

| | |
| --- | --- |
| PR | [#88](https://github.com/aruizfin/cinetycoon/pull/88) |
| Follows | Claude's new-player playtest round 4, run 1 (2026-12-25, `/mnt/project-files/playtest-2026-12-25-round4/`: timeline 32:20 to 37:07, shots 10, 10a, 10b); part of finding 6 of the round 3 report |
| Decision | None: nothing in the Decision Log says which way new seats start. No save change, no server, remote or rule change |
| Code tested | `claude/project-thread-lu5u5m` at `a1cbed0` on main `d776e5c` (PR #87 in, save v18), 3 scripts: `Client.Controllers.BuildController` (changed), `Client.Controllers.SeatAim` and `Shared.Logic.SeatFacing` (new). Code listing 147 / 2225035611 |
| Approval | Andres's card "Yes, merge all that pass" (2026-12-25 08:55 UTC) names the seat fix: green checks and a passed Studio test on a test save; his own save untouched; nothing published |
| Tested | 2026-12-25, 16:07 to 16:18 UTC, Studio over MCP, one player, test store `PlayerData_seats1` (new save), the PC window (1530 x 596) and an iPhone 7 (667 x 375) |
| Result | Pass, 13 of 13 steps. No code change after the test |
| Score | 5/10 |
| Expected score | 5/10: it removes a confusing moment at the 2nd screen (the round 4 player lost about 3 of 6 minutes on the seats goal checking a backwards row, and its guests said CAN'T SEE!) and saves R presses on every row; new players should never notice it, which is the point, but it is no reason to play or come back |

## What changed

| | Before | Now |
| --- | --- | --- |
| A seat's ghost | Starts at turn 2 (toward the back of the plot, where the starter screen is), or the last turn R gave that card. By a 2nd screen turned 3 that is sideways, and one R makes it face away | Faces the nearest screen it can see and turns again as it moves: of the screens whose picture it is in front of, on its own floor first (else a floor below that isn't the basement), the nearest it would see facing it squarely (`CrowdReactions.sees`, the rule behind CAN'T SEE!), else the nearest. In front of none: turn 2, as before |
| R / ROTATE | Turns it | Turns it; the ghost then keeps that turn as it moves, until another card is picked. COPY keeps the copied seats' turn. A drag keeps the turn it began with; R during a drag turns the line, as before |
| Seats that see no screen | Green, no word; the guests say CAN'T SEE! | Amber before they go in: the ghost (placing or moving) with "Not facing a screen: R turns it" ("ROTATE turns it" without a keyboard), or "Can't see a screen from here" when no turn would help; each such row of a dragged line amber, and the line's label adds the hint when every row is blind. PLACE stays on. A row that partly sees says nothing |

Unit tests: `tests/SeatFacing.spec` (20): the starter's rows (turn 2, every seat sees, blind at 0, 1, 3); round 4's case (2nd screen at the side land's west edge, turned 3: a Row of 8 by it turns to 1, all 8 seats see; blind at 3 and 0); nearest of two screens; a seen screen over a nearer unseen one; behind every screen (no turn); floors (balcony to the ground, own floor first, never upstairs, the basement only from the basement); `CrowdReactions.sees` decides; a partly-seeing row; the R order (3 presses from turn 2); a recliner halfway between two screens; and every seat item on every cell of two layouts (the 2nd screen beside the starter; a screen on each side): never blind at its automatic turn where another turn sees. 1,594 tests pass; StyLua, Selene, luau-lsp (both solvers) clean. `BuildController` keeps its one free top-level local (it is at Luau's limit of 200): `defaultRotation` moved to `SeatAim`.

Found and fixed while waiting for Studio (2026-12-25, a search over every cell): a recliner, a row of recliners or a love pod flipped between two turns on every frame on 46 cells of the round 4 layout, most of them in the lobby and the auditorium. Their middle moves half a cell as they turn, and the ghost's turn was worked out from the middle at the turn it already had. Each screen is now judged from the middle at the turn that faces it, so a cell has one answer.

Trial merges of `b68173b` with the open PRs: #84, #85, #86 and #87 each clash only in CHANGELOG.md's top lines (keep both). With #86 (the only one that touches `BuildController`): clean code merge, headroom still 1 local, 1,628 tests pass.

## Studio steps (plan)

Kit: `/mnt/project-files/seat-facing/studio-kit/` (README there: patch from Studio's own main text, checked against the PR's fingerprints; the 2 new modules made and taken out again; client probe `_G.sfc`). Test store `PlayerData_seats1` (new, never `PlayerData_v1`). Never save the place. Leave Studio exactly as found.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Copy and listing | Hand-over listing = main's (132 / 3162309960, raw 132 / 4045502924 on playtest3); after `patch()`, main + PR 88 (134 / 4011376498) and `diff()` "same as main + PR 88" | Pass. Hand-over listing 145 / 3392084885, raw 145 / 2702243097 (main `d776e5c`); with the PR 147 / 2225035611. (The numbers at the left were for an older main) |
| 2 | Starter cinema, new save (`/cash` for money): Seating, Row of 4 Seats | The ghost faces the screen (turn 2), green, "Row of 4 Seats: $200", anywhere in the auditorium and the lobby; `sfc.ghost()` agrees with the rule (toward 2, 4 of 4 see) | Pass. Turn 2 everywhere in the auditorium and the lobby, green at $200 where it fits, 4 of 4 see |
| 3 | Round 4's case: buy tiles (1,1) and (1,2), Cinema Screen card (the ghost jumps to the side land, turned 3), PLACE; then Row of 8 Seats in front of it | The row's ghost turns to 1 and stays green ("Row of 8 Seats: $400"); moved back into the starter's auditorium it turns to 2; back by screen 2, 1 again | Pass. The screen went in at the west edge, turned 3. The row: turn 1, green, 8 of 8 see; in the auditorium 2; back by screen 2, 1 again |
| 4 | By screen 2, R four times | Each R turns it one step and it stays put as it moves; at turn 3 (backs to the picture) and 0: amber, "Not facing a screen: R turns it"; at 1 green; turn 2 green or red as its cells allow (3 of its seats see screen 1's end past the wall: walls are left out, as for CAN'T SEE!) | Pass. Turn 3: amber, "Not facing a screen: R turns it", and it kept that turn as it moved; 1 green again. Turns 2 and 0 were red there (they cross the wall), so amber at 0 was not seen in Studio (the unit tests cover it) |
| 5 | PLACE at turn 3 beside one at turn 1; watch a show from behind them (`sfc.hold`, `sfc.words`) | PLACE works at turn 3. CAN'T SEE! comes from the turn-3 row only: the hint predicted it | Pass. Both went in. Over two shows CAN'T SEE! came 4 times and WHERE?! once, all from the turn-3 row; the turn-1 row beside it said WHOA!, OOH! and HA HA! |
| 6 | Pick Row of 8 Seats again | The ghost faces the screen again (the R turn is forgotten) | Pass. Turned to 3 by hand, cancelled, picked again: turn 1 at screen 2, 2 in the auditorium |
| 7 | Select the turn-1 row, COPY, aim the copy into the main room | The copy keeps turn 1 (no auto-turn); amber there if it sees no screen | Pass. The copy kept turn 1 in the auditorium. It was green there: the rule leaves walls out, so its seats "see" screen 2 through the wall (known limit) |
| 8 | Drag lines: (a) from a ghost facing screen 2; (b) R to 3, then drag; R during the drag | (a) green boxes, "Row of 8 Seats xN: $..."; (b) amber boxes, the label adds ". Not facing a screen: R turns it"; R turns the line, green at 1 | Pass. (a) 5 rows of 4: green, "Row of 4 Seats x5: $1,000"; (b) R twice during the drag: 5 amber boxes, "Row of 4 Seats x5: $1,000. Not facing a screen: R turns it". PLACE worked, one UNDO took all 5 back |
| 8b | With the 2nd screen in: Recliner aimed at cells 21,12 and 18,26 (two of the 46 it flipped on) | One steady turn on each (2, then 1): `sfc.log()` shows no change while the pointer rests | Pass. Turn 2 on 21,12 and turn 1 on 18,26, no change in 2 s on each |
| 9 | MOVE the turn-1 row and turn it with R | The ghost keeps its own turn as it moves (no auto-turn in MOVE); at a turn that sees no screen: amber with the hint instead of "Move here" | Pass. MOVE kept turn 1 all over the auditorium ("Move here"); turned to 3: amber with the hint |
| 10 | Floors: `/showcase` (4 screens, a balcony), a seat on Floor 2 and on the ground in each room | Each faces the nearest screen it can see (the balcony's: the screen below or on its floor); `sfc.ghost(1)` agrees. `/showcase off` before Stop | Pass. Seat turned to 1, 3, 2 and 2 in the four rooms on the ground, and to 2 on the balcony |
| 11 | Phone-sized window with touch (Studio's device emulator) | The hint says "ROTATE turns it"; dragging the ghost turns it as on a computer | Pass (iPhone 7 in Studio's simulator, so touch without fingers). "Not facing a screen: ROTATE turns it"; the ghost dragged from screen 2 into the main room turned from 1 to 2 |
| 12 | Output | No warnings or errors from the game's scripts; `sfc.errors()` | Pass. None in 7 minutes of play |
| 13 | End | The PR stays in the build (it passed) and the next PRs of the same turn go on top; the final state of Studio is in the last one's log. Never saved | Done |
| 14 | 2 players | Not needed: client only, nothing sent or shared changes | |

## Pictures

Kept outside the repo (pictures from Andres's Studio stay in project files):
`/mnt/project-files/seat-facing/studio/pr88-amber-row-and-line.jpg` (the amber
row, and the amber line of 5 dragged rows)

## Known limits

* Walls are left out, as they are for the guests' CAN'T SEE!: a row in the
  next room counts a screen through the wall.
* The hint speaks only while you place, copy, drag or move seats. A backwards
  row that a save already has says nothing in build mode; its guests do.

## Score

**5/10.** New seats turn to the nearest screen by themselves, and a row that would see nothing goes amber and says so before it is paid for. In the test the hint and the guests agreed every time. It takes a confusing moment out of the 2nd screen's building (the round 4 player lost about 3 of 6 minutes there), which a new player will never notice, and it is no reason to play or come back.
