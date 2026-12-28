# Economy and progression

**Status: DECIDED (D-021 to D-023 in [DECISION_LOG.md](../DECISION_LOG.md)),
2026-12-05: Andres approved the phase 0 plans and merged this one.** The model and the
structure are settled. Every number is still a first guess to tune in
playtests; the simulation below shows why each one is where it is. The
numbers move into `src/shared/Config.luau` with the build-mode and showtimes
PRs (section 7 lists the exact changes).

Simulation: [`tools/economy-sim.luau`](../tools/economy-sim.luau). Run it from
the repo root with `lune run tools/economy-sim` (add `360` for six hours,
`log` to list every purchase, `casual` for a player who works half the time).
Change a number at the top of the file, run it again, and compare.

Research behind the targets: [Cinema Tycoon: Lessons from Restaurant
Tycoon](https://claude.ai/artifact/EQ671sUACTDCt2CCkXsHK2).

**Amended by D-100 (DECIDED, 2026-12-27), [MVP]:** a calmer first half
hour, round prices, cheaper hires and faster staff
([37-EARLY-GAME.md](37-EARLY-GAME.md) has the why, the sources and the before
and after). **Section 0 has every number as it is today.** Where a later
section gives another price, rate or time, it tells how the plan got here.

## 0. Today's numbers (D-100)

They live in one file, `src/shared/Balance.luau` (upgrades, staff, land, the
crowd), and in the build catalog (`BuildCatalog`) for what you place. The
game, the simulation and the tests read that same table, so a number is
changed in one place.

**What each level costs.** Every price is a round number: fives under $100,
tens under $200, fifties under $1,000, five hundreds under $10,000, thousands
from there (`tests/Balance.spec.luau` checks each one). The formulas they
replace (such as $400 x 1.45 a level) gave prices like $841.

| | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | All levels |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Ticket Booth (+$2 a ticket) | $40 | $80 | $150 | $250 | $400 | $650 | $1,000 | $1,500 | $2,500 | $3,500 | $10,070 |
| Popcorn Machine (+$1 a popcorn) | $30 | $50 | $80 | $150 | $200 | $300 | $450 | $700 | $1,000 | $1,500 | $4,460 |
| Soda (added at level 1, then +$1) | $150 | $250 | $400 | $600 | $1,000 |  |  |  |  |  | $2,400 |
| Hot Dogs (added at level 1, then +$2) | $500 | $800 | $1,500 | $2,000 | $3,500 |  |  |  |  |  | $8,300 |
| Nachos (added at level 1, then +$3) | $3,000 | $5,000 | $7,500 | $12,000 | $20,000 |  |  |  |  |  | $47,500 |
| Wings (added at level 1, then +$5) | $25,000 | $40,000 | $65,000 | $100,000 | $165,000 |  |  |  |  |  | $395,000 |
| Cleaner (hired at level 1) | $200 | $150 | $350 | $800 | $1,500 | $2,500 | $4,000 | $6,000 | $8,000 | $12,000 | $35,500 |
| Cashier (hired at level 1) | $300 | $250 | $600 | $1,500 | $3,000 | $5,000 | $7,500 | $11,000 | $16,000 | $22,000 | $67,150 |
| Snack Worker (hired at level 1) | $400 | $350 | $800 | $2,000 | $4,000 | $6,500 | $9,500 | $14,000 | $20,000 | $28,000 | $85,550 |

- **The first training costs less than the hire**, as in Restaurant Tycoon 3
  ($250, then $200): one cheap, clear step right after hiring somebody.
- **Each list costs in all about what it did before** (96 to 111%): the first
  levels are cheaper, the last ones make up for it.

**How fast staff work: a level for each room.** Every training a goal asks
for is made for the room the goal before it built, so paying for it empties
the line. In the first version of D-100 it didn't: 2 full screens needed
level 6 (D-068), the goals asked for 3 and 4, and the newcomer bot had
everybody trained and the line still full. Andres saw the same kind of thing
in the beta: "your line is full", "it is so expensive these guys", "I do it
just so faster".

| Level | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Keeps up with | 12 seats | 24, a full screen | 36 | 48, two screens | | | | 72, three | | 96, four |
| Guests a minute they bring | 9.6 | 19.2 | 28.8 | 38.4 | | | | 57.6 | | 76.8 |
| Cashier, tickets a minute | 15 | 20 | 30 | 40 | 45 | 50 | 55 | 60 | 70 | 80 |
| Snack Worker, orders a minute | 10 | 14 | 20 | 27 | 31 | 35 | 40 | 45 | 53 | 61 |
| Cleaner, seats a minute | 12 | 24 | 36 | 48 | 53 | 58 | 64 | 70 | 82 | 94 |

The Cleaner has a quarter to spare, because they also walk: up to level 4
they clean as many seats a minute as their room has. Levels 5 to 7 are steps
on the way to the third room, and levels 8 to 10 are D-068's, so the late
game earns what it did.

**Land and rooms.**

| Land tile | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Price | $1,000 | $1,500 | $2,000 | $3,000 | $4,000 | $5,500 | $7,500 | $10,000 | $14,000 | $20,000 | $28,000 | $42,000 |

| | 1st | 2nd | 3rd | 4th |
| --- | --- | --- | --- | --- |
| Screen | In the starter cinema | $2,500, needs 6 tiles | $12,000, needs 10 | $50,000, needs 14 |
| Curtain Screen (looks only) | | $4,500 | $14,000 | $52,000 |
| Projector | $150 | $500 | $1,500 | $4,000 |
| Old Projector (looks only) | $650 | $1,000 | $2,000 | $4,500 |

A seat is $50 wherever it stands. A projector for a bigger cinema costs more
(Andres: "projectors should be more expensive ... in the main one, maybe
not, but like you're expanding your cinema").

**The crowd grows with the tickets you have sold** (`Logic/Crowd`). Every
seat still brings one guest a show (D-021), but a new cinema isn't known yet:

| Tickets sold | 0 | 50 | 100 | 150 | 200 | 250 and more |
| --- | --- | --- | --- | --- | --- | --- |
| Share of the seats that bring a guest | 50% | 60% | 70% | 80% | 90% | 100% |
| Guests a minute with 12 seats | 4.8 | 5.8 | 6.7 | 7.7 | 8.6 | 9.6 |
| Places in the ticket line | 3 | 8 | 12 | 12 | 12 | 12 |
| Seconds a guest waits for a snack | 90 | 78 | 66 | 54 | 42 | 30 |

**A goal follower's first four hours** (`lune run tools/economy-sim -- 400
goals follow`, active, no pass):

| Minute | Income a minute | Staff alone | Guests a minute | Seats | Screens | Land tiles | Cashier / Snack Worker / Cleaner | Earned so far |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | $33 | $0 | 4.9 | 12 | 1 | 4 | 0/0/0 | $27 |
| 5 | $60 | $0 | 5.3 | 12 | 1 | 4 | 0/0/0 | $296 |
| 10 | $133 | $0 | 8.5 | 17 | 1 | 4 | 0/0/1 | $1,164 |
| 15 | $304 | $304 | 14.2 | 24 | 1 | 4 | 1/1/3 | $3,378 |
| 20 | $456 | $441 | 17.2 | 24 | 1 | 5 | 2/1/3 | $6,255 |
| 30 | $1,115 | $1,072 | 31.2 | 39 | 2 | 7 | 3/3/3 | $18.2k |
| 45 | $1,509 | $1,509 | 38.4 | 48 | 2 | 9 | 5/5/5 | $44.0k |
| 60 | $2,728 | $2,280 | 57.6 | 72 | 3 | 10 | 6/5/6 | $80.9k |
| 90 | $2,728 | $2,537 | 57.6 | 72 | 3 | 13 | 9/5/9 | $171.2k |
| 120 | $3,929 | $3,406 | 76.8 | 96 | 4 | 14 | 9/6/9 | $267.1k |
| 180 | $4,237 | $4,237 | 76.8 | 96 | 4 | 16 | 10/10/10 | $529.5k |
| 240 | $4,322 | $4,322 | 76.8 | 96 | 4 | 16 | 10/10/10 | $787.5k |

**The pace targets now.** The old ones (section 3) asked for something to buy
at every moment; Andres's playtest showed what was missing, room to
understand it. A person can't do three jobs at once, so the first question is
how often all three wait at the same time.

| Target | Where it is measured |
| --- | --- |
| In the first 10 minutes tickets, snacks and seats all wait for you at once at most 20% of the time (it was 59%), at most 50% until minute 30 (78%) | The newcomer bot, [37-EARLY-GAME.md](37-EARLY-GAME.md) |
| At most 3 guests in line on average in the first 10 minutes (6.9), at most 3 messages a minute (3.8) | The same |
| Never two new things within 20 seconds, never more than about 2 minutes without something new or something to buy | The same |
| The first hire at 6 to 10 minutes, the first land tile at 15 to 20, the 2nd screen at 23 to 28, the 3rd at 45 to 60 | The sim and the bot |
| The long game keeps its length: the 4th screen at about 1:50 of play (1:54 before D-100), all the land at about 2:21 (2:26) | The sim |

## 1. The problem with today's numbers

("Today" here is 2026-12-05, before build mode.) Today the only things to
buy are three price upgrades and land. Guests arrive every 4 seconds no
matter what you build, so building does not earn money.

| Sink today | Total cost | What it does |
| --- | --- | --- |
| Ticket Booth (10 levels) | about $9.1k | +$2 per ticket per level |
| Popcorn Machine (10 levels) | about $4.5k | +$1 per popcorn per level |
| Bigger Lobby (5 levels) | about $2.7k | +3 guests in line per level |
| 12 land tiles | about $128.7k | Room, but room earns nothing |

A player earning $100 to $250 a minute by hand buys every upgrade in about an
hour, then grinds roughly 10 more hours for land that pays nothing back. That
breaks pillar "Your cinema" (D-016): **building has to be what makes you
richer.** Restaurant Tycoon 3 and Retail Tycoon 2 work because more tables or
more checkouts means more customers served.

## 2. The model in one line

```text
income per minute = guests per minute x (ticket + popcorn) x rarity bonus
guests per minute = the smallest of: seats, ticket speed, cleaning speed
```

**Snack menu (D-032, [11-SNACK-MENU.md](11-SNACK-MENU.md)):** "+ popcorn" is
now "+ the snack order, for the guests who order one": 1 guest in 4 buys no
snack, and an order is popcorn, a hot dog, nachos or wings, half the time
with a soda, depending on what you sell (56% of guests order at the start,
75% with every food on the menu). The tables below are the plan from before
D-032; 11-SNACK-MENU.md section 5 runs the same simulation with the menu:
the first 30 minutes stay within 3% and every target below still holds.

| Link | What sets it | How you grow it | Tag |
| --- | --- | --- | --- |
| **Seats bring guests** | Each seat brings one guest per show cycle (75 s: the film plus getting in and out). 12 seats = 9.6 guests a minute. Since D-100 a new cinema gets half of them at first, all of them after 250 tickets (section 0) | Place more seats; seats need room (land) and a screen (24 seats each) | [MVP] |
| **Your hands** | Selling a ticket takes about 2 s, a popcorn 3 s (walk + hold), picking up one guest's trash 1 s. You work about 80% of each minute | Hire staff so your hands are free for the rest | [MVP] |
| **Staff** | Cashier sells tickets, snack worker serves snack orders, cleaner picks up trash, each at a set rate per minute | Train them (levels 1 to 10) | [MVP] |
| **Prices** | Ticket $5 + $2 a level, popcorn $3 + $1 a level (today's Config); since D-032 also soda $4 + $1, hot dog $14 + $2, nachos $20 + $3, wings $32 + $5 | Ticket Booth and Popcorn upgrades; each other menu item is added once, then raised in 4 levels | [MVP] |
| **Rarity bonus** | Common x1, Rare x2 at 220 in 4,000 and Epic x5 at 70 in 4,000 (D-094), Legendary x15 at about 1 in 372 (1 in 400 plus D-039's cap), Mythic x50 at 1 in 4,000 (D-045) = x1.17 on average. It was x1.05 with no Rares or Epics | Fixed. D-045 had planned Rare and Epic at twice these odds (440 and 140 in 4,000, about x1.30); D-094 halves them, see section 3 | [MVP], Rare and Epic [Release] |

Two things fall out of this on purpose:

- **Learn each job, then hire for it (D-100).** It was "busy hands early,
  staff later": 12 seats brought more guests than one person can serve, from
  the first minute, so that you would feel why to hire. In Andres's playtest
  it felt like a flood. Now one person keeps up at the start, the crowd
  grows while you learn, and each hire comes just before that job becomes
  too much. The staff is still what lets the cinema grow.
- **Legendaries scale with your cinema.** Rarity is rolled per guest, so a
  bigger cinema sees more of them. Since D-045 (1 in 400): about 1 every 38
  minutes with the starter 12 seats, every 10 minutes with 48 seats and every
  5 with 96, and a Mythic every 7 hours, 1 h 45 and 52 minutes. It rewards
  building, and a star stays an event even in a big cinema.

## 3. Income over the first two hours

(How the plan got here, up to D-097. Today's table is in section 0.)

From `lune run tools/economy-sim` (active player who always buys the thing
that pays itself back fastest). "AFK" is what staff earn with you away from
the counters, the base for offline earnings.

D-045 made Legendaries rarer and added the Mythic: the sim now uses a rarity
bonus of x1.05 instead of x1.07, and earns about 3% less by minute 120
($138.9k instead of $143.9k with today's snack menu; the first second screen
comes 45 seconds later). The table below was run before both D-032 and D-045.

D-054 (2026-12-10) made the level 1 Cashier sell 10 tickets a minute (was
6) and added the NEXT GOAL chain's rewards ($8,925 over the first hour,
[24-GOALS.md](24-GOALS.md)). Without the rewards the faster Cashier earns
about 5% more by minute 120 ($145.3k instead of $138.9k), lifts AFK income
at 30 minutes from $185 to $292 a minute, and brings the second screen to
37:27 (was 40:02); a casual player gets it at 48:48 (was 56:20).
`lune run tools/economy-sim -- 120 goals` pays the rewards too, and `goals
follow` plays a player who buys what the chip asks for first: 24-GOALS.md
("What the sim says") has both.

D-068 (2026-12-24) made staff levels 6 to 10 add twice as much as levels 2
to 5, so level 10 staff keep up with 4 full screens (section 5, "Training
keeps up with your screens"). The first hour is the same purchase for
purchase (63 to 74 minutes, by player); the 4th screen comes about 70
minutes sooner and fills up.
`lune run tools/economy-sim -- 240 staff` prints it, and `oldstaff` plays the
rates before D-068.

D-093 (2026-12-25) carries the goals on past the 3rd screen
([24-GOALS.md](24-GOALS.md), "The late goals"): $33,500 more over about five
hours of play, under 5% of the $750,000 those goals cost, and nine awards
that cost nothing. The first 27 goals and their minutes don't change. A goal follower
opens the 4th screen at 1:57:37 instead of 2:18:25 (active). A free player
at 40 minutes a day has bought everything that earns money by minute 184,
on day 5; offline earnings (section 6) stay as they are.
`lune run tools/economy-sim -- 280 goals follow casual day=40` plays it.
D-095 (DECIDED 2026-12-26) adds one: "Train your Cleaner to Lv 8" after the
4th screen's seats, +$1,500, so $35,000 in all for the late goals. Same day,
same minute 184 for the last purchase.
D-097 (DECIDED 2026-12-26) trains the Cashier and the Cleaner to level 9
before the 4th screen: three more goals, +$5,500, $40,500 in all. In one
sitting that screen comes 10 to 12 minutes later (1:53:59 instead of 1:42:24
for an active player, D-094's odds in both), the last purchase 10 to 16
minutes sooner; played 40 minutes a day, on the same day as before
([24-GOALS.md](24-GOALS.md), "D-097").

D-094 (2026-12-25) turned the first Rares and the first Epic on: the average
guest pays x1.17 instead of x1.05, about 12% more. Late in the game money
already runs out of things to buy, so they come at half the odds D-045 had
planned. Played 40 minutes a day, with the goals' rewards and the late goals
(D-093):

| Player | The 4th screen, before and after | The last purchase, before and after |
| --- | --- | --- |
| Casual, no pass | 90:37 and 87:28 of play, day 3 both | 184:18 and 169:39 of play, day 5 both |
| Active, no pass | The first minute of day 3 both | The end of day 4 both |
| Casual, 2X Cash | Day 2 both | The end of day 2 both |
| Active, 2X Cash | 45:51 and 43:19 of play, day 2 both | The end of day 2 both |

So a player who comes every day reaches both on the same day, up to 15
minutes of play sooner. The casual player's second screen comes at 28:33
instead of 31:57. D-093's command above plays it with today's odds (`pass` adds
2X Cash). The table below was run before D-094.

D-096 (DECIDED 2026-12-26) adds a second Epic, the squirrel. It shares the
fox's 70 in 4,000 and pays the same x5, so none of these numbers move.

| Minute | Income / min | AFK / min | Guests / min | Seats | Screens | Land tiles | Earned so far |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | $92 | $0 | 9.6 | 12 | 1 | 4 | $78 |
| 5 | $154 | $0 | 9.6 | 12 | 1 | 4 | $581 |
| 10 | $257 | $0 | 16 | 20 | 1 | 4 | $1.7k |
| 15 | $340 | $0 | 16 | 20 | 1 | 4 | $3.2k |
| 20 | $432 | $0 | 19 | 24 | 1 | 5 | $5.1k |
| 30 | $586 | $301 | 19 | 24 | 1 | 5 | $10.1k |
| 45 | $876 | $500 | 29 | 36 | 2 | 6 | $20.6k |
| 60 | $1,238 | $762 | 38 | 48 | 2 | 8 | $36.5k |
| 90 | $1,529 | $1,177 | 38 | 48 | 2 | 8 | $79.7k |
| 120 | $1,987 | $1,500 | 58 | 72 | 3 | 11 | $135.6k |
| 180 | $2,272 | $1,935 | 58 | 72 | 3 | 11 | $266.5k |
| 240 | $2,478 | $1,935 | 71 | 92 | 4 | 14 | $411.1k |

Pacing against the targets we took from Restaurant Tycoon 3 and idle tycoons:

| Target | Result | OK? |
| --- | --- | --- |
| First purchase within 1 minute | 0:42 (Ticket Booth level 1) | Yes |
| Something to buy every 1 to 3 minutes in the first 15 minutes | 11 purchases by 14:23 | Yes |
| First land tile at 10 to 20 minutes | 16:26 | Yes |
| First staff hire at 10 to 20 minutes | 14:16 (cleaner) | Yes |
| Second screen around 30 to 45 minutes | 37:55 | Yes |
| Income x10 within the first hour | $92 to $1,238 (x13) | Yes |
| Never more than 10 minutes with nothing to buy in the first 2 hours | Longest wait 12 minutes (78:09 to 90:08, saving for screen 3) | Close; fine |
| A "casual" player (works half the time) is not left far behind | 2 h: $1,723/min vs $1,987/min | Yes |

**Honest limit:** after about 3 hours of active play the curve flattens
($2.5k a minute; $3.5k since D-068, from about 2 h 40, once a 4th full
screen runs) and by about 3.5 hours there is nothing left to buy except the
last show-off land tiles. That is enough for an MVP playtest. [Release]
content (cinema level, star rating, snack sizes, items unlocked by level) is
what extends it, not bigger MVP numbers. (A small snack menu came into the
MVP with D-032: wings at $25,000 add about $395k of late goals.) Rare and
Epic guests (D-094) give a reason to look at the door, not something to buy:
their extra money brings the end up to 15 minutes of play closer.

## 4. What to buy, and in what order [MVP]

MVP items are all for sale from the start (no level locks; those are
[Release], per GAME_VISION section 4). The order below is what the simulation
buys following the goals, which is the order the shop should **sort and
highlight** things in.

| Typical time | Purchase | Price | Why it comes here |
| --- | --- | --- | --- |
| 1 to 5 min | Ticket Booth levels 1 and 2, the guide's first seat | $40, $80, $50 | The guide's steps: an upgrade, a seat |
| 6 min | 4 more seats | $50 each | More guests a minute; the Staff button comes in |
| 8 min | **Hire a Cleaner** | $200 | The first hire takes over the job nobody likes |
| 9 min | Popcorn 1 to 3, Ticket Booth 3 | $30 to $80, $150 | Cheap steps, one kind at a time |
| 10 min | **Hire a Cashier** | $300 | The line is what grows next |
| 11 min | 4 more seats, 3 decorations, Soda | $50 each, about $50, $150 | Two helpers work, so your hands are free to decorate |
| 13 min | **Hire a Snack Worker** | $400 | Before the star: decorating takes you away from the snack bar |
| 14 to 15 min | Decorations for a first star, 4 more seats (24 in all), Cleaner to 3 | About $250, $50 each, $150, $350 | Now the staff, not you, sets the speed |
| 17 to 21 min | **Two land tiles**, Hot Dogs, Cashier 2 | $1,000, $1,500, $500, $250 | Room for a second screen |
| 24 min | **2nd screen** (needs 6 tiles) and 12 seats | $2,500 | Seats were capped at 24 on one screen |
| 24 to 40 min | All staff to 3, then 4, then 5, two land tiles, 12 seats, prices, decorations for stars 2 and 3 | $350 to $4,000 | Keeps the service good enough for 48 seats before the next big jump |
| 45 and 52 min | Land tiles 5 and 6, then the **3rd screen** (needs 10 tiles) | $4,000, $5,500, $12,000 | The next big jump |
| 52 to 93 min | Cleaner 6, Nachos, Cashier and Cleaner to 8 and 9, land | $2,500 to $20,000 | A 3rd room needs level 8 staff, the 4th level 9 and more (D-068, D-097) |
| about 1:50 | **4th screen** (needs 14 tiles) | $50,000 | The last room |
| after it | Wings, all 5 stars, Snack Worker 6 to 8, the last 2 land tiles, all staff to 10 | $25,000, decor, $28,000 and $42,000, up to $28,000 | Wings to level 5 ($165,000) is the last of all, at about 4:10 |

(Times: an active player who buys what the NEXT GOAL chip asks for. Before
D-100 this table had the order of a player who always buys what pays back
fastest: the Cleaner at 14 minutes, the 2nd screen at 38, the 4th at 2:40.)

### Price list [MVP]

| Item | Price | Effect | Rule |
| --- | --- | --- | --- |
| Seat | $50 | +1 guest per 75 s | Needs room and a screen with a free slot. Sell back for half |
| Seat row (4) | $200 | 4 seats | Same price per seat, faster to place |
| Screen | 1st free (starter), 2nd $2,500, 3rd $12,000, 4th $50,000 (D-100; the 4th was $40,000) | Up to 24 seats each | 2nd needs 6 land tiles owned, 3rd 10, 4th 14 |
| Ticket booth, snack bar | Starter only | | Exactly one each (D-017) |
| Cashier | Hire $300, then section 0's list | 15 tickets a minute, 80 at level 10 (D-100; 10 at level 1 since D-054, 6 before) | One per role in the MVP |
| Snack Worker | Hire $400, then section 0's list | 10 orders a minute, 61 at level 10 (D-100; 5 at level 1 before) | |
| Snack menu (D-032) | Soda $150, hot dog $500, nachos $3,000, wings $25,000 to add; then 4 more levels each, section 0's list | One more thing guests buy | See [11-SNACK-MENU.md](11-SNACK-MENU.md) |
| Cleaner | Hire $200, then section 0's list | 12 guests' trash a minute, 94 at level 10 (D-100; 10 at level 1 before) | |
| Land tile | $1,000 for the first, $42,000 for the last (D-100; it was $500 x 1.5 a tile) | Room for about 8 more seats | Must touch land you own |
| Decor (walls, doors, windows, floor, plants, posters, lights, bins, neon signs) | $5 to $2,500 | Walls, doors, windows and floors: looks only. Lights and decor add appeal: cinema stars, each +5% on every ticket and snack sale (D-082 PROPOSED, [33-CINEMA-STARS.md](33-CINEMA-STARS.md)) | Only the first 4 of each item count |

Room per land tile (about 8 seats with aisles, walls and lobby) and seats per
screen (24) are planning numbers for the simulation, not server rules. The
real limit is what fits on the grid, so measure them in the first build-mode
playtest and put the measured numbers back into the simulation.

## 5. Staff are hired, not paid wages [MVP]

One-time hire, then training levels. No wages, no firing.

Why: wages add a "money going down" number that confuses young players and
punishes going AFK, which is the moment a tycoon should feel good. Restaurant
Tycoon 3 lets staff work while you are away for the same reason. Wages could
come back as a [Post-release] hard mode, never in the MVP.

Multiple staff per role (two cashiers at one booth) is [Release], together
with a second ticket booth.

**D-100 (2026-12-27)** made the hires cheaper ($200, $300 and $400; they were
$400, $750 and $1,000) and levels 1 to 7 faster: "why to upgrade your
terrain is 500, but to grab an employee is 750" and "it is so expensive these
guys. To train them and hire them, and also I do it just so faster" (Andres's
playtest). Land and staff changed places: the first tile is $1,000 now.
Section 0 has both tables. The numbers of the sections below are from before
it; from level 8 on they are the same.

UI: hiring and training go in the Upgrades panel planned in
[docs/05-UI.md](05-UI.md) (PR #5), as a "Staff" section under the counter
upgrades, with the same BUY / MAX button.

### Training keeps up with your screens (D-068) [MVP]

**The problem (MVP gap list item 7, 2026-12-24).** 4 full screens (96 seats)
bring 76.8 guests a minute, about 58 snack orders with the whole menu and 77
seats to clean. At level 10 the cashier sold 55 tickets a minute, the snack
worker served 41 orders and the cleaner cleaned 64 seats. So the 4th screen
($40,000 and 3 or 4 land tiles) earned nothing with nobody at the counters,
the sim's player bought it at 3 h 49 and filled only 5 of its 24 seats, and
rooms stayed about half full at `/staff 10` in Studio (PR #57's test).

**The rule.** Levels 1 to 5 stay as D-022 and D-054 set them. From level 6
each level adds twice as much: the cashier +10 instead of +5, the snack
worker +8 instead of +4, the cleaner +12 instead of +6. Training costs don't
change (x1.45 a level), so the later, pricier levels now buy more. Each
screen past the 2nd needs about two more levels: 2 full screens need level
6, 3 need level 8 and 4 need level 10. (D-100: 2 full screens need level 4
now; `tests/StaffWork.spec.luau` checks today's rule.)

| Level | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Cashier, tickets a minute | 10 | 15 | 20 | 25 | 30 | **40** | **50** | **60** | **70** | **80** |
| Snack worker, orders a minute | 5 | 9 | 13 | 17 | 21 | **29** | **37** | **45** | **53** | **61** |
| Cleaner, seats a minute | 10 | 16 | 22 | 28 | 34 | **46** | **58** | **70** | **82** | **94** |
| Before D-068 (cashier / snack / cleaner) | same | same | same | same | same | 35 / 25 / 40 | 40 / 29 / 46 | 45 / 33 / 52 | 50 / 37 / 58 | 55 / 41 / 64 |

The cleaner keeps the most to spare (94 for 77 seats a minute) because it
also walks from room to room and up the stairs; the cashier (80 for 76.8)
and the snack worker (61 for 57.6) work at their counters.

**What the sims say** (`lune run tools/economy-sim -- 240 staff`, and the
same with `oldstaff` for before):

| Minute (active player) | 30 | 60 | 90 | 120 | 180 | 240 |
| --- | --- | --- | --- | --- | --- | --- |
| Income a minute, before | $592 | $1,339 | $1,669 | $2,263 | $2,628 | $2,778 |
| Income a minute, D-068 | $592 | $1,339 | $1,859 | $2,540 | $3,416 | $3,534 |
| AFK income a minute, before | $292 | $919 | $1,161 | $1,819 | $2,165 | $2,287 |
| AFK income a minute, D-068 | $292 | $919 | $1,406 | $2,193 | $2,953 | $3,221 |
| Seats / screens, before | 24 / 1 | 48 / 2 | 63 / 3 | 68 / 3 | 72 / 3 | 77 / 4 |
| Seats / screens, D-068 | 24 / 1 | 48 / 2 | 68 / 3 | 72 / 3 | 96 / 4 | 96 / 4 |

| Player | First hour | 3rd screen | 4th screen |
| --- | --- | --- | --- |
| Active | Same purchases for 72 minutes (then it saves for the 3rd screen); minute 75 within 1% | 88:42 -> 83:49 | 3:49:12 -> 2:37:16 |
| Active, goal rewards paid (`goals`, as the game plays) | Same purchases for 63 minutes | 79:45 -> 74:52 | 3:38:27 -> 2:26:32 |
| Follows the NEXT GOAL chip (`goals follow`) | Same purchases for 66 minutes | 54:05 (same) | 3:46:01 -> 2:34:16 |
| Casual (works half the time) | Same purchases for 74 minutes | 2:05:45 -> 1:38:36 | 3:45:49 -> 2:49:47 |

- **The 4th screen pays.** With level 10 staff and nobody at the counters,
  4 full screens earn $899 a minute more than 3 (before: $0). The screen and
  its 24 seats ($41.2k) pay that back in 46 minutes, 97 with the 4 land
  tiles it needs after the 3rd screen's ($46.3k).
- **The showtimes model agrees** (`lune run tools/showtimes-sim -- 60 staff
  afk`: second by second, rooms emptying together, seats cleaned before
  anyone sits, a 12-guest line, staff alone). 2, 3 and 4 full screens with
  staff at levels 6, 8 and 10 sell every seat: 38.4, 57.6 and 76.8 tickets a
  minute, nobody turned away, an empty line, 39 s of each 40 s film seen.
  Before D-068 (`oldstaff afk`) they sold 35, 45 and 55, turned away 3.4,
  12.6 and 21.8 guests a minute, kept the line full (11.5 of 12 or more),
  and 9 to 33% of the audience saw less than half the film.

**Honest limits.**

- The MVP's goals run out sooner: the sim's last purchase (wings level 5)
  comes at 4 h 51 instead of 5 h 46, and the 4th screen at about 2 h 40
  instead of 3 h 50. More screens and staff capacity are [Release] (D-034);
  this only makes the 4th screen worth its price.
- The longest wait in the first 3 hours is now the save-up for the 4th
  screen (31 minutes, 2:06 to 2:37; before, the same wait came at 3:19 to
  3:49). In the first 2 hours it is still about 12 minutes.
- The sim's player trains staff only to level 9: with its hands at the
  counters, level 10 adds nothing it counts. A real player buys level 10 for
  the cinema that runs itself (AFK, and offline earnings at [Release]).
- A second ticket booth or snack bar stays [Release] (docs/21 section 4).
- **Studio found a wall the sims don't model** (2026-12-24,
  [PR 67's test](testing/PR-067-staff-four-screens.md)). On the 4-screen
  showcase with level 10 staff only about 51 guests a minute got in, not
  76.8: the 12-guest ticket line also counts guests still walking in from
  the street (about 12 s there), so it reads as full while about 2 stand at
  the booth. The staff were never the holdup. The sims' line holds only the
  guests at the booth. The fix, counting only those, is D-070 (below).

### The ticket line holds the booth, not the street (D-070) [MVP]

Since D-042 a guest walks in from the street before they can buy: 6 s, or
as long as the walk GuestNpcs draws (about 12 s on the showcase). The line's
12 places counted them from the moment they set off, so a busy cinema's line
read as full with most of it outside. D-070 (rules in
[20-GUEST-ARRIVALS.md](20-GUEST-ARRIVALS.md), "Guests on their way in don't
fill the line"): only guests at the booth take its places; a new guest sets
off while the guests at the booth and on their way are fewer than the places
plus the tickets the booth sells during one walk in (its pace over the last
two walks; none while SOLD OUT), with at most 32 on their way; one who walks
in to a full line walks out (a star never does).

The real `GuestQueue` code, before (main 85801c0) against D-070, with a
modeled Cashier: StaffWork progress, the box office's 0.5 s ticks, every
guest held for a drawn walk. Per minute, after 2 minutes, over 18 (the probe
is in the project files, `staff-four-screens/line-probe/`):

| Cinema (guests a minute) | Cashier | Line places, walk | Tickets before | Tickets D-070 | Walked out at the door, D-070 |
| --- | --- | --- | --- | --- | --- |
| 4 full screens (76.8) | level 10 (80) | 12, 12 s | 55.4 | **76.8** | 0 |
| 4 full screens | level 10 | 12, 6 s (not drawn) | 76.8 | 76.8 | 0 |
| 4 full screens | level 10 | 12, 20 s | 34.2 | **76.8** | 0 |
| 4 full screens | level 10 | 3, 12 s | 13.8 | **76.0** | 0 |
| 4 full screens | level 8 (60) | 12, 12 s | 55.4 | 60.0 | 0 |
| 4 full screens | level 5 (30) | 12, 12 s | 30.0 | 30.0 | 0 |
| 4 full screens, SOLD OUT 30 s of every 90 | level 10 | 12, 12 s | 38.0 | 48.0 | 2.0 |
| 4 full screens, SOLD OUT 10 s of every 40 | level 10 | 12, 12 s | 42.0 | 54.0 | 3.0 |
| 2 full screens (38.4) | level 10 | 4, 12 s | 17.1 | **38.4** | 0 |
| 2 full screens | none: sold by hand 10 s of every 40 | 12, 12 s | 18.0 | 18.0 | 6.0 |
| 1 full screen (19.2) | level 3 (20) | 2, 12 s | 7.8 | **19.2** | 0 |
| 1 full screen | none: sold by hand 5 s of every 30 | 12, 12 s | 18.7 | 18.7 | 0 |

- **The first hour doesn't move.** `lune run tools/showtimes-sim -- 60
  walkin` plays the economy sim's cinemas with the player at the counters
  and guests walking 8 or 12 s: minutes 5, 15, 30 and 60 earn the same
  within 1% either way (minute 60, 12 s: $1,218 before, $1,205 after), with
  0.1 or fewer guests a minute walking out. Later it pays: minute 120 earns
  $1,932 instead of $1,866 and minute 240 $2,394 instead of $2,176 (12 s).
  tools/economy-sim never had a line (it serves every guest the staff and
  hands can), so its output is byte for byte the same.
- **Staff alone** (`-- 60 staff afk walkin`): 4 full screens with level 10
  staff and a 12 s walk sell 76.8 tickets a minute, as with no walk; before
  D-070 57.6, 19.2 turned away.

**Honest limits.**

- Guests walking out are new and visible (grumpy, from the line to the
  cinema's way out). They come when selling stops while guests are on their
  way: SOLD OUT spells (2 to 3 a minute at 4 screens, of guests the line
  turned away on the street before), and a player without a Cashier who
  sells by hand in bursts with 2 screens (6 a minute, of the same 20 a
  minute lost there before). The notice then says to hire a Cashier, which
  is right.
- The booth's pace is a forecast: a player who stops selling by hand
  lets guests set off for up to two walks who then find no place.
- A star who walks in to a full line makes it one longer for a moment.
- **The Studio test (2026-12-24) found the next wall: the cleaner.** With
  D-070 the showcase sold 76.3 tickets a minute for its first 3 minutes
  (60 fps, booth line 4 on average, nobody walking out), then its level 10
  cleaner fell behind: 34 studs walked a seat, 28 to 40 seats a minute,
  dirty seats near 90 of 96 and SOLD OUT spells, so sales fell to about
  30 a minute. Main's code slid the same way after about 8 minutes. D-070
  alone only gets there sooner; it needs D-071 (below).

### The cleaner cleans where guests wait (D-071) [MVP]

A guest holds a ticket for a seat with trash and stands by it until it is
clean (D-028). The cleaner went to those seats first, the oldest trash
first, and to a guest it could see before anyone else. In a busy cinema
that sent it across the building for nearly every seat: guests come to
the room whose film starts next, a balcony shares its room's guests with
the ground below it, and each new guest at a seat outranked the rest. D-071
([07-SHOWTIMES.md](07-SHOWTIMES.md), rule 7): of the seats guests hold, the
nearest first (a guest it can see only breaks ties); a held seat whose
trash is two shows old (150 s) before all, the oldest first; other trash as
before. No rate, speed or price changes.

A walking-cleaner sim of the showcase (the real `Showtimes` rules, the 96
seats at about the places `ShowcaseCinema` puts them, walks round the rows
and through the doors and stairs at 16 studs a second; project files,
`staff-four-screens/cleaner-sim/`), 4 full screens (76.8 guests a minute),
per minute over 11 minutes. Its "before" matches the Studio test:

| Cleaner | Order | Tickets | Seats cleaned | Studs walked a seat | SOLD OUT |
| --- | --- | --- | --- | --- | --- |
| level 10 (94) | before (Studio: 28 to 39 tickets, 34 studs a seat) | 35.5 | 24.8 | 35.8 | 57% |
| level 10 | **D-071** (a guest waited at most 187 s) | **66.7** | 56.4 | 12.4 | 12% |
| level 10 | nearest first, guard at one show (at most 155 s) | 64.3 | 54.0 | 13.3 | 15% |
| level 10 | nearest first, no guard | 68.2 | 57.5 | 12.1 | 10% (the balcony's trash waited up to 9 minutes) |
| level 8 (70) | before | 31.9 | 21.3 | 41.3 | 62% |
| level 8 | **D-071** | **57.0** | 46.4 | 13.7 | 27% |
| level 6 (46) | before | 30.7 | 20.1 | 41.5 | 64% |
| level 6 | **D-071** | **46.8** | 36.3 | 13.4 | 49% |

- **The first hour doesn't move.** One screen of 24 seats (19.2 guests a
  minute): tickets and seats cleaned are the same before and after at
  every cleaner level from 1 to 5 (10.9, 16.8, 18.8, 18.8, 18.8 a minute):
  a young cleaner's own pace is the limit there, not its walk. The new
  order only walks less (4.9 instead of 10.8 studs a seat at level 1) and
  guests wait less (worst 247 s instead of 276 s). tools/economy-sim and
  tools/showtimes-sim have no walking cleaner, so they print the same.
- **Not all the way.** 66.7 of 76.8 at level 10 in the sim: the walk is
  still the limit. A cleaner walking 20 studs a second (players walk 24)
  would sell 72.0, at 24 all of them (75.0); that is a follow-up if the
  Studio test falls short, not part of D-071. The guard at two shows, not
  one, sells more at every level (66.7 against 64.3 at level 10, 57.0
  against 51.1 at level 8) for a longest wait of about 3 minutes instead
  of 2.5, in a cinema whose cleaner can't keep up anyway.
- **What players see.** The cleaner stays in the room where guests wait and
  works along its rows, then moves on; it no longer runs to every guest who
  sits down across the cinema. A guest whose seat is in another room waits
  until the cleaner gets there, at most two shows.
- **Studio (PR 72, run 2).** With D-070 and D-071, 4 full screens and level
  10 staff sold 75.8 tickets a minute for the first 6.7 minutes, then 58.6
  from minute 10 (SOLD OUT on trash 27% of the time): the cleaner walked
  10 studs a seat instead of 34 and cleaned about 57 seats a minute instead
  of 28 to 34, but it walked 98% of the time. Every guest leaves trash (rule
  6), so 76.8 guests a minute need 76.8 seats cleaned. Hence D-072.

### The top cleaner walks faster (D-072) [MVP]

D-071 took the cleaner's walk from 34 studs a seat to 10, but at 16 studs a
second a level 10 cleaner still spends each seat walking to it: Staff ticks
every 0.25 s, so a seat costs its walk plus about 0.4 s, about 1 s in all,
and its 94 seats a minute (D-068) come out at about 57. D-072: the cleaner
walks faster from level 6, 1.6 studs a second a level, up to 24 at level 10
(a player's walk, D-042); levels 1 to 5 keep 16
(`Config.Upgrades.Cleaner.walkSpeeds`). Rates, prices and the save don't
change.

The cleaner sim again, now with Staff's 0.25 s tick and its walks scaled to
the 10 studs a seat Studio measured: at 16 studs a second it gives what run
2 got in Studio (75.0, 63.2 and 58.7 tickets a minute in minutes 1 to 6, 6
to 10 and 10 to 16, against 75.8, about 60 and 58.6). 4 full screens, per
minute from minute 10 to 16:

| Cleaner | Walk (studs a second) | Tickets | Seats cleaned | SOLD OUT |
| --- | --- | --- | --- | --- |
| level 10 (94) | 16 (before) | 58.7 | 60.0 | 23% |
| level 10 | 20 | 66.3 | 65.0 | 13% |
| level 10 | 22 | 71.5 | 66.2 | 5% |
| level 10 | **24 (D-072)** | **75.0** | 72.2 | 0% |
| level 9 (82) | 16 | 57.3 | 58.0 | 27% |
| level 9 | **22.4** | **62.8** | 63.5 | 20% |
| level 8 (70) | 16 | 52.5 | 52.5 | 36% |
| level 8 | **20.8** | **57.3** | 57.0 | 30% |
| level 6 (46) | 16 | 39.8 | 39.7 | 55% |
| level 6 | **17.6** | 39.2 | 39.2 | 59% (its pace is the limit) |

- **The first hour is the same.** Levels 1 to 5 walk at 16 as before, and a
  young cleaner's own pace, not its walk, limits it anyway (D-071's one
  screen check). Only a cleaner trained past level 5 walks faster: level 6
  costs $2,563 ($7,371 with the levels before it), and the economy sim's
  player gets there at about minute 75. tools/economy-sim and
  tools/showtimes-sim have no walking cleaner, so they print the same.
- **Why up to 24.** 22 still slips (71.5, SOLD OUT 5%), 24 holds every
  guest of 4 full screens, and 24 is how fast a player walks, so a top
  cleaner looks quick but never outwalks you.
- **What players see.** A trained cleaner hurries: at level 10 it moves as
  fast as you do, and since PR 74 it also runs like you do: Roblox's run,
  played as fast as it moves (on a staff rig 1.14x at 16 studs a second,
  1.71x at 24; `Logic/WalkPace`, client only, from the WalkSpeed the server
  sets for the level). Before, every level played Roblox's walk at 1x, which covers about
  13.8 studs a second on a staff rig, so the feet slid 12% of the ground at
  16 and about 43% at 24. Most of the glide you could see came from the
  point after each clean: that Roblox emote poses the legs too and kept
  playing into the next walk, holding the legs still (PR 74's Studio check:
  61% of the cleaner's walking at level 5). The server now stops it as the
  cleaner walks off. PR 74's re-check: the feet slide 5% at 16 and -1% to
  +4% at 24, and the fading point holds them over about 3% of the ground.
- **Studio (PR 72's third test).** 4 full screens with level 10 staff held
  75.2 tickets a minute from minute 10 to 16 and were never SOLD OUT (the
  sim said 75.0); the cleaner kept up at about 71 seats a minute, 9 studs a
  seat. At level 8: 56.5 a minute (the sim said 57.3) with the "train your
  Cleaner" notice. 60 frames a second on the client and the server.

### Walking counts toward the next seat (D-095) [Release]

**What happened (round 4 playtest, run 3, 2026-12-25).** With a level 7
Cleaner and a level 8 Cashier, 3 full screens sold 49 tickets a minute with
nobody helping. The 4th screen and its land ($86,274) gave 60 for three
minutes, then 42: 54 to 59 of the 96 seats were dirty and the Cleaner did 48
to 51 seats a minute, not the 58 on their card.

**Why the sims promised more.** tools/economy-sim and tools/showtimes-sim have
no walk: their level 7 Cleaner cleans 58, and the economy sim's player cleans
the rest by hand. The cleaner sim (D-071, D-072), which walks, agrees with the
game: 45 to 48 tickets a minute with 3 screens and 46 with 4, about 58 seats
dirty. So the Cleaner was the limit with 3 screens already, and a 4th room
only spread the same seats out. That is D-068's plan (3 screens need level 8,
4 need level 10), but level 8 didn't keep up with 3 either.

**The rule.** A walk longer than a job used to be lost: the Cleaner reached
another room after 3 s with one seat's work ready, not three. Now the time on
the way counts, up to one more seat (`StaffWork.onTheWay`), so they do the
first two seats of the next row one right after the other. No rate, speed or
price changes. The cleaner sim, 25 minutes, tickets a minute after minute 10:

| Cleaner | Screens | Before | D-095 |
| --- | --- | --- | --- |
| level 7 (58) | 3 | 44.6 | 47.9 |
| level 7 | 4 | 46.4 | 48.3 |
| level 8 (70) | 3 | 53.0 | **57.1: every guest of 3 screens, as D-068 says** |
| level 8 | 4 | 53.0 | 57.3 |
| level 9 (82) | 4 | 60.3 | 64.1 |
| level 10 (94) | 4 | 68.3 | 71.9 (Studio measured 75.2 before it, PR 72) |

- **The first hour is the same.** Below level 6 a seat's work takes longer
  than nearly every walk, so there is nothing to make up for
  (`tests/StaffWork.spec.luau`).
- **This does not make the 4th screen pay by itself.** With nobody helping it
  adds nothing at level 7 or 8: three full screens already bring the 57.6
  tickets a minute a level 8 Cleaner can keep up with. It starts to earn once
  the Cashier and the Cleaner are both at level 9. The game's own code run
  outside Studio (2026-12-26, showcase cinema, the first five minutes left
  out), tickets a minute:

  | Cashier | Cleaner | 3 screens | 4 screens |
  | --- | --- | --- | --- |
  | level 8 | level 7 | 47 to 51 | 47 to 53 |
  | level 8 | level 8 | 57.5 | 57.5 |
  | level 9 | level 9 | 57.7 | 66 |
  | level 10 | level 10 | 57.1 | 77 |

  With 4 screens PR #103's Studio test counted 60 at level 8 and 75 at
  level 10.
- **What it does.** It ends the drop to 42 after buying the 4th screen, and a
  3rd room fills by itself from level 8. "Train your Cleaner to Lv 8" became
  a goal for that, and the notice
  names the Cleaner once most of the seats stay dirty
  ([20-GUEST-ARRIVALS.md](20-GUEST-ARRIVALS.md)).
- **What makes the 4th screen pay (D-097).** The goals now ask for a level 9
  Cashier and a level 9 Cleaner before it. The Snack Worker still at level 5,
  as the goals leave them, 3 screens sell 57.5 tickets a minute and 4 sell
  68.2 in the showcase cinema: 19% more tickets and 15% more money from the
  day it opens. In the old order (Cashier 5, Cleaner 6) it was 30.0 with 3
  and with 4 ([24-GOALS.md](24-GOALS.md), "D-097").

## 6. Offline earnings [Release, built early]

D-023 set the idea and the 4 hours, D-100 the share (5%, it was
20%). How it is paid is D-078 (PROPOSED). The numbers are `Balance.offline`.
Code: `Logic/OfflineEarnings` (the rules), `Systems/OfflineEarnings` (the
payout), `WelcomeBackController` (the card); save v17 (`lastOnline`).

| Rule | Value | Status | Why |
| --- | --- | --- | --- |
| Rate | 5% of what your staff earn a minute with nobody at the counters: the AFK model of section 3, with every guest paying like a Common (no star guests), times the cinema stars' bonus (D-082: x1.25 at five stars) | D-100 (D-023 said 20%) | A night buys one big thing. No Cashier or no Cleaner, no offline earnings: it rewards hiring and training |
| Cap | 4 hours of time away | D-023 DECIDED | A welcome-back gift, not a replacement for playing |
| Minimum | Under 5 minutes away pays nothing | D-078 PROPOSED | A rejoin or a dropped connection is not a "welcome back". It can't be farmed anyway: being in the game always earns 20 times more |
| 2x Cash | Doubles it, like every sale. No separate "offline" pass | D-078 PROPOSED (D-023 planned it) | Convenience only (GAME_VISION section 8) |
| When | Once on join, as soon as your cinema is drawn and Roblox has said whether you own 2x Cash (25 s at most) | D-078 PROPOSED | Without that wait a 2x Cash owner could be paid single |
| The card | "WELCOME BACK!": how long you were away, the money big and gold with the cash pill's gold 2X tag when doubled, the rule in one line, COLLECT. Until then the cash ticket shows what you had before; as the card closes the coins fly to it and it counts up (D-104) | D-078 PROPOSED | The welcome-back moment is the point. The money is already in when the card shows: closing it any way keeps it |
| Nothing earned | A toast instead: "Welcome back! Hire a Cashier: with your Cleaner, they keep your cinema earning while you're away." (only once you have sold a ticket) | D-078 PROPOSED | Teaches the rule at the moment it would have paid |

**Safety (server only).** The save keeps `lastOnline`, the server's clock
(`os.time`) the last time you were in the game. A join pays from the save's
`lastOnline` to the moment the save loaded, so the seconds spent loading
count as played. Until that payment, `lastOnline` is left as the save had it:
a player who leaves (or whose server stops) before being paid is paid on the
next join, from the same moment. After it, `lastOnline` follows the clock
every second and as you leave, so every save holds it. Never twice: the cash
and the new `lastOnline` go into the same save in the same step. A clock that
ran ahead on another server pays 0, never less; junk in the save pays 0.
Saves from before v17 have no `lastOnline`, so their first join on the update
pays nothing (nobody is paid for time before it). The client only shows the
card.

**What it pays** (`lune run tools/economy-sim -- 240 goals follow casual
offline`, a player who follows the goals; the cinema's stars counted):

| Played so far | Staff alone a minute | Back after 1 h | Back after 4 h or more | Earned so far | 4 h away is worth |
| --- | --- | --- | --- | --- | --- |
| 10 min (only a Cleaner) | $0 | $0 | $0 | $1,147 | the hire hint toast |
| 15 min | $259 | $775 | $3,102 | $3,346 | 10 min of active play |
| 20 min | $375 | $1,123 | $4,494 | $6,212 | 10 min |
| 30 min | $913 | $2,738 | $11.0k | $18.1k | 10 min |
| 45 min | $1,284 | $3,852 | $15.4k | $43.8k | 10 min |
| 60 min | $1,941 | $5,822 | $23.3k | $79.7k | 9 min |
| 2 h | $2,818 | $8,452 | $33.8k | $263.8k | 9 min |
| 4 h | $3,679 | $11.0k | $44.1k | $779.1k | 10 min |

**Why 5% and not D-023's 20%.** D-100 trains the staff in the first hour, so
they earn three times as much by minute 40 as they did in the beta, and a
fifth of that is too much. The same player, 40 minutes a day (`-- 400 goals
follow casual day=40`, `share=0.2` for the middle column):

| | The beta, 20% | D-100's staff, 20% | D-100's staff, 5% |
| --- | --- | --- | --- |
| The first night pays | $19,000 | $61,600 | **$15,400** |
| Day 2: the 3rd screen | 15:44 in | 2:49 in, with five more goals in the same second | **5:42 in** |
| The second night pays | $95,900 | $128,300 | **$27,000** |
| Day 3: the 4th screen | 18:41 in | At once, with six more goals in the same six seconds | **9:34 in** |
| Everything that earns more is bought | Day 4 | Day 4 | **Day 6** |

So a night buys the next big thing and leaves something to play for, on every
day. 10% was tried too ($30,800): day 2 and day 3 opened the same way as with
20%. Idle games start small as well: Cookie Clicker's first offline upgrade
pays [5% for one hour](https://cookieclicker.wiki.gg/wiki/Prestige) and sells
more of both. The card shows the money, not the percentage.

If it feels stingy in a playtest, raise `Balance.offline.share`; nothing else
changes.

**Testing in Studio.** `/away 60` pays now as if you had been away 60
minutes (card and all); `/away 60 rejoin` makes your save say you left 60
minutes ago, so Stop and Play pays it through a real join. Test plan:
docs/testing/PR-081-offline-earnings.md.

**Not built.** A phone notification ("Your cinema earned $X while you were
away", docs/17 section 7.5): Roblox's experience notifications need an Open
Cloud API key, a scheduler outside Roblox, players who opt in (13+) and
100 visits. Andres's call later. A "while you're away: $X a minute" line in
the Staff menu would also teach the rule before leaving: a small follow-up.

The 2x Cash gamepass halves the time to buy everything (about 3.5 h of
content becomes under 2 h). That is normal for the genre, but it is one more
reason the MVP must not end too early.

## 7. Config changes to make (pipeline thread) [MVP]

(The plan's list of 2026-12-05, all done long ago. Today's values are in
section 0.) Decided, not in the code yet: the build-mode and showtimes PRs make these changes. Values in
**bold** change today's code.

**Done in the build-mode PR (D-027):** `Upgrades.Lobby` removed (save v3
refunds its levels); `GUEST_ARRIVAL_SECONDS` replaced by
`SHOW_CYCLE_SECONDS = 75`, with `MIN_GUEST_SEATS = 4` (a cinema with fewer
seats still gets that many seats' worth of walk-ins) and `GUEST_QUEUE_MAX = 12`
(the line is also cut short by whatever you build in front of the booth);
12 starter seats. The item numbers live with the items in
`src/shared/BuildCatalog.luau`, not in Config, so each item's numbers sit in
one place: the seat price (`seat`, `seat_row`), `ScreenPrices` and
`ScreenLandNeeded` (`screen.prices`, `screen.landNeeded`), `MAX_SCREENS`
(`screen.maxCount`) and `SEATS_PER_SCREEN` (`screen.audience`). Still to do:
staff (own PR) and show timers (showtimes PR; plan and simulation in
[07-SHOWTIMES.md](07-SHOWTIMES.md): income stays within 1 to 6% of this plan).

| Config key | Today | New | Note |
| --- | --- | --- | --- |
| `TICKET_BASE_PRICE`, `TICKET_PRICE_PER_LEVEL` | 5, 2 | 5, 2 | Keep |
| `SNACK_BASE_PRICE`, `SNACK_PRICE_PER_LEVEL` | 3, 1 | 3, 1 | Keep. Since D-032 they live in `Config.SnackMenu` (popcorn's `basePrice` and `pricePerLevel`, next to the other menu items) |
| `Upgrades.TicketBooth` | 50, x1.6, 10 levels | Keep | |
| `Upgrades.PopcornMachine` | 40, x1.5, 10 levels | Keep | |
| `Upgrades.Lobby` | 120, x1.8, 5 levels | **Remove once build mode ships** | The line's length comes from the lobby you build |
| `GUEST_ARRIVAL_SECONDS` | 4 (fixed) | **Replace with `SHOW_CYCLE_SECONDS = 75`** | Guests arrive every `75 / seats` seconds (6.25 s with 12 seats); waves come with showtimes |
| `FILM_SECONDS` | 40 | 40 | Plus about 35 s of getting in, out and cleaning = the 75 s cycle |
| New `STARTER_SEATS` | 10 (starter cinema on main) | **12** | With 10, one player can just serve everyone (8 guests a minute), so nothing pushes you to hire; 12 puts you slightly over. Only about 10% more income early, so this one is optional |
| New `SEATS_PER_SCREEN` | | **24** | |
| New `ScreenPrices`, `ScreenLandNeeded` | | **{2500, 12000, 40000}, {6, 10, 14}** | 2nd, 3rd, 4th screen |
| New `MAX_SCREENS` | | **4** | Amends D-001, see below |
| New `SEAT_PRICE` | | **50** | Flat. Land is the exponential gate, items stay flat (Restaurant Tycoon 3 style) |
| `Upgrades`: new staff entries | | **Cashier (baseCost 750, rate 6 (10 since D-054), +5 per level), SnackWorker (1000, 5, +4), Cleaner (400, 10, +6); costGrowth 1.45, maxLevel 10; `category = "Staff"`** | Staff are ordinary upgrades: level 1 is the hire, and `Economy.upgradeCost` already gives hire x 1.45^level, so they reuse the `RequestUpgrade` remote and `Upgrade_<id>` attribute with no new remote. `UpgradeDef` gains optional `category` ("Counter" or "Staff"), `rateBase` and `ratePerLevel` (per minute; rate = rateBase + ratePerLevel x (level - 1)). Agreed with the UI plan (PR #5). Since D-068 one list, `rates`, gives the number for each level |
| `Land` | 500, x1.5 | Keep | Paced well once land earns money |
| `RarityTiers` | Legendary 5 per 1000 | Keep | Scales with guests (section 2) |

**What this changed in earlier decisions (decided with D-022):**

- **D-001** said "1 to 2 auditoriums" in the MVP. The MVP now allows up to 4
  screens, because otherwise land tiles 7 to 12 earn nothing and the MVP ends
  after about an hour. A screen is the same placeable item as the first one,
  so screens 3 and 4 cost one Config number, not new code. With only 2, the
  MVP runs out of goals at about 75 minutes.
- **The starter cinema** gets 12 seats instead of 10 (GAME_VISION section 4
  updated). Today's greybox keeps 10 until build mode replaces it.

## 8. What playtests must check

| Question | How to measure | If wrong |
| --- | --- | --- |
| Can one player really serve about 8 guests a minute by hand? | Time 5 minutes of play with no staff | Change `handTicketSeconds`, `handSnackSeconds` in the simulation, then rebalance |
| How many seats fit on one land tile? | Count after the first build-mode playtest | Change `roomPerTile` |
| Does saving 12 minutes for screen 3 feel boring? | Ask playtesters around minute 80 | Lower screen 3 to $9k |
| Is the first hour too fast on the 2x Cash pass? | One playtester with the pass on | Raise screen and land prices, not sale prices |
| **Answered 2026-12-27 (Andres, with the pass on):** the first minutes were too fast with or without it | The pass brought staff, films and rooms about twice as soon; the flood of guests was ours ([37-EARLY-GAME.md](37-EARLY-GAME.md), "What the 2x did") | D-100: the opening crowd, the order of new things and the prices; Studio starts without passes |

## 9. How much each piece helps the game (1 to 10)

Andres asked for an honest score per feature: how much it makes the game good
and popular. These are **expected** scores for the plan, before anything is
playable. Plans get no score on the one scoreboard,
[FEATURE_SCORES.md](FEATURE_SCORES.md) (D-026); the real score goes there
after build mode is tested in Studio. Same scale as there: 1 to 3
barely noticed, 4 to 6 needed or nice, 7 to 8 a reason to stay or come back,
9 to 10 a hook people share.

| Piece | Tag | Score | Why, honestly |
| --- | --- | --- | --- |
| Seats bring guests (D-021) | [MVP] | **8** | The backbone: without it build mode is decoration and land is a 10-hour grind. It is how Restaurant Tycoon 3 and Retail Tycoon 2 make building pay. Players never see it as a feature; they feel "my cinema grows" |
| Staff you hire and train, no wages | [MVP] | **7** | Watching your cinema run itself is the tycoon payoff, and many Roblox players leave a tycoon running while they do something else. Freeing your hands is the first big moment (minute 14) |
| Up to 4 screens | [MVP] | **6** | Gives goals at 38 min, 90 min and about 3 h 20 (about 2 h 40 since D-068), which keeps a session going. Still "more of the same", not a new reason to play |
| Cinema stars (D-082, [33-CINEMA-STARS.md](33-CINEMA-STARS.md)) | [Release], built early | **6** | Answers "what does decorating do?": lights and decor earn stars, each +5% on every sale. Gives the "Buy 3 decorations" goal a payoff and the late game something to buy. A common tycoon mechanic, not a reason to try the game. Tested in Studio 2026-12-25 ([PR-086](testing/PR-086-cinema-stars.md)): 6 |
| Offline earnings | [Release], built early | **6** | A "while you were away" gift brings people back the next day. It is common in idle and simulator games, so it gets nobody to try ours. Built (D-078); its real score goes on the scoreboard after its Studio test |
| Flat item prices, land as the expensive gate | [MVP] | **5** | Feels fair and lets players build freely. Invisible when it works, which is the point |
| Ticket and popcorn price upgrades | [MVP] | **4** | Fine for the first 15 minutes, then a dull "+$2". Already in the game |
| 12 starter seats instead of 10 | [MVP] | **3** | Only changes how busy the first 5 minutes feel |
| The economy plan as a whole | [MVP] | **7** | It can't make the game popular on its own; building, show-off layouts and Legendary creatures do that. But a bad economy kills a tycoon in the first hour, and this one makes building pay |

Biggest risk: after about 3 hours the curve flattens and the MVP runs out
of goals at about 3.5 hours. That is fine for playtests. At launch, [Release]
content (cinema level, snack sizes) has to extend it; Rare and Epic guests
(D-094) don't, they add income.
The star rating came early as cinema stars (D-082): its 5th star (about
$5,600 to $12,000 of decorations, at minute 74 for the sim's player) and the
+25% stretch the middle a little, not the end.

DECISION (D-021, DECIDED): Guests per minute come from seats (one guest per seat per 75 s show cycle), limited by ticket, popcorn and cleaning speed; building seats, screens and land is what raises income. Replaces the fixed 4 s arrival.
DECISION (D-022, DECIDED): MVP prices per docs/ECONOMY.md: flat $50 seats, screens $2.5k/$12k/$40k (max 4, needs 6/10/14 tiles; amends D-001), staff hired once and trained to level 10 (x1.45) with no wages, 12 starter seats; land and price upgrades unchanged.
DECISION (D-023, DECIDED; its 20% becomes 5% with D-100): Offline earnings [Release] = 20% of staff-only income, capped at 4 hours, computed by the server on join.
DECISION (D-078, PROPOSED): Offline earnings are paid once on join, after the cinema is drawn and the 2x Cash answer (2x Cash doubles them), from the save's lastOnline (save v17) to the join; under 5 minutes away pays nothing; a WELCOME BACK card shows it, or a toast naming who to hire when the staff earned nothing.
DECISION (D-068): Staff levels 6 to 10 add twice as much as levels 2 to 5 (level 10: cashier 80, snack worker 61, cleaner 94 a minute), so level 10 staff keep up with 4 full screens; levels 1 to 5 and every price unchanged. Changes D-022's staff numbers.
DECISION (D-070, DECIDED): Only guests at the booth take the ticket line's places; guests set off from the street as the booth's pace makes room for them (at most 32 on their way), so 4 full screens take in all 76.8 guests a minute. A guest who walks in to a full line walks out (a star never); "Train your Cashier" only while the booth's line is full.
DECISION (D-071, DECIDED): The cleaner cleans the seats guests hold nearest first (a guest it can see only breaks ties), a held seat whose trash is two shows old before all, other trash oldest first, so a level 10 cleaner keeps a 4-screen cinema selling. No rate, speed or price change.
DECISION (D-072, DECIDED): The cleaner walks faster from level 6, 1.6 studs a second a level up to 24 (a player's walk) at level 10; levels 1 to 5 keep 16, so the first hour is the same. With D-070 and D-071 a level 10 cleaner then keeps 4 full screens selling (Studio: 75.2 tickets a minute after 10 minutes, against 58.6 at 16).
DECISION (D-082, PROPOSED): Cinema stars [Release, built early]: lights and decor add appeal by price (only the first 4 of each item count), 140/350/650/1,000/1,400 appeal gives 1 to 5 stars, each +5% on every ticket and snack sale and on offline earnings, paid in whole dollars; counted by the server from the layout, no save change (docs/33-CINEMA-STARS.md).
DECISION (D-094, DECIDED 2026-12-26): The first Rares (Occhio Occhio Tarsio, Bu Bu Opossum) and the first Epic (Mah Mah Volpe) come as guests [Release, built early]: Rare 220 and Epic 70 in 4,000, half of what D-045 planned, paying x2 and x5; the average guest pays x1.17 instead of x1.05 and no milestone moves by a day. The Legendary and Mythic odds stay.
DECISION (D-100, DECIDED): The first half hour is calmer [MVP]: a new cinema draws half its guests and all of them after 250 tickets sold, new things come one at a time, hires cost $200/$300/$400 and work faster, land starts at $1,000, the 4th screen is $50,000, a night away pays 5% instead of 20%, and every price is a round number in src/shared/Balance.luau. Changes D-021's opening, D-022's prices and rates, D-023's share, D-028's pace target (docs/37-EARLY-GAME.md).
