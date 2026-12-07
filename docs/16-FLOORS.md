# Floors: building up, and down

**DECIDED (D-037), 2026-12-06.** Andres: "underground or above ground be
built", then "maximum one underground and 3 upstairs ... but yes". Sizes,
prices and the technical design are Claude's. Prices are first guesses, to
tune after a playtest.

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

## What players get

| Thing | Tag | How it works | Why |
| --- | --- | --- | --- |
| **Floor 2, 3 and 4** | [MVP] | In build mode, ▲ and ▼ (and Page Up / Page Down) pick the floor you build on. Floors above it fade out, so you always see what you are building | Bloxburg and RT3 builders expect it; tall cinemas show off |
| **Build up, tile by tile** | [MVP] | You buy a floor over a land tile you own, like land: tags on the tiles say "$1,000, TAP TO BUILD" (Floor 3: $2,000 over a Floor 2 tile; Floor 4: $4,000 over a Floor 3 tile). A bought tile is a solid floor; carpets, walls, seats and the rest go on it as on the ground | Players already know how to buy land. Floors are not items, so they don't use up the 200-item cap |
| **The basement** | [MVP], slice F4 | One level under the ground. Under a land tile you own, a tag says "$1,500, TAP TO DIG": the earth under that tile is dug out and it gets a floor. Stairs go down to it from the ground; the ground opens over them. In build mode on the basement, the ground over it hides on your screen so you can see down | A hidden screening room or an arcade under the lobby is a build players show off; it reuses everything floors up need, plus a pit under each plot |
| **Stairs** | [MVP] | A Stairs item (3 x 8 cells: 6 studs wide, 16 long, $250, up to 8) in the Walls tab. It stands on one floor and arrives on the floor above, which must be bought over its top end (basement stairs arrive on the ground). The floor above opens over the stairs, and the cells at each end stay clear | How guests, staff and you go up and down |
| **Guests and staff use the stairs** | [MVP] | Seats, screens, projectors and decor can go on any floor. Guests walk up (or down) to their seats and back to the exit; the cleaner follows the litter. A seat no stairs reach gets the "guests can't reach" warning and no guest, like a walled-in seat today | A floor nobody visits is a dead end |
| **Counters stay on the ground** | [MVP] | The ticket booth and the snack bar stay on the ground floor | Guests arrive from the street, and the lines stay simple. A snack bar on another floor is [Release] |
| **Walls reach the ceiling** | [MVP], slice F3 | A wall under a bought floor grows from 10 to 14 studs so it meets it (15.8 in the basement, up to the ground), and so does its preview. A doorway's opening and a window stay as they are; the wall over them grows | Otherwise every room has a gap under its ceiling |
| Roofs, balcony railings, supports | [Release] | A roof piece, railings that snap to floor edges, a rule that floors need a wall or pillar below | Polish once floors are played |
| Lifts, escalators, more than 4 floors, a second basement | [Post-release] | | |

## Numbers (first guesses, tune after a playtest)

| | Value | Why |
| --- | --- | --- |
| Floor height | 16 studs: 14 of room, 2 of floor | The screen (14 studs) and the projector (11) fit under a floor, so no item needs a special rule |
| Levels | Basement (-1), ground (0), Floor 2 (1), Floor 3 (2), Floor 4 (3) | Andres: "maximum one underground and 3 upstairs". The tallest cinema is about 62 studs (3 floors up plus a room), level with the island's 64-stud town |
| Floor 2 tile | $1,000 each | A land tile's worth of room for a bit less than the 3rd land tile ($1,125), but up the stairs. Seats stay capped by screens (24 each), and screens count only ground tiles (`landNeeded`), so floors add room and looks, not income |
| Floor 3 tile | $2,000 each | |
| Floor 4 tile | $4,000 each | The top floor is a goal for late game cash |
| Basement tile | $1,500 each | Digging costs more than building the first floor up; it is the cool hidden room |
| Stairs | $250, up to 8 per cinema | |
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
  owned land, and off any stairwell. Stairs on level L need the tiles over
  their top end bought on L + 1; their cells on L + 1 become the stairwell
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
- **The world.** Level L stands `16 * L` studs above the plot's base. Each
  bought tile is one 2-stud slab part (split around a stairwell) in the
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
    they are drawn `BuildCatalog.roomHeight(level)` tall: 14 studs up to a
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

## Slices

| Slice | Tag | What | Size |
| --- | --- | --- | --- |
| F1 | [MVP] | Levels in the rules and the save (v6), buying floor tiles, Stairs, the server's checks, drawing floors and slabs, ▲ ▼ and the fade in build mode | 1 PR, the biggest |
| F2 | [MVP] | Guests and staff take the stairs: GuestPath over levels, `Build.route`, reachability | Its logic is written and tested; ships with F1 |
| F3 | [MVP] | Walls reach the ceiling, stair rails, the showcase cinema gets a Floor 2 (a VIP balcony), build mode's opening hint names ▲ ▼ | Written, with F1, F2 and F4 |
| F4 | [MVP] | The basement: a pit under each plot, earth that goes when you dig a tile, the ground opened over basement stairs, the ground hidden in build mode on the basement; `bottomLevel` -1 | Written, with F1 and F2 |
| Later | [Release] | Roofs, railings, supports, a snack bar on another floor | |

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
