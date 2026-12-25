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
| 1. NEXT GOAL chip | Top centre, right under the cash: a cream card with the goal's icon in a gold disc, "NEXT GOAL 3/24", the goal ("Hire a Cleaner"), its reward in a gold pill ("+$100") and a bar: a count ("13/16 seats", "Lv 1/3") or, for a goal that is one thing to buy, your cash toward its price ("$312 / $400", then "Ready to buy!"). Its outline turns gold while you can pay for the next step | [MVP] |
| 2. Tap to go there | Seats, screens, decorations: build mode on that tab. Land: build mode with "Tap a price tag on the land for sale to buy that tile.", the camera framed so every price tag shows, FITS A SCREEN first (round 3 playtest, finding 3; docs/05-UI.md 5.6). An upgrade or a hire: the Upgrades or Staff menu at its card, lit up in gold | [MVP] |
| 3. Goal done | The moment a goal is done the server pays its reward. The chip cheers: GOAL DONE!, a green flash, a check, the reward's coins fly up to the cash, a "ka-ching"; then the next goal pops in as NEW GOAL! Done while the chip is hidden (in a menu or build mode, where most goals get done): a green toast says it at once ("Goal done: Hire a Cleaner! +$100"), and NEW GOAL! shows when the chip comes back | [MVP] |
| 4. When it hides | While the guide's steps show, in build mode, while a menu is open, and once every goal is done ("Every goal done! Keep growing your cinema."). Toasts sit under it while it shows. It slides right, clear of Roblox's chat window, when they would meet (the chat takes clicks) | [MVP] |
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
| 1 | Name your cinema (D-058) | $50 | | The naming card | 0:01 | 0:01 |
| 2 | Reach 16 seats (was "Build 4 more seats": the guide's seat already counts, so the bar started at 13/16; playtest 2026-12-24, finding 4) | $75 | Love in Row F | Seating | 3:00 | 3:54 |
| 3 | Upgrade Ticket Booth to Lv 3 | $75 | The Last Usher | Ticket Booth card | 4:27 | 6:01 |
| 4 | Buy 3 decorations (bought ones only: the starter's are gifts, D-056; was "Place 3 more decorations", 5 in the cinema) | $100 | | Decor | 4:28 | 6:02 |
| 5 | Hire a Cleaner | $100 | Night of the Sticky Floor | Cleaner card | 6:06 | 8:22 |
| 6 | Add Soda to the menu | $75 | | Soda card | 6:23 | 8:41 |
| 7 | Reach 20 seats | $100 | | Seating | 6:46 | 9:08 |
| 8 | Upgrade Popcorn to Lv 3 | $100 | The Popcorn Heist | Popcorn card | 7:10 | 9:42 |
| 9 | Buy a land tile (5 owned) | $150 | | Land | 9:52 | 13:24 |
| 10 | Hire a Cashier | $200 | One Adult, Please | Cashier card | 12:25 | 17:07 |
| 11 | Fill your screen: 24 seats | $150 | | Seating | 12:25 | 17:07 |
| 12 | Train your Cleaner to Lv 3 | $500 | | Cleaner card | 15:55 | 21:21 |
| 13 | Get 20 guests into one show (D-083: the most seated in one screen at once this session; "Best show: 14/20") | $250 | The Butter Did It | A hint: sell tickets yourself or train your Cashier, keep the seats clean | 15:55 | 21:21 |
| 14 | Upgrade Ticket Booth to Lv 5 | $200 | | Ticket Booth card | 15:56 | 21:22 |
| 15 | Hire a Snack Worker | $250 | | Snack Worker card | 17:22 | 23:01 |
| 16 | Add Hot Dogs to the menu | $150 | | Hot Dog card | 17:58 | 23:39 |
| 17 | Train your Cashier to Lv 2 | $250 | | Cashier card | 20:01 | 25:54 |
| 18 | Own 6 land tiles (the 2nd screen needs 6) | $250 | | Land | 21:07 | 27:00 |
| 19 | Open a 2nd screen | $750 | Ciak Ciak in Space | Screens | 26:01 | 31:57 |
| 20 | Reach 36 seats | $300 | | Seating | 26:02 | 31:58 |
| 21 | Upgrade Ticket Booth to Lv 8 | $400 | | Ticket Booth card | 29:20 | 35:42 |
| 22 | Upgrade Popcorn to Lv 6 | $400 | | Popcorn card | 29:39 | 36:03 |
| 23 | Own 8 land tiles | $600 | | Land | 33:18 | 40:21 |
| 24 | Fill 2 screens: 48 seats | $750 | | Seating | 33:18 | 40:21 |
| 25 | Own 10 land tiles (the 3rd screen needs 10) | $1,000 | | Land | 39:14 | 47:27 |
| 26 | Sell 1,000 tickets (D-083: every ticket ever sold, the Cashier's too) | $500 | Granny's Grand Prix | Ticket Booth card | 43:14 | 50:38 |
| 27 | Open a 3rd screen | $2,000 | | Screens | 52:49 | 63:29 |
| | **All 27** | **$9,725** | **8 films** | | | |

A goal every 1 to 5 minutes for the first 35 minutes (active), then the
long ones: 10 land tiles and the 3rd screen ($12,000) take 6 and 14
minutes of saving for a player who buys nothing else, with "Sell 1,000
tickets" done on the way. A real player buys other things meanwhile; the
bar shows the saving. (The sim's casual player sells by hand half of each
minute; one who never sells by hand reaches goal 13 later, once the
Cashier is trained at goal 17.)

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
  ("goal:<id>") and the client is told (`GoalDone`). At most one goal a
  tick. Nothing a client sends can finish a goal.
- What counts: a name saved (`profile.cinemaName`, D-058), seats placed (`Build.seatPlaces`, over 24 a screen too),
  screens placed, land tiles owned (the 4 start tiles count), decorations
  bought (items from the Decor and Lights tabs in the saved layout, the
  starter cinema's gifts left out: D-056), upgrade levels (the
  Upgrade_<id> levels; a hire is level 1), the most guests seated in one
  screen at once since the cinema opened this session (`Shows.bestCrowd`,
  D-083) and tickets ever sold (`profile.stats.ticketsSold`, D-083).
- A goal with a film (D-083) also wins it when it is paid, if the player
  doesn't own it yet (`Films.unlock`: the NEW FILM! banner, and the film
  premieres on the next show).
- A goal stays done: selling seats or a decoration afterwards takes nothing
  back.
- A goal done before its turn (you hired the Cashier while the chip still
  said "Hire a Cleaner") is paid when its turn comes, half a second after
  the goal before it, in that session or after a rejoin.
- **Saves from before the chain** (save v12 or older, Andres's included):
  on the first load, every goal the cinema already meets is marked done
  without its reward, and the chip starts at the first goal it has not
  reached. No windfall. (The migration marks the save `goalsCatchUp`; the
  first look clears it.)
- The chip shows nothing until the server has looked at the cinema (it
  waits until the cinema is drawn).
- After all 27 the chip goes away for good. More goals (Floor 2, star
  guests, the 4th screen, the snack menu's last items) are [Release].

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

## Remotes and attributes (docs/05-UI.md section 9)

| Name | Way | What |
| --- | --- | --- |
| `GoalDone` | server -> one client | `{ id, reward }`: a goal just done and paid. The chip cheers. Never listened to on the server |
| Player attributes `GoalId`, `GoalNumber`, `GoalProgress`, `GoalTarget`, `GoalCost` | server -> client | The goal shown ("" once every goal is done), its place in the chain, how far along, where it is done, and the price of the next thing to buy for it (0: nothing to buy) |
| Player attribute `GoalFilm` | server -> client | The film the goal shown wins, if the player doesn't own it yet ("" for none): the chip's NEW FILM pill (D-083) |

## Code map

| Where | What |
| --- | --- |
| `src/shared/Logic/GoalChain.luau` | The 27 goals (24 + "Name your cinema", D-058, + 2 of D-083), the films they win, progress, the chip's bar text, cleaning a save, catching up. Pure, unit tested (`tests/GoalChain.spec.luau`) |
| `src/server/Systems/Goals.luau` | The half-second judge: facts from Build, Land, Shows (best show) and the save, rewards, films won (Films), attributes, the old-save catch-up. `/goals N` (DevCommands) starts the chain at goal N |
| `src/client/Controllers/GoalController.luau` | The chip: layout, bar, gold outline, cheers and coins, toasts while hidden, tap, chat dodge |
| `src/client/Controllers/TutorialController.luau` | `isRunning()`: the chip hides while the guide's steps show |
| `src/client/Controllers/ToastController.luau` | `setTopOffset(px, source)`: toasts sit under the chip ("goal") or build mode's bar ("build"), whichever is lower |
| `src/shared/Config.luau` | Cashier `rateBase` 10 |
| `tools/economy-sim.luau` | `goals` and `goals follow` modes |

## Known limits and next steps

- The chain is fixed. A player who skips ahead gets the skipped goals paid
  in a burst of cheers when they come up (a second or so each).
- No "claim" button: a goal pays the moment it is done. Claiming is one
  more tap for nothing in the first hour [Release, if playtests ask].
- Goals after the 3rd screen, daily goals, and goals that point at things
  in the world (an arrow to the land tag) [Release].
- Watch in the playtest: does the chip get read, and does the tap help or
  surprise? Are the long saves at the end (10 tiles, the 3rd screen) a
  wall?

## Test plan (Studio, on a test store)

1. New save: the guide runs, the chip hides; the guide's last card says
   the goal is up top; the chip pops in under the cash with goal 1.
2. The chip on PC and at phone size: readable, one line each, the reward
   pill and the bar; it slides clear of the chat window.
3. Do goal 1 in build mode: a toast "Goal done", cash +$75; leave build
   mode: NEW GOAL! with goal 2.
4. With the chip on screen, finish a goal (a dev command or a purchase the
   server sees): GOAL DONE!, coins fly to the cash, the sound, then the
   next goal.
5. Taps: a seats goal opens build mode on Seating; Land shows the hint; an
   upgrade opens its card lit in gold (Staff menu for staff).
6. Cash bar: "$x / $y", "Ready to buy!" and the gold outline once cash
   covers the price.
7. Rejoin: the chain carries on where it was, nothing paid twice. A goal
   done out of turn is paid when its turn comes.
8. An old save (v12) on a test store: no burst, the chip starts at the
   first unmet goal.
9. Cashier level 1: about 10 tickets a minute.
10. Phone and 2 players: Andres.

**Expected score: 7/10.** A goal on screen all through the first hour is
what most kept-new-player tycoon games have and this one lacked; it can't
reach 8 until a playtest shows players read and follow it.

DECISION: D-054 [MVP] Next goals after the guide: a NEXT GOAL chip under
the cash shows one of 24 fixed goals at a time (seats, decorations, land,
screens, hires, prices; $75 to $2,000, $8,925 in all), paid by the server
the moment it is done, with a tap that goes there; save v13; old saves
catch up without rewards. The Cashier sells 10 tickets a minute at level 1
(was 6, D-022).
