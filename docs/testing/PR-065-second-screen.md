# PR #65: Second screens that fit

| | |
| --- | --- |
| PR | [#65](https://github.com/aruizfin/cinetycoon/pull/65) |
| Follows | Claude's round 2 playtest (2026-12-24), finding 1: the screen is 40 studs wide and a tile 32, so a new screen needs 2 tiles side by side; a player's extra tiles often can't hold it, and the starter's side walls wall off a room built beside it |
| Code to test | `claude/project-thread-la0mjt` @ `c85ba06`: main `0b0de1d` plus the PR: 6 scripts (`BuildCatalog`, `Logic/BuildGrid`, `Logic/ScreenRoom` new, `Controllers/BuildLand`, `Controllers/BuildController`, `Controllers/BuildCamera`) |
| Decision | D-065, PROPOSED (docs/31-SECOND-SCREEN.md). No save change |
| Tested | Not yet: waiting for Studio to be handed over |
| Result | |
| Score | |
| Expected score | 6/10. It removes the worst wall a new player hits at minute 10 (a second screen that "doesn't fit" with no reason, then a room guests can't reach), which is the moment the game should open up. Held back because it fixes a problem rather than adding fun, and the signs only show once the first extra tile is bought |

## Plan

- **Code and save.** Copy the 6 scripts into Studio with a checked kit (each
  script by length and checksum), the new `ScreenRoom` ModuleScript under
  `ReplicatedStorage.Shared.Logic`. Point `PlayerData` at fresh test stores
  (`PlayerData_screen1`, `PlayerData_screen2`): a fresh store is a brand-new
  save, which gets the new starter. Never `PlayerData_v1`. Afterwards, put
  back the combined playtest build on an EMPTY test store, as found.
- **Cash and land.** Test saves need cash for land and screens: Studio's
  dev cash command on the test save only.
- **Probes** (client, read-only): the build status line, toasts, the tags'
  BillboardGuis (which wear `ScreenFits`), the ghost's cell and turn, the
  camera's focus, the plot's Unreachable attributes.

| # | Step | Pass when | Result |
| --- | --- | --- | --- |
| 1 | New save: look at the lobby; watch guests | A Doorway in each lobby side wall; guests come in at the front, both lines fold as before, every seat reached | |
| 2 | Build mode, land | No tag wears the sign (no single tile makes room yet) | |
| 3 | Buy (1,1), beside the lobby on the ticket booth's side | The tag of (1,2) wears FITS A SCREEN, readable; the other tags don't | |
| 4 | Buy (1,2); pick Cinema Screen while looking at the starter | The ghost goes to the plot's edge on those tiles, facing in, green; the camera glides there | |
| 5 | Place it; 3 Rows of 8 Seats facing it | No warning; guests walk through the side Doorway to the new seats and watch the new screen | |
| 6 | New save 2: buy (2,3), then (1,1) (no pair); pick Cinema Screen | Toast "No room for a screen yet. Buy a land tile marked FITS A SCREEN."; (1,2), (1,3), (3,3) and (2,4) wear the sign | |
| 7 | Wall up the side Doorway's way through, then take the wall away | The warning shows, then "Fixed! Guests can walk everywhere again." | |
| 8 | A screen that fits where you look | Picking it leaves the ghost there (no jump) | |
| 9 | Phone-sized window | The sign is readable and the tags still tap | |
| 10 | Output | No errors from our scripts | |
| 11 | Put the playtest build back | As found, on an empty test store, Edit mode | |
