# PR #111: A long visit no longer gets heavier: screen animations let go of their memory

| | |
| --- | --- |
| PR | [#111](https://github.com/aruizfin/cinetycoon/pull/111) |
| Follows | Claude's last full playthrough before the beta, on main `c8545f9` |
| Tag | [MVP] |
| Code tested | `claude/project-thread-leezn5`: `Client/Ui/Kit`, one line in `Kit.tween` |
| Decision | None. No save change, no new remote, no price or rule |
| Tested | 2026-12-26, by Claude: the test suite in Lune, the whole game on a stand-in for Roblox, and Studio on main `c8545f9` plus this PR (163 scripts, listing `1269498981`; the test stores `PlayerData_final2`, `PlayerData_final3` and `PlayerData_finalD`) |
| Result | **PASS**, 12 of 12. Not tried on a real phone |
| Score | **3/10**: nobody sees it, but a long visit no longer gets about 70 MB heavier every hour, which a phone with little memory may not have. A must-have, scored low for fun on purpose |
| Expected score | **3/10**, written down before the Studio test: nobody sees it, it keeps a long visit from getting heavier |

## The problem

Every small animation on the screen goes through `Kit.tween`: the pop of a
button, the flying coins, the "+$" over a counter, the cash counting up. To
clean up after itself, it connected a function to the tween's own `Completed`
event, and that function used the tween. The tween held the function and the
function held the tween, so neither ever left memory: not when the animation
ended, not when the thing it moved was gone.

The staff of a busy cinema sell something every second, so it grew with nobody
touching anything. After the 62 minutes of the playthrough the player's side
still held 19,251 finished tweens and 31,051 waiting functions.

The fix is `:Once` in place of `:Connect`: the function lets go of the tween
the moment the animation ends, is replaced by another one, or loses the thing it
was moving. All three were checked in Studio.

## Before and after

"Before" is the playthrough itself, from an empty save: four screens from
minute 36, 96 seats from minute 41, everyone at Lv 10 from minute 46. "Now" is
that finished cinema, full from the first minute, with Effects on Low and then
on Full.

| | Before (`c8545f9`) | Now |
| --- | --- | --- |
| The game's own memory on the player's side, lowest of each half minute | 17 MB at minute 15, 31 at 39, 47 at 52, 54 at 59 | 8.4 MB at minute 3, 8.5 at 30, 8.9 at 60; then with Effects on Full 8.2 to 8.7 from minute 65 to 75 |
| Growth in the full cinema with nobody touching anything | about 1.2 MB a minute, 72 an hour | 0.4 MB an hour, from another place (see below) |
| Finished tweens still held | 19,251 after 62 minutes | 0 to 4 at any moment: the ones playing right then |
| Waiting functions (threads) | 31,051 after 62 minutes | 450 to 630 |

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The function lets go of the tween when it ends, when another one takes over, and when the thing it moves is destroyed | PASS | `tests/KitTween.spec.luau`, 4 tests on the real `Kit` with events that arrive late, as they do in this place. 3 of the 4 fail on the old code |
| 2 | Whole suite and checks | PASS | 2,312 passed, 0 failed (4 new); StyLua, Selene, luau-lsp strict on both solvers clean |
| 3 | The whole game from the first ticket to goal 51, on a phone and with a mouse, on the stand-in | PASS | All 51 goals in both, every reward once, 12 times leaving and coming back, 0 errors |
| 4 | Studio: the full cinema for an hour with nobody touching anything, then 15 minutes more | PASS | The table above. The server's side: 5.0 to 5.4 MB, level |
| 5 | The same, after four rounds through every menu, every build tab and an item in hand | PASS | 8.0 to 8.1 MB, no tween held |
| 6 | The animations still play: buttons pop, coins fly to the cash, "+$" rises, the cash counts up, panels open and close, the goal chip folds and opens | PASS | Seen in the pictures of the playthrough |
| 7 | Leaving and coming back | PASS | 153 things, 12 tiles, 51 goals, 9 awards, 5 stars, the name and the settings are back; Welcome Back pays once (+$89,450 for an hour) |
| 8 | Every menu and all 8 build tabs on a simulated iPhone 7 | PASS | Nothing cut off, covered or too small to tap |
| 9 | A new player's first five minutes on it, by touch | PASS | The 5 steps, three seats from three taps on PLACE, the cinema named; Effects on LOW |
| 10 | Two players on one server, two visits, one leaves and a third joins | PASS | 87 of 88 right. The other was the test's own: it couldn't read "546.1K" and passed once it could |
| 11 | Frames | PASS | 60 a second at minutes 61 and 76, slowest frame 28 ms |
| 12 | Output | PASS | No warning and no error of the game's |

## Problems and rough edges

- **What still grows: 0.4 MB an hour.** `Client/ScreenOff` keeps the sparkles of
  each special guest it switched off after that guest has left: 139 of them
  after the hour with Effects on Low, about 3 KB each. It waits for `Destroying`,
  and Roblox doesn't say that on the player's side when the server removes a
  guest or when one is too far away to stay loaded; it only says that the parent
  changed. Far too small for anyone to notice, so it stays as it is for the beta
  and is on the list for after it ([Release]). With Effects on Full it doesn't
  happen: none held after ten minutes.
- **Not tried on a real phone.** That a phone with little memory would have
  closed the game after a long visit is a guess. The numbers above are not.
- The whole playthrough on `c8545f9` (all 51 goals, 9 awards, 14 films, 9
  creatures, every building tool) ran before this fix. With it, the parts above
  were played again in Studio, and the whole game on the stand-in.
- Roblox's own memory count (3.7 GB in Studio, with the editor in it) is too big
  and too restless to show 1 MB a minute. The lowest heap of each half minute
  does. How to look for the next leak:
  [15-PERFORMANCE.md](../15-PERFORMANCE.md) section 4.
