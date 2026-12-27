# Build catalog and paint

**Status: DECIDED (D-030), 2026-12-05.** Andres asked on 2026-12-05 for
"a really good building mode with many types of seats and walls and
colors, like Restaurant Tycoon". This plan answers that, and he picked
"Paint + 33 items in MVP" on its decision card. Slices 1 to 3 (section 5)
are built on the branch `claude/project-thread-eqk21w`; its Studio test log
and score come with its PR (D-026).

> **Next:** the catalog keeps growing in waves of about 30 items (D-043,
> [21-CATALOG-EXPANSION.md](21-CATALOG-EXPANSION.md)): wave 1 brings it to 65
> items, with a Lights tab, chips, counter styles and a picture on every
> card.

> **This changes earlier plans.** The Game Vision (section 4, "Not in the
> MVP: ... paint and materials"), D-017 ("about 20 items ... paint ...
> [Release]") and the UI plan (05-UI.md section 2, "paint ... [Release]")
> all keep paint out of the MVP. This plan moves **paint into the MVP** and
> grows the MVP catalog from **14 to 33 items**. D-017 was still PROPOSED,
> so nothing decided was undone; the Vision's MVP list, D-017 and the UI
> plan now point here.

## 1. What Restaurant Tycoon 3 does

From the RT3 wiki's [Build Mode](https://rt3.fandom.com/wiki/Build_Mode)
page and guides (December 2026):

| RT3 | How big | What we take from it |
| --- | --- | --- |
| Chairs | 38 kinds, $50 to $1,950 | Many seat looks; fancy seats cost more [Release] |
| Tables | 40 kinds | Cinemas have no tables: our counterpart is seats and screens |
| Walls, doors, windows | Basic Wall $4, Custom Height Wall $5, Glass Panel Wall $200; 28 doors, 24 windows | Wall pieces in a few shapes, made different by **paint** |
| Floors | 12 kinds, each "further customised by painting, and changing the material" | Floors by material, in two sizes |
| **Paint** tool | "Changes the color and material of most placeable objects" | The heart of this plan [MVP] |
| Pick, Store, Grid, Dig tools | Copy an item, put it away, finer grid, terrain | Pick (copy) [MVP] slice 2 (D-031); Store [Release]; finer grid [Post-release]; no terrain |
| Atmosphere | Decor raises the restaurant's rating, which brings more customers | The reason decor matters for money [Release] |

**The lesson:** RT3's variety is catalog size **times** paint. A team of
two or three cannot make 150 art models, but paint multiplies a small
catalog: 16 colours x 9 materials is 144 looks for every wall, floor, seat
and counter.

## 2. The plan at a glance

| Piece | Tag | Why | Cost |
| --- | --- | --- | --- |
| **Paint**: 16 colours and 9 materials, free, on almost every item | [MVP] | The cheapest way to "many walls and colors"; RT3's core tool | Biggest code piece (a tab, a save field); no art |
| New items come in the paint you last used on that kind | [MVP] | Building a blue room is not 40 repaints | Small |
| **19 new items**: 6 seat kinds, 7 wall pieces, 4 floors, 2 decor (33 in all) | [MVP] | "Many types of seats and walls" | Code only: every one is built from parts |
| Card pictures for all 33 items | [MVP] | Already planned (05-UI.md 5.4) | Team: about 1 to 2 hours of screenshots, Andres uploads |
| **Atmosphere**: decor and paint raise a cinema rating that brings more guests | [Release] | Makes building pay, not only look good (RT3) | Economy change: needs the simulation re-run |
| **Comfort seats**: recliners and sofas cost more and guests tip after the film | [Release] | Gives the fancy seats a reason (RT3's $1,950 chairs) | Economy change, with Atmosphere |
| Store (inventory), paint all of one kind, a second paint slot (trim) | [Release] | RT3's quality-of-life tools | Each a small slice. Drag a line or a block of floor moved into the MVP (slice 1) and Pick (copy) into slice 2 with D-031 ([10-EASIER-BUILDING.md](10-EASIER-BUILDING.md)) |
| Big Screen (shows to 36 seats, needs more land), more decor (arcade, film standee, spotlight), items unlocked by cinema level | [Release] | Long-term goals | Economy and art |
| Premium finishes gamepass (Neon, Gold, Chrome, Galaxy) | [Post-release] | Looks-only money maker, never pay-to-win | Small code, needs D-005 |
| Themed sets (retro, sci-fi, spooky) as events; balconies and stairs; finer grid; share or visit layouts | [Post-release] | Content for updates | Big |

**Honest scope notes.**

1. **We are not copying RT3's 38 chairs.** Each Blender model costs the
   team 1 to 3 hours, and a phone game pays for every one in memory. 33 items
   with paint gives most of the variety; Blender art goes only to the hero
   items (counters, screen, seats) after the MVP playtest.
2. **Seats are looks-only in the MVP.** Every seat costs $50 a seat and
   brings guests the same way (D-021, D-022), so the economy plan stays true.
   That is fine for the MVP (looks are why players build), but the fancy
   seats only start to *matter* with Atmosphere and Comfort [Release].
3. **Walls and floors built from parts are final art**, not a placeholder:
   with Roblox materials (brick, wood, marble, tiles...) they look like RT3's.
   Seats and decor built from parts are good enough to test and to launch; a
   Blender pass can replace them one at a time (06-BUILD-ITEMS.md).
4. **Floors need big tiles.** A cinema holds at most 200 items; 2 x 2-cell
   tiles would need 256 just to carpet the start land. Each floor comes in a
   big 8 x 8-cell size (16 x 16 studs) too.
5. **New items and old servers.** An old server drops items it does not
   know when it loads a save. This change upgrades the save to v4, so old
   servers refuse it instead. Every later content update that adds items
   must bump the save version too (06-BUILD-ITEMS.md section 4) until a
   catalog version check exists [Release].

## 3. The MVP catalog: 33 items

Prices follow the economy plan: seats $50 a seat (D-022), everything else
cheap decor. New items are **bold**. Sizes are grid cells (2 studs each),
width x depth.

### Seating (8, was 2)

| Id | Name | Cells | Seats | Price | Looks |
| --- | --- | --- | --- | --- | --- |
| `seat` | Seat | 2 x 2 | 1 | $50 | |
| **`seat_pair`** | Row of 2 Seats | 4 x 2 | 2 | $100 | |
| `seat_row` | Row of 4 Seats | 8 x 2 | 4 | $200 | |
| **`seat_row_6`** | Row of 6 Seats | 12 x 2 | 6 | $300 | Four rows fill a screen's 24 seats |
| **`loveseat`** | Love Seat | 4 x 2 | 2 | $100 | One wide cushion for two, arms at the ends |
| **`sofa`** | Cinema Sofa | 6 x 2 | 3 | $150 | Deep lounge sofa |
| **`recliner`** | Recliner | 2 x 3 | 1 | $50 | Leans back, footrest in front: takes more room |
| **`beanbag`** | Beanbag | 2 x 2 | 1 | $50 | Round and squashy, for a kids' corner |

### Walls (10, was 3)

| Id | Name | Cells | Price | Notes |
| --- | --- | --- | --- | --- |
| `wall` | Wall | 4 x 1 | $15 | 10 studs tall |
| **`wall_short`** | Short Wall | 2 x 1 | $8 | Fills the gaps |
| **`wall_half`** | Half Wall | 4 x 1 | $10 | 4 studs tall: you see over it, guests walk round |
| **`pillar`** | Pillar | 1 x 1 | $10 | Closes a corner where two walls meet |
| `doorway` | Doorway | 4 x 1 | $30 | Guests walk through its 2 middle cells |
| **`doorway_wide`** | Wide Doorway | 6 x 1 | $45 | 10-stud opening, 4 cells to walk through |
| **`curtain_doorway`** | Curtain Door | 6 x 1 | $50 | Velvet curtains tied back: the door to a screen room |
| `window_wall` | Window Wall | 4 x 1 | $25 | |
| **`glass_wall`** | Glass Wall | 4 x 1 | $30 | Full-height glass in a thin frame |
| **`rope_barrier`** | Velvet Rope | 4 x 1 | $20 | Brass posts and a rope; guests walk round it |

### Floors (6, was 2)

| Id | Name | Cells | Price | Material |
| --- | --- | --- | --- | --- |
| `carpet` | Carpet | 2 x 2 | $5 | Was Red Carpet and Blue Carpet (save v4 turns them into this, the blue one painted Royal Blue) |
| **`floor_wood`** | Wood Floor | 2 x 2 | $5 | Wood planks |
| **`floor_tiles`** | Tile Floor | 2 x 2 | $5 | Ceramic tiles |
| **`carpet_big`** | Big Carpet | 8 x 8 | $80 | Same price per square as the small one |
| **`floor_wood_big`** | Big Wood Floor | 8 x 8 | $80 | |
| **`floor_tiles_big`** | Big Tile Floor | 8 x 8 | $80 | |

### Decor (6, was 4), Counters (2) and Screens (1)

| Id | Name | Cells | Price | Notes |
| --- | --- | --- | --- | --- |
| `plant`, `poster`, `bin`, `lamp` | | 1 x 1 | $20, $25, $10, $35 | As before |
| **`now_showing`** | Now Showing | 2 x 1 | $60 | A lit marquee board |
| **`giant_popcorn`** | Giant Popcorn | 2 x 2 | $75 | A striped bucket taller than a guest |
| `ticket_booth`, `snack_bar`, `screen` | | | | Unchanged; the counters can be painted, the screen can't |

D-033 (DECIDED 2026-12-06, [12-PROJECTOR-AND-FILMS.md](12-PROJECTOR-AND-FILMS.md))
adds a 34th item to the Screens tab: the **Projector** (`projector`, 2 x 2
cells, $150, up to 4, looks only), and one to the starter cinema.

D-056 (PROPOSED, [25-STARTER-CINEMA.md](25-STARTER-CINEMA.md)) furnishes the
starter cinema with catalog pieces (57 then, 72 since D-102's new layout,
[40-BOOTHS-AND-FIRST-CINEMA.md](40-BOOTHS-AND-FIRST-CINEMA.md)). Every starter piece is a gift: it
sells for $0 and is worth $0 in a swap (save v14, `gift` on layout entries).

## 4. Paint [MVP]

### What the player does

1. In build mode, tap the **Paint** tab (the last tab). The catalog shows
   two rows: **colours** (16 swatches) and **materials** (Smooth, Plaster,
   Brick, Wood, Marble, Concrete, Tiles, Carpet, Leather). Each row starts
   with **Original**, the item's own look. After the free materials come
   Star Paint's four (D-059, [26-GAMEPASSES.md](26-GAMEPASSES.md)): Foil,
   Neon, Glass and Hologram, with a sparkle, locked without that gamepass.
2. Pick a colour, a material, or both. Tapping the picked one again unpicks
   it: that part of the item stays as it is (pick only Brick to make walls
   brick and keep their colours).
3. Tap the things to paint. Each one turns to the new look on your screen
   at once, with a gold outline. Tap it again to leave it out. Upstairs,
   tap the floor itself to paint it (D-044, [Release]): the room walled all
   round on that floor, or else the floor laid there in one go.
4. Press **APPLY**: the server paints them all. **BACK** leaves the tab and
   everything goes back to how it was. Nothing changes the world without
   APPLY (05-UI.md section 1, RT3 v0.0.89: "players painted objects by
   accident").
5. With something selected (gold outline), tapping the Paint tab starts with
   it already picked.
6. New items come in the paint you last used on that kind of item (or, in a
   new session, the paint of the newest one of that kind in your cinema).
   Its catalog card shows a dot in that colour.

Paint is **free**, so trying looks costs nothing; items are the cash sink.

### The rules (server-authoritative)

* Each placed item saves an optional `color` and `finish` (ids from
  `BuildCatalog.colors` and `BuildCatalog.finishes`); none means Original.
* `RequestPaint(requestId, placedIds, color, finish)`: `color` and `finish`
  are each `""` (keep), `"original"`, or an id. The server checks the rate,
  your plot and save, every id (at most the item cap, each one yours), that
  the item can be painted, and the ids, then paints and answers on
  `BuildResult`. Items it can't paint are skipped; none at all is `Invalid`.
* `RequestPlace` takes the new item's `color` and `finish` too; ids the
  server doesn't know are dropped (the item comes in its own look).
* Floor laid upstairs (D-044, [Release]): `RequestPaint` takes a fifth
  argument, `floors`, five whole numbers per rectangle (level, x0, z0, x1,
  z1; at most `FloorAreas.PAINT_RECTS` 64, levels 1 to the top), and
  `placedIds` may then be empty. The server paints the laid cells there
  (`FloorAreas.repaint`: the brush applies to each area's own paint, the
  rest of an area keeps its look) and leaves bare cells alone. Paint goes
  on as a thin layer on the slab (0.04 studs, walked through), so the
  ceiling under it keeps the slab's colour. What one request paints, items
  and floor, is one UNDO.
* Paint never changes where guests walk, lines or seats, so painting never
  re-runs those.

### The art contract

Parts that take paint carry the attribute **`Paint = true`** (the greybox
builders mark them; an artist marks them in a model). The server records each
one's own colour and material when it builds the model, so Original always
goes back to the art. Glass, neon, the screen's picture, legs and posts stay
as drawn. A MeshPart with a `TextureID` or a `SurfaceAppearance` shows no
colour: paint parts must be plain parts or untextured MeshParts.

## 5. Build order

| Slice | What | Test |
| --- | --- | --- |
| 1 | Catalog data (33 items, colours, materials), the part-built models, save v4 | Unit tests: every item fits, seats are reachable from behind, the v3 to v4 migration |
| 2 | Paint on the server: `RequestPaint`, paint on place, attributes on each model | Unit tests for the paint rules (`Logic/BuildPaint`) |
| 3 | Paint on the client: the Paint tab, preview, APPLY, the last-used paint, the card dot | Studio test |
| 4 | Card pictures (33 screenshots) | Andres uploads |

**Expected score: 8/10** for "how much this makes the game good and
popular": building is the core of the game (D-016) and paint plus 33 items
is the step from "a test build" to "my cinema looks like mine". Not higher
until the fancy items pay off in money (Atmosphere, [Release]) and the
cards have pictures.

## 6. Decision

> DECISION (D-030, DECIDED 2026-12-05 by Andres): Paint (16 colours x 9
> materials, free, on almost every item) is [MVP], and the MVP catalog grows
> to 33 items: 8 seat kinds, 10 wall pieces, 6 floors, 6 decor. Seats stay
> $50 a seat and looks-only until Atmosphere and Comfort seats [Release].
