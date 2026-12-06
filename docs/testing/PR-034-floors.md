# PR #34: Floors (three floors up, a basement, stairs)

| | |
| --- | --- |
| PR | [#34](https://github.com/aruizfin/cinetycoon/pull/34) |
| Code tested | `claude/project-thread-eqk21w` @ `c5f0156` (main `b3ce43a` plus floors F1 to F4), then each fix below as it landed, up to `41f5f18`. After every copy, every script was checked byte for byte against the branch (length and checksum): 81 of 81 matched, with `PlayerData` different only in its store name (the test store, below) |
| Decision | D-037 (DECIDED 2026-12-06 by Andres: "maximum one underground and 3 upstairs"). Plan in [docs/16-FLOORS.md](../16-FLOORS.md), UI in [docs/05-UI.md](../05-UI.md) section 5.10 |
| Tested | 2026-12-06, about 18:50 to 21:00 UTC (paused 19:55 to 20:10 while Studio's window was minimised). Claude played solo in Studio (a 1278 x 607 window) on a separate test store (`PlayerData_floorstest`, Studio only, never committed), so Andres's save was never loaded. The test profile was made by main's code and its `/showcase` cinema, then built on. The phone and 2-player steps are Andres's |
| Result | **Pass** after 8 fixes, re-checked in Studio (the rail with test parts of the same size before its fix; the fallback for seats that see no screen by a unit test): seats and projectors took screens on other floors; players could step over the stair rail; trash, projector beams, snacks picked up later, sale effects and cleaning sparkles showed through the floors build mode hides; a seat that sees no screen could take the basement's before its own floor's; and a thin line of sky showed along the basement's ceiling |
| Score | **6/10**: cinemas can now be the tall, deep builds players show off (floors and a basement bought tile by tile, guests climbing stairs to a balcony or down to a basement room, walls up to the ceiling); held back because floors add no income by design, a room's ground seats fill before its balcony (so with a slow booth a balcony can sit empty), and nobody has tried it on a phone or with 2 players yet |

![The showcase's balcony in Studio: guests in its two rows, one more on the way](../img/floors-balcony-in-studio.jpg)

How it was checked:

- Studio held main `cefe794`. I brought it to main `b3ce43a` (79 scripts)
  with patches that check each file before and after (length and
  checksum), set Studio's `PlayerData` to the test store, pressed Play for a
  v5 test profile and loaded `/showcase` (main's, no balcony), then stopped.
- I copied the PR's 22 files (2 new ModuleScripts) the same way, and each
  fix after it (27 files by the end). The kit is in the project files,
  `floors/studio-2026-12-06c/`.
- I drove build mode with Studio's mouse and keyboard input (clicks, drags,
  Page Up and Page Down), typed dev commands in the chat box, and read the
  state from the client and the server: items and slabs by level, wall
  heights, what is hidden (`LocalTransparencyModifier`), guests' heights
  and seats, the plot's warnings. Screenshots for the looks.
- Studio draws its game view at 15 fps while its window is in the
  background, so frame rates can't be read here; the server's frames can
  (60 Hz).
- Afterwards I put main `b3ce43a` back: all 79 scripts byte-exact, with
  `STORE_NAME = "PlayerData_v1"` and no test scripts left anywhere. The
  place itself is not saved; Andres saves it (Ctrl+S).

## Checks

| Step (PR body) | Result | Evidence |
| --- | --- | --- |
| 0. Setup | Pass | Studio on main `b3ce43a` (79 scripts, byte-exact), test store on; main made a v5 test profile and loaded its 159-item showcase |
| 1. Copy the files; the profile turns v6 | Pass | The 22 files went in and checked; the profile loaded as v6 with every item, land tile and upgrade |
| 2. Opens on the ground | Pass | "Pick something to build or click what you built. ▲ ▼ change floors."; the switch shows GROUND |
| 3. ▲ to Floor 2 | Pass | The camera rose; $1,000 tags over owned land; a tag asks "Build Floor 2 here for $1,000?" with BUILD $1,000 |
| 4. Buy Floor 2 tiles | Pass | Slabs at 16 studs (three tiles bought by the end of the test) |
| 5. Items on Floor 2 | Pass | Sofas and a plant landed on the slab; a counter is red there; off the bought tiles it says to build the floor first |
| 6. Stairs | Pass | The top landing must be on Floor 2; the slab opens over the stairs; the landings show as white squares |
| 7. Guests upstairs | Pass, apart from the cleaner | Guests climbed the stairs to the Floor 2 sofas and came back down. With no stairs: "Guests can't walk to N places in your cinema. Build Stairs to them." The cleaner was not seen going up (note 5) |
| 8. Hiding | Pass after fixes 3, 4, 6 and 8 | On the ground, Floor 2 hides; on Floor 2 the ground shows below; in the basement the ground and all above it hide; DONE brings everything back. Trash, projector beams, late snacks, sale effects and cleaning sparkles first showed through (findings 3, 4, 6, 8) |
| 8b. Walls reach the ceiling | Pass after fix 2 | Under Floor 2 the wall pieces are 14 studs (to the slab), elsewhere 10; a doorway's opening stays the same, the wall over it grows; previews are 14 and 10 the same way. Buying Floor 2 over a wall grew it to 14; moving it out from under shrank it to 10. In the basement walls run from -16 to -0.2 (15.8). Stairs have brass rails, and their previews leave out the unseen guard (finding 2) |
| 9. Building on Floor 2 | Pass | A wall line (4 walls), a carpet area (9 pieces), a Room (11 pieces), a rotate (it stays up), COPY, a move from Floor 2 to the ground (switching floor while moving), and UNDO of each. Notes 1 to 3 |
| 10. ▼ to the basement | Pass | The camera sank, the ground and all above hid, DIG tags ($1,500) under owned land; ▼ again says the basement is the lowest floor |
| 11. Dig tiles | Pass | Each dug tile's earth went, leaving a concrete room inside the pit's walls; tiles not dug stayed earth (four tiles dug by the end) |
| 12. Building in the basement | Pass | A screen, 2 rows of 6 and a plant; a counter is red; stairs from the basement up open the ground round the hole |
| 13. Guests downstairs | Pass | Guests walked down to the basement's seats and back up |
| 14. Looks | Pass after fix 7 | `[IslandGreybox] cut the island over 6 basements in 0.10 s` (no warning); the island was built in 0.08 s (1,329 parts). Inside: concrete walls, even light, the ground's underside as the ceiling. A dotted line of sky along the top of the walls (finding 7) is gone after the fix; from outside, at the plot's edge over the basement, no gap |
| 15. Rejoin | Pass | Floors, dug tiles and the items up and down came back (save v6) |
| 16. The showcase's balcony | Pass (note 4) | `/showcase`: 162 items, Floor 2 over the back of the Red Room in 5 slab pieces round the stairwell, two rows and two lamps on it; the front wall, the door and the side wall under it reach the slab; stairs with rails inside the door. As built, no guest went up in 3 minutes (note 4). With the room's two ground rows sold, guests climbed within a minute and four sat on the balcony facing the Red Room's screen (picture above). `/showcase off` brought the test cinema back (163 items, its floors and basement) |
| 16b. Lag | Pass | The island cut: 0.10 s at start. Build actions on the showcase (place on the balcony, move, sell, place on the ground, a 2-wall line on the balcony, 2 undos): each made one server frame of 29 to 33 ms, the rest stayed under 20 ms (idle: 19.2 ms at most). Before floors: 25 to 38 ms ([PR #30](PR-030-showcase-cinema.md)) |
| 17. Main back | Pass | All 79 scripts match main `b3ce43a` byte for byte; `STORE_NAME = "PlayerData_v1"` |
| 2 players | Not run | Andres |
| Phone emulator | Not run | Andres |

## Findings

1. **Seats and projectors took screens on other floors.** A seat's screen
   was picked on a flat map, so a screen on Floor 2 took the ground seats
   under it, a basement seat could get a ground screen it can't see, and a
   ground seat or projector counted a basement screen in front of it like a
   balcony's.

   **Follow-up:** fixed in `cf55aef` (a seat watches a screen on its own
   floor first, then one in front on a floor below, over a balcony's edge;
   projectors aim the same way) and `7c1b497` (the basement's screens are
   seen only from the basement), with unit tests. In Studio afterwards the
   seats' screens followed the new rule; watching them is how finding 5,
   in the fallback for seats that see no screen, came up.
2. **Players could step over the stair rail.** The brass rail is 3 studs
   over the ramp, so a player could walk off the side of the stairs.

   **Follow-up:** fixed in `27832b2`: an unseen guard up each side, in the
   rail's line, from the floor to 8 studs over the top (higher than a
   jump). Players stay on; guests pass through it; previews leave it out.
   Checked in Studio with test parts of the same size before the fix (the
   player no longer stepped off), then copied in with it.
3. **Trash showed through hidden floors.** In the basement view, the
   ground's trash floated in the air.

   **Follow-up:** fixed in `b638104`: trash over your floor hides like
   guests do. Re-checked: trash hides by its floor.
4. **Projector beams showed through hidden floors.** The ground's
   projectors lit their beams through the hidden ground during a film.

   **Follow-up:** fixed in `b638104`: a hidden projector stays dark.
   Re-checked during a film: 0 of 2 beams on, the lens hidden.
5. **A seat that sees no screen could take the basement's before its own
   floor's.** With the ground's screens full, a ground seat that sees no
   screen took the nearest one by distance alone, which can be the
   basement's right under it while a screen on its own floor has room.

   **Follow-up:** fixed in `19c029e`: of the screens a seat can't see, one
   on its own floor comes first, then the nearest on any floor. A unit test
   fails on the old code. Not re-checked on its own in Studio. In this
   layout the ground has 78 seats for 72 places on its screens, so 6 ground
   seats and the Floor 2 sofas watch the basement's screen, the only one
   with room: the rule as written.
6. **Snacks picked up later, and sales at hidden counters, showed
   through.** Guests hidden on the ground picked up snacks afterwards and
   the snacks floated in the air; sales at the hidden counters still threw
   popcorn and "+$" over the hidden ground.

   **Follow-up:** fixed in `a909858`: the hiding pass (twice a second) also
   hides what a hidden guest, worker or trash gains later, and a sale at a
   counter hidden on your screen shows no popcorn or "+$" (its sound still
   plays). Re-checked for 68 s in the basement view with the counters 114
   studs from the camera (inside the 150-stud effect range): no "+$", no
   flying popcorn, ticket or snack; 9 snacks picked up by hidden guests,
   each showing for at most 0.5 s, until the next pass.
7. **A thin line of sky along the basement's ceiling.** The island's top
   is cut 0.2 studs wider than the plot and the pit walls stopped just
   under the grass, so a slot stayed open between the land tiles' edge and
   the walls: from inside a dug basement it showed as a dotted line of sky.

   **Follow-up:** fixed in `a2c5010`: a 0.2-stud lip on each wall fills
   the slot up to the ground floor (9 pit parts a plot instead of 5).
   Re-checked from inside the basement (two pictures, no line) and from
   outside at the plot's edge.
8. **Cleaning sparkles showed on hidden floors.** Building in the
   basement, the cleaner's sparkles still popped over the hidden ground's
   seats (5 in 45 s, all 2.3 studs over the ground floor).

   **Follow-up:** fixed in `41f5f18`: a seat whose cushion is hidden on
   your screen sparkles nothing (the clean still sounds). Re-checked: on
   the ground view, 4 cleans of ground seats all sparkled; in the basement
   view, 5 cleans of ground seats, none sparkled.

Notes, not floors bugs:

1. The Room tool skips cells with an item on them, so a Room drawn across
   a sofa left a gap round it, and the sofa could not be reached; the
   warning said so and UNDO took the Room back.
2. COPY stays on after placing (to place more copies) and after UNDO, so a
   later click placed another copy (undone). A right click did not leave it
   in this test, CANCEL did; the click may have landed on Roblox's chat
   window, which takes right clicks (PR #31 note 1).
3. After UNDO of a move between floors, the selection's outline stayed on
   the other floor until the next click. Looks only.
4. **The showcase's balcony stays empty as built.** Within a show, tickets
   are sold seat by seat in the order the seats were placed (docs/07 rule
   4), and the Red Room's two ground rows come before its balcony. The
   booth sold 20 tickets in a 75-second show for 96 seats, so the Red
   Room's tickets never got past its ground rows. Not a floors bug, but a
   player who builds a balcony will want to see it used: spreading a show's
   tickets over its floors is a [Release] idea.
5. The cleaner was not seen going up to Floor 2 while the ground had dirty
   seats: it counts a seat on another floor as 200 studs farther away, by
   design.
6. Studio stops drawing while its window is minimised: input and
   screenshots time out, and the inputs run once it is back. Not a game
   issue.

## Re-checks

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| R1 | Seats and screens on three floors (`cf55aef`, `7c1b497`) | Each seat watches a screen on its floor or one below over the edge; basement screens only from the basement | Pass (unit tests; Studio's seats followed the rule) |
| R2 | Walk along both sides of the stairs (`27832b2`) | The player stays on; guests still climb | Pass, with test parts of the same size, before the fix |
| R3 | Basement view with trash on the ground (`b638104`) | The trash hides | Pass |
| R4 | Basement view during a ground film (`b638104`) | No beams, the lens hidden | Pass |
| R5 | A ground seat that sees no screen, with room on the ground (`19c029e`) | A ground screen first | Pass by unit test; not run on its own in Studio |
| R6 | Basement view while guests buy snacks (`a909858`) | No "+$" or popcorn over the hidden counters; late snacks hide within half a second | Pass |
| R7 | Inside the basement, at the top of the walls (`a2c5010`) | No line of sky | Pass |
| R8 | Basement view while the cleaner works the ground (`41f5f18`) | No sparkles over the hidden ground; ground view still sparkles | Pass |
| R9 | Phone emulator: the floor switch, the price tags, a drag on Floor 2 | Same as with a mouse | Not run (Andres) |
| R10 | 2 players: each builds floors and a basement | Each sees only their own floors hidden, and touches only their own cinema | Not run (Andres) |

## Score

**6/10**: cinemas can now be the tall, deep builds players show off
(floors and a basement bought tile by tile, guests climbing stairs to a
balcony or down to a basement room, walls up to the ceiling); held back
because floors add no income by design, a room's ground seats fill before
its balcony (so with a slow booth a balcony can sit empty), and nobody has
tried it on a phone or with 2 players yet.

Expected before the test: 6/10. It held. The floors work end to end and
the 8 findings were the kind a first test of a feature this size finds
(things showing through hidden floors, a rail, which screen a seat
watches), all fixed. What keeps it at 6 is what floors are for: they give
room and looks, not money, and the one place players will look first, a
balcony full of guests, needs the booth to keep up.

What would raise it: guests spread over every floor of a show, so a
balcony fills [Release]; roofs and railings round floor edges [Release];
the phone and 2-player checks. About 7.
