# Gamepasses: the first Shop

**DECIDED (D-059, 2026-12-25), [MVP].** The Vision's last open monetization row: "2 to
3 convenience gamepasses (2x Cash, Auto Collect)" (section 4) and section 8
("2x Cash, Auto Collect, maybe a VIP Lounge decor pack"). The UI plan has
the Shop screen since D-020 ([05-UI.md](05-UI.md) section 7). Which passes
and which prices is Andres's call; this is the recommendation and the plan.
He picked both passes at these prices, and both passes exist on Roblox
since 2026-12-25, created on his card and not on sale yet (section 6).

**Status:** built and in the game (PR 61, Studio test 6/10): the ownership
checks, 2x Cash, the Shop screen and Star Paint. Both passes are on Roblox,
not on sale yet, and PR 84 puts their ids in the game (section 6). Putting
them on sale waits for Andres's yes, after the update with the ids is
published.

## 1. Recommendation

| Pass | What it does | Price | Economy | Pay-to-win check | Tag |
| --- | --- | --- | --- | --- | --- |
| **2x Cash** | Every sale pays double: tickets and snacks, by hand or by staff, star guests too (a Legendary pays x30), and the money earned while offline (D-078). Goal rewards, refunds and prices stay the same | **249 Robux** | Buyers earn twice as fast, so the MVP's ~3.5 hours of things to buy take under 2 (D-022) | Paying to go faster. Fair here: no PvP, no leaderboard, no trading, so nobody loses because someone else paid. The real cost is ours: buyers run out of goals sooner | [MVP] |
| **Star Paint** | Four finishes for the Paint tab: Foil, Neon, Glass and Hologram, on any item that takes paint, in any of the 16 colours ("Popcorn Gold" with Foil is gold foil) | **149 Robux** | None: looks only | None. Every player on the server sees it, which is the point (pillar "Your cinema") | [MVP] |
| VIP (optional 3rd) | A gold VIP tag over your head and a gold [VIP] in chat | 99 Robux | None | None, but a looks-only VIP sells little on its own | [MVP] if picked |

**Why these two.** 2x Cash is the pass tycoon players look for first (2x
multipliers are 15% of all passes on Roblox, the biggest group). Star Paint
is the cheapest real show-off we can make: no new models, no card pictures,
no performance cost, and it lives in the part of the game players already
show off. It also gives a player who will never pay for speed something to
want.

**Free trials: off at launch.** Since 2 December 2026 Roblox can offer a
one-session free trial of a pass from its Shop (opt-in per pass, new passes
start off). Our code is trial-safe either way (section 4), but a Roblox bug
reported on 22 December means starting a trial doesn't always fire the
purchase event yet. Turn trials on for 2x Cash after launch, once that is
fixed, and never for Star Paint (paint put on during a trial would stay).

## 2. What we don't sell, and why

| Idea | Seen in | Why not |
| --- | --- | --- |
| Auto Collect (the Vision's 2nd pass) | RT3 299, War Tycoon 249 | **Contradicts the Vision's list, on purpose:** our sales pay the moment they happen, so there is nothing to collect. Making it work would mean adding cash piles to pick up first, a chore built to be sold |
| More rare guests (paid luck) | RT3 "3x Customer Luck" 499 | The Vision's non-goals: no paid luck, no rarity luck for Robux at launch (section 5, D-010's rules) |
| Bigger item cap | RT3 "2x Item Limits" 299 | 200 items is our phone performance budget, and a cap that drops when a pass ends would have to remove items from saves |
| Free building (Sandbox) | RT3 1,499 | Seats bring guests (D-021): free seats are free income |
| Faster staff | | A second income multiplier on top of 2x Cash, and close to the Vision's "no subscription staff" |
| Cash packs (developer products) | RT3 99 to 1,499 | A repeatable purchase is [Release] ([17-LAUNCH-AND-MOBILE.md](17-LAUNCH-AND-MOBILE.md) section 13) |
| More layout slots | | [Release] with the slots themselves (D-040, first guess 99) |

## 3. Prices

| Game | Pass | Robux |
| --- | --- | --- |
| Restaurant Tycoon 3 | Auto Money Collection / 2x Item Limits / Build Collisions / 3x Customer Luck / Precision Build / Sandbox Mode | 299 / 299 / 349 / 499 / 599 / 1,499 |
| War Tycoon | 2X Cash / Auto Collect | 299 / 249 |
| Elemental Powers Tycoon | x2 Money / Auto Collect / VIP | 349 / 149 / 299 |
| Super Mansion Tycoon 2 | Double Cash | 200 |
| All Roblox passes (2,722 stores, 4 Dec 2026) | median; most common prices | 199; 99, 199, 299, 149, 399 |

