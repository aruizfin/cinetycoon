# Building a cinema plot

> **Build mode is here (D-016, D-027).** Players build the cinema: the
> counters, the screen, the seats, walls and decor are items they place in
> build mode, and every new player starts with the same starter cinema. A
> plot is now only the ground, the street around it, a sign and three
> markers. Do not build cinema interiors, counters or seats by hand. The art
> for the items players place is a separate job:
> [06-BUILD-ITEMS.md](06-BUILD-ITEMS.md).

Every player who joins a server owns one cinema plot, like the restaurants in
Restaurant Tycoon. Until you build real plots, the code builds a greybox
**city island** (D-034, [13-CITY-ISLAND-MAP.md](13-CITY-ISLAND-MAP.md)): 6
placeholder plots around a plaza, with roads, a town, a beach and the sea
(`Greybox` and `IslandGreybox`), so the game is always playable.

This page is the **contract** between the map and the code: name and tag
things as below and the code finds them. Nothing else about the building
matters to the code, so make the street and the outside look however you like.

## 1. How plots work

- Each server has 6 plots (`Config.PLOT_COUNT`). A joining player gets the
  first free one, and it frees up when they leave. A player who found the
  server full gets the next one that comes free.
- Each plot sits on its own **lot of 192 x 192 studs** facing the plaza
  (D-034). Today a plot is 128 x 128 studs at the middle of its lot's front
  edge; at [Release] plots grow to fill the lot (6 x 6 tiles). **Keep every
  lot empty** apart from the plot: no buildings, trees or props on it.
- A plot can face any direction. Every system (land, build mode, guests)
  works in the plot's own space, measured from `Base`. Plot 1 on the island
  is turned on purpose, so a solo test always checks a turned plot.
- The moment the place contains **one** Model tagged `Plot`, the greybox stops
  building placeholders. So build all 6 plots before you test with friends.
- **Set the server size to the number of plots**, or a 7th player gets no
  cinema until somebody leaves: Studio, **Home > Game Settings > Places**, the **⋯** next to the
  place, **Edit**, Max Players = **6**.
- Avatars are scaled into 5 to 6 studs (D-042) by the server as they spawn
  (`Plots`, `Config.AVATAR_HEIGHT_MIN`/`MAX`), so leave **File > Avatar
  Settings > Body > Scale** on its default: the server's rule stands in for
  it on every character.

## 2. The contract (what the code looks for)

| Thing | How the code finds it | Notes |
| --- | --- | --- |
| The plot | A **Model** in Workspace with the tag `Plot` | Optional number attribute `PlotIndex` (1 to 6) sets the order plots are given out |
| `Base` | A Part named `Base`, set as the plot Model's **PrimaryPart** | Flat, 128 x 128 studs (4 x 4 land tiles of 32), 0.2 thick, its bottom on the ground (y = 0 on the island), centred on the plot. Its **Front face points at the street** (on the island: at the plaza). Make it invisible with CanCollide off: the code lays the land tiles on top of it, and they are the ground. Build mode's grid (2-stud cells) is measured from it too |
| Sign (optional) | A Part named `Sign` with a SurfaceGui and a TextLabel inside, one per face if you like. Keep it off the land the plot may grow into: the greybox puts it on a pylon on the sidewalk at the lot's front corner | The code writes the cinema's name (its own, D-058, else "Andres's Cinema") or "Free plot" on every label in it |
| SignStars (optional) | A Part named `SignStars` directly inside the plot, on top of the sign, with a SurfaceGui and a TextLabel inside, one per face if you like. The greybox's is 13 x 2.8 x 1 studs, dark, with the SurfaceGui's LightInfluence at 0 | The code shows it with the cinema's stars ("⭐⭐⭐", D-082) and hides it (Transparency 1, SurfaceGuis off) while there are none |
| Markers | A Folder named `Markers` directly inside the plot | Holds the invisible marker parts below |
| `OwnerSpawn` | Marker | Where the owner appears. Its front face points where they look |
| `GuestEntrance` | Marker, on the floor, on the plot's front edge | Where the street's ways in were made to end. Since D-049 guests step in at the front-edge square in front of the way into the cinema the player built (`Build.doors`, [docs/22-BUILDING-PASS.md](22-BUILDING-PASS.md)); this marker is the fallback, the tie-break and the floor height for walking. The greybox puts it 30 studs left of the middle, 1 stud in from the street edge (build cell 17, 0) |
| `GuestExit` | Marker, on the floor, on the plot's front edge | Where the ways out were made to start. Guests leave by the front-edge square nearest the seats (D-049); this is the fallback and the tie-break. The greybox puts it 30 studs right of the middle (cell 47, 0) |
| `StreetIn` (optional) | A Folder in `Markers` with one Folder per way in (`Way1`, `Way2`, ...), each holding marker parts named `1`, `2`, ... in walking order | Guests fade in at a way's part `1` and walk its parts in straight lines, then to `GuestEntrance`. End each way on the sidewalk in front of the entrance. Keep everything solid off them (D-042, [docs/20-GUEST-ARRIVALS.md](20-GUEST-ARRIVALS.md)) |
| `StreetOut` (optional) | The same, for the ways out | Starts on the sidewalk in front of `GuestExit`; guests fade out at the last part. Without `StreetIn` and `StreetOut`, guests appear at the entrance and vanish at the exit |

Rules for every marker part: Anchored on, CanCollide off, CanQuery off,
CanTouch off, Transparency 1. Put `OwnerSpawn`, `GuestEntrance` and
`GuestExit` on the **start tiles** (below), the entrance and exit on their
street edge. The street ways' parts stand outside the plot, on the sidewalk
and the plaza. Nobody can build within one grid cell (2 studs) of the
spawn, so a player can never wall in their own spawn
(`BuildCatalog.settings.clearMarkers`). Until D-049 the entrance and exit
were kept clear too; now guests use the way in the player built, so the
front wall can go where the player likes.

