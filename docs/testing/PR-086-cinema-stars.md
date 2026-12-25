# PR #86: Decorations earn money (cinema stars)

| | |
| --- | --- |
| PR | [#86](https://github.com/aruizfin/cinetycoon/pull/86) |
| Follows | The scoreboard's "a reason to decorate" (FEATURE_SCORES #42, #48) and the round 2 playtest's [Release] pick "decor that pays" (MVP-GAPS). Started by the coordinator on 2026-12-25 after Andres's "put everything to work" (07:32 UTC); his cards "Merge what passes" (07:33 UTC) and "Yes, run it tonight" (08:56 UTC) cover the Studio test on a test save and the merge |
| Code | `claude/project-thread-eq5m5h`: `Logic/Appeal` (new), `Logic/TopRow` (new), `Systems/Appeal` (new), `StarsController` (new), `Config` (`Appeal`), `BoxOffice` (`pay`), `Plots` and `Greybox` (the stars board over the street sign), `OfflineEarnings`, `DevCommands` (`/stars`), `CatalogCards`, `CatalogDrawer`, `BuildController`, `HudController`, both `Main` scripts; `tools/economy-sim` (`stars`, `nostars`) |
| Decision | D-082 (PROPOSED). No save change. Vision 0.72 |
| Tested | Lune: 2026-12-25 by Claude (locally; CI on the PR). Studio: 2026-12-25 12:54 to 13:24 UTC by Claude, in Andres's Studio over MCP, on main `ef03948`'s code (135 scripts) plus PR 86, on the fresh test store `PlayerData_stars1`; two plays on `b75442e` (138 scripts, listing `3577352649`), then the fixes on `4eaad5b` (139 scripts, listing `2100794585`) in a third. Solo |
| Result | Lune **PASS**. Studio **PASS**, 15 of 15 steps, with four fixes: the chip covered the settings gear on phones, gold stars on gold ribbons, the chip too close to the 2X tag, the card's wording. All four re-checked, on 35 device sizes |
| Score | **6/10** |

## Checks in Lune

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Appeal by price: only the Lights and Decor tabs count; the steps (5 up to $15 ... 100 above) rise with price while appeal per dollar falls; every Lights and Decor item adds some, every other item none | PASS | `tests/Appeal.spec.luau` |
| 2 | The spam guard: only the first 4 of each item count, styles of an item count together, unknown ids count nothing; any number of bins = 150 (1 star); every item of $15 or less = 170 (1 star) | PASS | same |
| 3 | Stars: 140 / 350 / 650 / 1,000 / 1,400; the starter's gifts = 130 (0 stars); the starter plus any 2 counting decorations = at least 1 star; the catalog can reach 5; +5% a star, "+15%", what the next star needs | PASS | same |
| 4 | Whole dollars: the bonus's cents carry to the next sale ($5 at 1 star pays 5, 5, 5, 6) | PASS | same |
| 5 | Config's numbers equal the economy sim's copy; five stars (x1.25) stay under 2x Cash | PASS | same, read from both files' text |
| 6 | The REAL `Systems/Appeal` with fake systems: nothing before the count; starter 130 / 0; 2 decorations 145 / 1 star / x1.05 with the change callback; selling one goes back; 30 bins 150; `withStars` pays 5, 6, 6, 6 at 3 stars and forgets the cents when the player leaves; each player apart | PASS | `tests/AppealSystem.spec.luau` |
| 7 | Offline earnings with stars: x1.15 pays $662 for what paid $576, $1,324 with 2x Cash; the payment waits until the stars are counted | PASS | `tests/OfflineEarningsSystem.spec.luau` |
| 8 | Catalog cards: the appeal a card adds, "⭐ +15", "⭐ MAX" at 0, none for other tabs | PASS | `tests/CatalogCards.spec.luau` |
| 9 | `/stars` and the systems list | PASS | `tests/DevCommands.spec.luau` |
| 10 | The street sign, with the REAL `Plots` on Lune's Instances: a free plot hides the stars board; an owner's stars show on both faces and hide at none; the name and the stars don't overwrite each other; both go when the owner leaves; a hand-built plot without the board still works. `Systems/Appeal` sends it "⭐⭐", "⭐", "" as decorations come and go | PASS | `tests/PlotSign.spec.luau`, `tests/AppealSystem.spec.luau` (both fail with their code taken out) |
| 11 | The top bar row (`Logic/TopRow`): on six real phones' strips the chip keeps its bonus and build mode its meter; on every strip from the narrowest that fits (at most 420 px) to 2,400 px, at five heights, the coin, the pill, its 2X tag, the chip and the gear never touch; the pill never gets too narrow for its longest amount; the chip only grows as the strip grows | PASS | `tests/TopRow.spec.luau` |
| 12 | Whole suite and checks | PASS | 1,697 passed, 0 failed (main `ef03948` alone: 1,642); `Compile.spec` passes; StyLua, Selene (stand-in std), luau-lsp strict on both solvers clean; CI on every push |
| 13 | Economy (tools/economy-sim `240 stars` / `nostars`) | PASS | stars at 3:01, 14:43, 27:37, 54:54, 74:03 for an active player ($13.7k of decorations); +29% earned by minute 240; the 2nd screen no later; least money to each star $20 / $550 / $1,430 / $2,850 / $5,620 |
| 14 | Merges | PASS | main with PRs 84 (gamepasses), 89 and 85 (Stellina) merged in: docs only (CHANGELOG, D-081 then D-082, Vision 0.72); trial with PR 91 (lighting): CHANGELOG only; with PR 88 (seats): clean; with PR 87 (films): keep-both conflicts in both `Main` scripts, `DevCommands`, its spec and the sim |

## Studio test

The kit put PR 86's scripts in from exact-text hunks on Studio's own text,
each checked against GitHub by length and hash, and the listing of every
script equalled the PR's. The store was empty before Play, never
`PlayerData_v1`. Decorations were placed and sold through the client's own
requests, so the server checked each one as usual; dev commands were typed
in the chat. In the pictures the street sign reads a made-up name.

| # | Step | Result | What I saw |
| --- | --- | --- | --- |
| S1 | A new save, the guide running | PASS | The chip is hidden. `/stars`: appeal 130, 0 stars, x1.00, next star at 140. The island has 1,472 parts (budget 1,500) |
| S2 | The guide skipped | PASS, fixed | Five faint stars and a grey "+0%". Only 6 px between the chip and the pill's tilted 2X tag, so they nearly touched: fix 3 |
| S3 | One plant ($20) | PASS | 140, 1 star; the chip pops, "+5%"; banner "1-STAR CINEMA!" / "Every ticket and snack now pays 5% more." |
| S3b | The street sign | PASS | No board before; one star on both faces after, readable from across the street |
| S4 | Sales at 1 star | PASS | 12 sales, all whole dollars: Common tickets 5 5 5 5 5 5 6 5, snacks 3 4 3 3 |
| S5 | Build mode | PASS, fixed | The meter says "140/350"; plant +10, Star Trophy +100, bin +5, Now Showing +15; marquee posts "MAX" in grey; seats have no ribbon. The gold star was hard to see on the gold ribbon: fix 2 |
| S6 | Two Star Trophies and a film reel, build mode still open | PASS | 340, then 365 = 2 stars; no banner over the build buttons; "2-STAR CINEMA!" right after DONE |
| S7 | 30 more decorations | PASS | 1,400, 5 stars, x1.25; the banners for 3, 4 and 5 one after another, the last "The best cinema in town! Every ticket and snack pays 25% more."; five stars in one line on both faces of the sign |
| S8 | Spam: a 5th Star Trophy ($2,500) | PASS | Still 1,400, its card "MAX"; the meter "1400 MAX"; selling it back changes nothing |
| S9 | One of the four sold | PASS | 1,300, 4 stars, "Your cinema is down to 4 stars: sales +20%.", half the price back, the sign follows |
| S10 | Sales at 4 stars | PASS | 12 Common tickets, all $6 (a $5 ticket x1.20); with 2x Cash 8, all $12; whole dollars |
| S11 | The CINEMA STARS card | PASS, fixed | No scroll bar at the PC size and at a phone's, letters 14 px or more; DECORATE opens build mode on Decor; in build mode a tap on the chip says the rules. "100 more: 5 stars (+25%)" read like a riddle: fix 4 |
| S12 | A narrow top bar | PASS | Full, then one star with the count and the bonus, then star and count |
| S13 | `/away 60` | PASS | +$907: an hour of $756 x 1.20, to the dollar |
| S14 | `/away 10 rejoin`, Output | PASS | No errors in the session |
| S15 | Rejoin, on Studio's iPhone 7 | PASS, fixed | 4 stars and 1,300 at once, with no banner; Welcome Back +$382 (12 min 38 s x $12.60 x 1.20 x 2); the sign has its 4 stars. **The chip covered the settings gear**: fix 1 |
| Extra | A cheat's client | PASS | No remote carries stars or appeal. A client that sets its own `CinemaStars` to 0 changes only its own screen: the server kept paying 4-star prices |

After Stop the save has its items, cash in whole dollars, v17 (no save
change) and no lock.

### Phone sizes, for the first time

Studio's Device Simulator can be switched from code
(`StudioDeviceSimulatorService`), so this is the first test here on real
phone sizes instead of guesses. With the cash pill in the middle of the top
bar, the chip lay over the settings gear by 29 px on an iPhone 7, 20 px on a
Galaxy A16 or S25 and 10 px on a Galaxy A06.

### The fixes, re-checked

| # | Fix | Result | What I saw |
| --- | --- | --- | --- |
| 1 | `Logic/TopRow` places the pill, the chip and the gear: on a phone the pill moves left, then gives up spare width, so the chip keeps its bonus | PASS | 35 sizes (16 phones, 14 tablets, 5 computer screens), out of and in build mode: 0 overlaps; the chip 10 px from the 2X tag and at least 9 px from the gear; "⭐4 +20%" and the build meter on every phone, where an iPhone 7 used to get "⭐4" and no meter. A tap on the gear opens SETTINGS on an iPhone 7 |
| 2 | The stars ribbons are plum with bigger letters | PASS | The stars stand out; 15 px letters on an iPhone 7, 10 before |
| 3 | The chip keeps 10 px from the 2X tag | PASS | A clear gap at every size |
| 4 | "100 more for 5 stars (+25%)" | PASS | On the card at an iPhone 7's size, no scroll bar |
| | A 5th star on an iPhone 7 | PASS | "5-STAR CINEMA!" under the row, the chip "⭐5 +25%", five stars on the sign |
| | The pill's shake and pop from its new place | PASS | Back where it was after a shake |
| | Output | PASS | No warning or error |

Not tried: the simulator's 3 consoles, TV, 2 VR headsets and 2 handhelds
(after a VR headset it gives wrong top bar sizes until Play restarts).

Pictures (on the project drive, `cinema-stars/screens/`, not in the repo):
the first star, the stars over the sign at one and five, the card, build
mode with the meter and the ribbons, down to 4 stars, Welcome Back, the
iPhone 7 before and after, an iPhone 14 and an iPad.

## Problems and rough edges

1. **Where things stand doesn't count.** The test's five-star cinema was about
   30 decorations in rows on one empty tile. It costs the same as a nice lobby,
   so it isn't a cheat, but it isn't decorating either. Counting only what
   guests walk past is in docs/33 section 9.
2. No guest notices the decor: only the numbers, the chip and the sign say
   it matters ("WOW!" bubbles are the [Release] idea there).
3. Nobody has judged the numbers by playing: whether +5% a star feels like
   enough, and whether the way from the 3rd to the 5th star ($4,200 of
   decorations at least) is a goal or a chore.
4. A simulated phone is not a phone: fingers, and Roblox's own extra buttons
   (the voice chat one makes the strip narrower), are for the phone check.
   2 players weren't tried: the board is an ordinary part, but nobody has
   seen it from a second player's screen.
5. Seen on the way, not from this PR: at an iPhone 7's size the volume bars'
   knobs in SETTINGS touch their "100%", and build mode's hint loses its
   first word behind the GROUND floor switch.

## Score

**6/10.** Decorating now pays where you can see it: each card says what the
decoration adds, the meter fills while you build, a new star gets a banner,
every sale after it pays more ($5 tickets pay $6 at 4 stars, an hour away
$907 instead of $756), and the stars stand over your street sign for
everyone. Spam fails: a 5th Star Trophy adds nothing, and any number of bins
is one star. Held at 6 because it is a common tycoon mechanic, 30
decorations dumped on an empty tile earn the same five stars as a nice
lobby, and no guest notices your decor.
**What would raise it:** guests who say "WOW!" in a 4-star cinema, decor
that counts where guests see it, and Andres's playtest of the numbers: about
7.
