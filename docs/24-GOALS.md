# Next goals after the guide (the NEXT GOAL chip)

**DECIDED (D-054), [MVP].** From Claude's new-player playtest (2026-12-09,
findings 1, 3 and 6) and Andres's card "Yes, and Cashier sells 10/min"
(2026-12-10 08:25 UTC). One PR, one Studio test log on a test store. Save
format v13.

**Amended by D-058 (PROPOSED, 2026-12-23):** "Name your cinema" (+$50) is
now goal 1, so the chain has 25 goals and pays $8,975
([27-CINEMA-NAMES.md](27-CINEMA-NAMES.md)). The table and the sim numbers
below include it.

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
| 2. Tap to go there | Seats, screens, decorations: build mode on that tab. Land: build mode with "Tap a price tag on the land for sale to buy that tile." An upgrade or a hire: the Upgrades or Staff menu at its card, lit up in gold | [MVP] |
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

| # | Goal | Reward | Tap goes to | Active | Casual |
| --- | --- | --- | --- | --- | --- |
| 1 | Name your cinema (D-058) | $50 | The naming card | 0:01 | 0:01 |
| 2 | Reach 16 seats (was "Build 4 more seats": the guide's seat already counts, so the bar started at 13/16; playtest 2026-12-24, finding 4) | $75 | Seating | 3:00 | 3:54 |
| 3 | Upgrade Ticket Booth to Lv 3 | $75 | Ticket Booth card | 4:27 | 6:01 |
| 4 | Buy 3 decorations (bought ones only: the starter's are gifts, D-056; was "Place 3 more decorations", 5 in the cinema) | $100 | Decor | 4:33 | 6:09 |
| 5 | Hire a Cleaner | $100 | Cleaner card | 6:22 | 8:44 |
| 6 | Add Soda to the menu | $75 | Soda card | 6:39 | 9:04 |
| 7 | Reach 20 seats | $100 | Seating | 7:03 | 9:33 |
| 8 | Upgrade Popcorn to Lv 3 | $100 | Popcorn card | 7:29 | 10:08 |
| 9 | Buy a land tile (5 owned) | $150 | Land | 10:18 | 14:02 |
| 10 | Hire a Cashier | $200 | Cashier card | 13:00 | 17:56 |
| 11 | Fill your screen: 24 seats | $150 | Seating | 13:00 | 17:56 |
| 12 | Upgrade Ticket Booth to Lv 5 | $200 | Ticket Booth card | 13:35 | 18:37 |
| 13 | Hire a Snack Worker | $250 | Snack Worker card | 15:48 | 21:12 |
| 14 | Add Hot Dogs to the menu | $150 | Hot Dog card | 16:26 | 21:55 |
| 15 | Train your Cashier to Lv 2 | $250 | Cashier card | 18:38 | 24:30 |
| 16 | Own 6 land tiles (the 2nd screen needs 6) | $250 | Land | 19:46 | 25:45 |
| 17 | Open a 2nd screen | $750 | Screens | 24:56 | 31:22 |
| 18 | Reach 36 seats | $300 | Seating | 24:57 | 31:23 |
| 19 | Upgrade Ticket Booth to Lv 8 | $400 | Ticket Booth card | 28:40 | 35:55 |
| 20 | Upgrade Popcorn to Lv 6 | $400 | Popcorn card | 29:00 | 36:20 |
| 21 | Train your Cleaner to Lv 3 | $500 | Cleaner card | 30:24 | 38:00 |
| 22 | Own 8 land tiles | $600 | Land | 34:07 | 42:22 |
| 23 | Fill 2 screens: 48 seats | $750 | Seating | 34:07 | 42:22 |
| 24 | Own 10 land tiles (the 3rd screen needs 10) | $1,000 | Land | 40:21 | 49:49 |
| 25 | Open a 3rd screen | $2,000 | Screens | 54:06 | 66:18 |
| | **All 25** | **$8,975** | | | |

A goal every 1 to 4 minutes for the first 35 minutes (active), then two
long ones: 10 land tiles and the 3rd screen ($12,000) take 6 and 14
minutes of saving for a player who buys nothing else. A real player buys
other things meanwhile; the bar shows the saving.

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
  hours: the price goals (8, 19, 20 since D-058) and the later staff and
  seat goals (21 to 23) are there for that.

## Rules

- The server decides (`Systems/Goals`): every half second it looks at the
  goal shown, and when the player's cinema meets it, the goal is done: its
  id goes into the save (`profile.goals`), its reward is paid through Cash
  ("goal:<id>") and the client is told (`GoalDone`). At most one goal a
  tick. Nothing a client sends can finish a goal.
- What counts: a name saved (`profile.cinemaName`, D-058), seats placed (`Build.seatPlaces`, over 24 a screen too),
  screens placed, land tiles owned (the 4 start tiles count), decorations
  bought (items from the Decor and Lights tabs in the saved layout, the
  starter cinema's gifts left out: D-056), and upgrade levels (the
  Upgrade_<id> levels; a hire is level 1).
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
- After all 25 the chip goes away for good. More goals (Floor 2, star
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

## Code map

| Where | What |
| --- | --- |
| `src/shared/Logic/GoalChain.luau` | The 25 goals (24 + "Name your cinema", D-058), progress, the chip's bar text, cleaning a save, catching up. Pure, unit tested (`tests/GoalChain.spec.luau`) |
| `src/server/Systems/Goals.luau` | The half-second judge: facts from Build, Land and the save, rewards, attributes, the old-save catch-up. `/goals N` (DevCommands) starts the chain at goal N |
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
