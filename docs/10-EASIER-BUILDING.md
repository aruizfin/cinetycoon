# Easier building (D-031, DECIDED)

**DECIDED 2026-12-06** by Andres's decision card ("Drag, undo, doors
first"). Slice 1 is built on branch `claude/project-thread-eqk21w`; how it
looks and feels in build mode is [05-UI.md](05-UI.md) section 5.9.

Andres, after playing the build catalog (2026-12-06): "building more well
done like building like bloxburg being a possibility or building more
easily". This plan says what "like Bloxburg" can mean for a cinema tycoon,
what goes in the MVP, and what doesn't, and why.

## Where building is today

- One click per item. Seats, walls, floors and decor stay picked after
  PLACE, so a row of seats is a few clicks, but the walls of one room are
  about 20 clicks, and a floor is one click per tile.
- No undo. A mistake costs half the price, because selling gives half back.
- A door in a wall you already built: sell the wall (half back), then place
  a Doorway in the gap.
- The ghost is a plain green box, not the item you are placing.

## What the big builders do

| | Welcome to Bloxburg | Restaurant Tycoon 3 | This game today |
| --- | --- | --- | --- |
| Walls | Wall tool: draw walls by dragging | Wall items on a grid | Wall items, one click each |
| Floors | Fill a room's floor with one click | Floor items, painted | Floor tiles, one click each |
| Doors, windows | Placed onto a wall | Items on the grid | Items; swapping one in = sell + place |
| Undo | None (move or delete instead) | None known | None |
| Copy an item | No | Pick tool | No |
| Precision | Grid on or off; Advanced Placing gamepass (nudge, finer turns) | Grid size switch | 2-stud grid, quarter turns |
| Floors, stairs, roofs | Multiple Floors gamepass | Stairs and roofs | One floor (D-017) |

