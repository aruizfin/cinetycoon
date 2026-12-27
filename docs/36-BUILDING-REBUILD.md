# Building, rebuilt after the first playtest

**D-099, [MVP].** Andres's playtest of the beta (2026-12-27): "You really
have to work a lot on the building", with 8 screenshots. It comes in steps,
each its own Pull Request, tested and scored on its own. This page is the
plan and, step by step, how each part works.

## What Andres ran into

| # | In Andres's words | Why it happened |
| --- | --- | --- |
| 1 | "There's these spaces, man. That's not cool." "I can't put them together." | A wall is 1 stud thick in the middle of its 2-stud square. Where one ends against the side of another, half a stud stays open; at a corner the longer one sticks out half a stud |
| 2 | "I can put the poster next to a poster. There have to be a space there" | The Wall Poster's frame is 2.8 studs wide on a 4-stud footprint |
| 3 | "I can't place a carpet. On this because it says something is already there" "You will sell the last one, and you will replace it with this new one" | A floor is an item, and items never overlap |
| 4 | "Lay a floor here first." "It doesn't let me." | Upstairs a tile is unlocked, then a separate FLOOR tool lays bare floor, and only then do the carpets and wood floors of the Floors tab go on it. Two things are called a floor |
| 5 | "I don't see how to eliminate them. And grab that money back that it pays me fully." "I think that's way too slow" | Select, SELL, SURE?, one at a time, for half the price |
| 6 | "I can't turn left or right. Only if I click Q and E. But a mobile player, how he's going to do it?" | The build camera has one fixed tilt and four sides |
| 7 | "I don't have a roof." | There is no roof item |
| 8 | "la banqueta ... donde puedas poner tipo decoraciones" | The grid stops at the plot's front edge |

## How the best builders do it

Read on 2026-12-27: wikis, update posts and guides; no game was copied, only
how it works. Andres also named "Super Retail Tycoon"; no Roblox game has that
name, so this reads Retail Tycoon 2.

| | Bloxburg | Restaurant Tycoon 3 | Retail Tycoon 2 | The Sims 4 |
| --- | --- | --- | --- | --- |
| Walls | From point to point, or a box in one drag; ends meet | Pieces, and windows and doors that snap into them | Tile by tile | A room is one drag |
| Floors | One click fills a room, or a drag; a new look goes over the old one | By points; top and bottom colours | Tile by tile; taking one up leaves grass | Appear in closed rooms by themselves |
| Delete | A Delete tool (Delete or G key), click each thing; full refund with undo, 95% in the same visit, then 70% | Sell and Store modes, their buttons lit while on | A delete tool that lights up what it will take | A sledgehammer, click or drag; everything comes back in full |
| Camera | Free: turn, tilt, pan, zoom; a top-down switch, on phones too | Your own camera; you walk while you build | Store view and character view, and a top-down one | Free |
| Roofs | Laid like floors, then height and pitch; U hides them | Flat, slanted and gable pieces | Tiles; hidden while you build under them | Automatic, then shaped |

Sources: [Bloxburg build mode](https://welcome-to-bloxburg.fandom.com/wiki/Build_Mode),
[its 2026-12-10 build update](https://heybloxburg.com/news/update-1-47-0-build-mode-ui/),
[Bloxburg building tips](https://bloxburgbuilds.com/guides/bloxburg-building-tips-for-beginners),
[Bloxburg floors](https://welcome-to-bloxburg.fandom.com/wiki/Floor);
[RT3 build mode](https://rt3.fandom.com/wiki/Build_Mode) and
[its updates](https://rt3.fandom.com/wiki/Update_History);
[Retail Tycoon 2 changelog](https://devforum.roblox.com/t/retail-tycoon-2-changelog/858524);
[The Sims 4 building](https://www.carls-sims-4-guide.com/tutorials/building/houses.php).
On wall corners, [connect placed walls at corners](https://devforum.roblox.com/t/connect-placed-walls-at-corners/269079).

What we take from them: **one drag makes one thing, a new one replaces the
old one, deleting is a tool and pays back, and the camera is yours.** What we
leave: walls at any angle. Guests, stairs, seats and lines all walk the
2-stud grid (D-027, D-031), and on a grid these four things are what makes
building feel free.

## The steps

| Step | What the player gets | Tag | Changes |
| --- | --- | --- | --- |
| 1. Walls that meet | No gap and nothing sticking out at any corner, T or pillar; posters side by side touch | [MVP] | Nothing decided before |
| 2. Floors that replace | Drag a new floor over an old one: the old one is sold and gone. One drag is one floor, any size, FILL ROOM in one tap. Upstairs the first floor you drag is the floor: no separate tool | [MVP] | D-044's FLOOR tool |
| 3. DELETE | A DELETE button and key: click, or drag over many. All the money back | [MVP] | D-017's half price, D-020's second question |
| 4. A free camera | Turn and tilt with a drag, two fingers on a phone; VIEW for today's fixed one | [MVP] | D-020's fixed tilt |
| 5. Roofs | Flat and glass roofs, laid like a floor; walls rise to meet them; they step aside while you build and when you look in from above | [MVP] | D-031 and D-037 kept roofs for later |
| 6. The strip in front | Your stretch of sidewalk takes posters, lights, signs and a red carpet | [MVP] if small | D-034's plot edge |

Not in this rebuild: bigger plots, slanted roofs and parking spaces
([Release]), walls at any angle ([Post-release]).

## Step 1: walls that meet

Where a piece stands is the same as ever: its squares, its price, its save
and what guests walk round. Only its two ends are drawn longer or shorter,
from what stands beside them. Worked out by the server every time something
changes, and by build mode for the ghost and each wall of a drag, so what
you see is what you get. Nothing about it is saved.

| At this end | It is drawn | So |
| --- | --- | --- |
| The side of a crossing wall, or a pillar | 0.5 studs longer | It touches that wall's face (or goes into the pillar) |
| Another wall comes up against its last square and it goes no further: a corner | 0.5 studs shorter | Flush with that wall's far face |
| An empty corner square: two walls meet only by their points | The one along X 1.5 longer, the other 0.5 | The corner is filled once. Guests can't squeeze through one anyway, and a floor above already counts such a room as closed |
| The same, with a wall going on past the corner | Each 1 stud longer | They meet in the middle |
| A wall in the same line, or nothing | As it is | |

- Every wall, window, doorway and the Half Wall do this (`joins = "wall"`),
  pillars are what they reach (`"post"`), and the two railings reach walls
  and each other (`"rail"`). The rope, the belt and the hedge don't.
- Only pieces side by side count: the same floor, more than a quarter of a
  stud of height in common. A window on top of a Half Wall meets the wall
  next to it.
- A gap you leave on purpose in a straight line stays a gap, and an empty
  corner with a plant, a counter's line or a stair in it stays open.
- A doorway's opening never gets narrower: its posts take the change.
- Files: `Logic/WallJoints` (the rule, tested), `WallLook` (how tall and how
  far each piece is drawn; server and client), `BuildItems` (`Look`,
  `fitEnds`), `Build.fitWalls`, `GhostWalls` (build mode).

Posters: the Wall Poster's frame, the Film Poster's and Now Showing's boards
and the wall signs' tubes are as wide as their squares, so neighbours touch.
Their catalog pictures still show the narrower frame until the next upload.
