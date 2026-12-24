# PR #65: Second screens that fit

| | |
| --- | --- |
| PR | [#65](https://github.com/aruizfin/cinetycoon/pull/65) |
| Follows | Claude's round 2 playtest (2026-12-24), finding 1: the screen is 40 studs wide and a tile 32, so a new screen needs 2 tiles side by side; a player's extra tiles often can't hold it, and the starter's side walls wall off a room built beside it |
| Code tested | `claude/project-thread-la0mjt` @ `362bd70`: main `5195b99` (PRs 62, 63 and 64 merged) plus the PR's 6 scripts (`BuildCatalog`, `Logic/BuildGrid`, `Logic/ScreenRoom` new, `Controllers/BuildLand`, `Controllers/BuildController`, `Controllers/BuildCamera`). Studio held it byte for byte: 123 scripts, listing hash 764763771 with `PlayerData_playtest3` |
| Decision | D-065, PROPOSED (docs/31-SECOND-SCREEN.md). No save change |
| Tested | 2026-12-24, 07:49 to 08:17 UTC, in Studio on Andres's laptop over MCP: fresh test stores `PlayerData_screen1` and `PlayerData_screen2`, Studio's window 1530 x 416 pixels |
| Result | **PASS**, all 11 steps. Two findings: after the jump, the street-side camera saw the screen edge-on, a thin line easy to miss (fixed after the test: the camera turns to the screen's front; Studio re-check pending); on a window this short the land tags hide under the open catalog while browsing (not this PR's code) |
| Score | **6/10**. Every step passed in Studio on two fresh saves: the lobby's side doorways carried 49 guests to a second screen built beside the starter, FITS A SCREEN went up on exactly the tiles that make room (one, then four), the ghost jumped to a spot that fits and the camera followed, walled-in seats gave the warning and taking the wall away said "Fixed!", with no script errors. Held at 6 because it fixes a wall rather than adding fun, the camera first showed the jumped screen edge-on as a thin line (fixed after the test, re-check pending), and on a short window the tags and their signs hide under the open catalog while browsing |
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
| 1 | New save: look at the lobby; watch guests | A Doorway in each lobby side wall; guests come in at the front, both lines fold as before, every seat reached | PASS. Doorways at x16 z4 (turn 3) and x47 z4 (turn 1), both gifts; guests came in at the front, both lines worked, no unreachable seat, line or exit (picture 01) |
| 2 | Build mode, land | No tag wears the sign (no single tile makes room yet) | PASS. 6 tags, no sign |
| 3 | Buy (1,1), beside the lobby on the ticket booth's side | The tag of (1,2) wears FITS A SCREEN, readable; the other tags don't | PASS. Only (1,2)'s tag: 123 x 68 px, the words 95 x 15 px in their 95 x 22 label (picture 02). With 5 tiles the screen card says "6 tiles", and a tap says "Own 6 land tiles to add Cinema Screen #2 (you own 5)." without pointing at the sign (finding 3) |
| 4 | Buy (1,2); pick Cinema Screen while looking at the starter | The ghost goes to the plot's edge on those tiles, facing in, green; the camera glides there | PASS, with finding 1. Ghost at x0 z0 turned 3 (facing into the side room), green, "Cinema Screen: $2,500"; the camera glided there in 0.4 s. From the street side the screen is edge-on: a thin green line along the plot's edge (pictures 03, 03b) |
| 5 | Place it; 3 Rows of 8 Seats facing it | No warning; guests walk through the side Doorway to the new seats and watch the new screen | PASS. Rows at x3, x6, x9; no warning. In about 2 minutes 49 guests walked through the side Doorway, up to 17 in the room at once, seated, while the new screen played Popcorn Planet 3 (pictures 04, 05) |
| 6 | New save 2: buy (2,3), then (1,1) (no pair); pick Cinema Screen | Toast "No room for a screen yet. Buy a land tile marked FITS A SCREEN."; (1,2), (1,3), (3,3) and (2,4) wear the sign | PASS. That toast; the ghost stayed red in the middle; signs on exactly those 4 tiles, not on (4,1) or (4,2) (picture 08). Then a click on (1,2)'s tag and BUY bought it: every sign went, and Cinema Screen jumped to x0 z12 with the camera following |
| 7 | Wall up the side Doorway's way through, then take the wall away | The warning shows, then "Fixed! Guests can walk everywhere again." | PASS, set up differently. A wall outside the Doorway didn't cut the open side room off (guests went round by the other Doorway; no warning, which is right), so 2 walls closed the aisle behind the first row: "Guests can't reach 8 seats", then selling one gave the green "Fixed! Guests can walk everywhere again." (pictures 06, 07) |
| 8 | A screen that fits where you look | Picking it leaves the ghost there (no jump) | PASS. Looking at the side room, the ghost appeared where you look; the camera didn't move |
| 9 | Phone-sized window | The sign is readable and the tags still tap | PARTLY. The window was as short as a phone in landscape (416 px), with a mouse. Browsing, no tag showed at the opening view: all six sat under the top bar or the open catalog (finding 2). With the catalog down (placing), tags and signs show and read clearly, and a sign tag's click asked BUY and bought the tile. A real phone stays with Andres |
| 10 | Output | No errors from our scripts | PASS. Only Studio's own notes and one error from my probe script |
| 11 | Put the playtest build back | As found, on an empty test store, Edit mode | PASS. Left on purpose with PR 65 in it (coordinator's ask): main `5195b99` + PR 65 on the empty `PlayerData_playtest3`, 123 scripts, listing hash 764763771, Edit mode, the place never saved |

## Findings

1. **The jumped screen was easy to miss** [MVP]. The build camera looks
   from the street, and a screen on a side room faces across the plot, so
   the camera saw it edge-on: a green line 2 studs thick along the plot's
   edge (pictures 03, 03b). The glide drew the eye there, PLACE turned
   green and the label floated over it, but this jump is the whole point of
   the PR. **Fixed after the test** (commit after `362bd70`): the camera
   also turns, the short way, to look at the screen's front
   (`BuildView.sideFacing`, `BuildView.turnTo`, `BuildCamera.lookAt`'s new
   `side`). A spot on the back tiles faces the street already, so it doesn't
   turn. Q and E turn back. 2 new tests. **Studio re-check pending.**
2. **Tags hide under the open catalog on a short window** [MVP, not this
   PR's code]. On 1530 x 416 pixels the catalog takes the bottom half and
   the top bar the top, and `BuildView.visibleTags` hides a tag it would
   cover, so while browsing no land tag (and so no sign) showed at the
   opening view. They show once the catalog folds down to place something.
   A phone in landscape is about as short. The small-annoyances PR (66) is
   checking whether its land tag lift helps.
3. **The 5-tile note doesn't point at the sign** [MVP polish]. With 5
   tiles, a tap on Cinema Screen says "Own 6 land tiles to add Cinema
   Screen #2 (you own 5)." while one tile's tag says FITS A SCREEN.
   **Fixed after the test** too: one tile short, with a tag wearing the
   sign, the note now says "Buy the land tile marked FITS A SCREEN to add
   Cinema Screen #2." And a sign now shows only when that one tile also
   meets the screen's land rule: before, with 8 tiles and 2 screens, a sign
   could promise a third screen that "Own 10 land tiles" then refused.
   **Studio re-check pending** (a fresh store, buy (1,1), pick the screen).
4. Seen, as built: a mouse that rests over the floor on its way to PLACE
   takes the ghost with it, as with any item (a quick move kept it). A
   wall outside a side Doorway doesn't wall off an open side room: guests
   walk round by the other Doorway or the street, so no warning is right.

## Pictures

In the project files, `second-screen/screens/` (never in the repo): 01
the starter's side doorways from above; 02 FITS A SCREEN on (1,2); 03 and
03b the ghost after the jump, edge-on; 04 and 05 the second screen's room
full of guests, then its film; 06 the walled-in warning; 07 "Fixed!"; 08
save 2's toast and three of the four signs (the fourth was hidden by a
nearer tag at that zoom). The tags are drawn in the world for these
pictures only: Roblox's capture leaves out tags drawn on top.
