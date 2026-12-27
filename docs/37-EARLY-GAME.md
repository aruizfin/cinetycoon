# The first half hour

**Status: DECIDED (D-100), 2026-12-27.** [MVP]. From Andres's live playtest
of the beta (2026-12-27, 07:47 to 08:24 UTC). Every number is a first guess
until somebody new has played it; they live in one small file,
`src/shared/Balance.luau`.

The cinema now opens quiet: half the guests, one job at a time, one new
button at a time, and the crowd grows with every ticket sold. After about half
an hour the crowd is as big as it was, and a player has earned about what they
had in the beta by then ($18,200 against $19,700 in the simulator, $17,200
against $17,800 in the newcomer bot's games). The next hour is a little faster
than before, because the staff keeps up; from the third hour on the difference
is under 10%.

## 1. What the playtest said and what changed

"Measured" is the beta build, played three times for 30 minutes by a bot that
behaves like a newcomer (section 11), without the 2x Cash pass. A count is the
average of the three games, a time is the middle one.

| Andres's note | Measured in the beta | What changed |
| --- | --- | --- |
| "It's a lot of things happening, a lot of clients, a lot of things that I'm seeing, and I can't understand what's happening" | From minute 1 to 10, guests waited for a ticket, for a snack and for a clean seat at the same time 59% of the time | One job at a time (section 4), one button at a time (section 5), one goal at a time with 8 seconds to read it (section 7) |
| "You shouldn't have this many people" | 10 guests a minute from the first minute, 7 in line on average | A new cinema gets half the crowd its seats can hold; it is full after 250 tickets, about minute 23 (section 3) |
| "I'm cleaning while they're guests, I think movies have to be maybe slower, or that the cinema has a little bit more of seats" | 9.6 guests a minute for 12 seats: every dirty seat blocked somebody | Half the crowd leaves half the seats free, so cleaning can wait. Films keep their 40 seconds and shows their 75 (D-028): all 14 films, their music and the audience's reactions are timed to them |
| "New film. I'm getting them too easier" | First film at 2:59, seven by minute 24 | First film at 13:26, four or five by minute 30 |
| "I already have 1 star" | At 4:59, for any two decorations | A goal of its own, at 14:45: about $280 of decorations |
| "Terrain is 500, but to grab an employee is 750" | Land $500, Cashier $750 | Staff from $200 to $400, land from $1,000 (section 6) |
| "Why is he 841? I think I'd leave it in the multiples" | Prices came from a formula | Every price is written by hand and round |
| "He's slow" and "It is so expensive these guys. To train them and hire them" | A new Cashier sold 10 tickets a minute, a new Snack Worker served 5 | 15 and 10; the first training costs less than the hire, and the training a goal asks for empties the line (section 6) |
| "You have the a legendary guest arriving, but not the main one that you have statues at the middle of the city" | The first Legendary between 4:40 and 7:43, always the Pellicano | The first comes at about minute 8 to 10, the second at about minute 23, and none by luck in between. Which creature it is belongs to D-103. Before them comes a small one: your third guest (section 3) |
| "I think projectors should be more expensive" as you expand | $150 each | $150, $500, $1,500, $4,000; the 4th screen costs more too |
| "Shop 2x cash. Okay, that's why it's 2x" | Studio gave the team's accounts both passes, so the whole playtest ran at double money | Studio starts without passes (section 9) |

Not taken: experience points for the player ("I should also be able to upgrade
myself") are a good idea for [Release]. They would add one more thing to learn
in the minutes this empties.

## 2. What the best tycoons do

| What they do | Where | What we take |
| --- | --- | --- |
| Restaurant Tycoon 3 opens with two tables for two and 100 cash. Guests come faster only when the player buys advertising ("customer spawn rate"), one step at a time | [RT3 wiki, restaurant](https://rt3.fandom.com/wiki/Restaurant), [upgrades](https://rt3.fandom.com/wiki/Upgrades) | The crowd starts small and the player makes it grow |
| Its first worker costs $250, the first training $200, the first bigger plot $1,200. Every price is round | [workers](https://bloxodes.com/wiki/restaurant-tycoon-3/workers), [upgrades](https://bloxodes.com/wiki/restaurant-tycoon-3/upgrades) | Staff cost less than land; the first training costs less than the hire; round prices |
| Its special guests wait for the restaurant's rating: a birthday party at 1 star, a critic at 2, a celebrity at 3 | [Namuwiki](https://en.namu.wiki/w/Restaurant%20Tycoon%203) | Creatures come one kind at a time, the small ones first |
| The first minutes: serve by hand, then a waiter and a cook, then new tables | [Deltia's guide](https://deltiasgaming.com/restaurant-tycoon-3-roblox-a-beginners-guide/), [Sportskeeda](https://www.sportskeeda.com/roblox-news/restaurant-tycoon-3-a-beginner-s-guide) | Tickets, snacks, cleaning, an upgrade, a seat, then staff |
| In Restaurant Tycoon 2 players hire once they have four tables or more | [guide](https://www.narcosis-the-game.com/?p=2002) | The first hire comes with the first four extra seats |
| Retail Tycoon 2 sells its first workers for $200 each | [notes](https://mynameisntrealhere.github.io/KnowledgeBases/Retail%20Tycoon%202/pages/employees-aa-overview.html) | $200, $300 and $400 |
| Supermarket Simulator sends "only few customers" on the first days | [guide](https://www.gamenguides.com/supermarket-simulator-beginners-loans-and-cashiers-guide) | About 5 guests a minute at first |
| Roblox counts the new players who leave in their first 60 seconds, and in their first three minutes, and calls it one of the most important signals for recommending a game ("first play bounce rate") | [discovery](https://create.roblox.com/docs/discovery) | What our icon promises, a creature, walks in inside the first minute |
| Roblox: players decide within minutes, and what they don't need yet should wait | [onboarding](https://create.roblox.com/docs/production/game-design/onboarding), [techniques](https://create.roblox.com/docs/production/game-design/onboarding-techniques) | The first ticket still comes in 13 seconds; only the extra jobs and buttons wait |
| Cookie Clicker pays nothing for a closed game at first, then 5% for one hour, and sells more of both | [wiki](https://cookieclicker.wiki.gg/wiki/Prestige) | A night away starts small (section 6) |

These are fan wikis and guides, not the developers' own numbers. A slow start
can also bore people: a typical visit to a Roblox game lasts about a quarter
of an hour ([rolearn](https://rolearn.dev/guidance/first-week-retention-optimization/)),
so the first ticket, creature, snack, film and upgrade all happen inside two
minutes, and the first Legendary by minute 10.

## 3. The crowd grows with the tickets you sell

A seat brings one guest per show (D-021). In a new cinema only half the seats
do, and the share grows with every ticket the save has sold until all of them
do at 250 (`Logic/Crowd`, `Balance.crowd`). It goes by tickets, not by the
clock, so a player who takes their time has a crowd that waits for them.

| Tickets sold | Guests a minute with 12 seats | Places in the line | Seconds they wait for a snack | What else |
| --- | --- | --- | --- | --- |
| 0 | 4.8 | 3 | 90 | Everybody only wants a ticket. The third guest is a small creature |
| 3 | 4.9 | 3 | 89 | Guests start to order snacks; the first two orders come for sure |
| 15 | 5.1 | 4 | 86 | More Rare creatures, by luck |
| 45 to 60 | 5.7 to 6.0 | 7 to 9 | 79 to 76 | The first Legendary, once. The second between 270 and 330, or 15 minutes after the first |
| 80 | 6.3 | 11 | 71 | The first Epic creatures |
| 250 | 9.6 | 12 (what the lobby holds) | 30 | The full crowd |
| 300 | 9.6 | 12 | 30 | Mythic guests |

**The third guest says hello.** It is always a Rare, the tarsier or the
opossum (`Balance.crowd.hello`). In the first version of this plan the first
creature came at 5:58, against 1:46 in the beta (by luck: 0:43 to 6:24).
That is too long for a game whose icon is a creature, and Andres liked meeting
them. It adds nothing to follow:
it takes the place of a person, so the line is no longer, it only wants a
ticket like the two before it, and it walks in at 0:27, in the quiet between
the first sale and the first snack order. The bot's first ten minutes stay as
calm: all three jobs wait 10% of the time with it, 9% without. If the player
leaves before it bought its ticket, it comes again next time.

**One Legendary, then a pause.** Between a save's first Legendary and its
planned second one, none comes by luck (`Logic/Rarity`). In the first real-time
game in Studio the second walked in 30 seconds after the first. Four in ten
new players would have had one that soon, and two in a minute are just two more
guests.

**They wait longer for their snack** (`Crowd.patience`): 90 seconds in a new
cinema, 30 in a full one. The goals send you into build mode for a minute at a
time, and at first nobody else serves. In that same game eleven guests left
the snack bar with an angry face while the player decorated.

While the line is short because the cinema is new, nobody is turned away and
no notice says the line is full. A save that sold more than this before D-100
notices nothing. Offline earnings count the same share.

## 4. The guide: each job a few times before the next

[08-ONBOARDING.md](08-ONBOARDING.md) has the whole guide. Five steps as
before, in the order the cinema itself brings the jobs: sell 3 tickets, serve
2 snacks, clean 3 seats, buy an upgrade, add a seat. The hand points at the
work there is while a step has to wait.

## 5. Buttons come in one at a time

The screen starts with your cash and the settings gear (`Logic/HudReveal`,
`Balance.reveal`). A button pops in when you first need it and stays.

| Button | Comes in | At the latest | In the bot's game |
| --- | --- | --- | --- |
| UPGRADES | The guide's upgrade step, once you can afford one | The end of the guide | 1:23 |
| BUILD | The guide's build step, once you can afford a seat | The end of the guide | 2:27 |
| STAFF | The first goal that wants somebody hired | 60 tickets sold | 5:55 |
| Stars, by your cash | The first goal that wants decorations, or your first star | 80 tickets | 10:01 |
| SHOP | After the first film and before the first star, when nothing else is new | 110 tickets | 14:19 |

Skipping the guide brings UPGRADES and BUILD at once. An older save has them
all from the start.

## 6. Prices and staff

**The rule:** fives under $100, tens under $200, fifties under $1,000, five
hundreds under $10,000, thousands from there. `tests/Balance.spec.luau` checks
every price in the game against it, the build catalog's too. Each list costs
about what it cost before in total (96 to 111%), but starts cheaper, so the
long game keeps its length.

| What | Before | Now |
| --- | --- | --- |
| Cleaner: hire, then Lv 2, 3, 4, 5 | $400, 580, 841, 1,219, 1,768 | $200, 150, 350, 800, 1,500 |
| Cashier | $750, 1,088, 1,577, 2,286, 3,315 | $300, 250, 600, 1,500, 3,000 |
| Snack Worker | $1,000, 1,450, 2,103, 3,049, 4,421 | $400, 350, 800, 2,000, 4,000 |
| Ticket Booth, Lv 1 to 5 | $50, 80, 128, 205, 328 | $40, 80, 150, 250, 400 |
| Popcorn, Lv 1 to 5 | $40, 60, 90, 135, 203 | $30, 50, 80, 150, 200 |
| Soda | $150, 240, 384, 614, 983 | $150, 250, 400, 600, 1,000 |
| Hot Dogs | $500, 800, 1,280, 2,048, 3,277 | $500, 800, 1,500, 2,000, 3,500 |
| Land, tile 1 to 6 | $500, 750, 1,125, 1,688, 2,531, 3,797 | $1,000, 1,500, 2,000, 3,000, 4,000, 5,500 |
| 2nd, 3rd, 4th screen | $2,500, 12,000, 40,000 | $2,500, 12,000, 50,000 |
| Projector, 1st to 4th | $150 each | $150, 500, 1,500, 4,000 |

The levels not shown here are in `Balance.luau` and
[ECONOMY.md](ECONOMY.md) section 0.

**Each room has its staff level.** Every training a goal asks for is made for
the room the goal before it built, so paying for it empties the line:

| Level | Keeps up with | Cashier, tickets a minute | Snack Worker, orders | Cleaner, seats |
| --- | --- | --- | --- | --- |
| 1 | The starter's 12 seats | 15 (was 10) | 10 (5) | 12 (10) |
| 2 | One full screen, 24 seats | 20 (15) | 14 (9) | 24 (16) |
| 3 | 36 seats | 30 (20) | 20 (13) | 36 (22) |
| 4 | Two full screens, 48 | 40 (25) | 27 (17) | 48 (28) |
| 5, 6, 7 | Steps toward the third room | 45, 50, 55 (30, 40, 50) | 31, 35, 40 (21, 29, 37) | 53, 58, 64 (34, 46, 58) |
| 8 | Three full screens, 72 | 60 (60) | 45 (45) | 70 (70) |
| 10 | Four, 96 | 80 (80) | 61 (61) | 94 (94) |

This is the part of the plan that changed most while it was built. With
D-068's speeds two full screens needed level 6, but the goals ask for 3 and 4
by then. In the bot's second round everybody was trained, the money was
spent, and from minute 31 to 50 all three jobs still waited half of the time:
"It is so expensive these guys. To train them and hire them, and also I do it
just so faster", half an hour later. The Cleaner has a quarter to spare
because they also walk. Levels 8 to 10 stay as D-068 set them, so the late
game earns what it did. "Make staff easy to manage" (D-101) agreed the prices
and builds on these numbers.

## 7. The goals

[24-GOALS.md](24-GOALS.md) has the list and its times. What D-100 changes:

- **One new thing per goal.** After the name you just sell for a while ("Sell
  25 tickets"), then four seats, then the first helper. Prices, the Cashier,
  decorations, soda, the first film, the first star, land and Hot Dogs each
  get their own place.
- **Two helpers before you decorate.** Decorating takes you out of the lobby,
  so it comes once the Cleaner and the Cashier work. In the bot's third round
  it came 14 seconds after the first Legendary walked in, and the player was
  looking at a building grid while it stood at the counter.
- **All three helpers before the first star.** The star takes a minute or two
  of decorating. At first the Snack Worker came after it, at 15:07. Played in
  real time, minutes 10:50 to 13:35 were flat (the only goal was "Sell 100
  tickets", and the Cashier sells them), and then guests gave up on their
  snacks while the player decorated. Now you save up for the Snack Worker at
  the snack bar, the 100 tickets come almost by themselves, and nobody waits
  for you when you decorate.
- **The star goal shows the way.** Its bar says "160/250 appeal" and every
  decoration moves it. It said "0/1 stars" until the end.
- **8 seconds between two goals.** Goals you had already met were paid half a
  second apart: three rewards nobody could read.
- **Films later and further apart.** The first at "Sell 100 tickets", one with
  each of the bigger steps after it.
- **Every bigger room is followed by its training**: all three staff to Lv 3
  after 36 seats, to Lv 4 after 48, to Lv 5 before the 3rd screen. The bot's
  first round showed why: nobody had told the player to train anyone until
  after the 3rd screen.
- **A full first room pays for the second**: "Get 20 guests into one show"
  gives $1,000 of the $2,500 (it gave $250).

## 8. Before and after

The same bot and the same half hour, the beta and now, three games of each.
Without the 2x pass:

| What it met | Minutes 1 to 10, beta | Now | Minutes 11 to 30, beta | Now |
| --- | --- | --- | --- | --- |
| All three jobs waiting at once | 59% | **7%** | 78% | **10%** |
| Nothing waiting: time to look around | 4% | **28%** | 0% | **26%** |
| Guests in line, on average | 6.9 | **0.4** | 7.9 | **0.4** |
| Messages a minute | 3.8 | **2.8** | 2.6 | **2.4** |
| Guests a minute | 10.1 | **6.4** | 19.8 | **18.8** |
| Guests who left because the line was full | 27 | **0** | 32 | **0** |

With the 2x pass, as Andres played it (one game of each):

| What it met | Minutes 1 to 10, beta | Now | Minutes 11 to 30, beta | Now |
| --- | --- | --- | --- | --- |
| All three jobs waiting at once | 69% | **13%** | 89% | **33%** |
| Nothing waiting: time to look around | 3% | **30%** | 1% | **26%** |
| Guests in line, on average | 7.8 | **0.3** | 9.1 | **1.0** |
| Messages a minute | 5.5 | **3.7** | 1.5 | **2.6** |
| Guests a minute | 12.4 | **7.0** | 24.9 | **23.6** |
| Guests who left because the line was full | 22 | **0** | 139 | **0** |

When each thing comes for the first time (the middle one of three games):

| The first ... | Beta | Now | Beta, 2x | Now, 2x |
| --- | --- | --- | --- | --- |
| ticket sold | 0:17 | **0:14** | 0:17 | 0:14 |
| snack served | 0:24 | **0:53** | 0:24 | 0:53 |
| seat cleaned | 1:17 | **1:17** | 1:17 | 1:23 |
| upgrade | 0:52 | **1:23** | 0:34 | 1:30 |
| thing built | 1:21 | **2:26** | 1:21 | 1:39 |
| goal in the goal box | 1:24 | **2:35** | 1:30 | 1:47 |
| Rare creature | 1:46 | **0:28** | 0:55 | 0:28 |
| helper, the Cleaner | 6:52 | **7:43** | 4:00 | 5:56 |
| Legendary | 5:33 | **8:31** | 6:41 | 8:08 |
| Cashier | 11:28 | **9:18** | 7:14 | 6:36 |
| decoration | 4:41 | **10:10** | 2:57 | 7:09 |
| soda | 7:01 | **10:46** | 4:14 | 7:46 |
| Snack Worker | 17:00 | **12:23** | 9:25 | 8:08 |
| film won | 2:59 | **13:26** | 2:09 | 12:53 |
| Epic creature | 3:58 | **13:44** | 8:46 | 12:46 |
| cinema star | 4:59 | **14:45** | 3:12 | 14:57 |
| land tile | 9:22 | **18:36** | 6:05 | 16:01 |
| hot dog | 17:31 | **19:26** | 9:40 | 16:10 |
| second Legendary | 19:42 | **23:32** | 15:45 | 22:33 |
| 2nd screen | 23:26 | **23:54** | 12:29 | 19:31 |

**The real game agrees.** The bot also played in Studio, in real time from the
first second, twice on 2026-12-27
([PR-116](testing/PR-116-early-game.md)):

| | Offline, the middle of three | Studio, before the five fixes | Studio, now |
| --- | --- | --- | --- |
| Cleaner | 7:43 | 7:44 | 7:27 |
| First Legendary | 8:31 | 9:20 | 8:54 |
| Cashier | 9:18 | 9:36 | 9:52 |
| Snack Worker | 12:23 | 15:07 | **12:53** |
| First film | 13:26 | 13:35 | 13:32 |
| SHOP button | 14:19 | 12:41 | **14:25** |
| First star | 14:45 | 14:53 | 14:48 |
| Cleaner Lv 3 | 15:41 | | 15:39 |
| All three jobs waiting, minutes 1 to 10 | 7% | 3% | 6% |
| Nothing waiting, minutes 1 to 10 | 28% | 20% | 34% |
| Guests who gave up on a snack, minutes 11 to 16 | 0 | 11 | **0** |

## 9. What the 2x pass did to the playtest

Roblox says the group owner's account owns every pass of the game, so the
playtest ran at double money from the first sale. To find out how much of the
speed was that, the same bot played the beta with and without it (one game
each):

| The beta | Without the pass | With 2x Cash |
| --- | --- | --- |
| Guests a minute, minutes 1 to 10 | 9.8 | 12.4 |
| All three jobs waiting, minutes 1 to 10 | 61% | 69% |
| First worker | 6:51 | 4:00 |
| 2nd screen | 23:26 | 12:28 |

So the pass brought staff, films and rooms about twice as soon, and the crowd
of the first minutes was our own number. That is why the crowd changes this
much and the money of the first half hour only a little, and why the new pace
is set for a player **without** the pass. In Studio every pass now starts
switched off; `/pass DoubleCash on` switches one on. Live servers never do
this.

## 10. Earlier decisions this changes

All DECIDED by Andres's card "Merge it" (2026-12-27, 21:55 UTC), which named
the 5% a night.

| Decision | What it said | What it becomes |
| --- | --- | --- |
| D-021 | Every seat brings a guest every 75 seconds, from the first second | The same at a full crowd; a new cinema starts at half and is full at 250 tickets |
| D-022, D-054, D-068 | Staff prices and speeds, upgrade and screen prices | Section 6. Levels 8 to 10 keep D-068's speeds |
| D-017, D-019 | Land from $500, 1.5 times more for each tile | From $1,000, a round price for each tile |
| D-029, D-069 | The guide's five steps, one of each: ticket, snack, upgrade, clean, build | 3 tickets, 2 snacks, 3 seats cleaned, an upgrade, a seat. The funnel's steps follow |
| D-023 | A night away pays 20% of what the staff sells alone, for up to 4 hours | 5%, still for up to 4 hours |
| D-032 | Snack orders from the first guest; everybody waits 30 seconds for theirs | From the fourth guest; they wait 90 seconds at first, 30 from 250 tickets on |
| D-033 | A projector costs $150 | $150, $500, $1,500, $4,000 |
| D-039, D-045, D-067 | The first Legendary between tickets 30 and 60 | Between 45 and 60. The second stays: tickets 270 to 330, or 15 minutes after the first. New: none by luck in between |
| D-094, D-096 | Rare and Epic guests from the first minute, by luck | The third guest is a Rare for sure; then Rares after 15 tickets and Epics after 80. The odds stay |
| D-054, D-058, D-079, D-083 | The order and rewards of the first goals, and which of them win films | A new order, six new goals, later films |
| D-093, D-095, D-097 | The late goals' numbers | Same goals and awards, new numbers; "Train all 3 staff to Lv 5" moves before the 3rd screen, by D-097's own rule: the staff first, then the room |
| D-082 | Stars at 140, 350, 650, 1,000 and 1,400 appeal | 250, 450, 750, 1,100 and 1,500 |
| D-056 | The starter's gifts are 10 appeal short of the first star | 120 short |
| D-059 | In Studio you own what Roblox says you own | In Studio every pass starts switched off |
| The pace target of the playtests: "never 3 minutes without a purchase" | It was met, and it was the wrong target: it pushes more things into every minute | Calm first: section 8's marks |

Not changed: 75-second shows with 40-second films (D-028), the odds of every
rarity (but for the pause after the first Legendary), the 14 films, the awards,
and the length of the long game when it is played in one go: the 4th screen at
about 1:50 of play (it was 1:54), the last land tile at about 2:21 (2:26),
$787,500 earned after four hours ($750,000).
Played 40 minutes a day it lasts longer, because the nights pay less: the last
thing that earns more is bought on day 6 (it was day 4).

## 11. How it is built and how to measure it

| Part | Where |
| --- | --- |
| The numbers: prices, staff speeds, land, crowd, the third guest, buttons, the gap between goals, what a night pays | `src/shared/Balance.luau`; Config hands them to the game |
| The crowd, its third guest and its patience | `Logic/Crowd` (pure, `tests/Crowd.spec.luau`), used by `Systems/BoxOffice` and `Systems/OfflineEarnings`; `Rarity.nextGuest` counts the guests |
| The pause after the first Legendary | `Logic/Rarity`, `quiet` (`tests/Rarity.spec.luau`) |
| Which button shows | `Logic/HudReveal` (pure, `tests/HudReveal.spec.luau`), used by `HudController`, `StarsController` and `CounterBubbleController` |
| The guide | `Logic/Tutorial`, `TutorialController` |
| The goals, and the star goal's bar | `Logic/GoalChain` (`barOf`), `Systems/Goals`, `GoalController` |
| Passes off in Studio | `Systems/Passes` |

- **No client decides anything.** The server counts tickets, rolls guests and
  pays goals as before; the two new player attributes are for drawing.
- **The save** gets a new version number and no new field: goals are saved by
  id, and the version keeps an older server from dropping the new ones. A
  goal already done stays done, whatever its new place.
- **An old save** meets no smaller crowd, keeps every star it has the appeal
  for, and gets the new goals it already meets paid once, 8 seconds apart.
  Someone who has one star today with less than 250 appeal loses it until
  they add decorations.

**The economy simulator** (`lune run tools/economy-sim -- 60 goals follow`)
plays the same numbers in a second. It never waits, reads or walks.

**The newcomer bot** runs the game's real server and client code without
Studio. It reads every message at the speed of a slow reader, walks to every
job, does one thing at a time, follows the guide and then the goal box, and
notes each half second what is waiting. It lives in the project files,
`early-game/kit/` (README there): `lune run early.luau <repo> 30 out.json`.
Half an hour of play takes about two and a half minutes. `SEED=1` in front
plays another evening: other guests, other luck.

## 12. Honest limits

- A bot is not a child on a phone. It never gets bored, never explores and
  never misreads. What it can say is how many things ask for attention at
  once; if it is *fun*, only a new player can.
- **A slow reader is still busy.** The bot also played three times as a slow
  person, who needs about twice as long to find, read and decide. All three
  jobs wait for them 34% of minutes 1 to 10 (17 to 50%), more than the 20%
  this set out to reach; the beta's was 41%. It is a different kind of busy:
  about 1 guest in line instead of 8, and nobody leaves (46 did). Their rush
  is minute 7 to 11, until the Cashier comes at about 10:40. In minutes 12 and
  13, while they save up for the Snack Worker, about five guests give up on a
  snack. After that it is 19% (the beta: 76%). A quick person who skims has
  it calmest: 0% and 2%.
- **The first minute is quiet**: a guest every 12 seconds, and nothing to do
  for three quarters of it. The first sale comes at 0:14 and the first
  creature at 0:28. If a new player still looks bored there,
  `Balance.crowd.from` is the number to raise.
- **Films repeat before the first new one.** A new cinema shows its six
  opening films by minute 7 and a half and repeats them until about 13 and a
  half. Andres likes winning films, so they stay rare; one more opening film
  (`Config.OPENING_FILMS`) is the fix if somebody notices.
- **Every new room brings a rush** until its staff is trained: about two
  minutes after the 2nd screen. The 3rd room's is long: it needs level 8
  staff, the goals get there ten minutes later, and until then all three jobs
  wait 69% of the time. "Make staff easy to manage" (D-101) adds more
  people for that room next.
- **Saving for the 3rd screen takes 6 minutes** in which the goals have
  nothing else to buy (minute 47 to 54). A player who stops at minute 40
  finds that money the next day.
- **With the 2x pass minutes 21 to 30 stay busy** (all three jobs wait 66% of
  the time, was 96%): money builds rooms faster than anyone can staff them.
  And "Sell 100 tickets" stands for almost five minutes (8:06 to 12:53),
  because tickets don't come faster with money.
- **A night away may look small on the card**: $15,400 after a first day that
  earned $44,000. It is the simulator's number, not a person's. If players
  shrug at it, `Balance.offline.share` is the number to raise; at 10% day 2
  and day 3 already open with everything bought in one go again.
- The guide hands over quickly: the first upgrade comes 6 to 8 seconds after
  the first clean seat, and the goal box 9 seconds after build mode. Those are
  steps of one lesson, but they are closer than the 20 seconds this set out
  to keep between two new things.

## 13. The score, judged as a new player

Is the first half hour calm and clear? **7 out of 10.** Calm is an 8, clear
is a 7, and the weaker one counts.

| What it has to be | Beta | Now | |
| --- | --- | --- | --- |
| All three jobs waiting at once, minutes 1 to 10: at most 20% | 59% | 7% | Yes; for a slow reader 34% |
| The same, minutes 11 to 30: at most 50% | 78% | 10% | Yes |
| Guests in line in the first 10 minutes: at most 3 on average | 6.9 | 0.4 | Yes |
| Messages in the first 10 minutes: at most 3 a minute | 3.8 | 2.8 | Yes |
| Never two new things within 20 seconds, first 30 minutes | 7 or 8 times | 4 or 5 times: the first sale and the small creature, two steps of the guide, the goal box after it, and an Epic guest by chance near the first film | Almost |
| Something new or something to buy at least every 2 minutes | Up to 4:16 | Up to 2:46, saving for land | Almost |

It took seven rounds to get here:

| Round | What the bot's game showed | What changed |
| --- | --- | --- |
| 1 | Full lines again after the 2nd screen: no goal asked for training before the 3rd | Training goals after each new room |
| 2 | Everybody trained and the line still full: from minute 31 to 50 all three jobs waited half the time | A staff level for each room |
| 3 | The first Legendary walked in while the player was decorating | Decorations after two helpers; a Cleaner with time to walk; the 3rd screen back at $12,000 |
| 4 | Nobody leaves in the first 50 minutes; one new thing a minute. But the first creature came at 5:58 while the icon promises creatures, and the first night paid for six goals at once | The third guest is a small creature; a night away pays 5% |
| 5 | As calm as round 4, with a creature in the first minute | Ready for Studio |
| 6, in Studio | In real time as calm as offline, and minute for minute the same. But a second Legendary 30 seconds after the first; nothing to do from 10:50 to 13:35; eleven guests who gave up on a snack while the player decorated; a star goal whose bar stood still | No Legendary by luck after the first; the Snack Worker before the first star; 90 seconds of patience; "160/250 appeal"; SHOP moves along, between the first film and the first star |
| 7, in Studio | Nobody gives up, and each thing has a minute of its own: Snack Worker 12:53, first film 13:32, SHOP 14:25, first star 14:48 | This version |

**Why not more:** fifteen new things in the first fifteen minutes is still a
lot for somebody who never played a tycoon, a slow reader is still busy, and
no person has played it yet.
**What would raise it:** three or four new players, without help, and the one
place where each of them stops to ask what to do.

```text
DECISION (D-100, DECIDED 2026-12-27) [MVP]: the first half hour is slow and
clear. A new cinema opens with half its crowd and is full at 250 tickets; jobs,
buttons, helpers, films, stars and creatures come one at a time (a small
creature first, as the third guest); staff cost $200 to $400 and land from
$1,000; every price is a round number; a night away pays 5%, not 20%.
```
