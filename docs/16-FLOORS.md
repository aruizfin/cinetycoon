# Floors: building up (and later down)

**PROPOSED, waiting for Andres's decision card** ("Build floors above ground
and underground in the first version?"). Claude recommends upper floors
[MVP] and basements [Release]; this plan is that option. Nothing here is on
main until the card is answered.

Andres (2026-12-06): "underground or above ground be built". Restaurant
Tycoon 3 has several floors, and a tall cinema is what makes a build stand
out on the island.

## What changes from earlier decisions

- **D-017** said one floor for the MVP. This replaces that line.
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
| **Floor 2 and Floor 3** | [MVP] | In build mode, ▲ and ▼ next to the turn buttons (and Page Up / Page Down) pick the floor you build on. Floors above it fade out, so you always see what you are building | Bloxburg and RT3 builders expect it; tall cinemas show off |
| **Build up, tile by tile** | [MVP] | You buy a floor over a land tile you own, like land: signs on the tiles say "Build up $1,000" (Floor 3: $2,000, over a Floor 2 tile). A bought tile is a solid floor; carpets, walls, seats and the rest go on it as on the ground | Players already know how to buy land. Floors are not items, so they don't use up the 200-item cap |
| **Stairs** | [MVP] | A Stairs item (3 x 8 cells: 6 studs wide, 16 long, $250) in a new tab. It stands on one floor and arrives on the floor above, which must be bought over its top end. The floor above opens over the stairs, and the cells at its top stay clear | How guests, staff and you go up |
| **Guests and staff use the stairs** | [MVP] | Seats, screens, projectors and decor can go on any floor. Guests walk up to their seats and down to the exit; the cleaner follows the litter. A seat no stairs reach gets the "guests can't reach" warning and no guest, like a walled-in seat today | A floor nobody visits is a dead end |
| **Counters stay downstairs** | [MVP] | The ticket booth and the snack bar stay on the ground floor | Guests arrive from the street, and the lines stay simple. A snack bar upstairs is [Release] |
| **Walls reach the ceiling** | [MVP] | A wall under a bought floor grows from 10 to 14 studs so it meets it | Otherwise every room has a gap under its ceiling |
| Basement | [Release] | Floor -1 under the ground, reached by stairs down. Needs a hole in the island under each lot (the map thread) and the camera under the ground | Reuses all of the above; the map work is the cost |
| Roofs, balcony railings, supports | [Release] | A roof piece, railings that snap to floor edges, a rule that floors need a wall or pillar below | Polish once floors are played |
| Lifts, escalators, more than 3 floors | [Post-release] | | |

## Numbers (first guesses, tune after a playtest)

| | Value | Why |
| --- | --- | --- |
| Floor height | 16 studs: 14 of room, 2 of floor | The screen (14 studs) and the projector (11) fit under a floor, so no item needs a special rule |
| Floors | Ground, Floor 2, Floor 3 | "Up to 3 floors", as on the card; 48 studs of building stays under the island's 64-stud town |
| Floor 2 tile | $1,000 each | A land tile's worth of room for a bit less than the 3rd land tile ($1,125), but up the stairs. Seats stay capped by screens (24 each), and screens count only ground tiles (`landNeeded`), so floors add room and looks, not income |
| Floor 3 tile | $2,000 each | |
| Stairs | $250, up to 8 per cinema | |
| Item cap | 200 per cinema, then measure | Floors aren't items. If a full 3-floor cinema hits the cap, raise it only after a performance probe (docs/15-PERFORMANCE.md) |

## How it works (technical, Claude)

- **Save v6.** A placed item gets an optional `level` (missing = 0, the
  ground). The profile gets `floors`: the bought tiles as `"col,row,level"`
  keys, like `land`. The v5 to v6 migration changes nothing; an older
  server refuses a v6 save, as with every version.
- **Rules (BuildGrid, tested).** Each level has its own occupancy. On
  level 0 the rules are today's. On a higher level, an item's cells must be
  on bought tiles of that level instead of owned land, and off any
  stairwell. Stairs on level L need the tiles above their top end bought on
  L + 1; their cells on L + 1 become the stairwell, and a 3 x 2 landing past
  the top is kept clear like a counter's lane. Counters only on level 0.
- **Guest walks (GuestPath, tested).** One grid per level plus the stairs
  as links (bottom cell on L, top cell on L + 1). A walk between levels is
  the cheapest chain of plain walks joined by stairs, at most 2 stairs with
  3 floors. The chain is picked by straight-line distances between the
  stair ends (only ends that join up on their floor count): working out
  the real walking distance from every stair end cost up to 90 ms a build
  change with 8 stairs. The walk itself still goes around everything
  (`corners` on each floor). `Build.route` returns the corners with each
  stair's two ends in between; a Humanoid walks up a ramp by itself, so
  GuestNpcs and Staff need no new movement code, only the floor of the
  spot by a seat (`Build.levelAt`). Reachability (the walled-in warning)
  and "is the rest of this walk still clear?" (`stillClearOver`: a stair
  that was sold or moved is not) run over the levels. A guest on a ramp
  finishes the climb before planning a new walk. The cleaner finishes the
  seats on its own floor first.
- **The world.** Level L stands `16 * L` studs above the plot's base. Each
  bought tile is one 2-stud slab part (split around a stairwell) in the
  plot's `Floors` folder, in the default collision group so guests and
  players stand on it (placed items stay in the `Layout` group that guests
  pass through, except a stair's ramp, marked `Walkable`). Slabs that stay
  the same are kept when the floors are redrawn, so nobody standing on one
  falls. Slabs don't cast shadows, so the ground floor stays bright: check
  that in Studio. Each land tile's `TopFloor` attribute tells build mode
  how high it is built up.
- **Build mode.** The grid plane, the ghost, drags and taps use the picked
  level's height. Levels above it fade with `LocalTransparencyModifier` on
  this client only (as a lifted item does today); the camera's focus rises
  16 studs a floor. ▲ ▼ sit in the top bar: the UI restyle thread gets a
  heads-up first.

## Slices

| Slice | Tag | What | Size |
| --- | --- | --- | --- |
| F1 | [MVP] | Levels in the rules and the save (v6), buying floor tiles, Stairs, the server's checks, drawing floors and slabs, ▲ ▼ and the fade in build mode. Seats upstairs show the warning until F2 | 1 PR, the biggest |
| F2 | [MVP] | Guests and staff take the stairs: GuestPath over levels, `Build.route`, reachability | 1 PR, the riskiest: its logic is written and tested first |
| F3 | [MVP] | Walls reach the ceiling, stair rails, the showcase cinema gets a Floor 2 (a VIP balcony), the guide mentions floors | 1 PR |
| F4 | [Release] | Basement (with the map thread), roofs, snack bar upstairs, supports | 2 PRs |

Each slice gets a Studio test log and a score (D-026).

## Risks

| Risk | What we do |
| --- | --- |
| Guests stuck on stairs (Humanoids catching a step) | Stairs are one smooth ramp part under the steps you see; the steps are looks only. Studio test: 20 guests up and down |
| Lag from more parts | Floors are a few big parts per tile; the item cap stays 200 until measured |
| A dark ground floor under slabs | Slabs cast no shadow; the lamps help |
| Stairs sold while guests are upstairs | A guest with no way down walks straight to the exit (moved there if the walk fails), as walled-in guests walk through walls today |
| Build mode on phones: one more control | ▲ ▼ are two small buttons in the top bar; nothing changes for players who never build up |
