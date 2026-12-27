# The first half hour

**Status: PROPOSED (D-100), 2026-12-27.** [MVP]. From Andres's live playtest
of the beta (2026-12-27, 07:47 to 08:24 UTC). Every number is a first guess
until somebody new has played it; they live in one small file,
`src/shared/Balance.luau`.

The cinema now opens quiet: half the guests, one job at a time, one new
button at a time, and the crowd grows with every ticket sold. After about half
an hour the crowd is as big as it was, and a player has earned about what they
had in the beta by then ($18,500 against $19,700, in the simulator). The next
hour is a little faster than before, because the staff keeps up; from the
third hour on the difference is under 10%.

## 1. What the playtest said and what changed

"Measured" is the beta build played for 30 minutes by a bot that behaves like
a newcomer (section 11), without the 2x Cash pass.

| Andres's note | Measured in the beta | What changed |
| --- | --- | --- |
| "It's a lot of things happening, a lot of clients, a lot of things that I'm seeing, and I can't understand what's happening" | From minute 1 to 10, guests waited for a ticket, for a snack and for a clean seat at the same time 61% of the time | One job at a time (section 4), one button at a time (section 5), one goal at a time with 8 seconds to read it (section 7) |
| "You shouldn't have this many people" | 9.8 guests a minute from the first minute, 7.6 in line on average | A new cinema gets half the crowd its seats can hold; it is full after 250 tickets, about minute 23 (section 3) |
| "I'm cleaning while they're guests, I think movies have to be maybe slower, or that the cinema has a little bit more of seats" | 9.6 guests a minute for 12 seats: every dirty seat blocked somebody | Half the crowd leaves half the seats free, so cleaning can wait. Films keep their 40 seconds and shows their 75 (D-028): all 14 films, their music and the audience's reactions are timed to them |
| "New film. I'm getting them too easier" | First film at 2:58, seven by 23:31 | First film at 13:27, four by minute 30 |
| "I already have 1 star" | At 4:46, for any two decorations | A goal of its own, at 14:43: about $280 of decorations |
| "Terrain is 500, but to grab an employee is 750" | Land $500, Cashier $750 | Staff from $200 to $400, land from $1,000 (section 6) |
| "Why is he 841? I think I'd leave it in the multiples" | Prices came from a formula | Every price is written by hand and round |
| "He's slow" and "It is so expensive these guys. To train them and hire them" | A new Cashier sold 10 tickets a minute, a new Snack Worker served 5 | 15 and 10; the first training costs less than the hire, and the training a goal asks for empties the line (section 6) |
| "You have the a legendary guest arriving, but not the main one that you have statues at the middle of the city" | The first Legendary at 7:42, always the Pellicano | The first comes at about minute 8 to 10, the second at about minute 23. Which creature it is belongs to D-103 |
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
| Roblox: players decide within minutes, and what they don't need yet should wait | [onboarding](https://create.roblox.com/docs/production/game-design/onboarding), [techniques](https://create.roblox.com/docs/production/game-design/onboarding-techniques) | The first ticket still comes in 13 seconds; only the extra jobs and buttons wait |

