# 02. Studio process: how we work

Professional studios are not magic. They do four boring things every week:
**plan small, record decisions, test on purpose, track every bug.** This is
our version, sized for 2 people working part-time.

## How 2 generalists split the work

There are two of us and we both do everything: code, building, Blender, UI,
testing. Studios with tiny teams make that work with three rules (Decision D-009):

1. **Every task has exactly one owner**: the person assigned to the GitHub
   Issue. Pick it up by assigning yourself and moving it to "Doing". Nobody
   touches a task someone else is doing.
2. **One code seat at a time.** Only one person has Script Sync on. Hand it
   over with commit, push, "code seat free" in Discord (details in
   [01-GETTING-STARTED.md](01-GETTING-STARTED.md), Step 6).
3. **The other person reviews.** Code: the other one reads the Pull Request
   before it merges. Art and map changes: the other one plays it before it
   counts as Done. A second pair of eyes is the cheapest bug filter there is.

Two areas still need a named keeper so they don't rot. Keepers don't do all
the work there; they just make sure it stays up to date:

| Area | Keeper | Keeps current |
| --- | --- | --- |
| Design records | Andres | GAME_VISION.md, DECISION_LOG.md, the weekly plan, numbers in `Config.luau` |
| Code health | Andres's friend (or swap monthly) | CI green, CHANGELOG.md, saves and security rules followed |

When we only have a short session, pick from the **Quick wins** column on the
board (tasks under 2 hours: a prop, a bug, a sound, a price tweak).

## The weekly rhythm

| When | What | Time | Output |
| --- | --- | --- | --- |
| **Monday** | Planning: pick tasks from the Backlog into "This week". Each task has one owner and fits in the week. | 30 min | Board updated |
| **Every day** | Async check-in in Discord: done / doing / blocked | 2 min | Message in #general |
| **During the week** | Work on branches, open Pull Requests, review each other's | | Merged PRs, CHANGELOG lines |
| **Friday** | Team playtest (checklist below), then triage new bugs | 45 min | Playtest report, Issues |
| **Friday** | Review: what shipped, what slipped, any DECISION to log | 15 min | Decision Log, Game Vision bump |

Rule of thumb: if a task will take more than 3 days, split it.

## Working with Claude

Claude writes the code; the two of you are the hands and eyes inside Roblox.

| Claude does | You do (Claude cannot) |
| --- | --- |
| Writes every system in `src/`, with tests, as a Pull Request | Press Play in Studio and report what happened (Claude cannot run Studio) |
| Keeps CI green, CHANGELOG and Decision Log current | Build the map, place and tag counters, lighting, import models |
| Fixes bugs from your reports (steps + screenshot) | Blender: creatures, rig, animations, props |
| Tunes numbers in `Config.luau` from playtest notes | Create the group, experience, gamepasses, publish |
| Writes the playtest checklist for each feature | Run playtests with friends and say what felt good or boring |

**The code loop (D-014):** Claude opens a PR, then you switch to that branch
in GitHub Desktop (Script Sync loads it into Studio), press Play, follow the
PR's test steps, and reply "works" or a bug report. Then merge. One feature =
one loop, about 30 to 60 minutes of your time.

## Milestones to the MVP

**How long it really takes depends on your hours, not on the code.** With
Claude writing the code, coding stops being the bottleneck. What remains is
human work: testing every feature in Studio, building the map, and above all
Blender creatures (modelling, rigging and animating is the biggest job in the MVP).

Estimated human hours for the whole MVP (both of you together):

| Work | Hours | Notes |
| --- | --- | --- |
| Setup (group, experience, Script Sync, Blender test export) | 6 | Week 1 |
| Testing about 12 feature PRs in Studio | 12 to 18 | About 1 hour each; build mode also on the phone emulator |
| Map: 6 plots of land, the street between them, spawn | 8 to 15 | Players build the cinemas themselves now (D-016) |
| Starter cinema (what a new player gets) | 3 to 5 | Made from the placeable items |
| Legendary creature: 1 species, shared rig, 4 animations | 20 to 35 | First creature is slow; learning Blender rigging |
| Common guests: pick 20 to 30 outfit items | 1 to 2 | Roblox avatars, no Blender (D-012) |
| Placeable items: counters, screen, seats, walls, doors, floors, decor (about 20) | 25 to 40 | Low-poly, reuse a palette texture |
| Lighting, VFX, sounds, UI art (build mode icons, service sounds) | 12 to 18 | |
| Playtests (team weekly + 2 external) | 10 to 15 | |
| **Total** | **about 100 to 155** | Was 85 to 140 before build mode became the core |

