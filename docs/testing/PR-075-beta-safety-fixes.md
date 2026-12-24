# PR #75: Beta safety: a quick rejoin can't roll back a save, dev commands hidden in live chat

| | |
| --- | --- |
| PR | [#75](https://github.com/aruizfin/cinetycoon/pull/75) |
| Follows | The beta safety review of 2026-12-24 (cheating, saves, phones) on main `63403e9`: the two clear bugs it found. The rest of its findings need Andres, the team or a decision, not this PR |
| Code tested | `claude/project-thread-5xrzc4` @ `fde82cc` (main `63403e9` + this PR): `Systems/PlayerData`, `Systems/DevCommands` |
| Decision | None. No save change (still v16), no new remote |
| Tested | 2026-12-24, by Claude, in Lune with the real scripts and fake Roblox services (locally and in CI). Studio check: **pending**, waiting for Studio to be free (Andres may be playing) |
| Result | **PASS** in Lune and CI. Studio: pending |
| Score | **4/10** (expected, before the Studio check). Players never see it when all goes well. It stops a rollback that hits players who rejoin fast while the DataStore is slow, the kind of bug that turns into "lost my progress" reviews in a beta, and it stops testers asking why /cash does nothing. A must-have for the beta, scored low for fun on purpose, like PR #7 |

## Checks

The first four run the real `PlayerData` against a fake DataStore that takes
real time and can fail (`tests/PlayerData.spec.luau`, "coming back to the
same server"). The last two run the real `DevCommands` with fake services
(`tests/DevCommands.spec.luau`).

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Back on the same server while the last visit's final save is retried after a failure: loads the newer save | PASS | On main's code: "expected 50, got 0", the rollback |
| 2 | Back on the same server while the last visit is still loading: the new visit keeps the lock | PASS | On main's code the late hand-back cleared the new visit's lock ("attempt to index nil with 'jobId'"), so another server could load the save too |
| 3 | Leaves again while waiting: nothing loaded, no lock left, no warning | PASS | New path; guards the wait |
| 4 | A second device joins before the first is removed: it waits, then loads the newer save | PASS | On main's code it loaded at once ("expected nil, got table") |
| 5 | Live server: every dev command does nothing for a player outside DevAccounts, and none is suggested in chat | PASS | On main's code all were suggested (AutocompleteVisible true) |
| 6 | Live server: a teammate's `/cash 500` works. Studio: anyone's works, and all are suggested | PASS | |
| 7 | Whole suite and checks | PASS | 1,477 passed, 0 failed (main 1,468); the PlayerData tests 7 runs in a row; StyLua, Selene (stand-in std), luau-lsp strict on both solvers clean; CI green on `fde82cc` |
| 8 | Studio, a fresh test store (never `PlayerData_v1`): load, `/cash 100`, typing "/" lists the dev commands, Stop, Play again: the save comes back with no warnings | PENDING | |

## Problems and rough edges

- The same-server rejoin can't be played in Studio: one Play is one server
  and one visit. The tests cover it, and Andres's real-phone hour checks it on
  a live server (leave, rejoin within 10 seconds).
- Hidden chat suggestions only show on a live server (Studio lists them on
  purpose): also on the real-phone checklist.
- A player whose last visit's final save is stuck for more than 30 seconds is
  now kicked ("Please rejoin in a minute") instead of silently loading older
  progress. It only happens when the DataStore is in trouble.

## Score

**4/10** (expected). Invisible when all goes well; it closes the one way the
review found for a player to lose progress, before strangers play.
