# PR #87: Film unlocks: win 8 of the 14 films as you play

| | |
| --- | --- |
| PR | [#87](https://github.com/aruizfin/cinetycoon/pull/87) |
| Follows | Andres's "movie unlocks" (2026-12-08) and the playtests' finding that every goal is a purchase. His cards on 2026-12-25: "Yes, test and merge if it passes" (08:56 UTC, for this PR) and "Yes, merge all that pass" (08:55 UTC) |
| Code | `claude/project-thread-ynt2sq`: `Logic/FilmLoop` (new), `Systems/Films` (new), `NewFilmController` (new), `Systems/Shows`, `Systems/Goals`, `Logic/GoalChain`, `Logic/ProfileSchema`, `Logic/Showtimes`, `Config`, `GoalController`, `ShowController`, `MusicController`, `AudienceController`, `ToastController`, `DevCommands`, `Remotes`, both `Main` scripts; `tools/economy-sim`, `tools/sound-check` |
| Decision | D-083 (PROPOSED), [Release] built early. **Save v18**. Vision 0.77 |
| Tested | Lune: 2026-12-25 by Claude (locally; CI on the PR). Studio: 2026-12-25 15:24 to 16:01 UTC by Claude, in Andres's Studio over MCP, on main `a76bdd8`'s code (142 scripts) plus PR 87, on three new test stores of my own (`PlayerData_unlocks1` to `3`). Plays 1 and 2 on `c1f99a8` (145 scripts, listing `2966006891`), plays 3 to 6 with the fixes on `aec3a73` and `0f728c5` (listing `3392084885`). Solo |
| Result | Lune **PASS**. Studio **PASS**, 16 of 16 steps, with five small fixes from it, all re-checked |
| Score | **6/10** |

![A film won, and its premiere with the lights down](../img/film-unlocks/win-and-premiere.jpg)

The card named the store `PlayerData_films1`. It already held an old test save
of PR 77's, so I left it alone and used new, empty ones.

## Checks in Lune

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | What a cinema owns: the opening 6, the films won, the film of every goal done; unknown and double titles are dropped; the opening reel and the goals' films together are all 14, each once | PASS | `tests/FilmLoop.spec.luau`, `tests/GoalChain.spec.luau` |
| 2 | A cinema that owns all 14 plays exactly what it played before, on 2, 3 and 4 screens | PASS | `tests/FilmLoop.spec.luau` |
| 3 | A film shown on another screen under 240 s ago waits its turn, unless nothing else can play; a screen is never without a film | PASS | same |
| 4 | Premieres: one a show, in the order won, on the next show whose doors open; not on a show already well on its way; up to 2 s late still counts | PASS | same |
| 5 | Save v18: a new save starts with no films won, every older save gets all 14; damaged lists are cleaned | PASS | `tests/ProfileSchema.spec.luau` |
| 6 | The two new goals' facts, texts and bars; 27 goals, $9,725 | PASS | `tests/GoalChain.spec.luau` |
| 7 | `/films` | PASS | `tests/DevCommands.spec.luau` |
| 8 | Whole suite and checks | PASS | 1,905 passed, 0 failed; StyLua, Selene (stand-in std) and luau-lsp strict on both solvers clean; CI on every push |
| 9 | Economy (tools/economy-sim) | PASS | The same 8 different films in the first 10 minutes; 8 premieres in the first hour; the first repeat at 12:30 instead of 17:30 (casual); 5 to 8% more earned by 2 hours, the 2nd screen about 40 s sooner |

## Studio test

The kit put PR 87's scripts in from exact text, each checked against GitHub by
length and hash, and the listing of every script equalled the PR's. A probe on
the client wrote down each goal paid, film won, banner, chip, toast and pick
with its time. Seats, land and upgrades were bought through the game's own
requests or clicks, tickets sold by hand at the booth; dev commands skipped the
waiting.

### Play 1: a new player

| # | Step | Result | What I saw |
| --- | --- | --- | --- |
| S1 | The opening films | PASS | Over 8 shows the screen played only the opening 6, in order; the sign, the strip, the sting and the score were always the same film's |
| S2 | Goal 1, name your cinema | PASS | +$50, then "GOAL 2/27", the red NEW FILM pill, "+$75", "12/16 seats" |
| S3 | The 16th seat, in build mode | PASS | A toast "Goal done: Reach 16 seats! +$75" and no banner over the build buttons; on DONE the NEW FILM! banner: Love in Row F's own title card, "Its premiere is your next show!", "7 of 14 films" |
| S4 | The next show | PASS | The sign says PREMIERE / Love in Row F, then the film plays with PREMIERE on its strip and its own music |
| S5 | A film won while a star arrives | PASS | The star's banner first (4.3 s), the NEW FILM! banner 0.1 s after it leaves |
| S6 | Two films won during one show | PASS | They premiere on the next two shows, in the order won |
| S7 | Goal 13, "Get 20 guests into one show" | PASS | A level 1 Cashier alone filled 9 seats. Selling by hand, 19 tickets in 47 s, made it 20/20 six seconds into the film: +$250 and The Butter Did It |
| S8 | Goal 26, "Sell 1,000 tickets" | PASS | "995/1000 tickets", five sales later +$500, Granny's Grand Prix, "14 of 14 films", then goal 27 |
| S9 | A second screen | PASS | Placed while the first showed a film, it started at its own place in the list; goal 19 paid $750 and won Ciak Ciak in Space; one premiere on each screen; no film on both within 4 minutes |
| S10 | Phone sizes (iPhone 7, iPhone 16 Pro, iPad) | PASS, fixed | The chip with the pill clears the cash, the stars and the gear; no letters under 11 px. The banner covered a corner of the chip on phones: fix 1 |
| S11 | The save | PASS | v18 with the films won, no lock |

### Play 2: an old save

| # | Step | Result | What I saw |
| --- | --- | --- | --- |
| S12 | A copy of the playtest's v17 save (25 goals done, 1,027 tickets, 3 screens) | PASS | It moves to v18 and owns 14 of 14; no NEW FILM pill, no banner; its screens start on the same three films as before this PR |
| S13 | The two new goals on it | PASS, fixed | "Get 20 guests into one show" done by itself in half a minute to a minute, "Sell 1,000 tickets" half a second later: $750 once, then the chip goes. Nothing said that was the last goal: fix 5 |

### Plays 3 to 6: the fixes, re-checked

| # | Fix | Result | What I saw |
| --- | --- | --- | --- |
| 1 | The banner starts under the goal chip | PASS | 8 px below it on an iPhone 7, an iPhone 16 Pro and a wide, low window |
| 2 | The ribbon's outline is whole (its top edge was cut off) | PASS | Gold all the way round |
| 3 | A premiere counts up to 2 s after the doors opened | PASS | A film won and `/skip` at once: the show it lands on is the premiere. Before, it was the one after |
| 4 | The hint on goal 13 names the Cashier too, on one line | PASS | "Sell tickets yourself or train your Cashier, and keep the seats clean!" |
| 5 | "Every goal done!" also for a save that ends on goal 26 | PASS | On a fresh copy of the old save: both goals paid, the toast once, the chip gone |
| 6 | A guest who waits by a dirty seat counts the moment the seat is cleaned (fixed before the test) | PASS | Eight guests waiting by eight dirty seats, best show 6: my 7th clean made it 7 in 0.05 s |
| S14 | Rejoining with a finished v18 save | PASS | Nothing paid, won or announced again |
| S15 | A premiere with the lights down (PR 91) | PASS | Sign, title card and the gold PREMIERE strip are easy to read from the back row |
| S16 | The Output | PASS | No error in the five plays I read it in (all but play 2) |

The playtest's own save was only read, never written.

Pictures (on the project drive, `film-unlocks/studio/`, not in the repo): the
chip with the pill, both banners, the premiere from the lobby and from the
seats, an iPhone 7 before and after, an iPhone 16 Pro, an iPad, the hint.

## Problems and rough edges

1. **A premiere does nothing for the cinema.** The sign, the strip and the
   music change; the guests don't care. A crowd at the door or confetti would
   make it a moment. [Release]
2. The films repeat a little sooner between minute 12 and minute 60: 5 repeats
   by minute 20 instead of 2, in the simulation. Starting with 8 films instead
   of 6 is one line.
3. A toast that is up when the banner comes is half hidden behind it for its
   last seconds.
4. The two new goals and the pace of the 8 films were tested with dev commands
   and the simulator. Nobody has played the first hour with them yet.
5. Not checked: a real phone, and what a second player sees (the picks are on
   the screens for every client, so it should be the same sign).

## Score

**6/10.** Films are now something you win: a red NEW FILM tag on the goal, a card
with the film's own title playing, and its premiere on your next show, eight
times in the first hour. Two goals finally ask you to play instead of buy, and
packing a show by hand (19 tickets in 47 seconds) was the busiest minute of the
test. Held at 6 because a premiere only changes the sign and the music, no guest
reacts to it, and the first hour repeats films a little sooner.
**What would raise it:** guests who come for the premiere (a longer line, a red
carpet, confetti at the end) and Andres's playtest of the pace: about 7.