- **What a sale earns us:** Roblox keeps 30%; DevEx pays $3.80 per 1,000
  earned Robux. A 249 sale is 174 Robux (about $0.66), 149 is 104 (about
  $0.40), 99 is 69 (about $0.26). About 3.8% of players buy anything in an
  average game ([17-LAUNCH-AND-MOBILE.md](17-LAUNCH-AND-MOBILE.md)), so the
  passes earn little until the game has players; at launch their job is
  the "spend days" signal Roblox's Home ranking uses.
- **Prices change on their own:** regional pricing is on by default for
  every pass (a player in a cheaper economy may see down to 30% of our
  price), and price optimization can test prices. So the Shop never types
  a price in: each player's client asks Roblox (`GetProductInfoAsync`) and
  shows what their purchase window will show. The prices above are the
  defaults Andres sets on the Creator Hub.
- 249 and 149 sit inside the most common price points, under the big
  tycoons (our MVP is shorter than theirs). Easy to raise later.

## 4. How it works

**Server (`Systems/Passes`).** For each pass in `Config.Passes` the server
asks Roblox whether the player owns it (`UserOwnsGamePassAsync`, in pcall,
retried) when they join, every 60 seconds after, and a few times in the
seconds after any purchase window closes. The answer goes on the player as
an attribute (`Pass_DoubleCash = true`), which the client only reads. On a
live server a purchase reported this session
(`PromptGamePassPurchaseFinished`) is not proof on its own, because
exploiters have faked that event: the server asks Roblox at once and the
pass counts as soon as Roblox says the player owns it. Roblox's answer can
lag a purchase, so the checks 2, 6, 12, 20, 30 and 45 seconds after it pick
up a late yes. A cheater can also send that event hundreds of times a second:
each player has one run of those checks at a time (another window that closes
starts it over), and "bought" asks at once at most every 2 seconds. In Studio, whose test purchases Roblox's check never sees, the event
counts at once and until the player leaves. Studio also starts every
player with every pass switched off, whatever Roblox says (D-100): Roblox
says the team's own accounts own them all, and the playtest of 2026-12-27
ran at double cash because of it. Team Test servers count as live,
so a test purchase there doesn't count: switch the pass on with `/pass`. (Changed
2026-12-24 by the beta safety review, before the passes get real ids.) An
error never grants anything and never takes away what an earlier check gave.

- Trial-safe: during a free trial the ownership check says yes, and when
  it ends it says no, so the 60-second check turns 2x Cash off. Nothing a
  trial gives is saved.
- Purchases made in Roblox's own Shop menu (live since July 2026; it lists
  every pass by itself) are picked up by the same check.
- A pass id of 0 is a placeholder: nobody owns it, and its button says the Shop
  opens soon. Studio tests switch passes on with `/pass`.

**2x Cash.** `BoxOffice`'s pay step, the one place every ticket and snack
sale is paid (by hand or by staff), multiplies by 2 while the owner has the
pass. The floating payout shows the doubled amount with a 2x after it
("+$10 2x", a Legendary "+$150 (x15) 2x"), and the owner's cash ticket wears
a small red "2x" tag on its corner.

**Shop screen** ([05-UI.md](05-UI.md) section 7, the D-104 look of
[14-UI-STYLE.md](14-UI-STYLE.md)). The rail's Shop button
opens the Shop: one card per pass with its picture (the 2x Cash coin with a
red "2x" tag, the palette with a sparkle), its name, one line on what you
get and one button: the Robux price Roblox gives that player (green), "..."
while Roblox's purchase window is open, a gold card and "Owned" once the
server says so, grey "Soon" while the pass is not on Roblox yet. Tall cards side by side on a
PC, one row per pass on a phone held sideways, a line of small print under
them ("One-time buys, yours to keep. The whole game stays free to play.").
No [+] on the cash: there is no cash for sale. No pop-ups that sell:
the Shop opens only when the player taps it.

