# PR #69: A second early star for new players around minute 20 (D-067)

| | |
| --- | --- |
| PR | [#69](https://github.com/aruizfin/cinetycoon/pull/69) |
| Follows | Claude's round 2 playtest (2026-12-24), finding 3: after the first Pellicano at minute 4, no creature at all until minute 33 |
| Code tested | `claude/project-thread-jk536h` @ `3eb1bc6` (main `4eec6b7` with PR 70 + this PR): `Logic/Rarity`, `Config`, `Systems/BoxOffice`, `Systems/DevCommands`. Studio's whole listing after the test (128 scripts, listing hash 3054067608 on `PlayerData_playtest3`) is exactly this commit's `src` |
| Decision | D-067 (DECIDED 2026-12-24: Andres's "Approve everything" and his card "Test and merge all six"); changes D-039 and D-045; the rule is in [GAME_VISION.md](../../GAME_VISION.md) section 6. No save change |
| Tested | 2026-12-24, 10:00 to 10:13 UTC, in Studio on Andres's laptop over MCP, one player: fresh test store `PlayerData_luck1` (0 keys before). Andres's save was never loaded; the place was never saved or published |
| Result | **PASS**, steps 1 to 6. No fixes needed, no script errors. Step 7 (2 players) needs Andres |
| Score | **6/10**. Every new player now meets a second star about 15 minutes after the first, so around minute 20, where the playtest met none from minute 4 to 33. In Studio the second Legendary came at its ticket (315) 6 sales after `/luck tickets 310`, 2 seconds after the clock passed 15 minutes, and 5 seconds after it on a save coming back at ticket 150. A 500-ticket save got no early star, and no extra star came after the second. Held at 6 because it is invisible when it works, the second star is the same Pellicano with the same banner, and nobody has played those 20 minutes for real yet |

## How it was checked

- **Code and save.** The kit (`second-early-star/studio-kit/` in the project
  files) listed every script against the coordinator's start state (128
  scripts, listing hash 3078411558 = main `4eec6b7` on the empty
  `PlayerData_playtest3`). It then patched the 4 scripts with exact-text
  edits, checking each one's length and checksum before and after:
  BoxOffice and Rarity on main's text, DevCommands on PR 68's, Config on
  PR 67's. Then it pointed `PlayerData` at `PlayerData_luck1`, which had no
  keys, so the first Play made a brand-new save.
- **Probe.** On the client, every server notice (the `Announce` remote: star
  banners are kind "legendary", `/luck`'s answer is kind "info") and every
  ticket sold to a star (the `ServiceFx` remote), with the time. On the
  server, `/luck` prints the rules' state to the Output.
- **Dev commands**, on the test save only: `/staff 3`, `/guests N`, `/luck`,
  `/luck tickets N`, `/luck minutes M`, `/luck new`.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | **New save, real numbers.** Play the fresh save, `/staff 3`, watch the first star come (ticket 30 to 60); `/luck` | **Pass.** At the first guest `/luck` said "session began at ticket 0; first star due at ticket 50". The banner came 297 s after the probe started (about minute 5) as the save reached ticket 50, and the Pellicano paid x15 for its ticket. `/luck`: "1 star(s) this session, 51 tickets sold; session began at ticket 0; second star due at ticket 270-330 or in 14.9 min". After the next guest the ticket was rolled: "ticket 315 or in 14.6 min". Level 3 staff sold about 10 tickets a minute, so ticket 315 would have been near minute 31. In this session the 15 minutes would have brought the second star first, at about minute 20 |
| 2 | **The ticket.** `/luck tickets <its ticket - 5>`, let the Cashier sell: a Legendary banner when the save reaches its ticket; 20 more guests bring no third | **Pass.** `/luck tickets 310`. After 6 sales, 36 s later, the save had passed 315 and the next guest in line was the Legendary, with its banner and red carpet ([picture 01](#pictures)). It paid x15. `/luck`: "2 star(s) this session, 318 tickets sold; ... early stars done: luck and the cap from here". `/guests 20` plus 45 s: 24 guests rolled since that star, none a star |
| 3 | **The minutes.** Start the session's luck over at 0 tickets, get the first star again, then `/luck minutes 15`: the next guest is a Legendary | **Pass.** `/luck tickets 0`, `/luck new`: "no guest rolled yet this session". After a guest: "session began at ticket 1; first star due at ticket 47". `/luck tickets 60`: the first star (D-039) 5 s later. `/luck`: "second star due at ticket 270-330 or in 15.0 min", then "ticket 272 or in 14.7 min". `/luck minutes 15`: the second star 2 s later. `/guests 3` plus 30 s: no star (8 guests since) |
| 4 | **Older saves untouched.** `/luck tickets 500`, `/luck new`, `/luck minutes 30`, more guests: no star forced; `/luck` says "an older save" | **Pass.** After the first guest: "session began at ticket 500; an older save: no early stars". `/luck minutes 30`, `/guests 3`, 40 s: no star, 10 guests rolled |
| 5 | **Coming back.** Leave the test save at 150 tickets, Stop and Play: `/luck` counts the first star as met and shows 15 minutes; `/luck minutes 15` then a guest: a Legendary | **Pass.** `/luck tickets 150`, then Stop: the save was written (the test store then held 1 save). After Play: "0 star(s) this session, 154 tickets sold; session began at ticket 150; second star due at ticket 281 or in 14.5 min". No star came with the first guests, which is right: a rejoin never gets one at its first guest. `/luck minutes 15`: the second star 5.5 s later. `/luck`: "1 star(s) this session, ...; early stars done" |
| 6 | **No errors** in the Output | **Pass.** The client logged no errors or warnings in either Play. The server printed only its start lines, the funnel's "not sent: Studio" lines and `/luck`'s answers |
| 7 | **2 players** (each cinema has its own streak) | Not run: needs Andres |

## Pictures

In the project files, `second-early-star/studio/` (not in git):

- `01-second-star-at-its-ticket.jpg`: the second star's LEGENDARY GUEST!
  banner and red carpet, at ticket 315 (plot sign, player list and chat
  hidden).

## Findings

None that need a fix. Two notes for later:

- **The minutes bring most second stars.** At the pace in this test (level 3
  staff, about 10 tickets a minute), tickets 270 to 330 come near minutes 27
  to 33. So for most new players the second star is the one 15 minutes after
  the first, as the simulation said. Only a player who sells every guest
  meets it at its ticket first.
- **The second star looks like the first**: the same Pellicano, banner and
  carpet. With one star creature in the MVP (D-010), that is expected. The
  next creature (D-038 wave 1) would make the second visit a new surprise.

## Studio afterwards

Kept in the build, as the coordinator asked: main `4eec6b7` + this PR on the
empty `PlayerData_playtest3` (128 scripts, listing hash 3054067608), in Edit
mode and unsaved. The kit's backups were dropped and `_G.lk` cleared. The test
store `PlayerData_luck1` holds 1 test save at about 159 tickets.
