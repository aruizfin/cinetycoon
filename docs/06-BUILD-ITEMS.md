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

## 2. Rules for every model

| Rule | Why |
| --- | --- |
| **Pivot** at the middle of the footprint, **on the floor** (the bottom of the model) | The code moves the model by its pivot onto the grid. Set it with the Pivot tool, or set the Model's `WorldPivot` |
| **Front faces -Z** (the pivot's look direction) | Seats face their front, counters serve from their front, a screen's picture is its front. The code turns items in quarter turns from there |
| Fits inside its **footprint** (table below; 1 cell = 2 studs) | The grid keeps exactly that space. A model that pokes out overlaps the next item |
| No part named `Hitbox` | The code adds an invisible `Hitbox` the size of the footprint, so taps always hit the item, never thin legs |
| Anchored, collisions and collision groups: leave them | The code anchors every part, turns touch events off and sets the collision group |
| Textures at most 1024 px; keep decor under about 2,000 triangles | Phones (D-008) |

**Counters** (`ticket_booth`, `snack_bar`): one part named **`Counter`**,
about waist high, at the front. The sale prompt appears on it and the code
tags it. Leave the cells in front of a counter open in your art: the line
stands there (2 cells wide, 10 deep, kept clear by the rules).

**Seats** (`seat`, `seat_row`): the top of each cushion at **1.5 studs**
above the floor (`settings.seatTop`), centred on the seat spots below. A
seated guest's hips go there, facing the front.

**Screen**: one part named **`Screen`**, the picture, on the front face, at
least 12 studs tall. Each client draws the show on it (the film's title card,
the countdown and the seats to clean; `ShowController`, D-028), so leave its
front face plain.

## 3. The items

| Id | Name | Tab | Price | Footprint (cells) | Studs | Height (studs) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `ticket_booth` | Ticket Booth | Counters | Free, exactly 1 | 4 x 2 | 8 x 4 | 7 | Counter; move it, never sell it |
| `snack_bar` | Snack Bar | Counters | Free, exactly 1 | 4 x 2 | 8 x 4 | 7 | Counter; move it, never sell it |
| `seat` | Seat | Seating | $50 | 2 x 2 | 4 x 4 | 3 | One seat at the middle |
| `seat_row` | Row of 4 Seats | Seating | $200 | 8 x 2 | 16 x 4 | 3 | Seats at x = -6, -2, 2, 6 studs from the middle |
| `screen` | Cinema Screen | Screens | 1st free, then $2,500, $12,000, $40,000 | 20 x 1 | 40 x 2 | 14 | Up to 4; each shows the film to 24 seats; the 2nd, 3rd and 4th need 6, 10 and 14 land tiles (D-022). Sell any but the last one (half back); the last one can only be moved |
| `wall` | Wall | Walls | $15 | 4 x 1 | 8 x 2 | 10 | |
| `doorway` | Doorway | Walls | $30 | 4 x 1 | 8 x 2 | 10 | Guests walk down the middle of its 2 open cells. Keep the posts at the very ends, at most 1 stud thick, so the opening is 6 studs wide (guests are up to 4.7 studs across with their arms), and at least 8 studs tall so the Legendary fits |
| `window_wall` | Window Wall | Walls | $25 | 4 x 1 | 8 x 2 | 10 | |
| `carpet_red` | Red Carpet | Floors | $5 | 2 x 2 | 4 x 4 | 0.1 | A floor tile: other items stand on it |
| `carpet_blue` | Blue Carpet | Floors | $5 | 2 x 2 | 4 x 4 | 0.1 | A floor tile |
| `plant` | Plant | Decor | $20 | 1 x 1 | 2 x 2 | 4 | |
| `poster` | Film Poster | Decor | $25 | 1 x 1 | 2 x 2 | 5 | Fictional films only (D-002) |
| `bin` | Bin | Decor | $10 | 1 x 1 | 2 x 2 | 2 | |
| `lamp` | Lamp | Decor | $35 | 1 x 1 | 2 x 2 | 8 | |

Selling gives back half the price. Prices and limits are tuned in
`BuildCatalog.luau` only (the economy plan, [ECONOMY.md](ECONOMY.md), says
why they are what they are).

## 4. Adding a new item

A new item is one entry in `BuildCatalog.items` (id, name, tab, price,
footprint, height, and `seats` or `counterTag` if it has them), then its art
as above. The unit tests check every entry (`tests/BuildGrid.spec.luau`), so
CI tells you if a size or a seat is impossible. Catalog card pictures go in
the item's `icon` field (`rbxassetid://...`) once the UI PR uses them.
