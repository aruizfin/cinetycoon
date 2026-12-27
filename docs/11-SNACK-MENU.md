# Snack menu and who buys snacks

**Status: DECIDED (D-032), 2026-12-06.** Andres's playtest feedback
(2026-12-06): "I don't think all people who buy a ticket go to buy popcorn.
Also there is more food: hot dogs, maybe wings if you got a premium cinema
version, different sizes of popcorn and soda." This plan answers that, and
he picked "Menu in MVP, sizes later" on its decision card. The MVP slice
(section 2) is built on the branch `claude/project-thread-caesqi`; its
Studio test log and score come with its PR (D-026).

> **This changes an earlier plan.** The economy plan (docs/ECONOMY.md
> sections 3 and 9) lists **"more snacks"** as [Release] content, and the
> Game Vision's MVP table has "Snack bar: popcorn by hand". This plan moves
> a **small menu into the MVP**: soda, hot dogs, nachos and wings next to
> popcorn. Nothing decided is undone: the core loop in the Vision already
> says "serve popcorn/drinks", and the economy plan's numbers still hold
> (section 5). **Sizes** and a **premium cinema** stay out of the MVP
> (section 6).

## 1. What Restaurant Tycoon 3 does

| RT3 | What we take |
| --- | --- |
| Guests order dishes from your menu; new dishes unlock as you level up | Guests order from your menu; new items are **bought with cash** in the MVP (level unlocks are [Release], GAME_VISION section 4) |
| Drinks need a **$250 permit** from the Upgrades menu, then drink machines placed in Build Mode ($150 to $1,500) | Soda is the cheap first menu item ($150), bought in **Upgrades**. Machines you place yourself are [Release] |
| Cooking is a short mini-game of moves (mix, knead, fry, chop) | Serving stays one hold of E for any order (D-018). A mini-game per item is [Release] at most |

