# PR #82: Playtest polish round 3 (screens spread over the films, Cleaner goal earlier, line-full notice pacing, dirty seats advice, land tags framed)

| | |
| --- | --- |
| PR | [#82](https://github.com/aruizfin/cinetycoon/pull/82) |
| Follows | Findings 1 to 4 of Claude's new-player playtest of 2026-12-25 (`/mnt/project-files/playtest-2026-12-25/REPORT.md`) |
| Decision | D-079 (DECIDED by Andres's card "Move it to after goal 11", 2026-12-25 06:07 UTC): "Train your Cleaner to Lv 3" moves from goal 21 to goal 12; it changes D-054's order. No save change (goals are saved by id), no new remote. Vision 0.62 |
| Code tested | `claude/project-thread-lu5u5m`, 14 scripts: `Shared.Logic.{Showtimes, GoalChain, TurnedAway, BuildView}`, `Client.Controllers.{AudienceController, MusicController, ShowController, ToastController, TutorialController, BuildCamera, BuildController, BuildLand, GoalController}`, `Server.Systems.BoxOffice` |
| Approval | The coordinator's handover (2026-12-25 06:32 UTC): Studio is free; test on main without PR 81 (not merged); leave Studio exactly as found. The merge needs Andres's yes |
| Tested | Pending |
| Result | Pending |
| Score | Pending |
| Expected score | 6/10 (from the PR, before the test) |

## What changed

| Finding | Before | Now |
| --- | --- | --- |
| 2. Both screens play the same film about 37 s apart | Screen 2's titles were one ahead of screen 1's, so it always played the film screen 1 played next | Each screen starts at its own place in the film list (`Showtimes.filmOffset`): with 14 films, screens 1 to 4 start 0, 7, 11 and 4 films in. The same film reaches another screen at least 487 s (2 screens) or 243 s (3 or 4 screens) later. Screen 1 is unchanged. The film's words (AudienceController), its music (MusicController) and its sign (ShowController) all use the same rule |
| 1. The Cleaner falls behind from about 20 seats | "Train your Cleaner to Lv 3" was goal 21 (about minute 38 for a player who follows the chip) | It is goal 12, right after "Fill your screen: 24 seats" (D-079). Rewards and the total ($8,975) unchanged. A player already past goal 11 keeps every goal: the chip goes back to this one goal (paid at once if the Cleaner is already Lv 3), then on to the first goal not done |
| 1. Dirty seats toast | "Dirty seats! Guests won't sit on trash. Hold Clean on a seat to sell more." | Once a Cleaner is hired and below its top level: "Dirty seats! Nobody sits on trash. Hold Clean on a seat, or train your Cleaner." |
| 4. Line-full notice | The minute of quiet after a change (a hire, a training, more room, a name) started only when the next guest walked away; notices showed while build mode was open | The server watches for a change every 0.5 s (`TurnedAway.watch`), so the quiet minute starts at the change. The client holds the notice while build mode is open and shows the newest one when you press DONE, if it is at most 2 minutes old (`ToastController.hold`) |
| 3. FITS A SCREEN tag hidden | Build mode's first view put the back row's land tags under the top row | When a land goal's chip, the Cinema Screen card on a cinema with no room, or the "No room for a screen yet" toast opens build mode on land, the camera glides (no jump) to a view that shows every tag, or at least the ones wearing FITS A SCREEN first (`BuildView.frameTags`, `BuildCamera.frameTo`). The HUD's Build button keeps today's view |

## Studio steps

Kit: `/mnt/project-files/playtest-polish-3/studio-kit/` (patches from
Studio's own main text, each checked against the PR's fingerprints before
anything is written; probes). Test store `PlayerData_polish3` (never
`PlayerData_v1`). Never save the place.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Copy and listing | The hand-over listing is main's; each script "written" from main's text; the listing equals git's merge | Pending |
| 2 | Films on 4 screens (`/showcase`): each screen's NOW SHOWING title, its film's words and music | Every sign's title is the one the rule gives for its slot; the probe's own copy of the rule agrees; over the next 14 shows no film is on two screens less than 243 s apart; the words seen on screen 2 belong to screen 2's film | Pending |
| 3 | Goals: `/goals 11`, finish goal 11 | The chip says goal 12 "Train your Cleaner to Lv 3", +$500 | Pending |
| 4 | An old save past goal 15 (the save's goal list set to the old order's first 15 ids), Cleaner Lv 1, then Lv 3 | The chip shows goal 12 "Train your Cleaner to Lv 3" (no goal lost); training to Lv 3 pays $500 once, then the chip goes to goal 17 "Own 6 land tiles"; after a rejoin nothing is paid again | Pending |
| 5 | Line-full notice after naming: a new save, the guide skipped, the line full (`/guests 20`), name the cinema | No line-full notice in the minute after naming, even though guests walk away in it; after it, the notice once | Pending |
| 6 | Line-full notice in build mode | While build mode is open the notice waits; DONE shows the newest one; one older than 2 minutes is dropped | Pending |
| 7 | Dirty seats: sell a ticket by hand when only dirty seats are free, with no Cleaner, a Cleaner Lv 1, and Lv 10 (its top) | No Cleaner and top level: today's words; Lv 1: "... or train your Cleaner." | Pending |
| 8 | Land tags: the goal chip "Buy a land tile" (`/goals 9`) | The camera glides out; all 6 tags show, none under the top row; the probe's projection of each tag matches the real camera's within 2 px | Pending |
| 9 | FITS A SCREEN: after the first tile, goal 17 "Own 6 land tiles", and the Cinema Screen card on a cinema with no room | The tag wearing FITS A SCREEN shows in both | Pending |
| 10 | The HUD's Build button | Build mode opens with today's view (no framing) | Pending |
| 11 | Output | No errors or warnings from the game's scripts | Pending |
| 12 | End | `PlayerData_playtest3` empty; the build exactly as handed over (main's code, 129 scripts); Edit mode; the place never saved; kit cleared | Pending |
| 13 | Phone, 2 players | | Andres's |
