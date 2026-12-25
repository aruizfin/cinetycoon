# PR #82: Playtest polish round 3 (screens spread over the films, Cleaner goal earlier, line-full notice pacing, dirty seats advice, land tags framed)

| | |
| --- | --- |
| PR | [#82](https://github.com/aruizfin/cinetycoon/pull/82) |
| Follows | Findings 1 to 4 of Claude's new-player playtest of 2026-12-25 (`/mnt/project-files/playtest-2026-12-25/REPORT.md`) |
| Decision | D-079 (DECIDED by Andres's card "Move it to after goal 11", 2026-12-25 06:07 UTC): "Train your Cleaner to Lv 3" moves from goal 21 to goal 12; it changes D-054's order. No save change (goals are saved by id), no new remote. Vision 0.62 |
| Code tested | `claude/project-thread-lu5u5m` at 01df3da, 14 scripts: `Shared.Logic.{Showtimes, GoalChain, TurnedAway, BuildView}`, `Client.Controllers.{AudienceController, MusicController, ShowController, ToastController, TutorialController, BuildCamera, BuildController, BuildLand, GoalController}`, `Server.Systems.BoxOffice` |
| Approval | The coordinator's handover (2026-12-25 06:32 UTC): Studio is free; test on main without PR 81 (not merged); leave Studio exactly as found. The merge needs Andres's yes |
| Tested | 2026-12-25 06:55 to 07:21 UTC, Andres's Studio over MCP: Play 1 (about 22 minutes, a new save), Play 2 and Play 3 (the same save made old, then a rejoin). Test store `PlayerData_polish3` |
| Result | **PASS**, 11 of 11 steps (step 13, phone and 2 players, is Andres's). No code change from the test. One probe fix (it read a hidden label) |
| Score | **6/10** (see the end) |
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
| 1 | Copy and listing | The hand-over listing is main's; each script "written" from main's text; the listing equals git's merge | PASS. Hand-over: listing 129/1296447993 (= main), raw 129/2176796285 (= the coordinator's), store line `PlayerData_playtest3`, all 14 scripts at main's fingerprints, no backup; `PlayerData_playtest3` and `PlayerData_polish3` both empty. After `p3.store("PlayerData_polish3")` and `p3.patch()` (52 hunks, each script checked against main's fingerprint before the write and the PR's after): listing 129/3268665226 = main + PR 82 by git (raw 129/35631748 with the polish3 store line) |
| 2 | Films on 4 screens (`/showcase`): each screen's NOW SHOWING title, its film's words and music | Every sign's title is the one the rule gives for its slot; the probe's own copy of the rule agrees; over the next 14 shows no film is on two screens less than 243 s apart; the words seen on screen 2 belong to screen 2's film | PASS. Four reads over 3 shows: each screen's drawn title = the probe's own rule = `Showtimes.filmTitle` (slot 1 Granny's Grand Prix, Popcorn Planet 3, Captain Shush; slot 2 The Last Usher, Don't Feed the Shark; slot 3 Love in Row F, Rescue Me Later, Revenge of the Nachos; slot 4 The Popcorn Heist, Rex Can't Reach, Night of the Sticky Floor). Next 14 shows: the soonest the same film is on two screens is 243.75 s apart (The Last Usher, slots 1 and 3). Words, camera held behind screen 2's audience: 8 words on screen 2, all on its film's moments (OOPS! at The Last Usher's 30.5 s gasp; 7 on Don't Feed the Shark's 24.1, 28.1, 30.7 and 34.1 s moments), none off a moment; screen 3's 5 words all on Love in Row F's. Music: the score playing on screens 2, 3 and 4 (the screen near you plays) was that screen's film's; the only other sounds were the crowd's cheer and gasp. Probe note: its first read flagged slot 2 because the sign's hidden strip still held the last show's title; the probe now skips labels under a hidden frame |
| 3 | Goals: `/goals 11`, finish goal 11 | The chip says goal 12 "Train your Cleaner to Lv 3", +$500 | PASS. `/staff 1` (Cleaner Lv 1), `/goals 11`: "NEXT GOAL 11/25, Fill your screen: 24 seats, 12/24 seats". Finishing it (the showcase's seats) paid seats24 +$150, then the chip: "NEXT GOAL 12/25, Train your Cleaner to Lv 3, +$500, Lv 1/3" |
| 4 | An old save past goal 15 (the save's goal list set to the old order's first 15 ids), Cleaner Lv 1, then Lv 3 | The chip shows goal 12 "Train your Cleaner to Lv 3" (no goal lost); training to Lv 3 pays $500 once, then the chip goes to goal 17 "Own 6 land tiles"; after a rejoin nothing is paid again | PASS. In Edit, the test save's goal list set to the old order's first 15 ids (name to cashier2) and Cleaner Lv 1 (one `UpdateAsync` on `PlayerData_polish3`, its lock free). Play 2, at the join: "NEXT GOAL 12/25, Train your Cleaner to Lv 3, +$500, Lv 1/3". Trained to Lv 2, then Lv 3: GoalDone cleaner3 +$500 once, then "NEW GOAL! 17/25, Own 6 land tiles, +$250". The save after: 16 goals (cleaner3 in its new place), Cleaner 3. Play 3, the rejoin: 20 s watched, no GoalDone, cash moved only by tickets (3,042 to 3,055), chip "NEXT GOAL 17/25, Own 6 land tiles" |
| 5 | Line-full notice after naming: a new save, the guide skipped, the line full (`/guests 20`), name the cinema | No line-full notice in the minute after naming, even though guests walk away in it; after it, the notice once | PASS. Named "Probe Cinema" at 46.5 s (goal 1 paid +$50); `/guests 20` put 32 guests on a 12-guest line, so guests walked away about every 6 s from then on; the first line-full notice came at 108.0 s, 61.5 s after naming, then no other in the quiet that followed |
| 6 | Line-full notice in build mode | While build mode is open the notice waits; DONE shows the newest one; one older than 2 minutes is dropped | PASS. A Cashier hired from build mode (168.6 s); the notice arrived at 232.7 s with build mode open and waited (no toast); DONE at 244.1 s showed it at once ("Your line is full, so guests walk away. Train your Cashier to sell faster."). Drop: Cashier Lv 2, the line full again, a notice held at 358.5 s; DONE at 487.6 s (129 s later): nothing shown |
| 7 | Dirty seats: sell a ticket by hand when only dirty seats are free, with no Cleaner, a Cleaner Lv 1, and Lv 10 (its top) | No Cleaner and top level: today's words; Lv 1: "... or train your Cleaner." | PASS. No Cleaner: "Dirty seats! Guests won't sit on trash. Hold Clean on a seat to sell more." Cleaner Lv 1: "Dirty seats! Nobody sits on trash. Hold Clean on a seat, or train your Cleaner." Cleaner Lv 10 (`/staff 10`): today's words again |
| 8 | Land tags: the goal chip "Buy a land tile" (`/goals 9`) | The camera glides out; all 6 tags show, none under the top row; the probe's projection of each tag matches the real camera's within 2 px | PASS. `/goals 9`: "NEXT GOAL 9/25, Buy a land tile, +$150, Ready to buy!". The tap opened build mode and the camera glided (23.3 studs in the first 0.25 s, 1.2 in the next, then still) to x 0, z -7.2, distance 70.4: 6 of 6 tags shown, the front two lifted over the drawer; each tag's projection within 0.20 px of the real camera's. Picture 01 |
| 9 | FITS A SCREEN: after the first tile, goal 17 "Own 6 land tiles", and the Cinema Screen card on a cinema with no room | The tag wearing FITS A SCREEN shows in both | PASS. After the first tile, 3 tags wear FITS A SCREEN. `/goals 17`, tap "Own 6 land tiles": glide to x -16, z 44.4, distance 91.8, the 3 signed tags shown (the other 4 under the drawer or off the window), projection 0.20 px. Picture 03. The Cinema Screen card one tile short: "Buy the land tile marked FITS A SCREEN to add Cinema Screen #2." and the same glide, 3 of 3 signed shown (0 of 3 before). With 6 tiles and still no room (Play 3, a tile without the sign bought): picking the card gave "No room for a screen yet. Buy a land tile marked FITS A SCREEN." and the glide showed all 4 signed tags (2 of 4 before) |
| 10 | The HUD's Build button | Build mode opens with today's view (no framing) | PASS. Today's view, no glide: x 0, z -32, distance 70.4 on the starter land (2 of 6 tags at first, 3 of 6 later: picture 02); with more land, today's wider view (4 of 7, none of the 3 signed tags) |
| 11 | Output | No errors or warnings from the game's scripts | PASS. Output in Play 1 and Play 3: only the game's info lines (`[Greybox]`, `[Funnel] ... not sent: Studio`) and Studio's assistant noting the probe's camera; no warning or error from the game's scripts. Play 2 (about a minute) was not read before its Stop |
| 12 | End | `PlayerData_playtest3` empty; the build exactly as handed over (main's code, 129 scripts); Edit mode; the place never saved; kit cleared | PASS. `PlayerData_playtest3` EMPTY; store line back to playtest3 and `p3.restore()`: listing 129/1296447993 (= main), raw 129/2176796285 (= the hand-over), backup gone, kit cleared from `_G`; Edit mode; the place never saved. `PlayerData_polish3` keeps its one test key. The coordinator was told at 07:21 UTC |
| 13 | Phone, 2 players | | Andres's |

## Pictures

Kept outside the repo (pictures from Andres's Studio stay in project files):
`/mnt/project-files/playtest-polish-3/studio/`

| # | File | Shows |
| --- | --- | --- |
| 01 | `01-land-goal-chip-all-6-tags.jpg` | The goal chip "Buy a land tile" opened build mode: all 6 tags in view |
| 02 | `02-hud-build-button-3-of-6-tags.jpg` | The HUD's Build button on the same land: today's view, 3 of 6 tags |
| 03 | `03-goal17-chip-fits-a-screen-tags.jpg` | The goal chip "Own 6 land tiles": the 3 tags wearing FITS A SCREEN |

## Score

**6/10.** Studio-tested 2026-12-25, 11 of 11 steps: four screens now play
four different films (the same film reaches another screen at least 4
minutes later instead of about 37 s), the Cleaner goal is goal 12 and an
old save keeps every goal (paid once, nothing again on a rejoin), the
line-full notice waits a full minute after naming or hiring, waits while
you build and drops a stale one, the dirty seats toast points at training
the Cleaner, and land goals and the screen card glide the camera to the
tags wearing FITS A SCREEN (6 of 6 tags instead of 2). Held at 6 because it
fixes things a new player tripped over rather than adding fun, the HUD's
Build button still opens on a view that hides the back row's tags, and
phone and 2 players aren't tried.

What would raise it: frame the land tags from the HUD's Build button too
when land is the next goal; Andres's playtest showing the Cleaner keeps up
from goal 12; the phone check.
