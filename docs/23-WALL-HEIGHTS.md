# Wall heights and pieces on top of walls

**DECIDED (D-053), [MVP].** Andres's ask (2026-12-10 05:03 UTC) and his
card "Test, merge, load in Studio" (05:10 UTC). One PR, one Studio test log
on a test store. Save format v12.

## Why

Andres, building on the ground floor (voice note, 2026-12-10):

- "if I'm on ground floor, I want to be able to put a wall and put
  something above that wall that we can't"
- "the only way is to go to the second floor, and now I can put it, but
  ... I put like 3 walls instead of 1" (a wall on Floor 2 makes the wall
  under it grow to the top of the ground floor, 16 studs, then 10 more)
- "if I want to put like 1.5 walls of tall, I can't. It's like a lot or
  nothing"

The ground floor is 16 studs to the floor above; a Wall is 10. Before this
a wall piece filled its whole column (nothing could hang over it) and was
10 studs or a whole floor, nothing in between.

## What changes

| Part | What the player sees | Tag |
| --- | --- | --- |
| 1. Wall heights | A wall, window, doorway, pillar or column stands as tall as you make it: ▲ ▼ HEIGHT beside the action bar (or T and G), a stud at a time, from as short as its model allows up to the top of its floor (16). "1.5 walls" is 15 studs. Lines, the Room card, COPY, MOVE and UP keep the height | [MVP] |
| 2. Pieces on top of walls | Point a wall, window or pillar at a wall: it sits on top and fills up to the ceiling (to the floor over it, else the top of its floor). The same piece goes on top at once; one that would swap in (a Glass Wall at a Wall) swaps as before, and ▲ puts it on top instead. Doorways never go on top | [MVP] |
| 3. Lights and decor over walls | A light or decor item hangs over a wall whose top is under it; pointed at a wall it fits on, it sits on the wall's top (▲ raises it higher) | [MVP] |
| 4. Nothing in the air | A wall with something on top can't be sold, moved, turned or made shorter or taller (HoldsUp), only swapped for a piece just as tall on the same squares. Undo never leaves a piece in the air | [MVP] |

## Rules

### 1. Wall heights (`tall`)

- Which pieces: the 17 that reach the ceiling (`toCeiling`: walls,
  doorways, windows, pillars, the round column). Each gets `tallMin`, the
  least its model draws right, and `tallMax` = 16 (`settings.levelHeight`):

  | Piece | Shortest | Why |
  | --- | --- | --- |
  | Wall, Short Wall, Glass Wall, Pillar | 2 | Plain boxes |
  | Round Column | 3 | Its ring sits a stud under its top |
  | Panel Wall | 4 | Its panels |
  | Film Wall | 7 | Its film strip at 4.2 to 6.6 studs |
  | Poster Wall | 8 | Its poster at 2.6 to 7.4 studs |
  | Doorways, Sliding and Arch doors, Window Wall, Slim Window | 9 | The opening (8) and the frame over it |
  | Exit Door, VIP Door | 10 | Their lit sign over the door |

- `placement.tall` (nil = its own height) in whole studs in that range
  (`BuildGrid.isTall`, else `Invalid`). A piece on top of another (part 2)
  takes no `tall`.
- In the open a piece is exactly that tall (`BuildGrid.tallOf`), so its
  top (`spanOf`, `occupancy.tops`) is real: things can hang over it.
- It still grows to a floor laid over it (`"room"`, 15) and to a wall
  piece standing on it on the floor above (`"level"`, 16), as D-049 says,
  unless something is on top of it or hung over it: then it keeps its
  height (`BuildGrid.wallReach`). One rule for every check: whichever came
  first, the floor or the thing over the wall, the cinema loads back the
  same (the Studio test found a piece on top dropped on rejoin when the
  floor came second).
- A swap (D-031) keeps the old piece's height where the new one can stand
  that tall, else the new one's own.

### 2. Pieces on top of walls (`lift` on a wall piece)

