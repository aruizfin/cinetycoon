# Cinema stars: decorations that earn money (D-082)

**Status: PROPOSED** (built by Claude in the "Make decorations earn money"
thread at the coordinator's pick, 2026-12-25; every number lives in
`Config.Appeal` and is Andres's to change). **[Release], built early**: the
Game Vision lists "Star rating" as [Release]; this builds its simplest form
now, because the playtests and the scoreboard keep finding that decorating
does nothing.

## 1. The gap

Until now a lamp, a plant or a popcorn cart changed only the look. The
catalog PRs' scores say what holds them back: "decor that doesn't pay yet"
and "a reason to decorate" is what they name to reach 8
([FEATURE_SCORES.md](FEATURE_SCORES.md), #42 and #48), and Claude's round 2
playtest put "decor that pays" first among the [Release] picks (MVP-GAPS.md
in the project files, playtest-2026-12-24). A tycoon player asks "what does
this do?" of every item; 25 decorations with no answer read as filler, and
the late game had nothing left to buy after about 3 hours (docs/ECONOMY.md
section 9).

What the games we copy do (from fan guides, unofficial):

| Game | What decor does |
| --- | --- |
| Restaurant Tycoon 3 | Atmosphere is one of five parts of the restaurant's rating (with Service, Food, Expansions, Hygiene); items from the Decorate sections, roofs and music raise it, and a higher rating brings more customers and VIPs |
| Retail Tycoon 2 | A store's decoration rating is the average decoration value of the tiles where customers stand: only decor near the shoppers counts |

Sources: [Sportskeeda, "How to increase atmosphere in Restaurant Tycoon 3"](https://hindi3.sportskeeda.com/roblox-news/how-increase-atmosphere-restaurant-tycoon-3),
[Retail Tycoon 2 knowledge base, "ratings: decoration"](https://mynameisntrealhere.github.io/KnowledgeBases/Retail%20Tycoon%202/pages/ratings-ba-decoration.html).

## 2. The rules

1. **Decorations add appeal.** Every item in build mode's **Lights** and
   **Decor** tabs, the same items the goal "Buy 3 decorations" counts, the
   starter cinema's gifts included. Seats, walls, floors, screens and
   counters add none.
2. **Pricier adds more, but less for each dollar.** One decoration's appeal
   comes from its price:

   | Price | Appeal each | Items today |
   | --- | --- | --- |
   | up to $15 | 5 | Bin, Wet Floor Sign |
   | $16 to $35 | 10 | Lamp, Poster, Plant, Side Table |
   | $36 to $60 | 15 | String Lights, Wall Sconce, Exit Sign, Now Showing, Small Poster, Palm, Topiary, Cafe Table, Coffee Table |
   | $61 to $90 | 20 | Marquee Post, Tickets Sign, Snacks Sign, Giant Popcorn |
   | $91 to $150 | 25 | Film Reel, Clapperboard |
   | $151 to $250 | 30 | Spotlight |
   | $251 to $400 | 40 | Popcorn Cart |
   | $401 to $600 | 50 | Arcade |
   | over $600 | 100 | Star Trophy ($2,500) |
   | not for sale: won from a goal (D-093, [24-GOALS.md](24-GOALS.md)) | 100 | The nine awards (Golden Broom, The Pellicano ...), one of each |
   | the Star Wall (D-103, [38-STAR-PHOTOS.md](38-STAR-PHOTOS.md)) | 10 for each star of its photos | A perfect photo of a star guest 30, one of a Rare or an Epic 10: 190 with all nine creatures |

3. **Only the first 4 of each item count.** More look nice and add nothing,
   so 200 bins are worth 4 bins. Styles of one item count together.
4. **Stars.** Appeal 140, 350, 650, 1,000 and 1,400 give stars 1 to 5. The
   starter cinema's gifts are worth 130, so any 2 decorations that still
   count earn the first star. Every item 4 times is 2,140; the nine awards
   add 900 more and the photos 190, so five stars never need one.
5. **Each star: +5% on every ticket and snack sale**, by hand or by staff,
   with the guest's rarity and 2x Cash: x1.25 at five stars. Offline
   earnings get it too (the staff's sales are sales). Cash stays in whole
   dollars: a $5 ticket at three stars pays $5, $6, $6, $6 (the cents carry
   to the next sale, so the bonus is paid in full).

6. **The third star brings the Pellicano** (D-103, [MVP]): Ciak Ciak
   Pellicano, the star guest with the statue on the plaza, only visits a
   cinema with 3 stars, and comes 20 seconds after the third star's banner
   ([creatures/STAR-GUESTS.md](creatures/STAR-GUESTS.md), section 7).

Selling a decoration takes its appeal away (and gives half its price back,
as any sale does), so stars can go down as well as up. The Pellicano keeps
visiting all the same.

### Why the bonus is on sales, not on guests

More guests is what RT3 does, but here guests come from seats (D-021: one
guest per seat per 75 s, the staff and the lines cap the rest). Extra
arrivals would only be turned away at a full cinema. A bonus on every sale
is something a player feels at once, and it grows with the cinema they built.

## 3. How it fits the decisions

| Decision | Fit |
| --- | --- |
| Game Vision: "Star rating and cinema level unlocks" [Release] | **Pulled forward, honestly flagged.** This is the star rating, built early in its simplest form; cinema level unlocks stay [Release] |
| D-030: seats change only the look "until Atmosphere and Comfort seats [Release]" | **Holds.** Seats add no appeal; this is the Atmosphere half, from lights and decor only. Comfort seats that pay more stay [Release] |
| D-021: guests come from seats | Holds: stars change what guests pay, not how many come |
| D-023 / D-078: offline earnings | Holds: 20% of the staff's income, which now includes the stars' bonus. D-078's "no stars" means no star guests (Legendary, Mythic) |
| D-059: 2x Cash | Holds, and stays the bigger boost: five stars are +25%, the pass +100% |
| D-054: goal "Buy 3 decorations" | It now pays twice: the reward, and with the starter's gifts, the first star |
| D-056: starter gifts sell for $0 | They count for appeal; selling one gives nothing back and costs appeal |
| D-076: never take part of a cinema without paying | Nothing is saved, so no save change and nothing to refund |

## 4. Hard to abuse

| Trick | Why it doesn't work |
| --- | --- |
| Spam the cheapest item | Only 4 of each count: any number of bins is 150 appeal (1 star). Every item of $15 or less, as many as you like: 170 (1 star) |
| Buy, sell, buy again | Selling gives half the price back and takes the appeal; a star costs the same again |
| Fake it from the client | The server counts its own copy of the layout (`profile.layout`) after every change; no request carries appeal or stars |
| Floating, hidden, stacked decor | Counted all the same, but capped at 4 per item: hiding 4 Star Trophies under the floor buys 2 stars for $10,000, the same as showing them |
| The 200-item cap | A 4-screen cinema leaves about 47 places for decorations (the showcase cinema's 145 other items and the gifts): every star is still reachable, the 5th for about $12,100 instead of $5,620 |

## 5. The numbers (tools/economy-sim)

`lune run tools/economy-sim -- 240 stars` (the sim's player buys the
decorations with the most appeal for each dollar first, swapping the weakest
out once the room for decorations is full):

| Star | Sales | Active player | Casual player | Follows the goals | Decorations bought so far |
| --- | --- | --- | --- | --- | --- |
| 1 | +5% | 3:01 | 11:36 | 4:27 (goal "Buy 3 decorations" 4:28) | $20 (2) |
| 2 | +10% | 14:43 | 23:14 | 52:57 | $560 (21) |
| 3 | +15% | 27:37 | 31:23 | 56:06 | $1,430 (44) |
| 4 | +20% | 54:54 | 67:42 | 74:43 | $4,190 (77) |
| 5 | +25% | 74:03 | 88:13 | 96:14 | $13,700 (90, with swaps) |

| By minute 240 | Earned with stars | Without (`nostars`) | Difference |
| --- | --- | --- | --- |
| Active player | $686k | $531k | +29% |
| Casual player | $628k | $484k | +30% |
| Follows the goals | $689k | $537k | +28% |

The 2nd screen comes at the same time (37:28 against 37:27; the goal
follower's at 26:38 instead of 27:55): decorations pay for themselves. The least money from
the starter cinema to each star, by how many decorations the cinema has room
for:

| Star | Appeal | Sales | Any number | 20 items | 35 items | 47 items (4 screens) |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 140 | +5% | $20 | $20 | $20 | $20 |
| 2 | 350 | +10% | $550 | $550 | $550 | $550 |
| 3 | 650 | +15% | $1,430 | $3,460 | $1,550 | $1,430 |
| 4 | 1,000 | +20% | $2,850 | $12,600 | $5,860 | $3,760 |
| 5 | 1,400 | +25% | $5,620 | can't | $16,600 | $12,100 |

Honest read: the first two stars come early and cheap (a reward for the goal
everyone does in minute 4), the 3rd and 4th land in the first hour, the 5th
is a late goal that needs the Arcade, the Popcorn Cart and a Star Trophy or
two. +25% by the end is a real reason to decorate without beating the 2x
Cash pass. Knobs to try: `stars=150,350,650,1000,1400 bonus=0.04 room=40`.

## 6. What the player sees

- **The stars chip**, right of the cash in Roblox's top bar row, in the cash
  pill's look: five stars (the earned ones lit) and the bonus in green
  ("+15%"). A tablet or a phone has no room for five, so there it is one star
  with the count ("⭐3 +15%"). To keep the bonus on a phone, the cash pill
  moves left and then gives up spare width (`Logic/TopRow`: with the pill
  always in the middle, the chip covered the settings gear on phones up to
  705 px wide). Only under about 660 px is it one star and the count. Tap:
  the CINEMA STARS card. Hidden during the new-player guide.
- **The CINEMA STARS card**: the five stars big, "+15% ON EVERY TICKET AND
  SNACK" (or "DECORATE FOR YOUR FIRST STAR"), what the next star needs
  ("280 more for 4 stars (+20%)") over a gold bar with the appeal on it and
  DECORATE beside them (build mode on the Decor tab), then two rules
  ("Lights and decorations add appeal: the pricier, the more." and "Only the
  first 4 of each one count, so mix them up!"). Its rows size to the card,
  and the meter and DECORATE share a row, so a phone held sideways (a body
  about 175 px tall) needs no scroll bar. Since D-103 the third star reads
  "(+15% and the Pellicano!)", and a card with room for it (a body from 186
  px) ends with what he wants: "Ciak Ciak Pellicano only visits 3-star
  cinemas."
- **In build mode** the chip becomes the meter: the count and a bar to the
  next star ("720/1000"), so every decoration placed shows what it did
  (one star and the count where the row has no room for a useful bar); a
  tap says the rules in a toast.
- **Catalog cards** in the Lights and Decor tabs carry a plum ribbon with
  what one more adds ("⭐ +15"), grey "⭐ MAX" once 4 count. (Gold at first:
  the gold star didn't show on it.)
- **A star earned**: the chip pops and flashes gold with a fanfare, and the
  banner says "3-STAR CINEMA!" / "Every ticket and snack now pays 15% more.",
  or, until he visits, what brings the Pellicano ("Sales +5%. Earn 3 stars
  and Ciak Ciak Pellicano visits!", D-103).
  It waits until build mode closes (most stars are earned there, and it
  would cover UNDO and DONE) and the guide ends. So does the Pellicano, whom
  the third star brings: a notice in build mode says that he waits
  (`StarWaitController`). **A star lost** (a decoration sold): "Your cinema
  is down to 2 stars: sales +10%."
- **On the street**: from the first star on, a dark board stands on top of
  the cinema's street sign with one star for each it has, on both faces, lit
  the same day and evening. Everyone in the server sees it, so a good-looking
  cinema is something to show off, not only a number on your own screen. With
  no stars (and on a free plot) the board is hidden.

Rough picture shown to Andres on 2026-12-25:
`/mnt/project-files/cinema-stars/cinema-stars-rough.jpg` (project files).

## 7. Code

| Where | What |
| --- | --- |
| `src/shared/Logic/Appeal.luau` | The pure rules: `pointsOf`, `score`, `starsFor`, `adds`, `multiplier`, `bonusText`, `nextStar`, `wholeDollars` |
| `src/shared/Config.luau` | `Config.Appeal`: tabs, perKind, byPrice, stars, bonusPerStar |
| `src/server/Systems/Appeal.luau` | Counts each cinema from its save on `Build.onChanged`; player attributes `CinemaStars`, `CinemaAppeal` (unset until first counted); `withStars` (whole dollars, cents carried), `multiplier`, `onChanged` |
| `src/server/Systems/Plots.luau`, `src/server/Systems/Greybox.luau` | The stars board over the street sign: `Plots.setStars`, a part named `SignStars` in the plot (one more part a plot; a hand-built plot may leave it out, [04-BUILDING-A-PLOT.md](04-BUILDING-A-PLOT.md)) |
| `src/server/Systems/BoxOffice.luau` | `pay` runs every sale through `Appeal.withStars` |
| `src/server/Systems/OfflineEarnings.luau` | Waits for the count, then pays the staff's rate times `Appeal.multiplier` |
| `src/server/Systems/DevCommands.luau` | `/stars`: appeal, stars, the sales multiplier, the next star, each item's count |
| `src/shared/Logic/CatalogCards.luau`, `src/client/Ui/CatalogDrawer.luau`, `src/client/Controllers/BuildController.luau` | The cards' appeal ribbon |
| `src/client/Controllers/StarsController.luau` | The chip, the build meter, the card, the cheers |
| `src/shared/Logic/TopRow.luau`, `src/client/Controllers/HudController.luau` | The top bar row in pixels: where the cash pill, the chip and the settings gear go on a strip of any width, and how the chip draws there |
| `tests/Appeal.spec.luau`, `tests/AppealSystem.spec.luau` | The rules, the numbers (Config and the sim's copy must match), the starter's place, the spam guard, the real server system against fakes |
| `tests/PlotSign.spec.luau` | The real `Plots`: the name and the stars board on both faces, hidden at none, gone with the owner |
| `tests/TopRow.spec.luau` | The row on real phones' strips and on every width up to 2,400 px: nothing touches, the bonus and the build meter stay on phones |
| `tools/economy-sim.luau` | `stars` (tables above) and `nostars` modes |

No save change, no new remote: the client reads two attributes.

## 8. Testing in Studio

On a test store only. `/stars` prints the count; place decorations from
the Decor tab and watch the meter and the ribbons; `/cash 20000` to reach
5 stars; sell one to see a star go; check a sale's popup and the cash at
three stars ($5 tickets pay $5 or $6); `/away 60` to see the stars in
offline pay; the chip on Studio's phone sizes (Test tab > Device). Test log:
[PR-086](testing/PR-086-cinema-stars.md).

## 9. Next, tagged

| Idea | Tag | Why |
| --- | --- | --- |
| Guests notice the decor: a "WOW!" bubble now and then in a 4-star cinema | [Release] | The street sign shows the stars to other players; this shows them inside the cinema too |
| Stars next to the cash in Roblox's player list | [Release] | A second way to compare with friends; a few lines, but one more number for new players to wonder about |
| More stars as the catalog grows (a 6th at about 2,000), new decor in the bands of section 2 | [Release] | Keeps decorating a goal after wave 3 |
| Comfort seats that pay more (D-030's other half) | [Release] | Seats get their own reason, apart from stars |
| Only decor where guests walk or sit counts (Retail Tycoon 2's rule) | [Post-release] | Deeper building, but harder to read on a phone and costly to count. Without it, 30 decorations in rows on an empty tile earn five stars (PR 86's test) |
| Themed sets (all film decor, all neon) give a bonus star | [Post-release] | Fun for show-offs; needs the catalog to have real sets first |
| Stars draw rare guests more often | Not planned | Would change D-045's odds and the bad-luck cap; stars already pay through every sale |

## 10. Score

**6/10** after its Studio test (2026-12-25,
[PR-086](testing/PR-086-cinema-stars.md)), as expected: it answers "what does
decorating do?", gives the "Buy 3 decorations" goal a payoff and every
catalog card a number, and adds a long goal for the late game. It is a common
tycoon mechanic, not a reason to try the game, and where a decoration stands
doesn't count yet.

DECISION (D-082, PROPOSED): Cinema stars [Release, built early]: Lights and Decor items add appeal by price (5 to 100; only the first 4 of each item count), appeal 140/350/650/1,000/1,400 gives 1 to 5 stars, and each star adds 5% to every ticket and snack sale (offline earnings too), paid in whole dollars. Counted by the server from the saved layout after every change; no save change. Seats stay looks-only (D-030); cinema level unlocks stay [Release].