| Your combined hours per week | MVP in about |
| --- | --- |
| 40 (Andres about 8 hours a day) | 2.5 to 4 weeks |
| 30 (each about 15) | 3.5 to 5 weeks |
| 20 (each about 10) | 5 to 8 weeks |
| 10 (each about 5) | 10 to 16 weeks |

**Fastest lever:** make the MVP Legendary from Roblox parts (blocky, animated
in Studio's Animation Editor) instead of a skinned Blender mesh. That cuts the
creature line from 20 to 35 hours to about 8 to 12, and a Blender version can
replace it at [Release] without code changes. If it runs long, cut scope (fewer
decor items) before cutting playtests.

Each milestone ends with something you can **play**, not just code. The
table below is the order of work; with Claude on code, how fast you move
through it depends on the hours above. "Code tasks" are Claude's PRs.

| Step | Milestone | Code tasks (Claude) | Art and build tasks (you) | Design tasks (you + Claude) |
| --- | --- | --- | --- | --- |
| 1 | **Setup** | Repo, CI green, greybox loop runs (done) | Blender installed, test export works | Game Vision v1 signed off |
| 2 | **Plots and guests** (PR #1) | Own plot per player, rarity and Legendary payout, avatar guests walk line, seat, exit (done) | Test it solo and with 2 players (done) | Pick Common outfit items |
| 3 | **Service feel** (D-018) | Hand-over animation, ticket and popcorn effects, guest carries popcorn, "+$", sounds | Pick 4 to 6 sounds from the Creator Store | Tune the popcorn hold time |
| 4 | **Land you can expand** (D-016) | Land tiles, buy the next tile with cash, save format v2 + migration | Greybox the 6 plots of land and the street | Land prices for the first hour |
| 5 | **Build mode** (D-016, D-017) | Place, move, rotate, sell on a grid; server checks; layout saved; starter cinema | First 8 items: counters, screen, seat, wall, door, floor | Item catalog and prices |
| 6 | **Guests use your layout** | Pathfinding through walls and doors, lines from your counters, seats from your seats, "can't reach" warnings | The other decor items | Try weird layouts on purpose |
| 7 | **Showtimes + cleaning** ([plan](07-SHOWTIMES.md), D-028 PROPOSED) | Show timer per screen, trash after shows, clean action | Legendary blockout, shared skeleton | Show length, prices, rarity odds |
| 8 | **Staff** | Cashier, snack worker, cleaner | Staff uniforms (avatar outfits) | Staff costs and speeds |
| 9 | **Real UI, progression, gamepasses** | Upgrade shop, cinema level, onboarding (first sale in 30 s), 2 gamepasses | HUD, shop and build mode art; Legendary rigged and imported | Onboarding script |
| 10 | **Polish, closed playtest, MVP done** | Phone performance, analytics, fix all S1 and S2 bugs | Lighting, VFX, sounds; fix art bugs | Playtest with 10 to 20 friends; go / no-go for [Release] |

If we fall behind, cut scope (fewer decor items, a part-built Legendary), not
quality, and never skip the playtests.

## Definition of Done

A task is Done only when all of these are true:

- [ ] It works in Studio **Play Solo** and with **2 players** (Test > Clients and Servers)
- [ ] UI checked in the **phone emulator** (Test > Device) or a real phone
- [ ] Code: Pull Request reviewed by someone else, CI green, `--!strict`, server decides
- [ ] Money, saves or rules changed? Unit test added or updated
- [ ] Save format changed? Schema version bumped, migration and test added
- [ ] CHANGELOG.md line added; DECISION_LOG.md entry if a design choice was made
- [ ] Test log in [testing/](testing/README.md) and an honest 1 to 10 score on the scoreboard, [FEATURE_SCORES.md](FEATURE_SCORES.md) (D-026)

## Testing layers

| Layer | What | When | Who |
| --- | --- | --- | --- |
| **Unit tests** (automatic) | Pure rules in `shared/Logic`: prices, costs, saves, locks, anti-spam | Every push (CI) | Whoever changes the rule writes the test |
| **Self-test** | Play Solo + 2-player test of the thing you changed, using `/cash`, `/guests`, `/resetdata` to reach the state fast | Before every PR | Whoever made the change |
| **Studio test log** | Every check of the PR in the DEV place, what is still rough, and an honest 1 to 10 score ([testing/](testing/README.md), [FEATURE_SCORES.md](FEATURE_SCORES.md)) | Every feature PR, before or right after it merges | Claude plays it solo; Andres runs the 2-player check |
| **Team playtest** | Whole game, fresh account, checklist below | Every Friday | Everyone |
| **External playtest** | 10 to 20 friends who have never seen it; watch, do not explain | Weeks 9 and 10, then before each big update | Designer runs it |

### Friday playtest checklist

Copy into a new file `playtests/YYYY-MM-DD.md` from
[templates/PLAYTEST_REPORT.md](templates/PLAYTEST_REPORT.md).

**First 5 minutes (fresh profile: `/resetdata`)**
- [ ] I knew what to do within 10 seconds without asking
- [ ] First ticket sold within 30 seconds
- [ ] First upgrade bought within 3 minutes
- [ ] Nothing confusing on screen

**Core loop**
- [ ] Sell ticket, serve snack, cash goes up by the right amount
- [ ] Cannot sell with no guests; cannot serve with no orders
- [ ] Upgrades: price shown = price charged; level goes up; MAX works
- [ ] Spamming E or the upgrade button does not give extra money

**Saving**
- [ ] Leave and rejoin: cash, upgrades and stats are the same
- [ ] Rejoin quickly into a **different** server: no lost or doubled progress
- [ ] Stop the Studio test mid-session, play again: data kept

**Multiplayer (2+ players)**
- [ ] Each player sees only their own cash and line
- [ ] Late joiner sees correct state

**Phone**
- [ ] Buttons big enough for a thumb; nothing off-screen
- [ ] Frame rate smooth with a full cinema

**Feel**
- [ ] Funniest moment:
- [ ] Most boring moment:
- [ ] One thing to cut:

## Bug tracking

All bugs go in **GitHub Issues** using the Bug template (Discord is for
talking, not tracking). Every bug gets a severity:

| Severity | Meaning | Fix by |
| --- | --- | --- |
| **S1 Blocker** | Data loss, exploit, crash, cannot play | Drop everything, today |
| **S2 Major** | Core loop broken, money wrong | This week |
| **S3 Minor** | Works but wrong (visual glitch, typo, awkward) | When convenient |
| **S4 Polish** | Nice to have | Backlog |

Triage on Friday after the playtest: every new Issue gets a severity, an
owner, and goes to "This week" or "Backlog". A fixed bug is closed by the
Pull Request that fixes it (write `Closes #12` in the PR).

Bug report rule: **steps to reproduce** or it did not happen. "Money broke"
is not a bug report; "Sold 3 tickets at Ticket Booth Lv2, got $5 each
instead of $9" is.

## Ideas and scope control

New ideas are welcome and go in Issues with the Idea template, tagged
[MVP], [Release] or [Post-release]. Before the MVP is done, a new idea only
enters the plan if it **replaces** something of equal size. That is how small
teams actually finish games.

## Versions and releases

- Code history: Git commits and Pull Requests.
- Place history: Studio File > Version History (the map, models and UI).
- Each build people play gets a version in CHANGELOG.md (`0.3.0`) and a Git tag.
- Before publishing to the live experience ([Release]): full playtest
  checklist passes, no open S1/S2 bugs, save format tested from the previous
  version.
