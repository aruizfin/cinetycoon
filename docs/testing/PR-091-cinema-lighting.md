# PR #91: Cinema lighting: an evening island, dark rooms during films, a bright build mode

| | |
| --- | --- |
| PR | [#91](https://github.com/aruizfin/cinetycoon/pull/91) |
| Follows | Andres, 2026-12-25 08:11 UTC: "I feel like cinema is mostly more dark. But I don't know. What do you think?" His cards at 08:55 UTC: "Yes, choose and build it" (the evening look, today's look kept as a setting) and "Yes, merge all that pass" (green checks and a passed Studio test on a test save) |
| Code | `claude/project-thread-734puw`: `Logic/CinemaLight` (new), `CinemaLightController` (new), `Systems/IslandGreybox` (its lighting from the look), `ProjectorController` (its beam fades in a dark room), `Main.client` |
| Decision | D-085 (DECIDED). No save change, no remote. Vision 0.73 |
| Tested | Lune: 2026-12-25 by Claude (locally; CI on the PR). Studio: 2026-12-25 13:32 to 14:10 UTC by Claude, in Andres's Studio over MCP, on main `3863167`'s code (139 scripts) plus PR 91, on my own test store `PlayerData_lighting1`: L1 to L11 on `1407d35` (141 scripts), the two retunes on `b16010b`, L12 on `b16010b`, its fixes on `e6503c6` and `b83473a` (141 scripts, listing `2861777865`). Solo |
| Result | Lune **PASS**. Studio **PASS**, 12 of 12 steps, with four fixes from it, all re-checked: glow too strong, the projector's beam washing out the film, deep rooms black at the back, a balcony that stayed lit |
| Score | **7/10** |

![The same seats and the same film, before and after](../img/lighting/before-after.jpg)

(The projector's beam is a little fainter now than in the second picture.)

## Checks in Lune

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The classic look is the afternoon the game had, value for value; every look is complete; the evening's sun is low (about 11 degrees) and warm | PASS | `tests/CinemaLight.spec.luau` |
| 2 | The mixes: lights down and the work light are exact at 0 and 1 and go one way in between; the fades take their seconds at any frame rate | PASS | same |
| 3 | A screen's room is its picture and the seats in front of it, out to the walls: side by side, back to back, turned any way, on a balcony, in the basement; a seat facing away or behind the picture belongs to no room; a screen with no seats has no room | PASS | same |
| 4 | Every square of the starter cinema and of `/showcase`: rows, aisles and side strips are in their room, the lobby, both lines, the counters and the corridors are in none | PASS | same |
| 5 | Wherever in a room a player stands and looks, the game's camera (12.5 studs behind, 15 degrees down) is under the ceiling | PASS | same |
| 6 | The film's light reaches the last row, and the balcony, of every room of the starter and the showcase, and never asks for more than Roblox's 60 studs | PASS | same |
| 7 | The real controller, frame by frame in two starter cinemas (one turned round): dark in 1.5 s when a film starts, from every corner and every way you look; no skirt between the camera and the picture's corners; five parts that touch nothing; the same on a balcony with the camera 5 to 30 degrees down | PASS | `tests/CinemaLightController.spec.luau` |
| 8 | Lights up in 0.8 s and every Lighting value back as the server set it: the film ends, you walk to the lobby, you look from over the walls (the ceiling goes at once), build mode opens (to its work light) and closes | PASS | same |
| 9 | A camera moving along the ceiling's height doesn't blink; the ceiling stays the same five parts while the film runs; from one dark room to another the lights come up in between; a friend's cinema has its own film | PASS | same |
| 10 | The projector's beam keeps a third of its light in the dark and all of it with the lights up; the evening's glow is no stronger than the afternoon's; the classic look: the controller doesn't run | PASS | both |
| 11 | 12 deliberate breaks of the code each fail at least one of these tests, and the balcony test fails with the old ceiling | PASS | run by hand, 2026-12-25 |
| 12 | Whole suite and checks | PASS | 1,782 passed, 0 failed with main `5fe1cfd` merged in; StyLua, Selene (stand-in std), luau-lsp strict on both solvers clean; CI green |

## Studio test

PR 91 went in from exact-text hunks on Studio's own text, each checked
against GitHub by length and hash, and the listing of every script equalled
the PR's before each Play. The numbers are read from the client's own
Lighting; the pictures are the game's camera.

| # | Step | Result | What I saw |
| --- | --- | --- | --- |
| L1 | The server's Lighting | PASS | The evening, value for value |
| L2 | A film starts while I stand in the middle rows | PASS | Dark in 1.5 s: exposure 0 to -0.96, a ceiling and four skirts, the film's light at 1.40. Seats, guests, posters and the whole picture stay readable. The same from the last row, by both side walls, from the front row looking back, sideways and in a corner |
| L3 | The film ends; I walk to the lobby; I tilt the camera up through the ceiling | PASS | Light again in 0.8 s each time, every value back. Tilting: the ceiling goes at 40 degrees down and comes back at 30, no flicker |
| L4 | Build mode opened in the dark room, then closed | PASS | Bright and neutral while building, dark again after |
| L5 | The server's Lighting while my lights are down | PASS | Unchanged: it is on my screen only |
| L6 | The lobby and the counters during a film | PASS | Lit, signs and prices readable; no extra lights needed |
| L7 | The Pellicano and the Golden Pellicano, arriving and seated | PASS | In the dark room the white Pellicano reads with his shading, better than he did in the sun. Kept every value of his light |
| L8 | Star Paint's four finishes in the evening, the dark room and build mode, next to the old look | PASS | Foil, neon, glass and hologram still tell apart, the same or better than before; in the dark room neon and hologram are a little flat. Nothing changed |
| L9 | The lowest graphics level | PASS | The room still goes dark; seats, trash and the street stay readable |
| L10 | `CinemaLight.ACTIVE = "classic"` | PASS | The afternoon again, no ceiling in a film, full beam, build mode as it was |
| L11 | Cost | PASS | 0.014 ms a frame on average, 0.22 ms at worst (289 frames) |
| L12 | `/showcase`: four rooms, corridors, the balcony | PASS, fixed twice | Every room goes dark on its own film while the corridors stay lit. **The deepest room was black at the back and on its balcony** (fix 3), and **on the balcony the lights stayed up** at the usual camera angle (fix 4) |
| Extra | Phone sizes (iPhone 7, iPhone 17 Pro, iPad 10 in Studio's simulator) | PASS | The dark room, the lobby, build mode and the menus stay readable |
| Extra | PR 86's stars board in the evening | PASS | The gold star on its dark board reads close up and from the street |
| Extra | The starter's room with no sun at all (a plot with its back to it) | PASS | Seats, guests and floor readable from the middle and the back |
| Extra | Output, in the plays on `1407d35`, `b16010b` and `b83473a` | PASS | No warning or error from the game |

### The fixes, re-checked

| # | Fix | Result | What I saw |
| --- | --- | --- | --- |
| 1 | The evening's glow is softer (bloom 0.7, only on what is brighter than 1.8; the first version had 0.85 and 1.35) | PASS | Signs and bulbs glow without washing out their letters |
| 2 | The projector's beam keeps a third of its light in a dark room (full in the light) | PASS | At full it hid half the picture from the side seats; now the film and the wall behind it show through |
| 3 | The film's light reaches 1.36 times the room's depth, 34 to 60 studs (it was 34) | PASS | The showcase's rooms get 60, 60, 41 and 38; the back rows, under the balcony and on it, seats and guests are readable. The starter keeps its 34 |
| 4 | A ceiling is at least 14.5 studs over its room's top floor (it was 10) | PASS | On the balcony the room is dark with the camera 8 to 28 degrees down, lit again from above (45). Ground floor to balcony and back in the dark: no blink |

Pictures (on the project drive, `lighting/pictures/pr91-studio/`): the room
from every side, the Pellicano watching his own film, the four showcase
rooms, the balcony before and after, the finishes, the phones, build mode.
The four moods Andres's card was about: `docs/img/lighting/lighting-moods.jpg`.

## Problems and rough edges

1. **Look down from high above and the room is lit.** Rooms have no roofs, so
   the dark only works from under the ceiling. A player who likes the
   zoomed-out view sees less of it.
2. **The sun is on one side.** Plot 1 is front-lit; on the plots across the
   plaza the fronts are in the shade all the time (docs/35 section 4).
3. A room deeper than about 60 studs has a dark back: Roblox lights reach no
   further.
4. Two stars seated side by side glow into each other with the lights up. It
   is rare, so I left it.
5. Not tried: a real phone (its lowest setting is only simulated); 2
   players (the light changes on one client only and the server's stays the
   same, L5, so a friend shouldn't notice, but nobody has seen it); Stellina
   in the dark room (her real model is next in Studio, on top of this look).
6. PR 78's thumbnails were shot in the sunny look. Roblox wants thumbnails
   that show the game as it is: shoot them again in the evening before
   launch.

## Score

**7/10.** The moment a film starts, the room goes dark, the screen lights the
faces in the seats, and for the first time it feels like sitting in a cinema;
the evening makes the street and every sign look warmer, and build mode is
as bright as before, so paint reads true. It is on screen every 75 seconds
and costs nothing. Held at 7 because it is looks only (it gives you nothing
to do), it works only from inside the room, and the plots across the plaza
have shaded fronts.
**What would raise it:** a soft chime and a "Shhh!" from the guests as the
lights go down, warm lights on every cinema's front, and new thumbnails in
this look: about 8.
