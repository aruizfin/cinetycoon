# PR #68: Funnel analytics, where new players stop, step by step (D-069)

| | |
| --- | --- |
| PR | [#68](https://github.com/aruizfin/cinetycoon/pull/68) |
| Follows | Item 8 of Claude's MVP gap list (2026-12-24, `/mnt/project-files/playtest-2026-12-24/MVP-GAPS.md`): the closed beta's targets in [docs/17](../17-LAUNCH-AND-MOBILE.md) section 5 can't be measured without it |
| Decision | D-069 (PROPOSED). No save change. One new remote, `BuildOpened` (a client hint that changes nothing in the game) |
| Code tested | `claude/project-thread-8c41m5` at `9cf88f4` (main `2497f38`, with PRs 65 and 66, merged in). Copied onto the build Studio held at the handover: main `2497f38` + PR 67 (`5623892`), which is main `85801c0`'s code since PR 67 merged |
| Approval | The coordinator's handover (2026-12-24 09:31 UTC: test on a fresh store, never save the place, leave PR 68 in the build on the empty `PlayerData_playtest3` if it passes). Andres's card "Test and merge all six" (08:57 UTC) covers the merge once it passes |
| Tested | 2026-12-24 09:32 to 09:40 UTC, by Claude, solo, three Plays, on the new test store `PlayerData_funnel1` (never `PlayerData_v1`). Two players, a phone, a Team Test, a live server and the Creator Hub chart can't be reached from Studio (see below) |
| Result | **Pass, no fixes.** All 10 steps were logged once each, in order, within a second of the action that finished them. Rejoins were silent, `/resetdata` counted as a new player, junk on the new remote did nothing, and nothing printed an error |
| Score | **5/10**: players never see it, but it is how the beta finds the minute strangers quit in, so the next fixes go where they pay |
| Expected score | 5/10 (from the PR, before the test) |
| Why not 6 | Its worth comes only once the beta runs, the chart is read a day later and someone acts on it. Before the beta the team's Roblox user ids must go in `Systems/DevAccounts`, or their own play on the live game counts as new players |

How it was checked:

- **Code and saves.** Exact-text patches for the 5 changed scripts, each
  checked against the text it had to start from (main's, or main's with PR 69
  for DevCommands, which that PR also edits) and the result's length and
  checksum, plus the 4 new scripts in one checked piece each. The whole
  script listing was checked before and after against git's merge of that
  build with this PR. Every Play ran on `PlayerData_funnel1`.
- **What is sent.** In Studio nothing goes to Roblox: at each step the
  server prints `[Funnel] step N/10 "<name>" (not sent: Studio or Team Test)`
  and sets the player's `FunnelStep` attribute. The test read both: the
  server's Output (Studio's Output window and the server's log history) and
  the attribute from the client.
- **Driving it.** The real counter prompts (`InputHoldBegin` with the prompt
  on screen), the B key for build mode, the catalog's Screens tab and Cinema
  Screen card clicked with the mouse, and the game's own remotes for the
  rest (`RequestUpgrade`, `RequestBuyLand`, `RequestPlace`), which the server
  checks as it does for a player. Dev commands typed in chat: `/cash`,
  `/skip` (ends the film so its seats get trash), `/resetdata`.
- **Probes** (Studio kit, `/mnt/project-files/funnel/studio-kit/`):
  `fp-client.luau` logs each `FunnelStep` change, notice, build result,
  land and upgrade level with its time; `fs-server.luau` returns the
  server's `[Funnel]` lines, errors and warnings, with player names and ids
  scrubbed.

## Steps

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Copy and listing | Each script "written" from its base; listing equals git's merge | **Pass.** At the handover Studio held 124 scripts, listing hash 1186780259 on the empty `PlayerData_playtest3`, exactly as the coordinator said (no kit leftovers, Edit mode, not playing). The 5 patches "written (main)", the 4 new scripts written; code 128 scripts, 1297374157 = git's merge; `PlayerData_funnel1` empty; 128 scripts, 2596684124 on it |
| 2 | Join a fresh save | One line `[Funnel] step 1/10 "Joined"`, `FunnelStep` = 1, no AnalyticsService line or error | **Pass.** One line (09:33:36), `FunnelStep` 1, nothing else from the funnel |
| 3 | The guide by hand: sell a ticket, serve a snack, buy an upgrade, clean a seat | Steps 2, 3, 4, 5, each once, in order, within about a second | **Pass.** Ticket sold (cash 0 to 5): step 2. Snack served: step 3. `/cash 6000`: no step. Popcorn Machine 0 to 1: step 4. `/skip` ended the film, 1 seat had trash, cleaned by hand: step 5, 0.2 s later |
| 4 | Open build mode; buy and place a seat | Step 6, then step 7 | **Pass.** B opened build mode: step 6 (the `BuildOpened` hint). A seat placed at the first spot tried: step 7, 1 s later |
| 5 | Buy a land tile before hiring anyone; then hire the Cleaner | No step 9 yet; then steps 8 and 9 together | **Pass.** Tile (2, 3) bought: `FunnelStep` stayed 7 for 6 s. Cleaner hired: "Hired staff" and "Bought land" in the same second (09:35:38) |
| 6 | Buy a 2nd tile and place a 2nd screen | Step 10; nothing after | **Pass.** Tile (3, 3) bought; in build mode no tile wore FITS A SCREEN (a screen fits now); the Cinema Screen card put the ghost at x 21, z 47 (PR 65's spot finder); placed there: step 10, 0.1 s later; nothing more in the next 10 s |
| 7 | Fire `BuildOpened` 20 times with junk arguments from the client | No error; nothing logged | **Pass.** Strings, huge and negative numbers, tables, a Vector3 and a 5,000-character string: no error on either side, `FunnelStep` still 10 |
| 8 | Dev commands and the guide | `/cash 100` still works (the dev command list moved to `DevAccounts`); the guide ran | **Pass.** Cash +100. The guide took the five steps above and closed |
| 9 | Stop, Play again on the same save | No `[Funnel]` line at all | **Pass.** None in about 40 s; `FunnelStep` not set |
| 10 | `/resetdata`, sell a ticket | "Joined", then step 2 (a fresh save is a new player) | **Pass.** "Joined" 0.2 s after `/resetdata`, step 2 after the sale |
| 11 | Stop, Play again, serve a snack | Nothing at the join; then step 3 only | **Pass.** No line at the join; one ticket sold (no step: already counted), snack served: step 3 alone |
| 12 | Output | No errors or warnings from the game's scripts | **Pass.** All three Plays, client and server: none. The Output held the game's 3 start lines and the `[Funnel]` lines only |
| 13 | End | `PlayerData_playtest3` empty; PR 68 kept in the build | **Done.** `PlayerData_playtest3` empty before the switch; "kept: 4 new scripts unmarked, 6 backups dropped"; 128 scripts, listing hash 2443075146 = main `85801c0` + PR 68 from git; Edit mode, the place never saved, kit cleared |
| 14 | Real events: a live server, a Team Test, the team's accounts, the chart a day later; 2 players; a phone | | Can't be checked from Studio: Studio never sends (by the code and by Roblox). The send check (Studio, Team Test, a public or player-owned private server) and the steps' rules are unit-tested (`tests/Funnel.spec.luau`, 20 tests), and the call's arguments are type-checked against Roblox's API. The first real check is the beta's first day |

What the test leaves for the beta:

- **Fill in `Systems/DevAccounts`** with each teammate's Roblox user id before
  the beta (it is still empty): those accounts are left out of the funnel and
  are the only ones that may use dev commands on a live server.
- **Two steps last for one session only** (a seat cleaned by hand, build mode
  opened): a player who stops between them does them again after a rejoin and
  they are logged again. Roblox counts only the first, so the chart is right;
  each repeat costs one of the server's 120 + 20 per player requests a minute.
- **Read the chart a day late.** Creator Hub draws funnels about a day after
  the events, so the beta's first answers come on its second day.
