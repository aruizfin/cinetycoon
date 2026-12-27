# Floors: building up, and down

**DECIDED (D-037), 2026-12-06.** Andres: "underground or above ground be
built", then "maximum one underground and 3 upstairs ... but yes". Sizes,
prices and the technical design are Claude's. Prices are first guesses, to
tune after a playtest.

**D-044 (DECIDED 2026-12-07, Andres's card "A: Floors you build"): floors
you lay.** His playtest: "if i want to build up i buy a 2nd floor extension
but you built a floor right away i dont love that", "i cant find how to put
a wall above another wall", "it is just like build a 2nd floor and you put
floor floating". He wants building "easy ... and likeable but also if you
want to get deep in it you can". So a tile bought upstairs only unlocks it;
you lay its floor with a free FLOOR tool, a floor rests on the walls,
pillars or stairs below it, and walls go up with UP or + WALLS. The section
[Floors you lay (D-044)](#floors-you-lay-d-044) has the rules; where it and
the D-037 text below differ, D-044 wins.

Restaurant Tycoon 3 has several floors, and a tall cinema is what makes a
build stand out on the island.

## What changes from earlier decisions

- **D-017** said one floor for the MVP. D-037 replaces that line.
- **D-031** put "more floors, stairs, roofs" in [Post-release], with
  free-form walls, because it priced them as one rebuild of guest walking,
  the save and the camera ("weeks, not days"). Floors alone are much
  smaller than that: each floor is the same 2-stud grid we already have,
  stacked, and guests reach it by stairs, which are just more corners on a
  walk (`Build.route` already returns a list of points; GuestNpcs and Staff
  walk any list). Free-form walls and roofs stay where D-031 put them.
- **D-037** itself (by D-044): a tile bought upstairs was a solid floor at
  once. Now buying it unlocks it, and you lay the floor yourself. Save v7
  keeps every floor already built: each level's bought tiles become one
  laid area.

## What players get

| Thing | Tag | How it works | Why |
| --- | --- | --- | --- |
| **Floor 2, 3 and 4** | [MVP] | In build mode, ▲ and ▼ (and Page Up / Page Down) pick the floor you build on. Floors above it fade out, so you always see what you are building | Bloxburg and RT3 builders expect it; tall cinemas show off |
| **Build up, tile by tile** | [MVP] | You unlock a floor over a land tile you own, like land: tags on the tiles say "$1,000, TAP TO UNLOCK" (Floor 3: $2,000 over a Floor 2 tile; Floor 4: $4,000 over a Floor 3 tile). Unlocking lays no floor (D-044): you lay it with the FLOOR tool, then carpets, walls, seats and the rest go on it as on the ground | Players already know how to buy land. Floors are not items, so they don't use up the 200-item cap |
| **Lay the floor** | [MVP], D-044 | On Floor 2 to 4, FLOOR (or F) opens the floor tool. Point at a room below and it floors all of it; or drag any rectangle; ERASE takes floor up. Free. Squares show green where they lay, orange where they come up and red where they can't, with the reason | Easy by default (one tap floors a room, like Bloxburg's floor tool), any shape if you want it |
| **A floor rests on something** | [MVP], D-044 | Each square of floor needs, on the floor below, a wall, doorway, window or pillar that reaches the ceiling, or a stair, within 3 squares (6 studs), or to be over a walled room. So a balcony juts out up to 3 squares past its last wall or pillar. What holds a laid floor up can't be sold, moved or swapped for a half wall from under it | No floating floors (Andres's playtest) |
| **Walls go up** | [MVP], D-044 | Select a full-height wall or pillar and press UP (or U): the same piece goes on the floor above, right on top, in its paint, at its price. + WALLS on the floor tool floors a room and copies its walls up in one go. Upstairs, the walls of the floor below show as blue strips, so a wall dragged along one sits right on top | "i cant find how to put a wall above another wall" |
| **The basement** | [MVP], slice F4 | One level under the ground. Under a land tile you own, a tag says "$1,500, TAP TO DIG": the earth under that tile is dug out and it gets a floor. Stairs go down to it from the ground; the ground opens over them. In build mode on the basement, the ground over it hides on your screen so you can see down | A hidden screening room or an arcade under the lobby is a build players show off; it reuses everything floors up need, plus a pit under each plot |
| **Stairs** | [MVP] | A Stairs item (3 x 8 cells: 6 studs wide, 16 long, $250, up to 8) in the Walls tab. It stands on one floor and arrives on the floor above, which must be bought over its top end (basement stairs arrive on the ground). The floor above opens over the stairs, and the cells at each end stay clear | How guests, staff and you go up and down |
| **Guests and staff use the stairs** | [MVP] | Seats, screens, projectors and decor can go on any floor. Guests walk up (or down) to their seats and back to the exit; the cleaner follows the litter. A seat no stairs reach gets the "guests can't reach" warning and no guest, like a walled-in seat today | A floor nobody visits is a dead end |
| **Counters stay on the ground** | [MVP] | The ticket booth and the snack bar stay on the ground floor | Guests arrive from the street, and the lines stay simple. A snack bar on another floor is [Release] |
| **Walls reach the ceiling** | [MVP], slice F3 | A wall under a bought floor grows from 10 to 14 studs so it meets it (15 since D-049's thinner floors; and a wall with another wall-type piece on top on the floor above, with no floor laid there, grows to 16 to meet it: [docs/22-BUILDING-PASS.md](22-BUILDING-PASS.md); with no floor over it, a wall stands as tall as the player makes it, and one with a piece on top of it keeps its height: [docs/23-WALL-HEIGHTS.md](23-WALL-HEIGHTS.md)) (15.8 in the basement, up to the ground), and so does its preview. A doorway's opening and a window stay as they are; the wall over them grows | Otherwise every room has a gap under its ceiling |
| Roofs, balcony railings | [Release] | A roof piece, railings that snap to floor edges | Polish once floors are played |
| Floor paint | [Release], built early | In the Paint tab upstairs, tap a floor: the room walled round on that floor (or what was laid in one go) takes the brush. A thin layer on the slab, so the ceiling below keeps its look; one UNDO with the items painted | Bloxburg paints floors room by room; carpets and tiles still work |
| Lifts, escalators, more than 4 floors, a second basement | [Post-release] | | |

## Numbers (first guesses, tune after a playtest)

| | Value | Why |
| --- | --- | --- |
| Floor height | 16 studs: 15 of room, 1 of floor (14 and 2 until D-049: Andres found the floors "way too thick") | The screen (14 studs) and the projector (11) fit under a floor, so no item needs a special rule |
| Levels | Basement (-1), ground (0), Floor 2 (1), Floor 3 (2), Floor 4 (3) | Andres: "maximum one underground and 3 upstairs". The tallest cinema is about 62 studs (3 floors up plus a room), level with the island's 64-stud town |
| Floor 2 tile | $1,000 each | A land tile's worth of room at the price of the first land tile (D-100: $1,000; the 3rd costs $2,000), but up the stairs. Seats stay capped by screens (24 each), and screens count only ground tiles (`landNeeded`), so floors add room and looks, not income |
| Floor 3 tile | $2,000 each | |
| Floor 4 tile | $4,000 each | The top floor is a goal for late game cash |
| Basement tile | $1,500 each | Digging costs more than building the first floor up; it is the cool hidden room |
| Stairs | $250, up to 8 per cinema | |
| Laying a floor (D-044) | Free | The tile was paid for when unlocked. Floors bring no income, so a price per square would only slow building down |
| How far a floor reaches past what holds it (D-044) | 3 squares (6 studs) | A balcony over a room's edge; any further and it looks like it floats |
| Laid floor per cinema (D-044) | Up to 200 areas and 800 rectangles | Far over what a full 5-level cinema needs; keeps the save and what clients are sent small |
| Item cap | 200 per cinema, then measure | Floors aren't items. If a full 5-level cinema hits the cap, raise it only after a performance probe (docs/15-PERFORMANCE.md) |

## How it works (technical, Claude)

- **Save v6.** A placed item gets an optional `level` (missing = 0, the
  ground; -1 = the basement). The profile gets `floors`: the bought tiles
  as `"col,row,level"` keys (`"3,2,-1"` for a basement tile), like `land`.
  The v5 to v6 migration changes nothing; an older server refuses a v6
  save, as with every version.
- **Rules (BuildGrid, LandGrid, tested).** Each level has its own
  occupancy (`cellIndex` puts each level's cells after the ones below; the
  basement's are negative). On the ground the rules are today's. On another
  level, an item's cells must be on tiles bought on that level instead of
  owned land (and on floor laid there, D-044), and off any stairwell.
  Stairs on level L need the tiles over their top end bought on L + 1 (and
  floor laid there, D-044); their cells on L + 1 become the stairwell
  (on the ground, over basement stairs, that is a hole: no item, carpet,
  counter lane or kept-clear cell, and a counter's line stops before it),
  and a 3 x 2 landing past each end is kept clear like a counter's lane.
  Counters only on the ground. A floor tile up hangs on the one under it
  (Floor 2 on owned land); a basement tile hangs under owned land.
  `settings.topLevel = 3`, `settings.bottomLevel = -1` (0 until slice F4
  digs the pits), `settings.floorPrices` by level.
- **Guest walks (GuestPath, tested).** One grid per level plus the stairs
  as links (bottom cell on L, top cell on L + 1). A walk between levels is
  the cheapest chain of plain walks joined by stairs. The chain is picked
  by straight-line distances between the stair ends (only ends that join
  up on their floor count): working out the real walking distance from
  every stair end cost up to 90 ms a build change with 8 stairs. The walk
  itself still goes around everything (`corners` on each floor).
  `Build.route` returns the corners with each stair's two ends in between;
  a Humanoid walks up or down a ramp by itself, so GuestNpcs and Staff need
  no new movement code, only the floor of the spot by a seat
  (`Build.levelAt`). Reachability (the walled-in warning) and "is the rest
  of this walk still clear?" (`stillClearOver`: a stair that was sold or
  moved is not) run over the levels. A guest on a ramp finishes the climb
  before planning a new walk. The cleaner cleans up after the films in
  the order they ended, and of one film's seats it finishes those on its
  own floor first, then climbs (Showtimes.nextToClean, tested). With the
  nearest seat first alone, a floor away counting 200 studs more, it
  never left a floor that still had trash: in the PR #37 Studio test the
  showcase's four rooms always left some on the ground, and the
  balcony's went from 2 to 6 of 12 seats over 3 shows.
- **Which screen a seat watches (Showtimes.assignScreens, tested).** A
  seat takes the nearest screen in front of it on its own floor, else the
  nearest in front of it on a floor below (a balcony looks down over its
  edge), else the nearest screen with room on its own floor (as on one
  floor), else the nearest with room on any floor. A floor hides
  the screens above it, so a screen on Floor 2 never takes the seats under
  it, and the ground covers the whole basement, so only a basement seat
  sees a basement screen. A projector lights a screen on its own floor
  first, else one on a floor below (a booth over a balcony), never one
  above or down in the basement (`FilmReel.aim`).
- **Which seat a ticket gets (Showtimes.pickSeat, tested).** Of seats
  alike (the same screen, all clean or all with trash), the one on the
  floor of that screen least full for its size, counting seats with a
  ticket holder or a viewer; on a tie, layout order. A screen with 12
  seats under a balcony and 12 on it gets its guests half and half as
  they come; with 16 and 8, two below for one above. Before this, layout
  order alone filled the floor built first: in the PR #34 Studio test the
  showcase's balcony stayed empty for 3 minutes, because the booth sells
  about 20 tickets a show for 96 seats and the Red Room's ground rows,
  placed first, took all of that room's. The spread changes which seat,
  not how many tickets, so income stays the same; the cleaner climbs to
  the balcony after each of its films.
- **The world.** Level L stands `16 * L` studs above the plot's base. The
  floor laid there is 1-stud slab parts (2 until D-049), one per laid rectangle cut at tile
  edges and round a stairwell (D-044; before it, one per bought tile), in the
  plot's `Floors` folder, in the default collision group so guests and
  players stand on it (placed items stay in the `Layout` group that guests
  pass through, except a stair's ramp, marked `Walkable`). Slabs that stay
  the same are kept when the floors are redrawn, so nobody standing on one
  falls. Slabs don't cast shadows, so the floor below stays bright: check
  that in Studio. Each land tile's `TopFloor` and `BottomFloor` attributes
  tell build mode how high it is built up and how deep it is dug.
- **The basement (slice F4, written).** The island's flat top is one
  cylinder part (y -4 to 0) over sand terrain (-23 to -2). Sizes are in
  `Logic/BasementPit` (tested), plot-local from the ground floor's top:
  - **The map** (IslandGreybox, when the greybox island is built with the
    basement open): the sand under each plot and a 4-stud ring round it is
    cleared from -24 up to the grass (`Terrain:FillBlock` with Air), and the
    island's top is cut open over each plot, 0.2 studs wider, in one
    `GeometryService:SubtractAsync` (precise collision) that runs just
    after the map is up. If the cut fails the top stays whole and a warning
    says so: basements still work, with 4 studs less room under their
    ceiling. **A real map built in Studio needs the same holes.**
  - **The pit** (Build, while the plot has an owner): a concrete floor
    under the plot and its ring (-20 to -18) and four walls in the ring,
    from -20 to just under the grass, so no sand or island edge shows. A
    0.2-stud lip on each wall fills the slot the island's cut leaves round
    the plot, up to the ground floor: without it the sky showed as a dotted
    line along the basement's ceiling (Studio test).
  - **The earth:** every tile not dug is earth from the pit floor to the
    land tile's underside, drawn as few blocks as the undug tiles allow
    (`LandGrid.earthRects`: one block for a plot with nothing dug). Digging
    a tile takes its earth away; the basement's slab (level -1) is its floor.
  - **The ground over basement stairs:** the land tile they come up into
    hides (no collision) and its pieces round the hole are drawn like a
    slab around a stairwell, a tile thick (`BuildGrid.groundPieces`).
  - **Light:** a land tile over a dug basement casts no shadow, like a slab,
    so the basement isn't black (check in Studio).
  - **Parts:** 9 for the pit and 1 to 8 earth blocks per owned plot, next
    to the map's 1,329 of 1,500 (docs/15-PERFORMANCE.md).
- **Build mode.** The grid plane, the ghost, drags and taps use the picked
  level's height. Levels above it fade with `LocalTransparencyModifier` on
  this client only (as a lifted item does today); on the basement the
  ground over the dug tiles fades too. The camera's focus moves 16 studs a
  floor. ▲ ▼ sit in the left rail's slot (the rail hides in build mode),
  with the floor's name between them. Build mode opens saying "Pick
  something to build or click what you built. ▲ ▼ change floors." (tap
  on a phone), so nobody misses them.
- **Looks (slice F3, written).**
  - **Walls reach the ceiling.** The 8 full-height wall pieces carry
    `toCeiling` in the catalog (Wall, Short Wall, Pillar, the three
    doorways, Window Wall, Glass Wall; not the Half Wall or the rope).
    Where a floor is over any of their cells (`BuildGrid.isUnderFloor`:
    a floor tile bought on the level above; the ground over the basement),
    they are drawn `BuildCatalog.roomHeight(level)` tall: 15 studs (14 before D-049) up to a
    slab, 15.8 in the basement up to the land tile (`groundThickness`, 0.2,
    the one number Land and Greybox use too). `BuildItems.create` takes the
    height; the model keeps it in its `Ceiling` attribute, and `Build`
    draws a wall again when it changes (a floor bought over it, or the wall
    moved). Build mode's previews pass the same height. Art in
    `ReplicatedStorage > BuildItems` keeps its own height.
  - **Stair rails:** a brass rail 3 studs over the ramp's line on each
    side, on three posts that don't collide. A player can step over a rail
    that low (found in the Studio test), so an unseen guard stands in its
    line, from the floor to 8 studs over the stair's top (over a jump):
    players stay on the stairs, guests pass through it (the `Layout`
    group), and ghosts leave it out (`BuildItems.GUARD`).
  - **The showcase's balcony:** `/showcase` buys Floor 2 over land tiles
    1,3 and 2,3, the back half of the Red Room. Two of its four rows move
    up there (12 seats, still 96 in all), stairs climb to it inside the
    room's door, and two lamps light it. Its front row looks over the edge
    at the whole screen; the row behind sees all but its bottom edge. The room's front
    wall and door and the side wall under it reach its floor. 162 things.

## Floors you lay (D-044)

What players see, and the rules behind it. The UI is in
[docs/05-UI.md](05-UI.md) section 5.10.

- **Unlock, then lay.** Upstairs, a price tag unlocks a tile ("Unlock Floor
  2 over this tile for $1,000? Then lay its floor."). An unlocked tile with
  no floor shows a white wash in build mode: brighter where something below
  holds a floor up (3 squares round a wall, pillar or stair, or a walled
  room), so where FLOOR can lay shows before any drag, and faint on the
  rest. Arriving on a floor
  with nothing laid says "Floor 2 is unlocked: press FLOOR to lay its
  floor." An item put where no floor is laid says "Lay a floor here first:
  press FLOOR."
- **The floor tool** (build mode on Floor 2 to 4: the gold FLOOR button, or
  F). Pointing at a square inside a walled room on the floor below picks
  the whole room and its walls; anywhere else, one square. Dragging from
  the picked square makes a rectangle. LAY lays it, ERASE ON turns the tool
  into taking floor up, + WALLS ON also copies the room's walls up (their
  price shows: "Floor this room: 48 squares, 12 walls up: $1,800"). The
  preview: green squares lay, orange come up, red can't, faint white
  already are; the label says why red squares can't ("Needs support: build
  a wall or a pillar under it.", or with some green: "3 can't: no wall or
  pillar near"). Price tags hide while the floor tool is open, so a click
  always reaches the floor; BACK shows them to unlock more tiles.
- **What holds a floor up** (`Logic/FloorSupport`, tested): a square holds
  when, on the floor below, a full-height wall, doorway, window or pillar
  (the `toCeiling` items) or a stair is within 3 squares, a diagonal step
  counting as one, or when it is over the inside of a room walled all round
  (doors and windows count as wall, a velvet rope doesn't). Checked when
  laying, and again when something that holds is sold, moved, turned or
  swapped (a wall for a half wall): if a laid square would be left with
  nothing holding it, the server refuses (`HoldsFloor`, "It holds up the
  floor above. Add a pillar near it first, or take that floor up."), and
  build mode greys out SELL and turns the moving ghost red first
  (`BuildGrid.dropsFloor`, tested). A tap on that grey SELL (or a refused
  move, turn or swap) also shows which squares it keeps up: red squares on
  the floor above for 4 seconds, labelled "It holds up these 12 squares of
  Floor 2" (`BuildGrid.droppedCells`, tested). Only squares held up now count, so the
  floor a v6 save gets laid over every tile it bought never blocks a sale.
  UNDO isn't checked: it only goes back to cinemas that stood. [MVP]
- **Taking floor up:** never under something standing on it (`FloorInUse`)
  or where stairs arrive (`BlocksStairs`).
- **Like a drag of items,** a lay or an erase does every square it can and
  skips the squares at fault ("Floor: 40 squares, 8 can't"); one that can
  do nothing changes nothing and says why. Each is one UNDO; a room with
  + WALLS is two (the walls come off first, then the floor).
- **UP:** a selected full-height wall or pillar shows UP in place of ROTATE
  (and U does it): the same piece goes on the floor above, on the same
  squares, turned and painted the same, paid like any item. The floor above
  must be unlocked and laid there first ("Lay the floor on Floor 2 over it
  first: ▲, then FLOOR.").
- **The walls below:** upstairs, the full-height walls of the floor below
  show as blue strips on the floor you build on.

Technical:

- **Save v7** (PR #42's catalog also takes v7: whichever of the two merges
  second becomes v8). `floorAreas`: a list of `{ level, cells, color?,
  finish? }`, where `cells` is the area's rectangles flat (`x0, z0, x1, z1`,
  end not included). `floors` keeps the unlocked tiles. The v6 to v7
  migration lays one area over each level's bought tiles, so nothing
  already built changes.
- **Areas** (`Logic/FloorAreas`, tested): one lay is one area, in one
  paint; areas never overlap (laying over one takes those squares from
  it); `lay`, `erase`, `repaint` (the Paint tab: the squares painted
  become an area of their own, the rest keeps its paint), `find`,
  `rectsOn`, `cellsOf`, `without`, `readRects` (a paint request's floor
  rectangles), `clean` (drops junk, squares off the plot and squares not
  unlocked). Clients read
  the areas from the `Areas` text attribute on the plot's `Floors` folder
  (`toText`, `fromText`). `MAX_AREAS` 200, `MAX_RECTS` 800.
- **Rules** (`BuildGrid`, tested): `Upper.laid` holds the laid squares;
  upstairs, an item needs them (`FloorNotLaid`) as well as the unlock
  (`NeedsFloor`), and stairs need floor laid where they arrive
  (`NoFloorAbove`). `checkLay` and `checkErase` give the squares at fault
  and the reason; `holdingCells` the squares that hold on the floor below;
  `slabPieces` a laid rectangle's slab parts (cut round stairwells and at
  tile edges); `wallsUp` the walls + WALLS copies. `Upper.laid == nil`
  keeps D-037's rule (every unlocked tile counts as laid) for callers that
  don't pass it.
- **Requests** (`Build`, server decides): `RequestFloor(requestId, action
  "lay" | "erase", level, x0, z0, x1, z1)` and `RequestFloorRoom(requestId,
  level, x, z, action "lay" | "walls" | "erase")`; `RequestPlace` with a
  level is UP. `BuildResult`'s info says what changed: `{ kind = "floor",
  count = squares }`, or `{ kind = "room", count = walls copied, cash =
  -their price, cells = squares }`. Undo kind `"floor"` keeps the areas as
  they were and puts them back, unless something now stands where floor
  would come up.
- **Build mode** (`BuildController`, `FloorPreview`): Floor mode, the
  squares' preview (pooled thin parts and one label), the wash on unlaid
  squares and the blue strips are client only.

## Slices

| Slice | Tag | What | Size |
| --- | --- | --- | --- |
| F1 | [MVP] | Levels in the rules and the save (v6), buying floor tiles, Stairs, the server's checks, drawing floors and slabs, ▲ ▼ and the fade in build mode | 1 PR, the biggest |
| F2 | [MVP] | Guests and staff take the stairs: GuestPath over levels, `Build.route`, reachability | Its logic is written and tested; ships with F1 |
| F3 | [MVP] | Walls reach the ceiling, stair rails, the showcase cinema gets a Floor 2 (a VIP balcony), build mode's opening hint names ▲ ▼ | Written, with F1, F2 and F4 |
| F4 | [MVP] | The basement: a pit under each plot, earth that goes when you dig a tile, the ground opened over basement stairs, the ground hidden in build mode on the basement; `bottomLevel` -1 | Written, with F1 and F2 |
| F5 | [MVP] | Floors you lay (D-044): unlock tiles, the FLOOR tool (rooms, drags, ERASE, + WALLS), what holds a floor up, UP, the walls below shown upstairs, save v7 | PR #43, Studio-tested 2026-12-07: pass after 2 fixes, 7/10 ([log](testing/PR-043-floors-you-lay.md)) |
| F6 | [MVP] | See where a floor can go and what holds it: the brighter wash where LAY works, and the red squares a grey SELL (or a refused move, turn or swap) keeps up | PR #46, Studio-tested 2026-12-07: pass, no fixes, 7/10 ([log](testing/PR-046-floors-polish.md)) |
| F7 | [Release] | Painting laid floors from the Paint tab (`RequestPaint`'s `floors`, `FloorAreas.repaint`, a paint layer on the slab) | Built early in PR #49; Studio-tested 2026-12-08, 6/10, 2 fixes re-checked ([log](testing/PR-049-floor-paint.md)) |
| Later | [Release] | Roofs, railings, a snack bar on another floor | |

Each slice gets a Studio test log and a score (D-026).

## Risks

| Risk | What we do |
| --- | --- |
| Guests stuck on stairs (Humanoids catching a step) | Stairs are one smooth ramp part under the steps you see; the steps are looks only. Studio test: 20 guests up and down |
| Lag from more parts | Floors are a few big parts per tile; the item cap stays 200 until measured. Re-measure the server's frame on build actions (25 to 38 ms on the showcase before floors) |
| A dark floor under slabs, a dark basement | Slabs cast no shadow; the lamps help; the basement may need its own light (check in Studio) |
| Stairs sold while guests are upstairs or downstairs | A guest with no way back walks straight to the exit (moved there if the walk fails), as walled-in guests walk through walls today |
| Cutting the island under 6 plots at start-up | One SubtractAsync for all 6 plots, just after the map is built, timed in the output ("cut the island over 6 basements in ... s"); if it is slow, the pits are built into the map in Studio instead. A CSG part draws a cylinder's round edge with straight segments: check the island's rim in Studio |
| Build mode on phones: one more control | ▲ ▼ are two buttons in the left rail's slot; nothing changes for players who never build up or down |
| Players unlock a tile and don't find how to lay its floor (D-044) | The arrival line says "press FLOOR", FLOOR is a gold button on the bar, unlaid squares show a white wash, and an item dropped there says how. Watch for it in the first playtest |
| A floor left floating when the wall under it is sold (D-044) | Refused: selling, moving, turning or swapping what holds laid floor up says `HoldsFloor` (server and build mode both check) |
