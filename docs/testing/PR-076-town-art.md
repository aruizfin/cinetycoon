# PR #76: The town and the plaza look less like boxes (D-074)

| | |
| --- | --- |
| PR | [#76](https://github.com/aruizfin/cinetycoon/pull/76) |
| Follows | The 2026-12-24 MVP gap list, item 10: the island still looks like boxes in flat colours (PR #25 and PR #29 scored 6). Design: [docs/13-CITY-ISLAND-MAP.md](../13-CITY-ISLAND-MAP.md) section 11 |
| Code tested | `claude/project-thread-1yx0u3` (main `63403e9` + this PR): one game script, `Server.Systems.IslandGreybox` (main 50040 bytes, this PR 59976) |
| Decision | D-074, DECIDED 2026-12-25 (Andres's card "Merge each one that passes" (PRs 74 to 77), 2026-12-25 00:19 UTC: each PR merges once its Studio test passes). No save change, no remote, no uploads |
| Tested | **Pending.** Waits for the coordinator's hand-over (Andres may be playing in Studio) |
| Result | Pending |
| Score | After the Studio test |

## Before Studio: what was checked offline

- **Local checks:** StyLua, Selene (stand-in std: 0 errors, 0 warnings),
  luau-lsp strict with the old and the new solver (no errors), `lune run
  tests/run`: 1,468 passed (Compile.spec compiles the changed file).
- **Pictures:** `tools/island-render` built the island from main's code and
  from this PR's in Lune and drew 7 views (the spawn, from the plot to the
  plaza, the plaza, a street's mouth, down a street, above the plot, above the
  ring road). Lune's dice aren't Roblox's, so storeys and colours differ from
  the game; the shapes, materials and layout are the code's.
- **Parts, plots included, the statue's model not** (60 sets of dice):
  main 1,347 on average (1,332 to 1,367), this PR 1,457 (1,437 to 1,479).
  With the statue's about 14, Studio should print about 1,470 (budget 1,500).

## Plan

Kit: `town-art/studio-kit/` in the project files (README there): the copy is
checked against main's text before it writes and against this PR's after, by
length and checksum, and was dry-run byte for byte both ways in Lune. Test
store `PlayerData_town1` (empty first), never `PlayerData_v1`; the place is
never saved. Each version needs its own Play, because the island is built
when the server starts.

| # | Step | Pass when | Result |
| --- | --- | --- | --- |
| 0 | Start check (Edit, read-only) | Edit, no Play; the handed-over build's listing (expected 128 scripts, 1319040090) | Pending |
| 1 | Test store | `PlayerData_town1` 0 keys; listing 3569861782 | Pending |
| 2 | Play main's town: Output, parts, 7 views, cost at 3 views | The `[Greybox]` part count and the island cut line recorded; pictures taken | Pending |
| 3 | Copy this PR in | IslandGreybox written (59976); listing 4148601770 | Pending |
| 4 | Play this PR's town: the same | At most 1,500 parts, no IslandGreybox errors, the cut line; billboard legs and water tanks on roofs; hedges not solid; windows read as windows in daylight, materials textured, roofs fit, nothing floats; the town and plaza cost at most a few thousand triangles and about 7 draw calls more than main's | Pending |
| 5 | Guests and the plot | Guests come from the street into the starter cinema; build mode opens; a player walks through a hedge | Pending |
| 6 | End state | As the coordinator asks (this PR left in, or main put back), on the empty `PlayerData_playtest3`; Edit; never saved | Pending |

## Findings

Pending.

## Score

After the Studio test.
