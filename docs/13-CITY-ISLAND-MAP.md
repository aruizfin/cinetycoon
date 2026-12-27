# The city island map and bigger cinemas (D-034)

> **Status:** D-034 **DECIDED** (Andres, decision card, 2026-12-06 00:28
> UTC). The greybox island is in code (`Greybox`, `IslandGreybox`,
> `Logic/IslandLayout`). Bigger cinemas are [Release]. Round 2 (more
> detail, light, the lot signs) is section 10. Round 3 (the town and the
> plaza, D-074 **DECIDED** 2026-12-25) is section 11: for now this
> code-built island is the map, and the team can still build over it.

## 1. What Andres asked

After playing (2026-12-06), two of his notes were about size and the map:

- "how possible is to make more big cinemas, like more big big"
- "the map that is more beautiful, like a city island with the cinema slots
  and towns"

Until now the greybox put 6 grey plots in a row on Roblox's Baseplate.

## 2. How big is a cinema now, and how big is big

| | Plot | Notes |
| --- | --- | --- |
| Our MVP (D-016, D-022) | 4 x 4 land tiles of 32 studs = **128 x 128 studs**. Start on 2 x 2 | One floor, 2-stud grid, up to 4 screens of 24 seats |
| Restaurant Tycoon 3 ([wiki](https://rt3.fandom.com/wiki/Restaurant)) | One floor is 32 x 32 cells of 4 studs = **128 x 128 studs** with every expansion bought | 6 plots per server, and several floors |

So our full plot is already as big as Restaurant Tycoon 3's biggest floor.
What makes a restaurant there feel big is not more ground: it is floors,
a room full of people, and lots of decor.

## 3. What makes a cinema feel big, and what each costs

| Lever | Today | Bigger | Cost and catch | Tag |
| --- | --- | --- | --- | --- |
| Land | 16 tiles | 36 tiles (6 x 6) | Land alone earns nothing (below). Needs a save migration | [Release] |
| Screens | Up to 4 | 5 and 6 | Only pays with more staff and guests | [Release] |
| Staff capacity | 1 cashier, 1 snack worker, 1 cleaner, max level 10 | More staff per role, or a 2nd ticket booth | Today they cap guests at about 75 a minute | [Release] |
| Guests you can see | 20 drawn per plot | More, or cheaper guests | Each guest is about 5k triangles (docs/15-PERFORMANCE.md). A 6-screen cinema looks as full as a 4-screen one until seated guests get a cheap stand-in | [Release] |
| Floors | 1 | 2 or more | Stairs, guest paths across floors, a build camera per floor: the biggest job here | [Post-release] |

Why land alone is not enough: in the economy sim (`tools/economy-sim.luau`)
income flattens at about $2,500 a minute after about 3.5 hours. Fully trained
staff sell 51 tickets a minute; with your own hands, guests top out near 75 a
minute. A 6-screen variant of the sim (32 tiles, screens 5 and 6) earned only
about 5% more. A bigger cinema has to come as one package: land, screens 5
and 6, and more staff capacity together.

## 4. Options and the decision

| Option | What it means | Verdict |
| --- | --- | --- |
| Keep 4 x 4 lots | The map is built tight around today's plots | Cheapest now, but the map has to be rebuilt when cinemas grow |
| **6 x 6 lots, extra land at Release** | Every plot gets a 192 x 192-stud lot. The MVP still sells 4 x 4; the outer 20 tiles open at [Release] with screens 5 and 6 and more staff | **Chosen.** The map is ready for bigger cinemas, the MVP economy and saves don't change |
| All 36 tiles in the MVP | Sell 6 x 6 now | Needs save v5 now and the extra land earns nothing yet |
| 8 x 8 lots | 256 x 256 studs | Longer walks between cinemas, more empty map, no economy reason |

DECISION (D-034, DECIDED): plots sit on 192 x 192-stud lots (room for 6 x 6
tiles) on a round city island: 6 lots around a central plaza, town streets
between them, a beach and the sea. The MVP keeps selling today's 4 x 4 (16
tiles, D-022 unchanged); the outer 20 tiles open at [Release] with screens 5
and 6 and more staff, so the new land earns.

## 5. The island

```
                 beach and sea
           .-------------------------.
          /  lot 4    town    lot 3   \
         /      \    street    /        \
        | town   \            /   town   |
        | street  [ plaza and ]  street  |
        | lot 5   [  landmark ]   lot 2  |
        | town    /            \  town   |
         \       /    town      \       /
          \  lot 6    street    lot 1  /
           '-------------------------'
```

Six square lots face a round plaza across a ring road, like a hexagon. A town
street runs out to the beach in each gap between two lots, with shops on
both sides. Grass behind the lots, then the beach, then the sea. All
positions come from `Logic/IslandLayout.luau` (pure maths, 17 unit tests);
`Systems/IslandGreybox.luau` turns them into parts.

| Thing | Size |
| --- | --- |
| Lot | 192 x 192 studs, its front 214 studs from the centre |
| Gap between two lots' front corners | 48 studs |
| Plaza | A circle of radius 166 studs: the spawn, a fountain, the CINE tower with a gold film reel, 12 paths, trees, lamps, benches |
| Ring road | 28 studs wide, a 10-stud sidewalk each side, a zebra crossing in front of every cinema |
| Town streets | 6, 20 studs wide, 246 long, named (Popcorn St, Reel Rd, Ticket Ln, Matinee Way, Encore Ave, Usher St) |
| Town | 48 buildings, 8 per street, 1 to 6 storeys, made-up shops (no brands) |
| Grass | to 465 studs from the centre: one flat part, its top at y = 0 |
| Beach | dry sand from 465 to about 515 studs, 2 studs below the grass, then shallow water; 22 palms, a pier with a lighthouse at the end of Popcorn St |
| Sea | terrain water to 1,150 studs, an invisible wall at 645 |
| Whole island | about 1,030 studs across to the water's edge |

Walking at 16 studs a second: from your cinema to the plaza's centre about
13 s, to the next cinema about 13 s (214 studs), to the one opposite about
27 s (429 studs). Players walk at 24 now (D-042): two thirds of those times.

**A plot on its lot.** The plot sits in the middle of its lot's front edge:
a 4 x 4 plot covers the front 128 x 128 studs, leaving 32 studs each side
and 64 behind for [Release] land. The sign and the spawn are where they
were. The guest entrance and exit sit on the plot's street edge (D-042), and
guests walk to them along the lot's sidewalk or over its zebra crossing from
the plaza, and away the same way ([docs/20-GUEST-ARRIVALS.md](20-GUEST-ARRIVALS.md)).

**Lot 1 is turned on purpose.** Plots are handed out 1 to 6, and lot 1 faces
the plaza at 210 degrees, not along X or Z. A solo test always plays on a
turned plot, so anything that breaks on a turned plot shows up at once. The
Studio test confirmed the cinema, guests, land and build mode all work on it.

## 6. Performance

Budget from [docs/15-PERFORMANCE.md](15-PERFORMANCE.md): the island's scenery
stays under 1,500 parts, big parts over many small ones, no shadows from small
props.

| Measured in Studio, 2026-12-06 | Result |
| --- | --- |
| Parts | 776 for the whole map (scenery 746, 6 empty plots 30) |
| Build time on the server | 0.08 s |
| Cost of the scenery in view (4 views, scenery shown vs hidden) | at most +12k triangles and +26 draw calls; guests stay the big cost |

- **Streaming.** The place streams (target radius 1,024 studs). From any
  cinema the whole island is closer than that, so all of it streams in.
  Roblox's automatic graphics quality hides far parts, which is normal.
- **Haze.** The place's Atmosphere (Density 0.3, Roblox's default) hides the
  far side of the island. A lower density (about 0.2) would show more of the
  town: the team's call when lighting the real map [MVP].
