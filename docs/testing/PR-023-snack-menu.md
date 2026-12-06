# PR #23: Snack menu (popcorn, soda, hot dogs, nachos and wings)

| | |
| --- | --- |
| PR | [#23](https://github.com/aruizfin/cinetycoon/pull/23) |
| Code tested | `claude/project-thread-caesqi` @ `ae3047c`: main's game code (`599ea94`) plus the 15 files listed in the PR (3 new: `SnackOrders`, `SnackBar`, `SnackBubbleController`). Each copied script was checked byte for byte against the branch (length and checksum). After the test, main merged in PR #28 (films and the projector) at `e74f663`: only the docs conflicted, and the 443 unit tests pass. That merge was not played in Studio |
| Decision | D-032 (a small snack menu is [MVP], 1 guest in 4 buys no snack, sizes [Release]); plan in [docs/11-SNACK-MENU.md](../11-SNACK-MENU.md) |
| Tested | 2026-12-06, about 01:50 to 02:08 UTC. Claude played solo in Studio (a 1278 x 607 window) on Andres's save: $11,516, Ticket Booth level 6, Popcorn Machine level 5, Cashier 3, Snack Worker 1, Cleaner 3, 19 placed items. The 2-player and phone checks are Andres's |
| Result | **Pass.** All 10 steps passed and no fix was needed. In two steps the plan expected the wrong thing: S7's orders bubble is hidden while a snack worker is hired, and this save's popcorn costs $8, not $5. S6 and S9 were partly checked by numbers, not on screen (see the table) |
| Score | **7/10**: guests now choose what they eat (1 in 4 skips snacks, the rest order what they crave or walk past with "🧀?"), their orders show over their heads and fly to them, every item you add puts its machine on the counter, and the menu adds 20 goals up to a $25,000 wings machine; held back by the same hold of E for every order, emoji icons until the UI restyle, and a level-1 snack worker who falls behind a busy cinema |

How it was checked:

- I copied the 15 files into the DEV place and pressed Play.
- I watched the snack bar through a camera held behind the counter.
- On the server I read each guest's `SnackOrder` and `SnackMissed` attributes and the snack bar's `SnackOrder` attribute.
- I served orders by holding the snack bar's prompt with the character in front of it.
- I typed the dev commands into the chat box and opened Upgrades by clicking the rail.
- I read Andres's save from the DataStore before and after the test.
- I looked at screenshots during the test but did not save them.

Afterwards I put main's 12 files back and deleted the 3 new modules. All 67 scripts then matched the listing I took before the test, byte for byte.

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| S1. Two shows with only popcorn on the menu | Pass | 29 tickets were sold. 14 guests ordered popcorn (48%), inside the plan's range of 35% to 75%. The other 15 went straight to their seat: 6 weren't hungry, and 9 wanted a food he doesn't sell yet (nachos 6, hot dog 2, wings 1). The snack line showed 🍿 bubbles. The prompt said "Serve popcorn" while someone waited and "Serve snacks" while nobody did. Popcorn sold at $8 (Popcorn Machine level 5) and tickets at $17 |
| S2. Open Upgrades | Pass | The panel had three sections: Counters, Menu, Staff. The Menu header said "56% of guests buy a snack". The rows not on the menu said "Not on menu" and what each would bring: Hot Dog "$14 each, 18% of guests want one", Nachos "$20 each, 12%", Wings "$32 each, 8%", Soda "$4 each, 50% of orders add one". ADD cost $150, $500, $3,000 and $25,000. Wings' ADD was greyed out because he had $11.5k. Rows go cheapest first, as in every section, so Soda's $150 ADD sat above Popcorn |
| S3. ADD Soda, then Hot Dog | Pass | Both toasts showed: "Soda added to the menu!" and "Hot Dog added to the menu!". A soda fountain and a hot dog roller appeared on the counter next to the popcorn machine. The header went to 65%, and both rows turned into Lv 1 rows with BUY |
| S4. Serve by hand | Pass | A hot dog + soda order paid $18 ($14 + $4). Bits of food popped while I held E, and each item flew to the guest. The guest walked to their seat with one item in each hand. Bubbles like 🍿🥤 showed over the line |
| S5. Cravings you don't sell | Pass | "🧀?" showed over guests who wanted nachos, and "🌭?" before hot dogs were on the menu. Each bubble cleared after about 3 s. Other guests settled for popcorn (counted in S1) |
| S6. `/legendary` | Pass; the bubble's height checked by numbers | 6 Pellicanos came. All 6 ordered and paid 15 times the order: $120 for popcorn, $180 for popcorn + soda, $270 for hot dog + soda. The items sat in the tips of its wings. I checked the bubble's place above the LEGENDARY label from its settings (3.05 studs up plus 52 px, over a 2.5-stud label), not on screen |
| S7. The snack worker | Pass; the plan's check was wrong | His snack worker (already hired, level 1) served whole orders, one job per order. The plan expected the "N orders" bubble over the bar to count orders. That bubble hides while a snack worker is hired (by design since PR #18), so there was nothing to count |
| S8. `/menu 5`, then `/menu 0` | Pass | With `/menu 5`, all four machines showed and the header said 75%. Level-5 prices were Soda $8, Hot Dog $22, Nachos $32 and Wings $52. After `/menu 0`, the four machines went (the popcorn machine stayed) and the header said 56%. A nachos + soda order rolled before `/menu 0` was still served, at the first prices ($24) |
| S9. Move the snack bar and back | Pass; moved with the remote | I moved it from grid (37, 5) to (37, 9) and back with `RequestMove`, the remote that build mode's MOVE sends, not by dragging in build mode. The machines and the snack worker went with it, and the prompt still named the front order |
| S10. Put his cash back | Pass, but $17 over | I ran `/setcash 11516`. One ticket sold before Play stopped, so the save holds $11,533 |

Andres's save after the test, read from the DataStore:

| What | Value |
| --- | --- |
| Save version | 4 |
| Menu items | the 4 new ones saved at level 0 (older code ignores them) |
| Snack bar | back at grid (37, 5) |
| Placed items | 19 |
| Land | unchanged |
| nextPlacedId | 83 |
| Session lock | released |
| snacksSold | 683 before, 799 after (from the test's guests) |
| ticketsSold | 1,323 before, 1,485 after (from the test's guests) |

A copy of the save from before the test is in the project files, `snack-menu/andres-save-before-snack-test.json`.

## Findings

1. **A level-1 snack worker falls behind a busy cinema.** This problem is older than this PR.
   - Andres's cinema sold about 9 tickets a minute during the test (162 in about 18 minutes).
   - His level-1 snack worker serves 5 orders a minute.
   - Before the menu, every guest ordered, so the snack line grew. Unless the owner helped, guests gave up after 30 s (`SNACK_PATIENCE_SECONDS`).
   - With popcorn only, about 56% of guests now order, about 5 a minute: right at the worker's pace.
   - With every item on the menu (75%, about 7 a minute), the line grows again.

   Training the worker to level 2 (9 a minute, $1,450) fixes it in play, so this is a balance question for the economy plan, not a bug. The snack worker could start at 6 or 7 a minute (`Config.Upgrades.SnackWorker.rateBase`).

Notes, not bugs:

1. In S1, nachos were 6 of the 9 cravings he doesn't sell. The weights expect about 3, so 6 or more happens about 1 time in 30. The 20,000-guest unit test shows the roll matches its weights, so I put this down to chance. Worth a look in the next long playtest.
2. The Menu section puts Soda above Popcorn. That is the panel's rule in every section: rows go cheapest first, so the next thing you can buy sits on top.
3. The plan assumed Popcorn Machine level 2 ($5 a popcorn). Andres's save is at level 5 ($8), so S4 and S6 use $8.
4. Not tried: a phone, 2 players, and a brand new save. Unit tests cover the new-save rule (every guest orders until the first snack is served).

## Score

**7/10.** Guests now choose what they eat. 1 in 4 skips snacks, and the rest order what they crave or walk past with "🧀?". Their orders show over their heads, fly to them and go to their seat in their hands. Every item you add puts its machine on the counter. The menu adds 20 goals, up to a $25,000 wings machine. All 10 steps passed with no fix.

It is held back by three things:

- Every order is the same hold of E.
- The icons are emoji until the UI restyle.
- A level-1 snack worker falls behind a busy cinema.

I expected about 6. It plays better than planned because the misses ("🧀?") and the machines that appear put the menu in the world, not only in a panel.

What would raise it to about 8:

- Serving that differs by item (a pour for soda, mustard on the hot dog).
- The Marquee Night icons on the bubbles and rows (PR #26).
- A snack worker who keeps up.

Sizes ([Release]) add a real choice later.
