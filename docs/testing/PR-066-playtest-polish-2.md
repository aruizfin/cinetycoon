# PR #66: Playtest polish round 2 (calmer line-full notice, goal 2 wording, staff tags off the screens, line spacing, glow, guide camera, land tags)

| | |
| --- | --- |
| PR | [#66](https://github.com/aruizfin/cinetycoon/pull/66) |
| Decision | None (findings 2, 4, 5 and 6 of Claude's playtest of 2026-12-24). No save change |
| Code tested | Pending: `claude/project-thread-lu5u5m` @ `8d3f624` on main `0b0de1d`, copied onto the playtest build Studio holds at the handover (main plus the open PRs already tested there) |
| Tested | Pending (needs Andres's card and the coordinator's Studio handover). A new test store, `PlayerData_polish2`; his own save is never loaded. A real phone and 2 players are Andres's |
| Result | Pending |
| Score | Pending |
| Expected score | 6/10: each fix removes a small "this looks broken" moment a new player hits in the first hour, but none adds fun of its own (from the PR, before the test) |
| Why not 7 | Same reason as round 1 (PR 56): players notice a new thing to do far more than a missing irritation |

How it will be checked:

- **Code and saves.** The copy is exact-text patches that check each
  script's starting text (main's, or main's with the open PRs that also
  change it: BuildController with 63 and 65; BuildLand, BuildCatalog and
  BuildGrid with 65) and the result's length and checksum, plus the new
  `Logic/TagCover`. The whole script listing is checked before and after
  against git's merge of that build with this PR. Every step runs on
  `PlayerData_polish2`; at the end Studio goes back to the empty
  `PlayerData_playtest3` (with this PR if it passes, without it if not).
- **Driving it.** Real prompts at the counters (`InputHoldBegin`, the
  player standing at them), real clicks on SKIP, BUILD and DONE, dev
  commands typed in chat (`/goals 2`, `/guests 15`, `/staff 1`,
  `/legendary`, `/skip`).
- **Probes** (Studio kit, `/mnt/project-files/playtest-polish-2/studio-kit/`):
  `pp-client.luau` logs every `Announce` with its topic and time, the
  camera's heading against your screen as each guide step starts and
  1.2 s later, staff tags showing and hiding, guests closer than 2 studs
  by the booth (standing or walking), the land tags (shown, lifted,
  against the catalog's top edge) and every keep-out box they get, and
  sets the Legendary's lights to the old or new values for A/B pictures.

## Steps

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Copy and listing | Each script "written" from its base; listing equals git's merge | Pending |
| 2 | Guide on the new save: sell a ticket, then serve a snack from the playtest's view (over the snack bar, toward the wall) | As step 3 starts the camera turns toward your screen within 0.8 s: more than 45 degrees off as it begins, under 10 degrees 1.2 s later; you can still turn it | Pending |
| 3 | `/goals 2` | The chip reads "Reach 16 seats" at 13/16 | Pending |
| 4 | Ticket line full, guests walk away: `/guests 20`, then `/guests 15` at +60 s, +250 s, +300 s | Notice 1 at once, none at +60 s, notice 2 at +250 s, none at +300 s (two at most) | Pending |
| 5 | `/staff 1`, then `/guests 15` at +30 s and +70 s | None in the minute after the hire; then the new advice once | Pending |
| 6 | A full ticket line from above; guests by the booth for 90 s | Rows 4 studs apart; no two standing guests closer than 2 studs; guest widths recorded | Pending |
| 7 | Build mode's land tags, the catalog open | Tags just under the catalog's top edge rise over it; the reason screen 19a showed none is found | Pending |
| 8 | The Cleaner in front of a screen, the camera putting its tag on the picture, then 8 studs aside | Hidden on the picture; shown when clear; no flicker | Pending |
| 9 | The Legendary seated among guests, old and new light values, 10 and 6 studs in front | With the new values the guests beside it and its own head keep their colours; the glow still reads | Pending |
| 10 | Output | No errors from the PR's scripts | Pending |
| 11 | End | `PlayerData_playtest3` empty; listing as the kit's table says | Pending |
