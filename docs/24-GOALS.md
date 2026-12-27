# Next goals after the guide (the NEXT GOAL chip)

**DECIDED (D-054), [MVP].** From Claude's new-player playtest (2026-12-09,
findings 1, 3 and 6) and Andres's card "Yes, and Cashier sells 10/min"
(2026-12-10 08:25 UTC). One PR, one Studio test log on a test store. Save
format v13.

**Amended by D-058 (PROPOSED, 2026-12-23):** "Name your cinema" (+$50) is
now goal 1, so the chain has 25 goals and pays $8,975
([27-CINEMA-NAMES.md](27-CINEMA-NAMES.md)). The table and the sim numbers
below include it.

**Amended by D-079 (DECIDED, 2026-12-25):** "Train your Cleaner to Lv 3"
moved from goal 21 to goal 12, right after "Fill your screen: 24 seats"
(Andres's card "Move it to after goal 11", from Claude's round 3 playtest,
finding 1). Same goals, rewards ($8,975) and save; the goals that were 12
to 20 are now 13 to 21. The table and the sim numbers below have the new
order; section "D-079" has what it changes.

**Amended by D-083 (PROPOSED, 2026-12-25):** two goals you do instead of
buy: "Get 20 guests into one show" (goal 13, +$250) and "Sell 1,000
tickets" (goal 26, +$500), so the chain has 27 goals and pays $9,725; and 8
goals also win a film (a new cinema starts with 6 of the 14,
[34-FILM-UNLOCKS.md](34-FILM-UNLOCKS.md)). The goals that were 13 to 24
are now 14 to 25, the 3rd screen is goal 27. The table and its times below
are the new chain; the sim tables under it are from before (D-079), and
34-FILM-UNLOCKS.md section 4 has the new money.

**Amended by D-093 (2026-12-25), [Release], built early:** the
chain goes on after the 3rd screen: 20 late goals, first the ones that lead
to the 4th screen, then all a cinema can still grow into, then tickets sold.
47 goals pay $43,225; nine of the late ones win an **award** (a golden
statue for your cinema) instead of cash. Goals 1 to 27 are unchanged.
Section "The late goals (D-093)" has them.

**Amended by D-095 (DECIDED 2026-12-26), [Release]:** one more late goal,
"Train your Cleaner to Lv 8" (goal 38, +$1,500), right after the 4th
screen's seats. The chain has 48 goals and pays $44,725; the goals that were
38 to 47 are now 39 to 48. Section "D-095: the Cleaner before Wings" says
why.

**Amended by D-097 (DECIDED on Andres's card "Train staff first",
2026-12-26), [Release]:** the staff the 4th screen needs is trained before
it. Three new goals (Cashier to Lv 8, Cashier to Lv 9, Cleaner to Lv 9) and
D-095's Cleaner goal stand before the 4th screen, which is now goal 40. The
chain has 51 goals and pays $50,225. Section "D-097: staff first, then the
4th screen" says why. The late goals' table has the new order and today's
times.

**Amended by D-100 (DECIDED, 2026-12-27), [MVP]:** the first hour in a new
order, one new thing at a time ([37-EARLY-GAME.md](37-EARLY-GAME.md)), from
Andres's playtest: everything came at once and films and stars came too
easily. Six goals are new ("Sell 25 tickets", "Sell 100 tickets", the first
and the second cinema star, all staff to Lv 3 and to Lv 4), "Earn 3 cinema
stars" and "Train all 3 staff to Lv 5" move before the 3rd screen, and the
films come later. No goal is gone and no id changed. The chain has 57 goals
and pays $53,225. Two goals are at least 8 seconds apart, so each reward can be
read. The two tables of goals below have the new order, numbers and times;
the sections "D-097", "D-095" and "D-079" and the sim tables under them keep
the numbers of their day.

## Why

- **Nothing to aim for after the guide (finding 1).** The 5-step guide
  (D-029) ends about 5 minutes in. After it the playtest had no goal on
  screen: no "what next", no reward for growing. Tycoon games keep new
  players with a short line of goals, each a small win.
- **The first Cashier could not keep up (finding 3).** The starter cinema's
  12 seats bring 9.6 guests a minute (one per seat every 75 s, D-021); a
  level 1 Cashier sold 6 tickets a minute (D-022). Left alone, the cinema
  kept over a third of its seats empty, and idle income was a third of
  active income ($97 against $296 a minute).
- **The guide's build step opened on Counters (finding 6).** You can only
  move or restyle a counter; seats are what you build.

## What changes

| Part | What the player sees | Tag |
| --- | --- | --- |
| 1. NEXT GOAL chip | Top centre, right under the cash: a dark plate in a brass rim (D-104, [14-UI-STYLE.md](14-UI-STYLE.md)) with the goal's icon standing on its left end, "Next goal 3/24", the goal ("Hire a Cleaner"), its reward on a paper ticket stuck on the corner ("+$100") and a bar: gold for a count ("13/16 seats", "Lv 1/3") or, for a goal that is one thing to buy, green for your cash toward its price ("$312 / $400", then "Ready to buy!"). It gets a gold ring while you can pay for the next step | [MVP] |
| 2. Tap to go there | Seats, screens, decorations: build mode on that tab. Land: build mode with "Tap a price tag to buy that land.", the catalog down to its tabs until you tap one (round 4, run 3) and the camera framed so the price tags show, "Fits a screen" first (round 3 playtest, finding 3; docs/05-UI.md 5.6). An upgrade or a hire: the Upgrades or Staff menu at its card, lit up in gold | [MVP] |
| 3. Goal done | The moment a goal is done the server pays its reward. The chip cheers: "Goal done!", a check is stamped on it and the plate lights up green, the reward's coins fly up to the cash, which counts up as they land, a "ka-ching"; then the next goal pops in as "New goal!" Done while the chip is hidden (in a menu or build mode, where most goals get done): a green toast says it at once ("Goal done: Hire a Cleaner! +$100"), and "New goal!" shows when the chip comes back | [MVP] |
| 4. When it hides | While the guide's steps show, in build mode, while a menu is open, and once every goal is done ("Every goal done! Keep growing your cinema."; since D-093 that is weeks in). Toasts sit under it while it shows. It slides right, clear of Roblox's chat window, when they would meet (the chat takes clicks). While you watch a film in its room it folds to its icon ("While a film plays", D-098) | [MVP] |
| 5. The guide hands over | The guide's last card: "You're running a cinema! Your next goal is up top, under your cash." The chip appears with it | [MVP] |
| 6. Build mode opens on Seating | Was Counters (finding 6) | [MVP] |
| 7. Cashier sells 10 a minute | Level 1 sells 10 tickets a minute (was 6), +5 a level as before: 55 at level 10 (was 51). Replaces D-022's number. Since D-068 levels 6 to 10 add +10 each: 80 at level 10 | [MVP] |

