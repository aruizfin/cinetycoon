# PR #113: Walls meet with no gap, and posters go side by side

| | |
| --- | --- |
| PR | [#113](https://github.com/aruizfin/cinetycoon/pull/113) |
| Follows | Andres's playtest of the beta (2026-12-27): "the things on the wall that I don't know why they don't like put together", "I can't put them together", "there have to be a space there" |
| Tag | [MVP] |
| Decision | D-099, step 1 of [docs/36](../36-BUILDING-REBUILD.md) |
| Save | No change |
| Code tested | Commit `33f66e8`: main `d91a688` + this PR's 9 scripts, 166 scripts, listing `2253620962` |
| Tested | Offline 2026-12-27: unit tests and the whole game (server and client) outside Studio. Studio 2026-12-27 09:07 to 09:14 UTC, by Claude, solo, on `PlayerData_walls113`: a copy of the cinema Andres built in the playtest, first with main's code, then with this PR's |
| Result | **PASS**: 8 of 8 in Studio, no fix needed. Not tried on a real phone or with 2 players |
| Score | **7/10**: every wall closes at its corner, in cinemas that are already built too, and the ghost shows it before you pay; but a wall is still a piece of 4 squares you stamp, and floors, deleting and the camera still get in the way |
| Expected score (before the test) | 6/10: it takes away the thing that looked broken, but it is only how walls look |

## What was wrong

A wall fills whole squares, 2 studs deep, but it is 1 stud thick in their
middle. So where one wall ended at the side of another, half a stud stayed
open, and a corner stuck out half a stud. The Wall Poster's frame was 2.8
studs wide on 4 studs of squares.

## Studio steps

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| S1 | Copy and listing | main + this PR, by its fingerprints | PASS. 163 scripts, `1269498981`, to 166, `2253620962`, both exact |
| S2 | Andres's own cinema, with the old code: measure the space between every two wall pieces that stand side by side | Gaps, as in the screenshots | 41 wall pieces, 37 pairs, **14 open**: 0.42 to 0.71 studs. Some are the starter cinema's own walls, there before anything was built |
| S3 | The same cinema, with this PR | None | PASS. The 14 are closed. Three pairs still measure 0.50: walls that only touch by a corner, with a third wall closing the space between them |
| S4 | The places in the screenshots: the corner on the street, a wall ending at the side wall, the two posters, the walls on Floor 2 | Closed | PASS. [Before and after](#pictures) |
| S5 | A room of 8 different pieces (wall, window, doorway, film wall), one by one | A closed ring from outside, inside and above | PASS. No gap, no flicker at the corners, tops level. Each piece answered in 50 to 67 ms |
| S6 | Sell the wall at a corner, then UNDO | The wall beside it is whole again, then a corner again | PASS |
| S7 | A pillar in the room with a wall up to it, a round column with a half wall, a glass and a brass railing that meet | Walls end in the pillar, railings meet in the middle | PASS |
| S8 | Build mode with the mouse, Floor 2, a wall beside another | The ghost reaches the wall; the wall built is the same | PASS. Ghost to -1.50, wall built to -1.50, the other wall's face at -1.50. 60 frames a second with the wall in hand. No warning or error in the Output |

Studio was put back as it was: 163 scripts, `1269498981`. Andres's own save
was only read, never written.

## Pictures

`/mnt/project-files/building-rebuild/02-your-cinema-before-after.jpg` (that
cinema), `01-walls-meet-before-after.jpg` (drawn outside Studio).

## Problems and rough edges

- A pillar beside the flat of a wall keeps half a stud of air. It looks like
  a pillar standing by a wall, so it stays.
- Two rows of walls side by side still have a stud between them, as before.
- Not tried on a real phone: nothing about fingers or screens changed.

## Score

**7/10.** What would raise it: drawing walls from point to point like
Bloxburg, and the rest of D-099 (floors that replace, a delete tool, a free
camera, Floor 2 in one step, roofs).