Sources: [Sportskeeda: RT3 beginner's guide](https://www.sportskeeda.com/roblox-news/restaurant-tycoon-3-a-beginner-s-guide),
[Sportskeeda: how to unlock drinks in RT3](https://widgets.sportskeeda.com/roblox-news/how-unlock-drinks-restaurant-tycoon-3).
Real cinemas: in Fandango's survey, 81% of moviegoers call concessions a key
part of going to the movies, but not every ticket comes with a snack
([Fandango](https://www.fandango.com/movie-news/american-movie-fans-concession-confessions-754559)).

## 2. The plan at a glance

| Piece | Tag | Why |
| --- | --- | --- |
| **Not every guest buys a snack**: 1 in 4 only came for the film, and a guest who wants something you don't sell may skip | [MVP] | Andres's first point; it also makes the menu worth growing |
| **Cravings**: each hungry guest wants one food. On your menu, they buy it; not on it, half take popcorn instead and half buy nothing | [MVP] | "Add hot dogs" visibly brings the hot dog fans: building your menu is a goal |
| **The menu**: popcorn (from the start), soda, hot dog, nachos, wings, each added in the Upgrades panel, then 4 price levels | [MVP] | 20 more things to buy, spread from minute 20 to hour 4 |
| **Soda is the combo drink**: half of food orders add a soda once you sell it | [MVP] | "Popcorn + soda" is the classic order; a cheap first item |
| What players see: the order over each guest in the snack line, "🌭?" over a guest who wanted something you don't sell, the snacks they carry to their seat, a machine on the snack bar per item, "Serve hot dog + soda" on the prompt, "Hot Dog added to the menu!" | [MVP] | D-018: every sale is a small show; the menu must show in the world, not only in a panel |
| Legendary guests always order (never skip), and a new player's guests all want popcorn until their first snack sale | [MVP] | The Pellicano's "CIAK!" is its moment (D-024); the guide's snack step (D-029) must never wait on luck |
| **Sizes** (small, medium, large popcorn and soda), with an upsell choice at the counter | [Release] | See section 6 |
| Snack machines you place in build mode (RT3's drink machines); favourite snack per creature species; items unlocked by cinema level | [Release] | Bigger systems: build mode, species depth, levels |
| **Premium cinema**: a VIP room (recliners, food brought to the seat, premium prices) | [Post-release] | "Premium formats" in the Vision; together with Comfort seats it is [Release] at the earliest |

## 3. The rules [MVP]

1. **Who buys.** When a guest buys a ticket, the server rolls their snack
   order. 25% are not hungry: they walk from the booth to their seat.
2. **Cravings.** Every hungry guest craves one food:
   popcorn 50%, hot dog 24%, nachos 16%, wings 10%.
   - Their craving is on your menu: they order it.
   - It isn't: half order popcorn instead; the other half walk to their seat
     with a "🌭?" over their head (no grumpy face: it isn't your fault yet).
3. **The drink.** When soda is on your menu, half of food orders add a soda.
4. **Always order.** Rare, Epic and Legendary guests are always hungry and
   always settle for popcorn. A save that has never served a snack gets
   only hungry, settling guests, so the guide's snack step (D-029) always has
   a popcorn order.
5. **Serving.** One order is one hold of E (about 0.5 s, D-018) or one job
   for the snack worker, however many items it has. It pays every item's
   price, times the guest's rarity (D-010). The worker's rate counts
   orders: "Serves 5 orders a minute".
6. **Patience.** As before: an order not served within 30 s is given up
   (grumpy face, D-018), and building into the snack line sends the
   newest orders to their seats (D-027).
7. **Server authority.** The roll, the menu levels and every price live on
   the server. The client only shows them; it never sends an order or a
   price. Menu items are ordinary upgrades (`RequestUpgrade`, like staff):
   no new remote and **no save change** (levels live in `profile.upgrades`,
   which older servers keep as they are).

At the start (popcorn only) 56% of guests buy a snack. With every food on
the menu, 75% do, and half of them add a soda.

## 4. The menu [MVP]

Every item but popcorn is added with its first level and gets $1 to $5
pricier with each level after it (5 levels; each costs x1.6 the last).
Popcorn keeps its 10 Popcorn Machine levels ($3 + $1 a level; Config
unchanged).

| Item | Craving | Add it for | Sells for (level 1 to 5) | All 5 levels cost | Bought by the sim at |
| --- | --- | --- | --- | --- | --- |
| 🍿 Popcorn | 50% | On the menu from the start | $3, +$1 a level (10 levels) | about $4.5k | (level 1 at 14:33) |
| 🥤 Soda | combo: half of food orders | $150 | $4 to $8 | $2,371 | 22:15 |
| 🌭 Hot dog | 24% | $500 | $14 to $22 | $7,905 | 26:11 |
| 🧀 Nachos | 16% | $3,000 | $20 to $32 | $47,429 | 71:48 |
| 🍗 Wings (the premium item) | 10% | $25,000 | $32 to $52 | $395,240 | 2:23:54 |

The sim buys in "best payback first" order. A real player will add items
as soon as they can afford them because it looks fun. The sim's `eager`
player does that (soda at 3:57, hot dog at 11:06, nachos at 39:43, wings at
1:36:59) and ends up 6% behind the best-payback player at one hour and 9%
at two, about where the plan before the menu was (3% behind it at two
hours). Its first land tile slips to 22:59. Buying for fun costs a little,
never a lot.

## 5. Economy check

From `lune run tools/economy-sim` (with the menu) and
`lune run tools/economy-sim -- 240 nomenu` (the plan before this one, where
every guest buys a popcorn):

| Minute | Income/min before | With the menu | Earned before | Earned with the menu |
| --- | --- | --- | --- | --- |
| 1 | $92 | $89 | $78 | $74 |
| 5 | $154 | $151 | $581 | $558 |
| 15 | $340 | $340 | $3.2k | $3.2k |
| 30 | $586 | $585 | $10.1k | $10.1k |
| 60 | $1,238 | $1,312 | $36.5k | $37.1k |
| 90 | $1,529 | $1,707 | $79.7k | $83.3k |
| 120 | $1,987 | $2,303 | $135.6k | $143.9k |
| 180 | $2,272 | $2,655 | $266.5k | $295.8k |
| 240 | $2,478 | $2,987 | $411.1k | $464.9k |

| Target (docs/ECONOMY.md section 3) | Before | With the menu | OK? |
| --- | --- | --- | --- |
| First purchase within 1 minute | 0:42 | 0:44 | Yes |
| First land tile at 10 to 20 min | 16:26 | 16:37 | Yes |
| First staff hire at 10 to 20 min | 14:16 | 14:26 | Yes |
| Second screen at 30 to 45 min | 37:55 | 39:17 | Yes |
| Income x10 in the first hour | x13 | x15 | Yes |
| Longest wait in the first 2 hours | 12 min | 11 min | Yes |
| Purchases in 4 hours | 70 | 87 | Better |
| Casual player at 2 h (works half the time) | $1,723/min | $1,939/min | Yes |

**What it does.** The first half hour is unchanged (within 3%): early on
your hands, not the menu, limit snack sales, and fewer guests in the snack
line means you serve the ones who are there. After the snack worker, the
menu adds 6% at one hour and 16 to 21% after two, and wings add a $395k
goal for the 3-to-4-hour stretch, where the economy plan ran out of things
to buy ("biggest risk", section 9 there). The 4th screen is still the
longest save (about 30 minutes, as before).

`tools/showtimes-sim.luau` still sells every guest a popcorn; showtimes
don't change, so it was not re-run.

## 6. What stays out, and why

- **Sizes [Release].** The guest picks, not you, so a size is the same
  hold of E with a different number, and a medium and a large bucket look
  alike on a phone. Price levels already do what sizes would do to your
  income. Sizes earn their place with a choice: "Make it a large?" at the
  counter (more cash, a slower serve). That is a new mechanic to try
  after the MVP playtest, not part of this slice.
- **Premium cinema [Post-release].** A VIP room with recliners and food
  brought to the seat is a new system: premium tickets, waiters, a second
  kind of service. The Vision lists "premium formats" as [Post-release];
  the closest piece, Comfort seats that pay more, is [Release] (D-030).
  Wings ship now as the menu's premium-priced item, which is the part of
  the idea that costs nothing extra.
- **Machines you place [Release].** RT3 makes you place drink machines in
  build mode. It ties the menu to building (pillar "Your cinema"), but it
  needs new build items, rules about where they go, and the worker walking
  between them. In the MVP each item you add shows up as a machine on your
  snack bar by itself. Since D-102 the soda fountain stands at the back beside
  the popcorn machine from the start, with a COMING SOON card on its taps until
  you add soda ([40-BOOTHS-AND-FIRST-CINEMA.md](40-BOOTHS-AND-FIRST-CINEMA.md)).

## 7. Where it lives in the code

| Piece | File |
| --- | --- |
| The menu (items, cravings, prices) and its upgrades (unlock costs, levels) | `src/shared/Config.luau` (`SnackMenu`; `Upgrades` with `category = "Menu"`) |
| The roll, prices and totals (pure, unit tested) | `src/shared/Logic/SnackOrders.luau`, `tests/SnackOrders.spec.luau` |
| Orders on guests (a guest with no order skips the snack line) | `src/shared/Logic/GuestQueue.luau` |
| Rolling, paying, the prompt's text | `src/server/Systems/BoxOffice.luau` |
| Order and "🌭?" bubbles (attributes on the guest; drawn on each client), carried snacks | `src/server/Systems/GuestNpcs.luau`, `src/client/Controllers/SnackBubbleController.luau` |
| Machines on the snack bar | `src/server/Systems/SnackBar.luau`; the machines of the Blender model are pieces of it (`src/shared/BoothMeshes.luau`), the ones drawn from parts are built there |
| Flying snacks on a sale | `src/client/Controllers/ServiceFxController.luau` |
| The Menu section of the Upgrades panel | `src/shared/Logic/UpgradeRows.luau`, `src/client/Ui/UpgradesPanel.luau` |
| `/menu N` dev command (every item to level N) | `src/server/Systems/DevCommands.luau` |

## 8. How we will know it works (Studio test)

On Andres's save (popcorn level 2, so $5 a popcorn). Write down his cash
first and put it back with `/setcash` at the end; never `/resetdata` (it
wipes his test layout). The new-player rule (a save that never served a
snack always orders) is covered by the unit tests, not by this save.

| Step | Do | Pass when |
| --- | --- | --- |
| S1 | Watch two shows with only popcorn on the menu | About 4 guests in 9 walk from the booth straight to their seat (anything from 35% to 75% of 20 guests is fine); the rest queue at the snack bar with 🍿 over their heads. The prompt says "Serve popcorn", and "Serve snacks" while nobody waits |
| S2 | Open Upgrades | Three sections: Counters, Menu, Staff. The Menu header says "56% of guests buy a snack". Soda, Hot Dog, Nachos and Wings say "Not on menu", what they bring ("$14 each, 18% of guests want one"; soda "$4 each, 50% of orders add one") and ADD at $150, $500, $3,000, $25,000 |
| S3 | ADD Soda, then Hot Dog | "Soda added to the menu!" and "Hot Dog added to the menu!"; a soda fountain and a hot dog roller appear on the snack bar next to the popcorn machine; the header says 65%; both rows turn into price rows (Lv 1, BUY) |
| S4 | Serve a few orders by hand | Bubbles show orders like 🌭, 🍿🥤, 🌭🥤; the prompt names the front order ("Serve hot dog + soda"); bits of that food pop while you hold E; each item flies to the guest, who carries it to their seat (two items: one in each hand); cash goes up by the order's total (hot dog $14, soda $4, popcorn $5) |
| S5 | Watch for guests who want nachos or wings | Some walk past the snack bar with "🧀?" or "🍗?" over their head for about 3 s; others settle for popcorn |
| S6 | `/legendary` | The Pellicano always orders; its bubble sits above its LEGENDARY label; it pays 15 times the order's total and holds the items in its wing tips |
| S7 | `/staff 1` for a minute, then `/staff 0` if he had no staff | The snack worker serves whole orders; the "N orders" bubble over the bar counts orders |
| S8 | `/menu 5`, then `/menu 0` | All four machines show, the header says 75%; then they go (the popcorn machine stays) and it says 56% |
| S9 | Move the snack bar in build mode (and back) | Its machines move with it; the prompt still names the order |
| S10 | Put his cash back | `/setcash` to the amount from the start |

## 9. Expected score

Plans get no score on the scoreboard (D-026); this is a guess to check in
Studio. **About 6/10**: it makes the snack bar a real concession stand and
gives 20 new goals, and guests choosing what they want makes them feel
alive (pillar "Creature chaos", cheaply). It stays a 6 because serving is
the same hold of E for every order, and the icons are emoji until the
UI look work replaces them.

DECISION (D-032, DECIDED): A small snack menu is [MVP]: popcorn, soda, hot dogs, nachos and wings, each added in the Upgrades panel and then priced up in 4 levels. 25% of guests buy no snack; each hungry guest craves one food and buys it if you sell it (else half take popcorn); half of food orders add a soda. Sizes [Release], a premium cinema [Post-release]. Numbers in docs/11-SNACK-MENU.md; no save change.