**Star Paint.** Four finishes join the Paint tab after the nine free ones:
Foil, Neon, Glass and Hologram (Roblox's Foil, Neon and Glass materials;
Hologram is see-through Neon), each with a sparkle. Two of them need more
than the material to show (Studio test of PR 61): Roblox draws Glass on a
solid part much like plain paint, so a placed item's painted parts turn 50%
see-through and a little glossy (Reflectance 0.2), like the catalog's own
glass doors; and Hologram's first material, Roblox's ForceField, all but
vanished in daylight (in Wine a post left only its bulbs in the air, and
even lifted to a light colour it stayed a faint ghost, re-check R2). So a
hologram is Neon at 50% see-through, in its colour at full brightness in its
own hue with white mixed in until it is at least 60% light
(`BuildPaint.lift`): Wine glows pink, Black a pale lilac, Sky Blue stays Sky
Blue. Neon stays solid and keeps its colour as it is. Build mode's previews
stay solid (their tint is a Highlight, which Roblox draws only on solid
parts), and laid floors are never see-through (under the paint layer is just
the bare slab): Glass only shines there and Hologram is solid light. The
numbers live on the finishes in `BuildCatalog` (`seeThrough`, `shine`,
`light`) and got their look in Studio. Without the pass they are dark with a lock
in place of the sparkle, and a tap opens Roblox's purchase window for Star
Paint (or says it is coming soon while the pass id is 0); they unlock the
moment the server says the pass is yours. The server only lets a player
with the pass put them on (painting, placing, floors upstairs: `paletteFor`
in `Systems/Build`, a refused paint says why), and paint already on a
cinema stays if the pass ever goes away. New finish ids bump the save to
v16 (D-030's rule: an older server refuses the save instead of dropping the
paint).

**Code map.**

| Where | What |
| --- | --- |
| `Config.Passes` | The passes: key, Roblox id (0 = not on Roblox yet), card words, picture, default price, cash multiplier |
| `Logic/PassState` | Who has which pass: the rules above, pure and unit tested |
| `Systems/Passes` | The server's checks; `Passes.has`, `Passes.cashMultiplier`, the `Pass_<key>` attributes |
| `Systems/BoxOffice` | 2x Cash on every sale (`boost`, sent to clients with each sale) |
| `Logic/ShopCards`, `Ui/ShopPanel` | The Shop's cards: states, layout, prices from Roblox, the purchase window |
| `Controllers/HudController` | The rail's Shop button, the red "2x" tag on the cash, `HudController.openShop(key)` |
| `BuildCatalog.finishes`, `Logic/BuildPaint`, `Systems/Build`, `Ui/PaintPalette` | Star Paint: finishes marked `pass = "StarPaint"`, the palette a player may use, the server's check, the locked chips |
| `/pass` (Studio only) | `/pass` lists the passes; `/pass DoubleCash on` or `off` switches one for a test (in Studio they all start off, D-100); `/pass DoubleCash` goes back to what Roblox says |

**After a purchase** the card keeps its "..." until the server says the
pass is yours: in Studio at once, on live servers when Roblox's ownership
check agrees. Roblox remembers a "doesn't own it" answer for about 10
seconds, so the server asks again 2, 6, 12, 20, 30 and 45 seconds after
the purchase window closes, then every minute: a buyer waits 12 seconds at
worst. A "Thanks! ... turns on in a moment." toast shows if it takes over
1.5 seconds, and after 50 the card stops waiting and says Roblox is still
confirming it (it turns on by itself, or on rejoin).

**Putting the passes on Roblox:** section 6.

## 5. Order

1. The ownership system, 2x Cash and the Shop screen, with placeholder
   ids (no decision needed: 2x Cash is in every option).
2. Star Paint or VIP, whichever Andres picks.
3. Studio test on a test store, with `/pass` to switch passes on.
4. After his yes: create the passes, paste the ids, put them on sale
   (section 6). Studio purchases are meant to be free test purchases, but
   in July 2026 a developer reported one that charged real Robux (Roblox
   refunded it and shipped a fix), so Studio tests switch passes on with
   `/pass` instead of buying.

## 6. Putting the passes on sale

**Created, not on sale yet.** Creating a pass and putting it on sale are
public steps with real money, so each waits for Andres's yes to that exact
step. He chose "Create both now, not on sale" (2026-12-25, 08:07 UTC), and
both were made from Studio at 08:34 UTC with the names, descriptions and
icons below. Until a pass is on sale the Shop's card says OFF SALE (SOON
while its id is 0).

### What goes on Roblox

