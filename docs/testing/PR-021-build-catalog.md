# PR #21: Build catalog (33 items) and paint

| | |
| --- | --- |
| PR | [#21](https://github.com/aruizfin/cinetycoon/pull/21) |
| Code tested | `claude/project-thread-eqk21w` @ `ff981ba` (main `c19c3a3` plus the 12 files listed in the PR) for steps 1 to 8, then `b423d6c` for the re-checks R1 and R2. Each copied script was checked byte for byte against the branch (length and checksum) |
| Decision | D-030 (paint and 33 items in the MVP), D-027 (build mode rules); plan in [docs/09-BUILD-CATALOG.md](../09-BUILD-CATALOG.md) |
| Tested | 2026-12-05, Claude solo in Studio (a 1278 x 607 window), on Andres's save (7 land tiles, 1 screen, 19 items). Step 9 (phone emulator) and the 2-player check are Andres's |
| Result | **Pass** on steps 1 to 8, with 2 small findings on the cards (three long names shrank to the smallest type, and the paint dot covered the "FULL" ribbon). Both were fixed in `b423d6c` and pass their re-checks |
| Score | **7/10**: building is the core of the game, and it is now a real builder: 8 seat kinds that guests really sit in, 10 wall pieces, big floors and free paint with a preview, so a cinema can look like its owner's; held back by greybox models, emoji card pictures, no paint sound and a phone layout nobody has checked yet |

How it was checked: I played on Andres's save, clicked the real tabs, cards,
chips and buttons, placed and painted with the mouse, and read the results
from the server and the client (layout, paint attributes, cash, notes on
screen). Screenshots are in the project files, `build-catalog/screens/`.

Before the test, Andres's v3 save was backed up as JSON
(`build-catalog/andres-save-v3-before-pr21.json` in the project files: 19
items, $7,981). Loading it with this code upgrades it to v4 for good.

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. The save upgrades | Pass | His layout loaded with all 19 items where they were (10 walls, 1 doorway, 3 rows of 4 seats, 2 plants, the screen and both counters), and the save is now v4. His save has no carpets, so I also ran the v3 to v4 step in Studio on a made-up v3 save: `carpet_red` became `carpet` with no paint, `carpet_blue` became `carpet` painted `blue` (Royal Blue, 40, 70, 160, the old Blue Carpet's colour), and a seat was left alone. `ProfileSchema.spec` checks the same in Lune |
| 2. Every tab, one of each item | Pass | Counters 2, Seating 8, Screens 1, Walls 10, Floors 6, Decor 6, then Paint, each card with its emoji, name and price (`pr21-*-tab.jpg`). I placed one of each of the 30 items that aren't a counter or the screen on free land of mine (`pr21-all-placed-from-build-camera.jpg`). Each model looks like its name and faces the way it was placed (`pr21-doorways-rope-glass.jpg`, `pr21-walls-pillar-window-seat.jpg`, `pr21-decor-and-small-floors.jpg`). Guests sat in every new seat kind, and after the show each seat got its trash and could be cleaned (`pr21-new-seats-with-guests.jpg`, `pr21-new-seats-with-trash.jpg`, `pr21-row-of-6-and-pair-brick-wall.jpg`) |
| 3. Paint 3 seats | Pass | The Paint tab opened with "Pick a color or a material, then click what to paint.", a row of Original plus 16 colours, a row of Original plus 9 materials, and BACK and a dim APPLY on the right (`pr21-paint-tab-open.jpg`). Cinema Red, then 3 seats: each turned red on my screen with a gold outline, the note read "Cinema Red: click more, or press APPLY." and APPLY (3) lit up green (`pr21-paint-3-marked.jpg`). APPLY: the 3 seats flashed white, "3 things painted!" showed in green and APPLY went dim again (`pr21-paint-applied.jpg`). Cash stayed at $7,134 the whole time: paint is free |
| 4. Material only, and Original | Pass | Brick alone on a wall: it kept its light grey and became brick (`pr21-row-of-6-and-pair-brick-wall.jpg`). Original plus Original on a painted item put it back to its own look |
| 5. BACK, and the screen | Pass | BACK with things picked put them back to how they were. Tapping the screen with a colour picked: "The cinema screen can't be painted." in red, and the screen was not added (APPLY stayed at 2) (`pr21-screen-cant-be-painted.jpg`) |
| 6. New items take the last paint | Pass | A new seat came in Cinema Red, and the Seat card showed a red dot (`pr21-seating-dots-full-badge.jpg`). After a rejoin the paint was still there and the dot came from the newest seat |
| 7. Paint tab with a selection | Pass | With an item selected, the Paint tab opened with that item already picked. Another tab while painting left Paint and opened that tab |
| 8. Doorways and the big seats | Pass | The recliner and the beanbag seat guests in the seat, not in the back or the floor (`pr21-recliner-beanbag-guests-zoom.png`). Both new doorways leave guests a clear way through the middle: a path test added with this log (`GuestPath.spec`) sets a Wide Doorway, then a Curtain Door, in a wall across the plot and walks guests through each one, both ways, down the middle of the opening, by the same rule as the Doorway that #14 tested in Studio |
| 9. Phone | Not run | Andres's step, with Studio's device emulator |
| 2 players | Not run | Andres's step |

Extra checks:

| Check | Result | Evidence |
| --- | --- | --- |
| The server refuses junk paint | Pass | `RequestPaint` sent from the client with junk values: the server answered `Invalid` and nothing changed |
| Seats stop at the screen's audience | Pass | At 24 seats on 1 screen every seat card showed "FULL", dimmed, with no price (the D-022 cap working as planned) (`pr21-seating-dots-full-badge.jpg`) |

## Findings

1. **Three names were too long for a card.** Double Doorway, Curtain
   Doorway and Now Showing Sign shrank to the smallest type on any card
   (about 11 px in this window), much smaller than Pillar or Velvet Rope
   beside them, so they were hard to read at a glance
   (`pr21-walls-tab.jpg`, `pr21-decor-tab.jpg`).

   **Follow-up:** fixed in `b423d6c`: they are now Wide Doorway, Curtain
   Door and Now Showing (the ids are the same, so saves are not affected),
   and a unit test keeps every name at 14 letters or fewer. Re-check R1.
2. **The paint dot covered the ribbon.** On a card with both, the dot at the
   picture's top right sat on the end of the "FULL" ribbon (Seat and Row of
   4 Seats at 24 seats, `pr21-seating-dots-full-badge.jpg`).

   **Follow-up:** fixed in `b423d6c`: the dot now starts under the ribbon,
   so it never covers "FULL" or "1/1". Re-check R2.

Notes, not bugs:

1. A material on its own shows no dot on the card (the dot is a colour). A
   seat painted Brick only still comes in brick, the card just doesn't say
   so.
2. The placing ghost is a plain green box, so you see a new item's paint
   only once it is placed.
3. The card pictures are emoji: the Beanbag is a brown dot and the floors
   are coloured squares. Real pictures are the step 4 work left in
   docs/05-UI.md.
4. The Tiles material reads as plain white from the build camera.
5. "Painted!" also shows when you apply Original, which reads oddly when you
   just took the paint off.
6. Painting reuses the selection outline with no item in it. Harmless.
7. Not tried: the cap of 24 white flashes at once (I painted at most 3
   things in one go).

## Re-checks after `b423d6c`

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| R1 | Open the Walls and Decor tabs | Wide Doorway, Curtain Door and Now Showing read at about the size of the names beside them | **Pass** (2026-12-05, on `b423d6c`). Curtain Door and Now Showing show at the size of the names around them; Wide Doorway is a little smaller and easy to read (`pr21-recheck-r1-wall-names.jpg`, `pr21-recheck-r1-decor-names.jpg`) |
| R2 | A card with both a paint dot and a ribbon | The dot sits under the ribbon; the whole word "FULL" or "1/1" shows | **Pass** (same build). A client probe showed the "FULL" ribbon on the two cards with a dot (Seat and Row of 6 Seats), since the real state needs 24 seats: each dot sat under the ribbon at the picture's top right, and "FULL" showed whole (`pr21-recheck-r2-dot-under-full.jpg`). The dot's place doesn't depend on the card's state |

## Score: 7/10

Building is the core of the game (D-016), and Andres asked for a build mode
"like Restaurant Tycoon". This is the step from a test build to "my cinema
looks like mine": 8 seat kinds that guests really sit in, 10 wall pieces
(doorways, glass, a velvet rope), big floors that cover a plot in a few
clicks, and free paint you see before you apply it. It all runs through the
same server checks as placing, and the paint stays when you rejoin.

It's a 7 and not the 8 I expected, because nothing in it looks finished yet:
the models are greybox parts, the card pictures are emoji (a brown dot for
the Beanbag), painting makes no sound, and nobody has checked the palette on
a phone. Paint and the fancy seats are also looks only until Atmosphere and
Comfort seats [Release] give them a reason. Card pictures (one Studio shot
per item), a paint sound and a phone check: about 8.

## State left behind

Andres's save is v4: the same 19 items (nothing painted), 7 land tiles,
$8,807 (the test items were sold and the $899 they cost net was put back
with `/setcash`; the rest is sales during the test), next placed id 82.
Studio holds this PR's code at `b423d6c`. Main's code refuses a v4 save, so
Studio needs to keep this code until #21 merges (or the v3 backup goes
back). The DEV place was not saved or published by me: Andres should save it
(Ctrl+S) so the saved place holds this code.
