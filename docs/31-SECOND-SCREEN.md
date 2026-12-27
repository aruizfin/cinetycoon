# 31. Second screens that fit (D-065)

**Status: PROPOSED** (Claude, from finding 1 of the round 2 playtest,
2026-12-24). In code; waiting on the Studio test. No save change, no server
change, no new placing rule.

## 1. Why [MVP]

Round 2 of Claude's new-player playtest
(`/mnt/project-files/playtest-2026-12-24/REPORT.md`), finding 1:

- The Cinema Screen is 40 studs wide (20 squares) and a land tile 32 (16
  squares), so a new screen needs **two tiles side by side**. Nothing in the
  game says so.
- The goal chain sends a new player to buy land ("Buy a land tile", "Own 6
  land tiles"), then "Open a 2nd screen". Of the 6 tiles they can buy first,
  only 3 pairs hold a screen: (1,1) + (1,2) on the ticket booth's side,
  (4,1) + (4,2) on the snack bar's side, and (2,3) + (3,3) behind the
  cinema. Two tiles that don't pair leave the screen red everywhere, with no
  reason given.
- A room built beside the starter cinema is walled off: the starter's lobby
  and auditorium walls stand where the next tiles join. The warning "Guests
  can't walk to N places" shows, and the fix (swap a Doorway into a wall,
  D-031) is hidden; when it works, nothing says so.

## 2. What changes

| Fix | What the player sees | Code |
| --- | --- | --- |
| Doorways in the starter's lobby | New cinemas have a door in each side wall of the lobby: since D-102 an Exit Door by the street (cells 16 and 47, rows 1 to 4), before that a Doorway further in. A room built next door works at once: guests walk in through the lobby. Behind the cinema works too, round the outside | `BuildCatalog.starter` |
| The screen's ghost finds a spot | Pick a Cinema Screen where it doesn't fit and its ghost goes where one does, already turned to face its room, and the camera glides over and turns to look at its front (the shortest way; Q and E turn it back). From the street a screen facing a side room is only a thin line, so without the turn the jump was easy to miss (Studio test, step 4). With no room anywhere: "No room for a screen yet: it needs 2 land tiles side by side, with space in front for seats." | `BuildController` pick(), `Logic/ScreenRoom`, `BuildCamera.lookAt`, `BuildView.sideFacing` and `turnTo` |
| FITS A SCREEN on land tags | While nothing you own has room for another screen, the price tag of each tile that would make room wears a gold FITS A SCREEN sign with the screen icon. Then the toast says "No room for a screen yet. Buy a land tile marked FITS A SCREEN." A sign shows only when that one tile also meets the screen's land rule (6 tiles for the 2nd, 10 for the 3rd), so buying it always lets the screen in. One tile short, the screen's note points at it: "Buy the land tile marked FITS A SCREEN to add Cinema Screen #2." instead of "Own 6 land tiles to add Cinema Screen #2 (you own 5).", which pointed nowhere (Studio test, step 3). Both, and the NEXT GOAL chip's land goals, glide the camera to show the signed tags (round 3 playtest, 2026-12-25, finding 3: the sign sat under the top row at the opening zoom; docs/05-UI.md 5.6) | `BuildLand` (makeTag, keyOf, frameTags), `Logic/ScreenRoom`, `BuildController` (explain, the sign ask) |
| "Fixed!" | When the walled-off warning clears while building: "Fixed! Guests can walk everywhere again." | `BuildController` Warning.update |

Picture of the plan: `/mnt/project-files/second-screen/rough1-side-doors-before-after.jpg`.

## 3. Rules

**Where a screen fits** (`Logic/ScreenRoom`, pure, tested in
`tests/ScreenRoom.spec.luau`; `BuildGrid.screenCells` says what each square
holds):

- Every square under it is empty land you own.
- In front of it, 10 rows as wide as it (the starter auditorium's depth:
  three rows of 8 seats with a walk behind each) are land you own, empty or
  seats.
- Never in front of another screen (its 10 rows), and never on the square in
  front of or behind a doorway's opening, so a new screen can't shut a door.
