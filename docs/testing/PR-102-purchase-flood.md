# PR #102: A flood of faked purchase events can't slow a server down (the second beta safety review)

| | |
| --- | --- |
| PR | [#102](https://github.com/aruizfin/cinetycoon/pull/102) |
| Follows | The second safety review before the beta (Andres, 2026-12-25 23:45 UTC): everything merged since [PR #79](PR-079-live-store-guard.md), up to main `4bd7045` |
| Code tested | `claude/project-thread-5xrzc4`: `Systems/Passes`, `Systems/Films`, `Systems/Build` |
| Decision | None. No save change (v20 on main since PR #103), no new remote |
| Tested | 2026-12-25 and 26, by Claude: the test suite in Lune, the whole game (server and client) in Lune on a stand-in for Roblox, and solo in Studio on main `1e19a57` plus this PR (153 scripts, listing `1863578320`, a test save) |
| Result | **PASS**, 8 of 8 |
| Score | **3/10**: players never see it; it stops one cheater from slowing a server and holding up real purchases |

## The fix

Roblox's `PromptGamePassPurchaseFinished` comes from the player's own
computer, so a cheater can send it as often as they like. A faked one never
gave a pass (PR #75), but each one started seven ownership checks spread over
45 seconds.

| 480 fake events a second for 10 seconds, one player | Main | This PR |
| --- | --- | --- |
| Checks waiting at the worst moment | 4,805 | 1 |
| Questions to Roblox, up to a minute later | 62,402 | 19 |
| Pass given | no | no |

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | 1,000 fake events at once: one question at once, the six checks after it, nothing left waiting | PASS | `tests/Passes.spec.luau`; fails on main |
| 2 | A purchase made 40 s after another window closed still gets all its checks | PASS | same file |
| 3 | A player who leaves during the checks: nothing asked, nothing left running | PASS | same file |
| 4 | A real purchase counts at once when Roblox confirms it, and within about 14 s when Roblox still remembers a "no" (as before) | PASS | same file, unchanged tests |
| 5 | A save whose goals list is missing or broken gets the opening reel and no error | PASS | `tests/FilmsSystem.spec.luau`; fails on main |
| 6 | Whole suite and checks | PASS | 2,089 passed, 0 failed with main `4879c12` (PR #103) merged in; StyLua, Selene, luau-lsp strict on both solvers clean; CI green |
| 7 | Studio, real Roblox: 2,400 "window closed" events in 5 s | PASS | Server frames as when quiet: mean 16.7 ms and worst 21 ms in the flood, 17.0 and 33 ms before it. 14 questions to Roblox in the 50 s after it (six checks of two passes, and the regular check), where the old code would have asked 28,800 times. No warning or error |
| 8 | Studio: the game starts clean, the Shop and `/pass` work as before | PASS | No warning in Output; both cards in the Shop say OWNED on the account that owns them; `/pass DoubleCash off` hides the gold 2X at once, `on` brings it back |

## What the review checked and found in order

| Area | How | Result |
| --- | --- | --- |
| Cheating | 24,000 junk and nearly right requests over all 15 request remotes | No script error, no free cash, no locked award placed |
| Old saves | A full cinema saved as each version from v6 to v19, then loaded | All reach v19 with all 166 items and the same cash |
| Broken saves | `lastOnline` as text, in the future or missing; a save from a newer version | Nothing extra paid; the newer save is refused and kept |
| Paid twice | Offline earnings: leave before the pay (3 times), rejoin after it, Roblox's pass answer slow or never there; goals, films, awards, stars | Paid once each time; leaving before the pay keeps the time owed |
| Leaks, server | 18 players with full cinemas, staff and stars came and went | Objects, connections and all per-player tables back where they started |
| Leaks, phone side | The whole client for 10 minutes and 600 guests, then the owner leaves | No list keeps growing; only the map is left |
| Slowdowns, phone side | Script time of every controller per frame in a full four-screen cinema | Nothing new stands out; see the first rough edge |

## Problems and rough edges

- Studio's tools may not send Roblox's own event (it needs a right only
  Roblox's scripts have; cheating programs take it). Check 7 called the same
  handler through a second, temporary way in, taken out again after the test.
- Build mode reads the whole cinema again about three times a second. In a
  full cinema (166 items) that is the client's biggest single step (about
  2.4 ms on the test machine, more on a slow phone). It was there before
  PR 79. Reading again only after a change would remove it. [Release]
- A save without its `stats` or `upgrades` would load and then error again and
  again. The game never writes one, so nobody can have it. Filling the gaps
  on load would be safer. [Release]
- If drawing an award's picture ever failed, no more award cards would show
  until the player rejoins. Nothing known makes it fail. [Release]
- The stand-in says nothing about real frame rates, memory or the network:
  the phone hour still has to.
