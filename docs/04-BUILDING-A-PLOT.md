# Building a cinema plot

> **Heads-up (D-016):** players will build their own cinemas. Do not build
> cinema interiors or floors by hand. The land is already code: the code lays
> 16 land tiles on each plot's `Base` and puts FOR SALE signs on the ones you
> can buy. The next Pull Request (build mode) turns the counters and seats
> into items players place, and this guide will then cover only the plot
> base, the street around it, the entrance and the exit. Until then the
> contract below matches the code that runs today.

Every player who joins a server owns one cinema plot, like the restaurants in
Restaurant Tycoon. Until you build real plots, the code builds 6 grey
placeholder plots (`Greybox`) so the game is always playable.

This page is the **contract** between the map and the code: name and tag
things as below and the code finds them. Nothing else about the building
matters to the code, so make it look however you like.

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
| `Base` | A Part named `Base`, set as the plot Model's **PrimaryPart** | Flat, 128 x 128 studs (4 x 4 land tiles of 32), 0.2 thick, at ground level, centred on the plot. Its **Front face points at the street**. Make it invisible with CanCollide off: the code lays the land tiles on top of it, and they are the ground |
| Ticket counter | Any Part or MeshPart in the plot with the tag `TicketCounter` | The "Sell ticket" prompt appears on it. The owner must stand within about 12 studs |
| Snack counter | Any Part or MeshPart in the plot with the tag `SnackCounter` | The "Serve popcorn" prompt appears on it |
| Sign (optional) | A Part named `Sign` with a SurfaceGui and a TextLabel inside | The code writes "Andres's Cinema" or "Free plot" on it |
| Markers | A Folder named `Markers` directly inside the plot | Holds the invisible marker parts below |
| `OwnerSpawn` | Marker | Where the owner appears. Its front face points where they look |
| `GuestEntrance` | Marker, on the floor | Guests appear here. Its height is the floor height for walking |
| `GuestExit` | Marker, on the floor | Guests walk here after the film and disappear |
| `TicketLine1`, `TicketLine2`, ... | Markers, on the floor | The ticket line; 1 is the front, next to the ticket counter. About 3.5 studs apart. 16 is plenty: past the last one the line keeps going in the same direction. The greybox snakes them in two lanes so the line fits on the start tiles |
| `SnackLine1`, `SnackLine2`, ... | Markers, on the floor | Same, for the snack line |
| `Seat1`, `Seat2`, ... | Markers, one per seat, on the seat cushion | The front face points at the screen. Guests walk to 2.5 studs behind the seat, then sit |

Rules for every marker part: Anchored on, CanCollide off, CanQuery off,
CanTouch off, Transparency 1. Number them with no gaps (`Seat1` to `Seat20`):
the code stops counting at the first missing number.

**Start tiles.** Every player starts owning the middle 2 x 2 tiles on the
street side (seen from the street: the two middle columns, the front two
rows). Measured from the centre of `Base`, that is 32 studs left and right,
and from the front edge back to the centre line. The starter cinema
(counters, every marker, the seats) must fit inside that area, or it would
stand on land the player has not bought. The other 12 tiles are grass that
players buy one at a time.

Reserved names: the code creates a folder named `Guests` and a folder named
`Land` (the tiles, `Tile_1_1` to `Tile_4_4`, and their `ForSale` signs with a
`BuyPrompt`) inside each plot, and a prompt named `CounterPrompt` on each
counter. Do not use those names.

Guests walk in straight lines (no pathfinding yet). Keep a clear path from the
entrance to the lines, from the lines to the seats, and from the seats to the
exit. Seats themselves should have CanCollide off, or guests bump into them.

## 3. Fastest way: start from the greybox plot

1. Press **Play**. Six grey plots appear.
2. Explorer: **Workspace > Plots > Plot1**, right-click, **Copy**.
3. Press **Stop**, then right-click **Workspace**, **Paste Into**. (Anything
   you change during Play is thrown away; copy and paste is how you keep it.)
4. In the pasted plot, delete the `Guests` and `Land` folders (the code
   makes them again; keep the invisible `Base` part).
5. Build your cinema around the markers: move markers to fit your building,
   keep their names.
6. When one plot is done, duplicate it 5 times (Ctrl+D) and move each copy.
   Give each one a different `PlotIndex` (1 to 6) in the Attributes panel.
7. Press Play: you should spawn at your own plot, with your name on the sign.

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

- [ ] You spawn on your own plot, facing the counters, with your name on the sign
- [ ] The 4 start tiles are cinema floor, the rest is grass, and the 6 tiles next to the floor have FOR SALE signs
- [ ] Guests walk from the entrance into the ticket line without getting stuck
- [ ] After a ticket sale the guest walks to the snack line
- [ ] After popcorn the guest sits in a seat facing the screen, then leaves through the exit
- [ ] No guest floats above or sinks into a seat (if they do, say "floating" or "sinking" and by roughly how much)