- Which pieces go on top: `stackable`, the wall pieces guests don't walk
  through (walls, windows, pillars, the column; not the 7 doorways).
- Which take one on top: `holdsTop`, every wall piece and the Half Wall,
  standing on the floor (`lift` 0).
- A piece on top has `lift` = the height of the top of the pieces under
  it. It fills from there up to the floor over it, or the top of its floor
  (`BuildCatalog.wallHeight(level, reach, lift, tall, shortest)`), never
  shorter than its `tallMin`. It is overhead (`BuildGrid.isOverhead`), so
  it isn't in the guests' way, a line or a lane.
- `BuildGrid.checkOnTop`, the Lego rule: every square under it holds a
  `holdsTop` piece on the floor whose top is exactly its lift
  (`NotOnWall`), and nothing is on top of those or hung over them yet
  (`Overlap`). A wall under a floor or a wall above goes back to its own
  height with a piece on top, and the piece on top fills from there (a
  Glass Wall strip from 10 up to Floor 2's slab). Too tall for the room
  left under the top of its floor: `TooTall` (`isLift`:
  `lift + tallMin <= 16`). One piece on top of a wall, no towers of three
  (the piece on top always fills to the ceiling).
- In the basement too: the wall keeps its height, the piece on top fills
  up to the ground over it.
- Saves (`BuildGrid.sanitize`): pieces on top load after everything else,
  so their walls are in first; one whose wall is gone is put down on the
  floor where it was, if it fits.

### 3. Lights and decor over walls

- No new rule: D-049's overhead rule now sees a wall's real top. A light
  or decor item hung 7 studs up or more over a wall whose top is no higher
  than its lowest edge fits (a Poster at 10 over a Wall, a Lamp at 7 over a
  6-stud wall). Over a wall under a floor too: the wall keeps its own
  height under it.
- A wall can't go in under something hung lower than its top (`Overlap`);
  under a floor it keeps its own height there.

### 4. Nothing in the air (`BuildGrid.holdsUp`, `HoldsUp`)

- Selling, moving, turning or changing the height of a wall piece with a
  piece on top is refused. A swap goes ahead when the new piece takes one
  on top too, on the same squares, just as tall.
- Undo (D-031): taking back a wall's placing, moving or swap is refused
  (`CantUndo`) while something stands on it. Undo works newest first, so
  this only happens when the piece on top is no longer in the 20 actions
  undo remembers.

## Build mode

- **The HEIGHT switch** (D-049's, `Height` in BuildController) shows for
  wall pieces too: `HEIGHT 10` (studs tall), `ON TOP` when the ghost sits
  on a wall, `SWAP` when it swaps in. T and G do the same. Each step says
  "15 studs tall: 1.5 walls." Out of range: "That's as tall as it goes:
  the top of the floor." / "That's as short as it goes."
- **Pointing at a wall aims at that wall** (`Height.wallAim`): with a wall
  piece being placed or moved (or a light or decor item that fits on top
  of it), a ray that hits a wall piece on the floor you build on aims at
  that wall's square under the pointer, not at the floor behind it (with
  the build camera at 55 degrees, the floor a 10-stud wall hides runs about
  3.5 squares behind it). Anywhere else the floor is aimed at, as before.
- **The ghost on a wall** (`Height.stack`): the same piece (or one that
  doesn't swap) sits on top at once, turned along the wall and slid to
  fit (`BuildGrid.stackSpot`: your turn if it fits along the wall, else a
  quarter turn on); a piece that swaps (a Glass Wall at a Wall) shows the
  swap, its label adds "(T: on top)" ("(▲ on top)" on a phone), ▲ puts it
  on top and ▼ goes back to the swap. Its label says "Wall on top: $15".
  A light or decor item pointed at a wall it fits on sits on its top; ▲
  raises it from there.
- Red ghost reasons: `NotOnWall` "On top, it needs a wall under all of it,
  all one height."; `TooTall` "Too tall to fit on top of that wall. Make
  the wall shorter, or use a smaller piece."; `HoldsUp` "Something stands
  on top of it. Move or sell that first."
- Lines and the Room card lay walls as tall as set (they never stack); a
  line keeps its height while you drag (the switch says HEIGHT). A press
  on a wall puts one piece on top or swaps one in, never starts a line
  (the drag would follow the floor behind the wall), and the Room card
  always draws from the floor.
- MOVE starts from the piece's height; COPY copies it; UP copies a wall
  to the floor above as tall (a piece on top goes up as a whole wall).
- The hint says how: "T and G make it taller or shorter. Point at a wall
  to stack on it." (on a phone: "▲ ▼ ... Tap a wall to stack on it.").

## Save (v12)

A layout entry may carry `tall` (whole studs; nil = its own height). A
wall piece's `lift` (D-049's field) now means "on top of a wall". The v11
to v12 step changes nothing (`ProfileSchema` MIGRATIONS[11]); the bump
makes an older server refuse a v12 save instead of dropping the heights
and putting pieces on top back on the floor.

## Remotes (docs/05-UI.md section 9)

- `RequestPlace`: an 11th argument, `tall: number?`.
- `RequestMove`: a 9th, `tall: number?` (nil keeps its height, 0 its own).
- `RequestPlaceMany`: each entry may have `tall`.
- New reason codes: `HoldsUp`, `NotOnWall`, `TooTall`.

## Code map

| Where | What |
| --- | --- |
| `Logic/BuildGrid` | `canTall`, `tallOf`, `isTall`, `isOnTop`, `isLift` for pieces on top, `spanOf`, `isOverhead`, `wallReach` (something on top or hung over keeps a wall's height), `checkOnTop`, `holdsUp`, `stackTargetAt`, `stackSpot`; `occupancy.placed`; `sanitize`, `wallsUp`, `undoPlan` |
| `BuildCatalog` | Each wall piece's `tallMin`, `tallMax`, `stackable`, `holdsTop`; `wallHeight(..., lift, tall, shortest)`; the 3 reasons |
| `Logic/ProfileSchema`, `Logic/BuildJournal` | v12 (`tall`) |
| `Systems/Build` | `tall` in requests and on models (`Tall` attribute), `ceilingFor`, HoldsUp on sell, move, turn and swap |
| `BuildController` (`Height`, `Swaps.placement`, `itemUnder`) | The switch for walls, pointing at walls, the ghost on top, heights in drags, moves, COPY and UP |

## Known limits and next steps

- Lines and rooms never stack: one piece on top at a time. Dragging a
  line along the top of a wall row [Release].
- Swapping the piece on top for another (a window strip into the wall on
  top) [Release]: sell it and place the other.
- A wall's height can only change with MOVE (▲ ▼, then place it where it
  stands): a quick height change on a selected wall [Release].
- Things hung on a wall's face (signs flat against it, wherever you point)
  are D-049's height and aim [Release].

## Test plan (Studio, on a test store)

1. Heights: pick a Wall, T to 15 ("15 studs tall: 1.5 walls"), place it; G
   to 2. A line of walls at 13; the Room card at 12. Move a wall: it keeps
   its height; ▲ while moving changes it. Rejoin: the heights load.
2. On top: pick a Wall, point at a placed wall: the ghost sits on top,
   "Wall on top"; place it: 16 in all. A Glass Wall at a Wall shows the
   swap with "(T: on top)"; T puts it on top, G back to the swap. A Slim
   Window on a Short Wall made 4 tall. A Window on a 10-stud wall: TooTall.
3. Rules: sell, move or turn the wall under: HoldsUp. Swap a Glass Wall
   into it: fine. Lay Floor 2 over it: the piece on top stops at the floor
   (15), the wall under stays 10, and both load back after a rejoin. A
   wall under a laid floor takes one on top too (it drops to its height).
4. Lights over walls: a Poster raised to 10 over a Wall; pointed at a
   Wall it sits on top.
5. Undo: place a wall, a wall on top, undo twice: both go, money back.
6. Save v12: rejoin, everything where it was; guests still find their way.
