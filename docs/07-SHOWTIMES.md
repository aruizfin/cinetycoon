# Showtimes and cleaning

**Status: DECIDED (D-028), 2026-12-05: Andres picked option A (section 4).**
It is built on the branch `feature/showtimes` and tested in Studio, 7/10
(docs/FEATURE_SCORES.md). Plans get no score on the scoreboard (D-026); the
expected score is in section 7.

This fills in two Game Vision rows that still say "Not started":
**Showtimes** and **Cleaning trash between showings** (step 7 of the plan in
[02-STUDIO-PROCESS.md](02-STUDIO-PROCESS.md)). It works inside what is already
decided: each seat brings one guest per 75 s show cycle with 40 s of film in
it (D-021, [ECONOMY.md](ECONOMY.md)), 24 seats per screen and lines as long as
the lobby (D-027), and the cleaner from D-022.

Simulation: [`tools/showtimes-sim.luau`](../tools/showtimes-sim.luau). Run it
from the repo root with `lune run tools/showtimes-sim` (add `-- 120` for 120
minutes per run). It plays one cinema in 0.1 s steps under these rules, at the
economy plan's checkpoints (minute 5 to minute 240), and compares the income
with the economy plan. `-- 60 staff afk` plays today's staff alone (no hands
at the counters) with 2, 3 and 4 full screens, the check behind D-068
([ECONOMY.md](ECONOMY.md) section 5); `oldstaff` plays the rates before it.
`walkin` makes guests walk in from the street first (8 or 12 s) and compares
the ticket line before and after D-070, which stopped guests on their way in
from filling it ([20-GUEST-ARRIVALS.md](20-GUEST-ARRIVALS.md)).

## 1. What the player sees [MVP]

1. Over each screen a sign counts down: **NEXT SHOW 0:35**. Guests buy
   tickets, get popcorn, walk up behind their seat and sit. The first sale
   still comes in the first seconds: the doors are open when you join.
2. At 0:00 the film starts: **NOW SHOWING · The Popcorn Heist · 0:40**, and the
   screen lights up with a title card (no real films, D-002). D-033
   (PROPOSED, [12-PROJECTOR-AND-FILMS.md](12-PROJECTOR-AND-FILMS.md)): a short
   cartoon plays on the picture instead, with these facts in a strip under it,
   and a projector item throws its light onto the screen.
3. The booth keeps selling during the film. A guest whose seat is empty slips
   in late, but not in the film's last 10 seconds: then they wait for the
   next show. When every seat is taken, the ticket is for the next show and
   the guest waits behind their seat with their popcorn until the film ends.
4. The film ends: the whole audience stands up and walks out together, and
   every seat they used now holds an empty popcorn bucket and a cup. The sign
   says **12 SEATS TO CLEAN** and the next countdown starts.
5. Hold **E** on a seat (about 0.4 s): a swish, a sparkle, clean. Guests whose
   seat still has trash on it stand behind it, so you can see which seat to
   clean first; they sit down as soon as it is clean.
6. Trash you leave keeps seats empty. If every seat has a ticket holder and
   some still have trash, the booth shows **DIRTY SEATS · Clean them to sell
   more**, in the orange of SEATS TO CLEAN (a chore, not a full house), and
   the line backs up. Each seat you clean sits its guest down and sells
   another ticket.
7. Every screen runs its own show, spread over the cycle, so the trash comes
   one screen at a time. Later the cleaner (D-022) does it for you, seats with
   a waiting guest first, like the servers clearing dishes in Restaurant
   Tycoon 3.

## 2. The rules (D-028, DECIDED)

