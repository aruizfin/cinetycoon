# Catalog expansion: many more things to build

**Status: wave 1 merged, wave 2 built (D-043), 2026-12-07.** The counters'
styles are DECIDED (Andres's card, option A, 2026-12-07 04:50 UTC); the item
list stays PROPOSED until Andres has played with it. Wave 1 (30 items, the
Lights tab, chips, counter styles, card pictures, save v8) is
[PR #42](https://github.com/aruizfin/cinetycoon/pull/42), merged on
2026-12-07. Wave 2 (30 more items: 95 in all, the screen and projector in
styles too, bigger card pictures, save v9) is
[PR #48](https://github.com/aruizfin/cinetycoon/pull/48). From Andres's playtest on
2026-12-07: "I can only put 1 counter and there is only one type of them. We
need even more types of everything: seats, counters, lamps, tables, floors
... at least have a list ready, or a thread working fully on it ... and
Blender working on them." This page is that list, how players will browse
it, what to do about the one counter, and the order we build it in.

It builds on [09-BUILD-CATALOG.md](09-BUILD-CATALOG.md) (D-030: paint and
the 33-item MVP catalog) and follows the art contract in
[06-BUILD-ITEMS.md](06-BUILD-ITEMS.md). Numbering agreed with the other
threads on 2026-12-07: D-043, this page (docs/21) and save v7, which
became v8 when the floors PR (#43, D-044) merged first and took v7.

## 1. What the big building tycoons do

| Game | How big | How you browse it | What we take |
| --- | --- | --- | --- |
| Restaurant Tycoon 3 | About 745 build items in 23 categories: tables 42, chairs 38, lights 40, nature 51, signs 33, art 33, fun 30, doors 29, windows 24, walls 23, roofs 13, floors 12. Prices $3 to $2,750 | 4 sections, then categories; Paint changes colour and material of most items | A long tail of cheap items plus a few expensive showpieces; decor feeds the restaurant's rating |
| Retail Tycoon 2 | Checkout counters, many kinds of shelves, decor (plants, benches, bins, vending machines), lights | Store grows by adding more checkouts and hiring cashiers for them | Growth comes from more service points plus more staff (section 4) |
| Welcome to Bloxburg | Thousands of objects | Two levels: a section (structure, furniture, decor, landscaping...), then a sub-category | Tabs plus sub-groups, a picture on every card |

**Lessons for us.**

1. **Variety is shape times paint.** We already have paint (16 colours x 9
   materials = 144 looks per item, D-030), so every new item must be a new
   **shape**. We never add "Blue Sofa": that is the sofa, painted.
2. **Two levels of browsing.** A handful of tabs and, under each, a row of
   sub-group chips. Every card has a picture.
3. **Most items are decor.** In RT3 decor pays back through the restaurant's
   rating. Ours is Atmosphere [Release] (D-030); until then decor is looks
   only, which is fine: looks are why players build and share.
4. **Growth needs more service points and more staff** (RT2's checkouts,
   RT3's ovens and chefs). That is the counter question, section 4.
5. **Cheap items for everyone, expensive showpieces for later.** RT3 sells
   lights up to $2,400 and chairs up to $1,950. Our economy runs out of
   things to buy at about 3.5 hours (ECONOMY.md section 3), so $2.5k to $50k
   showpieces are useful late goals.

Sources: [RT3 wiki, Build Mode](https://rt3.fandom.com/wiki/Build_Mode),
[RT3 build items list](https://bloxodes.com/wiki/restaurant-tycoon-3/build-items),
[Retail Tycoon 2 beginner's guide](https://deltiasgaming.com/roblox-retail-tycoon-2-a-beginners-guide/),
[RT2 layout guide](https://roblox-retail-tycoon-2-layout-guide.pages.dev/),
[Bloxburg wiki, Build Mode](https://welcome-to-bloxburg.fandom.com/wiki/Build_Mode).

## 2. Rules for every new item

| Rule | Why |
| --- | --- |
| **Original.** Inspired by the genre, never a copy of another game's model, name or look | D-011's rule for creatures holds for items too: copies get games taken down |
| **A new shape, not a new colour.** Colour and material come from Paint | Section 1, lesson 1 |
| **Names of 14 letters at most** | They fit a card (tests/BuildGrid.spec.luau checks it) |
| **Built from parts first**, by the code | Works on day one. Walls and floors built from parts are final art (D-030); seats and decor are good enough to launch. Blender goes to hero items later (section 7) |
| **A card picture for every item** | Section 6 |
| **Seats stay $50 a seat** and bring guests the same way | D-022 and D-030: fancy seats are looks only until Comfort seats [Release] |
| **Phone budget**: decor under about 15 parts, no textures, at most one light each; neon parts instead of extra lights | docs/15-PERFORMANCE.md and the art pipeline's phone targets |
| **Each wave bumps the save version** (W1 = v8, W2 = v9) | An older server refuses a newer save instead of dropping items it does not know (06-BUILD-ITEMS.md section 4) |

**Honest flag: the 200-item cap.** More kinds of decor fill a cinema's 200
items faster (the showcase cinema already uses 162). The cap stays for now.
A [Release] candidate: the cap grows with land (for example 120 + 20 per
land tile, 440 at 16 tiles), only after a phone performance test.

## 3. The catalog at a glance

Today the game has 35 things to build. Waves 1 and 2 [MVP] bring it to 95,
and the [Release] list to 160.

| Tab | Today | W1 [MVP] | W2 [MVP] | After W2 | [Release] | After Release |
| --- | --- | --- | --- | --- | --- | --- |
| Counters | 2 | +4 | +3 | 9 | +5 | 14 |
| Seating | 8 | +6 | +4 | 18 | +5 | 23 |
| Screens | 2 | +1 | +2 | 5 | +5 | 10 |
| Walls | 11 | +6 | +7 | 24 | +6 | 30 |
| Floors | 6 | +3 | +5 | 14 | +8 | 22 |
| Lights | 1 | +4 | +3 | 8 | +9 | 17 |
| Decor | 5 | +6 | +6 | 17 | +27 | 44 |
| **All** | **35** | **+30** | **+30** | **95** | **+65** | **160** |

**W1** and **W2** are the [MVP] waves (section 8). Items in _italics_ are in
the game today. "Release" items wait for a later update: most are looks
only and just need building, and a few need a system first (self-serve
counters, ceilings, the Big Screen, pictures on posters). Prices are first
guesses, tuned in playtests like every other price.

## 4. The counter question (D-027)

**DECIDED: option A** (Andres's decision card "Styles now, more counters
later", 2026-12-07 04:50 UTC). Built in wave 1.

**Today (D-027, DECIDED):** every cinema has exactly 1 Ticket Booth and 1
Snack Bar; you move them, never sell them. D-022 gives each counter one
staff member, trained from level 1 to 10.

**What the numbers say.** A level-10 cashier sells 51 tickets a minute and
a level-10 snack worker serves 41 orders a minute (Config). A full cinema
(4 screens, 96 seats) brings about 77 guests and about 58 snack orders a
minute. So one Snack Bar becomes the limit once a cinema has 3 or 4 full
screens and the whole menu (about 2 to 4 hours in), and the Ticket Booth a
little after that. (Since D-068, level 10 staff sell 80 tickets and serve 61
orders a minute, so one counter of each keeps up with 4 full screens; a 2nd
counter matters again when screens 5 and 6 come at [Release].) Before then,
training your staff is the limit, as
planned.

| Option | What it means | Tag | Cost | Changes |
| --- | --- | --- | --- | --- |
| **A. Styles now, more counters later (recommended)** | Keep exactly 1 of each counter, but in 5 to 6 styles each that swap in place. A 2nd Ticket Booth and a 2nd Snack Bar, each with its own staff member, come at Release, unlocked with Screen 3 | Styles [MVP], extra counters [Release] | Styles are part of W1 and W2 | Nothing decided changes now |
| B. More counters now | The 2nd Ticket Booth and Snack Bar (unlocked with Screen 3, each with its own cashier or snack worker) in the MVP; guests pick the shorter line | [MVP] | About 2 more days, plus an economy re-run | **Changes D-027 (exactly 1 of each) and D-022 (one cashier, one snack worker)**; touches staff, lines, the guide and the Upgrades menu that is being redesigned now |
| C. Any number, Retail Tycoon 2 style | Place as many counters as you like; each needs staff | [Post-release] at the earliest | A rework of staff and the economy | Changes D-022 and D-027 |

**Why A.** It answers "only one type" this week at almost no risk. Extra
counters are a real system (staff per counter, a line per counter, which
line a guest picks, the economy), and they are best built after the menu
redesign lands and with the economy simulation re-run. They also solve a
problem players only meet after 2 hours or more.

**How styles work.**

* The Ticket Booth comes as Classic, Retro Kiosk, Glass Booth, Marquee
  Booth, Neon Booth and Golden Booth; the Snack Bar as Classic, Candy Stand,
  Diner Counter, Neon Snacks and Golden Bar.
* Every style is the same size as its base (Ticket Booth 4 x 2 cells, Snack
  Bar 4 x 3 since D-102), with the same line, prompt, staff and snack
  machines. Only the look changes: since D-102 all nine are the same two
  Blender models in their own colours
  ([40-BOOTHS-AND-FIRST-CINEMA.md](40-BOOTHS-AND-FIRST-CINEMA.md)).
* You still have exactly one of each. A style's card says **SWAP**: aim at
  your counter and it changes in place, keeping its spot and paint, for the
  difference in price (swapping back pays that difference back, like doors
  and walls, D-031).
* Screens get styles the same way in W2 (Curtain Screen first): same size,
  same 24 seats, up to 4 screens as before; a style costs a fixed amount on
  top of that screen's price. A swap takes no new land, so a cinema with one
  screen can swap a style onto it without the land a 2nd screen needs (PR 48
  test, finding 1); the style you have still shows that land.

## 5. The catalog, tab by tab

### Counters (2 today, +4 in W1, +3 in W2, +5 at Release)

| Chip | Item | Id | Cells | Price | What it is | When |
| --- | --- | --- | --- | --- | --- | --- |
| Tickets | _Ticket Booth_ | `ticket_booth` | 4x2 | Free | The classic booth every cinema starts with | today |
| Tickets | Retro Kiosk | `ticket_retro` | 4x2 | $750 | 1950s kiosk: rounded roof, chrome trim, round window | **W1** |
| Tickets | Glass Booth | `ticket_glass` | 4x2 | $2,500 | Glass front in a brass frame, BOX OFFICE sign | **W1** |
| Tickets | Marquee Booth | `ticket_marquee` | 4x2 | $6,000 | A lettered marquee board ringed with bulbs | **W2** |
| Tickets | Neon Booth | `ticket_neon` | 4x2 | $12,000 | Dark booth outlined in pink and blue neon | **W2** |
| Tickets | Golden Booth | `ticket_gold` | 4x2 | $30,000 | Gold and marble, a star on top: the late-game flex | Release |
| Snacks | _Snack Bar_ | `snack_bar` | 4x3 | Free | The classic snack bar | today |
| Snacks | Candy Stand | `snack_candy` | 4x3 | $750 | Striped awning and candy jars | **W1** |
| Snacks | Diner Counter | `snack_diner` | 4x3 | $2,500 | Chrome and red stripes, 50s diner | **W1** |
| Snacks | Neon Snacks | `snack_neon` | 4x3 | $12,000 | Neon-lit modern bar | **W2** |
| Snacks | Golden Bar | `snack_gold` | 4x3 | $30,000 | Gold and marble | Release |
| Self-serve | Ticket Kiosk | `kiosk_ticket` | 1x1 | $5,000 | Sells tickets by itself, slowly (no staff) | Release |
| Self-serve | Soda Fountain | `soda_fountain` | 2x1 | $8,000 | Guests pour their own soda (frees the snack line) | Release |
| Self-serve | Candy Wall | `candy_wall` | 4x1 | $15,000 | Guests grab candy on the way in: + $ per guest | Release |

### Seating (8 today, +6 in W1, +4 in W2, +5 at Release)

| Chip | Item | Id | Cells | Price | What it is | When |
| --- | --- | --- | --- | --- | --- | --- |
| Rows | _Seat_ | `seat` | 2x2 | $50 | Basic cinema seat | today |
| Rows | _Row of 2 Seats_ | `seat_pair` | 4x2 | $100 |  | today |
| Rows | _Row of 4 Seats_ | `seat_row` | 8x2 | $200 |  | today |
| Rows | _Row of 6 Seats_ | `seat_row_6` | 12x2 | $300 |  | today |
| Rows | Row of 8 Seats | `seat_row_8` | 16x2 | $400 | Three rows fill a screen's 24 seats | **W1** |
| Rows | Classic Seat | `seat_classic` | 2x2 | $50 | Old movie palace: velvet, carved wood arms, curved top | **W1** |
| Rows | Classic Row | `seat_classic_row` | 8x2 | $200 | 4 classic seats | **W1** |
| Rows | Stadium Seat | `seat_stadium` | 2x2 | $50 | Modern: tall back, headrest, cup holders | **W1** |
| Rows | Stadium Row | `seat_stadium_row` | 8x2 | $200 | 4 stadium seats | **W1** |
| Comfy | _Love Seat_ | `loveseat` | 4x2 | $100 |  | today |
| Comfy | _Cinema Sofa_ | `sofa` | 6x2 | $150 |  | today |
| Comfy | _Recliner_ | `recliner` | 2x3 | $50 |  | today |
| Comfy | Love Pod | `love_pod` | 4x3 | $100 | Curved shell with a hood, for 2 | **W1** |
| Comfy | Recliner Row | `recliner_row` | 6x3 | $150 | 3 recliners joined, VIP style | **W2** |
| Comfy | Cinema Bed | `cinema_bed` | 4x4 | $100 | Double bed with pillows, 2 guests sit up | **W2** |
| Comfy | Royal Throne | `throne` | 2x2 | $50 | Tall gold-trimmed throne | Release |
| Fun | _Beanbag_ | `beanbag` | 2x2 | $50 |  | today |
| Fun | Bench Row | `bench_row` | 8x2 | $200 | Backless padded bench for 4 on steel legs | **W2** |
| Fun | Gamer Chair | `gamer_chair` | 2x2 | $50 | Racing-style chair on a swivel base, wings and a neck pillow | **W2** |
| Fun | Kiddie Chair | `kiddie_chair` | 2x2 | $50 | Small round chair with animal ears | Release |
| Fun | Bean Couch | `bean_couch` | 4x2 | $100 | A long beanbag for 2 | Release |
| Fun | Floor Cushion | `floor_cushion` | 2x2 | $50 | Big pillow on the floor | Release |
| Fun | Retro Car | `retro_car` | 6x4 | $100 | Drive-in car, 2 guests in the front seat | Release |

### Screens (2 today, +1 in W1, +2 in W2, +5 at Release)

| Chip | Item | Id | Cells | Price | What it is | When |
| --- | --- | --- | --- | --- | --- | --- |
| Screens | _Cinema Screen_ | `screen` | 20x1 | Free, then $2.5k / $12k / $40k | Up to 4 | today |
| Screens | Curtain Screen | `screen_curtain` | 20x1 | +$1,500 on that screen's price | Velvet drapes and a gold valance | **W2** |
| Screens | Marquee Screen | `screen_marquee` | 20x1 | +$4,000 | Gold frame lined with bulbs | Release |
| Screens | Neon Screen | `screen_neon` | 20x1 | +$8,000 | Neon frame | Release |
| Screens | Big Screen | `big_screen` | 28x1 | tbd | Shows to 36 seats, needs more land (economy change) | Release |
| Projectors | _Projector_ | `projector` | 2x2 | $150 |  | today |
| Projectors | Old Projector | `projector_retro` | 2x2 | $600 | Big twin reels on arms, brass | **W2** |
| Projectors | Laser Box | `projector_laser` | 2x2 | $2,000 | Sleek modern projector, blue beam | Release |
| Sound | Speaker Tower | `speaker` | 2x1 | $120 | Tall speaker cabinet beside the screen | **W1** |
| Sound | Subwoofer | `subwoofer` | 2x2 | $90 | Big bass box | Release |

### Walls (11 today, +6 in W1, +7 in W2, +6 at Release)

| Chip | Item | Id | Cells | Price | What it is | When |
| --- | --- | --- | --- | --- | --- | --- |
| Walls | _Wall_ | `wall` | 4x1 | $15 |  | today |
| Walls | _Short Wall_ | `wall_short` | 2x1 | $8 |  | today |
| Walls | _Half Wall_ | `wall_half` | 4x1 | $10 |  | today |
| Walls | Panel Wall | `wall_panel` | 4x1 | $25 | Wood panels under a rail (wainscot) | **W1** |
| Walls | Film Wall | `wall_film` | 4x1 | $30 | A black film strip with sprocket holes along it | **W2** |
| Walls | Neon Wall | `wall_neon` | 4x1 | $40 | A neon line along it | Release |
| Walls | Poster Wall | `wall_poster` | 4x1 | $45 | A framed PREMIERE poster on both faces | **W2** |
| Doors | _Doorway_ | `doorway` | 4x1 | $30 |  | today |
| Doors | _Wide Doorway_ | `doorway_wide` | 6x1 | $45 |  | today |
| Doors | _Curtain Door_ | `curtain_doorway` | 6x1 | $50 |  | today |
| Doors | Exit Door | `door_exit` | 4x1 | $40 | Doorway with a lit green EXIT sign | **W1** |
| Doors | Sliding Doors | `door_sliding` | 6x1 | $80 | Glass doors slid open (lobby entrance) | **W1** |
| Doors | Arch Doorway | `door_arch` | 6x1 | $70 | Doorway with an arch and a keystone | **W2** |
| Doors | VIP Door | `door_vip` | 6x1 | $120 | Gold frame and a VIP sign | **W2** |
| Doors | Grand Entrance | `marquee_front` | 16x1 | $1,000 | A cinema front: your cinema's name in lights, the film that is on, two towers with posters | D-102 |
| Doors | Bead Curtain | `door_beads` | 4x1 | $35 | Strings of beads you walk through | Release |
| Windows | _Window Wall_ | `window_wall` | 4x1 | $25 |  | today |
| Windows | _Glass Wall_ | `glass_wall` | 4x1 | $30 |  | today |
| Windows | Round Window | `window_round` | 4x1 | $35 | Two porthole windows | Release |
| Windows | Slim Window | `window_slim` | 2x1 | $20 | Tall narrow window with white bars | **W2** |
| Windows | Shop Window | `window_shop` | 6x1 | $60 | Big glass over a low sill, with an awning | Release |
| Railings | _Velvet Rope_ | `rope_barrier` | 4x1 | $20 |  | today |
| Railings | Glass Railing | `railing_glass` | 4x1 | $35 | Waist-high glass, brass top rail (balconies) | **W1** |
| Railings | Brass Railing | `railing_brass` | 4x1 | $30 | Brass posts and two rails (balconies) | **W1** |
| Railings | Queue Belt | `queue_belt` | 4x1 | $20 | Steel posts with a fabric belt | **W2** |
| Railings | Hedge | `hedge` | 4x1 | $30 | Clipped green hedge | **W2** |
| Railings | Picket Fence | `picket_fence` | 4x1 | $25 | White wooden fence (outdoor) | Release |
| Pillars | _Pillar_ | `pillar` | 1x1 | $10 |  | today |
| Pillars | Round Column | `column_round` | 1x1 | $30 | Round pillar, gold foot and cap | **W1** |
| Pillars | Grand Column | `column_grand` | 2x2 | $90 | Big column with a carved top | Release |
| Stairs | _Stairs_ | `stairs` | 3x8 | $250 | (floors thread owns stairs) | today |

### Floors (6 today, +3 in W1, +5 in W2, +8 at Release)

| Chip | Item | Id | Cells | Price | What it is | When |
| --- | --- | --- | --- | --- | --- | --- |
| Carpet | _Carpet_ | `carpet` | 2x2 | $5 |  | today |
| Carpet | _Big Carpet_ | `carpet_big` | 8x8 | $80 |  | today |
| Carpet | Red Runner | `runner_red` | 2x4 | $25 | Red carpet strip with gold edges (drag a line) | **W1** |
| Wood | _Wood Floor_ | `floor_wood` | 2x2 | $5 |  | today |
| Wood | _Big Wood Floor_ | `floor_wood_big` | 8x8 | $80 |  | today |
| Stone | _Tile Floor_ | `floor_tiles` | 2x2 | $5 |  | today |
| Stone | _Big Tile Floor_ | `floor_tiles_big` | 8x8 | $80 |  | today |
| Stone | Marble Floor | `floor_marble` | 2x2 | $8 | Polished marble | **W1** |
| Stone | Big Marble | `floor_marble_big` | 8x8 | $128 |  | **W1** |
| Stone | Stone Floor | `floor_stone` | 2x2 | $6 | Slate | **W2** |
| Stone | Big Stone | `floor_stone_big` | 8x8 | $96 |  | **W2** |
| Stone | Concrete | `floor_concrete` | 2x2 | $4 | Modern grey | Release |
| Stone | Big Concrete | `floor_concrete_big` | 8x8 | $64 |  | Release |
| Carpet | Aisle Lights | `aisle_lights` | 1x4 | $16 | Floor strip with little lights (drag a line) | **W2** |
| Outdoor | Grass | `floor_grass` | 2x2 | $4 | For gardens and an outdoor cinema | **W2** |
| Outdoor | Big Grass | `floor_grass_big` | 8x8 | $64 |  | **W2** |
| Outdoor | Cobbles | `floor_cobbles` | 2x2 | $4 |  | Release |
| Outdoor | Big Cobbles | `floor_cobbles_big` | 8x8 | $64 |  | Release |
| Outdoor | Sand | `floor_sand` | 2x2 | $3 | Beach cinema | Release |
| Outdoor | Big Sand | `floor_sand_big` | 8x8 | $48 |  | Release |
| Outdoor | Play Mat | `play_mat` | 2x2 | $4 | Soft rubber for a kids' corner | Release |
| Stone | Checker Floor | `floor_checker` | 2x2 + 8x8 | $6 / $96 | Needs a picture (texture) upload | Release |

### Lights (1 today, +4 in W1, +3 in W2, +9 at Release)

| Chip | Item | Id | Cells | Price | What it is | When |
| --- | --- | --- | --- | --- | --- | --- |
| Lamps | _Lamp_ | `lamp` | 1x1 | $35 | (moves here from Decor) | today |
| Lamps | Marquee Post | `marquee_post` | 1x1 | $80 | A post with a column of bulbs | **W1** |
| Lamps | Spotlight | `spotlight` | 2x2 | $250 | Searchlight on a stand, aimed at the sky | **W1** |
| Lamps | String Lights | `string_lights` | 4x1 | $60 | Bulbs on a wire between posts (drag a line) | **W1** |
| Lamps | Studio Light | `studio_light` | 2x2 | $150 | Film-set lamp on a tripod | Release |
| Lamps | Lava Lamp | `lava_lamp` | 1x1 | $60 |  | Release |
| Lamps | Neon Tube | `neon_tube` | 1x1 | $45 | A standing neon bar (paint its colour) | Release |
| Lamps | Floor Uplight | `uplight` | 1x1 | $40 | Small light that shines up a wall | Release |
| Wall | Wall Sconce | `wall_sconce` | 1x1 | $45 | A lamp that hugs the wall behind it | **W1** |
| Signs | Exit Sign | `exit_sign` | 2x1 | $40 | Glowing green EXIT on the wall | **W2** |
| Signs | Tickets Sign | `sign_tickets` | 2x1 | $90 | Neon TICKETS | **W2** |
| Signs | Snacks Sign | `sign_snacks` | 2x1 | $90 | Neon SNACKS | **W2** |
| Signs | Enjoy Sign | `sign_enjoy` | 2x1 | $90 | Neon ENJOY THE SHOW | Release |
| Signs | Neon Star | `neon_star` | 2x1 | $150 | A neon star on the wall | Release |
| Ceiling | Chandelier | `chandelier` | 2x2 | $1,500 | Needs ceilings (with roofs) | Release |
| Ceiling | Disco Ball | `disco_ball` | 1x1 | $400 | Needs ceilings (with roofs) | Release |
| Ceiling | Pendant Lamp | `pendant` | 1x1 | $90 | Needs ceilings (with roofs) | Release |

### Decor (5 today, +6 in W1, +6 in W2, +27 at Release)

| Chip | Item | Id | Cells | Price | What it is | When |
| --- | --- | --- | --- | --- | --- | --- |
| Posters | _Film Poster_ | `poster` | 1x1 | $25 |  | today |
| Posters | _Now Showing_ | `now_showing` | 2x1 | $60 |  | today |
| Posters | Wall Poster | `wall_poster_small` | 2x1 | $40 | Framed film poster that hugs a wall | **W2** |
| Posters | Admit One | `admit_one` | 2x1 | $90 | Giant ticket stub sign | Release |
| Posters | Poster Box | `poster_box` | 2x1 | $300 | Lit poster that changes film every few seconds | Release |
| Posters | Menu Board | `menu_board` | 2x1 | $150 | Shows your snack menu and prices | Release |
| Posters | Standee | `standee` | 2x1 | $150 | Cardboard cut-out of a film star (needs pictures) | Release |
| Plants | _Plant_ | `plant` | 1x1 | $20 |  | today |
| Plants | Palm Plant | `palm` | 1x1 | $40 | Potted palm | **W1** |
| Plants | Cactus | `cactus` | 1x1 | $25 |  | Release |
| Plants | Flower Pot | `flower_pot` | 1x1 | $20 |  | Release |
| Plants | Topiary | `topiary` | 1x1 | $45 | Two clipped balls on a stem | **W2** |
| Plants | Planter Box | `planter` | 2x1 | $35 | Flowers in a long box | Release |
| Plants | Lobby Tree | `lobby_tree` | 2x2 | $120 | Indoor tree | Release |
| Tables | Cafe Table | `cafe_table` | 2x2 | $60 | Round table with 2 chairs (decor: guests don't sit) | **W1** |
| Tables | Coffee Table | `coffee_table` | 4x2 | $45 | Low table for a lounge | **W1** |
| Tables | Side Table | `side_table` | 1x1 | $25 | Small table between recliners | **W1** |
| Tables | High Table | `high_table` | 2x2 | $70 | Bar table with 2 stools | Release |
| Tables | Picnic Table | `picnic_table` | 4x4 | $90 | Outdoor | Release |
| Fun | _Giant Popcorn_ | `giant_popcorn` | 2x2 | $75 |  | today |
| Fun | Giant Soda | `giant_soda` | 2x2 | $90 | Cup with a straw, pairs with the popcorn | Release |
| Fun | Film Reel | `film_reel` | 2x1 | $150 | Giant standing film reel | **W1** |
| Fun | Clapperboard | `clapperboard` | 2x1 | $150 | Giant clapperboard: CIAK! | **W2** |
| Fun | Film Camera | `film_camera` | 2x2 | $300 | Old movie camera on a tripod | Release |
| Fun | Director Chair | `director_chair` | 2x2 | $120 | Canvas chair and a megaphone | Release |
| Fun | Star Trophy | `star_trophy` | 2x2 | $2,500 | Golden star on a pedestal | **W2** |
| Fun | Arcade Machine | `arcade` | 2x2 | $600 | Glowing game cabinet | **W2** |
| Fun | Gumball Jar | `gumball` | 1x1 | $70 |  | Release |
| Fun | Popcorn Cart | `popcorn_cart` | 2x2 | $400 | Old-time cart (decor now) | **W2** |
| Fun | Claw Machine | `claw_machine` | 2x2 | $800 | Plush toys under glass | Release |
| Fun | Photo Booth | `photo_booth` | 2x3 | $900 | Curtained booth | Release |
| Fun | Jukebox | `jukebox` | 1x1 | $500 |  | Release |
| Fun | Fish Tank | `fish_tank` | 2x1 | $1,200 |  | Release |
| Fun | Ball Pit | `ball_pit` | 4x4 | $700 | Kids' corner | Release |
| Fun | Display Case | `display_case` | 2x1 | $1,500 | Glass case with a golden reel | Release |
| Fun | Fountain | `fountain` | 4x4 | $5,000 | Lobby fountain with water | Release |
| Fun | Gold Pellicano | `gold_pellicano` | 2x2 | $50,000 | The Legendary as a golden statue | Release |
| Fun | Cinema Organ | `cinema_organ` | 4x2 | $25,000 | Old theatre organ (Blender) | Release |
| Care | _Bin_ | `bin` | 1x1 | $10 |  | today |
| Care | Wet Floor Sign | `wet_floor` | 1x1 | $15 | Yellow warning sign | **W1** |
| Care | Recycle Bins | `recycle_bins` | 2x1 | $30 | Three coloured bins | Release |
| Care | Water Fountain | `water_fountain` | 1x1 | $60 | Drinking fountain | Release |
| Care | Snack Machine | `snack_machine` | 2x1 | $400 | Vending machine (decor now, sells by itself at Release) | Release |
| Care | Drink Machine | `drink_machine` | 2x1 | $400 | Vending machine (decor now) | Release |

## 6. Browsing: tabs, chips and card pictures

* **Tabs:** Counters, Seating, Screens, Walls, Floors, **Lights** (new),
  Decor, then Paint. The Lamp moves from Decor to Lights.
* **Chips** under the tabs: ALL, then the tab's groups (the Chip column
  above, for example Seating: ALL, ROWS, COMFY, FUN). The picked chip is
  gold, the others plain, in Luckiest Guy capitals, at least 44 px tall, the
  same look the redesigned menus use (agreed with the menus thread). The
  catalog remembers the last chip of each tab. A tab gets chips once it has
  8 cards or more in 2 groups or more (after wave 1: Seating, Walls, Floors
  and Decor; wave 2 adds Counters and Lights); the drawer grows by the chip
  row, so the cards keep their size on a phone.
* **Card pictures:** a 3D picture of each item, drawn by a tool from the
  very model the game builds (tools/catalog-render), packed into a few
  pictures and uploaded to the game's group once per wave (Andres approves
  the upload, as with the icons, D-035). The 35 items of today get pictures
  too, so every card matches. Until a wave's pictures are uploaded, its
  cards show the item's icon. Wave 1's 65 pictures are drawn on 5 pages
  ([art/cards](../art/cards/README.md), `Logic/CardPictures`), uploaded
  on 2026-12-07. Wave 2's 30 fill page 5's free cells and a 6th page, so page
  5 was uploaded again with page 6, the same day (a unit test keeps a
  redrawn page from keeping its old id). A card shows only the picture's own box, so a wide
  item (a row of seats, a floor) fills the card's width; a badge with no
  price (1/1, FULL) sits where the price goes, so it never shrinks the
  picture (wave 2, from note 3 of the wave 1 test).
  The nine awards (D-093, [24-GOALS.md](24-GOALS.md): won from late goals,
  not for sale, 104 items in all) are on a page of their own, page 7,
  uploaded on 2026-12-25. The Grand Entrance (D-102) makes 105 and takes page
  6's last cell; pages 1, 5 and 6 wait for their upload with the booths drawn
  again.
* **Search and favourites** [Release], once the catalog passes about 120
  items.

## 7. Blender

[Release], after the MVP playtest: the hero items get Blender models, in
this order: the counter styles, the Classic and Stadium seats, the screen
frames, the Gold Pellicano, the Cinema Organ. About 2 to 4 hours each,
made on Andres's PC with the same remote setup as the creature thread, and
imported by the art contract (06-BUILD-ITEMS.md: paint parts as untextured
MeshParts, pivot on the floor, front to -Z). Not before the playtest:
part-built items already work, and every mesh costs phone memory.

## 8. Waves and time

| Wave | What | Tag | Claude's time | Andres's time |
| --- | --- | --- | --- | --- |
| W1 | 30 items (counter styles, seats, lights, tables, floors, railings, doors), the Lights tab, chips, counter swaps, card pictures for all 65 items, save v8 | [MVP] | About 2 days | One OK for the picture upload; a Studio test (about 45 min, or Claude drives it when Studio is free) |
| W2 | 30 items (more counter styles, Curtain Screen, cinema props, signs, doors, windows, floors), card pictures for all 95, save v9 | [MVP] | About 1 day | One OK for the picture upload (pages 5 and 6); a Studio test, about 30 min |
| W3 | About 45 looks-only items (outdoor and drive-in set, showpieces, more styles) | [Release] | About 2 days | Studio test |
| Systems | Self-serve counters, ceiling lights (with roofs), Big Screen, menu board, poster box, standees | [Release] | About 3 to 4 days | Decisions on each |
| Extra counters | Option B or the Release half of option A | [MVP] or [Release] | About 2 days plus the economy re-run | Decision |
| Blender | Hero items | [Release] | 2 to 4 hours each | PC on, Studio import check |

**Expected score for W1: 7/10** for "how much this makes the game good and
popular": building is the core of the game (D-016), and 65 items with
pictures, chips and counter styles turn "a test build" into "a cinema that
looks like mine". Not higher until decor pays back (Atmosphere, [Release])
and the phone check is done.

## 9. Decision

> DECISION (D-043; counter styles DECIDED 2026-12-07 by Andres's card, the
> item list PROPOSED): Grow the build catalog in waves of about 30
> original items: W1 and W2 [MVP] (35 to 95 items), about 65 more at
> [Release] (section 5). Build mode gets a Lights tab, sub-group chips and an
> automatic picture on every card. The Ticket Booth and Snack Bar come in
> styles that swap in place while every cinema keeps exactly one of each
> (D-027 unchanged); a 2nd counter of each, with its own staff, is
> [Release].
