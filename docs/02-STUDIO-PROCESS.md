# 02. Studio process: how we work

Professional studios are not magic. They do four boring things every week:
**plan small, record decisions, test on purpose, track every bug.** This is
our version, sized for 3 people working part-time.

## Roles (fill in the names)

Everyone builds, everyone tests. A role means you **own** the area: you make
the final call there and you keep its docs current.

| Role | Owns | Name |
| --- | --- | --- |
| **Producer / Designer** | GAME_VISION.md, DECISION_LOG.md, the weekly plan, numbers in `Config.luau`, playtests, marketing clips | Andres? |
| **Programmer** | Everything in `src/`, GitHub, CI, saves and security, CHANGELOG.md | |
| **Artist / Builder** | Blender creatures and props, the cinema map, UI art, lighting and VFX | |

If two people write code, split by system (for example, one owns guests and
staff, the other owns building and UI), and never sync the same folder.

## The weekly rhythm

| When | What | Time | Output |
| --- | --- | --- | --- |
| **Monday** | Planning: pick tasks from the Backlog into "This week". Each task has one owner and fits in the week. | 30 min | Board updated |
| **Every day** | Async check-in in Discord: done / doing / blocked | 2 min | Message in #general |
| **During the week** | Work on branches, open Pull Requests, review each other's | | Merged PRs, CHANGELOG lines |
| **Friday** | Team playtest (checklist below), then triage new bugs | 45 min | Playtest report, Issues |
| **Friday** | Review: what shipped, what slipped, any DECISION to log | 15 min | Decision Log, Game Vision bump |

Rule of thumb: if a task will take more than 3 days, split it.

## Milestones to the MVP (about 10 part-time weeks)

Each milestone ends with something you can **play**, not just code.

| Week | Milestone | Programmer | Artist / Builder | Designer |
| --- | --- | --- | --- | --- |
| 1 | **Setup** | Repo, CI green, Script Sync, greybox loop runs | Blender installed, test export works | Game Vision v1 signed off, roles filled |
| 2 | **Greybox cinema** | Tag-driven counters on the real map | Greybox lobby, box office, snack bar, 1 auditorium | Economy sheet for the first 30 minutes |
| 3 | **First creature walks** | Guest NPCs drawn from GuestQueue: queue, counter, seat, leave | Creature #1 blockout, shared skeleton | Creature species sheet (name, quirk, colours) |
| 4 | **Showtimes + cleaning** | Showtime timer, guests sit, trash spawns, clean action | Creature #1 rigged + walk/idle/sit imported | Tune showtime length and prices |
| 5 | **Building** | Grid placement of seats/decor, save layout (schema v2 + migration) | Seat and decor models (5 to 10) | Prices and unlock order |
| 6 | **Staff** | Cashier, snack worker, cleaner automate actions | Staff look (uniforms on creature rig) | Staff costs and speeds |
| 7 | **Real UI + progression** | Upgrade shop, cinema level, onboarding | HUD and shop art; creature #2 on the same rig | Onboarding script: first sale in 30 s |
| 8 | **Polish pass** | Analytics funnel, performance on phone | Lighting, VFX, sounds, screen effects | Thumbnail and icon drafts |
| 9 | **Closed playtest #1** | 2 gamepasses, bug fixing | Fix art bugs | Run playtest with 10 to 20 friends |
| 10 | **MVP done** | Fix all S1 and S2 bugs | Final pass on the first 5 minutes | Go / no-go for [Release] work |

If we fall behind, cut scope (fewer decor items, one creature species), not
quality, and never skip the playtests.

## Definition of Done

A task is Done only when all of these are true:

- [ ] It works in Studio **Play Solo** and with **2 players** (Test > Clients and Servers)
- [ ] UI checked in the **phone emulator** (Test > Device) or a real phone
- [ ] Code: Pull Request reviewed by someone else, CI green, `--!strict`, server decides
- [ ] Money, saves or rules changed? Unit test added or updated
- [ ] Save format changed? Schema version bumped, migration and test added
- [ ] CHANGELOG.md line added; DECISION_LOG.md entry if a design choice was made

## Testing: three layers

| Layer | What | When | Who |
| --- | --- | --- | --- |
| **Unit tests** (automatic) | Pure rules in `shared/Logic`: prices, costs, saves, locks, anti-spam | Every push (CI) | Programmer writes them |
| **Self-test** | Play Solo + 2-player test of the thing you changed, using `/cash`, `/guests`, `/resetdata` to reach the state fast | Before every PR | Whoever made the change |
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