## The chain

One goal at a time, always in this order. Every goal is something you do
(build, hire, add, buy), never luck. The chain mixes what grows a cinema
(seats, land, screens, staff) with what keeps its income up (ticket and
popcorn prices, the snack menu), so a player who only follows the chip
still earns well. The times are `lune run tools/economy-sim -- 120 goals
follow`: a player who buys what the chip asks for first, saving up for it
(active: works 80% of each minute; casual: half). They count from joining,
so the first goals can be done during the guide.

| # | Goal | Reward | Film it wins (D-083) | Tap goes to | Active | Casual |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Name your cinema (D-058) | $25 |  | The naming card | 3:30 | 3:30 |
| 2 | **Sell 25 tickets** (new): just sell, with a few dollars to spend as you like | $50 |  | A hint: press Sell ticket at your booth | 4:58 | 4:58 |
| 3 | Reach 16 seats: four more, and the STAFF button comes in | $50 |  | Seating | 6:15 | 6:15 |
| 4 | Hire a Cleaner | $50 |  | Cleaner card | 7:57 | 8:05 |
| 5 | Upgrade Popcorn to Lv 3 | $50 |  | Popcorn card | 8:48 | 8:48 |
| 6 | Upgrade Ticket Booth to Lv 3 | $50 |  | Ticket Booth card | 8:49 | 8:49 |
| 7 | Hire a Cashier | $100 |  | Cashier card | 10:09 | 10:17 |
| 8 | Reach 20 seats | $100 |  | Seating | 11:15 | 11:23 |
| 9 | Buy 3 decorations (bought ones only: the starter's are gifts, D-056) | $50 |  | Decor | 11:16 | 11:24 |
| 10 | Add Soda to the menu | $50 |  | Soda card | 11:25 | 11:33 |
| 11 | Hire a Snack Worker: the third helper, before decorating takes you out of the lobby | $200 |  | Snack Worker card | 13:06 | 13:13 |
| 12 | **Sell 100 tickets** (new) | $100 | The Last Usher | A hint | 13:30 | 13:32 |
| 13 | **Earn your first cinema star** (new; D-082: about $250 of decorations) | $100 |  | Decor | 13:31 | 13:33 |
| 14 | Fill your screen: 24 seats | $150 |  | Seating | 13:31 | 13:33 |
| 15 | Train your Cleaner to Lv 3 | $300 | Night of the Sticky Floor | Cleaner card | 14:18 | 14:24 |
| 16 | Upgrade Ticket Booth to Lv 5 | $300 |  | Ticket Booth card | 15:27 | 15:34 |
| 17 | Buy a land tile (5 owned) | $150 |  | Land | 17:25 | 17:31 |
| 18 | Add Hot Dogs to the menu | $150 |  | Hot Dog card | 18:20 | 18:26 |
| 19 | Train your Cashier to Lv 2 | $350 |  | Cashier card | 18:34 | 18:40 |
| 20 | Own 6 land tiles (the 2nd screen needs 6) | $250 |  | Land | 21:07 | 21:12 |
| 21 | Get 20 guests into one show (D-083: the most seated in one screen at once this session; "Best show: 14/20") | $1,000 | The Butter Did It | A hint: sell tickets yourself or train your Cashier, keep the seats clean | 21:07 | 21:12 |
| 22 | Open a 2nd screen | $750 | Ciak Ciak in Space | Screens | 23:38 | 23:43 |
| 23 | Reach 36 seats | $300 |  | Seating | 23:39 | 23:44 |
| 24 | **Train all 3 staff to Lv 3** (new): what a second room needs | $400 |  | The card of the one furthest behind | 24:58 | 25:05 |
| 25 | **Earn 2 cinema stars** (new): the new room is bare | $400 |  | Decor | 25:08 | 25:15 |
| 26 | Upgrade Ticket Booth to Lv 8 | $400 | One Adult, Please | Ticket Booth card | 27:55 | 28:02 |
| 27 | Own 8 land tiles | $600 |  | Land | 32:03 | 32:09 |
| 28 | Fill 2 screens: 48 seats | $750 | Love in Row F | Seating | 32:04 | 32:10 |
| 29 | **Train all 3 staff to Lv 4** (new) | $600 |  | The card of the one furthest behind | 34:32 | 34:39 |
| 30 | Upgrade Popcorn to Lv 6 | $400 | The Popcorn Heist | Popcorn card | 34:34 | 34:41 |
| 31 | Earn 3 cinema stars (it stood after the 3rd screen) | $1,000 |  | Decor | 35:02 | 35:09 |
| 32 | Train all 3 staff to Lv 5 (it stood after the 3rd screen) | $1,000 |  | The card of the one furthest behind | 40:00 | 40:07 |
| 33 | Own 10 land tiles (the 3rd screen needs 10) | $1,000 |  | Land | 45:38 | 45:45 |
| 34 | Sell 1,000 tickets (D-083: every ticket ever sold, the Cashier's too) | $1,500 | Granny's Grand Prix | Ticket Booth card | 45:38 | 45:45 |
| 35 | Open a 3rd screen | $2,000 |  | Screens | 51:56 | 52:03 |
| | **The first 35** | **$14,725** | **8 films** | | | |
| 36 to 57 | The late goals: the table in "The late goals (D-093)" | $38,500 | 9 awards | | | |

The sim's player never waits, reads or walks, so a person differs a little:
the newcomer bot (37-EARLY-GAME.md, three games) hires the Cleaner at about
7:40, the Cashier at 9:20 and the Snack Worker at 12:20, and opens the 2nd
screen at about 24:00.

- **One new thing per goal**, and never a hire and a new film at once
  (`tests/GoalChain.spec.luau`).
- **Three goals ask for nothing but tickets** (2, 12 and 34): time to look
  around and to spend some money on whatever you like. A 2x Cash owner has
  money before tickets, so they wait longer there.
- **All three helpers come before the first star** (4, 7 and 11). At first
  the Snack Worker stood after the star, at minute 15. Played in real time,
  minutes 11 to 14 were flat, and eleven guests gave up on their snack while
  the player decorated: nobody else was at the snack bar (D-100,
  [37-EARLY-GAME.md](37-EARLY-GAME.md) section 13).
- **The star goal's bar shows the way there**: "165/250 appeal", and every
  decoration moves it (`GoalChain.barOf`). "0/1 stars" stood still while you
  decorated.
- **Every bigger room is followed by the training it needs:** Lv 3 after 36
  seats, Lv 4 after 48, Lv 5 before the land for the 3rd screen. Before D-100
  no goal between the 2nd and the 3rd screen asked for training, and the bot
  spent that half hour with full lines and dirty seats.
- **A star about every quarter of an hour** in the first hour (13, 25, 31):
  something to make between things to buy.
- The long waits are the 10th land tile and the 3rd screen ($12,000), about 6
  minutes of saving each for a player who buys nothing else; the bar shows
  it. In the beta the 3rd screen's wait was 8 and a half.

## The late goals (D-093)

**Why** (the numbers of that day). Round 4 of Claude's playtest (2026-12-25, run 2): a player back
after a night got about $19,000 of offline earnings and finished the rest
of the list, the 3rd screen included, in 5 and a half minutes. "Every goal
done!" showed, the chip went away, and nothing said what comes next: the
4th screen ($40,000, and 4 land tiles for $46,274 before it).

| # | Goal | Reward | Tap goes to | Active | Casual | Casual, 40 min a day | 2x Cash, 40 min a day |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 35 | Open a 3rd screen | $2,000 | Screens | 51:56 | 52:03 | 45:54, day 2 | 36:39, day 1 |
| 36 | Fill 3 screens: 72 seats | $500 | Seating | 51:57 | 52:04 | 45:55, day 2 | 36:39, day 1 |
| 37 | Train your Cleaner to Lv 6 (72 seats bring 57.6 guests a minute; Lv 5 cleans up after 53, Lv 6 after 58) | **Golden Broom** | Cleaner card | 52:28 | 52:37 | 46:23, day 2 | 36:40, day 1 |
| 38 | Add Nachos to the menu | **Golden Nacho** | Nachos card | 53:48 | 53:59 | 46:23, day 2 | 36:40, day 1 |
| 39 | Upgrade Ticket Booth to Lv 10 | $1,000 | Ticket Booth card | 56:14 | 56:33 | 47:46, day 2 | 36:40, day 1 |
| 40 | Train your Cashier to Lv 8 (D-097: sells to a full 3rd room by themselves) | $1,500 | Cashier card | 64:31 | 65:03 | 55:51, day 2 | 37:51, day 1 |
| 41 | Train your Cleaner to Lv 8 (D-095, moved up by D-097: a full 3rd room needs it) | $1,500 | Cleaner card | 67:38 | 68:10 | 58:49, day 2 | 39:11, day 1 |
| 42 | Own 12 land tiles | $1,500 | Land | 73:30 | 74:02 | 64:23, day 2 | 40:01, day 2 |
| 43 | Train your Cashier to Lv 9 (D-097: what the 4th room needs) | $2,000 | Cashier card | 78:48 | 79:21 | 69:25, day 2 | 40:02, day 2 |
| 44 | Train your Cleaner to Lv 9 (D-097: the same) | $2,000 | Cleaner card | 81:00 | 81:33 | 71:31, day 2 | 40:03, day 2 |
| 45 | Get land for a 4th screen (14 tiles) | $2,500 | Land | 92:44 | 93:16 | 80:01, day 3 | 40:38, day 2 |
| 46 | Open a 4th screen | **The Pellicano** | Screens | 110:09 | 110:41 | 89:45, day 3 | 48:05, day 2 |
| 47 | Fill 4 screens: 96 seats | $2,000 | Seating | 110:32 | 111:06 | 90:09, day 3 | 48:16, day 2 |
| 48 | Add Wings to the menu | **Golden Wing** | Wings card | 117:18 | 118:05 | 96:52, day 3 | 51:12, day 2 |
| 49 | Earn all 5 cinema stars | **The Stellina** | Decor | 118:25 | 119:15 | 98:00, day 3 | 51:12, day 2 |
| 50 | Put 10 things on Floor 2 | $2,000 | Build mode on Floor 2, Decor | 118:46 | 119:36 | 98:20, day 3 | 51:22, day 2 |
| 51 | Train all 3 staff to Lv 8 (only the Snack Worker is left, since D-097) | $4,000 | The card of the one furthest behind | 125:49 | 126:55 | 105:22, day 3 | 54:35, day 2 |
| 52 | Own all 16 land tiles | **The Tricheco** | Land | 141:39 | 143:19 | 120:01, day 4 | 61:43, day 2 |
| 53 | Train all 3 staff to Lv 10 (enough for 4 full screens, D-068) | $8,000 | The card of the one furthest behind | 161:14 | 163:11 | 130:46, day 4 | 70:33, day 2 |
| 54 | Upgrade Wings to Lv 5 (the dearest thing in the game) | $10,000 | Wings card | 245:45 | 247:42 | 200:01, day 6 | 98:35, day 3 |
| 55 | Sell 10,000 tickets | **Silver Ticket** | A hint | 245:45 | 247:42 | 200:01, day 6 | 156:43, day 4 |
| 56 | Sell 25,000 tickets | **Gold Ticket** | A hint | 375:15 | 375:27 | 368:40, day 10 | 352:02, day 9 |
| 57 | Sell 100,000 tickets | **Diamond Ticket** | A hint | about 22.5 hours of play | about 22.5 hours | about day 34 |  |
| | **The late 22** | **$38,500 and 9 awards** | | | | | |

Times count minutes played, by a player who buys what the chip asks for
first. "Active" and "Casual" are one long sitting (`lune run
tools/economy-sim -- 400 goals follow`, and `... casual`); "40 min a day"
stops for a night after every 40 minutes and gets its offline earnings
(`-- 480 goals follow casual day=40`; with 2x Cash `-- 480 goals follow
day=40 pass`). Goal 57 is worked out from the pace of 4 full screens (about
77 tickets a minute).

This table has D-100's order, prices and numbers. The older sections below
keep the numbers their goals had then: D-097's goals 34 to 40 are 40 to 46
now.

- **The chip asks for what pays for the 4th screen first:** a full 3rd room,
  a staff that fills it by itself, Nachos. Measured when the late goals came
  (D-093), the 4th screen came 15 to 21 minutes sooner in one long sitting
  than without them; D-097 gives 10 to 12 of those back, so that the screen
  earns from the day it opens.
- **A next step every day.** The free player at 40 minutes a day does
  goals 1 to 31 on day 1, 32 to 44 on day 2, 45 to 51 on day 3, 52 and 53 on
  day 4, and has bought everything that earns money as day 6 begins. Then
  come the ticket goals, for about a month. A 2x Cash owner is through the
  shopping in the middle of day 3.
- **A night buys one big thing** (free player: $15,400 before day 2,
  $27,000 before day 3, $38,900 before day 4, $51,400 from day 7 on).
  Offline earnings pay 5% of what the staff sells alone since D-100 (D-023
  said 20%, still for 4 hours at most): about 10 minutes of play. At 20%,
  with the staff D-100 trains in the first hour, the first night paid
  $61,600 and the next $128,300: six goals were done in the same second on
  day 2 and seven on day 3, nothing left to look forward to.
- **The late rewards are things, not more money:** buying all of goals 36 to
  54 takes about $750,000, and they pay $38,500 back, about 5%.
- **Everything to buy comes before the ticket goals.** In a first version
  "Sell 10,000 tickets" stood in the middle: a daily player waited 75
  minutes on it, a 2x Cash owner 100, with things left to buy.

### Awards

Nine late goals win an award: a golden statue on a marble plinth with a
plaque, for your cinema. They are ordinary Decor items (build mode, Decor
tab, chip "Awards") that no money buys.

| Award | Goal | Plaque |
| --- | --- | --- |
| Golden Broom | 37 | LEAST STICKY FLOOR |
| Golden Nacho | 38 | BIGGEST CHEESE |
| The Pellicano | 46 | BEST PICTURES |
| Golden Wing | 48 | BEST SUPPORTING WING |
| The Stellina | 49 | BRIGHTEST STAR |
| The Tricheco | 52 | THE LANDLORD |
| Silver, Gold and Diamond Ticket | 55, 56, 57 | TICKETS SOLD (10,000, 25,000, 100,000) |

- **Locked until won.** The card is dimmed with "Goal 46", and a tap says
  "Goal 46 wins The Pellicano: Open a 4th screen." Once won it says "Free":
  one to a cinema, moved, turned and painted (its plinth) like any item.
  Once it stands, build mode goes back to browsing: there is no second one.
  Removing it costs nothing and pays nothing; place it again any time.
- **When it is won** a banner shows it turning in the light: YOU WON AN
  AWARD!, its name, what for, "3 of 9 awards", "Later" and "Place it" (build
  mode with the award in hand). It waits while build mode or a menu is
  open; a toast says it at once there. Open one of them while the banner is
  up and it goes at once; after a menu it comes back if it stood for less
  than 3 s. For these goals the chip's reward ticket says "Award", with a
  small picture of the statue.
- **Each adds 100 appeal** (D-082), as much as the priciest decoration:
  the highest appeal goes from 2,140 to 3,040. Five stars never need one.
- **Everybody sees them**: visitors walk past your plinths. That is the
  point of a trophy, and what cash can't do.
- **After the banner** the Build button wears a red "!" until the statue
  stands, and the first BUILD opens on the Awards shelf (D-095, from run 3 of
  the round 4 playtest: the banner goes after 9 seconds). A new statue's
  ghost starts in the lobby, on a spot where it fits.
- The server keeps no list of its own: an award is won while its goal is
  among `profile.goals`, and `Systems/Build` refuses one that is not
  (`NeedsGoal`), in single placements and in drags.
- **One award no goal wins:** the Star Wall (D-103,
  [38-STAR-PHOTOS.md](38-STAR-PHOTOS.md)), won with your first photo of a
  star. It stands first in the Awards group, is not one of the "9 awards" the
  banner counts, and adds what its photos are worth instead of 100.

### D-097: staff first, then the 4th screen

**DECIDED** (Andres's card "Train staff first", 2026-12-26 01:19 UTC),
[Release]. It changes the order of D-093 and moves D-095's goal.

The 4th screen and its land cost $86,274, the biggest thing a player saves
for, and with nobody helping it earned nothing. The staff was the limit, not
the seats. Measured with the game's own server code, the staff walking and
nobody helping (the showcase cinema, tickets a minute and dollars a minute
from ordinary guests, 15 minutes each, the first 5 left out):

| When the 4th screen opens | Cashier / Snack Worker / Cleaner | 3 screens | 4 screens |
| --- | --- | --- | --- |
| D-093's order | Lv 5 / 5 / 6 | 30.0, $198 | 30.0, $197 |
| All three to Lv 8 first | Lv 8 / 8 / 8 | 57.5, $380 | 57.5, $375 |
| **D-097** | **Lv 9 / 5 / 9** | **57.5, $344** | **68.2, $397** |
| Later, all Lv 9 | Lv 9 / 9 / 9 | 57.6, $379 | 66.3, $430 |

- **Lv 8 alone is not enough:** a level 8 Cashier sells 60 a minute and three
  full screens already bring 57.6. At Lv 9 the Cashier sells 70.
- **The Snack Worker is not what the 4th screen waits for:** their level
  changes what guests spend, not how many come. Both others to Lv 9 costs
  $53,466 from where goal 33 leaves them, less than all three to Lv 8
  ($60,174).
- **For money alone the Snack Worker is the better buy.** With the menu a
  player has by then (Ticket Booth 10, Popcorn 10, Soda 5, Hot Dog 4), 4
  screens and nobody helping, the Snack Worker from Lv 5 to 8 adds 28% to the
  income for $29,180; the Cashier and the Cleaner from Lv 8 to 9 add 13% for
  $22,473 (playtest round 5, the same server code). The goals ask for it at
  goal 45. With that menu too the 4th screen brings 15% more money at
  Lv 9 / 5 / 9 ($1,846 and $2,137 a minute).
- **Each pair of goals has its job.** Cashier and Cleaner at Lv 8 fill the
  3rd room without you; at Lv 9 they are ready for the 4th. The land goals
  stand between them, so the chip doesn't ask for four trainings in a row.
- 16 other orders were tried in the sim. This one keeps the 4th screen on the
  same day for everybody and brings everything after it sooner:

| Player | The 4th screen, before and after | The last goal that asks for cash, before and after |
| --- | --- | --- |
| Active, one sitting | 102:24 and 113:59 | 260:19 and 250:06 |
| Casual, one sitting | 120:33 and 130:35 | 283:50 and 268:10 |
| Active, 40 minutes a day | 80:01 both, day 3 | 160:01, day 5, and 145:35, day 4 |
| Casual, 40 minutes a day | 87:28 and 98:41, day 3 both | 169:40 and 160:01, day 5 both |
| 2x Cash, 40 minutes a day | 43:19 and 40:02, day 2 both | 80:01 both, day 3 |

- The sim's Cleaner never walks and its player works the counters, so the
  minutes are a guide; the tickets a minute above are not from the sim.
- **Older saves:** a goal done stays done wherever it stands now, and awards
  stay won. A save already past the 4th screen gets the new goals next, once
  each ($5,500 in all, at once if its staff is already trained), then goes on
  where it was. Its number on the chip goes back for that long.

### D-095: the Cleaner before Wings

(D-097 moved this goal before the 4th screen; the numbers here are from when
it stood after it.)

In run 3 of Claude's playtest (2026-12-25) the 4th screen earned nothing: a
level 7 Cleaner cleaned after 51 guests a minute, a full 3rd room already
brings 57.6, and 54 to 59 seats stayed dirty while the chip asked for Wings
($25,000). The next goal about the staff was 4 goals away. Now the chip asks
for the Cleaner first: levels 7 and 8 cost $9,109, about a third of Wings,
and with them a 3rd room fills by itself.

- The Cleaner's own pace changes too: [ECONOMY.md](ECONOMY.md), "Walking
  counts toward the next seat (D-095)".
- For the sim's player, who cleans by hand and whose Cleaner never walks,
  the goal costs up to 4 and a half minutes before Wings, half a minute by
  "Train all 3 staff to Lv 8" and nothing after that. The playtest's player
  gains more than that: the sim can't see it.
- Lv 8 is enough for 3 full rooms, not for 4 (that takes Lv 10, goal 47 now).
  So this goal brings the money of the 3rd room, not of the 4th: with nobody
  helping, 3 and 4 screens both sell 57.5 tickets a minute at Lv 8, and the
  4th earns extra once the Cashier and the Cleaner are both at Lv 9 (66 a
  minute, 77 at Lv 10; [ECONOMY.md](ECONOMY.md)).

### Left out

| Idea | Why | Tag |
| --- | --- | --- |
| "Meet each Legendary" as goals | Luck: one guest in 400 is Legendary, so the chip could stand still for hours. The rule since D-054 is "never luck" (34-FILM-UNLOCKS.md rejects "Serve a Legendary guest" for the same reason). The three stand on plinths as awards instead, and meeting them belongs in the Creature Guestbook (D-013) | Rejected as a goal; the Guestbook is [Release] |
| More films as rewards | All 14 are won by goal 26 (D-083) | New films can take a late goal's place [Post-release] |
| Big cash rewards | A late player has more cash than things to buy | Rejected |
| 8 to 10 late goals instead of 20 | Then the 4th screen is one wait of about $86,000 with nothing in between. A goal is one entry in a list, so more of them cost nothing to build | 20 built |
| Prestige, a second cinema, daily goals | New systems | [Post-release] |

### What the sim says

| Player | Income at 20 / 30 / 60 min | Earned by 60 / 120 min | 2nd screen |
| --- | --- | --- | --- |
| Active, Cashier at 6 (before) | $384 / $574 / $1,253 | $35.7k / $138.9k | 40:02 |
| Active, Cashier at 10, no goals | $447 / $592 / $1,339 | $38.1k / $145.3k | 37:27 |
| Active, goals paid, buys by payback | $527 / $643 / $1,521 | $51.1k / $170.1k | 32:59 |
| Active, follows the chip | $437 / $733 / $1,044 | $44.0k / $152.6k | 24:56 |
| Casual, Cashier at 6 (before) | $290 / $424 / $831 | $25.3k / $111.0k | 56:20 |
| Casual, Cashier at 10, no goals | $288 / $427 / $974 | $26.2k / $114.5k | 48:48 |
| Casual, follows the chip | $309 / $400 / $668 | $32.2k / $113.9k | 31:22 |

- The faster Cashier lifts idle (AFK) income at 30 minutes from $185 to
  $292 a minute, and the whole first two hours by about 5%.
- The rewards ($8,975) are about a fifth of what an active player earns in
  the first hour: they speed the first hour up without replacing the loop.
- A player who only follows the chip gets the 2nd screen 12 minutes
  sooner, but earns less a minute at the 1-hour mark while saving for the
  last two goals (the 3rd screen). By 2 hours they have earned a little
  more than a player who never saw the chip ($152.6k against $145.3k). An
  earlier version of the chain (17 goals, no popcorn or late price goals)
  left that player at $504 a minute from minute 26 to 60 and $109k by 2
  hours: the price goals (8, 20, 21 since D-079) and the later land and
  seat goals (22, 23) are there for that.

### D-079: the Cleaner's training comes after goal 11

A full screen (24 seats) brings 19.2 guests a minute, and each leaves a
dirty seat. A level 1 Cleaner cleans 10 a minute, level 2 16 and level 3
22, so from about 20 seats the Cleaner falls behind and the booth stops
selling ("Dirty seats!") until the player cleans by hand. The chain asked
for the training only at goal 21 (minute 30 to 38). In the round 3
playtest (2026-12-25, finding 1) the seats stayed dirty for minutes at a
time. Lv 1 to Lv 3 costs $1,421 ($580 + $841).

The same sim, today's code, before and after the move:

| Player | Income at 20 / 30 / 60 min | Idle at 30 min | Earned by 60 / 120 min | 2nd screen |
| --- | --- | --- | --- | --- |
| Active, follows the chip, before | $437 / $733 / $1,044 | $396 | $44.0k / $162.1k | 24:56 |
| Active, follows the chip, D-079 | $437 / $677 / $1,013 | $353 | $42.5k / $158.4k | 27:56 |
| Casual, follows the chip, before | $309 / $400 / $668 | $211 | $32.2k / $121.5k | 31:22 |
| Casual, follows the chip, D-079 | $245 / $433 / $668 | $290 | $31.8k / $119.8k | 34:15 |
| Active, goals paid, buys by payback, before | $527 / $643 / $1,521 | $313 | $51.1k / $182.1k | 32:59 |
| Active, goals paid, buys by payback, D-079 | $518 / $643 / $1,508 | $313 | $49.7k / $179.7k | 34:14 |

- The sim's players clean every dirty seat by hand the moment they work
  (80% or half of each minute), so the Cleaner only saves them hand time:
  for them the $1,421 comes before the Ticket Booth and the Snack Worker,
  and the 2nd screen comes 3 minutes later (1 to 3.5% less earned by the
  hour). The playtest's player did not clean like that; the sim can't see
  what the move gains for them.
- Goal 12 takes 3:40 of saving (active) and 4:26 (casual), the longest
  wait before the 2nd screen.
- A casual player's idle income at 30 minutes goes from $211 to $290 a
  minute: the Cleaner keeps the seats clean while they are away.
- Saves: goals are saved by id (`profile.goals`), and the chip shows the
  first goal in the chain not done. A player past goal 11 without a level
  3 Cleaner gets this goal next (paid at once if they already have it);
  one who already did it keeps it done. Nobody loses or repeats a goal.
  A player who was on goal 21 (this goal) sees its number go from 21 to
  12 once. No save change.

## Rules

- The server decides (`Systems/Goals`): every half second it looks at the
  goal shown, and when the player's cinema meets it, the goal is done: its
  id goes into the save (`profile.goals`), its reward is paid through Cash
  ("goal:<id>") and the client is told (`GoalDone`). At most one goal
  every 8 seconds (D-100; it was one a tick). Nothing a client sends can
  finish a goal.
- What counts: a name saved (`profile.cinemaName`, D-058), seats placed (`Build.seatPlaces`, over 24 a screen too),
  screens placed, land tiles owned (the 4 start tiles count), decorations
  bought (items from the Decor and Lights tabs in the saved layout, the
  starter cinema's gifts left out: D-056), upgrade levels (the
  Upgrade_<id> levels; a hire is level 1), the most guests seated in one
  screen at once since the cinema opened this session (`Shows.bestCrowd`,
  D-083) and tickets ever sold (`profile.stats.ticketsSold`, D-083). For
  the late goals (D-093): the cinema's stars (`Appeal.stars`), the levels of
  the three staff (each counts up to the level asked, so "Train all 3 staff
  to Lv 5" is done at 15 of 15 and every training moves the bar), and the
  things bought or won that stand above the ground floor. An award is not
  one of the decorations "Buy 3 decorations" counts.
- A goal with a film (D-083) also wins it when it is paid, if the player
  doesn't own it yet (`Films.unlock`: the NEW FILM! banner, and the film
  premieres on the next show).
- "Earn 3 cinema stars" brings Ciak Ciak Pellicano (D-103,
  [creatures/STAR-GUESTS.md](creatures/STAR-GUESTS.md) section 7): the chip
  shows a red "Pellicano" tag in "New film"'s place until he comes. Once the
  goal is done he keeps visiting, so the save needs nothing new. A goal has
  one tag at most (`tests/Headliner.spec.luau`).
- A goal stays done: selling seats or a decoration afterwards takes nothing
  back.
- A goal done before its turn (you hired the Cashier while the chip still
  said "Hire a Cleaner") is paid when its turn comes, 8 seconds after the goal
  before it (D-100: `Config.GOAL_GAP_SECONDS`; it was half a second, and three
  rewards in a row were three nobody read), in that session or after a
  rejoin.
- **Saves from before the chain** (save v12 or older, Andres's included):
  on the first load, every goal the cinema already meets is marked done
  without its reward, and the chip starts at the first goal it has not
  reached. No windfall. (The migration marks the save `goalsCatchUp`; the
  first look clears it.)
- The chip shows nothing until the server has looked at the cinema (it
  waits until the cinema is drawn).
- After all 57 the chip goes away for good (D-100; it was 27 before D-093).
- **A save that is already past the late goals** gets them one after the
  other when their turn comes, each paid once, like any goal done before
  its turn: at most $38,500 and the awards. (D-100's six new goals come first,
  at most $1,650 more.) A save from before the chain
  (v12 or older) gets the awards its cinema already earned, without cash.

## While a film plays (D-098)

**DECIDED** (Andres's card "Fold it during films", 2026-12-26 04:17 UTC),
[MVP]. It adds one case to D-054: until now the chip was either there whole
or hidden.

Round 5 playtest, finding 2: on a small phone the chip covers the film's
title and the guests' speech bubbles, which is where the jokes are.

| When | What the chip does |
| --- | --- |
| You are in a screen's room and its film has been on for a second | It folds to its icon: a square in its own gold disc's size, at the chip's right end, off the middle of the picture |
| The film ends, or you walk out | It opens half a second later |
| You tap the icon | It opens for about 5 seconds. It doesn't take you anywhere: an icon alone doesn't say where. A tap on the open chip goes there, as always |
| You finish a goal during the film | It opens at once and cheers as always, reward and coins too; the next goal says NEW GOAL!, and a second later it folds |
| The guide's last card points at it | It stays open |
| You close a menu or build mode in the room | It comes back open, and folds a second later |

- "In the room" is what makes the lights go down (D-085,
  `CinemaLightController`): the box over the picture and its seats, out to
  the walls, on any player's plot. Where the camera is doesn't matter. In
  the lobby and between films (35 of every 75 seconds) nothing changes.
- The same on every screen size. On a PC the chip covers less, but one rule
  is easier to learn than two.
- The icon keeps the gold ring that says you can pay for the next step.
- Toasts and banners keep their places, so nothing jumps when it opens.
- Display only: the server knows nothing of it. No save change.

## Build mode and the menus

- `BuildController.openOn(tab, hint)` opens build mode on a catalog tab, or
  turns to it, with a hint in the status line. Build mode now always opens
  on Seating.
- `HudController.openCard(id)` leaves build mode, opens the Staff menu for
  staff and the Upgrades menu for the rest, scrolls to the card and lights
  it up in gold (the menus' `focus`).

## Save (v13)

- `goals`: the ids of the goals done, in chain order. Cleaned on every
  load (known ids only, each once, in chain order): a save is outside data.
  Ids are never renamed.
- `goalsCatchUp`: set by the v12 -> v13 migration only; see the rules.
- v19 (D-093) changes nothing in a save. The bump makes an older server
  refuse it instead of dropping the late goals done (a newer server would
  pay them again) and the awards placed.
- v20 (D-095) changes nothing either, for the same reason: goal 38 is new. A
  save past it gets it next, once, then goes on where it was.
- v21 (D-097): the same again. Three goals are new and "cleaner8" stands
  earlier; saved goals are ids, so the order can change without touching a
  save.
- v22 (D-100): the same again: six goals are new and the first hour stands in
  a new order. A save past them gets each once, first, 8 seconds apart.

## Remotes and attributes (docs/05-UI.md section 9)

| Name | Way | What |
| --- | --- | --- |
| `GoalDone` | server -> one client | `{ id, reward }`: a goal just done and paid. The chip cheers. Never listened to on the server |
| Player attributes `GoalId`, `GoalNumber`, `GoalProgress`, `GoalTarget`, `GoalCost` | server -> client | The goal shown ("" once every goal is done), its place in the chain, how far along, where it is done, and the price of the next thing to buy for it (0: nothing to buy) |
| Player attribute `GoalFilm` | server -> client | The film the goal shown wins, if the player doesn't own it yet ("" for none): the chip's red "New film" tag (D-083) |
| Player attribute `AwardsWon` | server -> client | The awards won, their item ids with commas between ("" for none, D-093): build mode shows the others locked |
| Player attribute `AwardsToPlace` | server -> client | Those of them that don't stand in the cinema: the "!" on BUILD (D-095, 05-UI.md section 4.3b) |

## Code map

| Where | What |
| --- | --- |
| `src/shared/Logic/GoalChain.luau` | The 57 goals (24 + "Name your cinema", D-058, + 2 of D-083 + 20 of D-093 + 1 of D-095 + 3 of D-097 + 6 of D-100), the films and awards they win, progress, the chip's bar text, cleaning a save, catching up. Pure, unit tested (`tests/GoalChain.spec.luau`) |
| `src/server/Systems/Goals.luau` | The half-second judge: facts from Build, Land, Appeal, Shows (best show) and the save, rewards, films won (Films), attributes, the old-save catch-up. `/goals N` (DevCommands) starts the chain at goal N. `tests/GoalsSystem.spec.luau` runs it |
| `src/server/Systems/Build.luau` | `lockedAward`: refuses an award not won |
| `src/shared/BuildCatalog.luau`, `src/shared/BuildItems.luau` | The nine awards (`award`, `plaque`, `wonFor`) and their models: a shared plinth, the creatures' own part sheets in gold (`awardStatue`), the tickets, the broom, the nacho and the wing |
| `src/client/Controllers/AwardController.luau` | The YOU WON AN AWARD! banner: after its goal's cheer on the chip, one at a time |
| `src/shared/Logic/AwardCard.luau` | Where the banner and its pieces go: a tall card on a PC or tablet, a wide one on a phone, never over the chip. Pure, unit tested (`tests/AwardCard.spec.luau`) |
| `src/client/Controllers/BuildController.luau` | Locked award cards, `openOnAward` (PLACE IT), `openUpstairs` (the tap of "Put 10 things on Floor 2") |
| `src/client/Controllers/GoalController.luau` | The chip: layout, bar, gold ring, cheers and coins, toasts while hidden, tap, chat dodge. `cheersLater(goalId)`: a done goal still waiting for its cheer (the award banner waits too). `tests/GoalController.spec.luau` runs it at a film |
| `src/shared/Logic/GoalFold.luau` | When the chip folds to its icon and where the icon goes (D-098). Pure, unit tested (`tests/GoalFold.spec.luau`) |
| `src/client/Controllers/CinemaLightController.luau` | `isWatching()`: the player is in a room whose film is on (D-098) |
| `src/client/Controllers/TutorialController.luau` | `isRunning()`: the chip hides while the guide's steps show. `pointsAtGoal()`: its last card is up, and the chip stays open |
| `src/client/Controllers/ToastController.luau` | `setTopOffset(px, source)`: toasts sit under the chip ("goal"), build mode's bar ("build") or the award banner ("award"), whichever is lowest. `showing()`: the award banner lets them finish first |
| `src/shared/Config.luau` | Cashier `rateBase` 10 |
| `tools/economy-sim.luau` | `goals` and `goals follow` modes; `day=40` (a night after every 40 minutes, with offline earnings) and `pass` (2x Cash), D-093 |

## Known limits and next steps

- The chain is fixed. A player who skips ahead gets the skipped goals paid
  in a burst of cheers when they come up (a second or so each).
- No "claim" button: a goal pays the moment it is done. Claiming is one
  more tap for nothing in the first hour [Release, if playtests ask].
- Goals after the 3rd screen are built early (D-093). Daily goals, and goals
  that point at things in the world (an arrow to the land tag) [Release].
- The last three goals only count tickets: something to look at, not
  something to do. By then a player needs new content (more films, more
  items, the photos of the stars), not a longer list.
- Watch in the playtest: does the chip get read, and does the tap help or
  surprise? Are the long saves at the end (10 tiles, the 3rd screen) a
  wall?
- Watch too (D-098): does anyone miss the goal while it is folded, or think
  the icon is a new button?

## Test plan (Studio, on a test store)

1. New save: the guide runs, the chip hides; the guide's last card says
   the goal is up top; the chip pops in under the cash with goal 1.
2. The chip on PC and at phone size: readable, one line each, the reward's
   ticket and the bar; it slides clear of the chat window.
3. Do goal 1 in build mode: a toast "Goal done", cash +$75; leave build
   mode: "New goal!" with goal 2.
4. With the chip on screen, finish a goal (a dev command or a purchase the
   server sees): "Goal done!", coins fly to the cash, the sound, then the
   next goal.
5. Taps: a seats goal opens build mode on Seating; Land shows the hint; an
   upgrade opens its card lit in gold (Staff menu for staff).
6. Cash bar: "$x / $y", "Ready to buy!" and the gold ring once cash
   covers the price.
7. Rejoin: the chain carries on where it was, nothing paid twice. A goal
   done out of turn is paid when its turn comes.
8. An old save (v12) on a test store: no burst, the chip starts at the
   first unmet goal.
9. Cashier level 1: about 10 tickets a minute.
10. Phone and 2 players: Andres.

### The late goals (D-093)

1. A save at the end of the old list: the chip comes back with goal 28,
   "Fill 3 screens: 72 seats".
2. An award goal (`/goals 40` and a 4th screen): AWARD on the chip, GOAL
   DONE! without coins, then the banner; PLACE IT opens build mode with the
   award in hand; it goes down free.
3. The awards in build mode: locked cards with their goal's number, "Free"
   once won, 1/1 once placed; REMOVE, UNDO.
4. The server refuses an award not won, whatever the client asks.
5. +100 appeal for each, and the stars' meter.
6. Taps: "Train all 3 staff" (the one furthest behind), "Put 10 things on
   Floor 2" (build mode up there, on Decor), "Sell 10,000 tickets" (the hint).
7. The bar with two steps left: "10/12: $3,200 / $5,695", on a phone too.
8. A v18 save: v19, nothing lost. A save that has it all: one goal after
   the other, each paid once.

**Expected score: 7/10.** A goal on screen all through the first hour is
what most kept-new-player tycoon games have and this one lacked; it can't
reach 8 until a playtest shows players read and follow it.

DECISION: D-054 [MVP] Next goals after the guide: a NEXT GOAL chip under
the cash shows one of 24 fixed goals at a time (seats, decorations, land,
screens, hires, prices; $75 to $2,000, $8,925 in all), paid by the server
the moment it is done, with a tap that goes there; save v13; old saves
catch up without rewards. The Cashier sells 10 tickets a minute at level 1
(was 6, D-022).

DECISION: D-093 [Release, built early] The goals carry on after
the 3rd screen: 20 late goals (the 4th screen first, then everything else to
build and train, then 10,000 to 100,000 tickets sold), $33,500 in cash and
nine golden awards, free statues only their goals win. Save v19; offline
earnings unchanged. "Meet each Legendary" stays out: goals are never luck.
