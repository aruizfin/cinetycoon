# 25. The starter cinema (D-056)

**Status: PROPOSED** (Claude, from finding 4 of the new-player playtest,
2026-12-09), in the game since PR #58. **The layout is a new one since D-102**
(2026-12-27, from Andres's beta notes, [40-BOOTHS-AND-FIRST-CINEMA.md](40-BOOTHS-AND-FIRST-CINEMA.md)):
section 2 describes it; the rules in section 3 stay. One layout for everyone;
picking a starter style is [Release].

## 1. Why [MVP]

The playtest's finding 4: a new player spawns on a bare grey slab with a
screen, 12 seats, two counters and two plants. The first thing they see of a
"cinema tycoon" looks like a car park, and nothing on screen says "cinema"
except the screen. Restaurant Tycoon 3 hands every new player a finished
restaurant (GAME_VISION section 4, "What the best build-your-own tycoons
do"), so its players start out proud of their place, not embarrassed by it.

Two more problems the playtest saw from the same spot:

- The projector stood in the middle of the view, its stand cutting through
  the screen (it sat in line with the picture's middle, D-033).
- The starter pieces sold for cash: the old starter for $395. Dressing it up
  with catalog pieces would have made that $1,693 at the very start.

## 2. What a new player gets

A working cinema (ticket booth, snack bar, screen, projector and 3 rows of 4
seats, D-022) furnished with pieces from the catalog, 72 in all ($7,129 at
catalog prices). Cells: 16 to 47 across, 0 (the street) to 31 deep
(BuildCatalog.starter).

| Where | Pieces | Why |
| --- | --- | --- |
| Front | The Grand Entrance in the middle (its name board, the film that is on, bulbs), 2 Glass Walls on each side, Cream | A cinema front from the street, and the lobby seen through the glass |
| The booths | Ticket Booth and Snack Bar side by side (row 11), facing the street | From the spawn you see their fronts: the register, the popcorn machine |
| Between them | The way to the seats, 12 cells wide, with the screen straight ahead | Your film is on where you look first |
| Lobby floor (rows 0 to 15) | 8 Big Tile Floors, Sand | Warm and light: the red booths stand out on it |
| Auditorium floor (rows 16 to 31) | 8 Big Carpets, their own red | Says "seats here" at a glance |
| Lobby sides | On each side an Exit Door by the street, 2 Poster Walls, a Short Wall and a Pillar, Cream | An exit each side leads to the land next door, where a second screen goes (D-065, [31-SECOND-SCREEN.md](31-SECOND-SCREEN.md)) |
| Between lobby and seats | 2 Panel Walls and a Pillar on each side, Wine | Two rooms instead of one open hall |
| Auditorium sides | 4 Poster Walls and 4 Film Walls, Wine | The classic cinema look |
| Behind the screen | 7 Walls and a Short Wall, Wine | As tall as the picture, wall to wall: no gap to see out under it |
| By the screen | 2 Speakers | |
| Lobby | 4 Wall Sconces, 2 Lamps, 2 NOW SHOWING signs, 2 Plants | 130 appeal (D-082); the road to the first cinema star counts on that sum |
| Projector | Cells 40 and 41, rows 17 and 18, beside the seats | From the spawn it stands beside the picture, not in it, and still lights it (FilmReel.aim) |

All walls are 14 studs tall, as tall as the picture, ready for the roof
([40-BOOTHS-AND-FIRST-CINEMA.md](40-BOOTHS-AND-FIRST-CINEMA.md) section 6).

The first layout (2026-12-23 to 2026-12-27, 57 pieces: a charcoal lobby open to
the street between two marquee posts) in pictures:
[before and after from the spawn](img/starter-cinema-before-after.jpg),
[from the street and from above](img/starter-cinema-street-and-above.jpg).

## 3. Rules

**Starter pieces are gifts.** Every piece of the starter cinema carries
`gift` (save v14):

- It sells for $0. Build mode says REMOVE instead of SELL +$0, and asks
  "Remove your wall? Starter pieces give no cash back."
- A swap takes nothing off for it: a Doorway swapped into a starter Wall
  costs the Doorway's full price, and the Doorway is bought (it sells for
  half its price, like any other).
- It stays a gift when moved, turned, painted, made taller or shorter, and
  when an undo brings it back (an undone sale brings it back for $0). A COPY
  or an UP of it is a new piece, bought.
- The server decides (Build: `BuildGrid.sellRefund`, `BuildGrid.swapPrice`);
  the client only shows it. Nothing a client sends can make a piece a gift.

**New saves only.** Only an empty layout gets the starter cinema
(Build.refresh), so every save from before keeps its cinema as it is, bought
pieces and all (their old starter still sells for $395). The v13 to v14
migration changes nothing: the bump only makes an older server refuse a v14
save instead of loading it and dropping the flag, which would let the free
cinema be sold for cash. **So Studio must run this code before anyone plays
on a save it has touched.**

**The decor goal counts bought decorations.** Goal 3 was "Place 3 more
decorations" (5 in the cinema: the starter had 2 plants). The new starter
has 8 decorations and lights of its own, which would finish it at once, so
it is now "Buy 3 decorations" (3 bought Decor or Lights pieces; gifts left
out). That is the same 3 purchases as before, so the chain's timing does not
change (`lune run tools/economy-sim -- 120 goals follow`: goal 3 at 5:17;
since D-058 put "Name your cinema" first it is goal 4, at 4:33, as in
docs/24-GOALS.md). Saves from before count their 2 old plants as bought
(2 of 3). The guide's five steps don't depend on the layout.

**Kept clear on purpose** (tests/StarterCinema.spec.luau checks each one):

- The Grand Entrance's opening (cells 26 to 37 of the front row). Guests come
  in and go out there, and any of those 12 cells works both ways (the test
  walks from each). The camera, which starts 12.5 studs behind the player over
  the sidewalk, sees in under the canopy.
- The owner's spawn (cells 31 to 33, rows 2 to 4) and the middle aisle.
- Both lines, all 24 spots each.
- Every seat reached from both counters in clear lines, and left again.
- Room for 3 more rows of seats beside the first three (24 seats: what the
  first screen shows to).
- The way past the booths to the seats, 12 cells wide.
- An Exit Door in each side of the lobby (cells 16 and 47, rows 1 to 4, its
  opening rows 2 and 3, clear of both lines): a second screen needs two tiles
  side by side, the tiles beside the lobby make that room, and guests walk
  into it at once (D-065).

## 4. Costs, said plainly

| Cost | How big | What to do |
| --- | --- | --- |
| The pieces use 72 of the 200-item cap (floors count, 16 of them) | 128 left for the player | Floors of any size (D-099) make the 16 floor tiles 3 pieces. Until then: REMOVE pieces to make room |
| The side walls stand where the next land tile joins | Every player who buys land next to the start tiles | An Exit Door in each lobby side leads there (D-065); MOVE the walls out (free) or REMOVE them for a bigger room |
| One look for everyone | | [Release]: pick a starter style, as in Restaurant Tycoon 3 |
| More to draw on each plot | 326 parts, 23 meshes, 6 lights and 31 signs and posters; the first layout had 284, 0, 4 and 16, and in Studio it kept 60 fps | Measured again in the Studio test of [40-BOOTHS-AND-FIRST-CINEMA.md](40-BOOTHS-AND-FIRST-CINEMA.md) section 8 |

## 5. Studio test plan

For the new layout: [40-BOOTHS-AND-FIRST-CINEMA.md](40-BOOTHS-AND-FIRST-CINEMA.md)
section 8. The plan below is the first layout's.

Run 2026-12-23: all 10 steps pass, after one wording fix (removing a
starter piece said "sold!"). Log: [docs/testing/PR-058-starter-cinema.md](testing/PR-058-starter-cinema.md).

On a fresh test store (`PlayerData_starter1`), never `PlayerData_v1`:

1. Join: from the spawn, before moving, the cinema looks finished: floors,
   walls, posters, marquee lights, the NOW SHOWING signs; the projector
   stands beside the screen and its beam lands on the picture. Screenshot.
2. Watch guests walk in between the marquee posts, buy tickets, queue
   (lines fold without running into a wall), get popcorn, sit and leave
   through the front.
3. The guide's five steps work as before.
4. Build mode: tap a starter wall: REMOVE, and the question says starter
   pieces give no cash back. Remove it: cash unchanged. UNDO: it is back,
   cash unchanged.
5. Swap a starter wall into a Doorway: it costs the Doorway's full price.
   Sell the Doorway: half its price back.
6. Move a starter plant, then remove it: $0.
7. NEXT GOAL, once at goal 3 (goal 4 since D-058): "Buy 3 decorations" 0/3; a bought plant counts,
   a moved starter plant doesn't.
8. Rejoin: the cinema is the same, and starter pieces still say REMOVE.
9. Frame rate on the starter plot, compared with the old one.
10. An old save (a copy of a v13 save, e.g. `PlayerData_goalsold1`): its
    cinema loads unchanged and the save turns v14.

## 6. Next

- [Release] Pick a starter style when you start (a few layouts made like
  this one).
- [Release] Floors don't count toward the 200-item cap.
- [Release] A one-tap "move this wall out" when buying the tile next to it.
- [Release] Guest walks that keep a guest's width from posts (an arm brushes
  the marquee post by the way in for a moment).

DECISION: D-056 (PROPOSED): new saves start in a furnished starter cinema
of 57 catalog pieces (tiled lobby, carpeted auditorium, walls with posters,
marquee posts, the projector beside the seats); every starter piece is a
gift that sells for $0 and is worth $0 in a swap (save v14); the decor goal
becomes "Buy 3 decorations". Existing saves keep their cinema. (The layout is
replaced by D-102's; the rules stay.)
