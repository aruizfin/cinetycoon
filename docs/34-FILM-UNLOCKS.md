# Film unlocks

**Status: PROPOSED (D-083), [Release] built early, 2026-12-25.** Andres
asked for "movie unlocks" (2026-12-08: "like in restaurant tycoon that you
like unblock food [...] maybe also to unblock like productions sets and
movies"); the coordinator started this on his "put everything to work"
(2026-12-25 07:32 UTC), and his card "Merge what passes" (07:33 UTC) covers
merging it after green checks and a passed Studio test. It passed that test
the same day, 6/10 ([test log](testing/PR-087-film-unlocks.md)). Every
number here is PROPOSED: Andres can change any of them.

**Flag (Game Vision, scope rule):** nothing [Release] is built before the
MVP is done. Like offline earnings (D-078), this is built early on Andres's
own ask. It touches no MVP system's rules: the loop, prices and rewards
stay as they are (two goals are added).

**Amended by D-100 (DECIDED, 2026-12-27), [MVP]:** the same 6 opening films
and the same 8 to win, later and on other goals. Andres liked them ("I think
the new films concept is pretty cool from your part. That's well done. But
I'm getting them too easier"), and a hire and a film came at the same
moment ("Cashier hire, new premiere unlock, staff. I mean, it's going too
fast"). With the 2x pass he played with, a newcomer bot wins 7 films in the
first 12 and a half minutes. Now the first new film comes at about 13
minutes, for the 100th ticket, no goal wins a film and brings in something
new to run at once, and the 8th comes before the 3rd screen. Sections 2 to 4
have today's numbers.

## 1. Why

- **Every goal is a purchase** (playtests 2026-12-24 finding 9 and
  2026-12-25 finding 7). The chain says buy, upgrade, hire 25 times; a goal
  never asks you to *do* something in your cinema.
- **Nothing to discover.** All 14 films (D-073) play from minute 0. A
  tycoon's best moments are the new thing you get for growing (Restaurant
  Tycoon 3's new dishes, Andres's example); our films are the most
  "content" the game has, and they came for free.
- **Keep it small** (coordinator's brief): no film shop with prices, no new
  currency, no new menu. The films come as bonus rewards on goals the
  player already chases.

## 2. What the player sees [Release]

1. **A new cinema starts with 6 films** (`Config.OPENING_FILMS`), one of
   each kind: Popcorn Planet 3 (space adventure), Captain Shush
   (superhero), Rex Can't Reach (dinosaur), Don't Feed the Shark (beach
   film), Rescue Me Later (fairy tale) and Revenge of the Nachos (monster
   movie). Each screen plays them in turn.
2. **8 goals also win a film.** The NEXT GOAL chip shows a red **New film**
   tag beside the reward ("Goal 11/57 · New film · +$100").
3. **NEW FILM!** When the goal is done the chip cheers as before; a moment
   later a card pops up in the middle of the screen, below the chip, for
   about 4 seconds (no tap needed, taps go through it): a lit sign
   NEW FILM!, the
   film's own title card playing in a little screen (a still with Reduced
   Motion or EFFECTS LOW), its title, "Its premiere is your next show!",
   and a strip of 14 light bulbs (lit for each film owned, a star for the
   new one) with "7 of 14 films". A short fanfare plays. While the guide,
   build mode, a menu or a star guest's banner has the screen it waits
   (on a phone the two would overlap); after 45 s of that a toast says it
   instead. Open a menu or build mode while the card is up and it goes at
   once; if it stood for less than 2.5 s it comes back when you close that.
4. **The premiere.** The film plays on the next show whose doors haven't
   opened yet, on whichever screen opens next. That screen's sign says
   **PREMIERE** in gold where it says NEXT SHOW, and on the strip under the
   film where it says NOW SHOWING. Then the film joins the loop.
5. **Two goals you do, not buy** (the playtests' finding):
   - **Get 20 guests into one show** (goal 21, +$1,000, wins The Butter Did
     It). A new Cashier sells 18.75 tickets a show and goal 19 trains them to
     level 2 (25 a show), so with 24 clean seats it comes by itself; sooner
     if you sell at the booth too. The bar reads "Best show: 14/20"; a tap
     says how: "Sell tickets yourself or train your Cashier, and keep the
     seats clean!"
   - **Sell 1,000 tickets** (goal 34, +$1,500, wins Granny's Grand Prix):
     every ticket counts, the Cashier's too ("640/1,000 tickets"). It sits
     while the player saves up for the 3rd screen, so it holds nothing up. (A
     2x Cash owner has the money first and waits about 11 minutes for the
     tickets.)

## 3. The films and the goals

Each film goes with the goal it jokes about. Times: `lune run
tools/economy-sim -- 120 goals follow` (active) and `... follow casual`:
a player who buys what the chip asks for, from joining.

| # | Goal | Reward | Film it wins | Active | Casual | It was goal |
| --- | --- | --- | --- | --- | --- | --- |
| 12 | **Sell 100 tickets** (new in D-100) | $100 | The Last Usher ("TICKET, PLEASE.") | 13:30 | 13:32 | 3, Ticket Booth to Lv 3, 4:27 |
| 15 | Train your Cleaner to Lv 3 | $300 | Night of the Sticky Floor (the usher's shoes stick) | 14:18 | 14:24 | 5, Hire a Cleaner, 6:06 |
| 21 | Get 20 guests into one show | $1,000 | The Butter Did It (a packed house, everyone a suspect) | 21:07 | 21:12 | 13, 15:55 |
| 22 | Open a 2nd screen | $750 | Ciak Ciak in Space (the Pellicano's own film) | 23:38 | 23:43 | 19, 26:01 |
| 26 | Upgrade Ticket Booth to Lv 8 | $400 | One Adult, Please (three kids in a coat at the box office) | 27:55 | 28:02 | 10, Hire a Cashier, 12:25 |
| 28 | Fill 2 screens: 48 seats | $750 | Love in Row F (two heads lean together in row F) | 32:04 | 32:10 | 2, Reach 16 seats, 3:00 |
| 30 | Upgrade Popcorn to Lv 6 | $400 | The Popcorn Heist (a golden popcorn bucket) | 34:34 | 34:41 | 8, Popcorn to Lv 3, 7:10 |
| 34 | Sell 1,000 tickets | $1,500 | Granny's Grand Prix (a race to the finish) | 45:38 | 45:45 | 26, 43:14 |

(The casual player keeps up now: with half the crowd at first, half of each
minute is enough to serve everybody.)

D-083 took the chain from 25 goals to 27 and its rewards from $8,975 to $9,725
([24-GOALS.md](24-GOALS.md) has the whole chain, 57 goals today).

## 4. The first hour (sim)

`lune run tools/economy-sim -- 60 goals follow casual films` plays the
server's own film picks (`Logic/FilmLoop`) for the 1st screen and prints
every show. "Repeats" counts shows of a film already seen on that screen.

| Player | First repeat | Distinct films by 10 / 20 / 30 / 60 min | Repeats by 10 / 20 / 30 / 60 min | Premieres |
| --- | --- | --- | --- | --- |
| Casual, today (all 14) | 17:30 | 8 / 14 / 14 / 14 | 0 / 2 / 10 / 34 | 0 |
| Casual, D-083 | 12:30 | 8 / 11 / 12 / 14 | 0 / 5 / 12 / 34 | 8 |
| Active, D-083 | 10:00 | 8 / 12 / 13 / 14 | 0 / 4 / 11 / 34 | 8 |
| Active and casual, D-100 | 7:30 | 6 / 8 / 10 / 14 | 2 / 8 / 14 / 34 | 8 |

**The price of winning films later (D-100):** the screen has shown all 6
opening films by 7:30 and repeats them until the first new one at about
13 minutes; by minute 20 a player has seen 8 different films instead of 12.
By the hour it is the same 14. If that feels thin, the softer option below
(8 films to start) is one line.

And the money when D-083 came (same sim, main's code with the cinema stars
(D-082) before, and that PR's after):

| Player | Income at 20 / 30 / 60 min | Earned by 60 / 120 min | 2nd screen |
| --- | --- | --- | --- |
| Active, follows the chip, before | $458 / $789 / $1,244 | $45.9k / $194.5k | 26:38 |
| Active, follows the chip, D-083 | $458 / $797 / $1,306 | $50.0k / $204.7k | 26:00 |
| Casual, follows the chip, before | $258 / $455 / $701 | $33.7k / $146.9k | 32:39 |
| Casual, follows the chip, D-083 | $258 / $455 / $852 | $36.4k / $158.7k | 31:56 |

- **Not poorer in money:** the two new goals pay $750 more, and the 2nd
  screen comes about 40 s sooner; 5 to 8% more earned by 2 hours.
- **The first 10 minutes look the same:** 8 different films either way
  (a screen shows 8 shows by then), 4 of them premieres.
- **The cost:** from minute 12 a screen repeats a little sooner (5 repeats
  by minute 20 instead of 2), until the films won catch up by minute 60.
  In exchange the player gets 8 "new film" moments, one every 1 to 19
  minutes in the first hour.
- **Softer option** (Andres's call): start with 8 films (add The Popcorn
  Heist and The Last Usher to the opening reel; goals 12 and 30 then win
  nothing). One line in `Config.OPENING_FILMS` and the test that lists
  which goals win a film.

## 5. Rules

- **What a cinema owns** (`Logic/FilmLoop.owned`): the opening reel, the
  films won (`profile.films`) and the film of every goal done. Worked out
  from the save every time: a film once owned stays, even if the opening
  reel changes. Nothing takes a film away (only `/films reset`, in Studio).
- **The server picks every show's film** (`Systems/Shows`), a few seconds
  before its doors open (`Config.FILM_PICK_LEAD_SECONDS`, 5), and never
  changes a pick. Until now each client worked the film out from the show
  clock; it can't any more, since the films depend on the save.
- **Each screen loops over the films its cinema owns** in
  `Config.FILM_TITLES` order, from its own place in the list (PR 82's
  offsets: with all 14 owned, the 2nd screen starts 7 titles on). A cinema
  that owns every film plays exactly what it played before this change
  (a unit test plays 2, 3 and 4 screens and compares).
- **Comeback:** a film shown on another screen less than
  `Config.FILM_COMEBACK_SECONDS` (240) ago waits its turn, if any other film
  can play; with few films owned it plays anyway (a screen is never dark).
  240 s is just under the 243.75 s PR 82 keeps between screens with 3 or 4
  screens, so it never changes a full cinema's order.
- **Premiere:** a film just won goes in a queue; the next show any screen
  picks whose doors haven't opened yet plays it (one premiere a show,
  in the order won). A pick made up to 2 s after the doors opened (a slow
  server, `/skip`) still counts. The pick carries a premiere flag the
  signs read.
- **Session only:** the picks, the loop places and the best crowd are not
  saved. After a rejoin each screen starts its loop again, and "Best show"
  counts from 0.
- **Best show** (`Shows.bestCrowd`): the most guests seated in one screen
  at once since the cinema opened this session. Checked on every change
  the signs hear of, so guests who sit when the Cleaner frees their seat
  count too.
- **Tickets sold:** `profile.stats.ticketsSold` (saved since v1), so
  tickets sold before the goal count.

## 6. Save (v18)

- `films`: the titles won, in `Config.FILM_TITLES` order. Cleaned on every
  load (known titles only, each once): a save is outside data. Film titles
  are ids now: never rename one (the comment on `Config.FILM_TITLES` says
  so).
- A new save starts with `films = {}`.
- **Every save from before v18 gets all 14** (`MIGRATIONS[17]`): nobody
  who played before loses a film, sees a "New film" tag or a banner.
- **Old saves and the two new goals:** goals are saved by id and the chip
  shows the first goal not done (as with D-079), so a player past goal 13
  or 26 gets the new goal next: "Get 20 guests into one show" is paid as
  soon as they pack a show, "Sell 1,000 tickets" at once if they have
  (most have). A player who had done all 25 sees the chip come back for
  these two. At most $750, once.

## 7. Remotes and attributes

| Name | Way | What |
| --- | --- | --- |
| `FilmUnlocked` | Server to one client | `{ title: string, owned: number, total: number }`: a film just won (the NEW FILM! banner) |
| Screen attributes `ShowFilm0`, `ShowFilm1` | Server, on each screen model | The film of the even and the odd shows: `"<show>\|<1 = premiere, else 0>\|<title>"` (`FilmLoop.encode`); a client reads its show's with `FilmLoop.titleOf(show, ShowFilm0, ShowFilm1)` and ignores a value for another show |
| Player attribute `GoalFilm` | Server | The film the goal shown wins, if the player doesn't own it yet; `""` for none (the chip's "New film" tag) |

Readers of the picks: the signs (`ShowController`), the film's music
(`MusicController`), the audience's reactions (`AudienceController`) and
the Studio probe `tools/sound-check.luau`. A client that has no pick yet
for a show draws no title (a fraction of a second at most).

## 8. Code map

| File | What |
| --- | --- |
| `src/shared/Logic/FilmLoop.luau` | Pure, unit tested (`tests/FilmLoop.spec.luau`, 22 tests): owned films, clean, offsets (moved from Showtimes), premieres, the loop with the comeback rule, prune, the attribute format |
| `src/shared/Config.luau` | `OPENING_FILMS`, `FILM_COMEBACK_SECONDS`, `FILM_PICK_LEAD_SECONDS` |
| `src/shared/Logic/GoalChain.luau` | `film` on 8 goals; kinds `crowd` and `tickets`; "Best show: N/20" |
| `src/shared/Logic/ProfileSchema.luau` | Save v18: `films`, migration 17 |
| `src/server/Systems/Films.luau` | Owned films, `unlock` (save, premiere, remote), `/films` |
| `src/server/Systems/Shows.luau` | Picks and publishes each show's film; best crowd |
| `src/server/Systems/Goals.luau` | Facts `crowd` and `tickets`; a goal done wins its film; `GoalFilm` |
| `src/client/Controllers/NewFilmController.luau` | The NEW FILM! banner |
| `src/client/Controllers/GoalController.luau` | The "New film" tag; the "Booth" tap hint |
| `src/client/Controllers/ShowController.luau` | Signs read the picks; PREMIERE |
| `Music`/`AudienceController`, `tools/sound-check.luau` | Read the picks |
| `tools/economy-sim.luau` | Goal facts `crowd` and `tickets`; the `films` report |

**Dev command:** `/films` says how many films you own; `/films next` wins
the next film you don't own (premiere, banner and all); `/films all` gives
every film (no premieres); `/films reset` takes back every film won (the
opening reel and the films of goals done stay: `/goals 1` first for a new
player's films).

## 9. Studio test (test store only)

Run on 2026-12-25, all steps passed ([test log](testing/PR-087-film-unlocks.md)).
To run it again:

1. A new save: the screens play the 6 opening films only; the chip's goal
   2 shows the red "New film" tag.
2. Reach 16 seats: "Goal done!", then the NEW FILM! banner (Love in Row F's
   title card, "7 of 14 films"); the next show's sign says PREMIERE, then
   the film plays (music and audience match the sign).
3. `/films next` in build mode: the banner waits for DONE.
4. Two screens (`/goals 19` and a 2nd screen): the 2nd screen's loop starts
   at its place; a premiere plays on whichever screen opens next; no film
   on both screens within 4 minutes while others can play.
5. Goal 13 (`/goals 13`): "Best show: N/20" goes up as guests sit; a tap
   shows the hint; selling by hand packs a show and wins The Butter Did It.
6. Goal 26 (`/goals 26`): "N/1,000 tickets"; done at 1,000.
7. A v17 save: migrates to v18 with all 14 films; no "New film" tag.
8. The chip with the tag and the banner at phone size.

## 10. Not in this change

| Idea | Why not now | Tag |
| --- | --- | --- |
| A film shop: buy films with cash | The brief: keep it small; one more price list to balance | [Post-release] |
| Trilogies and fanbases, making your own films (Andres, 2026-12-08) | Big systems: guests who prefer films, a film editor | [Post-release] (Game Vision: "film licensing") |
| A goal "Serve a Legendary guest" | Luck, not something the player does: the goals' rule (24-GOALS.md) is never luck | Rejected |
| "Sell out a show" (all 24 seats) | With a level 3 Cleaner, 24 seats take 65.5 s to clean against 65 s before the late cut-off, and the SOLD OUT booth would reward dirty seats | Rejected; 20 guests instead |
| Films that earn more (a hit film draws more guests) | Guests per minute are capped by the seats (one per seat per 75 s), so more draw would be turned away | Rejected |

## 11. Score

**6/10** after the Studio test ([log](testing/PR-087-film-unlocks.md),
[FEATURE_SCORES.md](FEATURE_SCORES.md)): films are something you win, with 8
small celebrations and premieres in the first hour, and two goals ask the
player to play, not just buy. Held at 6 because a premiere only changes the
sign and the music: no guest reacts to it.

Next step to raise it [Release]: **guests who come for the premiere**, such as
a longer line at the door, a red carpet and confetti when the film ends. Then
Andres's playtest of the pace (6 films to start, or the softer 8).

DECISION (PROPOSED): D-083 [Release, built early]: new cinemas start with
6 films and win the other 8 as bonus rewards on goals 2, 3, 5, 8, 10, 13,
19 and 26 (cash unchanged); a film won premieres on the next show. New
goals 13 "Get 20 guests into one show" (+$250) and 26 "Sell 1,000 tickets"
(+$500); the server picks each show's film. Save v18; old saves keep all 14.

DECISION (DECIDED): D-100 [MVP]: the 8 films to win come on goals 12, 15,
21, 22, 26, 28, 30 and 34 of today's chain (about 13 to 46 minutes in, never
together with something new to run); the opening reel stays 6 films.
