# PR #71: Land tags on short windows, staff tags without the blink

| | |
| --- | --- |
| PR | [#71](https://github.com/aruizfin/cinetycoon/pull/71) |
| Follows | The two leftovers of PR 66's Studio test ([PR-066](PR-066-playtest-polish-2.md), step 7 and "One blink"). The first is also PR 65's open follow-up (FEATURE_SCORES #65: "the top bar's full-width keep-out band still hides the rest") |
| Decision | None. No save change, no new remote, no server change |
| Code tested | `claude/project-thread-lu5u5m`: first `db054a9` (main `0ed747b` + this PR), then the two fixes from the test, `b17da2d`. 6 scripts: `Shared.Logic.BuildView`, `Shared.Logic.TagCover`, `Client.Controllers.BuildLand`, `Client.Controllers.BuildController`, `Client.Controllers.HudController`, `Client.Controllers.StaffAnimationController` |
| Approval | The coordinator asked for both follow-ups as one small PR, left unmerged for Andres to see first, last in the Studio queue (2026-12-24 09:15 UTC), and handed Studio over for this test at 10:41 UTC. A merge needs Andres's own yes |
| Tested | 2026-12-24, 10:42 to 11:23 UTC, in Andres's Studio over MCP, on the new test store `PlayerData_tags1` (never `PlayerData_v1`), the place never saved |
| Result | **PASS after two fixes**, both re-checked in Studio: a land tag could show cut in half at the window's top edge, and the first staff tag rule still flashed a tag that swung across a picture's edge once a second (`b17da2d`) |
| Score | **5/10**: on a window as short as a phone held sideways, build mode shows 4 of the 6 land tags instead of 2, a tag inside Roblox's own top bar can be tapped, and a staff tag held at a screen's edge no longer blinks (40 blinks in 20 s on main's rules, none now). Both fix things that looked broken; nothing new to do, and no real phone has seen it |
| Expected score | 5/10 (as expected) |

## What changed

1. **Land tags, the top row** (`BuildView.topRow`, `BuildLand`). Before, a
   tag hid anywhere above a line under build mode's top bar, across the
   window's whole width. On Studio's 416-pixel window that line sat at about
   y 112, and 4 of 6 land tags hid under it (PR 66, picture 06). Now a tag
   hides only under what is drawn there: build mode's UNDO, turn and DONE
   buttons and the HUD's cash pill (each 8 px wider all round, from the
   window's top edge down), the two ends of Roblox's own top bar outside
   the stretch `GuiService:GetInsetArea(TopbarSafeInsets)` gives, where
   Roblox's buttons sit, and (fix from this test) the space above the
   window, so no tag shows cut in half there. Until that stretch is measured
   (or if the call fails), all of Roblox's bar counts, which is still far
   less than before. The measuring moved from BuildController into
   BuildLand, because BuildController's main chunk had room for one more
   local under Luau's 200-local limit and this needed three (Compile.spec
   caught it).
2. **Staff tags, the blink** (`TagCover.settle`, `StaffAnimationController`).
   A tag over a screen's picture still hides at the first check (within
   6 px of it). A hidden tag now shows again only once it has been at least
   40 px from every picture (was 16) for 0.5 s in a row. The first version
   of this PR waited 0.3 s and kept the 16 px; the test showed why that was
   not enough (step B8).

Unit tests: `tests/BuildView.spec.luau` (the top row's boxes, the space
above the window included; the 416-pixel window: the tags between the
buttons show, the ones under a button, the cash pill, Roblox's menu button
or past the window's top edge hide) and `tests/TagCover.spec.luau` (settle:
covered hides at once, a hidden tag waits 0.5 s, one clear check doesn't
show it, a tag swinging 76 +- 20 px beside the picture once or twice a
second stays hidden). 1,452 tests pass.

## How the test was run

The same new save and the same window (Studio's game view, 1530 x 416,
Roblox's bar 58 px) for every step, first with main's rules (A), then with
this PR copied in (B), then with the two fixes (C). A probe (kit
`playtest-polish-2/studio-kit-pr71/` on the project files) measured each
land tag's box and the top row's things itself, sharing no code with the
game, and logged every staff tag show and hide with the time.

The staff tag blink was hard to catch by walking: in PR 66's test it came
twice in about 45 minutes. So the probe also held the camera 7 studs from
the Cashier's tag, aimed so that on screen the tag's middle sat `d` px
beside the side edge of the screen's picture, and moved `d` on purpose:
slow sweeps to find where the tag hides and shows, and swings of
`d = 76 +- 20` px once and twice a second, across the 71-to-81 px gap where
a 130 px tag hid and showed under main's rules. A "blink" below is a shown
spell under 0.3 s between two hidden ones.

## Results

| # | Step | A: main's rules | B: PR 71 as first built (`db054a9`) | C: with the fixes (`b17da2d`) |
| --- | --- | --- | --- | --- |
| 1 | Start and copy | Studio held main `0ed747b` on the empty `PlayerData_playtest3` (128 scripts, 3054067608), nobody playing; `PlayerData_tags1` empty | 6 scripts "written (main)"; listing 128/4186794783 as git's merge gives | 2 scripts "written (db054a9)"; listing 128/1328261850 as computed |
| 2 | Build mode, catalog open, the 6 first tiles for sale (PR 66's step 7 view; same camera each time) | **2 of 6 shown**; 2 hidden with nothing on screen over them (the old band); 2 under the cash pill (picture 01) | **4 of 6 shown**; none on a top-row thing, none hidden for nothing; the 2 under the cash pill and its coin stay hidden (picture 02) | Same as B |
| 3 | Tap a tag inside Roblox's top bar | | A tag at window y 17 to 61, beside the cash pill, shown (picture 03); the click there opened "Buy this land for $500?", nothing of Roblox's (picture 04); CANCEL closed it, nothing bought | |
| 4 | Camera moved so tags pass under the top row | | Hidden overlapping UNDO, hidden 7 px from it (inside the 8 px margin), shown 24 px under it; hidden under the cash pill, shown 59 px beside it; hidden under Roblox's left buttons (x 153), shown at x 224, 16 px past them | |
| 5 | Roblox's chat window opened | | The tag at 224..320 hid under it (chat box to x 483, y 160) and showed again with the chat closed | |
| 6 | Zoomed in so tags reach the window's top edge | | **Finding 1**: a tag 19 px above the top edge still showed, its price line cut off (picture 05) | A tag 4 px past the top edge hid (picture 06), and one wheel notch lower (17 px inside) showed |
| 7 | DONE, then BUILD again | | Same view, 4 of 6 shown, both counts 0 | |
| 8a | Staff tag swept slowly toward a picture's edge and away (10 px a second) | Hid at 70 px, showed at 82 px | Hid at 71 px, showed at 85 px (0.3 s after 81) | Hid at 71 px, showed at 111 px (0.5 s after 105) |
| 8b | Swing 76 +- 20 px, twice a second, 20 s | **40 shows, 40 hides, 27 blinks** (shortest shown 0.20 s) | 1 hide, then hidden throughout: 0 shows | 1 hide, 0 shows |
| 8c | Swing 76 +- 20 px, once a second, 20 s | 20 shows, no blinks (shortest shown 0.42 s) | **Finding 2**: 17 shows, **16 blinks**, shortest shown 0.10 s: the tag came back 0.3 s late and hid again 0.1 to 0.25 s later | 0 shows (stayed hidden) |
| 8d | Bigger and slower swings | | | 85 +- 40 px once a second: 0 shows. 76 +- 50 px every 4 s: 5 shows, shortest 1.07 s, no blinks (it still comes and goes when it really leaves) |
| 9 | The Cleaner followed for 2 minutes, camera 7 studs from it, aimed at the picture's edge | Its tag stayed hidden: 0 changes | (not run: superseded by C) | 0 changes; then aimed at the picture's middle for 21 s: hidden throughout |
| 10 | Output | No errors from the game | One warning at Play start, client and server: the real Pellicano's texture `85688487839388` "No asset content representation found" (PR 70's asset, not this PR's scripts) | No errors or warnings from the game |
| 11 | End | | | `PlayerData_playtest3` empty, then stored: 128 scripts, listing hash **4143051731** (with `PlayerData_v1`: 375022448); 7 backups dropped, kit cleared; Edit mode, never saved |
| 12 | Phone, 2 players | | | Andres's |

Not run: PR 66's staff tag views from beside the screen (step 9 of the
plan). This PR doesn't touch `TagCover.inFront` or `pictureOf`, which those
views tested, and the sweeps in 8a measure the hide and show points
directly. A taller window (plan step 6) wasn't tried: Studio's device
emulator was left alone, and the rules don't depend on the window's
height.

## Findings and fixes

1. **A tag cut in half at the window's top edge** (step 6). The old
   full-width band hid everything up there, so this never showed before.
   With it gone, a tag whose middle was still on screen showed with its top
   above the window. Fixed in `b17da2d`: `BuildView.topRow` adds the space
   above the window to the keep-out. The sides were left as they were: a
   tag cut at a side edge still says where the land is, and nothing of the
   game's sits there. Re-checked (step 6, C).
2. **The first staff rule still flashed a tag** (step 8c). Waiting 0.3 s
   before showing a hidden tag removed the fast blink (8b), but a tag that
   swung across the gap once a second came back for 0.1 to 0.25 s each
   swing, shorter than the half-second shows main's rules gave it. Any
   wait alone does this for swings a little slower than itself, so the gap
   widened too: a hidden tag now needs 40 px clear (was 16) for 0.5 s.
   With the game's own `TagCover` code over a grid of 2,160 simulated
   swings (5 to 60 px, 0.25 to 3 a second, checked every 0.1 or 0.117 s),
   blinks went from 22,413 (main's rules) to 6,014 (first build) to 346
   (fixed); the ones left need swings of 40 px or more each way, which
   really cross the picture's edge (`studio-kit-pr71/swing-grid.luau` on the project
   files). Re-checked in Studio (8a to 8d, C). The cost: a tag that was
   hidden over a picture comes back about half a second later, once a
   little further from it.

Also seen, not changed: the probe counted the action bar's empty frame
(1412..1522 x, top to 200 y) as overlapping a shown tag. Nothing is drawn
there until an item is picked, and build mode keeps tags out of the bar's
buttons only while they show (`bar.bounds()`), as on main.

## Pictures

On the project files, `playtest-polish-2/studio-pr71/` (the plot's name
sign hidden; land tags drawn into the picture, since Studio's capture
leaves out what is drawn on top):

1. `01-before-land-tags-2-of-6.jpg`: main's rules, 2 tags shown.
2. `02-after-land-tags-4-of-6.jpg`: the same view with this PR, 4 shown.
3. `03-after-tag-shown-beside-cash-pill.jpg`: a tag in Roblox's bar right of the cash pill, shown; its neighbour under the pill hidden.
4. `04-after-tap-in-roblox-bar-opens-buy.jpg`: that tag tapped: "Buy this land for $500?".
5. `05-after-tag-cut-at-window-top-finding.jpg`: finding 1, a tag cut off at the top edge.
6. `06-fix-no-tag-cut-at-window-top.jpg`: the fix, no tag cut there.

## Score

**5/10.** On a window as short as a phone held sideways, build mode shows
4 of the 6 land tags instead of 2, the ones inside Roblox's own top bar can
be tapped, and none hides for nothing or shows cut in half. A staff tag
held at a screen's edge no longer blinks: 40 blinks in 20 s on main's
rules, none now, and it still hides at once over the picture. Held at 5
because both are fixes to things that looked broken, with nothing new to
do, the two tags under the cash pill still hide (as they should), and no
real phone has seen it: Studio's short window stands in for one, with
Roblox's desktop top bar.

## What would raise it

Andres's real-phone hour: buying land and reading tags held sideways, with
Roblox's real phone top bar. Then the next playtest's findings.
