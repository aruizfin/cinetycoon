# PR #55: Next goals after the guide, the NEXT GOAL chip

| | |
| --- | --- |
| PR | [#55](https://github.com/aruizfin/cinetycoon/pull/55) |
| Decision | D-054 ([docs/24-GOALS.md](../24-GOALS.md)), save v13 (`goals`, and `goalsCatchUp` on saves from before the chain). The Cashier sells 10 tickets a minute at level 1 (was 6, D-022) |
| Code tested | `claude/project-thread-kw93dh` @ `b5c6411` on main `fc43e9e`, then the fixes the test found: `da18d5e` and `d959455`. Before the test Studio held main `fc43e9e` exactly (104 of 104 scripts, listing hash 369258289). The PR's 14 scripts were copied in and checked by length and checksum: new `Logic/GoalChain`, `Systems/Goals`, `GoalController`; changed `Config`, `Logic/ProfileSchema`, `Systems/Remotes`, `Systems/DevCommands`, `Main.server`, `Tutorial`, `TutorialController`, `ToastController`, `HudController`, `BuildController`, `Main.client`. After the copy: 107 scripts, every one equal to `b5c6411` but `PlayerData` (the test store's name); after each fix the same check against the fixed head (107 of 107, listing hash 1404068070 with the old-save store) |
| Tested | 2026-12-10, about 10:16 to 10:35 UTC, on Andres's card "Yes, and Cashier sells 10/min". Two new test stores: `PlayerData_goals1` (a brand-new save) and `PlayerData_goalsold1` (a copy of an old save, step 8). His own save was never loaded. 5 Plays. A real phone and 2 players are Andres's |
| Result | **Pass after 5 small fixes, all in the chip's drawing.** A new save runs the guide with the chip hidden, then the chip takes over under the cash: 24 goals in a fixed line, each paid by the server the moment it is done (a cheer, coins flying to the cash, then the next goal), or as a toast when build mode or a menu is open. A tap goes where the goal is done. A goal done early is paid when its turn comes, a rejoin carries on where it was with nothing paid twice, and an old save starts at its first unmet goal with no windfall. The Cashier sold 10 tickets in 54 s. Found and fixed: every line of the chip drew at 8 px; the bar's words and the reward were too small on a phone; with the chat open on a narrow window the chip could slide off the screen; the outline changed width after the first highlight |
| Score | **7/10**: A new player now always has a next step: after the guide a NEXT GOAL card under the cash names one of 24 goals (4 more seats, Ticket Booth Lv 3, hire a Cleaner ... a 3rd screen), shows how far along it is or what the next step costs, pays $75 to $2,000 the moment the server sees it done with a cheer and coins, and a tap goes straight to the build tab, card or land that does it; the Cashier now sells 10 tickets a minute, enough for the 12 starter seats. Held back because nobody new has played it yet, the goals are one fixed line with no choice, and phone and 2 players aren't tried |
| Expected score | 7/10: a goal on screen all through the first hour is what most kept-new-player tycoon games have and this one lacked; it can't reach 8 until a playtest shows players read and follow it (from the plan, before the test) |
| Why not 8 | The chain is only as good as the first hour it paces, and that is not measured with a real new player yet. One fixed line also means a player who wants something else (more land before more seats) waits for its turn to be paid |

How it was checked:

- **Code and saves.** The whole script listing was checked before and
  after every copy (above). Steps 1 to 7 and 9 ran on a brand-new save in
  `PlayerData_goals1`. For step 8, the save left in the test store
  `PlayerData_playtest1` by Claude's playtest of 2026-12-09 (saved by
  older code, version 11) was copied into `PlayerData_goalsold1` with its
  session lock cleared; `PlayerData_playtest1` itself was not changed.
- **Driving it.** Real clicks on the chip, the HUD rail, the panels and
  DONE; dev commands typed in chat (`/cash`, `/skip`, `/goals`); purchases
  sent through the same remotes the buttons use (upgrade, place, buy
  land) where a click would only add camera work; the guide's own steps
  (sell a ticket, serve a snack, clean) done by a small client helper, as
  in earlier tests.
- **Probe.** `probe-goals.luau` (in the Studio kit,
  `/mnt/project-files/goals/studio-kit/`) logged every cash change, `Goal*`
  attribute, `GoalDone` event, toast and chip state with times, client
  side.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | New save: the guide runs, the chip hides; the guide's last card says where the goal is; the chip shows | Pass: hidden through all 5 guide steps (the server already published goal 1, 12/16 seats); the last card says "You're running a cinema! Your next goal is up top, under your cash."; the chip then shows. See note 1 |