| | 2x Cash | Star Paint |
| --- | --- | --- |
| Pass id | 2132961525 | 2133069019 |
| Icon (512 x 512) | [double_cash.png](../art/passes/png/double_cash.png) (asset 114354821087889, approved) | [star_paint.png](../art/passes/png/star_paint.png) (asset 92034584061034, approved) |
| Name | 2x Cash | Star Paint |
| Description | Every ticket and snack your cinema sells pays double, whether you serve it or your staff do, star guests too. Money earned while you're offline doubles as well. Goal rewards and prices stay the same. A one-time buy: yours to keep. | Paint your cinema in four Star finishes: shiny Foil, glowing Neon, clear Glass and see-through Hologram, in any of the 16 colors. Use them on walls, seats, signs and laid floors as often as you like. A one-time buy: yours to keep. |
| Category (Roblox's Shop; the API has none, set it on the Creator Hub) | Boosts | Cosmetics |
| Price | 249 Robux | 149 Robux |
| Regional pricing | On (Roblox's default) | On |
| Free trial | Off for now (section 1) | Off, always |

The descriptions are for players of 9 to 14 and their parents: what you
get, what stays the same, and that it is a one-time buy, not a
subscription. They use the game's own words (US spelling, as the Paint tab
does). The names are 7 and 10 characters and the descriptions about 230,
far inside Roblox's limits (50 and 1,000, from `GET
/game-passes/v1/metadata`).

### Way 1: Andres on the Creator Hub (about 10 minutes)

The game has to be published on Roblox first (it is: Team Test runs on it).

1. **Create** each pass: [create.roblox.com](https://create.roblox.com) >
   Creations > Creature Cinema Tycoon > Monetization > Passes > Create pass.
   Upload its icon, type its name and description, pick its category, then
   Create pass. A new pass is not for sale.
2. **Copy each pass id** (the pass's ... menu > Copy Asset ID, or the number
   in its page's address) and send both to the team.
3. **Put each on sale** when ready: open the pass > Sales, switch Item for
   Sale on, type its price, save. Leave free trials off.

### Way 2: Claude from Studio, with Open Cloud (how they were made)

Studio's assistant calls Roblox's game pass API (`POST
/game-passes/v1/universes/10781347774/game-passes`, multipart: `name`,
`description`, `imageFile`, `isForSale`), which answers with the new pass
id. It needs the game pass read and write permissions (Assistant Settings >
MCP Permissions; both were already allowed) and the PNGs in a folder on the
approved upload list (the ui-icons folder on Andres's computer). Creating
sent `isForSale = false` and no price. Putting a pass on sale is its own
call (`PATCH .../game-passes/{gamePassId}` with `isForSale = true` and
`price`), its own step on Andres's card.

### From ids to sales

1. PR 84 puts the ids in `Config.Passes` (`src/shared/Config.luau`).
   `PassState.problem` checks them when the server starts (whole numbers,
   not shared). Tests, then a Studio check: both cards OFF SALE (passed
   2026-12-25: docs/testing/PR-084-passes-ready-to-sell.md).
2. Andres merges PR 84 and publishes the update. Selling before that would
   take a buyer's Robux with nothing in the game to give them.
3. On his yes: each pass on sale at its price (Way 1 step 3, or the PATCH
   above), categories set on the Creator Hub if he wants them.
4. The first real purchase on the live game, by a tester whose account
   doesn't own the passes: the card shows "...", then "is yours!" within
   about 12 seconds. Not Andres's own account: Roblox already counts it as
   owning both (it said yes without a purchase in the Studio check), so his
   Shop shows "Owned".

### A third pass

Not at launch. Two passes are enough for a game with no players yet, and
we can't tell what sells until players come. If few players buy in the
first weeks, add **VIP at 99 Robux** as the cheap first buy: a gold VIP
tag over your head and a gold [VIP] in chat (section 1), about 3 hours of
work. Runner-up: **Night Shift**, offline earnings for 12 hours instead of
4, a convenience pass that fits the Vision, but it changes D-023's numbers.
[Release]

Sources: [Passes](https://create.roblox.com/docs/production/monetization/passes),
[Regional pricing](https://create.roblox.com/docs/production/monetization/regional-pricing),
[Pass free trials](https://devforum.roblox.com/t/introducing-pass-free-trials/4995943),
[trial event bug](https://devforum.roblox.com/t/activating-a-free-trial-does-not-fire-promptgamepasspurchasefinished/5037718),
[Studio purchase that charged Robux](https://devforum.roblox.com/t/roblox-playtest-gamepass-subtracted-real-robux/4753185),
[Roblox Shop](https://devforum.roblox.com/t/introducing-shop-a-personalized-in-game-storefront/4701505),
[RT3 shop](https://rt3.fandom.com/wiki/Shop),
[War Tycoon passes](https://www.game.guide/war-tycoon/shop),
[Elemental Powers Tycoon passes](https://www.sportskeeda.com/roblox-news/exploring-gamepasses-roblox-elemental-powers-tycoon),
[Super Mansion Tycoon 2 Double Cash](https://www.rolimons.com/gamepass/8030076),
[pass price data](https://rolearn.dev/guidance/roblox-gamepass-pricing-strategy-guide/).
