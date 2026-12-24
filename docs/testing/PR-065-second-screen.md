# PR #65: Second screens that fit

| | |
| --- | --- |
| PR | [#65](https://github.com/aruizfin/cinetycoon/pull/65) |
| Follows | Claude's round 2 playtest (2026-12-24), finding 1: the screen is 40 studs wide and a tile 32, so a new screen needs 2 tiles side by side; a player's extra tiles often can't hold it, and the starter's side walls wall off a room built beside it |
| Code tested | `claude/project-thread-la0mjt` @ `362bd70`: main `5195b99` (PRs 62, 63 and 64 merged) plus the PR's 6 scripts (`BuildCatalog`, `Logic/BuildGrid`, `Logic/ScreenRoom` new, `Controllers/BuildLand`, `Controllers/BuildController`, `Controllers/BuildCamera`). Studio held it byte for byte: 123 scripts, listing hash 764763771 with `PlayerData_playtest3` |
| Decision | D-065, PROPOSED (docs/31-SECOND-SCREEN.md). No save change |
| Tested | 2026-12-24, 07:49 to 08:17 UTC, in Studio on Andres's laptop over MCP: fresh test stores `PlayerData_screen1` and `PlayerData_screen2`, Studio's window 1530 x 416 pixels. Re-check of the two fixes 09:08 to 09:17 UTC (below) |
| Result | **PASS**, all 11 steps, then the re-check of both fixes. Findings: after the jump, the street-side camera saw the screen edge-on, a thin line easy to miss (fixed: the camera turns to the screen's front, re-checked); the 5-tile note pointed at no tile (fixed, re-checked); on a window this short the land tags hide under the open catalog and the top bar while browsing (PR 66 lifts some; the rest is a follow-up) |
| Score | **6/10**. Every step passed in Studio on two fresh saves: the lobby's side doorways carried 49 guests to a second screen built beside the starter, FITS A SCREEN went up on exactly the tiles that make room (one, then four), the ghost jumped to a spot that fits and the camera followed, walled-in seats gave the warning and taking the wall away said "Fixed!", with no script errors. Two findings were fixed and passed a Studio re-check: the camera now turns to face the jumped screen (it first saw it edge-on, as a thin line), and one tile short the note says to buy the tile marked FITS A SCREEN. Held at 6 because it fixes a wall rather than adding fun, and on a window as short as a phone most land tags, signs included, still hide under the open catalog and the top bar while browsing |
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

## Re-check of the two fixes (2026-12-24, 09:08 to 09:17 UTC)

Studio at the start: main `614d9bd`'s code (5195b99 + PR 66 at `6005802`)
plus this PR at `362bd70`, on the empty `PlayerData_playtest3`: 124 scripts,
listing hash 806588010, as handed over. The kit
(`second-screen/studio-kit/alt/recheck-turn-and-note-on-66-c730bb8`) wrote
the 3 changed scripts (`BuildCamera`, `BuildController`, `Logic/BuildView`):
124 scripts, 837628866, which is this PR's head `9e9218c` with PR 66, byte
for byte (and the branch after merging main 614d9bd).

| # | Step | Pass when | Result |
| --- | --- | --- | --- |
| R1 | `PlayerData_screen2` (the step 6 save: 7 tiles, no second screen). Build mode from the street, pick Cinema Screen | The ghost jumps to where a screen fits and the camera turns to see its front | PASS. Ghost at x0 z8 turned 3, green, "Cinema Screen: $2,500". The camera glided and turned in 0.4 s: its view went from looking +Z (from the street) to looking -X, at the screen's face. The ghost reads as a green screen at a glance, in the upper middle of the view, where build mode always puts its focus (picture 09) |
| R2 | A fresh store, `PlayerData_screen3`: build mode, land tags | No sign with the 4 start tiles | PASS. 6 tags, none wears the sign |
| R3 | Buy (1,1) ($500); tap the Cinema Screen card ("6 tiles") | (1,2)'s tag wears FITS A SCREEN; the note says to buy the marked tile | PASS. Only (1,2)'s tag wears the sign. The tap says "Buy the land tile marked FITS A SCREEN to add Cinema Screen #2." (picture 10). On this short window that tag sat under the open catalog while browsing (finding 2) |
| R4 | Output; put the build back | No errors; the build on the empty `PlayerData_playtest3` | PASS. No script errors. Left on `PlayerData_playtest3` (0 keys): 124 scripts, 837628866, Edit mode, the place never saved |

Not played: the sign rule's other half (with 2 screens and 8 tiles, no sign
for a third screen that needs 10 tiles). It rests on `BuildGrid.canAdd` with
one tile more, which the unit tests cover.

## Findings

1. **The jumped screen was easy to miss** [MVP]. The build camera looks
   from the street, and a screen on a side room faces across the plot, so
   the camera saw it edge-on: a green line 2 studs thick along the plot's
   edge (pictures 03, 03b). The glide drew the eye there, PLACE turned
   green and the label floated over it, but this jump is the whole point of
   the PR. **Fixed after the test** (`3927172`): the camera
   also turns, the short way, to look at the screen's front
   (`BuildView.sideFacing`, `BuildView.turnTo`, `BuildCamera.lookAt`'s new
   `side`). A spot on the back tiles faces the street already, so it doesn't
   turn. Q and E turn back. 2 new tests. **Re-check PASS** (R1).
2. **Tags hide under the open catalog on a short window** [MVP, not this
   PR's code]. On 1530 x 416 pixels the catalog takes the bottom half and
   the top bar the top, and `BuildView.visibleTags` hides a tag it would
   cover, so while browsing no land tag (and so no sign) showed at the
   opening view. They show once the catalog folds down to place something.
   A phone in landscape is about as short. PR 66 (merged) lifts the tags
   under the open catalog over its edge: 2 of 6 on this window. The other 4
   hide under the top row's full-width keep-out band (to about y 112), which
   is this PR's follow-up to narrow to the top bar's own buttons.
3. **The 5-tile note doesn't point at the sign** [MVP polish]. With 5
   tiles, a tap on Cinema Screen says "Own 6 land tiles to add Cinema
   Screen #2 (you own 5)." while one tile's tag says FITS A SCREEN.
   **Fixed after the test** too (`601babd`): one tile short, with a tag wearing the
   sign, the note now says "Buy the land tile marked FITS A SCREEN to add
   Cinema Screen #2." And a sign now shows only when that one tile also
   meets the screen's land rule: before, with 8 tiles and 2 screens, a sign
   could promise a third screen that "Own 10 land tiles" then refused.
   **Re-check PASS** (R2, R3).
4. Seen, as built: a mouse that rests over the floor on its way to PLACE
   takes the ghost with it, as with any item (a quick move kept it). A
   wall outside a side Doorway doesn't wall off an open side room: guests
   walk round by the other Doorway or the street, so no warning is right.

## Pictures

In the project files, `second-screen/screens/` (never in the repo): 01
the starter's side doorways from above; 02 FITS A SCREEN on (1,2); 03 and
03b the ghost after the jump, edge-on (before the fix); 04 and 05 the
second screen's room full of guests, then its film; 06 the walled-in
warning; 07 "Fixed!"; 08 save 2's toast and three of the four signs (the
fourth was hidden by a nearer tag at that zoom); 09 the re-check: the camera
turned to the jumped screen's front; 10 the re-check: the 5-tile note points
at the sign. In 01 to 08 the tags are drawn in the world for the pictures
only: Roblox's capture leaves out tags drawn on top (so 10 shows none).
