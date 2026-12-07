# Layout slots: save cinema designs and switch between them

**DECIDED (D-040), 2026-12-07.** Andres's idea from his playtest. On the
decision card he picked **[Release]** ("After the MVP, merge plan PR 38"):
slots are built after the MVP playtest. Nothing here is built yet: this is
the plan, with first-guess numbers to tune then.

> "like a clash of clans ... you can build in a custom build mode your
> cinema and save it and work on it but the one you have working it keeps
> ... if you want a full refresh idea you can have like another slot ...
> there is also a robux idea for money as more slots ... but that the slots
> are not on the game playing" (Andres, 2026-12-07)

## 1. The idea in game terms

| Andres said | In the game |
| --- | --- |
| "the one you have working it keeps" | Your **cinema** (the layout guests visit) keeps running and earning, and you still edit it in build mode as today |
| "another slot ... for a full refresh idea" | **Layout slots** hold other designs of your cinema. Save your cinema into a slot, design a slot while your cinema runs, and **BUILD IT** to make a slot your cinema |
| "the slots are not on the game playing" | Only one cinema ever runs. A slot is a design: it earns nothing and costs nothing while it sits there |
| "more slots ... robux" | 3 slots free; a pass adds 5 more |

## 2. What this changes from earlier decisions

- **The Vision tags "layout templates and sharing layouts" [Post-release]**
  (section 4, after the build mode table). Your own layout slots are close
  to that line. D-040 moves *saving your own designs* to [Release]
  and keeps templates from other players and sharing at [Post-release].
- **The scope rule** (Vision section 4): nothing [Release] is built before
  every [MVP] row is done and a playtest says the loop is fun. Andres kept
  slots at [Release] (2026-12-07), so they wait for that playtest.
- **Store (an inventory)** is [Release] in
  [10-EASIER-BUILDING.md](10-EASIER-BUILDING.md),
  [09-BUILD-CATALOG.md](09-BUILD-CATALOG.md) and D-017 (PROPOSED). Slots
  need it (section 6), so the two travel together.
- **Monetization** (Vision section 8, PROPOSED): 2 to 3 convenience passes
  at launch. A layout pack would be one more convenience pass, at
  [Release]. It is not pay-to-win: slots never earn (section 6).
- **D-027 stays:** every layout has exactly 1 ticket booth, 1 snack bar and
  at least 1 screen, and the server checks every item again when a layout
  is built.

## 3. Honest take

**Good idea for builders, small for new players.** In Clash of Clans,
layouts matter because your base is attacked while you are away, so
players keep a war base and a farming base. A cinema has no attack to plan
for. The reasons to switch are creative: try a full redesign without
wrecking the cinema that pays you, keep a holiday look, or keep a show-off
build next to a money build. Those are real, but only for players who
already have hours in their cinema. The players who decide whether the
game gets popular are in their first hour, on a 2 x 2 plot with the
starter cinema, and won't open this.

**It saves less money than it sounds.** A full redesign is cheap today:
the showcase cinema (162 items, 4 screens) holds about $10,800 of items
besides its counters and screens, so selling all of it at half loses about
$5,400, under 3 minutes of income at the economy plan's $2,000 a minute at
2 hours (D-022). Moving an item is already free. What slots really save is
**time and a broken cinema**: rebuilding 162 items by hand probably takes
10 to 20 minutes (a guess), while guests walk into a half-built lobby.

**Robux: fair, but not a money maker.** A slot pack is fair because only
one cinema runs. Few players will buy it compared with 2x Cash or Auto
Collect. Build slots because builders want them; the pack is a cheap extra
once slots exist (about an hour of work).

**Expected score: 4/10 for slice L1 (store, save, switch), 5/10 with L2
(plan mode).** It deepens "Your cinema" (pillar 2) and adds nothing to the
60-second loop (pillar 1).

**What it is not:**

- Not a second running cinema. Two cinemas per player would double the
  guests and staff per server and break the 6-plot budget
  ([15-PERFORMANCE.md](15-PERFORMANCE.md)).
- Not a separate save file with its own cash. That is a second game (RT3
  and Grow a Garden do it, section 4), and a second economy breaks the
  pacing of D-022.
- Not free items. A layout only reuses what you own.

## 4. How other games do it

