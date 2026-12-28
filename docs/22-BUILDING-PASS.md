# Building pass: walls across floors, free height, thinner floors, the real way in, sprint

**DECIDED (D-049), [MVP].** Andres's "yes start it go" (2026-12-08 06:06
UTC) to the building pass the coordinator scoped from his playtest #2. One
PR, five parts, one Studio test log scored part by part. Save format v10.

## Why

Andres's playtest #2 (2026-12-08 06:05 UTC), in his words:

- "i still cant place a wall above a wall ... in the ground level if i put
  a wall i cant make it taller even if i buy the 2nd floor"
- "in lights the like tickets panel or signs is only one height you can put
  them you cant choose" ... "you buy 2nd floor or ground and it just make
  ... free space ... if you want to have something floating well you can
  but ... you can choose the height"
- "the floor seems way too thick make it ... half as thick"
- "they all walk to the same place to enter which looks weird ... they
  enter through where you have your entrance"
- "speed is fine maybe add a sprint function with a button shift and for
  mobile"

Out of scope here (later threads): a bigger plot, parking and limo spots,
premium screens, named staff, billboards, the icon and font restyle,
layout slots.

## What changes

| Part | What the player sees | Tag |
| --- | --- | --- |
| 1. Walls across floors | Upstairs, a wall, doorway, window, pillar or column stands on a bought (unlocked) tile with no floor laid under it, so walls stack floor after floor. A wall with another wall-type piece on top grows to 16 studs and meets it; under laid floor it stops at the floor (15) | [MVP] |
| 2. Free height | Lights and decor (and the Speaker) go up and down: ▲ ▼ HEIGHT beside the action bar, or T and G. From the floor (a wall sign can come down to it) to the ceiling, in whole studs, floating allowed, saved per item. Upstairs they float on an unlocked tile with no floor | [MVP] |
| 3. Thinner floors | Floors are 1 stud thick, not 2. A level is still 16 studs; the room under a floor gains the stud (15) | [MVP] |
| 4. The real way in | Guests step onto the plot in front of the way into the cinema you built, and leave by the door nearest the seats. The street's walks are aimed there. The two squares that used to be kept clear at the front are free to build on | [MVP] |
| 5. Sprint | Hold Shift to run (36 studs a second; the walk stays 24). Phones get a RUN button by the jump button, tapped on and off; gamepads press the left stick. Shift Lock is off so Shift only runs | [MVP] |

## Rules

### 1. Walls across floors

- `BuildGrid.floats(item)`: a piece that reaches the ceiling (`toCeiling`:
  the walls, doorways, windows, pillars and columns, 17 items) and anything
  with a height (part 2) can stand upstairs where the tile is bought but no
  floor is laid (`levelLandProblem(..., anyFloor)`). The tile must still be
  bought (`NeedsFloor`). Seats, screens, stairs, carpets and the rest still
  need laid floor (`FloorNotLaid`).
- `BuildGrid.wallReach` says how tall a wall-type piece is drawn:
  `"room"` where laid floor is over it (`roomHeight`: 15 studs, 15.8 in the
  basement), `"level"` where a wall-type piece stands on top of it on the
  level above with no floor there (16, so the two meet), and nil (its own
  height, 10 for a Wall) otherwise. `BuildCatalog.wallHeight(level, reach)`
  turns that into studs; build mode's previews use the same rule.
- What floats is not on the floor: taking floor up (`checkErase`) ignores
  it (`occupancy.free`), so a wall upstairs never blocks ERASE.

### 2. Free height

- Which items: the Lights and Decor tabs, and the Speaker (`lift = true`
  in the catalog). Each gets `liftMin` and `liftMax` in whole studs:
  `liftMax = floor(15 - height)`, `liftMin = -floor(bottom)` for a piece
  hung up a wall (its board's lowest edge is `bottom` studs up: signs 6,
  the sconce 4.7, the small poster 1.6), else 0.
- `placement.lift` (nil = 0) raises the item that many studs over its floor
  (`Build.itemCFrame`). The server checks it (`BuildGrid.isLift`: whole
  studs in range, else `Invalid`).
