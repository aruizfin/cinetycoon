# Build items: the art contract

Everything players place in build mode (D-016, D-027) is listed in
[`src/shared/BuildCatalog.luau`](../src/shared/BuildCatalog.luau): its
name, tab, price, limits and size on the grid. Until an item has art, the
code builds a simple grey model from parts, so every item works from day
one. This page is how to replace those grey models with real art.

## 1. How the code finds the art

1. Make a **Model** and name it exactly like the item's id (`seat_row`, not
   "Row of 4 Seats").
2. Put it in **ReplicatedStorage > BuildItems** (a Folder; create it once).
3. Press Play and place the item. Your model replaces the grey one, for new
   placements and for every saved cinema the next time it loads.

If something is wrong with the model (for example a counter without a part
named `Counter`), the Output says so and the grey model is used instead.

Build mode's ghost is the same model, tinted green or red
(D-031 slice 2), so players see your art before they place it. The ghost
leaves out lights, sounds, effects, prompts and scripts, and nothing
collides with it.

## 2. Rules for every model

| Rule | Why |
| --- | --- |
| **Pivot** at the middle of the footprint, **on the floor** (the bottom of the model) | The code moves the model by its pivot onto the grid. Set it with the Pivot tool, or set the Model's `WorldPivot` |
| **Front faces -Z** (the pivot's look direction) | Seats face their front, counters serve from their front, a screen's picture is its front. The code turns items in quarter turns from there |
| Fits inside its **footprint** (table below; 1 cell = 2 studs) | The grid keeps exactly that space. A model that pokes out overlaps the next item |
| No part named `Hitbox` | The code adds an invisible `Hitbox` the size of the footprint, so taps always hit the item, never thin legs |
| Anchored, collisions and collision groups: leave them | The code anchors every part, turns touch events off and sets the collision group |
| Textures at most 1024 px; keep decor under about 2,000 triangles | Phones (D-008) |
| Parts that take **paint** carry the attribute **`Paint = true`** (a Boolean attribute) and are plain Parts or MeshParts **without** a `TextureID` or a `SurfaceAppearance` | Players paint items with 16 colours and 9 materials (D-030). A texture hides the colour |

**Counters** (`ticket_booth`, `snack_bar`): one part named **`Counter`**,
about waist high, at the front. The sale prompt appears on it and the code
tags it. Leave the cells in front of a counter open in your art: the line
stands there (2 cells wide, 10 deep, kept clear by the rules).

**Counter styles** (D-043, docs/21 section 4): a style (`styleOf` names its
base: `ticket_retro` is a style of `ticket_booth`) is the same 4 x 2 cells
with the same line, staff and prompt. Keep its `Counter` part exactly where
the base has it (8 x 3.5 x 4 studs, top 3.5 studs up), because the cashier
stands behind it and the snack machines sit on its top (from x = 1.2 to
x = -3, 0.9 studs towards the back). A snack style also keeps the
**`PopcornMachine`** part (1.6 x 1.8 x 1.6 at x = 2.6, y = 4.4, z = 0.9).
Roofs, signs and trim are free.

**Seats** (the 14 items in the Seating tab): the top of each cushion at
**1.5 studs** above the floor (`settings.seatTop`), centred on the seat
spots in the table below. A seated guest's hips go there, facing the front.
Guests walk up from **behind**: keep 2.5 studs behind each seat spot free of
art that blocks, or they clip through it (the unit tests check that the
spot lies outside the item's footprint).

**Doorways** (`doorway`, `doorway_wide`, `curtain_doorway`): guests walk
down the middle of the open cells (2 or 4). Keep the posts at the very
ends, at most 1 stud thick, so the opening is at least 6 studs wide (guests
are up to 4.7 studs across with their arms), and at least 8 studs tall so
the Legendary fits. A curtain doorway's curtains hug the posts.

**Walls under a floor** (D-037, docs/16-FLOORS.md slice F3): the 12
full-height wall pieces (Wall, Short Wall, Panel Wall, Pillar, Round
Column, the five doorways, Window Wall, Glass Wall: `toCeiling` in the
catalog) are drawn up to a floor
bought over them, 14 studs tall (15.8 in the basement). The code does that
for the walls it builds from parts, which are their final art (D-030); art
placed in `ReplicatedStorage > BuildItems` keeps its own height and would
leave a gap under the ceiling, so leave these items to the code.

**Paint** (D-030): mark the parts that make the item's look (cushions,
backs, wall panels, frames, a floor's top, a pot) with `Paint = true`. Leave
glass, neon, a screen's picture, legs, posts and small trim unmarked: they
stay as drawn. When the model is built the code records each marked part's
own colour and material, so **Original** always goes back to your art. A
model with no marked part simply can't be painted.

**Screen**: one part named **`Screen`**, the picture, on the front face, at
least 12 studs tall. Each client draws the show on it (the countdown, the
film itself with a strip of facts under it, and the seats to clean;
`ShowController`, D-028 and D-033), so leave its front face plain.

**Projector** (D-033): parts named **`Lens`** (at the front, about 7 studs
up so the light passes over seated guests), **`Reel1`** and **`Reel2`** (the
reels, round faces to the sides: a Roblox cylinder lying along X), and
**`Reel1Spoke`** and **`Reel2Spoke`** (a bar across each reel; each client
turns it about its reel's X axis during a film). The lens glows and the beam
starts at its front during a film (`ProjectorController`), so keep the space
in front of it open. The stand and the housing take paint; the lens and the
reels stay.

## 3. The items

| Id | Name | Tab | Price | Footprint (cells) | Studs | Height (studs) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `ticket_booth` | Ticket Booth | Counters | Free, exactly 1 | 4 x 2 | 8 x 4 | 7 | Counter; move it, never sell it. Counter and roof take paint. Exactly one of it or its styles |
| `ticket_retro` | Retro Kiosk | Counters | $750 | 4 x 2 | 8 x 4 | 8.6 | Style of the Ticket Booth (D-043): rounded roof, chrome trim, round window. Swaps in place |
| `ticket_glass` | Glass Booth | Counters | $2,500 | 4 x 2 | 8 x 4 | 8.6 | Style of the Ticket Booth: glass front in a brass frame, BOX OFFICE sign |
| `snack_bar` | Snack Bar | Counters | Free, exactly 1 | 4 x 2 | 8 x 4 | 7 | Counter; move it, never sell it. Counter and roof take paint. Exactly one of it or its styles |
| `snack_candy` | Candy Stand | Counters | $750 | 4 x 2 | 8 x 4 | 8 | Style of the Snack Bar: striped awning, candy jars |
| `snack_diner` | Diner Counter | Counters | $2,500 | 4 x 2 | 8 x 4 | 7.6 | Style of the Snack Bar: chrome and red stripes |
| `seat` | Seat | Seating | $50 | 2 x 2 | 4 x 4 | 3 | One seat at the middle |
| `seat_pair` | Row of 2 Seats | Seating | $100 | 4 x 2 | 8 x 4 | 3 | Seats at x = -2, 2 |
| `seat_row` | Row of 4 Seats | Seating | $200 | 8 x 2 | 16 x 4 | 3 | Seats at x = -6, -2, 2, 6 studs from the middle |
| `seat_row_6` | Row of 6 Seats | Seating | $300 | 12 x 2 | 24 x 4 | 3 | Seats at x = -10, -6, -2, 2, 6, 10 |
| `seat_row_8` | Row of 8 Seats | Seating | $400 | 16 x 2 | 32 x 4 | 3 | Seats at x = -14 to 14, 4 apart (D-043) |
| `seat_classic` | Classic Seat | Seating | $50 | 2 x 2 | 4 x 4 | 4 | Velvet, wooden arms, a rounded crest on the back |
| `seat_classic_row` | Classic Row | Seating | $200 | 8 x 2 | 16 x 4 | 4 | 4 classic seats at x = -6, -2, 2, 6 |
| `seat_stadium` | Stadium Seat | Seating | $50 | 2 x 2 | 4 x 4 | 4.5 | Tall back, headrest, cup holders |
| `seat_stadium_row` | Stadium Row | Seating | $200 | 8 x 2 | 16 x 4 | 4.5 | 4 stadium seats at x = -6, -2, 2, 6 |
| `loveseat` | Love Seat | Seating | $100 | 4 x 2 | 8 x 4 | 3.2 | Two seats at x = -2, 2, one cushion, no arm between |
| `sofa` | Cinema Sofa | Seating | $150 | 6 x 2 | 12 x 4 | 3.4 | Seats at x = -4, 0, 4 |
| `recliner` | Recliner | Seating | $50 | 2 x 3 | 4 x 6 | 4 | One seat at z = 1 (towards the back: the footrest is in front) |
| `love_pod` | Love Pod | Seating | $100 | 4 x 3 | 8 x 6 | 6 | Two seats at x = -2, 2, z = 1, in a shell with a hood (D-043) |
| `beanbag` | Beanbag | Seating | $50 | 2 x 2 | 4 x 4 | 2.6 | One seat at the middle |
| `screen` | Cinema Screen | Screens | 1st free, then $2,500, $12,000, $40,000 | 20 x 1 | 40 x 2 | 14 | Up to 4; each shows the film to 24 seats; the 2nd, 3rd and 4th need 6, 10 and 14 land tiles (D-022). Sell any but the last one (half back); the last one can only be moved. **Can't be painted** |
| `speaker` | Speaker Tower | Screens | $120 | 2 x 1 | 4 x 2 | 8 | Looks only (D-043); the cabinet takes paint |
| `projector` | Projector | Screens | $150 | 2 x 2 | 4 x 4 | 11 | Up to 4. Looks only: lights the screen it faces during its film (D-033; see Projector above). One comes with the starter cinema |
| `wall` | Wall | Walls | $15 | 4 x 1 | 8 x 2 | 10 | |
| `wall_short` | Short Wall | Walls | $8 | 2 x 1 | 4 x 2 | 10 | Fills the gaps a 4-cell wall can't |
| `wall_half` | Half Wall | Walls | $10 | 4 x 1 | 8 x 2 | 4 | Players see over it |
| `wall_panel` | Panel Wall | Walls | $25 | 4 x 1 | 8 x 2 | 10 | Wood panels under a rail (D-043); swaps with the Wall like a door |
| `pillar` | Pillar | Walls | $10 | 1 x 1 | 2 x 2 | 10 | |
| `column_round` | Round Column | Walls | $30 | 1 x 1 | 2 x 2 | 10 | Round, with a gold foot and cap (D-043) |
| `doorway` | Doorway | Walls | $30 | 4 x 1 | 8 x 2 | 10 | 2 open cells (see Doorways above) |
| `doorway_wide` | Wide Doorway | Walls | $45 | 6 x 1 | 12 x 2 | 10 | 4 open cells |
| `curtain_doorway` | Curtain Door | Walls | $50 | 6 x 1 | 12 x 2 | 10 | 4 open cells; curtains tied back at the posts |
| `door_exit` | Exit Door | Walls | $40 | 4 x 1 | 8 x 2 | 10 | 2 open cells and a lit EXIT sign on both faces (D-043) |
| `door_sliding` | Sliding Doors | Walls | $80 | 6 x 1 | 12 x 2 | 10 | 4 open cells; the glass doors stand slid open in front of the posts |
| `window_wall` | Window Wall | Walls | $25 | 4 x 1 | 8 x 2 | 10 | The glass stays as drawn |
| `glass_wall` | Glass Wall | Walls | $30 | 4 x 1 | 8 x 2 | 10 | Glass from floor to top; the frame takes paint |
| `rope_barrier` | Velvet Rope | Walls | $20 | 4 x 1 | 8 x 2 | 3 | Posts and a sagging rope; it blocks like a wall |
| `railing_glass` | Glass Railing | Walls | $35 | 4 x 1 | 8 x 2 | 3.6 | Waist-high glass under a brass rail, for balconies (D-043); it blocks like a wall |
| `railing_brass` | Brass Railing | Walls | $30 | 4 x 1 | 8 x 2 | 3.6 | Brass posts and two rails, for balconies |
| `stairs` | Stairs | Walls | $250 | 3 x 8 | 6 x 16 | 16 | Up to 8. Climbs from its back to its front (-Z), onto the floor above (docs/16-FLOORS.md). Players and guests walk on one smooth ramp part marked **`Walkable = true`** (a Boolean attribute: it keeps the default collision group, so guests stand on it); the steps are looks only, with collisions off. Its top face runs from the floor at the back edge to 16 studs up at the front edge. A brass rail runs 3 studs over that line on each side, on three posts that don't collide; an unseen guard in the rail's line, from the floor to 8 studs over the top, keeps players on the stairs (guests pass through it) |
| `carpet` | Carpet | Floors | $5 | 2 x 2 | 4 x 4 | 0.1 | A floor tile: other items stand on it. Red, any colour with paint |
| `runner_red` | Red Runner | Floors | $25 | 2 x 4 | 4 x 8 | 0.1 | A carpet runner with brass edges (D-043) |
| `floor_wood` | Wood Floor | Floors | $5 | 2 x 2 | 4 x 4 | 0.1 | A floor tile |
| `floor_tiles` | Tile Floor | Floors | $5 | 2 x 2 | 4 x 4 | 0.1 | A floor tile |
| `carpet_big` | Big Carpet | Floors | $80 | 8 x 8 | 16 x 16 | 0.1 | 16 small tiles in one ($5 a square, 200-item cap) |
| `floor_wood_big` | Big Wood Floor | Floors | $80 | 8 x 8 | 16 x 16 | 0.1 | |
| `floor_tiles_big` | Big Tile Floor | Floors | $80 | 8 x 8 | 16 x 16 | 0.1 | |
| `floor_marble` | Marble Floor | Floors | $8 | 2 x 2 | 4 x 4 | 0.1 | A floor tile (D-043) |
| `floor_marble_big` | Big Marble | Floors | $128 | 8 x 8 | 16 x 16 | 0.1 | 16 marble tiles in one |
| `plant` | Plant | Decor | $20 | 1 x 1 | 2 x 2 | 4 | The pot takes paint |
| `palm` | Palm Plant | Decor | $40 | 1 x 1 | 2 x 2 | 6.5 | A small palm in a pot (D-043) |
| `poster` | Film Poster | Decor | $25 | 1 x 1 | 2 x 2 | 5 | Fictional films only (D-002); the frame takes paint |
| `bin` | Bin | Decor | $10 | 1 x 1 | 2 x 2 | 2 | |
| `lamp` | Lamp | Lights | $35 | 1 x 1 | 2 x 2 | 8 | In the Lights tab since D-043 |
| `marquee_post` | Marquee Post | Lights | $80 | 1 x 1 | 2 x 2 | 7 | A post lined with bulbs (D-043). Lights use neon parts and at most one light each |
| `spotlight` | Spotlight | Lights | $250 | 2 x 2 | 4 x 4 | 5 | A searchlight aimed up and forward |
| `string_lights` | String Lights | Lights | $60 | 4 x 1 | 8 x 2 | 7 | Bulbs on a wire between two posts |
| `wall_sconce` | Wall Sconce | Lights | $45 | 1 x 1 | 2 x 2 | 7 | A candle lamp on a plate; stands against a wall |
| `now_showing` | Now Showing | Decor | $60 | 2 x 1 | 4 x 2 | 6 | The board takes paint, the lights stay |
| `giant_popcorn` | Giant Popcorn | Decor | $75 | 2 x 2 | 4 x 4 | 6 | The bucket takes paint |
| `cafe_table` | Cafe Table | Decor | $60 | 2 x 2 | 4 x 4 | 3.4 | A round table and two chairs; looks only (D-043) |
| `coffee_table` | Coffee Table | Decor | $45 | 4 x 2 | 8 x 4 | 2.5 | A low table for a lounge |
| `side_table` | Side Table | Decor | $25 | 1 x 1 | 2 x 2 | 3.2 | A small round table with a drink |
| `film_reel` | Film Reel | Decor | $150 | 2 x 1 | 4 x 2 | 4.8 | A big reel on a stand |
| `wet_floor` | Wet Floor Sign | Decor | $15 | 1 x 1 | 2 x 2 | 2.4 | A yellow folding sign |

Selling gives back half the price. Prices and limits are tuned in
`BuildCatalog.luau` only (the economy plan, [ECONOMY.md](ECONOMY.md), says
why they are what they are).

## 4. Adding a new item

A new item is one entry in `BuildCatalog.items` (id, name, tab, price,
footprint, height, and `seats`, `walkway` or `counterTag` if it has them;
`paintable = false` if nothing on it should take paint), then its art as
above, and the nearest icon in `IconAtlas` until its card picture is up.
The unit tests check every entry (`tests/BuildGrid.spec.luau`), so CI tells
you if a size, a seat or a doorway is impossible. Its card picture is drawn
from its model by `tools/catalog-render` ([art/cards](../art/cards/README.md),
D-043): the tests fail until the item has one. A style of another item
(`styleOf`, D-043) copies its base's size, rules and parts the code needs.

**A new item, colour or finish needs a new save version** in the same PR
(`ProfileSchema.CURRENT_VERSION` plus a migration that changes nothing).
While Roblox updates servers, old and new ones run side by side: an old
server drops an item id it doesn't know when it loads a save, and the drop
is saved. With the version bumped, an old server refuses the newer save
instead (the player rejoins a new server) and nothing is lost. [Release]: a
catalog version check can replace the bump. Removing or renaming an id
needs a migration, like v4's `carpet_red`/`carpet_blue` to `carpet`.