| Game | What a slot is | Free | Paid | Switching |
| --- | --- | --- | --- | --- |
| Clash of Clans | A layout of the buildings you own; one is your live base | 3 layouts for the home village, 3 for the builder base | War bases: 6 layouts, the last 3 bought with gems | Pick a layout. Copy one from a link or a clanmate; buildings that can't be placed go to an inventory ([GIGA guide](https://www.giga.de/tipp/clash-of-clans-layout-editor-finden-und-dorf-kopieren/)) |
| Restaurant Tycoon 3 | Save files: each a separate restaurant with its own progress | Up to 15 ([Deltia's Gaming](https://deltiasgaming.com/?p=235728)) | None found | From the main menu. Templates replace your current restaurant for cash that scales with its value ([Bloxodes](https://bloxodes.com/wiki/restaurant-tycoon-3/restaurant-templates)). A build inventory: store items instead of selling them; a wall you sell keeps its windows and doors in storage ([RT3 update history](https://rt3.fandom.com/wiki/Update_History)) |
| Restaurant Tycoon (an older game in the series) | Save slots | | "Extra Save Slots" pass: 2 more for 50 Robux ([Rolimons](https://www.rolimons.com/gamepass/3106310)) | |
| Grow a Garden | A second, separate garden; one runs at a time | 1 | 1 more garden for 399 Robux, or 25 billion of its in-game cash | Load it at the mailbox; 3-minute cooldown; the other garden pauses ([Beebom](https://beebom.com/grow-a-garden-save-slots-guide)) |

**What we take:** Clash of Clans' model (a layout arranges what you own,
switching is free once you own the pieces, leftovers go to storage), RT3's
Store, and a cheap pack like the older Restaurant Tycoon's.

**What we leave:** separate save files with their own cash, and RT3's
templates that wipe your build (we keep a backup instead).

## 5. What players get

| Thing | Slice, tag | How it works | Why |
| --- | --- | --- | --- |
| **Store** | L1 [Release] | Select something you built: the SELL confirm gets a second button, STORE, which puts it away at no cost. A catalog card shows "3 stored", and placing one of those is free. Selling from storage gives half back, like today. The ticket booth, the snack bar and your last screen can't be stored (D-027) | RT3 has it; rearranging stops costing money; BUILD IT needs it |
| **LAYOUTS panel** | L1 [Release] | A LAYOUTS button in build mode's top bar opens a row of cards: YOUR CINEMA (running), then slots 1 to 3 (4 to 8 with the pack). Each card: a floor plan picture (▲ ▼ for floors), a label, "96 seats · 4 screens · 162 items" and the value | One place for everything about layouts |
| **SAVE HERE** | L1 [Release] | Copies your cinema into a slot (SURE? if the slot holds a design) | The simplest backup: save before a big change |
| **BUILD IT** | L1 [Release] | Makes a slot your cinema. Before anything changes it shows the bill: "Build Layout 2? Buys 12 Cinema Sofas and 10 Walls: $1,950. 4 Rows of 6 go to storage." with CANCEL and BUILD $1,950. It reuses every item you own of the same kind, buys only what's missing at full price, and puts what's left into storage. Nothing is sold | Switching back and forth is free once you own both designs' pieces |
| **UNDO SWITCH** | L1 [Release] | Before every BUILD IT your cinema is kept in a hidden backup slot. For 2 minutes a toast offers UNDO SWITCH, and the backup card stays in the panel until the next switch | One tap can never lose a design |
| **Plan mode (EDIT)** | L2 [Release] | EDIT on a slot: your screen shows that design on your plot instead of your cinema. Your cinema, guests and staff fade out on your screen only and keep working; other players still see them. Build with every tool you have (lines, areas, rooms, copy, paint, swaps, undo) on the same rules, but nothing is paid: a meter says "Plan: $18,400 · You own $15,600 of it · BUILD IT: $2,800". Start a plan from your cinema or from empty (just the counters and one screen). DONE saves it | Andres's "design it while the one I have keeps working" |
| **More slots** | L3 [Release], with the other passes | A pass adds 5 slots (8 in all). Locked slots show a small Robux tag in the panel, never a pop-up | Fair: slots never earn |
| Share a layout with a code, plan on land you don't own yet, typed names, themed starter cinemas made from layouts | [Post-release] | | Each needs more: a shared store of codes, text filtering |

## 6. Rules that keep it fair

| Rule | Why |
| --- | --- |
| **Owned = in your cinema + in storage.** Every price and limit counts owned items: the screen prices (the 2nd costs $2,500, the 3rd $12,000, the 4th $40,000), the most you can have (4 screens, 4 projectors, 8 stairs) and the sell refund | Otherwise: store your 2nd screen, buy a "2nd" screen again for $2,500, place both, and your 3rd screen cost $2,500 instead of $12,000 |
| **A layout is positions and paint, not items.** Saving or editing a slot costs nothing; BUILD IT pays only for what you don't own | Clash of Clans' rule; nothing is given away |
| **Switching and storing never clean.** A seat keeps its trash when it moves and in storage; after a switch, as many seats have trash as before | Cleaning is part of the loop (D-028): a switch must not become a free "clean everything" button |
| **The plot's own things don't change.** Land, the floor tiles you bought (or unlocked, if the floors rework lands), upgrades, staff, the snack menu and cash belong to the plot, not to a layout | They are bought once and never sold |
| **Floors you lay belong to the layout** (only if the floors rework lands, D-044): a slot keeps them, and BUILD IT places an upper floor only together with the walls, pillars or stairs it rests on, or leaves both out | Nothing floats |
| **What no longer fits is left out and listed.** BUILD IT checks the slot against today's land, floors and rules first. The check never changes the slot itself | A slot saved before a rule change still opens; no player data is deleted |
| **30 seconds between switches** | A switch redraws up to 200 items at once; the wait stops spam from slowing the server for the other 5 cinemas |
| **No typed names in the first version.** A slot gets a number, a summary and a label from a list (Main, Party, Spooky, Winter, Test, Dream) | Typed text has to be filtered every time it is shown ([Roblox text filtering](https://create.roblox.com/docs/ui/text-filtering)); labels from a list need nothing |

**Example** (catalog prices, same counters and screens in both): your
cinema has 10 Rows of 6 ($300 each) and 40 Walls ($15 each). Layout 2 uses
6 Rows of 6, 12 Cinema Sofas ($150 each) and 50 Walls. BUILD IT costs 12 x
$150 + 10 x $15 = **$1,950**, and 4 Rows of 6 go to storage. Switching back
costs **$0**: you own everything, and the 12 sofas and 10 walls go to
storage.

## 7. Numbers (first guesses)

| | Value | Why |
| --- | --- | --- |
| Free slots | 3 | Like Clash of Clans' home village; enough for a backup and two ideas |
| Pack | +5 slots (8 in all), one pass, 99 Robux | Cheap and clear, like the older Restaurant Tycoon's 50 Robux for 2. Tune at Release with the other passes |
| Backup | 1 hidden slot, free | The cinema before the last switch |
| Items per layout | 200, the cinema cap | A slot is built as a cinema |
| Storage | No cap: one count per item kind | A few bytes per kind |
| Switch cooldown | 30 s | Section 6 |
| Save size | About 15 to 19 KB of JSON per 200-item layout (measured on a sample layout); 10 layouts (cinema, 8 slots, backup) about 190 KB at most | One key holds 4 MB; the game's storage quota is 500 MB + 1 MB per player who ever joined; autosaves stay far under the 4 MB a minute one key can take ([Roblox data store limits](https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits)). If saves ever pass about 500 KB, store slots as packed strings (about 6 times smaller) |

## 8. How it works (technical, Claude)

- **Save (the next free version when it is built).** Three new fields,
  empty after the migration:
  - `stored: { [itemId]: { count: number, trash: number } }`: items put
    away, and how many of their seats are still dirty;
  - `layouts: { [slot]: SavedLayout }`, slots 1 to 8, where `SavedLayout =
    { items: { LayoutEntry }, floors: {...}?, label: string?, savedAt:
    number }` (`floors` only if the floors rework lands);
  - `backup: SavedLayout?`.

  New rule in ProfileSchema's header: **a migration that changes layout
  entries must change every saved layout and the backup too** (as v3 to
  v4's carpet merge did for the cinema).
- **Same key, same lock.** Everything stays in the one record PlayerData
  writes with UpdateAsync under the session lock, so cash, cinema, storage
  and slots always save together and a BUILD IT can never half-save. No
  second DataStore key.
- **BUILD IT on the server** (the rules pure in a new `Logic/LayoutSlots`,
  unit tested; `Logic/Slots` already exists and is the plot and seat
  helper, so the new module needs the longer name; a new `Systems/Layouts`
  does the rest):
  1. Clean the slot's items with `BuildGrid.sanitize` against today's land,
     floors, kept-clear cells and the 200 cap (the check every save gets
     on load), then `BuildGrid.ensureRequired`. List what was left out.
  2. Count owned items (cinema + storage) per kind. Price what's missing at
     full price, counting owned items for screen prices and limits; check
     the land the screens need.
  3. Spend the cash once (`Cash.trySpend`, reason `layout:build`), or
     answer TooExpensive with the amount.
  4. Pair items: an item that stays exactly where it was keeps its placed
     id; then items of the same kind move, keeping their ids, so a seat's
     trash and ticket holders go with it, as a move does today; then
     storage; then new ids for what was bought (ids are never reused).
  5. Keep the old cinema as `backup`, set `profile.layout` and
     `profile.stored`, then `Build.refresh(player)`: the same redraw the
     `/showcase` dev command already does for a 162-item cinema. Shows
     gets a small call that puts back trash on new seats when fewer dirty
     seats were paired than before, so the trash count stays the same.
- **Plan mode (L2).** The server keeps which slot each player is editing.
  While one is open, the 7 build requests (place, move, sell, paint, place
  many, swap, undo) go through the same checks, aimed at the slot instead
  of the cinema: no cash moves, nothing is drawn for other players, and
  the answer carries what changed, so the owner's client draws the plan
  itself (slice 2's real-item models, without their tags so no film or
  projector starts, but with hitboxes so taps select them). Build mode
  reads the plan's folder instead of the cinema's. The client hides its
  own cinema, guests, staff, trash and beams with
  `LocalTransparencyModifier`, as floors already hide the levels above.
  Buying land or floor tiles is off in plan mode (they are real
  purchases). Plan undo is its own list, with no money and no 2-minute
  limit.
- **Remotes** (all rate limited; the server works out every price):
  `RequestStore(placedId)`, `RequestLayoutSave(slot, label)`,
  `RequestLayoutBuild(slot)`, `RequestLayoutUndoSwitch()`,
  `RequestPlanOpen(slot, fromCinema)`, `RequestPlanClose()`. Storage
  counts and slot summaries reach the owner as attributes or one
  owner-only RemoteEvent.
- **The pass (L3).** `MarketplaceService:UserOwnsGamePassAsync` on join
  (in pcall, with retries); `PromptGamePassPurchaseFinished` unlocks the
  slots at once. If the check fails or the pass is gone, slots 4 to 8 stay
  saved and show locked: they are never deleted.
- **UI.** In the Marquee Night style
  ([14-UI-STYLE.md](14-UI-STYLE.md)); where LAYOUTS sits is agreed with
  the menus rework (D-041) when it is built. Floor plan pictures are
  frames drawn from each item's cells, one floor at a time (cheap on
  phones), not a 3D picture. Cards scroll sideways; every tap target is at
  least 44 px (D-020).
- **Code size.** BuildController is close to Luau's 200-locals limit
  (`tests/Compile.spec.luau` guards it), so the panel goes in a new
  `Ui/LayoutsPanel`, plan drawing in a new `Controllers/PlanView`, and the
  hooks in tables.
- **Tests (Lune).** The migration; owned counting (the screen trick in
  section 6 must fail); the bill for a switch; pairing ids; trash kept
  through a switch and storage; sanitize on old slots; a lost pass keeps
  the slots.

## 9. Slices, time and risks

Times use this project's pace: floors slices F1 to F4 took about 5.5 hours
of code and a 2-hour Studio test. Calendar days include the Studio test,
fixes and Andres's review.

| Slice | Tag | What | Claude's work | Studio test | Calendar |
| --- | --- | --- | --- | --- | --- |
| **L1** Store, save and switch | [Release] | The first 5 rows of section 5, the save fields, tests | 6 to 9 h | about 2 h | about 2 days |
| **L2** Plan mode | [Release] | Design a slot while your cinema runs | 8 to 12 h | 2 to 3 h | about 2 days |
| **L3** More slots for Robux | [Release], with the other passes | The pass and locked slots | 1 to 2 h | 30 min (Studio fakes the purchase) | half a day, once Andres makes the pass on the Creator Dashboard |
| L4 Sharing, dream mode, typed names, starter styles | [Post-release] | | 2 to 3 days | | |

**L1 to L3 together: about 4 to 5 days, in 3 PRs.**

Risks:

- Storage changes how prices and limits count (owned, not placed). Many
  build rules read those counts; tests and the Studio test check the
  screen prices.
- Plan mode touches all 7 build request handlers in `Build.luau` and
  build mode's biggest file. Build mode gets a full re-test after L2.
- Other threads are changing the same files now: the catalog's new items
  and save v7 (D-043), the floors rework (D-044) and the menus (D-041).
  Slots start after those land.
- Saves: every Studio test runs on a separate test store, never on
  Andres's save (as the floors test did).

## 10. Studio test (when built)

**L1:**

1. Save the starter cinema into slot 1.
2. Build something different and save it into slot 2.
3. BUILD IT slot 1: the bill lists only missing items, the cash drops by
   exactly that, and the leftovers show as stored on the cards.
4. BUILD IT slot 2 again: $0. Shows keep running, and the trash count is
   the same before and after.
5. Store a dirty seat and place it back: its trash comes back.
6. Store screen 2: the screen card still asks $12,000.
7. UNDO SWITCH.
8. Leave and rejoin: cinema, storage and slots are all there.
9. Server frame time during a BUILD IT of the showcase cinema.
10. Phone and 2 players (Andres).

**L2:** edit a slot while the staff sell tickets; a second player still
sees the real cinema; every tool works in plan mode; DONE, leave, rejoin,
and the plan is there; BUILD IT from it.

## 11. Decision

DECISION (D-040, DECIDED 2026-12-07 on Andres's card): Layout slots are [Release]: 3 free slots and 5
more in one Robux pass. A slot saves a design, never a second running
cinema. BUILD IT reuses the items you own, buys only what's missing and
puts the leftovers in a Store (RT3's inventory, which comes with it); plan
mode (slice L2) lets you design a slot while your cinema runs. Sharing
layouts stays [Post-release].