Sources: the Bloxburg build mode controls guide
(welcome-to-bloxburg.pages.dev/controls/build-mode), the RT3 wiki's Build
Mode page (rt3.fandom.com/wiki/Build_Mode), and a Bloxburg house guide
(progameguides.com, "right-click on the empty spaces of the room to fill in
the floors").

## The plan

| Tool | Tag | What it does | Why, and what it costs |
| --- | --- | --- | --- |
| **Drag a line** | [MVP] slice 1 | With a wall piece, a seat, a rope, a plant, a lamp or a bin picked, press and drag: a ghost for each item along a straight line (it snaps to the longer direction), the total price, and red where one can't go. Let go and they are all built at once. Cells that already hold a wall are skipped, so drawing over a wall only fills its gaps, and corners join by themselves | The biggest time saver: a room's walls in 4 drags instead of about 20 clicks. No save change: it places ordinary items |
| **Drag a floor area** | [MVP] slice 1 | With a floor picked, drag a rectangle: it fills with big 8 x 8 tiles where they fit and small tiles at the edges (the same price per square), skipping cells that are taken and land you don't own | A floor in one drag |
| **Doors and windows into walls** | [MVP] slice 1 | With a Doorway, Window Wall, Glass Wall or Half Wall picked, aim at a Wall: it swaps in place, keeps the wall's paint, and you pay only the difference (the wall counts at its full price) | Rooms need doors; today a door costs you half a wall |
| **Undo** | [MVP] slice 1 | An UNDO button and Ctrl+Z take back your last build actions, newest first: a place (or a whole line) gives a full refund, a move or turn goes back, a sale buys the item back at what you got for it, paint goes back | Mistakes stop costing money. Limits: the last 20 actions, each from the last 2 minutes, so nobody "rents" seats for free |
| **The real item as the ghost** | [MVP] slice 2 | The ghost is the item itself, tinted green or red, in the paint it comes in | "More well done": you see what you get before you pay |
| **Room tool** | [MVP] slice 2 | Drag a rectangle: walls on all four sides | Rooms in one drag (Sims and Bloxburg) |
| **Copy** | [MVP] slice 2 | A selected item gets COPY: place more of it, turned the same way, in the same paint | RT3's Pick |
| Select many, move or sell a group, save a room and paste it | [Release] | Box select; templates | Bigger cinemas need it; each is a slice |
| Store (an inventory) | [Release] | Put an item away instead of selling it | RT3 has it. Layout slots need it and bring it (D-040, PROPOSED, [18-LAYOUT-SLOTS.md](18-LAYOUT-SLOTS.md)) |
| Finer grid or nudge for decor, any-angle turns | [Post-release] | | Bloxburg sells this as a gamepass. Guests walk on the 2-stud grid, so only looks-only decor could leave it |
| Thin walls drawn at any angle, more floors, stairs, roofs | [Post-release] | | Contradicts D-017 (one floor, 2-stud grid, quarter turns) and D-027 (guests walk on the grid). Guest walking, the build camera and the save would all be rebuilt: weeks, not days |

## Honest take

"Like Bloxburg" is two things. One is how easy building feels: drag to
draw, undo, doors into walls, seeing the real item. All of that fits our
2-stud grid, and it is days of work. The other is Bloxburg's free-form
building: thin walls at any angle, several floors, roofs. That would mean
rebuilding how guests find their way (on the grid), how cinemas are saved
and how the build camera works, before anyone has played the game. RT3 is a
hit on a grid, so the grid is not what holds building back.

This plan changes two earlier calls. It moves "drag a line of walls or a
block of floor" and Pick from [Release] in
[09-BUILD-CATALOG.md](09-BUILD-CATALOG.md) into the MVP, and it replaces
D-017's "copy tool [Release]".

## How it works (technical, Claude)

- **One request per line or area.** `RequestPlaceMany(requestId, entries,
  color, finish)`: up to 64 `{ itemId, x, z, rotation }`, each an item a
  drag may hold (`BuildCatalog.tools`: the line items, what closes a wall
  line, the floors), painted the same. The server checks every entry like
  a single placement, against the layout plus the entries before it in
  the same request (`BuildGrid.fitMany`: the 200-item cap, seats per
  screen, the spot, the running total against the cash), then builds all of
  them or none, for one payment. The client works out the same line with
  the same shared code (`BuildGrid.lineOf` / `areaOf`, tested in Lune) to
  draw it, and sends only the green ones; the server never trusts the
  client's cells beyond checking them like single placements.
- **Swaps.** `RequestSwap(requestId, placedId, itemId)`: a Wall, Half
  Wall, Window Wall, Glass Wall or Doorway into another of them (all 4 x 1
  cells), same corner, turn and paint. The price is the new piece's price
  minus the old one's full price; below zero, the difference comes back,
  so a Doorway can be swapped back into a Wall for $15. (The plan said
  "only into a Wall, never below zero"; both ways is fairer and can't make
  money: every swap and its undo cancel out.) Guests' paths are worked out
  again as after any change.
- **Undo.** The server keeps each player's last 20 build actions for 2
  minutes, in memory only (gone on rejoin or server restart;
  `Logic/BuildJournal`), and undoes the newest with
  `RequestUndo(requestId)`. It checks the undo against the cinema as it is
  now (`BuildGrid.undoPlan`): an item placed back must still fit, a refund
  is exactly what was paid, a sale is bought back for exactly what it gave.
  Undo goes newest first, so every action is taken back from the cinema it
  left, and the money always adds up (a unit test builds, swaps, paints,
  moves and sells, then undoes it all back to the starting cash, screens at
  rising prices included). Without the cash to buy a sale back, the action
  waits (`TooExpensive`). An action that doesn't add up any more
  (`CantUndo`) is forgotten **with all the older ones**: skipping one could
  let a later undo refund the wrong price. An item that comes back gets a
  new placed id (D-027: ids are never reused), and older actions follow it.
- **No save change.** Lines, areas, swaps and undo only place, move, sell or
  paint ordinary items, so the save stays v4.

### Slice 2: the real item, rooms and COPY

- **The real item as the ghost.** `BuildItems` (the models placed items
  are built from) moves from the server to `ReplicatedStorage.Shared`, so
  the client builds the same model as a preview: `BuildItems.create(def,
  color, finish, true)` leaves out the tags (no controller mistakes a ghost
  for a real counter or projector), the collisions, the queries (taps and
  aim pass through it) and the lights. `Controllers/BuildPreview` keeps one
  model per item shown, built again only when its item or paint changes,
  and tints it with one Highlight per tint (Roblox draws at most 31 at
  once). The models stay solid: Roblox draws no Highlight on a part that is
  even slightly see-through, so a see-through ghost showed no tint (PR #31
  Studio test). The ghost and the drag preview both use it.
- **Room.** `BuildGrid.roomOf` lays four wall lines (`lineOf` with
  `tools.room`, the Wall) round the rectangle, from the corner where the
  drag began: along X, the far side along Z without its corners, back
  along X, and home along Z. Every cell of the ring is laid once, taken
  cells are skipped and gaps closed as in a drawn line, and it is one
  `RequestPlaceMany` like any drag, so the server needs nothing new.
  Short of cash it is built from the start corner on (`fitMany`'s rule).
- **COPY.** Client only: COPY picks the selected item's kind as its card
  would, turned like the one copied, and the new ones come in its paint
  (the `color` and `finish` a placement or drag already sends). It is
  dimmed exactly when the item's card couldn't be bought.
- **Swaps at the cap.** A swap keeps the number of things, so the server
  allows it at the 200-item cap; slice 1's cards said FULL there, so a
  door couldn't be picked to swap into a wall (PR #30 showcase test,
  finding 1). At the cap the swap pieces' cards say SWAP and stay
  pickable (`CatalogCards` fact `swapOnly`): the ghost is gold on a wall
  it can swap with and red elsewhere ("Aim at a wall to swap this in").
  The Room card stays FULL: it only builds new walls.
- Still no save change.

DECISION:
> D-031: Building gets easier on the same 2-stud grid: drag a line of items,
> drag a floor area, doors and windows into walls, and undo (20 actions, 2
> minutes) are [MVP] slice 1; the real item as the ghost, a room tool and
> copy are [MVP] slice 2. Free-form building (thin walls at any angle, more
> floors, roofs) is [Post-release].
