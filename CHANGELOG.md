# Changelog

Every change players (or playtesters) can notice goes here, newest first.
Add your line under **Unreleased** in the same Pull Request as the change.
When we publish a build, rename "Unreleased" to the version and date, and tag
the commit in Git (`v0.1.0`).

Versions: `0.x.y` until launch. `x` = milestone, `y` = fix or small update.

## [Unreleased]

### Added
- Build mode pops when something lands: when the server says yes to placing, moving or turning an item, a gold square spreads out on the floor from under it and the item flashes white with a gold edge; land you buy from build mode flashes gold. Sounds come with the toast sounds.
- Build mode warns until it's fixed (D-017, docs/05-UI.md 5.7): while guests can't walk to some seats, a counter's line or the exit, an amber note stays at the top, "Guests can't reach 4 seats. Tap to show them."; tapping it flashes those items red. It goes away by itself once there is a way in.
- Buy land from build mode (D-016, D-020, docs/05-UI.md 5.6): every tile you can buy next shows a gold dashed outline and a price tag ("$750, TAP TO BUY"). Tap it, or the tile, and build mode asks "Buy this land for $750?" with CANCEL and BUY $750; the server checks it the same way as the FOR SALE signs. Land you own shows the 2-stud grid you build on. From far away only the nearest tags show, never under the top bar or the chat window, so they don't pile up; a hidden tag's tile still asks when you tap its floor.
- Placing in build mode feels like a game's builder (D-020, docs/05-UI.md 5.5): a new item's ghost appears in the middle of the screen instead of under your finger; on a phone, drag the ghost itself to move it (whole squares at a time, the camera stays still) or tap the floor; with a mouse it waits until you move the mouse, and stays put while the mouse is over build mode's buttons. The buttons sit in a column on the right just above the catalog's tabs, with the main one (PLACE or MOVE) always at the bottom. PLACE is dimmed while the ghost is red and says why when tapped. While the server answers, the ghost turns white and see-through and the buttons wait; if the server says no, the ghost shakes and a note says why; no answer in 3 s brings a "Could not reach the server" note. Seats, walls, floors and decor stay picked after you place one, turned the same way; counters and screens go back to the catalog. Selling asks first: "Sell your seat for $25?" with KEEP and SELL +$25 lower down, so a quick double tap can't sell by accident. Selected items get a gold outline, and an item you move fades where it stands until it lands.
- Build mode's catalog (D-020, docs/05-UI.md 5.3 and 5.4): a drawer along the bottom of the screen that slides up when you open build mode, with tabs (Counters, Seating, Screens, Walls, Floors, Decor) and a row of cards you swipe or scroll sideways, each with a picture, the name and the price. A card shows what stops you: a red price when you can't afford it, a dimmed card with "6 tiles" when it needs more land, "1/1" or "4/4" when your cinema has as many as it can. Tapping one of those says why (and shakes your cash when it's money). While you place, move or look at something you built, the drawer slides down to its tabs so you can see the floor. Pictures are emoji until the card images are made.
- A build camera (D-020, docs/05-UI.md 5.1 and 5.2): opening build mode flies the camera over your cinema, looking down at an angle, and your character stands still. Drag the floor with one finger or the right mouse button to move around (or WASD and the arrow keys), pinch or scroll to zoom (I and O on a keyboard), and turn 90 degrees with the arrow buttons at the top right or Q and E. DONE (top right) or B flies back. While you build, the left rail, the thumbstick, the jump button and the E prompts hide, so E turns the camera instead of selling a ticket. A right click cancels what you are placing or goes back one step. Build only opens on or near your own plot ("Go back to your cinema to build").
- A guide for new players (D-029): a small card at the bottom of the screen walks you through your first minutes one step at a time (sell a ticket, serve popcorn, buy an upgrade, clean a seat, open build mode), with a hand over the thing to use and a gold line on the floor leading to it. Each step ends when you do it; Skip ends the guide. It starts for players who have never sold a ticket. Dev command `/tutorial` starts it again.
- A real HUD (D-020): your cash sits in a pill in Roblox's top bar and counts up when money comes in, with a pop and a green flash. On the left, Build, Upgrades and Shop buttons (the shop opens later). Upgrades opens a panel with your counter upgrades and your staff, cheapest first, saying what each level adds ("$11 a ticket, next $13"); a red dot on Upgrades means you can afford something, and tapping something you can't afford shakes your cash and says how much more you need. Messages show as short notes at the top of the screen (green for good news, amber for warnings, red for problems), and a Legendary guest in your line gets a big gold banner ("Ciak Ciak Pellicano is in your line! It pays x15."); other players get a gold note and a chat line. Bubbles over your ticket booth and snack bar ("3 waiting", "2 orders") show your lines until staff work there.
- Dev command `/setcash 100` sets your cash to exactly $100, to test what you can't afford without wiping a save.
- Staff (D-022): hire a Cashier ($750), a Snack Worker ($1,000) and a Cleaner ($400) in the Upgrades panel, then train each up to level 10 (each level costs 1.45 times the last). No wages. The cashier sells tickets (6 a minute, up to 51), the snack worker serves popcorn (5 a minute, up to 41), and the cleaner walks to the seats with trash and cleans them, seats with a guest waiting by them first and otherwise the nearest, so they work along a row (10 a minute, up to 64). They work beside you, at the same prices, in uniforms (red, yellow, green) with their level over their head. Dev command `/staff 3` hires everyone at level 3 (`/staff 0` lets them go).
- Showtimes and cleaning (D-028, option A). Every screen runs 75-second shows: the doors are open for 35 s while the screen counts down NEXT SHOW with the film's title, then a 40 s film plays on a lit title card (NOW SHOWING). Guests buy a seat for the next show, get popcorn, walk up behind their seat and sit. When the film ends the whole audience leaves together, and every seat they used keeps an empty bucket and a cup. Hold E on a seat for a moment to clean it (a sparkle and a scrub); a guest whose seat has trash waits behind it until you do. Nobody sits down in a film's last 10 seconds (they wait for the next show), so a seat you clean as a film ends stays clean. Each screen says how many of its seats need cleaning, and when every seat already has a ticket holder the ticket booth shows SOLD OUT and why. A 2nd screen runs half a show after the 1st, so the trash comes one screen at a time. Dev command `/skip` jumps to the next film's end (`/skip 30`: 30 seconds ahead).
- Sounds for every sale (D-018): a cash register when you sell a ticket, a cork pop when you serve popcorn, and a fanfare on a Legendary sale. The Pellicano honks when it arrives and its beak claps on "CIAK!". All from the Creator Store's free partner libraries, easy to swap in one file.
- Build mode (D-016, D-027): press **B** or the BUILD button to build your own cinema on the land you own. Place seats, rows of 4 seats, screens, walls, carpets and decor from a catalog; turn them with R; click something you built to move, turn or sell it (you get half back). A green or red preview says why a spot does not work. Everything is checked by the server and your cinema is saved. The controls are a simple placeholder until the build mode UI arrives.
- Every new player starts with a starter cinema of 12 seats (3 rows of 4), a ticket booth, a snack bar and a screen. The ticket booth, the snack bar and your last screen can be moved but not sold; other screens sell for half back, and build mode warns you if their seats would be left with no film.
- Up to 4 screens (D-022): the 2nd, 3rd and 4th cost $2,500, $12,000 and $40,000 and need 6, 10 and 14 land tiles. Each screen shows the film to 24 seats.
- The first Legendary creature, Ciak Ciak Pellicano (D-024): a pelican whose beak is a film clapperboard. It arrives under a gold spotlight with a honk, waddles, looks around, sits and munches popcorn, and snaps "CIAK!" with a chalk puff when served. Built from parts and animated in code until the Blender model exists. See it in Studio with the preview command in docs/creatures/PELLICANO-DESIGN.md.
- Land you can expand (D-016): your cinema starts on 2 x 2 land tiles of a 4 x 4 plot. Hold E at a FOR SALE sign next to your land to buy that tile with cash. Each tile costs more than the last ($500, $750, $1,125 and so on). Bought land is saved.
- Every sale now feels like a sale (D-018): your character hands over the ticket and it flies to the guest; popcorn pops out of the machine while you hold E and a bucket slides to the guest, who carries it to their seat; "+$5" floats up; a Legendary sale bursts gold coins and the guest cheers.
- Guests who give up on their snack show a grumpy face.
- Each player gets their own cinema plot on a 6-player server, with their name on the sign (6 greybox plots until the real map exists).
- Guests are now people: Roblox avatars in random outfits walk into the ticket line, then the snack line, sit and watch the film, and leave.
- Guest rarity: the server rolls Common or Legendary for each guest. Legendary guests pay x15, glow gold, and are announced to the whole server.
- Counter prompts only show on your own plot.
- Dev command `/legendary` adds a Legendary guest for testing.
- Guide for builders: docs/04-BUILDING-A-PLOT.md.

### Changed
- The placeholder HUD is gone: the upgrade buttons along the bottom moved into the Upgrades panel, and the "Guests in line" and "Snack orders" counts in the corner became bubbles over your counters. Build mode opens from the Build button on the left (it reads Done while you build), and its hints show just above the catalog.
- Legendary guests are now Ciak Ciak Pellicano instead of a big golden avatar (D-024): it arrives under a gold spotlight, queues, snaps "CIAK!" when served instead of cheering, sits in your seats and leaves. A gold outline and the LEGENDARY nametag still mark it. In a line it stands back by its beak length, so the beak never pokes into the counter or the guest ahead.
- Popcorn buckets are white with red bands, so they show against the red seats.
- Guests in a line turn to face the guest ahead of them (and the counter), also where the line folds, instead of facing the way they walked in.
- Guests now come from your seats (D-021): each seat brings one guest every 75 seconds (a guest every 6.25 s with the 12 starter seats). A cinema with almost no seats still gets a few walk-ins.
- The ticket line is as long as the lobby you leave free in front of the ticket booth (at most 12 guests). Lines fold back beside their counter like a real cinema queue instead of running into the seats.
- "Bigger Lobby" upgrade removed: build a bigger lobby instead. Players who bought it get every level refunded at what it cost.
- Guests walk through the middle of a doorway, lined up about 5 studs before they reach it from whichever side they come, and doorway posts are thinner (a 6-stud opening), so on the way in arms, wings and the Pellicano's beak stay off the posts (walking out from seats right by a doorway they can still brush them). Guests also keep a cell away from walls they walk past wherever there is room, so their arms stay out of the walls; in 1-cell gaps there is no room and arms still touch.
- In a long line, guests stand a little closer within each fold, so the last one stays inside the yellow strip and never touches something built right past it.
- Guests walk around the things you build (seats, counters, walls, decor) and through doorways. If you wall off a seat, a line or the exit, guests walk through the wall instead of getting stuck, and you get a message saying how many places they can't reach. Guests already walking turn and go around what you just built. If you build into a line, the guests past its new end leave it: grumpy out of the cinema from the ticket line, or on to the film without popcorn from the snack line.
- Save format v3 (D-027): saves now hold the cinema you built. Old saves upgrade automatically and get the starter cinema.
- Game Vision v0.12: the guide for new players is DECIDED (D-029).
- Game Vision v0.11: showtimes and cleaning are DECIDED (D-028, option A: a ticket is a seat at the next show, and cleaning frees the seats), and so are the build mode rules (D-027).
- Game Vision v0.10: showtimes and cleaning plan proposed (D-028, docs/07-SHOWTIMES.md): a ticket is a seat at the next show, the audience leaves together and leaves trash, hold E to clean. Guests keep arriving steadily instead of in waves.
- Game Vision v0.9: build mode, the starter cinema, seats bringing guests and screens 2 to 4 are in code; build mode rules proposed (D-027).
- The starter cinema is compact so it fits on the start tiles: 10 seats (was 20), the ticket and snack lines snake in two lanes, and the plot sign faces the street. Build mode will let players add more seats.
- Save format v2 (D-019): saves now hold the land you bought. Old saves upgrade automatically.
- Serving popcorn is now a short hold (half a second) instead of a tap.
- Game Vision v0.7: you build your own cinema (counters, seats, screens, walls, decor) on a plot you expand by buying land, like Restaurant Tycoon 3 (D-016). MVP build scope proposed (D-017). MVP estimate now about 100 to 155 team hours.
- Service animations and effects for every sale are now part of the MVP (D-018).
- Snack orders now expire after 30 seconds (the guest gives up on the snack and goes to their seat).
- D-011 decided: original creatures only (Steal an Egg added to the list). Legendary examples redesigned as a pelican and a giraffe so neither looks like a famous brainrot character. Creature Guestbook proposed for [Release] (D-013).
- Common guests are Roblox-avatar people with random outfits; only Rare to Legendary guests are creatures (D-012). MVP estimate trimmed to about 85 to 140 team hours.
- Game Vision v0.3: creature guests get rarity tiers (Common to Legendary, higher pay more), original creatures only (D-010, D-011).
- Studio process: Claude writes the code, the team tests, builds and makes art; MVP estimate now based on human hours (about 90 to 145).
- Studio process rewritten for 2 generalists: task ownership, one code seat at a time, review by the other person (D-009).
- Game Vision v0.2: creatures are the guests ("cinema for monsters"), decision D-007.

### Fixed
- Progress could be lost when a server shut down while a player's last save was still running, and that player's next server then refused to load them for a few minutes. The server now waits for every save (and every save still loading) before it closes.

## [0.0.1] - 2026-12-05

### Added
- Project scaffold: strict Luau, server-authoritative systems, CI (format, lint, type check, unit tests).
- First greybox loop: guests line up, sell tickets, serve popcorn, earn cash.
- Upgrades: Ticket Booth, Popcorn Machine, Bigger Lobby.
- Safe saving: session-locked, autosave every 60 s, saves on leave and shutdown, versioned schema.
- Placeholder HUD (mobile-friendly).
- Dev chat commands: `/cash`, `/guests`, `/resetdata`.
- Game Vision v0.1 draft, Decision Log, studio process and art pipeline docs.