- Best first: its back against the edge of the plot or land you don't own
  (the end of its room, like the starter's screen), then against things all
  along (a wall), then in the open; within each, nearest to the middle of
  the view. The build rules (`BuildGrid.check`) take the first of the best 8
  they accept.

**When the ghost moves:** only on the ground, only when another screen can
be added (fewer than 4, enough land, under the 200-item cap; otherwise the
ghost's label already says why), and only when the screen doesn't fit where
you look. A screen that fits where you look stays there.

**When tags wear the sign:** only on the ground, while another screen can be
added and nothing you own has room for one; a tile gets the sign when buying
it alone makes room. With only the start tiles no single tile does, so the
first signs show once the first tile is bought (on the tile or tiles that
pair with it). The sign is wider than the tag so its words can be read on a
phone. Worked out again only when the land or the layout changes.

**The starter's doorways:** new saves only (D-056's rule). Old saves keep
their walls: swapping a Doorway in (D-031) still fixes it, and now says so.
Their openings (rows 2 and 3) are clear of both lines, which fold in rows 1
to 10 but further in (cells 18 to 26 and 37 to 45), and they are gifts worth
$0 like the rest of the starter.

## 4. What it doesn't do

| Idea | Why not now |
| --- | --- |
| A narrower screen that fits one tile | Ripples into films, the projector, saves and every cinema built; the game goes towards bigger screens (premium screens, Andres's playtest #2) |
| Different start tiles or land rules | New rules for every player; the signs and the doorways fix the real problem |
| Doorways in the auditorium's sides too | Its sides are its posters and film strips; one doorway a side, in the lobby, reaches any room beside it |
| "Fill 36 seats" counting only seats guests reach | The goal chain is another thread's file; it matters less once rooms aren't walled off. [Release] follow-up |
| A one-tap "move this wall out" when buying the tile next to it | Already a [Release] idea in docs/25 |

## 5. Costs

| Cost | How big |
| --- | --- |
| The sign check, when land or the layout changes in build mode | About 4 ms on the dev machine (Lune) for 7 tiles, once per change; nothing while nothing changes |
| The spot search, when you pick a screen that doesn't fit | About 1 ms |
| Two Doorways instead of Window Walls in the starter | Same item count, $10 more catalog value (gifts, $0) |

## 6. Studio test plan

On fresh test stores (never `PlayerData_v1`):

1. New save: each lobby side wall has an Exit Door; guests still come in at
   the front, both lines fold as before, every seat is reached.
2. Build mode, land: no tag wears the sign. Buy tile (1,1) (beside the
   lobby, the ticket booth's side): the tag of (1,2) wears FITS A SCREEN,
   and picking Cinema Screen says to buy the tile marked FITS A SCREEN.
3. Buy (1,2). Pick Cinema Screen while looking at the starter: the ghost
   goes to the plot's edge on those tiles, facing in, and the camera glides
   there. Place it, then 3 Rows of 8 Seats facing it.
4. No warning; guests walk through the side Doorway to the new seats.
5. Another new save: buy (2,3) then (1,1) (no pair). Pick Cinema Screen:
   the toast asks for a tile marked FITS A SCREEN; (1,2), (1,3), (3,3) and
   (2,4) wear the sign.
6. Block the side Doorway with a wall, then take it away: the warning
   shows, then "Fixed! Guests can walk everywhere again."
7. A phone-sized window: the sign is readable and the tags still tap.

DECISION: D-065 (PROPOSED): a second screen is easy to place. The starter
cinema (new saves) has a Doorway in each lobby side wall; picking a screen
where it doesn't fit moves its ghost, turned, to the best spot with 10 rows
of room for seats in front, and the camera follows it round to its front; land tags show FITS A
SCREEN on tiles that would make room; build mode says "Fixed!" when the
walled-off warning clears. No save, server or rule change.

## 7. New seats face the screen (round 4 playtest) [MVP]

Claude's round 4 playtest (2026-12-25, `/mnt/project-files/playtest-2026-12-25-round4/`)
placed the 2nd screen first try, on the tiles beside the lobby, turned 3
(facing in, +X). A Row of 8's ghost by it started sideways (seats started
at turn 2, toward the back of the plot, where the starter screen is); one R
made it turn 3, the screen's own turn, so the seats had their backs to the
picture; it went in green, and its guests said CAN'T SEE! (it still sold:
Showtimes rule 3). Facing the screen took R three times. PR #88 (client
only: no save, server, remote or rule change):

| | Before | Now |
| --- | --- | --- |
| A seat's ghost | Starts at turn 2 (or the last turn R gave that card) | Faces the nearest screen it can see, and turns again as it moves: of the screens whose picture it is in front of, on its own floor first (else a floor below that isn't the basement), the nearest it would see facing it squarely (`CrowdReactions.sees`, the rule behind CAN'T SEE!), else the nearest. In front of none: turn 2, as before |
| R / ROTATE | Turns it | Turns it, and the ghost keeps the player's turn until another card is picked. COPY keeps the copied seats' turn; a drag keeps the turn it began with |
| Seats that see no screen | Green, no word | Amber (placing, moving, or each seat in a dragged line), PLACE still on. The label: "Not facing a screen: R turns it" ("ROTATE" without a keyboard) when a turn would let some of them see one, else "Can't see a screen from here". A row that partly sees says nothing |

Where: `Logic/SeatFacing` (the rule, pure; `tests/SeatFacing.spec`),
`Controllers/SeatAim` (build mode's side: the hand-turn flag, the screens of
the layout, the texts) and small hooks in `BuildController` (`ghostPlacement`,
`drawGhost`, `Drags`, `pick`, `rotate`, `Copy.start`). The screens are the
layout's Cinema Screens (`audience`), with the plain screen's picture width
(a style's is a little narrower, so the warning never fires for seats that
do see). Walls are left out, as for CAN'T SEE! and Showtimes. Each screen is
judged from the item's middle at the turn that faces it, not at the ghost's
own turn: a recliner's middle moves half a cell as it turns, and halfway
between two screens that would flip it back and forth.

Not done: turning a placed row where it stands (select it, ROTATE) gives no
hint; the select outline and the seats themselves show which way it faces.