- **Terrain snaps to 4-stud blocks.** Measured: a sand fill whose top is
  anywhere from -7.5 to -3.5 comes out at -2, and one from -3.5 to 0 comes out
  at +2, over the roads and the land tiles. Terrain grass also grows blades
  through thin parts. So the island's flat top is one part at y = 0, and
  terrain only makes the beach (-2) and the sea (-4). Rule for the real map:
  no terrain within 2 studs under anything players stand on; use parts there.

## 7. Who builds what

| Work | Who | Tag |
| --- | --- | --- |
| Greybox island: layout, plots on their lots, roads, town boxes, beach, sea | Claude (this PR) | [MVP] |
| The real map over the greybox: shop fronts, street furniture, the landmark, the beach | The team in Studio and Blender, with the greybox as the guide | Not needed for now: D-074 (2026-12-25) makes the code-built island the map; the team can still build over it later |
| Lighting and Atmosphere for the island | Claude (round 2, section 10); the team tunes it | [MVP] |
| Max Players = 6 in Game Settings (Andres's place says 60) | Andres, 1 minute (D-015) | [MVP] |
| Something alive in town: cars on the ring road, people on the sidewalks | Later, if the budget allows | [Release] |
| Visiting other cinemas (likes, featured board) | Already planned | [Release] |
| Bigger cinemas: outer 20 tiles, screens 5 and 6, more staff (section 8) | Claude + Andres's numbers | [Release] |
| Floors and a basement | The building thread's choice for Andres (it changes D-031); the map side is in section 10 | Andres decides |

**Starting the real map from the greybox.** In Studio, Edit mode, run this
once in the command bar:

```lua
require(game.ServerScriptService.Server.Systems.Greybox).buildIsland(workspace, false)
```

It builds `Workspace > Map` (the plots, the scenery) and fills the beach and
sea (only if the place has no terrain yet). Then delete the template
Baseplate, move the SpawnLocation to the plaza, and save. From then on the
place has plots tagged `Plot`, so the code stops building the greybox, and
the team decorates the real thing: [docs/04-BUILDING-A-PLOT.md](04-BUILDING-A-PLOT.md).

## 8. The [Release] plan for bigger cinemas

1. **Land.** `Config.Land` grows from 4 x 4 to 6 x 6 and the plot's `Base`
   grows to 192 x 192 with its front edge where it is (its centre moves 32
   studs back). The start tiles become columns 3 and 4. A save migration
   (save v5) moves every saved land key one column right and every placed
   item 16 grid cells (32 studs) right; rows stay. The map doesn't move.
2. **Prices.** The curve of that day ($500, x1.5 a tile) would put tile 36 in
   the millions; D-100's list ($1,000 to $42,000) stops at the 16th tile. The sim used flat steps after the 16th tile ($45k, then $5k
   more each) as a placeholder; the real numbers come from a Release
   economy pass.
