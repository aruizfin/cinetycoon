# PR #79: Saves: live servers always use PlayerData_v1, whatever store the build is set to

| | |
| --- | --- |
| PR | [#79](https://github.com/aruizfin/cinetycoon/pull/79) |
| Follows | The beta safety review of 2026-12-24: the third finding the coordinator picked on 2026-12-24 23:31 UTC (the first two, D-076 refunds and the pass check, are in PR #75, merged). Not on Andres's card of 2026-12-25 00:19 UTC; Andres approved its Studio test and merge on its own card at 00:59 UTC ("Test and merge if it passes") |
| Code tested | `claude/project-thread-5xrzc4`: `Systems/PlayerData`. In Studio: main `d8729f2` (PRs #75, #76, #77) + PR #74 (passed its re-check, merging next) + this PR's `PlayerData` |
| Decision | None (a safety net, not a design change). No save change (still v16), no new remote |
| Tested | 2026-12-24, by Claude, in Lune with the real `PlayerData` and fake Roblox services (locally and in CI). Studio check 2026-12-25, about 01:38 to 01:40 UTC, by Claude in Andres's Studio (Play Solo, this PR's `PlayerData` copied in byte for byte, the fresh test store `PlayerData_guard1`, never `PlayerData_v1`) |
| Result | **PASS**: 8 of 8 checks, in Lune and in Studio, no fixes needed |
| Score | **3/10** (after the Studio check, same as expected). Players never see it. It turns the worst slip a publish can have, a build that went out with a Studio test store set, so that every player's cinema looks wiped, into one warning line in the Output. A must-have before the first public build, scored low for fun on purpose, like PR #7 and PR #75 |

## Checks

Checks 1 to 6 run the real `PlayerData` with a fake `DataStoreService` that
records which store each server opens (`tests/PlayerData.spec.luau`, "which
store a server saves to"). The test store in them is `PlayerData_playtest3`,
the one Studio is left on between tests.

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | A live server saves to `PlayerData_v1` even when the build is set to a test store, and warns so the team can see the mistake | PASS | On main's code it opened the test store (fails) |
| 2 | So does a private server a player owns (it is live) | PASS | On main's code it opened the test store (fails) |
| 3 | Studio saves to the test store it is set to, with no warning | PASS | |
| 4 | A Team Test server (a private server nobody owns; `RunService:IsStudio()` is false there) saves to the test store | PASS | Same rule as `Logic/Funnel`'s sends |
| 5 | A build set to `PlayerData_v1` saves there on every kind of server (Studio, Team Test, live, player-owned private), quietly | PASS | |
| 6 | The game reserves no servers, which would pass for Team Test | PASS | Fails if `ReserveServer` appears anywhere in `src` |
| 7 | Whole suite and checks | PASS | 1,504 passed, 0 failed on main `ec77908` (1,498), and 1,507 after main `d8729f2` came in (PRs #76, #77), 1,524 after main `41892a1` (PR #74); `Compile.spec` passes; StyLua, Selene (stand-in std), luau-lsp strict on both solvers clean |
| 8 | Studio, a fresh test store (never `PlayerData_v1`): the cinema loads, Output has no "[PlayerData] this build is set to the test store" line, and after Stop the save is in the test store (one key, lock released) | PASS | `PlayerData_guard1` was empty. Play: the starter cinema loaded with $0 (a new save); on the server `RunService:IsStudio()` was true; the Output had no warning or error at all, so no "this build is set to the test store" line. Stop: the test store held one save (v16, $0) with its lock released, and `PlayerData_playtest3` was still empty |

## Problems and rough edges

- A live server can't be played in Studio. The tests cover it, and the
  first live server can show it: its Output must have no "[PlayerData] this
  build is set to the test store" line. If one shows, the build went out with
  a test store set, the saves still went to `PlayerData_v1`, and the next
  build should set the line back.
- A reserved server would pass for Team Test and save to the test store. The
  game reserves none, and check 6 fails the day one is added, so the rule is
  looked at again first.
- Team Test with the store line on a test store now saves to that test store
  (before, it did the same: the line was the only rule). With the line on
  `PlayerData_v1`, Team Test saves there, as before.
- Studio kits keep working: they rewrite the one `local STORE_NAME = "..."`
  line, and the new `local LIVE_STORE_NAME = "PlayerData_v1"` line above it
  doesn't match that. `PlayerData`'s bytes change, so a kit that checks main's
  `PlayerData` needs the new main's numbers once this merges.
- After the test, Studio was left with this PR in (Andres's card): main
  `d8729f2` + PR #74 + this PR on the empty `PlayerData_playtest3` (129
  scripts, listing hash 2176796285; with the store line counted as
  `PlayerData_v1`, 1296447993), Edit mode, unsaved. `PlayerData_guard1`
  keeps one test save.

## Score

**3/10** (after the Studio check, same as expected). Invisible when all goes
well; it makes a wrong store line at publish harmless, before strangers play.
Studio still saves to its test store, quietly, with no fixes needed.
