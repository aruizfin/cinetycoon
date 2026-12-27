# Game Vision: Creature Cinema Tycoon

**Version 0.87 DRAFT, 2026-12-27.** This file is the design source of truth.
Anything marked **PROPOSED** is a recommendation waiting for the team's yes.
When the team confirms, change it to **DECIDED**, log it in
[DECISION_LOG.md](DECISION_LOG.md), and bump this file's version.

Research behind this draft: [Cinema Tycoon: Lessons from Restaurant Tycoon](https://claude.ai/artifact/EQ671sUACTDCt2CCkXsHK2).

## 1. Pitch

**DECIDED (D-010):** Restaurant Tycoon, but a cinema. Sell tickets, serve
snacks, clean the auditoriums, hire staff, build your dream multiplex. The
twist: most guests are ordinary Roblox-style moviegoers, but now and then a
**Rare, Epic or Legendary** creature walks in, absurd, loud, meme-style, and
pays far more.
Spotting a Legendary in your line is the moment players clip and share.

**DECIDED (D-016):** you build the cinema yourself. Like Restaurant Tycoon 3
and Retail Tycoon 2, each player lays out their own cinema on their own plot
and buys more land to grow it.

Restaurant Tycoon taught us that the loop matters more than the theme. We copy
its structure, not its content. The rarity twist adds a lottery thrill to every
showtime without adding a new loop.

## 2. Design pillars

| Pillar | Means | Test for any new idea |
| --- | --- | --- |
| **Busy hands** | You are doing something useful within 10 seconds of joining | Does it add a satisfying action, or a menu? |
| **Your cinema** | Building your own layout on land you keep expanding is the core hook and the thing players show off (D-016) | Does it give players something to build or show? |
| **Creature chaos** | Guests have personality: reactions, quirks, mess | Does it make guests feel alive, cheaply? |

If an idea does not serve a pillar, it waits.

**DECIDED (D-100, [docs/37-EARLY-GAME.md](docs/37-EARLY-GAME.md)), from
Andres's playtest of 2026-12-27:** busy hands never means three jobs at once.
In the first half hour the game shows one new thing at a time: one job, one
button, one goal. We judge that half hour by how often guests wait for a
ticket, a snack and a clean seat all at the same time (less than a fifth of
minutes 1 to 10; it was 59%), not by "never 3 minutes without a purchase".

## 3. Core loop (the 60 seconds that must be fun)

```text
Guests queue    -> sell ticket -> they order snacks -> serve popcorn/drinks
      ^                                                        |
      |                                                        v
 build / expand / hire   <-  cash  <-  film plays, rating  <-  they sit
                                         |
                                         v
                                 trash -> clean auditorium
```

**DECIDED (D-028, [docs/07-SHOWTIMES.md](docs/07-SHOWTIMES.md)):**
showtimes give natural rush hours: when a film ends, its whole audience walks
out together and leaves trash on every seat, and the guests waiting in the
lobby need those seats cleaned before the next film. During the film guests
stay in their seats (cheap NPCs, good for phones). Guests still arrive
steadily (D-021); waves of arrivals would cost income (the plan's section 3).

**PROPOSED (D-064, [docs/30-AUDIENCE-REACTIONS.md](docs/30-AUDIENCE-REACTIONS.md)),
replacing D-028's "sit still":** the audience acts out its film. At each
film's big moments (3 or 4 in the first 7 films, 5 or 6 in the 7 of D-073)
most of the room laughs, gasps, boos, goes "aww" or cheers, and a few
guests say it over their heads ("HAHA", "OOH!", "BOO!"); in most films
one guest nods off and wakes with a start, and someone spills their
popcorn. A guest whose seat faces away from the screen
looks round and says "CAN'T SEE!" instead. It runs on each player's device only, near
them and for a few seconds per moment, so the server and the network pay
nothing (pillar "Creature chaos").

### Service feel (D-018)

**DECIDED (D-018, Andres asked for it; details chosen by Claude, tuned in
playtests):** every sale is a small show. Pressing E must feel like doing a
job, not clicking a menu (pillar "Busy hands").

| Moment | What you see and hear | Tag |
| --- | --- | --- |
| Sell a ticket (tap E) | Your character hands it over, a ticket flies to the guest, "+$5" floats up, cash sound | [MVP] |
| Serve an order (hold E, about half a second) | Bits of the food pop out of the counter (kernels for popcorn), each item slides to the guest, who carries it to their seat and holds it during the film (two items: one in each hand); "+$3", pop sound. The prompt names the order ("Serve hot dog + soda") and the guests in the snack line show theirs over their heads (D-032) | [MVP] |
| Legendary payout | Gold coin burst, "x15" over the counter, fanfare | [MVP] |
| Mythic payout (D-045) | A bigger gold coin burst, "x50" over the counter, fanfare | [MVP] |
| A guest gives up on their snack | Grumpy icon over their head on the way to their seat | [MVP] |
| Our own animations | Made in Studio's Animation Editor: scoop, hand over, eat in the seat, angry stomp. The MVP uses Roblox's built-in emotes | [Release] |
| Carry the popcorn yourself | Walk it from the machine to the counter, Restaurant Tycoon style | [Release], only if playtests say serving feels too simple |

The server confirms the sale first, then tells every client to play the
effect, so nobody sees a sale that did not happen.

## 4. MVP scope (what "first playable" means)

| Feature | Tag | Status |
| --- | --- | --- |
| Player plots: each player owns a cinema on a shared server (6 plots) | [MVP] | In code; plot count PROPOSED (D-015) |
| City island map: 6 lots of 192 x 192 studs around a plaza, a ring road, town streets with shops, a beach and the sea | [MVP] | DECIDED (D-034, [docs/13-CITY-ISLAND-MAP.md](docs/13-CITY-ISLAND-MAP.md)). A greybox island is in code. DECIDED (D-074, 2026-12-25, [docs/13-CITY-ISLAND-MAP.md](docs/13-CITY-ISLAND-MAP.md) section 11): round 3 makes the greybox's town and plaza look less like boxes, still plain parts from code: windows on the backs of the town's buildings and on the ends the plaza sees, brick, sandstone and tiled roofs, shop fronts on the corners, a park plaza with 24 trees and low hedges; 1,454 parts of the 1,500 budget in Studio. For now this code-built island is the map (D-074 changes "the team builds the real map over it"); the team can still build over it later |
| Box office: sell tickets by hand | [MVP] | In code; the ticket booth is an item you place in build mode (D-027) |
| Snack bar: a small menu served by hand (popcorn, soda, hot dogs, nachos, wings) | [MVP] | DECIDED (D-032, [docs/11-SNACK-MENU.md](docs/11-SNACK-MENU.md)): 1 guest in 4 buys no snack; each hungry guest wants one food and buys it if you sell it; half of food orders add a soda. You add each item in the Upgrades panel ($150 soda to $25,000 wings), then raise its price in 4 levels; its machine appears on your snack bar. Built on branch `claude/project-thread-caesqi`. The snack bar is an item you place in build mode (D-027) |
| Service feel: animation, effect and sound on every sale (D-018) | [MVP] | In code with Roblox's built-in emotes, and sounds from the Creator Store's partner libraries: a cash register, a cork pop and a Legendary fanfare; the Pellicano honks when it arrives and claps "CIAK!" |
| Upgrades bought with cash | [MVP] | In code. Economy plan (seats bring guests, staff, prices, up to 4 screens) DECIDED (D-021, D-022): [docs/ECONOMY.md](docs/ECONOMY.md). Seats bringing guests and screens 2 to 4 are in code with build mode; the Bigger Lobby upgrade is gone, you build a bigger lobby instead (D-027). Staff built on branch `feature/staff`. DECIDED (D-100): every price is a round number written by hand in `Balance.luau`; the first levels are cheaper, the last dearer, and a whole list costs about what it did |
| Safe saving (session lock, migrations, autosave) | [MVP] | In code. DECIDED (D-076): an update that no longer allows a saved item, land tile or floor tile gives back what it costs, once, and never puts the starter cinema over a saved cinema none of whose items fit (the player is asked to come back later; the save stays as it was) |
| Guest NPCs: Commons are Roblox-avatar people with random outfits, plus 1 Legendary creature species and its gold Mythic version | [MVP] | In code: avatar guests come from the street (D-042), then walk line, snack line, seat, exit, and away down the street. A Legendary guest is Ciak Ciak Pellicano, the game-ready Blender model (D-046; in the game since D-066, [docs/creatures/PELLICANO-GAMEREADY.md](docs/creatures/PELLICANO-GAMEREADY.md)): one skinned mesh whose 11 bones the code poses. DECIDED (D-088, Andres's pick): it is model v02 with eyes B, big friendly eyes on a rounder body (3,768 triangles, [docs/creatures/PELLICANO-GAMEREADY-V02.md](docs/creatures/PELLICANO-GAMEREADY-V02.md)), set by one line in its sheet, with v01 (3,988) shown only if Roblox can't load v02, and the blocky stand-in ([docs/creatures](docs/creatures/PELLICANO-DESIGN.md)) only if neither loads: it queues, snaps "CIAK!" at the counter when served (a served star has its moment there before it walks on, D-087), sits and leaves like everyone else. A Mythic is the Golden Pellicano: the same model in shiny Foil washed in gold, glittering the whole visit (D-045, D-066). PROPOSED (D-081, [Release] built early, [docs/creatures/STELLINA-GAMEREADY.md](docs/creatures/STELLINA-GAMEREADY.md) "In the game"): a star can also be Muah Muah Stellina (arrives in a red-carpet pose and winks over her heart shades, "MUAH MUAH!"; served, turns to you and blows an air kiss with hearts, "MUAH!") or, as a Mythic, Diamond Stellina in ice-blue crystal; both are her game-ready Blender model (v02, D-087, PROPOSED: one 4,666-triangle skinned mesh with a gold and a diamond texture), like the Pellicano. DECIDED (D-103): a new save meets the walrus first and Stellina second, and the Pellicano only visits a cinema with 3 cinema stars. DECIDED (D-090, [Release] built early, [docs/creatures/TRICHECO-GAMEREADY.md](docs/creatures/TRICHECO-GAMEREADY.md) "In the game"): the third Legendary is Glu Glu Tricheco, a walrus whose tusks are bendy straws in two mega slushies, its game-ready model with props the code shows and hides (shivers in, "BRRR!"; served, drains both slushies, "GLU GLU!", and gets a brain freeze); it shares the Legendary chance, it doesn't raise it. Outfits DECIDED (D-062, [docs/28-GUEST-OUTFITS.md](docs/28-GUEST-OUTFITS.md)), in code and Studio-tested (7/10): 26 free Roblox-made items (9 classic shirts, 7 classic pants, 10 hair; no classic faces, which the default dynamic head doesn't show), at most one accessory (the hair) per guest, 1 in 10 bald, the mix from the guest's id; staff keep their uniforms and get hair. PROPOSED (D-055, [docs/20-GUEST-ARRIVALS.md](docs/20-GUEST-ARRIVALS.md) "Full rooms"): every sold seat shows someone during its film: past the 20 guests a plot draws, a sitting guest shows as a seated figure (9 plain parts in their colours, sitting as a person sits, holding their snacks), and a guest who has sat 20 s makes room for the lines by turning into theirs |
| Rarity roll on the server (Common, Legendary, Mythic; Rare and Epic are the [Release] row below) with payout multiplier | [MVP] | In code: x15 Legendary at 1 in 400 guests, x50 Mythic at 1 in 4,000 (D-045), server-wide announcement, and a red carpet with camera flashes and searchlights at the door while a star walks in ([docs/creatures/STAR-GUESTS.md](docs/creatures/STAR-GUESTS.md)) |
| A slow, clear first half hour: a small crowd that grows, one new thing at a time | [MVP] | DECIDED (D-100, [docs/37-EARLY-GAME.md](docs/37-EARLY-GAME.md)), from Andres's playtest of 2026-12-27 ("it's too fast", "I can't understand what's happening"). A new cinema draws half the guests its seats can hold and all of them once it has sold 250 tickets (about minute 23); the first 3 guests only want a ticket, then snacks start, and they wait 90 seconds for one (30 once the crowd is full). The third guest is always a small creature (a Rare); more Rares come after 15 tickets, the first Legendary between 45 and 60, Epics after 80, Mythics after 300. All three helpers come before the first star, so nobody waits while you decorate. UPGRADES, BUILD, STAFF, the stars and SHOP join the screen one by one, and two goals are at least 8 seconds apart. After that the crowd is as big as before; a save that has sold more never notices. Save v22 (no new field) |
| Showtimes: each screen you place runs a show timer; a second screen needs more land | [MVP] | Screens are items you place, and the 2nd to 4th need more land (in code, D-022, D-027). Show timers DECIDED (D-028, option A): 75 s shows (35 s doors open, 40 s film) spread over the cycle; a ticket is a seat at the next show. Plan: [docs/07-SHOWTIMES.md](docs/07-SHOWTIMES.md). Built on branch `feature/showtimes` (option A), PR after the team's yes |
| Films on the screens and a projector item | [MVP] | DECIDED (D-033, [docs/12-PROJECTOR-AND-FILMS.md](docs/12-PROJECTOR-AND-FILMS.md)) and in code (PR #28): during each film a short original cartoon drawn in code plays on the picture (7 films, one per title), with the sign's facts in a strip under it; a Projector item ($150, then $500, $1,500 and $4,000 for the next ones since D-100; looks only, one in the starter cinema) throws a beam onto the screen it faces. Films move on the 2 nearest screens in view, 15 frames a second. DECIDED (D-073, [docs/32-MORE-FILMS.md](docs/32-MORE-FILMS.md), Andres's card of 2026-12-25) and in code on its PR: 7 more films (14 in all) take turns with the first 7, so a title comes back every 17:30 instead of 8:45, each with its own lettering, sting and score and 5 or 6 audience moments, within the same 50 shapes a scene. Real video films (VideoFrame) are a [Release] candidate |
| Sound and music: lobby music, a sting and a score for each film, the audience's laughs and gasps, sounds for buying, hiring, building, selling, land, toasts and the red carpet; a MUSIC volume in Settings | [MVP] | PROPOSED (D-063, [docs/29-SOUND-AND-MUSIC.md](docs/29-SOUND-AND-MUSIC.md)) and in code on its PR: every track is a Creator Store asset Roblox licenses for games (APM Music, Pro Sound Effects, Roblox's own UI sounds), picked by name and length; Andres keeps or swaps each by ear. The lobby's 3 tracks shuffle and sink away near a film; the nearest film's music plays from its screen on the show clock; the audience sounds at each FilmMoments moment (D-064), louder for a fuller room. MUSIC 0% = no music (streamers). No save change |
| Audiences react to their film: laugh, gasp, boo, "aww" or cheer at its big moments, words over a few heads, a dozer, a popcorn spill, and "CAN'T SEE!" from a seat turned away from the screen | [MVP] | PROPOSED (D-064, [docs/30-AUDIENCE-REACTIONS.md](docs/30-AUDIENCE-REACTIONS.md)) and built on its PR: client only, the same guests react on every player's screen, people through their joints and seated figures by their parts; at most 24 guests move per moment (10 on Effects: Low) |
| Cleaning trash between showings | [MVP] | DECIDED (D-028): the audience leaves together and leaves trash on its seats; nobody sits on trash; hold E to clean a seat, the cleaner cleans seats with a waiting guest first. Hold-E cleaning built on branch `feature/showtimes`; the cleaner comes with staff. DECIDED (D-071, [docs/07-SHOWTIMES.md](docs/07-SHOWTIMES.md) rule 7, PR 72): the cleaner cleans the seats guests hold nearest first (not the oldest trash first), a held seat's trash two shows old before all, so a level 10 cleaner keeps a 4-screen cinema selling instead of crossing the building for each guest |
| Build mode: place, move, rotate and sell counters, seats, screens, walls and decor on a grid; layout saved | [MVP] | DECIDED (D-016); scope PROPOSED (D-017); rules DECIDED and in code (D-027): the server checks every placement, the layout saves (save v3). Placeholder controls until the build mode UI (D-020) |
| Floors: build up to 3 floors over the ground and 1 basement under it, joined by stairs | [MVP] | DECIDED (D-037, [docs/16-FLOORS.md](docs/16-FLOORS.md)): bought tile by tile over land you own (Floor 2 $1,000, Floor 3 $2,000, Floor 4 $4,000, basement $1,500), 16 studs a level, Stairs $250; guests and staff take the stairs, the counters stay on the ground. Built in slices F1 to F4 (the basement last: it needs a pit under each plot). DECIDED (D-044, Andres's playtest): upstairs a bought tile only unlocks; you lay the floor with a free FLOOR tool (a tap floors a room, a drag any shape), it rests on the walls, pillars or stairs below (3 squares out at most) or over a walled room, and UP or + WALLS puts walls on walls (slice F5). DECIDED (D-049, [docs/22-BUILDING-PASS.md](docs/22-BUILDING-PASS.md), Andres's playtest #2): walls, doorways, windows and pillars stand upstairs on a bought tile with no floor laid, so walls stack floor after floor (a wall with one on top grows to meet it); lights and decor go to any height you pick and may float; floors are 1 stud thick. DECIDED (D-053, [docs/23-WALL-HEIGHTS.md](docs/23-WALL-HEIGHTS.md), Andres 2026-12-10): every wall piece stands as tall as you make it (▲ ▼, up to the top of its floor: "1.5 walls" is 15 studs), a wall, window or pillar pointed at a wall sits on top of it up to the ceiling, lights and decor hang over a wall whose top is under them, and a wall with something on top can't be sold or moved from under it |
| Many things to build: about 95 items in the MVP, every one a new shape, with a picture on every card | [MVP] | Counter styles DECIDED, the list PROPOSED (D-043, [docs/21-CATALOG-EXPANSION.md](docs/21-CATALOG-EXPANSION.md)): waves of about 30 items (W1 [MVP]: 65 items, a Lights tab, chips under the tabs, card pictures; W2 [MVP]: 95), about 65 more at [Release]. The Ticket Booth and the Snack Bar come in styles that swap in place; every cinema keeps one of each, and a 2nd counter of each with its own staff is [Release] |
| Land you can expand: start on 2 x 2 tiles, buy up to 4 x 4 with cash | [MVP] | DECIDED (D-016); in code (FOR SALE signs, saved; D-019). DECIDED (D-100): $1,000 for the first tile up to $42,000 for the 12th, round prices (were $500, x1.5 a tile), so land costs more than hiring somebody |
| Starter cinema for new players, rearranged freely | [MVP] | In code (D-027): ticket booth, snack bar, screen and 12 seats (D-022) on the start tiles; rearrange it in build mode. PROPOSED (D-056, [docs/25-STARTER-CINEMA.md](docs/25-STARTER-CINEMA.md)), in code: new saves get it furnished with 57 catalog pieces (tiled lobby, carpeted auditorium, walls with posters, marquee posts, the projector beside the seats), every piece a gift that sells for $0. Picking a starter style is [Release] |
| Guests find their way through your layout (pathfinding) | [MVP] | In code: guests walk around what you build and through doorways (grid pathfinding, unit tested), and turn when you build in their way. If a seat, a line or the exit is walled off, they walk through and the owner gets a message. Building into a line sends the guests past its new end away (D-027) |
| Guests come from the street; players walk faster; avatars fit the cinema | [MVP] | DECIDED (D-042, [docs/20-GUEST-ARRIVALS.md](docs/20-GUEST-ARRIVALS.md)) and in code on its PR: guests fade in on the lot's sidewalk or across the zebra crossing from the plaza, walk in through the entrance on the plot's street edge (no ticket until they are in, about 6 s), and leave by the exit down the street. Players walk at 24 studs a second. DECIDED (D-049): the entrance is in front of the way into the cinema you built (the front square with the shortest walk to the ticket line) and the exit in front of the door nearest the seats; hold Shift to run (36), a RUN button on phones. Every avatar is scaled into 5 to 6 studs by the server as it spawns, so the cinema keeps its sizes. DECIDED (D-070, [docs/20-GUEST-ARRIVALS.md](docs/20-GUEST-ARRIVALS.md) "Guests on their way in don't fill the line", PR 72): only guests at the booth take the ticket line's places; guests set off from the street as the booth's pace makes room for them (at most 32 on their way), so 4 full screens with level 10 staff take in all 76.8 guests a minute (about 51 in PR 67's Studio test); a guest who walks in to a full line walks out grumpy, a star never; "Train your Cashier" only while the line at the booth is full |
| 3 staff types: cashier, snack worker, cleaner | [MVP] | Built on branch `feature/staff` (on top of showtimes), PR after the showtimes PR: hired and trained as upgrades with D-022's numbers, in uniforms; the cleaner cleans seats with a waiting guest first (one you can see), otherwise the nearest. Studio test 7/10 (all 7 steps pass; re-checks pass). Hired in the Upgrades panel (D-020), built on branch `feature/hud`; their own Staff menu and rail button since D-041. PROPOSED (D-068, [docs/ECONOMY.md](docs/ECONOMY.md) section 5): from level 6 each training level adds twice as much, so level 10 staff (80 tickets, 61 snack orders and 94 seats a minute) keep up with 4 full screens; 2 full screens need level 6, 3 need level 8. Levels 1 to 5 and every price unchanged. DECIDED (D-072, PR 72): the cleaner walks faster from level 6, up to 24 studs a second (a player's walk) at level 10, so a top cleaner keeps 4 full screens clean; levels 1 to 5 keep 16. DECIDED (D-100, [docs/37-EARLY-GAME.md](docs/37-EARLY-GAME.md) section 6): a hire costs $200 to $400 (was $400 to $1,000) and keeps up with the starter's 12 seats alone, the first training costs less than the hire, and each training a goal asks for is made for a room, so paying for it empties the line: level 3 keeps up with 36 seats, level 4 with 2 full screens (it took level 6); levels 8 to 10 stay. PROPOSED (D-101, [docs/36-STAFF.md](docs/36-STAFF.md), from Andres's playtest of 2026-12-27): every worker is a person with a name, a face, a uniform and a tool; tap them, or press F close to them, to open their card and train them; they say "7 in line! Train me!" when they can't keep up. Step 2, its own PR: two people for each job, six in all, with 5 bigger levels each |
| Onboarding: name your cinema, first sale within 30 s | [MVP] | DECIDED (D-029, [docs/08-ONBOARDING.md](docs/08-ONBOARDING.md)): a 5-step guide for saves that never sold a ticket (sell, serve, upgrade, clean, build), built on branch `feature/onboarding`. DECIDED (D-100): each job a few times before the next, in the order the cinema brings them: sell 3 tickets, serve 2 snacks, clean 3 seats, buy an upgrade, add a seat. Naming PROPOSED (D-058, [docs/27-CINEMA-NAMES.md](docs/27-CINEMA-NAMES.md)) and built on its PR: no popup at first join; the first NEXT GOAL after the guide ("Name your cinema", +$25) opens a card where you type the name on your sign, and SETTINGS > CINEMA NAME renames it. 3 to 24 characters, Roblox's text filter on the server (a name it changes is refused), one rename a minute; the name shows on the sign and in star guest toasts (save v15) |
| Next goals after the guide: one goal at a time with a reward, for the first hour | [MVP] | DECIDED (D-054, [docs/24-GOALS.md](docs/24-GOALS.md)): a NEXT GOAL chip under the cash takes over from the guide with 24 fixed goals (seats, decorations, staff, the snack menu, prices, land, up to the 3rd screen; $8,925 in rewards; D-058 adds "Name your cinema" first: 25, $8,975), paid by the server the moment each is done; a tap goes there. While you watch a film in its room the chip folds to its icon, so the film and the guests' jokes show (D-098). D-079 moves "Train your Cleaner to Lv 3" from goal 21 to goal 12, right after the first full screen: a level 1 Cleaner can't keep up with 24 seats. The level 1 Cashier sells 10 tickets a minute (was 6), enough for the starter's 12 seats (15 since D-100). DECIDED (D-100): a calmer order with one new thing per goal, 8 seconds between two goals and a training goal after every bigger room; six new goals, 57 in all, 35 of them up to the 3rd screen ($14,725) |
| Funnel analytics for the closed beta: where new players stop, step by step | [MVP] | PROPOSED (D-069, [docs/17-LAUNCH-AND-MOBILE.md](docs/17-LAUNCH-AND-MOBILE.md) section 8.1), built on its PR: one Roblox onboarding funnel of 10 steps sent by the server (joined, the guide's 5 steps, built an item, hired staff, bought land, a 2nd screen), each counted only after the ones before it; nothing about the player is sent, and nothing from Studio, Team Test or the team's accounts. Read in Creator Hub > Analytics > Funnels. No save change |
| Launch package: the name, the icon and 3 to 5 thumbnails on the game page | [MVP] | Name and icon DECIDED (D-075, Andres's cards; [docs/17-LAUNCH-AND-MOBILE.md](docs/17-LAUNCH-AND-MOBILE.md) section 4, [art/launch](art/launch/README.md)): the game is called **Creature Cinema Tycoon** (keeps the words players search for, "Cinema Tycoon" alone is taken). The icon is the Ciak Ciak Pellicano's face and clapperboard beak with a striped popcorn bucket, on the Marquee Night background, rendered from the game-ready model (the friendlier v02 since PR #95, D-088). Four thumbnails are made, all in the evening light: three real in-game shots with a few words about gameplay at the top and nothing that matters at the bottom (the Legendary guests at your door, a full room at a film, a four-screen cinema from the street; PR #101) and key art last (the in-game model rendered in front of a player's cinema, PR #95); 2 to 5 stay active on Home so Roblox can match one to each player. Nothing goes on Roblox until Andres uploads it in Creator Hub |
| 2 to 3 convenience gamepasses (2x Cash, Auto Collect) | [MVP] | DECIDED (D-059, [docs/26-GAMEPASSES.md](docs/26-GAMEPASSES.md)): 2x Cash (249 Robux, every ticket and snack sale doubled, offline earnings too) and Star Paint (149 Robux, four paint finishes, looks only); **no Auto Collect**: sales pay the moment they happen, so there is nothing to collect. Built: the server's ownership checks, 2x Cash, the Shop screen and Star Paint. Both passes are on Roblox since 2026-12-25 (Andres's card), not on sale yet: selling waits for his yes after the update with their ids is published. On live servers a purchase counts once Roblox's ownership check confirms it, as the purchase event alone can be faked (beta safety review, 2026-12-24) |
| Mobile-first UI, tested on a phone weekly | [MVP] | Rule from day one. UI plan (HUD, build mode, shop, settings) DECIDED (D-020): [docs/05-UI.md](docs/05-UI.md). HUD (cash pill, left rail, toasts, Legendary banner, Upgrades panel, counter bubbles) built on branch `feature/hud`; build mode UI built in slices on branch `feature/build-ui` (slice 1: entering, leaving and the build camera; slice 2: the catalog drawer and cards; slice 3: placing, the ghost controls and the action bar; slice 4a: the grid and buying land from build mode; slice 4b: warnings that stay while guests can't reach a seat), tested in Studio 6/10 per test with every fix re-checked; left: the phone check (its sounds came with D-063, its card pictures with D-035); Settings built (D-048: a gear at the top right; SOUNDS, MUSIC (D-063), EFFECTS FULL or LOW, OTHER CINEMAS SHOW or HIDE; save v11); Shop built on the gamepass PR (D-059: a card per pass, Roblox's own price per player, tiles on a PC, rows on a phone). Look DECIDED (D-035): "Marquee Night" ([docs/14-UI-STYLE.md](docs/14-UI-STYLE.md)): candy buttons, purple boards with a velvet plate and marquee bulbs, Luckiest Guy and Fredoka One, our own icon set (62 icons); built into Theme and Kit and every screen. Menus DECIDED (D-041, [docs/19-MENUS.md](docs/19-MENUS.md)): the rail is Build, Upgrades, Staff, Shop; Upgrades = a tall TICKETS card beside a SNACK MENU grid, Staff = a card per staff member with a live line ("Booth: 7 waiting"); every upgrade is a card in a fixed order with its level, the next level's numbers and a green fill for how close you are to affording it. Built on branch `claude/project-thread-1cubxq` |
| Bigger cinemas: each plot grows to its whole lot (6 x 6 tiles), with screens 5 and 6 and more staff capacity, sold together so the land earns | [Release] | DECIDED (D-034): needs a save migration and a Release economy pass |
| Layout slots: save designs of your cinema in slots and switch between them (BUILD IT), design a slot while your cinema keeps running (plan mode), a Store for items you put away, more slots for Robux | [Release] | DECIDED (D-040, [docs/18-LAYOUT-SLOTS.md](docs/18-LAYOUT-SLOTS.md)): Andres's Clash of Clans idea, built after the MVP playtest. Only one cinema ever runs; a slot is a design. 3 slots free, 5 more in one pass. BUILD IT reuses the items you own, buys only what's missing and puts the leftovers in storage. Built in slices L1 (Store, save and switch), L2 (plan mode), L3 (the pass) |
| Star rating and cinema level unlocks | [Release] | Star rating built early as **cinema stars**, PROPOSED (D-082, [docs/33-CINEMA-STARS.md](docs/33-CINEMA-STARS.md)): lights and decor add appeal by price (only the first 4 of each item count), appeal gives 1 to 5 stars (at 250, 450, 750, 1,100 and 1,500 since D-100: the first takes about $280 of decorations, was any two), and each star adds 5% to every ticket and snack sale (x1.25 at five; offline earnings too). Counted by the server from the layout, no save change; a stars chip by the cash, a CINEMA STARS card, a meter in build mode, "+N" on decoration cards, and the stars on a board over the cinema's street sign for everyone to see. The third star brings the Pellicano (D-103, [MVP]). Seats add nothing (D-030). Cinema level unlocks stay [Release] |
| Rare and Epic tiers, more species with preferences | [Release], the first four creatures built early | DECIDED (D-094, [docs/creatures/ROSTER.md](docs/creatures/ROSTER.md) "In the game"), on Andres's card "Upload all three": two Rares, Occhio Occhio Tarsio and Bu Bu Opossum (x2, 1 guest in 18), and the first Epic, Mah Mah Volpe (x5, 1 in 57), walk in, queue, sit and leave like the stars do, each with its own gag at the door and at the counter, but without a star's show: no red carpet, no banner, only a small name tag. Half as often as D-045 had planned (see section 6). No save change. DECIDED (D-096, [docs/creatures/SCOIATTOLO-GAMEREADY.md](docs/creatures/SCOIATTOLO-GAMEREADY.md)), on Andres's card "Upload and add it": a second Epic, Hop Hop Scoiattolo the flying squirrel, shares the fox's chance and its x5, so the economy does not move. Preferences (favourite films and snacks), the rest of the roster and more demanding Rares stay [Release] |
| Visiting other cinemas, likes, featured board | [Release] | |
| Offline earnings | [Release] | DECIDED (D-023): a share of the staff's income (with the cinema stars' bonus since D-082), 4-hour cap; see [docs/ECONOMY.md](docs/ECONOMY.md) section 6. The share was 20%; DECIDED (D-100): 5%, because the staff is trained in the first hour now, and a night should buy the next big thing, not all of them. Built early: how it is paid is PROPOSED (D-078): on join, once the cinema is drawn and the 2x Cash answer is in (2x Cash doubles it), nothing under 5 minutes away, a WELCOME BACK card with COLLECT, or a toast naming who to hire when the staff earned nothing; save v17 keeps `lastOnline` (the server's clock). The "your cinema earned $X" phone notification is not built (needs an Open Cloud key and a scheduler outside Roblox) |
| Film unlocks: a new cinema starts with 6 of the 14 films and wins the others from goals, each premiering on the next show | [Release], built early | PROPOSED (D-083, [docs/34-FILM-UNLOCKS.md](docs/34-FILM-UNLOCKS.md)), Andres's "movie unlocks": 8 goals also win a film (cash unchanged), with a NEW FILM pill on the chip, a NEW FILM! banner and a PREMIERE sign; two goals you do instead of buy ("Get 20 guests into one show", "Sell 1,000 tickets"; 27 goals). DECIDED (D-100): the films come later and further apart, the first with "Sell 100 tickets" (about minute 13, was 3) and one with each bigger step after it. The server picks each show's film. Save v18 keeps the films won; older saves keep all 14. No film shop. Trilogies, fanbases and making your own films stay [Post-release] |
| Late goals: the goal chip goes on past the 3rd screen, and golden awards for the cinema | [Release], built early | DECIDED (D-093, one more goal in D-095, three more in D-097, [docs/24-GOALS.md](docs/24-GOALS.md)): 24 goals after the first 27, to the 4th screen (the Cashier and the Cleaner trained to Lv 9 before it, so it earns from the day it opens), then all a cinema can still grow into, then tickets sold (about 5 days at 40 minutes a day to the last purchase, a month to the last goal). Nine win an award, a golden statue no money buys, instead of cash: late players have more cash than things to buy. No luck goals (the Legendaries stand on plinths; meeting them is the Star Wall's, D-013). Save v19, v20 with D-095, v21 with D-097. DECIDED (D-100): the same late goals and awards with new numbers (57 in all), "Train all 3 staff to Lv 5" before the 3rd screen by D-097's own rule |
| Popcorn and soda sizes, with an upsell the player chooses | [Release] | D-032: sizes the guest picks give the player no choice, so they wait for an upsell mechanic. Snack machines you place yourself in build mode: also [Release] |
| Weekly update rhythm and short-form video | [Release] | |
| Catch it on camera: photos of the stars, and the Star Wall they hang on | [Release] | DECIDED (D-103, Andres's pick, [docs/38-STAR-PHOTOS.md](docs/38-STAR-PHOTOS.md); replaces D-013's Creature Guestbook): a star stops on a red carpet in front of your cinema, you have three photos to catch its best moment, and the photo hangs on your wall, gets signed and turns silver and gold with more visits. Rares and Epics are one tap. All nine creatures fit on the wall; photos add appeal, never cash. In code; a photo spot and single frames you place yourself come next |
| Premiere nights | [Post-release] | |
| Skill trees, film licensing, premium formats | [Post-release] | A premium cinema with its own menu (Andres's "wings in a premium cinema") belongs here (D-032); wings are on the MVP menu instead |
| Co-op ownership, roleplay as staff | [Post-release] | |
| Franchises | [Post-release] | |

**Scope rule:** nothing tagged [Release] or [Post-release] is built until every
[MVP] row is done and a playtest says the loop is fun.

### Build mode and land (D-016)

**DECIDED (D-016, Andres, 2026-12-05):** this is not a button tycoon. Like
Restaurant Tycoon 3 and Retail Tycoon 2, every player **builds their own
cinema**: where the ticket booth goes, how the line bends, how many seats, the
walls and the decor. Their plot starts small, and they **buy more land** with
in-game cash to grow it. The layout is what players show off (pillar "Your
cinema") and the long-term goal after the first hour.

What the best build-your-own tycoons do, and what we take:

| Game | What works there | What we take |
| --- | --- | --- |
| Restaurant Tycoon 3 | 6 plots per server. New players get a ready-made restaurant in a style they pick. Build Mode: grid placement, paint, copy, store and sell. Plot expansions bought with cash, up to a 32 x 32-cell floor (128 x 128 studs). Several floors. Good-looking layouts raise the rating | 6 plots, a starter cinema, grid build mode, land up to 128 x 128 studs. Rating from layout is [Release] |
| Retail Tycoon 2 | You claim an empty plot and build the walls, floor and roof yourself, then place checkouts and shelves. An efficient layout earns more. Staff automate later | Counters and seats are things you place; short walks mean faster service |
| Theme Park Tycoon 2 | Land is bought one plot at a time; extra land is also sold as a gamepass (24 plots for 374 Robux) | Land tiles bought one at a time with cash. Selling extra land for Robux is a [Release] question (section 8) |

**MVP build mode (PROPOSED, D-017; numbers get tuned in playtests):**

| Rule | MVP value |
| --- | --- |
| Plot size | 4 x 4 land tiles, each 32 x 32 studs (128 x 128 studs in all), at the front of a 192 x 192-stud lot on the island; the lot's outer 20 tiles open at [Release] (D-034) |
| Start | 2 x 2 tiles (64 x 64 studs) with a working starter cinema: ticket booth, snack bar, screen, 12 seats (D-022) and a projector (D-033), furnished with floors, walls and lights from the catalog (D-056, PROPOSED). Rearrange it freely |
| Expansion | Buy a tile next to land you own, with cash. Each tile costs more than the last |
| Placement | 2-stud grid, rotate in 90 degree steps. Place, move, rotate, sell (half the price back) |
| Floors | **DECIDED (D-037, [docs/16-FLOORS.md](docs/16-FLOORS.md)):** the ground, up to 3 floors over it (Floor 2, 3, 4) and 1 basement under it, each 16 studs high on the same grid. Buy a floor tile over land you own like land: Floor 2 $1,000, Floor 3 $2,000 (over Floor 2), Floor 4 $4,000 (over Floor 3), a basement tile $1,500 (under land you own). Stairs ($250, up to 8) join a level to the next; the floor above is open over them. ▲ ▼ in build mode pick the floor you build on. Counters stay on the ground. Floors don't count toward the 200-item cap. **Floors you lay (DECIDED, D-044):** upstairs, buying a tile unlocks it and lays nothing; the FLOOR tool lays floor for free (tap a room below to floor it all, or drag any shape; ERASE takes it up), and each square must be within 3 squares of a full-height wall, doorway, window, pillar or stair on the floor below, or over a walled room, and what holds a laid floor up can't be sold, moved or swapped from under it. UP copies a selected wall or pillar to the floor above; + WALLS copies a room's walls up as its floor is laid. **Building pass (DECIDED, D-049):** a wall-type piece stands upstairs on a bought tile with no floor laid (walls stack; one with another on top is drawn 16 studs to meet it, 15 under laid floor); lights and decor take a height you pick (▲ ▼ or T and G), floating allowed; floors are 1 stud thick (15 studs of room). **Wall heights (DECIDED, D-053):** a wall piece stands as tall as you make it, from as short as its model allows to the top of its floor (16), with no floor bought over it; a wall, window or pillar goes on top of a wall and fills up to the ceiling (one on top of a wall, never a doorway); lights and decor hang over a wall whose top is under them; nothing can be sold or moved from under a piece on top |
| Easier building | **DECIDED (D-031, [docs/10-EASIER-BUILDING.md](docs/10-EASIER-BUILDING.md)):** drag from the ghost to lay a whole line of walls, seats, ropes or decor, or to cover an area with floor; a Doorway, Window Wall, Glass Wall or Half Wall swaps into a Wall in place for the difference in price (and back); UNDO and Ctrl+Z take back the last 20 build actions (2 minutes each) with the money back. Slice 2 [MVP]: the real item as the ghost, a room tool, copy |
| Catalog | 104 items: 95 after wave 2 and the nine awards that late goals win (D-093, not for sale) (D-043, [docs/21-CATALOG-EXPANSION.md](docs/21-CATALOG-EXPANSION.md); 65 after wave 1, 34 before it, D-030 and D-033's projector, plus the stairs): 9 counters (the Ticket Booth in 5 styles, the Snack Bar in 4), 18 kinds of seating at $50 a seat, the screen and the projector in 2 styles each and a speaker, 24 wall pieces (walls, 7 doorways, windows, railings, a hedge, pillars, stairs), 14 floors (carpet, a runner, aisle lights, wood, tiles, marble, stone, grass), 8 lights (lamps and wall signs), 17 decor. Tabs: Counters, Seating, Screens, Walls, Floors, Lights, Decor, Paint, with chips (ALL plus groups) on every tab of 8 cards or more and a picture of the item on every card |
| Paint | **DECIDED (D-030):** 16 colours x 9 materials (Smooth, Plaster, Brick, Wood, Marble, Concrete, Tiles, Carpet, Leather) on every item but the screen, free. A Paint tab in build mode: pick, tap what to paint, APPLY. New items come in the paint last used on their kind |
| Counters | Exactly 1 ticket booth and 1 snack bar in the MVP. They can be moved but not sold, so no layout can break the money loop. Each keeps a clear lane in front for its line. **DECIDED (D-043):** each comes in styles (Retro Kiosk, Glass Booth; Candy Stand, Diner Counter) that swap in place for the difference in price, keeping the line, staff and machines; a 2nd counter of each, with its own staff, is [Release] |
| Screens and seats | Up to 4 screens (D-022); any but the last can be sold. Each screen shows the film to 24 seats, so more seats need another screen (D-027). A screen is 40 studs wide, wider than a tile, so a new one needs 2 tiles side by side. PROPOSED (D-065, [docs/31-SECOND-SCREEN.md](docs/31-SECOND-SCREEN.md)), in code: picking a screen that doesn't fit where you look puts its ghost, turned, where one fits with room for seats in front; land tags say FITS A SCREEN on tiles that would make room; the starter's lobby has a doorway in each side wall; build mode says "Fixed!" when guests can walk everywhere again |
| Lines | The ticket line holds as many guests as there are clear spots in front of the booth, up to 12 (at least 6: the lane is always clear). Lines fold back beside their counter like a queue maze (D-027) |
| Guests | Walk through your layout with pathfinding, through doorways. If they cannot reach a counter or a seat, you get a warning instead of a stuck cinema (they walk through the wall) (D-027) |
| Safety | The server checks every placement: your plot, land you own, enough cash, no overlap, lanes kept clear. The client only shows a preview |
| Saving | Land and layout save with the rest of your progress (land: save format v2, D-019; layout: v3, D-027; paint: v4, D-030; the projector: v5, D-033; floors: v6, D-037; laid floors: v7, D-044; catalog wave 1: v8 and wave 2: v9, D-043; heights of lights and decor: v10, D-049; settings: v11, D-048; wall heights and pieces on top of walls: v12, D-053; goals done: v13, D-054; starter pieces as gifts: v14, D-056; cinema names: v15, D-058; Star Paint finishes: v16, D-059; when you were last online: v17, D-078; films won: v18, D-083; late goals and awards: v19, D-093; one more late goal: v20, D-095; staff goals before the 4th screen: v21, D-097; the early game's new goals: v22, D-100; old saves upgrade automatically) |

Not in the MVP: an inventory, terrain, items unlocked by cinema level,
Atmosphere (decor raising a rating) and Comfort seats that pay more are
[Release]; Atmosphere is built early as cinema stars (D-082, PROPOSED:
lights and decor earn stars that make every sale pay more), and seats stay
a look until Comfort seats. Paint and materials moved into the MVP with D-030, the copy
tool with D-031 (slice 2), and floors and stairs with D-037. Free-form
building like Bloxburg's (thin walls at any angle, roofs) is [Post-release]
(D-031: guests walk on the grid, D-027). Lifts, escalators and more than 4
floors are [Post-release] too. Saving your own designs in layout slots,
with a Store for items you put away, is [Release] (DECIDED, D-040,
[docs/18-LAYOUT-SLOTS.md](docs/18-LAYOUT-SLOTS.md)); templates from other
players and sharing layouts stay [Post-release].

## 5. Non-goals (we are NOT doing these)

- Real movie titles, posters, characters or trailers. Fictional films only.
- Paid access or a paid beta. We launch free.
- Pay-to-win: no paid luck, no subscription staff at launch.
- Realistic humans. Commons are Roblox-style avatars; special guests are stylized creatures.
- Existing meme or game characters (Italian brainrot, Steal a Brainrot, Steal an Egg, etc.). Original creatures only (D-011).
- Selling rarity luck for Robux at launch.
- A custom physics or vehicle system, combat, or PvP.

## 6. Creature guests and rarity

**DECIDED (D-010 replaces D-007; Common look by D-012, 2026-12-05):**
Common guests are ordinary **Roblox-avatar people** with random outfits: the
crowd, with no Blender work. Rare, Epic and Legendary guests are
**creatures**: absurd, meme-style, and they pay more. Same loop, bigger payout,
bigger moment, and they stand out against a normal crowd.

| Tier | Share of guests | Pays (x ticket + snack) | On arrival | Tag |
| --- | --- | --- | --- | --- |
| Common | about 92.5% | x1 | A normal Roblox-avatar moviegoer | [MVP] |
| Rare (D-094) | 1 in 18 (5.5%): about every 2 minutes with the starter 12 seats, twice a minute with 48 | x2 | Its own short gag at the door, quiet and small; a small name tag with RARE in blue, seen from close by | [Release], built early (DECIDED): Occhio Occhio Tarsio and Bu Bu Opossum |
| Epic (D-094) | 1 in 57 (1.75%): about every 6 minutes with 12 seats, every minute and a half with 48 | x5 | The same, a little louder, with EPIC in violet and a few violet glints round it all visit | [Release], built early (DECIDED): Mah Mah Volpe and, since D-096, Hop Hop Scoiattolo |
| Legendary | 1 in 400 (0.25%): about every 38 minutes with the starter 12 seats, every 10 with 48 | x15 | A stop on a red carpet in the street, where you take its photo (D-103), then a carpet out of your door, camera flashes, searchlights in the sky, banner, fanfare, server-wide chat message | [MVP] (1 species, the Pellicano, who since D-103 only visits a cinema with 3 cinema stars); a 2nd, Muah Muah Stellina, [Release] built early (D-081, PROPOSED); a 3rd, Glu Glu Tricheco the walrus, [Release] built early (D-090) |
| Mythic (D-045) | 1 in 4,000: about every 7 hours with 12 seats, every 1 h 45 with 48, every 52 minutes with 96 | x50 | All of the Legendary's, in gold, plus confetti and its banner on every player's screen | [MVP] (the Golden Pellicano); Diamond Stellina, [Release] built early (D-081, PROPOSED) |

MVP ships three tiers: Common, one Legendary and one Mythic, which prove the
system works and give the first shareable moments. The Mythic is the
Legendary in gold (same rig and gags, no new model), so it costs no art.
D-081 (PROPOSED, [Release] built early) adds a second of each, Muah Muah
Stellina and Diamond Stellina, so a new player's second star is a new
creature; it does not change what the MVP needs. D-090 (DECIDED, [Release]
built early) adds a third Legendary, Glu Glu Tricheco the walrus. D-010 and
D-012 planned one Legendary for the MVP. D-103 uses all three:
the walrus and Stellina are a new player's first two stars, and the
Pellicano is the one to earn. All three share the 1 in 400: more creatures
never mean more stars.
Rare and Epic are [Release] too, and their first four creatures are built
early (D-094 and D-096, DECIDED). Weights per 4,000 guests: Common 3,699, Rare 220,
Epic 70, Legendary 10, Mythic 1. **That halves the Rare 440 and Epic 140 D-045
had planned:** those would have made the average guest pay x1.30, and a
late player already runs out of things to buy; at half the odds it is x1.17
(x1.05 without them), and someone who plays 40 minutes a day still opens the
4th screen and buys the last thing on the same days. The two Rares take
turns, and so do the two Epics, so two in a row are never the same one and a
new creature never means more money. Numbers live in `Config.luau` and will be
tuned in playtests.

**When each kind starts (DECIDED, D-100):** a new cinema meets them one at a
time. Its third guest is always a Rare, a small creature that only wants a
ticket, so everybody sees one in the first minute. More Rares may come once it
has sold 15 tickets, the first Legendary between 45 and 60, Epics after 80 and
Mythics after 300; until then those rolls are ordinary guests. The odds above
don't change.

Rules that keep it healthy:

- **The server rolls rarity**, never the client. Odds can be raised by in-game
  upgrades (for example a "Red Carpet" lobby upgrade), never by Robux at launch.
  Selling luck edges toward pay-to-win (see section 8).
- **Early first Legendary [MVP] (DECIDED, D-039):** a new save meets its first
  Legendary between its 30th and 60th ticket (about minutes 3 to 6 in the
  starter cinema), and nobody sees more than 400 guests in a row without one
  (the average gap is 200). Without it, 62% of new players would see no
  Legendary in their first 10 minutes. A server rule per session
  (`Config.LegendaryLuck`), so the save format does not change. D-045 keeps
  the first one and moves the cap to 1,000 guests without a star (a Mythic
  counts as one); the average gap is now about 340. DECIDED (D-100): between
  the 45th and the 60th ticket, which with the smaller crowd is about minute 8
  to 10, when the guide and the first goals are done.
- **Second early star [MVP] (DECIDED, D-067, changes D-039 and D-045):** a
  new save meets a second star too: a Legendary at a random ticket from its
  270th to its 330th, or 15 minutes after its first star, whichever comes
  first, so about minute 20 whether the player sells every guest or sells
  by hand (about minute 23 with D-100's smaller crowd). If a second star
  already came by luck, nothing is forced. DECIDED (D-100): none comes by
  luck between those two, so each is a moment of its own (in Studio the
  second walked in 30 seconds after the first). Still per session on the server
  with no save change; a session that starts at 330 tickets or more gets
  none. Without it, the 2026-12-24 playtest met no creature from minute 4 to
  minute 33.
- **Which creature comes [MVP] (DECIDED, D-103, changes D-081):** the
  server picks a star's species when it rolls the guest, so the banner names
  it. A new save meets Glu Glu Tricheco first (about minute 8 to 10) and Muah
  Muah Stellina second (about minute 23); after that, a creature this
  session hasn't met, and never the same one twice in a row. Each rarity
  keeps its own list. Per session, no save change. Each species sheet names
  its two moments (arrival and served: pose, word, colour, burst), so a new
  creature needs no new client code.
- **The one to earn [MVP] (DECIDED, D-103):** Ciak Ciak Pellicano, the face
  of the game (D-024: the icon, the statue), only visits a cinema with 3
  cinema stars (D-082), and the Golden Pellicano never comes before him. The
  third star brings him once its owner is out of build mode, and his banner
  says he came for the stars; then he keeps visiting. The first two
  stars' banners, the CINEMA STARS card, the goal "Earn 3 cinema stars" and
  the plaque of his statue tell every player what he wants, so a pretty
  cinema has a guest to show for it. A new player can't get him by luck.
- **Stars wait for you [MVP] (DECIDED, D-103):** a star guest waits outside
  while its owner is in build mode, two minutes at most, and a bell and a
  notice there say so. It walks in as they press DONE, so nobody misses the
  best moment behind the building grid. Each big banner has 20 seconds.
- **Star arrivals [MVP] (DECIDED, D-045):** when a Legendary or Mythic is
  rolled, every player sees a red carpet roll out of that cinema's door
  toward the street, camera flashes pop beside it and searchlights sweep the
  sky above it (tall enough to see from the other lots) while the star walks
  in. A Mythic gets a gold carpet, four gold searchlights, confetti and its
  "MYTHIC GUEST!" banner on everyone's screen. It is the show-off moment and
  the warning that a star is coming. Flashes stay under three a second and
  are off with Reduced Motion.
- Rare guests are more demanding (shorter patience, want a better seat or
  snack), so serving them well is a skill, not just luck. [Release], not
  built yet: today's Rares and Epics wait and choose like everyone, and always
  buy a snack.
- **Catch it on camera [Release] (DECIDED, D-103,
  [docs/38-STAR-PHOTOS.md](docs/38-STAR-PHOTOS.md)):** a star is something you
  catch, not only watch. Before it walks in it stops on a red carpet in front
  of your cinema, with a wall that has the cinema's name, ropes and a crowd of
  fans, and waits up to 45 seconds. You get behind the camera and have three
  photos for its best moment; the photo hangs on your Star Wall, where every
  visitor sees it. The visits after that still count: a better photo, then the
  star signs it, a silver frame at 3 visits and a gold one at 10. A Rare or an
  Epic is one tap. It is the collection (it replaces D-013's Creature
  Guestbook), it involves no gambling, and it pays in appeal, never in cash.
- More star ideas, tagged and costed (stars on the sidewalk, films and decor
  that attract stars, Premiere Nights, a Star Buzz bar, a Secret tier):
  [docs/creatures/STAR-GUESTS.md](docs/creatures/STAR-GUESTS.md).

### Common guests: Roblox-avatar people (D-012)

- Built in code: a `HumanoidDescription` per guest, turned into an R15 model
  with `Players:CreateHumanoidModelFromDescription`, using Roblox's default
  walk, idle and sit animations.
- The team picks **20 to 30 Marketplace items** (shirts, pants, hair, faces, a
  few hats) and pastes their IDs into `Config.luau`; each guest gets a random
  mix. Curate them: nothing inappropriate, nothing based on other brands or games.
  DECIDED (D-062, [docs/28-GUEST-OUTFITS.md](docs/28-GUEST-OUTFITS.md)): 26
  free items made by Roblox (9 classic shirts, 7 classic pants, 10 hair), no
  hats or layered clothing yet, and no classic faces (Roblox's default head
  is a dynamic head now and doesn't show them); a guest's mix comes from
  their id, so their seated figure (D-055) wears its colours and a shell of
  their hair.
- Avatars with many accessories cost more on phones than a simple mesh: 1 to 2
  accessories per guest, and test 40 guests on a phone. D-062 keeps it to one
  (the hair, on 9 guests in 10; about 1,000 triangles each, measured in
  Studio); hats are [Release] if the phone test shows room.
- Staff ([MVP]) reuse the same system with fixed uniforms.

### Original creatures only (D-011, DECIDED 2026-12-05)

**We do NOT use existing Italian brainrot characters** (Tralalero Tralala,
Tung Tung Tung Sahur, Bombardiro Crocodilo and the rest) **or any creature from
Steal a Brainrot, Steal an Egg, Grow a Garden or other games.** Some brainrot names have had
trademark filings and ownership disputes, and other games' creature models
and art belong to their studios. Roblox removes games on copyright and
trademark complaints, which could take ours down after launch. We take the
*spirit* (absurd object-animal mashups, sing-song pseudo-Italian names, loud
sounds) and make our own, themed on cinema. Research: section "Legendary
creature guests: research check" in the
[research report](https://claude.ai/artifact/EQ671sUACTDCt2CCkXsHK2).

**Roster (PROPOSED, D-038, [docs/creatures/ROSTER.md](docs/creatures/ROSTER.md)):**
the first starter roster (Sodalino Fizzarello, Nachosauro, Bobina Ragnatela,
Gufo Proiettore, Il Grande Popcornasso) is retired: a check on 2026-12-06
found that all five echo creatures that already exist (soda frogs, dinosaurs,
spiders, owls and TV heads, giraffes; details in
[docs/creatures/ROSTER-RESEARCH.md](docs/creatures/ROSTER-RESEARCH.md)).
Wave 1 uses one formula: **an animal whose body part IS a cinema object**.
Commons are people, so the roster starts at Rare. Concept sheets:
`docs/creatures/img/roster/`.

| Tier | Name | What it is | Tag |
| --- | --- | --- | --- |
| Rare | Occhio Occhio Tarsio | Tarsier whose huge eyes are 3D glasses; "OCCHIO!" and the glasses pop out at you. In the game (D-094, DECIDED) | [Release], built early |
| Rare | Bu Bu Opossum | Nervous opossum whose tail is a roll of ADMIT ONE tickets; tiptoes in, and at the counter "BU!", it plays dead on its back, then gets up as if nothing happened. In the game (D-094, DECIDED; concept from wave 2, D-050) | [Release], built early |
| Rare | Ronf Ronf Bradipo | Sloth whose eye stripes are strips of film; yawns when served, asleep before the film starts | [Release] |
| Rare | Clic Clic Lucciola | Firefly paparazzo whose glowing tail is a camera flash; "CLIC!", and it flashes every Legendary that walks in | [Release] |
| Rare | Bè Bè Pecorcorn | Sheep whose wool is popcorn; "BÈÈ!", and it never orders popcorn | [Release] |
| Epic | Tada Tada Falena | Moth whose wings are red velvet theatre curtains; "TADÀ!" and the curtains open | [Release] |
| Epic | Hop Hop Scoiattolo | Flying squirrel stunt double whose gliding skin is a pair of pull-down cinema screens; hops in twice, "HOP HOP!", and both snap open; at the counter "HOP!", a star jump with both HOP! posters facing you and popcorn bursting out of its cheeks. In the game (D-096, DECIDED) | [Release], built early |
| Epic | Mah Mah Volpe | Fox film critic whose ears are rating cards, five stars and one star; takes notes at your door ("HMM..."); at the counter it shrugs "MAH!", its notepad slips and lands face up, five stars, and it dabs a secret tear: it loved the film. In the game (D-094, DECIDED; concept from wave 2, D-050) | [Release], built early |
| Legendary | Ciak Ciak Pellicano | Pelican whose beak is a clapperboard; snaps "CIAK!" and scoops up dropped snacks. **The MVP Legendary** (DECIDED, D-024): [design sheet](docs/creatures/PELLICANO-DESIGN.md); in the game as the game-ready model since D-066 | [MVP] |
| Legendary | Muah Muah Stellina | Gold starfish movie star: ruby heart sunglasses, red lips, pearls, a violet feather boa, a signed photo; arrives in a red-carpet pose and winks over her shades, "MUAH MUAH!"; served, "MUAH!", an air kiss with hearts. In the game since D-081 (PROPOSED), as her game-ready model v02 since D-087 (PROPOSED), with Diamond Stellina (ice-blue crystal, the same model) as a second Mythic | [Release], built early |
| Legendary | Glu Glu Tricheco | A big soft walrus whose tusks are bendy straws in two mega slushies, blue raspberry and cherry; shivers in, "BRRR!"; served, it drains both in one go, "GLU GLU!", the cups crumple and it gets a BRAIN FREEZE: paddles to its temples, an ice cap, a shiver, a thaw. Game-ready model v01 with props (DECIDED, D-090) | [Release], built early |

Before adding any creature, search its name and look on Roblox and TikTok. If
it already exists, rename or redesign it. Check the idea, not just the name:
don't pair an animal with the gimmick a famous character already uses
(crocodile + machine, octopus + food, shark + sneakers). That is why the
Legendaries are a pelican, a starfish and a walrus, and the starfish is gold
with no shorts: a pink starfish in shorts is a famous cartoon.

### Art rule that keeps this affordable

Every species uses **one shared skeleton**, so one set of animations (walk,
idle, sit, eat, cheer, angry) works for all of them. A new species is a new
mesh and texture, not new animation work. Commons need no Blender work at all;
spend the art time on Legendaries, because they are the ones players film.
(Four Rares and Epics have a Blender model all the same: D-091, D-092 and D-096,
made when Andres asked for every creature to look better. More of them wait for the
same ask: a blocky stand-in is enough for a Rare.)

Species depth comes later, with no new loop: each species has a favourite
genre, a favourite snack, a patience level and a quirk. That is [Release]
content; wave 1's are in [docs/creatures/ROSTER.md](docs/creatures/ROSTER.md).

## 7. Art direction ("cool graphics" that run on phones)

**PROPOSED:** stylized, colourful low-poly with soft lighting. Think "toy
cinema at night": neon signs, warm lobby lights, dark auditoriums lit by the
screen.

Cool graphics on Roblox come from art direction and lighting, not polygon
count. Our budget and recipe are in [docs/03-ART-PIPELINE.md](docs/03-ART-PIPELINE.md).

**DECIDED (D-085, [docs/35-CINEMA-LIGHTING.md](docs/35-CINEMA-LIGHTING.md)):**
the island plays in the evening: a warm, low sun with long shadows and a pink
haze, still easy to read from the zoomed-out camera. While a film plays, a
player in that screen's room sees the lights go down (on their screen only)
and the picture light the seats; build mode always gets a bright, neutral
work light so paint reads true. The sunny afternoon of before stays in the
code as a one-line switch. Dusk, night and a day-night cycle are
[Post-release].

**DECIDED (D-035):** the menus match the theme: "Marquee Night", dark
purple boards, a red velvet title plate with gold marquee bulbs, candy
buttons with a plum outline, Luckiest Guy for titles and buttons, Fredoka One
for text and prices, and our own icon set (no emoji). Rules and tokens:
[docs/14-UI-STYLE.md](docs/14-UI-STYLE.md).

## 8. Monetization (launch)

**DECIDED (D-059, [docs/26-GAMEPASSES.md](docs/26-GAMEPASSES.md)):** two
gamepasses: 2x Cash (249 Robux: every ticket and snack sale pays double)
and Star Paint (149 Robux: Foil, Neon, Glass and Hologram paint, looks
only). Both exist on Roblox, not on sale until Andres says so. A third pass
waits for launch numbers (VIP tag at 99 if few players buy). This replaces the
earlier "2x Cash, Auto Collect, maybe a VIP Lounge decor pack": sales pay
the moment they happen, so Auto Collect would need a chore built to be
sold. No paid luck, no bigger item cap, no cash packs at launch. A SHOP
screen from the rail shows each player Roblox's own price; nothing pops up
to sell. The full game is playable free.

**DECIDED (D-100):** in Studio every pass starts switched off. Roblox counts
the group owner as owning every pass, so Andres's first playtest ran at double
money without anybody choosing it. `/pass DoubleCash on` switches one on for a
test; live servers never do this.

[Release] question: Theme Park Tycoon 2 sells extra land as a gamepass. If we
ever sell land, it is only land beyond the free maximum, never land needed to
finish the game.

[Release] (DECIDED, D-040): a layout pack, 5 more layout slots
for one pass (first guess 99 Robux). Slots hold designs and never run or
earn, so the pack buys no income. Free players keep 3 slots.

## 9. Open questions for the team

| Question | Recommendation |
| --- | --- |
| Final game name | DECIDED (D-075): **Creature Cinema Tycoon** |
| Plot model | PROPOSED (D-015): shared server, 6 plots, server size 6, so visiting is built in. Already in code; one number in `Config.luau` to change |
| Hours per week per person, MVP target date | About 100 to 155 team hours since build mode became the core; see docs/02-STUDIO-PROCESS.md |