**Gone with build mode:** the `TicketCounter` and `SnackCounter` parts and
the `TicketLine1...`, `SnackLine1...` and `Seat1...` markers. The counters
are build items now (tagged by the code), each line runs out from the front
of its counter, and the seats are wherever the player put them. If a plot
saved in your place still has an old tagged counter, the Output says so
(`[Build] ... is an old fixed counter`): delete it, or it sells tickets too.

**Start tiles.** Every player starts owning the middle 2 x 2 tiles on the
street side (seen from the street: the two middle columns, the front two
rows). Measured from the centre of `Base`, that is 32 studs left and right,
and from the front edge back to the centre line. The starter cinema
(`BuildCatalog.starter`) fits inside that area. The other 12 tiles are grass
that players buy one at a time.

Reserved names: the code creates a folder named `Guests`, a folder named
`Land` (the tiles, `Tile_1_1` to `Tile_4_4`, and their `ForSale` signs with a
`BuyPrompt`) and a folder named `Layout` (everything the player built, with
a prompt named `CounterPrompt` on each counter) inside each plot. Do not use
those names.

Guests walk around the things players build and through doorways: the
code finds their way on the build grid (`Logic/GuestPath.luau`). If a seat,
a line or the exit is walled off, guests walk through the wall rather than
get stuck, and the owner gets a message. Guests already walking turn and
go around anything built in their way. Building into a line shortens it:
the guests past its new end leave. Guests never bump into anything;
players do bump into walls.

## 3. Fastest way: start from the greybox island

1. In Studio, **Edit** mode (not Play), open **View > Command Bar** and run:

   ```lua
   require(game.ServerScriptService.Server.Systems.Greybox).buildIsland(workspace, false)
   ```

   It builds **Workspace > Map**: `Plots` (Plot1 to Plot6, tagged `Plot`,
   each with its `PlotIndex`, `Base`, `Sign` and `Markers`), and the scenery
   (`Island`, `Plaza`, `Roads`, `LotEdges`, `Town`, `Beach`). It also fills
   the beach and the sea with terrain if the place has no terrain yet.
2. Delete the template **Baseplate** (it covers the sea) and move the
   **SpawnLocation** onto the plaza, near the tower.
3. Save. From now on the place has plots tagged `Plot`, so the code stops
   building the greybox: what you see is what players get.
4. Make it beautiful: replace the town boxes with real buildings, add street
   furniture, light it. Keep the plots where they are, keep the three
   markers on the start tiles, and keep every lot empty (section 1).
5. Press Play: you should spawn at your own plot, with your name on the sign
   and the starter cinema in front of you.

**Terrain warning.** Terrain snaps to 4-stud blocks, and terrain grass grows
blades through thin parts. Keep terrain at least 2 studs under anything
players stand on (plots, roads, plaza) and use parts for flat ground there,
as the greybox does: its grass is one flat part at y = 0
([13-CITY-ISLAND-MAP.md](13-CITY-ISLAND-MAP.md), section 6).

Tags: select a part, then **Properties > Tags > +**, or use **View > Tag Editor**.

## 4. Guest outfits (Common guests, Decisions D-012 and D-062)

Common guests are Roblox avatars dressed from 26 free Roblox items (9 shirts,
7 pants, 10 hair), listed in `GuestOutfits` in
`src/shared/Config.luau`; each guest's mix comes from their number, and their
seated figure wears its colours ([docs/28-GUEST-OUTFITS.md](28-GUEST-OUTFITS.md)).
To add or swap an item:

1. Pick it in the Marketplace: made by Roblox, free and on sale; a classic
   shirt, classic pants or hair. No classic faces (they don't show on
   Roblox's default head now), no layered clothing (it costs triangles on
   phones), no brand names or famous characters (Decision D-011 applies to
   outfits too). Hair: under 2,000 triangles (Claude measures it in Studio).
2. The number in the item's web address is its asset ID
   (`roblox.com/catalog/123456789/...` means `123456789`).
3. Add it to the right list in `GuestOutfits` with its name and the colour
   a seated figure paints for it (shirts: sleeves `long` or not; pants: the
   `shoes` colour and `shorts`; hair: `long`, and `back` if the hair behind
   is another colour). Take the colour from a guest wearing it in Studio,
   not from the catalog picture (those come out about a third too dark on a
   figure). Keep 20 to 30 items in all; the tests check the lists.
   Or send the IDs to Claude.

## 5. What to report after building

Play, then check and report anything that fails:

- [ ] You spawn on your own plot, facing the cinema, with your name on the sign
- [ ] The 4 start tiles are cinema floor, the rest is grass, and the 6 tiles next to the floor have FOR SALE signs
- [ ] The starter cinema stands on the floor tiles (a new save): the Grand Entrance with glass on both sides, ticket booth and snack bar facing the street, and behind them 3 rows of 4 seats, a projector and a screen, on a tiled lobby and red carpet, walled in with posters (D-056, D-102, docs/25-STARTER-CINEMA.md)
- [ ] Guests walk from the entrance into the ticket line without getting stuck
- [ ] After a ticket sale the guest walks to the snack line
- [ ] After popcorn the guest sits in a seat facing the screen, then leaves through the exit
- [ ] No guest floats above or sinks into a seat (if they do, say "floating" or "sinking" and by roughly how much)
- [ ] You can walk from your cinema to the plaza, along a town street and down to the beach and back without getting stuck
