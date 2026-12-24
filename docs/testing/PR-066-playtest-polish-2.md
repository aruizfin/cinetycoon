# PR #66: Playtest polish round 2 (calmer line-full notice, goal 2 wording, staff tags off the screens, line spacing, glow, guide camera, land tags)

| | |
| --- | --- |
| PR | [#66](https://github.com/aruizfin/cinetycoon/pull/66) |
| Follows | Findings 2, 4, 5 and 6 of Claude's new-player playtest of 2026-12-24 (`/mnt/project-files/playtest-2026-12-24/REPORT.md`) |
| Decision | None. No save change, no new remote |
| Code tested | `claude/project-thread-lu5u5m`: first `c730bb8` (the PR with main `105972e` merged in), then the fix found in the test, `6005802` (2 scripts). Copied onto the build Studio held at the handover: main `5195b99` + PR 65 (code of `362bd70`) |
| Approval | The coordinator's handover (2026-12-24 08:18 UTC: test on `PlayerData_polish2`, never save the place, leave PR 66 in the build on the empty `PlayerData_playtest3` if it passes). Andres's card "Test and merge all six" (08:57 UTC) then covered the merge of PR 66 once it passes |
| Tested | 2026-12-24 08:20 to 09:08 UTC, by Claude, solo, two Plays, on the new test store `PlayerData_polish2` (never `PlayerData_v1`). A real phone and 2 players are Andres's |
| Result | **Pass after one fix.** Every finding is fixed as planned. The test found one flaw in the staff tags (from beside a screen, every tag in front of it hid); fixed in `6005802` and re-checked in the second Play |
| Score | **6/10**: five small "this looks broken" moments of a new player's first hour are gone (a nagging notice, a goal that read like a bug, tags over the film title, guests inside each other, a Legendary that bleached its neighbours), and the guide now shows you your screen; none of it adds fun of its own |
| Expected score | 6/10 (from the PR, before the test) |
| Why not 7 | Same reason as round 1 (PR 56): players notice a new thing to do far more than a missing irritation. Two small leftovers below (a tag can blink once up close; on a very short window the top row still hides most land tags) |

How it was checked:

- **Code and saves.** Exact-text patches that check each script's starting
  text (main's, or main's with PR 65 or PR 63 where they also change it:
  BuildController with 63 and 65; BuildLand, BuildCatalog and BuildGrid with
  65) and the result's length and checksum, plus the new `Logic/TagCover`.
  The whole script listing was checked before and after against git's merge
  of that build with this PR. Every step ran on `PlayerData_polish2`.
- **Driving it.** Real prompts at the counters (`InputHoldBegin` with the
  prompt on screen), dev commands typed in chat (`/tutorial`, `/guests 20`,
  `/guests 15`, `/staff 1`, `/legendary`), the camera held where a step
  needs it.
- **Probes** (Studio kit, `/mnt/project-files/playtest-polish-2/studio-kit/`):
  `pp-client.luau` (Play 1) logs every `Announce` with its topic and time,
  the camera's heading against your screen as each guide step starts and
  1.2 s later, staff tags showing and hiding, guests closer than 2 studs by
  the booth, the land tags and their keep-out boxes, and sets the
  Legendary's lights to the old or new values for A/B pictures.
  `pp-client-play2.luau` (Play 2) adds a check that shares no code with
  `TagCover`: a ray from the camera through each tag's middle, which says
  whether a screen's picture is behind it.

## Steps

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Copy and listing | Each script "written" from its base; listing equals git's merge | **Pass.** At the handover Studio held 123 scripts, listing hash 764763771 on the empty `PlayerData_playtest3`, exactly as the coordinator said (no kit leftovers, Edit mode, not playing). All 14 patches "written" from their bases, `Logic/TagCover` new; `PlayerData_polish2` empty; 124 scripts, 4014110427 = git's merge. The fix `6005802` later went in as 2 patches from `c730bb8`'s text: 124 scripts, 1475824465 = git's merge |
| 2 | Guide on the new save: sell a ticket, then serve a snack from the playtest's view (over the snack bar, toward the wall) | As step 3 starts the camera turns toward your screen within 0.8 s: more than 45 degrees off as it begins, under 10 degrees 1.2 s later; you can still turn it | **Pass.** "guide STEP 3 OF 5: camera gap 162 deg as it began, 0 deg 1.2 s later" (pictures 01, 02). A first try from the worker's side of the snack bar was only 15 degrees off, so the camera rightly stayed put; the passing run stood on the guests' side facing the back wall, as in the playtest |
| 3 | Goal 2 | The chip reads "Reach 16 seats" | **Pass.** Goal 2 `seats16`: "Reach 16 seats", bar "12/16 seats", +$75 (picture 03). 12 rather than 13 because this save skipped the guide before its build step |
| 4 | Ticket line full, guests walk away (`/guests 20`, then `/guests 15` later) | Two notices at most, the second at least 4 minutes after the first | **Pass.** With the line kept full, the notice came at 17.7 s and at 262.6 s, then never again in about 19 minutes of a full line (the old code repeated it about every 2 minutes); `/guests 20` at 1205.9 s brought none |
| 5 | `/staff 1`, then `/guests 15` | Nothing in the minute after the hire; then the new advice once | **Pass.** Hire at 1351.7 s: quiet. At 1420.1 s (68 s after) the new advice "Your line is full, so guests walk away. Train your Cashier to sell faster."; `/guests 15` at 1432.1 s: none |
| 6 | A full ticket line from above; guests by the booth for 90 s | Rows 4 studs apart; no two standing guests closer than 2 studs; guest widths recorded | **Pass.** Rows at about 0, 4, 8 and 12 studs from the booth; nearest neighbours 2.9 to 3.4 studs, the closest pair 2.36 studs (same row, at the fold). Over 90 s (427 samples): 0 standing pairs under 2 studs, 1 walking pair at 1.71. Guest widths 4.17 to 4.54 studs with arms (the plan assumed 3.3 to 4.0). Pictures 04, 05 (32 guests from repeated `/guests`: the 4th row reaches the NOW SHOWING sign, but a real line holds 12, 2 rows) |
| 7 | Build mode's land tags, the catalog open | Tags just under the catalog's top edge rise over it; the reason screen 19a showed none is found | **Pass for the drawer, with a note.** Studio's window here is 416 pixels tall, so the open catalog covers the bottom half (top at 208). Of 6 tags, the 2 just under its edge rose 2.21 studs to sit just above it (y 192) instead of hiding. The other 4 hid under the top row (Undo, turn, Done, the cash pill), whose keep-out band runs the full width down to about y 112; that's the short window, not the drawer (picture 06). Screen 19a's missing tags: the tags were there; Studio's screen capture leaves out billboards drawn on top of everything, which land tags are (the probe redraws them for a picture) |
| 8 | The Cleaner in front of a screen, the camera putting its tag on the picture, then aside | Hidden on the picture; shown when clear; no flicker | **Pass after a fix.** Play 1: the tag hid over the picture and the title stayed readable (picture 08), but from a camera beside the screen, with 2 of the picture's corners 3.4 and 3.8 studs behind it, every staff tag in front of that screen hid, even ones nowhere near the picture: the picture counted as the whole view. Fixed in `6005802` (below). Play 2, same views: beside the screen (corners 33.7, -2.8, -3.0 and 33.5 studs ahead) all 3 tags showed and the ray check found all 3 clear (picture 07); beside the screen with the Cleaner in front of the part in view (corners 35.5, -0.3, -0.3, 35.5) its tag hid, and the ray met the picture 31 studs out, behind the tag at 7. Straight on: hidden on the picture; 8 studs aside still on it (a 40-stud picture seen from 16 studs: the ray agreed); 30 studs aside shown and clear. One blink, see below |
| 9 | The Legendary seated among guests, old and new light values | With the new values the guests beside it keep their colours; the glow still reads | **Pass.** The Pellicano seated mid-row with 9 guests within 8 studs: with the old values (spot 16 bright, 18 studs; rim 10 studs) the guests beside it go white (pictures 09, 10); with the new (8 bright, 22 studs; rim 6) they keep their colours and the Pellicano still glows (picture 11; the film ended between 10 and 11, so the front row is standing up, but the Pellicano's seat and its neighbours are the same). The plan's 10 and 6 studs in front put the camera among the front row's heads, so the pictures are from 9 studs in front and 9 up |
| 10 | Output | No errors from the PR's scripts | **Pass.** Both Plays: no errors or warnings from the game's scripts on the client or the server; the only lines were Studio Assistant's "execute_luau changed camera type" |
| 11 | End | `PlayerData_playtest3` empty; listing as computed | **Done.** `PlayerData_playtest3` empty before the switch; "kept: 1 new scripts unmarked, 15 backups dropped"; 124 scripts, listing hash 806588010 = main `5195b99` + PR 65 (`362bd70` code) + PR 66 `6005802` from git; Edit mode, the place never saved, kit cleared |
| 12 | Phone, 2 players | | Andres's |

Pictures: `/mnt/project-files/playtest-polish-2/studio/` (never in the repo).
01 and 02 the guide's camera turn, 03 the goal chip, 04 and 05 the ticket
line, 06 the land tags on the short window, 07 staff tags beside a screen
with the fix, 08 the Cleaner's tag hidden over the picture (Play 1), 09 to 11
the Legendary's light, old and new.

## What the test changed (6005802)

| Found | Change |
| --- | --- |
| From beside a screen, looking across its room, 2 corners of the picture were behind the camera, so `TagCover.pictureBox` counted the picture as the whole view and every staff tag in front of that screen hid | The picture is cut where it passes the camera (`TagCover.inFront`, 0.1 studs in front) and only the part in front is projected, so it covers just the part of the view it shows in. 5 new tests (a shape wholly in front, cut on two sides, cut at one corner, wholly behind, and the Studio case: before, the far tag hid; now it shows and a tag in front of the visible part still hides) |

Local checks on `6005802`: StyLua, Selene, luau-lsp (both solvers),
1,344 Lune tests pass.

## Problems and rough edges

- **A tag can blink once up close.** Twice in about 45 minutes a tag showed
  and hid again 0.1 s apart (once per Play), both while the camera was held
  close to a walking Cleaner (7 studs in Play 2). At 7 studs on this window
  a stud is about 40 pixels, so the worker's own walk bob crosses the 10
  pixels between "hide within 6" and "show again past 16". [MVP polish,
  small]: show a hidden tag only once it has been clear for about 0.3 s.
- **Short windows: the top row hides most land tags.** On the 416-pixel
  window 4 of 6 tags hid under the top row's full-width band. [MVP polish,
  small]: keep tags out of the visible buttons and the cash pill only, not
  the whole width (a phone held sideways is about this short).
- **The line's 4th row.** Only reachable with dev commands (a line holds
  12, 2 rows); noted in case the line limit ever grows.

## Score

**6/10**, as expected. Each fix works and removes a moment where the game
looked broken in the first hour, and the guide's camera turn and the calmer
Legendary make the start read better. It stays a 6 because none of it is
something new to do.