| # | Rule | Why |
| --- | --- | --- |
| 1 | A show is 75 s: 35 s with the doors open, then a 40 s film. | The economy plan's cycle (`SHOW_CYCLE_SECONDS = 75`, `FILM_SECONDS = 40`, D-021). A new player sees the first film end within 2 minutes. |
| 2 | Screens are spread over the cycle in the order they were placed: the 2nd runs half a cycle after the 1st, the 3rd and 4th a quarter. Adding a screen never moves the others; a new screen joins its slot, maybe in the middle of a film. | One screen's trash at a time. With all screens in sync, guests wait up to 34 s for a seat (section 3). |
| 3 | Each seat belongs to one screen: the nearest screen in front of it that still has room for it (24 seats), else the nearest screen with room. With floors (D-037), a screen in front of it on its own floor comes first, then one on a floor below (a balcony looks down over its edge); a floor hides the screens above it, and the ground hides the basement's from every seat but the basement's own. A seat that sees no screen with room still gets one: the nearest on its own floor, else the nearest on any floor. | Every seat needs a show clock. D-027 already caps seats at 24 a screen. |
| 4 | A ticket is a seat. The booth sells the best seat nobody holds a ticket for: a clean empty seat (on the screen whose film starts soonest; if every film is on, the one with the most film left), then a seat with trash, then a seat whose guest leaves soonest. **SOLD OUT** only when every seat already has a ticket holder. With floors (D-037), of seats alike the one on the floor of its screen least full for its size comes first (then layout order), so a balcony fills along with the rows under it. | Option A in section 4: income stays within 1 to 6% of the plan, and SOLD OUT shows 0 to 3% of the time. Spreading a screen's guests over its floors changes which seat, not how many tickets; a balcony nobody sits on looks broken (PR #34's Studio test). |
| 5 | A guest sits only on a clean, empty seat. Sitting before the film starts means the whole film; during it, the rest of it, but nobody sits down in a film's last 10 s (`LATE_SEATING_SECONDS`): they wait for the next show. Until they sit they wait standing behind their seat: while someone still watches from it, while it has trash, or while its film is nearly over. | Nobody sits on trash, and a guest standing by a seat shows which one to clean. A seat cleaned as a film ends stays clean: in the Studio test of option A, guests who sat for the last few seconds left trash at once, so cleaning felt wasted. |
| 6 | When a film ends, the whole audience of that screen leaves together and leaves trash on their seats. | The rush hour: a burst of trash, and a lobby waiting for those seats. |
| 7 | Cleaning: hold E on a seat with trash for about 0.4 s (`CLEAN_HOLD_SECONDS`), owner only. The cleaner cleans the seats guests hold a ticket for first, the nearest first, its own floor before another; of seats as near, one a guest can be seen standing by (D-071). A held seat whose trash is two shows old comes before all of them, the oldest first. Then the rest: it cleans up after the films in the order they ended (the oldest trash first), and of one film's seats the nearest first, its own floor before another (D-037). | A second hands-on job between sales ("Busy hands"). A hold, not a walk-over: walking over a row would clean it in a second and make the cleaner worth about a third as much. The hold time is a playtest knob. Oldest first: with the nearest first alone, a cleaner that never quite keeps up stayed where the newest trash was and left the rest (PR #37 Studio test: the balcony's piled up while the ground always had some). Held seats nearest first (D-071): with the oldest first there too, a 4-screen cinema's cleaner crossed the building for each guest who sat down (about 34 studs walked a seat, 24 to 40 seats a minute of 76.8: PR 72 Studio test); the two-show guard keeps the balcony from waiting for ever. |
| 8 | Signs in the world, not the HUD: over each screen NEXT SHOW or NOW SHOWING with the title, a countdown and the seats to clean (only seats that see that screen: a row with its back to every screen has a show clock by rule 3, but no sign counts it; the Cleaner's card counts every seat); on the booth SOLD OUT in red with the reason ("Full house: build more seats"), or DIRTY SEATS in orange ("Clean them to sell more") when trash holds it up. | You always know what to do next, and the HUD stays clear (D-020). Trash once read SOLD OUT too, and looked like a full house (playtest 2026-12-09, finding 5). A screen placed a moment ago said "8 SEATS TO CLEAN" before it had a seat, for a backwards row in the next room (round 4 playtest, run 2). |

**Not changed:** arrivals (steady, one guest per seat per 75 s, D-021), the
line's room (D-027), the 30 s snack patience (longer in a new cinema since
D-100), prices (D-022), and money: a
guest still pays at the counters, not when the film ends.

**Already decided elsewhere:** cleaning limits income. D-021 says guests per
minute are limited by "tickets, popcorn and cleaning", so trash must cost
guests. A version where trash only lowers a rating would contradict D-021.

## 3. Does it cost income? (simulation)

The economy plan spreads all work evenly over each minute. Showtimes bunch it:
a whole screen's trash at once, and guests waiting for those seats. The
question is whether that bunching loses income the plan counts on. Each row
changes one rule of "Proposed".