| 2 | The chip on PC and at phone size; it slides clear of the chat | **Findings 1 to 5**, fixed in `da18d5e` and `d959455`. Re-check: text 14, 18, 15 and 14 px on PC (header, goal, reward, bar), 12, 17, 13 and 12 px at phone size (iPhone SE sideways), one line each; clear of the chat on windows 900 px wide and up, on screen at 700 and 800 |
| 3 | Goal 1 in build mode (the guide's last step opens build mode on Seating) | Pass: a seat row placed, 0.4 s later the toast "Goal done: Build 4 more seats! +$75" under build mode's top bar and +$75; leaving build mode shows goal 2 |
| 4 | With the chip on screen, finish a goal (Ticket Booth to Lv 3) | Pass: GOAL DONE! in green with a check and a full bar, 6 coins fly from the reward to the cash in about 1.2 s, then NEW GOAL! 3/24 for 2.5 s, then NEXT GOAL. The same for the Soda and Popcorn goals. The sound plays by the code's report only (Claude can't hear Studio) |
| 5 | Taps | Pass: a decorations goal opens build mode on Decor; Hire a Cleaner opens Staff with the Cleaner's card lit gold; Add Soda opens Upgrades with Soda's card lit gold; a seats goal opens build mode on Seating; Buy a land tile opens build mode with "Tap a price tag on the land for sale to buy that tile." Goals done while build mode or a menu is open arrive as toasts ("Goal done: Place 3 more decorations! +$100", "Goal done: Hire a Cleaner! +$100", "Goal done: Reach 20 seats! +$100") |
| 6 | The cash bar | Pass: "$394 / $400" with the plain outline; after `/cash 10`, "Ready to buy!" and the gold outline. Level goals show "Lv 3/5" with the gold outline once the next level is affordable |
| 7 | A goal done out of turn; `/goals`; rejoin | Pass: the Cashier hired while goal 5 showed was not paid then; buying a land tile (goal 8) paid +$150 and on the next half-second tick "Goal done: Hire a Cashier! +$200", then goal 10. `/goals 16` and `/goals 10` moved the chain and paid nothing. After Stop and Play the chip was at NEXT GOAL 10/24 with no goal paid; the cash was the saved cash plus two tickets sold meanwhile (a Legendary's $165 and a $11 one) |
| 8 | An old save (version 11: 40 seats, 2 screens, 6 tiles, $3,773, Ticket Booth 3, Popcorn 2, Cashier 2, Cleaner 2, Snack Worker, Soda, Hot Dog) | Pass: no goal paid and no cash jump on load ($3,784: one ticket); the chip started at NEXT GOAL 3/24 "Place 3 more decorations", 2/5. Three plants: +$100, then straight to 7/24 (Popcorn Lv 3): goals 4 to 6, which that cinema already met, were marked done without a reward. Popcorn Lv 3: +$100, then straight to 11/24 (Ticket Booth Lv 5): goals 8 to 10 the same |
| 9 | Cashier level 1 | Pass: 10 tickets in 54 s (the first after 6.1 s, then about every 6 s); the Staff card says "Sells 10 tickets a minute" |
| 10 | Phone in hand, 2 players | Andres's |

## Findings

1. **Every line of the chip drew at 8 px.** The chip turned `TextWrapped`
   off on its four labels to keep each on one line. In Roblox that also
   turns `TextScaled` off, so the text fell back to its size of 8 px: the
   goal was barely readable on PC and not at all on a phone. (Checked on a
   fresh label in Studio: turning `TextWrapped` off turns `TextScaled`
   off; turning `TextScaled` on turns `TextWrapped` back on.)
   Follow-up: fixed in `da18d5e`: the labels keep Kit's defaults
   (scaled, wrapped); in rows this flat the text stays on one line and
   shrinks to fit. Re-checked (step 2): the longest goal, "Upgrade Ticket
   Booth to Lv 5", is one line at 18 px on PC and 17 px at phone size.
2. **The bar's words were small on a phone** (10 to 11 px with scaled
   text, in a row 24% of the chip's height).
   Follow-up: fixed in `da18d5e`: the rows are header 6 to 29%, goal 32 to
   63%, bar 65 to 93%. Re-checked: 12 px at phone size, 14 px on PC.
3. **The chip could slide off a narrow screen.** It slides right to clear
   Roblox's chat window; below about 830 px wide there is no room, and the
   shared dodge then pushes it right anyway (by 310 px on a 700 px window).
   Follow-up: fixed in `da18d5e`: the chip's slide is clamped to the
   screen (8 px from the edge); on a window too narrow to clear the chat
   it stops partly under the chat. The shared dodge the counter bubbles
   use is unchanged. Re-checked with the live chat's rects: clear of it at
   900, 1,000, 1,100 and 1,530 px wide, on screen at 700 and 800.
4. **The outline changed width** from 3 to 2.5 the first time the gold
   highlight turned off. Follow-up: fixed in `da18d5e` (it starts at 2.5).
5. **The reward was 11 px at phone size** (found in the re-check).
   Follow-up: fixed in `d959455`: 13 px at phone size, 15 on PC. Re-checked.

## Notes

1. **No "NEW GOAL!" for goal 2 after the guide.** On a new save goal 1
   (4 more seats) is usually done in build mode, which the guide's last
   step opens, so the chip's first showing is goal 2 as NEXT GOAL, without
   the 2.5 s NEW GOAL! flash. The toast and the guide's last card cover
   it; left as it is.
2. **Under the chat on narrow windows.** On a PC window under about 830
   px wide with the chat open, the chip sits partly under the chat
   (finding 3). Roblox's chat is closed by default on phones.
3. **`/goals N` pays met goals again.** It marks goals 1 to N-1 done and
   the rest not, so a goal from N on that the cinema already meets is
   paid again on the next ticks. A dev command for tests only.
4. Screens: `/mnt/project-files/goals/screens/` (`pr55-01` to `pr55-08`
   the steps, `pr55-20` and `pr55-21` the re-check on PC and at phone
   size, `pr55-contact-sheet.jpg` all of them).

## Re-checks

All five findings re-checked in Studio on `d959455` (steps 2 and 5).
Phone in hand and 2 players are Andres's. After the merge Studio gets main
with `PlayerData_v1` back (Andres's card).