These are fan wikis and guides, not the developers' own numbers. A slow start
can also bore people: a typical visit to a Roblox game lasts about a quarter
of an hour ([rolearn](https://rolearn.dev/guidance/first-week-retention-optimization/)),
so the first ticket, snack, film and upgrade all still happen inside two
minutes, the first creature by minute 6 and the first Legendary by minute 10.

## 3. The crowd grows with the tickets you sell

A seat brings one guest per show (D-021). In a new cinema only half the seats
do, and the share grows with every ticket the save has sold until all of them
do at 250 (`Logic/Crowd`, `Balance.crowd`). It goes by tickets, not by the
clock, so a player who takes their time has a crowd that waits for them.

| Tickets sold | Guests a minute with 12 seats | Places in the line | What else |
| --- | --- | --- | --- |
| 0 | 4.8 | 3 | Everybody only wants a ticket |
| 3 | 4.9 | 3 | Guests start to order snacks; the first two orders come for sure |
| 15 | 5.1 | 4 | The first Rare creatures |
| 45 to 60 | 5.7 to 6.0 | 7 to 9 | The first Legendary, once. The second between 270 and 330, or 15 minutes after the first |
| 80 | 6.3 | 11 | The first Epic creatures |
| 250 | 9.6 | 12 (what the lobby holds) | The full crowd |
| 300 | 9.6 | 12 | Mythic guests |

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
| BUILD | The guide's build step, once you can afford a seat | The end of the guide | 2:26 |
| STAFF | The first goal that wants somebody hired | 60 tickets sold | 5:31 |
| Stars, by your cash | The first goal that wants decorations, or your first star | 80 tickets | 10:25 |
| SHOP | When nothing else is new | 90 tickets | 12:32 |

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

The same bot, the same half hour, the beta and now. Without the 2x pass:

| What it met | Minutes 1 to 10, beta | Now | Minutes 11 to 30, beta | Now |
| --- | --- | --- | --- | --- |
| All three jobs waiting at once | 61% | **9%** | 80% | **6%** |
| Nothing waiting: time to look around | 3% | **21%** | 0% | **25%** |
| Guests in line, on average | 7.6 | **0.4** | 7.8 | **0.3** |
| Messages a minute | 3.8 | **2.8** | 2.6 | **2.3** |
| Guests a minute | 9.8 | **6.5** | 19.8 | **18.2** |
| Guests who left because the line was full | 30 | **0** | 35 | **0** |

With the 2x pass, as Andres played it:

| What it met | Minutes 1 to 10, beta | Now | Minutes 11 to 30, beta | Now |
| --- | --- | --- | --- | --- |
| All three jobs waiting at once | 69% | **4%** | 89% | **37%** |
| Nothing waiting: time to look around | 3% | **27%** | 1% | **12%** |
| Guests in line, on average | 7.8 | **0.3** | 9.1 | **1.1** |
| Messages a minute | 5.5 | **3.5** | 1.5 | **2.9** |
| Guests a minute | 12.4 | **7.0** | 24.9 | **25.1** |
| Guests who left because the line was full | 22 | **0** | 139 | **0** |

When each thing comes for the first time:

| The first ... | Beta | Now | Beta, 2x | Now, 2x |
| --- | --- | --- | --- | --- |
| ticket sold | 0:17 | **0:13** | 0:17 | 0:13 |
| snack served | 0:24 | **0:53** | 0:24 | 0:53 |
| seat cleaned | 1:28 | **1:17** | 1:16 | 1:17 |
| upgrade | 0:47 | **1:23** | 0:34 | 1:23 |
| thing built | 1:31 | **2:29** | 1:21 | 1:41 |
| goal in the goal box | 1:40 | **2:38** | 1:29 | 1:49 |
| Rare creature | 0:43 | **5:58** | 0:55 | 5:59 |
| helper, the Cleaner | 6:51 | **7:20** | 4:00 | 6:06 |
| Legendary | 7:42 | **8:30** | 6:40 | 7:34 |
| Cashier | 11:16 | **9:36** | 7:14 | 6:39 |
| decoration | 4:32 | **10:35** | 2:57 | 7:17 |
| soda | 7:12 | **11:11** | 4:14 | 7:55 |
| film won | 2:58 | **13:27** | 2:09 | 12:50 |
| Epic creature | 3:32 | **13:41** | 8:46 | 12:27 |
| cinema star | 4:46 | **14:43** | 3:12 | 14:27 |
| Snack Worker | 16:46 | **15:21** | 9:25 | 14:46 |
| land tile | 9:03 | **19:23** | 6:05 | 15:39 |
| hot dog | 17:18 | **20:17** | 9:40 | 12:38 |
| 2nd screen | 23:26 | **24:55** | 12:28 | 18:09 |

## 9. What the 2x pass did to the playtest

Roblox says the group owner's account owns every pass of the game, so the
playtest ran at double money from the first sale. To find out how much of the
speed was that, the same bot played the beta with and without it:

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

All PROPOSED until Andres approves the merge.

| Decision | What it said | What it becomes |
| --- | --- | --- |
| D-021 | Every seat brings a guest every 75 seconds, from the first second | The same at a full crowd; a new cinema starts at half and is full at 250 tickets |
| D-022, D-054, D-068 | Staff prices and speeds, upgrade and screen prices | Section 6. Levels 8 to 10 keep D-068's speeds |
| D-017, D-019 | Land from $500, 1.5 times more for each tile | From $1,000, a round price for each tile |
| D-029, D-069 | The guide's five steps, one of each: ticket, snack, upgrade, clean, build | 3 tickets, 2 snacks, 3 seats cleaned, an upgrade, a seat. The funnel's steps follow |
| D-032 | Snack orders from the first guest | From the fourth |
| D-033 | A projector costs $150 | $150, $500, $1,500, $4,000 |
| D-039, D-045, D-067 | The first Legendary between tickets 30 and 60 | Between 45 and 60. The second stays: tickets 270 to 330, or 15 minutes after the first |
| D-094, D-096 | Rare and Epic guests from the first minute | After 15 and 80 tickets; the odds stay |
| D-054, D-058, D-079, D-083 | The order and rewards of the first goals, and which of them win films | A new order, six new goals, later films |
| D-093, D-095, D-097 | The late goals' numbers | Same goals and awards, new numbers; "Train all 3 staff to Lv 5" moves before the 3rd screen, by D-097's own rule: the staff first, then the room |
| D-082 | Stars at 140, 350, 650, 1,000 and 1,400 appeal | 250, 450, 750, 1,100 and 1,500 |
| D-056 | The starter's gifts are 10 appeal short of the first star | 120 short |
| D-059 | In Studio you own what Roblox says you own | In Studio every pass starts switched off |
| The pace target of the playtests: "never 3 minutes without a purchase" | It was met, and it was the wrong target: it pushes more things into every minute | Calm first: section 8's marks |

Not changed: 75-second shows with 40-second films (D-028), the odds of every
rarity, the 14 films, the awards, offline pay (D-023) and the length of the
long game: the 4th screen at about 1:50 of play (it was 1:54), the last land
tile at about 2:21 (2:26), $788,000 earned after four hours ($750,000).

## 11. How it is built and how to measure it

| Part | Where |
| --- | --- |
| The numbers: prices, staff speeds, land, crowd, buttons, the gap between goals | `src/shared/Balance.luau`; Config hands them to the game |
| The crowd | `Logic/Crowd` (pure, `tests/Crowd.spec.luau`), used by `Systems/BoxOffice` and `Systems/OfflineEarnings` |
| Which button shows | `Logic/HudReveal` (pure, `tests/HudReveal.spec.luau`), used by `HudController`, `StarsController` and `CounterBubbleController` |
| The guide | `Logic/Tutorial`, `TutorialController` |
| The goals | `Logic/GoalChain`, `Systems/Goals` |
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
Half an hour of play takes about two and a half minutes.

## 12. Honest limits

- A bot is not a child on a phone. It never gets bored, never explores and
  never misreads. What it can say is how many things ask for attention at
  once; if it is *fun*, only a new player can.
- **The first minute is quiet**: a guest every 12 seconds, and nothing to do
  for three quarters of it. The first sale still comes at 0:13. If a new
  player looks bored there, `Balance.crowd.from` is the number to raise.
- **Films repeat before the first new one.** A new cinema shows its six
  opening films by minute 7 and a half and repeats them until about 13 and a
  half. Andres likes winning films, so they stay rare; one more opening film
  (`Config.OPENING_FILMS`) is the fix if somebody notices.
- **Every new room brings a rush** until its staff is trained: about two
  minutes after the 2nd screen. The 3rd room's is long: it needs level 8
  staff, the goals get there ten minutes later, and until then all three jobs
  wait two thirds of the time. "Make staff easy to manage" (D-101) adds more
  people for that room next.
- **Saving for the 3rd screen takes almost 6 minutes** in which the goals
  have nothing else to buy (minute 49 to 55).
- **With the 2x pass minutes 21 to 30 stay busy** (all three jobs wait 65% of
  the time, was 96%): money builds rooms faster than anyone can staff them.
- **The first night away pays about $62,000** at the end of a 40-minute first
  day (it was $19,000), because the staff is trained by then. Day 2 opens
  with the 3rd screen and everything in it. Offline pay itself (D-023) is
  not changed; halving it is one number.
- The guide hands over quickly: the first upgrade comes 6 seconds after the
  first clean seat, and the goal box 8 seconds after build mode. Those are
  steps of one lesson, but they are closer than the 20 seconds this set out
  to keep between two new things.

## 13. The score, judged as a new player

Is the first half hour calm and clear? **7 out of 10.** Calm is an 8, clear
is a 7, and the weaker one counts.

| What it has to be | Beta | Now | |
| --- | --- | --- | --- |
| All three jobs waiting at once, minutes 1 to 10: at most 20% | 61% | 9% | Yes |
| The same, minutes 11 to 30: at most 50% | 80% | 6% | Yes |
| Guests in line in the first 10 minutes: at most 3 on average | 7.6 | 0.4 | Yes |
| Messages in the first 10 minutes: at most 3 a minute | 3.8 | 2.8 | Yes |
| Never two new things within 20 seconds, first 30 minutes | 7 times | 3 times: two inside the guide, and an Epic guest by chance right after the first film | Almost |
| Something new or something to buy at least every 2 minutes | Up to 3:49 | Up to 2:25, saving for land | Almost |

It took four rounds to get here:

| Round | What the bot's game showed | What changed |
| --- | --- | --- |
| 1 | Full lines again after the 2nd screen: no goal asked for training before the 3rd | Training goals after each new room |
| 2 | Everybody trained and the line still full: from minute 31 to 50 all three jobs waited half the time | A staff level for each room |
| 3 | The first Legendary walked in while the player was decorating | Decorations after two helpers; a Cleaner with time to walk; the 3rd screen back at $12,000 |
| 4 | Nobody leaves in the first 50 minutes; one new thing a minute | This version |

**Why not more:** fifteen new things in the first fifteen minutes is still a
lot for somebody who never played a tycoon, and no person has played it yet.
**What would raise it:** three or four new players, without help, and the one
place where each of them stops to ask what to do.

```text
DECISION (D-100, PROPOSED 2026-12-27) [MVP]: the first half hour is slow and
clear. A new cinema opens with half its crowd and is full at 250 tickets; jobs,
buttons, helpers, films, stars and creatures come one at a time; staff cost
$200 to $400 and land from $1,000; every price is a round number.
```