**Income compared with the economy plan** (60 minutes at each checkpoint's
cinema; the cleaning is 1 s a seat in every row but "walking"):

| Rules | Min 5 | Min 15 | Min 30 | Min 60 | Min 120 | Min 240 | How it feels |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Economy plan | $154/min | $340/min | $586/min | $1,238/min | $1,987/min | $2,478/min | The rate model in `tools/economy-sim.luau` |
| **Proposed** | **-1%** | **-3%** | **-6%** | **-3%** | **-3%** | **-3%** | SOLD OUT 0 to 3% of the time |
| Proposed, walking to the seats and back | -6% | -4% | -9% | -4% | -3% | -4% | 0.8 s a seat plus 3 s each way |
| Clean empty seats only (option B) | -10% | -22% | -17% | -7% | -6% | -4% | SOLD OUT 39 to 48% of the time in the first half hour |
| Empty seats only, trash or not | -5% | -10% | -10% | -4% | -4% | -4% | SOLD OUT 41 to 46% of the time in the first half hour |
| Latecomers stay for the next film | -1% | -3% | -10% | -4% | -6% | -4% | Everyone sees the whole film, but guests wait 9 to 38 s for a seat |
| Arrivals in waves (the Vision's wording) | -2% | -6% | -11% | -3% | -2% | -3% | 42 to 55% of guests come in late in the first half hour |
| Screens in sync | -1% | -3% | -6% | -4% | -3% | -6% | All the trash at once; guests wait 21 to 34 s at 2 screens and up |
| No showtimes (today's 40 s per guest, plus cleaning) | -4% | -5% | -7% | -5% | -5% | -4% | SOLD OUT a third to two thirds of the time in the first two hours |

**Proposed, in detail:**

| Checkpoint | Min 5 | Min 15 | Min 30 | Min 60 | Min 120 | Min 240 |
| --- | --- | --- | --- | --- | --- | --- |
| Cinema (seats, screens, staff C/S/Cl) | 12, 1, none | 20, 1, 0/0/1 | 24, 1, 2/1/2 | 48, 2, 4/4/4 | 72, 3, 8/7/8 | 92, 4, 10/10/10 |
| SOLD OUT shown | 0% | 0% | 0% | 1% | 0% | 3% |
| Guests who see less than half the film | 31% | 25% | 28% | 23% | 12% | 3% |
| Average wait for a seat | 0 s | 0 s | 0 s | 12 s | 5 s | 33 s |

How to read it:

- **Proposed stays within 1 to 6% of the plan** at every checkpoint. The plan
  already counts 1 s of cleaning per guest, so cleaning itself costs nothing
  new; the small loss comes from the bunching.
- **Selling only clean, empty seats** loses 10 to 22% in the first half hour,
  and a new player without a cleaner sees SOLD OUT almost half the time.
- **Walking** to the seats and back costs a few points more in the first half
  hour and about one point later, when staff do most of the work.
- **Arrivals in waves** cost up to 11% early: a wave piles up in the line
  (some guests find it full), takes the time popcorn would have had, and
  reaches the seats after the film has started. Steady arrivals (D-021) are
  better; the rush comes from the audience leaving together instead.
- **No showtimes** costs about the same, but seats free up one at a time, so
  the line waits on every single seat and the booth shows SOLD OUT a third to
  two thirds of the time.
- At 4 screens the cinema is nearly full: guests wait about half a minute in
  the lobby for a film to end. That wait costs nothing extra: at that size
  every row loses about 5 guests a minute at a full line, because of how fast
  the counters work, not because of the showtimes.

What the simulation cannot tell us:

- Whether holding E on 12 to 24 seats feels like a job or a chore. Only a
  playtest can say (section 6, step 4).
- It is simpler than the game: guests take 6 s to reach their seat, staff
  never walk, and the player always picks the job that pays most while
  working 80% of the time (the economy plan's assumption).
- In the first half hour about a quarter to a third of guests sit down
  during the film and see less than half of it. They pay the same; it only
  looks less like a real cinema. If playtesters notice, "Latecomers stay"
  fixes it for 1 to 10% of income and waits of 9 to 38 s.

## 4. The one choice for Andres

Everything else here follows from decisions already made or from the
simulation. This one changes how the game feels, so it is yours:

| Option | What happens | First 30 minutes | After an hour |
| --- | --- | --- | --- |
| **A. Sell the next show (recommended)** | The booth sells a seat even while it has trash or a guest watching; the ticket holder waits behind the seat until the film ends and until you clean it | -1 to -6% income; SOLD OUT almost never | -3% |
| B. Only clean, empty seats | The booth sells only seats a guest can sit in right now; otherwise SOLD OUT | -10 to -22% income; SOLD OUT 39 to 48% of the time | -4 to -7% |

Why A: B hits new players hardest, before they can hire a cleaner, and a
SOLD OUT sign half the time reads as "the game is stuck", not "go clean".
With A cleaning still matters (leave the trash and the booth is SOLD OUT
after one show), but a slow clean-up costs a few seconds of waiting, not lost
guests.

## 5. What this changes in the Game Vision

**Contradiction, flagged:** section 3 of the Vision says "Showtimes give
natural rush hours: guests arrive in waves before each screening". Under
D-021 (DECIDED) guests arrive steadily, one per seat per 75 s, and the
simulation says waves would cost up to 11% in the first half hour and make
about half the guests late. This plan keeps arrivals steady and gets the rush
from the other end, the audience leaving together. This PR changes that line
(DECIDED, D-028) to:

> Showtimes give natural rush hours: when a film ends, its whole audience
> walks out together and leaves trash on every seat, and the guests waiting
> in the lobby need those seats cleaned before the next film. During the film
> guests sit still (cheap NPCs, good for phones).

Nothing else changes: the numbers of D-021, D-022 and D-027 stay as they
are. `FILM_SECONDS` keeps its value (40) but changes meaning: today each guest
sits 40 s from when they sit down; with showtimes it is the film inside the
75 s show.

## 6. How we build it (pipeline thread, after the yes) [MVP]

One feature PR: showtimes without cleaning, or cleaning without showtimes,
cannot be tested on their own. The cleaner itself comes with the staff PR
(plan step 8) and calls the same cleaning function.

| Piece | Where | What it does |
| --- | --- | --- |
| Show rules | New `src/shared/Logic/Showtimes.luau` (pure, unit tested) | A screen's phase and seconds left at a time; the stagger; which seat a ticket gets (rule 4); which seat to clean first (rule 7); seat to screen (rule 3) |
| Seats and clocks | New `src/server/Systems/Shows.luau` | Per player: each seat's trash, guest and ticket holder; screen clocks from the server clock; film ends, audience out, trash on |
| Cleaning | New `src/server/Systems/Cleaning.luau` | Trash on each seat (a bucket and a cup built from Parts in code, cosmetic, like today's popcorn bucket) with a hold-E prompt; owner, distance and cooldown checks like the counters; `Cleaning.clean(player, seatId)` for the cleaner later |
| Tickets | `BoxOffice` | A sale needs a seat from Shows, which keeps each guest's ticket by guest id; no seat = SOLD OUT on the booth and the line waits. Arrivals and `Logic/GuestQueue` unchanged |
| Guests | `GuestNpcs` | Walk to the ticket's seat, wait behind it while its film is on or it has trash, sit when it is clean, stand up and leave together at the film's end. Guests not drawn (20-NPC cap) follow the same seat states on the server |
| Seat ids | `Build` | Each seat gets an id that survives moves (placement id plus its place in a row of 4); Shows gives it a screen (rule 3) and hears when seats move, turn or sell |
| Signs | New `src/client/Controllers/ShowController.luau` | NEXT SHOW / NOW SHOWING on each screen, SOLD OUT on the booth, from attributes the server sets when a show starts or a count changes, and `workspace:GetServerTimeNow()`; the countdown ticks on each client, no per-second remotes |
| Config | `Config.luau` | `FILM_SECONDS` is now the film inside the show; new `SHOW_STAGGER = {0, 0.5, 0.25, 0.75}`, `CLEAN_HOLD_SECONDS = 0.4`, `FILM_TITLES` (fictional, D-002) |
| Save | None | Shows and trash are not saved: after a rejoin every seat is clean and the first show starts with its doors open |

The server decides everything (which seat, when a film ends, what is clean);
the client only shows signs and holds the prompt.

Build mode during a show:

- Moving a seat with trash moves the trash with it; selling it removes the
  trash (half the price back, as today).
- Moving or selling a seat with a guest in it keeps today's rule: they keep
  their seat if it is still there, else take the best seat left (rule 4), else
  go home. A seat that changes screen follows its new screen's clock.
- Selling a seat a ticket holder is waiting for: they get the best seat left,
  or go home (they have already paid).
- Moving a screen keeps its clock; a new screen joins its slot in the cycle.
- Each screen plays the next film every show, from its own place in the
  film list: its share of a show of the way down the list
  (`FilmLoop.offset`; with 14 films the 2nd screen starts 7 titles on).
  Since D-083 ([34-FILM-UNLOCKS.md](34-FILM-UNLOCKS.md)) the list is the
  films the cinema owns and the server picks each show's film (screen
  attributes `ShowFilm0` and `ShowFilm1`); a cinema that owns all 14 plays
  the same films as before.
  So a film comes back on another screen 8 minutes later with 2 screens and
  at least 4 with 3 or 4 (it was 37 s: round 3 playtest, 2026-12-25,
  finding 2). Its place goes with its slot, so placing or selling another
  screen never changes its films.

Studio test steps (for the PR's test log, D-026):

1. Fresh plot: the screen counts NEXT SHOW down from 0:35, then NOW SHOWING
   with a title and 0:40.
2. Sell and serve: guests seated before 0:00 stay for the whole film; a guest
   served during the film walks in and sits.
3. The film ends: every seated guest stands up and walks out together; every
   seat they used shows trash; the sign shows the seats to clean.
4. Hold E on a seat with trash: it clears with a sound and a sparkle, and a
   guest waiting by it sits down. Clean 12 seats in a row: job or chore?
5. Leave the trash for 2 shows: the booth shows SOLD OUT, the line fills and
   new guests leave.
6. Build a 2nd screen: its show runs about half a cycle apart from the first.
7. During a show, move a seat with trash, sell one, and move a seat with a
   guest in it.
8. 2 players: the other player cannot clean your seats; each cinema runs its
   own shows.
9. Phone emulator: the clean prompt can be held, the signs are readable.

Tip: type `/skip` in chat to jump to the end of the next film (`/skip 30`:
30 seconds ahead), to get to steps 3 to 7 faster.

## 7. Expected score

**Expected 7/10** (5 if cleaning feels like a chore). It is what makes the
cinema feel like a cinema: films start, audiences leave together, and the
lobby waits on you. It adds the second job between sales that Restaurant
Tycoon 3 has with dishes, and it gives the cleaner a reason to be hired. The
risk is holding E on 24 seats; step 4 of the test is there to catch it. What
would raise it: tips found when you clean (below), and cleaning that sounds
and looks great (a sweep, a sparkle, a rising note per seat in a row).

## 8. Later ideas (not in this plan)

| Idea | Tag | Note |
| --- | --- | --- |
| Tips on seats: some guests leave coins on their seat, and you get them when you clean it (a Legendary always does) | [Release] | Makes cleaning pay, as tips do in Restaurant Tycoon 3. The economy sim must move part of the ticket price into tips so income stays on plan |
| Ciak Ciak Pellicano snaps up the trash on its row as it leaves ("CIAK!") | [Release] | A creature quirk that helps you ("Creature chaos") |
| Cleanliness counts in the star rating | [Release] | The star rating is [Release] in the Vision |
| Posters and a trailer reel on the screen before the film | [Release] | Makes the doors-open time look alive. The film itself is D-033 (docs/12-PROJECTOR-AND-FILMS.md) |
| Spills on the floor, not only on seats | [Release] | Only if seat cleaning tests well |
| Stand-ins past the 20-NPC cap, so a full screen looks full | [Release] | A 24-seat screen cannot be drawn full today; the Studio test says whether it matters |
| Longer films as the cinema grows | [Release] | Changes the 75 s cycle (D-021): only with the economy sim |
| Premiere nights | [Post-release] | Already in the Vision |

First film titles (fictional, D-002; check them against real films before
launch): The Popcorn Heist, Night of the Sticky Floor, The Last Usher, Ciak
Ciak in Space, Love in Row F, Revenge of the Nachos.

DECISION (D-028, DECIDED 2026-12-05, option A): Each screen runs 75 s shows (35 s doors open, then
a 40 s film), spread over the cycle in placement order. A ticket is a seat at
the next show (SOLD OUT only when every seat has a ticket holder); guests sit
only on clean seats, and when the film ends the whole audience leaves together
and leaves trash on its seats, cleaned by holding E or by the cleaner.