- **Overhead**: an item whose lowest part is 7 studs up or more
  (`BuildGrid.HEAD_ROOM`, over every guest) hangs over the floor. Guests
  walk under it, it doesn't count as on the floor, and each square holds
  one overhead item. Something under it fits when its top is no higher
  than the overhead item's lowest edge (`tops` and `lows`): a Lamp (8
  studs tall) fits under a sign whose board starts 8 studs up, not 7. An
  overhead item can't hang in a stairwell.
- Build mode: the HEIGHT switch (▲ ▼, the same control as the floor switch)
  sits left of the action bar (on a phone, in a row over it) while the
  picked or moved item can lift, and
  T and G do the same. In Place mode each item keeps its own height; Move
  starts from the item's height; COPY copies it; a drag carries it. A drop
  line under a raised ghost shows where it stands.

### 3. Thinner floors

- `BuildCatalog.settings.slabThickness` 2 to 1. The floor's top stays at
  `16 * level`; the slab, the basement pit (`BasementPit`), the walls
  drawn up to a floor (`roomHeight` 15) and the Greybox read the same
  setting.

### 4. The real way in (`Build.doors`, `Logic/GuestEntry`)

- **The entrance** is the square on the plot's front row (the street edge),
  open and on land you own, with the shortest walk to the ticket line's
  first spot (`GuestPath.stepsFrom`: a straight step 1, a diagonal 1.41,
  no corner cutting, stopping at the nearest front squares). Between
  squares as near as each other: the one nearest the plot's old
  `GuestEntrance` marker.
- **The exit** is picked the same way from every seat (the spot 2.5 studs
  behind it where a guest stands up); seats on another floor count through
  the foot of each stair on the ground. A cinema with one door uses it both
  ways; one with a door near the screens gets an exit there.
- When the ticket line can't be walked to from the street, the entrance is
  the exit's square; when neither can, the plot's own markers, and build
  mode's warning (Leave a way in, or build a Doorway) is up: the cinema is
  walled shut (`Doors.shut`), so every line and seat counts as out of
  reach (a walk from the markers could start inside a wall: the Studio
  test found no warning before this).
- **The street's walks** (the plot's `StreetIn` and `StreetOut` markers,
  made for the old squares) are aimed at the new ones
  (`GuestEntry.aimIn`/`aimOut`): a walk along the sidewalk slides with the
  door, so it is as long, or comes from the door's other side where sliding
  would leave the lot's sidewalk; the walk over the zebra crossing keeps
  the crossing and walks the sidewalk to the door.
- The booth waits `GUEST_WALK_IN_SECONDS` plus however much longer the
  aimed walks in are (`GuestEntry.extraSeconds`, at 10 studs a second).
  A guest drawn walking in is held longer when their own walk is longer:
  they can't buy before they could have walked it and on to the booth
  (`GuestQueue.holdFor`, from `GuestNpcs`), so nobody buys a ticket on the
  sidewalk (the Studio test first saw 25 of 169 sold there). The red
  carpet (D-045) rolls out at the entrance, and the cleaner comes in
  there.
- `BuildCatalog.settings.clearMarkers` is just `OwnerSpawn` now: the
  `GuestEntrance` and `GuestExit` squares are free to build on. The markers
  stay in the plot as the fallback and the ground's height.
