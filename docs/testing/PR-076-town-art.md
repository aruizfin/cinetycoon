# PR #76: The town and the plaza look less like boxes (D-074)

| | |
| --- | --- |
| PR | [#76](https://github.com/aruizfin/cinetycoon/pull/76) |
| Follows | The 2026-12-24 MVP gap list, item 10: the island still looks like boxes in flat colours (PR #25 and PR #29 scored 6). Design: [docs/13-CITY-ISLAND-MAP.md](../13-CITY-ISLAND-MAP.md) section 11 |
| Code tested | Main `63403e9` + PR #75 (main `ec77908` from 00:53 UTC) + this PR: one game script, `Server.Systems.IslandGreybox` (main 50040 bytes, this PR 59976), copied in by the kit and checked byte for byte |
| Decision | D-074, DECIDED 2026-12-25 (Andres's card "Merge each one that passes" (PRs 74 to 77), 2026-12-25 00:19 UTC: each PR merges once its Studio test passes). No save change, no remote, no uploads |
| Tested | 2026-12-25 00:48 to 01:06 UTC, Claude in Andres's Studio over MCP, test store `PlayerData_town1`, one player |
| Result | **PASS.** 1,454 parts (main 1,344, budget 1,500), no errors, every billboard leg and water tank on a roof, hedges walk-through, guests and build mode as before. No fixes needed |
| Score | **6/10** (below) |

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
| 0 | Start check (Edit, read-only) | Edit, no Play; the handed-over build's listing (expected 128 scripts, 1319040090) | **Pass.** Handed over with PR #75 in (PR #74 failed its test): 128 scripts, 1255370059 on `PlayerData_playtest3`, the kit's "main + PR 75" row exactly |
| 1 | Test store | `PlayerData_town1` 0 keys; listing 3569861782 | **Pass.** 0 keys; PlayerData (PR #75's) switched to it, listing 2387273889 (the "main + PR 75" town1 row) |
| 2 | Play main's town: Output, parts, 7 views, cost at 3 views | The `[Greybox]` part count and the island cut line recorded; pictures taken | **Done.** `[Greybox] built the island in 0.08 s: 1344 parts`; cut line there. Town 608 parts, plaza 136; the statue is the real model (14 parts, 1 drawn). All 14 billboard legs stand 0.5 studs above their roof's cornice (an old flaw this PR fixes). Pictures `town-art/screens/studio-before-*.jpg` |
| 3 | Copy this PR in | IslandGreybox written (59976); listing 4148601770 | **Pass.** "Server.Systems.IslandGreybox: written 59976" (32 pieces, each checked); listing 2807987381 (the "main + PR 75 + PR 76" town1 row) |
| 4 | Play this PR's town: the same | At most 1,500 parts, no IslandGreybox errors, the cut line; billboard legs and water tanks on roofs; hedges not solid; windows read as windows in daylight, materials textured, roofs fit, nothing floats; the town and plaza cost at most a few thousand triangles and about 7 draw calls more than main's | **Pass.** `[Greybox] built the island in 0.09 s: 1454 parts` (+110), cut line there, no error or warning. Town 682 (+74), plaza 172 (+36). 32 billboard legs and water tanks, all on a Roof; 12 hedges, none solid. Town materials: 105 Brick, 11 Sandstone, 17 Limestone, 102 Glass parts; 6 tiled roofs (all clay tiles this roll). Pictures `town-art/screens/studio-after-*.jpg` |
| 5 | Guests and the plot | Guests come from the street into the starter cinema; build mode opens; a player walks through a hedge | **Pass.** 12 guests waiting in the starter cinema's line, more walking in from the street; Build opens the catalog over the plot and DONE closes it; the avatar walked straight through a hedge (MoveTo reached the far side) |
| 6 | End state | As the coordinator asks (this PR left in, or main put back), on the empty `PlayerData_playtest3`; Edit; never saved | **Done.** This PR left in (the coordinator's ask): 128 scripts, listing 1676083551 (391310414 with the store line as `PlayerData_v1`), `PlayerData_playtest3` 0 keys, Edit, the place never saved. `PlayerData_town1` holds the test's 1 key |

## Numbers

What the town and the plaza cost in a view: `tv.cost()` (the kit's
`probe/views-client.luau`) averages the scene's triangles and draw calls over
45 frames with the camera held, then again with the town and the plaza
hidden. Guests and the starter cinema's film change between runs, so only the
town-and-plaza share compares; Blender was rendering on the same laptop, so
frame times were not judged.

| View | Main: town and plaza | This PR: town and plaza | Difference |
| --- | --- | --- | --- |
| From the plot to the plaza (`back`) | 19,946 triangles, 17 draw calls | 27,420 triangles, 24 draw calls | +7,474 triangles, +7 draw calls |
| The plaza toward a street (`plaza`) | 6,794, 5 | 7,589, 15 | +795, +10 |
| A street's mouth (`mouth`) | 1,212, 4 | 1,376, 8 | +164, +4 |
| Down a street (`street`) | below zero both times: hiding the buildings uncovers more behind them | | not measurable this way |

Most of the extra triangles are the 12 new trees (balls and cylinders); the
new boxes add about 900. The whole view's draw calls stayed within a few
(444 to 460, 308 to 313, 248 to 237, 459 to 451).

## Findings

1. **It reads as a town now.** From every plot the buildings behind the lot
   have rows of windows instead of blank walls; from the plaza the ends of
   the first buildings have windows and the corner shops have a window and
   awning facing you. Brick, sandstone, limestone and clay tiles show their
   textures in daylight. The windows read as dark blue panes; the
   Reflectance gives only a faint sky gradient, not a mirror, which suits the
   cartoon look.
2. **Billboards stand on their roofs.** On main all 14 legs stood 0.5 studs
   above the cornice; now all 14 legs and 18 tanks touch a roof.
3. **This roll's dice gave 6 tiled roofs, all clay** (no shingles). Fine; a
   different seed would mix them.
4. **Budget:** 1,454 of 1,500 parts. PR #77 (14 films) adds at most 15 (5
   more billboards, minus any tank they replace): at most 1,469. Any later
   map addition must pay for itself.
5. **Still plain parts.** It looks like a tidy cartoon town, not Restaurant
   Tycoon 3's modelled city, and nothing in town moves.

## Score

**6/10.** From the plaza and from every plot the town now reads as
buildings: windows on the backs every plot faces and on the ends the plaza
sees, brick, sandstone and tiled roofs, corner shop fronts, a park plaza with
24 trees and hedges, and billboards standing on their roofs, for 1,454 parts
(main 1,344, budget 1,500) and at most about 7,500 triangles and 7 draw calls
more in a view. Held at 6 because it is still plain parts: a tidy cartoon
town, not a modelled city, and nothing in it moves. What would raise it:
modelled building kits and props from Blender ([Release]), and something alive
in town (cars, people) if the budget allows.