3. **Screens 5 and 6** with their own land needs, and **more staff
   capacity** (more staff per role or a 2nd ticket booth), so guests a minute
   can pass about 75.
4. **A cheap seated guest**, so a 6-screen cinema can look full without
   slowing phones (docs/15-PERFORMANCE.md).

## 9. What this changes

- **Nothing in the MVP economy or saves:** D-016, D-017, D-022 stand; plots
  are still 4 x 4 tiles.
- **D-015 (6 plots, server size 6)** stands: the island has 6 lots. Andres's
  place still has Max Players 60, which breaks D-015 (a 7th player gets no
  cinema).
- `Config.PLOT_SPACING` is gone: the island decides where plots go.
- [docs/04-BUILDING-A-PLOT.md](04-BUILDING-A-PLOT.md) now describes plots on
  the island (under `Workspace > Map > Plots`, each turned to face the
  plaza).

## 10. Round 2: more detail and beauty (2026-12-06)

After PR 25, Andres asked for more work "on the map" and "on the plots".
This round makes the greybox look like a sunny cartoon city, still built
from plain parts. It will not look like Restaurant Tycoon 3's map: that
takes modelled buildings and props from Blender (the row at the end).

| Change | Tag | Parts | Why |
| --- | --- | --- | --- |
| **Light and air:** a sunny afternoon (14:30), haze down from 0.3 to 0.22, clouds, soft bloom so neon glows, a little more colour. Only while the greybox runs | [MVP] | 0 | The cheapest big change. The far side of the island stops looking grey |
| **Town buildings:** windows on every upper storey, split by two columns, a light cornice, a door, a water tank or fan box on big roofs (not under a billboard) | [MVP] | about +230 | Boxes start to read as shops, flats and offices |
| **A billboard for each of our films** on the big building nearest the plaza on one side of every town street, then on the other sides, in the film's own colours and lettering (FilmReels), facing the plaza. 12 spots: the first 7 films filled 7 of them; since D-073's 14 films all 12 carry one (the first 12 films in FilmReels order) | [MVP] | +21 with 7; the island is 1,466 parts in Studio with all 12 (1,454 with 7) | Ties the town to what the cinemas show; every street shows the plaza a film |
| **Street life:** 4 lamps and 3 parked cars on each town street | [MVP] | +66 | A city, not a test level |
| **Plaza:** a Ciak Ciak Pellicano statue (the real guest model, 3x size, on a marble plinth with a plaque: since D-103 it says ONLY VISITS 3-STAR CINEMAS and shows each player their own cinema's stars), 5 flower beds, a fountain with 4 jets of soft white puffs. The template's spawn pad turns invisible (players still appear there) | [MVP] | about +55 | The Legendary is the game's face, and Andres likes it |
| **Lot signs:** the owner's sign moves onto a marquee pylon on the sidewalk at the lot's front corner, readable from the plaza on both faces | [MVP] | +24 | The PR 25 test found the old sign blocked the view of the cinema |
| **Beach:** umbrella groups with towels on the flat dry sand (domed canopies), 3 boats by the pier, rocks at the water's edge, a lifeguard tower | [MVP] | about +55 | The beach had palms only |
| **Total** | | **about 1,230** (budget 1,500) | Measured in Studio (PR 29 test): 1,329 parts; round 2 adds at most 7.6k triangles and 12 draw calls in a view, frame time unchanged |
| Modelled buildings and props from Blender (6 to 8 building kits, 10 props), replacing most parts | [Release] | fewer parts | The only way to look like RT3; art the team makes (docs/03-ART-PIPELINE.md) |
| Day and night with lit windows and street lamps | [Release] | lights cost | Pretty, but the lights need a performance check on phones |
| Cars driving, people walking in town | [Post-release] | like guests | Costs about what guests cost (docs/15) |

**Floors and a basement.** Andres also asked to build "underground or
above ground". That changes D-031, which put more floors at
[Post-release], so the building thread (which owns build mode) put the
choice to him. The map side is small and waits for his answer: if a
basement is in, each lot gets its own ground piece, named per plot, that
build mode can hide while you edit the basement, and the terrain under
each 192 x 192 lot is cleared down to y -16 (one level: walls are 10
studs and a screen 14). Upper floors need nothing from the map: nothing
stands on a lot, the town is at most 64 studs tall and the CINE tower
about 85.

## 11. Round 3: the town and the plaza (2026-12-24)

The playtest gap list of 2026-12-24 (item 10) found the island still looks
like boxes in flat colours (PRs 25 and 29 scored 6). This round is a
code-built art pass on what players see most: the plaza (where everyone
starts), the town's backs (what you see from your plot) and the ends of the
first buildings of each street (what the plaza sees). **DECIDED (D-074,
Andres's card "Merge each one that passes" (PRs 74 to 77), 2026-12-25 00:19 UTC).**

It is still the greybox: plain parts from code, the same layout, the same
dice for storeys and colours. Andres's card approved it knowing the plan had
the team build this map by hand: for now this town is the map. Section 7
still says how the team can bake the island into the place and build over it
later. Plots, the guests' street ways, markers and the basement
pits don't change.

| Change | Tag | Parts | Why |
| --- | --- | --- | --- |
| **Windows on the back too:** each building above its shop storey is a glass core set behind bands of wall that wrap all four sides between the rows of windows; piers through the building split each row into windows about 9 studs wide on the front and the back at once. Glass in 3 tints that mirror the sky a little (Reflectance 0.22) | [MVP] | +16 (the old front-only windows and columns cost about as much) | From your plot you see the backs of the town's buildings: they were blank walls |
| **Windows on the ends the plaza sees:** the first building of each row (a small corner shop) and the first big one behind it (it stands up over the corner shop, and the films' billboards stand on these, one for each film, up to all 12) get piers across them too, so their ends have windows | [MVP] | +32 | These are the faces the plaza and the ring road look at; without piers they read as stripes |
| **Brick and sandstone:** 3 buildings in 10 brick (red, brown or cream) over a pale stone shop storey, about 1 in 8 sandstone, the rest plaster and concrete as before, a shade darker at the shop storey | [MVP] | 0 | Flat colours were the complaint; Roblox's materials add texture for free |
| **Tiled roofs:** about 2 in 3 small shops of 1 or 2 storeys get a pitched roof of clay tiles or shingles, with gables in the wall's material | [MVP] | about +13 | A skyline that isn't all flat boxes |
| **Corner shops:** the first building of each row also has a shop window and awning on the end facing the plaza | [MVP] | +24 | The plaza sees these ends first |
| **A park plaza:** a bigger tree and a small one in each of the 12 lawns (24 trees, was 12), a low hedge just inside each lawn's edge (players walk through it), terracotta tiles on the square round the tower | [MVP] | +36 | The first thing a new player sees |
| **Fan boxes off the roofs** (the water tanks stay) | [MVP] | -14 | Nobody saw them from the ground; the parts went into windows |
| **Total** | | **about +110** | See the measure below |

**Measured offline.** `tools/island-render` builds the island from the map
code in Lune (Roblox's parts, but other dice, so the storeys and colours in
its pictures differ from the game's) and draws it with three.js. Over 60
sets of dice the island has 1,347 parts on average on main (1,332 to 1,367)
and 1,457 with round 3 (1,437 to 1,479), plots included; the statue's model
adds about 14 in Studio. So Studio's count (the `[Greybox] built the island`
line) should be about 1,470, under the 1,500 budget even with unlucky dice.
With 12 films or more (D-073's 14), every one of the 12 first big buildings
carries a billboard instead of 7 (+15 parts, a few water tanks fewer): 1,469
on average (1,449 to 1,491), about 1,483 in Studio, still under but close.
New material and shape pairs: 26 to 33, so at most about 7 more draw calls
in a view.

**Measured in Studio** (PR #76's test, 2026-12-25,
[log](testing/PR-076-town-art.md)): `[Greybox] built the island in 0.09 s:
1454 parts` (main: 1,344 in 0.08 s), so 46 under the budget; with PR #77's
14 films at most 1,469. The town and the plaza cost at most about 7,500
triangles and 7 draw calls more in a view (most of it the 12 new trees).
Every billboard leg and water tank stands on a roof (on main the billboard
legs stood 0.5 studs above the cornice), the hedges are walk-through, and
guests and build mode work as before.

**What Studio showed.** Roblox glass on a solid part looks almost like
plain paint (PR #61's test, [finding 1](testing/PR-061-gamepasses.md)), so
the windows rely on their tint: they read as dark blue panes in daylight,
and the Reflectance adds only a faint sky gradient. Brick, sandstone,
limestone, clay tiles and the terracotta square show their textures; the
tiled roofs sit on their walls and nothing floats.

**Drawing the island without Studio:**

```sh
lune run tools/island-render/export /tmp/island.json
lune run tools/layout-render/export /tmp/starter.json
THREE_DIR=<three@0.170 build folder> node tools/island-render/render.mjs /tmp/island.json /tmp/starter.json <out folder> spawn,back,plaza,tower,mouth,street,aerial,overview
```

`ISLAND_DICE=<n>` throws other dice (for the spread of part counts).
`FONTS_DIR=<folder with Oswald.ttf>` draws the signs in their own letters.

## 12. The signs' letters (2026-12-27)

Part of the new look and PROPOSED with it (D-104,
[docs/14-UI-STYLE.md](14-UI-STYLE.md)). Every sign of the town (shops,
streets, the statue's plaque, "NOW SHOWING" on the billboards) is written in
Oswald (`Shared/Fonts`), like the signs in a cinema and over the menus. A film
keeps its own lettering.

**CINE on the tower** is four labels a side now, one for each letter: 9 studs
tall instead of 7, closer together, and all of them under the lit crown, which
covered half of the C. No parts added, 12 more labels.

![The plaza's tower before and after, drawn with tools/island-render](img/town-tower-cine.jpg)
