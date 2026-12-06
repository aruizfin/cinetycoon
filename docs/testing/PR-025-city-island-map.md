# PR #25: City island map

| | |
| --- | --- |
| PR | [#25](https://github.com/aruizfin/cinetycoon/pull/25) |
| Code tested | `claude/project-thread-uwwbi7` @ `509a9be` for the first run, then `68fda3a` (the grass fix) for everything below: main's game code (`4e6624a`) plus the 3 files listed in the PR (`Greybox`, `IslandGreybox`, `IslandLayout`). Each copied script was checked byte for byte against the branch (length and checksum). `Config` was not copied: main's works, since nothing reads `PLOT_SPACING` any more |
| Decision | D-034 (192 x 192 lots on a city island, MVP plots stay 4 x 4); plan in [docs/13-CITY-ISLAND-MAP.md](../13-CITY-ISLAND-MAP.md) |
| Tested | 2026-12-06, 00:43 to 00:57 UTC, Claude solo in Studio (a 1278 x 607 window), on Andres's save (his cinema, about 14 guests, all 3 staff). Step 6 (2 players) is Andres's; step 7 (the command bar in Edit mode) was not run |
| Result | **Pass** after one fix. The first run put the terrain grass 2 studs too high, over the roads, the plaza and the land tiles. Fixed in `68fda3a` and re-checked: every step passes |
| Score | **6/10**: the first thing players see is now a place, a city island with a plaza, streets of shops and a beach instead of a grey baseplate, built for bigger cinemas and cheap to draw (776 parts), and every plot works turned; held back by greybox art (boxes in flat colours), big empty lots around small cinemas, and a town with nobody in it |

How it was checked: I copied the 3 modules into the DEV place, pressed Play,
read the Output, cast rays at the ground in 12 places, and looked from the
client's camera (spawn, plaza, above, a town street, the beach). I opened
build mode by clicking the rail's Build button, turned the camera with E,
walked the character with `Humanoid:MoveTo`, and measured triangles and draw
calls with the scenery shown and then hidden on the client. Afterwards I put
main's `Greybox` back (4,831 bytes, checksum 3417800919) and deleted the two
new modules. Screenshots are in the project files, `city-island/screens/`.

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. The island builds | Pass | Output: `[Greybox] built the island in 0.08 s: 776 parts` (0.11 s and 775 parts before the fix). At runtime the template Baseplate is gone and the spawn stands on the plaza. Six plots, `PlotIndex` 1 to 6, facing the plaza at 210, 270, 330, 30, 90 and 150 degrees |
| 2. Your cinema on plot 1 | Pass | I spawned on the `OwnerSpawn` marker, 58 studs in front of the plot's centre, facing the cinema (`pr25-spawn-view.jpg`). The saved cinema, land tiles and FOR SALE signs all came back, turned with the plot (`pr25-plot1-from-the-plaza.jpg`). 10 guests sampled over 3 s: all inside the plot and at floor height; 5 walking, 3 seated, 1 waiting in the ticket line, 1 just in at the entrance |
| 3. Build mode | Pass | The build camera flew over the turned plot and lined up with it; the grid, the gold dashed edge and the price tags sat on the tiles (`pr25-build-mode-front.jpg`). E turned it 90 degrees, twice (`pr25-build-mode-turned-once.jpg`, `pr25-build-mode-turned-twice.jpg`); DONE closed it. Build mode finds cells where the pointer meets the plot's own floor plane, so map parts can't get in the way |
| 4. Walking | Pass | Spawn to the plaza (70 studs in 4.4 s, over both curbs and the road), then to the square; out along a town street to the grass's edge; down the 2-stud step onto the sand and back up without jumping. One walk stopped against a shop's corner because my test path cut the corner, not because of the map |
| 5. Looks | Pass after the fix | Heights by ray: square 0.30, lawn 0.25, sidewalks 0.45, road 0.22, land tile 0.20, grass 0.00, town street 0.19, sand -2.00, water -4.00. The tower, the shops and their signs (`pr25-town-street.jpg`, `pr25-shop-sign-close.jpg`), a free plot across the plaza (`pr25-free-plot-across-plaza.jpg`), the beach, pier and lighthouse (`pr25-beach-pier-lighthouse.jpg`) |
| 6. 2 players | Not run | Andres's step |
| 7. Command bar in Edit mode | Not run | Studio went back to the other threads' queue. Worth one run on a copy of the place before the team starts the real map |

### Performance

Each view measured for 2 s with the scenery shown, then 2 s with the
scenery's folders hidden on the client (the plots stayed). Studio was in the
background, so it drew 15 fps and the frame rate says nothing; render CPU is
per frame.

| View | Scenery shown | Scenery hidden | Cost of the scenery |
| --- | --- | --- | --- |
| Spawn, player camera | 196,861 triangles, 193 draw calls, 12.6 ms | 199,252, 186, 12.8 ms | about 0 triangles, +7 draw calls |
| Over the plaza, looking at plot 1 | 224,985, 223, 13.8 ms | 221,178, 205, 12.1 ms | +3.8k triangles, +18 draw calls |
| High, behind lot 1 | 188,514, 160, 14.2 ms | 184,490, 139, 11.6 ms | +4.0k triangles, +21 draw calls |
| Plaza, ground level | 73,266, 131, 13.3 ms | 60,938, 105, 11.2 ms | +12.3k triangles, +26 draw calls |

Within the budget in [docs/15-PERFORMANCE.md](../15-PERFORMANCE.md): under
1,500 parts, and the busiest view stays under 350k triangles.

## Findings

1. **The grass covered the roads and the cinema floor.** The first run
   filled terrain grass up to y = -0.25, but terrain snaps to 4-stud blocks
   and the grass came out at y = +2, over the roads (0.2), the plaza and the
   land tiles (0.2); its grass blades poked through as well
   (`pr25-before-fix-grass-over-plot.jpg`,
   `pr25-before-fix-grass-blades-over-road.jpg`,
   `pr25-before-fix-terrain-over-road.jpg`). I measured how fills snap in
   Studio: a sand fill topped anywhere from -7.5 to -3.5 comes out at -2,
   one from -3.5 to 0 at +2, and water from -7.5 to -3.5 at -4.

   **Follow-up:** fixed in `68fda3a`: the island's flat grass is one part
   with its top at y = 0, and terrain makes only the beach (-2) and the sea
   (-4); hedges, trees and the town stand on the grass, palms on the sand.
   Re-check R1 passes.
2. **The tower's CINE letters were too small** to read from the plaza:
   5-stud letters on a 54-stud tower (`pr25-before-fix-tower-letters.jpg`).

   **Follow-up:** fixed in `68fda3a`: 12.5-stud letters. Re-check R2 not
   run yet.

Notes, not bugs:

1. From high up, the far side of the island fades out: the place's
   Atmosphere (density 0.3, Roblox's default) and Studio's automatic
   graphics quality, which skips far parts (`pr25-far-view-culled.jpg`). A
   density of about 0.2 would show more of the town; that belongs to the
   team's lighting pass (docs/13 section 6).
2. A 4 x 4 cinema looks small on its 192-stud lot (32 studs spare each side,
   64 behind). That is D-034 until Release; a "coming soon" sign or a fence
   on the spare land could say why.
3. The plot's sign (unchanged from main) blocks much of the view from the
   spawn towards the plaza (`pr25-street-view-to-plaza.jpg`). Lower or
   smaller would show off the island more.
4. Right after the camera jumped, shop signs at a sharp angle sometimes
   showed no text; up close they all read fine.
5. With Andres's cinema as it is now and about 14 guests, the spawn view
   draws about 197k to 200k triangles with or without the island: right at
   the one-cinema budget of 200k. The guests and his bigger cinema are the
   cost, not the map.
6. Not tried: a phone, 6 busy plots at once, swimming out to the invisible
   sea wall.

## Re-checks after `68fda3a`

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| R1 | Play; cast rays at the road, sidewalks, plaza, land tiles, grass, beach and sea; look from the plaza at plot 1 | Each surface at its own height, nothing green over a road or a tile | Pass (step 5's heights, `pr25-plot1-from-the-plaza.jpg`) |
| R2 | Look at the tower from the plaza | CINE readable from the plaza's edge | Not run |

## Score

**6/10.** The first thing players see is now a place, a city island with a
plaza, streets of shops and a beach instead of a grey baseplate, built for
bigger cinemas and cheap to draw (776 parts), and every plot works turned;
held back by greybox art (boxes in flat colours), big empty lots around small
cinemas, and a town with nobody in it.

What would raise it: the team's art pass over the greybox (real shop fronts,
street furniture, lighting with a clearer Atmosphere) and something alive in
town (people on the sidewalks, cars on the ring road): about 7. Bigger
cinemas filling their lots at Release: about 8.
