# PR #75: Beta safety: no rollback on a quick rejoin, refunds when an update drops part of a save, passes confirmed by Roblox, dev commands hidden

| | |
| --- | --- |
| PR | [#75](https://github.com/aruizfin/cinetycoon/pull/75) |
| Follows | The beta safety review of 2026-12-24 (cheating, saves, phones) on main `63403e9`: its two clear bugs, then two of its findings the coordinator picked on 2026-12-24 23:31 UTC (D-076 and the pass check). A third pick, the store-line guard, comes in its own PR after this one |
| Code tested | `claude/project-thread-5xrzc4` (main `63403e9` + this PR): `Systems/PlayerData`, `Systems/DevCommands`, `Systems/Build`, `Systems/Land`, `Systems/Passes`, `Logic/BuildGrid`, `Logic/LandGrid`, `BuildCatalog` |
| Decision | D-076 (DECIDED on Andres's card of 2026-12-25 00:19 UTC, which also covers merging this PR once its Studio test passes): an update never takes part of a cinema without paying it back. No save change (still v16), no new remote |
| Tested | 2026-12-24, by Claude, in Lune with the real scripts and fake Roblox services (locally and in CI). Studio check: **pending**, waiting for Studio to be free (Andres may be playing) |
| Result | **PASS** in Lune. Studio: pending |
| Score | **4/10** (expected, before the Studio check). Players never see any of it when all goes well. It stops a rollback that hits players who rejoin fast while the DataStore is slow, stops an update from deleting part of a cinema with nothing back, stops a faked purchase message from granting 2x Cash, and stops testers asking why /cash does nothing. Must-haves for the beta, scored low for fun on purpose, like PR #7 |

## Checks

Checks 1 to 4 run the real `PlayerData` against a fake DataStore that takes
real time and can fail (`tests/PlayerData.spec.luau`, "coming back to the
same server"). Checks 5 and 6 run the real `DevCommands` with fake services
(`tests/DevCommands.spec.luau`). Checks 7 to 9 run the clean-up and refund
rules (`tests/UpdateRefund.spec.luau`). Checks 10 and 11 run the real
`Passes` with a fake `MarketplaceService` (`tests/Passes.spec.luau`).

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Back on the same server while the last visit's final save is retried after a failure: loads the newer save | PASS | On main's code: "expected 50, got 0", the rollback |
| 2 | Back on the same server while the last visit is still loading: the new visit keeps the lock | PASS | On main's code the late hand-back cleared the new visit's lock ("attempt to index nil with 'jobId'"), so another server could load the save too |
| 3 | Leaves again while waiting: nothing loaded, no lock left, no warning | PASS | New path; guards the wait |
| 4 | A second device joins before the first is removed: it waits, then loads the newer save | PASS | On main's code it loaded at once ("expected nil, got table") |
| 5 | Live server: every dev command does nothing for a player outside DevAccounts, and none is suggested in chat | PASS | On main's code all were suggested (AutocompleteVisible true) |
| 6 | Live server: a teammate's `/cash 500` works. Studio: anyone's works, and all are suggested | PASS | |
| 7 | Saved items left out on load are listed (off the plot, gone from the catalog, over a limit, past the item cap), junk is not, and a new or junk-only save still gets the starter cinema | PASS | 3 tests |
| 8 | What comes back: each item's price; a screen as if bought again after the ones kept (1 kept, 2 dropped: $500 + $900 on the test ladder, the same as selling it); starter gifts nothing; an item gone from the catalog its price in `retiredPrices`, or nothing; land tiles at the top of their price ladder; floor tiles at their level's price, each once | PASS | 8 tests |
| 9 | Every one of the 95 item ids shipped so far still has a price (in the catalog or in `retiredPrices`), and the list covers the whole catalog | PASS | No id was ever taken out (all 123 ids in the catalog's git history are still there) |
| 10 | Live server: a purchase counts at once when Roblox confirms it; a purchase message Roblox doesn't confirm (a faked one) gives nothing, even after every check; when Roblox's answer lags, the check 2 seconds later picks it up | PASS | On main's code the faked purchase gave 2x Cash ("expected false, got true", twice) |
| 11 | Studio: a test purchase counts at once. Any server: a purchase window closed without buying, and a placeholder pass (id 0), give nothing | PASS | |
| 12 | Whole suite and checks | PASS | 1,498 passed, 0 failed (main 1,468); `Compile.spec` (Studio's 200-locals limit) passes; StyLua, Selene (stand-in std), luau-lsp strict on both solvers clean |
| 13 | Studio, a fresh test store (never `PlayerData_v1`): load, `/cash 100`, typing "/" lists the dev commands, Stop, Play again: the save comes back with no warnings | PENDING | |
| 14 | Studio, the same store: a test save holding one item the catalog doesn't have and one item off the plot loads without them, pays their price back once (cash goes up by it, a toast says so), and a second Play pays nothing | PENDING | |
| 15 | Studio, the same store: a test save whose every item is unknown is not replaced by the starter cinema: the player is asked to come back later, and the save in the store is unchanged | PENDING | |

## Problems and rough edges

- The same-server rejoin can't be played in Studio: one Play is one server
  and one visit. The tests cover it, and Andres's real-phone hour checks it on
  a live server (leave, rejoin within 10 seconds).
- Hidden chat suggestions only show on a live server (Studio lists them on
  purpose): also on the real-phone checklist.
- A player whose last visit's final save is stuck for more than 30 seconds is
  now kicked ("Please rejoin in a minute") instead of silently loading older
  progress. It only happens when the DataStore is in trouble.
- Refunds use today's prices: saves don't record what was paid. A price
  change in the same update as the rule change pays the new price.
- The pass check can't be shown in Studio (Roblox's ownership check never
  sees Studio purchases, so Studio keeps the old rule). Team Test servers
  count as live, so a test purchase there doesn't count: use `/pass`.
- A cinema none of whose items fit keeps the player out until the update is
  fixed. That is on purpose (the save stays whole), and it can only happen
  when an update breaks every item at once.

## Score

**4/10** (expected). Invisible when all goes well; it closes the ways the
review found for a player to lose progress or get a paid pass for free,
before strangers play.
