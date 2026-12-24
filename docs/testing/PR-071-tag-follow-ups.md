# PR #71: Land tags on short windows, staff tags without the blink

| | |
| --- | --- |
| PR | [#71](https://github.com/aruizfin/cinetycoon/pull/71) |
| Follows | The two leftovers of PR 66's Studio test ([PR-066](PR-066-playtest-polish-2.md), step 7 and "One blink"). The first is also PR 65's open follow-up (FEATURE_SCORES #65: "the top bar's full-width keep-out band still hides the rest") |
| Decision | None. No save change, no new remote, no server change |
| Code to test | `claude/project-thread-lu5u5m` (main `2497f38` + this PR). 6 scripts: `Shared.Logic.BuildView`, `Shared.Logic.TagCover`, `Client.Controllers.BuildLand`, `Client.Controllers.BuildController`, `Client.Controllers.HudController`, `Client.Controllers.StaffAnimationController`. No open PR (67 to 70) changes any of them |
| Approval | The coordinator asked for both follow-ups as one small PR, left unmerged for Andres to see first, last in the Studio queue (2026-12-24 09:15 UTC). A merge needs Andres's own yes |
| Tested | Not yet |
| Result | Pending |
| Score | Pending (after the test) |
| Expected score | **5/10**: buying land works on a window as short as a phone held sideways (most Roblox players are on phones), and a staff tag stops blinking up close; both are fixes to things that looked broken, with nothing new to do |

## What changed

1. **Land tags, the top row** (`BuildView.topRow`, `BuildLand`). Before, a
   tag hid anywhere above a line under build mode's top bar, across the
   window's whole width. On Studio's 416-pixel window that line sat at about
   y 112, and 4 of 6 land tags hid under it (PR 66, picture 06). Now a tag
   hides only under what is drawn there: build mode's UNDO, turn and DONE
   buttons and the HUD's cash pill (each 8 px wider all round, from the
   window's top edge down), and the two ends of Roblox's own top bar outside
   the stretch `GuiService:GetInsetArea(TopbarSafeInsets)` gives, where
   Roblox's buttons sit. Until that stretch is measured (or if the call
   fails), all of Roblox's bar counts, which is still far less than before.
   The measuring moved from BuildController into BuildLand, because
   BuildController's main chunk had room for one more local under Luau's
   200-local limit and this needed three (Compile.spec caught it).
2. **Staff tags, the blink** (`TagCover.settle`, `StaffAnimationController`).
   A tag over a screen's picture still hides at the first check. A hidden
   tag now shows again only after 0.3 s clear in a row (3 checks after the
   first clear one). Up close a worker's walk moved its tag more than the
   6-to-16 px gap in one check, and in PR 66's test a tag showed and hid
   again 0.1 s apart.

Unit tests: `tests/BuildView.spec.luau` (the top row's boxes; the 416-pixel
window: the tags between the buttons show, the ones under a button, the cash
pill or Roblox's menu button hide) and `tests/TagCover.spec.luau` (settle:
covered hides at once, a hidden tag waits 0.3 s, one clear check doesn't
show it). 1,396 tests pass.

## Studio test plan

On a fresh test store (`PlayerData_tags1`, never `PlayerData_v1`), the
place never saved, ending on the empty `PlayerData_playtest3`. Studio's
own window, 416 pixels tall as in PR 66's test, is the short window. A
probe logs each land tag's box and whether it shows, the top row's
keep-out boxes and `GetInsetArea`'s numbers, and every staff tag's show
and hide with the time. Land tags are drawn on top of everything, which
Studio's screen capture leaves out, so the probe turns that off for a
picture and back.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Copy and listing | Each of the 6 scripts "written" from its base; listing equals git's merge of the build in Studio with this PR | |
| 2 | Build mode on the new save, catalog open, the 6 first tiles for sale (PR 66's step 7 view) | The tags between the top row's buttons show (PR 66: 2 of 6 showed); none overlaps UNDO, the turns, DONE, the cash pill or Roblox's buttons; the keep-out boxes match the buttons on screen | |
| 3 | Tap a tag that sits in Roblox's bar between its buttons and the cash pill (turn the camera to put one there) | "Buy this land for $500?" opens; nothing of Roblox's opens | |
| 4 | Turn the camera so a tag passes under DONE, the cash pill and Roblox's menu button at the left | It hides under each and shows again past it | |
| 5 | Roblox's chat window open, a tag under it | Hidden (unchanged) | |
| 6 | A taller window (Studio's device view: a phone held sideways, then a tablet) | Same rules; the free stretch follows Roblox's bar | |
| 7 | Leave build mode with DONE and open it again | The tags come back the same; no error | |
| 8 | The Cleaner walking in front of a screen, the camera 7 studs from it (PR 66's blink) for 2 minutes | Never shown and hidden again within 0.3 s; still hides at once over the title | |
| 9 | PR 66's staff tag views: straight on, 8 and 30 studs aside, beside the screen | Same results as PR 66's step 8, each tag showing 0.3 s later than before | |
| 10 | Output | No errors from the game's scripts, client or server | |
| 11 | End | `PlayerData_playtest3` empty; listing as computed; Edit mode, never saved | |
| 12 | Phone, 2 players | | Andres's |

## What would raise it

Andres's real-phone hour: buying land and reading tags held sideways, with
Roblox's real phone top bar. Then the next playtest's findings.
