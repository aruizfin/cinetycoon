# PR #96: Goals that carry on after the list, and nine golden awards

| | |
| --- | --- |
| PR | [#96](https://github.com/aruizfin/cinetycoon/pull/96) |
| Follows | Round 4 of the playtest, run 2, finding 1: a player back after a night finished the goal list in under 6 minutes, then nothing said what comes next |
| Code | `claude/project-thread-k4g4w4`: `Logic/AwardCard`, `Logic/BuildWords`, `AwardController`, `PlotReader` (new); `Logic/GoalChain`, `Systems/Goals`, `Systems/Build`, `BuildCatalog`, `BuildItems`, `Config`, `Logic/Appeal`, `Logic/CatalogCards`, `Logic/CardPictures`, `Logic/IconAtlas`, `Logic/ProfileSchema`, `GoalController`, `BuildController`, `NewFilmController`, `ToastController`, `CatalogDrawer`, client `Main`; `tools/economy-sim`, `tools/catalog-render` |
| Decision | D-093 (PROPOSED), [Release] built early. **Save v19** (a version bump only). Vision 0.78 |
| Tested | Lune: 2026-12-25 by Claude (locally; CI on the PR). Studio: 2026-12-25 20:38 to 21:19 UTC by Claude, in Andres's Studio over MCP, on main `cde7b9a`'s code (148 scripts) plus PR 96, on two new test stores of my own (`PlayerData_lategoals1` and `2`). Plays 1 to 4 on `a5f517d` (152 scripts, listing `269133181`), the fixes on `0ad287f` and `cffbdaa` (listing `180857641`). Solo |
| Result | Lune **PASS**. Studio **PASS**, 18 of 18 checks, with four small fixes from it, all re-checked |
| Score | **6/10** |

![The nine awards in a cinema, and the banner on a PC and on an iPhone 7](../img/late-goals/awards-in-studio.jpg)

## Checks in Lune

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The chain: 47 goals, $43,225 (the 20 late ones $33,500 and nine awards), texts fit the chip, icons exist, each award is won by one goal | PASS | `tests/GoalChain.spec.luau` |
| 2 | The server, tick by tick, on the real `Systems/Goals`: each goal paid once, no $0 payments, an award only with its goal, a staff goal prices the one furthest behind, awards and gifts don't count as bought decorations | PASS | `tests/GoalsSystem.spec.luau` |
| 3 | Save v18 -> v19 changes nothing; an old save goes on at goal 28; an older server refuses a v19 save | PASS | `tests/ProfileSchema.spec.luau` |
| 4 | An award's card: GOAL 36 while locked, FREE once won, 1/1 on show; +100 appeal each | PASS | `tests/CatalogCards.spec.luau`, `tests/Appeal.spec.luau` |
| 5 | One friendly sentence for every reason code, the same words as before build mode's script was split | PASS | `tests/BuildWords.spec.luau` |
| 6 | No script reaches the 200,000 characters Luau can't set | PASS | `tests/Compile.spec.luau` |
| 7 | The banner never covers the goal chip, on ten phone, tablet and PC sizes | PASS | `tests/AwardCard.spec.luau`, and the phone lab: the real UI code drawn on ten sizes, 400 pictures |
| 8 | Four goals done half a second apart: the banner comes 1.8 s after its own goal's GOAL DONE!, not before (it came 1.2 s too early: the playtest thread's find) | PASS, fixed | The phone lab's timed rehearsal (`award-together`) |
| 9 | Economy (`tools/economy-sim`, new `day=40` and `pass`) | PASS | A free player at 40 minutes a day: the 4th screen on day 3, the last purchase on day 5, 100,000 tickets about day 34. In one long sitting the 4th screen comes 21 minutes sooner |
| 10 | Whole suite and checks | PASS | 2,039 passed, 0 failed; StyLua, Selene (stand-in std) and luau-lsp strict on both solvers clean; CI on every push |

## Studio test

The kit put PR 96's 21 scripts in from exact text, each checked by length and
hash, and the listing of every script equalled the PR's. The cards' pictures
are page 7 of the card art, uploaded on Andres's card the same day and
approved by Roblox. A probe on the client wrote down each goal paid, award
won, banner, chip and toast with its time. Things were placed and bought with
clicks or the game's own requests; dev commands (`/showcase`, `/staff`,
`/luck tickets`, `/goals`) skipped the waiting.

### Play 1: a player who had finished the old list

A copy of PR 87's test save (v18, 27 goals, 3 screens), away for more than 4
hours.

