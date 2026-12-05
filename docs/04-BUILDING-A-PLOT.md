# Building a cinema plot

> **Build mode is here (D-016, D-027).** Players build the cinema: the
> counters, the screen, the seats, walls and decor are items they place in
> build mode, and every new player starts with the same starter cinema. A
> plot is now only the ground, the street around it, a sign and three
> markers. Do not build cinema interiors, counters or seats by hand. The art
> for the items players place is a separate job:
> [06-BUILD-ITEMS.md](06-BUILD-ITEMS.md).

Every player who joins a server owns one cinema plot, like the restaurants in
Restaurant Tycoon. Until you build real plots, the code builds 6 grey
placeholder plots (`Greybox`) so the game is always playable.

This page is the **contract** between the map and the code: name and tag
things as below and the code finds them. Nothing else about the building
matters to the code, so make the street and the outside look however you like.

## 1. How plots work

- Each server has 6 plots (`Config.PLOT_COUNT`). A joining player gets the
  first free one, and it frees up when they leave.
- The moment the place contains **one** Model tagged `Plot`, the greybox stops
  building placeholders. So build all 6 plots before you test with friends.
- **Set the server size to the number of plots**, or a 7th player gets no
  cinema: Studio, **Home > Game Settings > Places**, the **⋯** next to the
  place, **Edit**, Max Players = **6**.

## 2. The contract (what the code looks for)

| Thing | How the code finds it | Notes |
| --- | --- | --- |
| The plot | A **Model** in Workspace with the tag `Plot` | Optional number attribute `PlotIndex` (1 to 6) sets the order plots are given out |
| `Base` | A Part named `Base`, set as the plot Model's **PrimaryPart** | Flat, 128 x 128 studs (4 x 4 land tiles of 32), 0.2 thick, at ground level, centred on the plot. Its **Front face points at the street**. Make it invisible with CanCollide off: the code lays the land tiles on top of it, and they are the ground. Build mode's grid (2-stud cells) is measured from it too |
| Sign (optional) | A Part named `Sign` with a SurfaceGui and a TextLabel inside | The code writes "Andres's Cinema" or "Free plot" on it |
| Markers | A Folder named `Markers` directly inside the plot | Holds the invisible marker parts below |
| `OwnerSpawn` | Marker | Where the owner appears. Its front face points where they look |
| `GuestEntrance` | Marker, on the floor | Guests appear here. Its height is the floor height for walking |
| `GuestExit` | Marker, on the floor | Guests walk here after the film and disappear |

Rules for every marker part: Anchored on, CanCollide off, CanQuery off,
CanTouch off, Transparency 1. Put all three on the **start tiles** (below).
Nobody can build within one grid cell (2 studs) of a marker, so a player can
never wall in the entrance, the exit or their own spawn
(`BuildCatalog.settings.clearMarkers`).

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

## 3. Fastest way: start from the greybox plot

1. Press **Play**. Six grey plots appear.
2. Explorer: **Workspace > Plots > Plot1**, right-click, **Copy**.
3. Press **Stop**, then right-click **Workspace**, **Paste Into**. (Anything
   you change during Play is thrown away; copy and paste is how you keep it.)
4. In the pasted plot, delete the `Guests`, `Land` and `Layout` folders (the
   code makes them again; keep the invisible `Base` part).
5. Build the street and the outside around the plot; move the three markers
   if you need to, keep their names, and keep them on the start tiles.
6. When one plot is done, duplicate it 5 times (Ctrl+D) and move each copy.
   Give each one a different `PlotIndex` (1 to 6) in the Attributes panel.
7. Press Play: you should spawn at your own plot, with your name on the sign
   and the starter cinema in front of you.

Tags: select a part, then **Properties > Tags > +**, or use **View > Tag Editor**.

## 4. Guest outfits (Common guests, Decision D-012)

Common guests are Roblox avatars in random outfits. With no outfit IDs they
wear plain coloured "clothes", which is fine for testing. To dress them:

1. Pick 20 to 30 items in the Marketplace that fit a cinema crowd: classic
   shirts, pants, faces and hair. No brand names or famous characters
   (Decision D-011 applies to outfits too).
2. The number in the item's web address is its asset ID
   (`roblox.com/catalog/123456789/...` means `123456789`).
3. Send the list to Claude (or add them to `GuestOutfits` in
   `src/shared/Config.luau`, under `shirts`, `pants`, `faces`, `hair`).

## 5. What to report after building

Play, then check and report anything that fails:

- [ ] You spawn on your own plot, facing the cinema, with your name on the sign
- [ ] The 4 start tiles are cinema floor, the rest is grass, and the 6 tiles next to the floor have FOR SALE signs
- [ ] The starter cinema stands on the floor tiles: ticket booth, snack bar, a screen, 3 rows of 4 seats, 2 plants
- [ ] Guests walk from the entrance into the ticket line without getting stuck
- [ ] After a ticket sale the guest walks to the snack line
- [ ] After popcorn the guest sits in a seat facing the screen, then leaves through the exit
- [ ] No guest floats above or sinks into a seat (if they do, say "floating" or "sinking" and by roughly how much)