- When the exit can't be reached, build mode's flash outlines the real exit
  (the plot's `GuestExitAt` attribute).
- Cost: worked out after every change. Measured in Lune on the starter
  cinema and the 84-seat showcase: about 0.5 ms for the entrance and 2 to
  5 ms for the exit (the whole grid from the seats). Measure in Studio with
  the other build frame numbers (docs/15-PERFORMANCE.md).

### 5. Sprint (`SprintController`, `Logic/Sprint`)

- Hold Shift (either) to run at `Config.PLAYER_SPRINT_SPEED` (36, 1.5 times
  the walk: the plot in about 3.5 s). The walk stays 24 (D-042).
- Phones and tablets: a RUN button by the jump button
  (`ContextActionService`, Roblox's own button style), tapped on and off,
  gold while on. A running shoe on it says what it does (D-104), like the
  arrow on JUMP; the word RUN until the shoe's picture is uploaded.
  Gamepads: the left stick pressed in, on and off.
- Where RUN goes: `Logic/TouchButtons`, beside the jump button. Left to
  itself, `ContextActionService` counts its spot from the middle of the
  screen while the jump button is counted from the corner, so on phones RUN
  lay under JUMP and a tap on it jumped (Claude's playtest, round 4 run 3;
  PR #100). RUN is 0.8 of JUMP (56 px on a phone, 96 on a tablet), left of it
  and a little higher, clear of the guide's card, and it follows the jump
  button when the screen turns or Roblox makes a new one.
- Build mode: the RUN button goes away and running stops. Build mode holds
  the character at speed 0 and gives back the speed it took; the sprint
  only ever swaps 24 and 36 (`Sprint.speedFor`), so the two never fight.
- Roblox's Shift Lock (mouse lock on Shift) is off for this game, so Shift
  only runs: `StarterPlayer.EnableMouseLockOption = false` on the server
  (`Plots.init`), the default every player who joins gets (a client can't
  set `DevEnableMouseLock` itself: Roblox refuses with a warning).
- The speed is set on the player's own client: moving earns and costs
  nothing, so the server has nothing to check.

## Save (v10)

A layout entry may carry `lift` (whole studs; nil = 0). The v9 to v10 step
changes nothing (`ProfileSchema` MIGRATIONS[9]); the bump makes an older
server refuse a v10 save instead of dropping the heights. The Settings gear
(D-048) planned v10 as well: whichever of the two merges second renumbers
to v11.

## Remotes (docs/05-UI.md section 9)

- `RequestPlace`: a 10th argument, `lift: number?`.
- `RequestMove`: an 8th, `lift: number?` (nil keeps its height).
- `RequestPlaceMany`: each entry may have `lift`.

## Code map

| Where | What |
| --- | --- |
| `Logic/BuildGrid` | `floats`, `wallReach`, `HEAD_ROOM`, `liftOf`, `canLift`, `isLift`, `spanOf`, `isOverhead`; occupancy's `overhead`, `tops`, `lows`, `walls`, `free` |
| `BuildCatalog` | `slabThickness = 1`, each item's `liftMin`/`liftMax`/`bottom`, `wallHeight`, `clearMarkers` |
| `Logic/ProfileSchema` | v10 (`lift`) |
| `Logic/GuestEntry`, `GuestPath.stepsFrom` | Which square guests use, the street's walks aimed at it |
| `Systems/Build` | Heights in requests and models (`Lift` attribute), walls drawn by `wallReach`, `Build.doors` |
| `Systems/GuestNpcs`, `BoxOffice`, `Staff` | Walk in and out by `Build.doors`, the wait, the carpet, the cleaner |
| `BuildController` (the `Height` table), `Ui/FloorSwitch` | The HEIGHT switch, T and G, heights in drags, moves and COPY |
| `Logic/Sprint`, `Logic/TouchButtons`, `SprintController`, `Plots.init` | Sprint, the RUN button and its place, Shift Lock off |

## Known limits and next steps

- A string of lights dragged as a line at a height still skips the squares
  under items (`freeForLine` doesn't read heights) [Release].
- The way in is a square on the plot's front edge: a cinema whose door
  faces the side walks guests along the front to it. A marker in build mode
  showing where guests come in would help players [Release].
- Guests don't pick between two front doors by line length, only by walk
  [Post-release].
- Roofs and railings round floor edges stay [Release] (docs/16-FLOORS.md).

## Test plan (Studio, on a test store)

1. Walls: buy Floor 2 over a ground wall, then place a wall on it without
   laying floor: both stand, the lower one grows to meet it (16). Lay floor
   next to it: a wall there stops at the floor (15). ERASE floor round a
   floating wall works.
2. Height: pick a Lamp, ▲ to the top and ▼ to the floor (T and G too);
   place a sign at 8 over a seat: guests walk under, it saves (rejoin).
   Move it: it keeps its height. A float upstairs with no floor.
3. Floors: a slab is 1 stud thick; a screen and the projector still fit
   under it.
4. The way in: wall the front shut with one Doorway away from the old
   square: guests come in by it and leave by it; add a second door by the
   screens: they leave by that one. Build over the old squares. Red carpet
   at the door. No ticket sold on the sidewalk.
5. Sprint: hold Shift, run; let go, walk; open and close build mode while
   running: the speed comes back right. (Phone RUN button: Andres's phone.)
6. Measure build frame times with a big cinema.