| # | Step | Result | What I saw |
| --- | --- | --- | --- |
| S1 | Coming back | PASS | WELCOME BACK! paid the 4 hour cap. Behind it goals 28 and 29 were already met (72 seats, Cleaner Lv 6). After COLLECT the chip said "NEXT GOAL 30/47, Add Nachos to the menu, AWARD, Ready to buy!", and the Golden Broom's banner came 0.2 s later and left by itself after 9.3 s. None of the first 27 goals was paid again |
| S2 | The bars and the taps | PASS | "10/12: $3,241 / $5,695" for the land, "$3,446 / $40,000" for the 4th screen. A tap opens the right place: build mode on Screens, on the land for sale or on Floor 2, the Staff menu with the one furthest behind ringed, the Upgrades menu, or a hint |
| S3 | Four goals at once | PASS | They cheer on the chip one after the other. The Pellicano's banner came 1.6 to 1.8 s after its own GOAL DONE!, not before |
| S4 | An award won inside a menu | PASS | A toast at once ("You won Golden Broom!"), the banner once the menu is closed |
| S5 | PLACE IT | PASS, fixed | Build mode with the statue in hand; placed, it adds 100 appeal and costs nothing. A second, red one stayed in the hand: fix 1 |
| S6 | The cards | PASS | Nine own pictures under Awards. Locked ones are dimmed and say GOAL 36; a tap says "Goal 36 wins The Pellicano: Open a 4th screen." Won ones say FREE, placed ones 1/1 |
| S7 | Cheating | PASS | An award not won yet, one in a drag, and a second broom: all refused by the server, nothing changed |
| S8 | Taking one down | PASS | REMOVE instead of SELL, "Put Golden Broom away? It stays yours: place it again any time.", no cash changes, UNDO puts it back |
| S9 | Build mode's other sentences (they moved to a new script) | PASS | "Something is already there.", "That is outside your plot.", "Keep the space in front of the counters clear for the line." |
| S10 | Phones and tablets | PASS | iPhone 7 and Galaxy S25 Ultra get the wide card, iPad and PC the tall one, and it changes when the screen does. Never over the chip. LATER and PLACE IT are 100 x 52 px on the iPhone 7, 91 x 47 on the Galaxy |
| S11 | Goals 30 to 44, one by one | PASS | Each goal pays once and the chip goes on to the next: Nachos (Golden Nacho), Booth Lv 10, 3 stars, staff Lv 5, 12 and 14 tiles, the 4th screen (The Pellicano), 96 seats, Wings (Golden Wing), 5 stars (The Stellina), 10 things on Floor 2, staff Lv 8, all land (The Tricheco), staff Lv 10, Wings Lv 5 |
| S12 | The ticket goals | PASS | "9,995/10,000 tickets" moves with every sale; Silver, Gold and Diamond Ticket, then "Every goal done! Keep growing your cinema." and the chip goes |
| S13 | All nine on show | PASS | In a row across the lobby of the 4-screen showcase: in 60 s 29 guests walked round them, none through one, none stuck |

### Plays 2 to 4: other saves

| # | Step | Result | What I saw |
| --- | --- | --- | --- |
| S14 | Coming back with everything done | PASS | v19, 47 goals, nine awards standing. Nothing paid, won or announced again, no chip |
| S15 | A v18 save whose cinema already meets the late goals | PASS | Each of the 20 goals paid once, $33,500 in all, and nine banners one after the other, 9 s each. It is long, but only a save from before this PR can do it |
| S16 | An award's appeal counts for the star goal | PASS | That save stood at 4 stars without its awards; placing four of them earned the 5th star and goal 39 |
| S17 | A new player | PASS | The guide first, no chip; then "NEXT GOAL 1/47, Name your cinema". Nine locked awards |
| S18 | The Output | PASS | No error in any play |

### The fixes, re-checked

| # | Fix | Result | What I saw |
| --- | --- | --- | --- |
| 1 | Build mode goes back to browsing once an award stands: there is no second one | PASS | "Golden Wing placed!", the cards come back, nothing in the hand |
| 2 | "3 of 9 awards" counts in the goals' order. With several won at once every banner said the total so far | PASS | 5, 6, 7, 8 and 9 of 9 in a row |
| 3 | The AWARD label on the chip shows the statue you win. It had the icon set's star, which is the Upgrades button's | PASS | The right statue on each goal, a coin on cash goals; also on an iPhone 7 |
| 4 | A ticket's face has a star in the banner. Roblox draws no words in such a window, so it was blank | PASS | Silver, Gold and Diamond |

More pictures are on the project drive (`late-goals/studio/`), not in the repo.

## Problems and rough edges

1. **Nobody looks at the statues.** They add appeal and other players see
   them, but no guest reacts. Guests who stop to take a photo of one would
   make each award a small event. [Release]
2. The last three goals are one thing, selling tickets, and the third takes
   about a month of daily visits. That is on purpose (everything to buy comes
   first), but it is waiting, not playing.
3. The words on the brass plaques don't show in the banner either; the plain
   plaque looks fine. In the cinema they do.
4. The NEW FILM banner (PR 87) can still come before its own goal's cheer when
   several goals finish at once.
5. The pace between goal 28 and the 4th screen comes from the simulator and
   dev commands. Nobody has played it hour by hand; run 3 of the playtest is
   next.
6. Not checked: a real phone, and a second player looking at the statues.

## Score

**6/10.** The game no longer runs out of things to say after the 3rd screen:
there is a next step for weeks, it leads straight to the 4th screen, and nine
of the steps leave a golden statue in your cinema that no money buys and
everyone can see. The broom for the LEAST STICKY FLOOR and the walrus as THE
LANDLORD are funny enough to show a friend. Held at 6 because the steps are
still things to buy, train or sell, only players past their first day meet
them, and no guest reacts to a statue.
**What would raise it:** guests who stop and take photos of the statues, and
the playtest showing that the 4th screen feels close: about 7.
