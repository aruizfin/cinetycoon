# PR #44: Busy cinemas: guests walk in from the street, lines keep moving, a full line turns guests away

| | |
| --- | --- |
| PR | [#44](https://github.com/aruizfin/cinetycoon/pull/44) |
| Code tested | `claude/project-thread-leezn5` @ `a54a7e1`: main `a03c46e` (PRs #39, #43 and #41) plus the PR. Then the fix `dbdf9ab` from step B on. Before the test, Studio held main `19de6d3` exactly (82 scripts). The PR's scripts and main's newer ones were patched in from Studio's exact state, each patch checking the script before and after. All 91 scripts then matched `a54a7e1` byte for byte, with `PlayerData` different only in its store name (the test store, below). The second fix, `7d81181` (finding 2), has not been played yet: see the re-checks |
| Decision | None: no decision and no save change. Design: [docs/20-GUEST-ARRIVALS.md](../20-GUEST-ARRIVALS.md), "Busy cinemas" and "A full line" |
| Tested | 2026-12-07, about 20:00 to 20:52 UTC, approved by Andres's card "Yes, test it when Studio is free" (19:51 UTC). Claude played solo in Studio (a 1530 x 607 window) on a new test store, `PlayerData_busytest` (Studio only, never committed). Andres's save was never read or written. The 2-player and phone checks are Andres's |
| Result | **Pass, with 2 findings, both fixed.** (1) Guests who walked away from a line a slow Cashier kept just full were not counted, so no walkers and no notice showed. Fixed in `dbdf9ab` and re-checked in this test: pass. (2) In a busy cinema, the ticket line you see was nearly empty at the 20-guest limit: 1.3 people shown for 10 waiting. With a top Cashier, 64% of tickets flew to nobody. Fixed in `7d81181` (lines come before rooms) and unit tested; the Studio re-test is queued. Everything else passed. In the busy cinema, 149 of 149 new guests walked in from the street and none appeared at the door, against 66 of 84 before. A full line showed a frowning walker, and the notice named the fix every 2 minutes. R1 and R2 from PR #40 passed. Output showed no errors from the game |
| Score | **6/10 for now; the re-test of `7d81181` decides 7.** In a busy cinema, every guest you see now walks in from the street (149 of 149 in the test, against 66 of 84 popping in at the door before). A full line shows on the street as a frowning guest at the door, and tells the owner what fixes it: sell or hire, then "Train your Cashier" every 2 minutes while it lasts. Held back because, as tested, the busy cinema's ticket line looked nearly empty at the 20-guest limit (1.3 people shown of 10 waiting), and with a top Cashier most tickets flew to nobody. `7d81181` should cure that |

Pictures, from the project files only. They are not in the repo, because they come from Andres's Studio:

- `/mnt/project-files/busy-cinemas/screens/pr44-A-walker-frowns-at-door.jpg`: step A, a guest who found the line full frowns at the door.
- `/mnt/project-files/busy-cinemas/screens/pr44-D-walker-and-train-notice.jpg`: step D, the busy showcase. A walker frowns on the sidewalk, another guest crosses the zebra, and the amber notice says "Train your Cashier to sell faster."

How it was checked:

- **Code and save.** I listed every script first: 82, all equal to main `19de6d3`. Main moved twice during the copy (PRs #39, #43 and #41 merged). So the batches were made from Studio's exact state to the merged head, using local throwaway commits that are never pushed. The kit is in the project files: `busy-cinemas/studio-kit/` (`to-a54a7e1/`, `to-dbdf9ab/`, `back-to-a03c46e/`, README). `PlayerData` saved to the test store, so the first Play made a brand-new save: the starter cinema, 12 seats, no staff, the guide on.
- **Server tracker.** It sampled every guest model on the plot 4 times a second, in plot space, where the street edge is z = −64. For each guest it kept:
  - where they appeared;
  - how close they came to the entrance;
  - whether they went past the front edge;
  - renames (a stand-in taking over a buyer);
  - fades.

  It also logged when each walker from a full line appeared, and how many guests were drawn at once.
- **Client listener.** It heard every sale effect (`ServiceFx`) and checked whether the buyer's model was there to fly to. It also logged every amber notice with its time. A second listener checked whether a missing buyer appeared within 2 s (a replication race). None did.
- **Line counts.** A server probe counted, twice a second, the drawn guests standing on the ticket line's path (x −17 to −12, z −50 to −8) against `GuestsWaiting`.
- **Commands and building.** Dev commands were typed in the chat box. The R2 wall used the build remotes (`RequestPlace`, then `RequestUndo`).

## Steps

| # | Step | Result |
| --- | --- | --- |
| R1 | PR #40's avatar re-check: at most 6.0 studs after spawning and after a reset | **Pass.** The player stood 5.89 studs with height scale 0.91, walking at 24. After a reset (respawn in 3.4 s): 5.89 again, at 24. Output had no "[Plots] could not scale" |
| A | **A full line, no staff** (the fresh save's starter cinema), nobody selling | **Pass.** The line filled from the street in about 75 s. Walkers came one at a time (most at once 1), and none went past the front edge. All 6 faded out on the street. The nearest came 3.6 studs from the entrance, with the 😠 showing at about 4.5. The notice came at 58 s: "Your line is full, so guests walk away. Sell tickets, or hire a Cashier." None followed in the next 120 s |
| B | **`/staff 1`**: a level-1 Cashier sells 6 a minute, and guests come 9.6 a minute | **Fail, then pass after `dbdf9ab`.** The line stayed full, at 10 to 11 walked-in guests, but no walker came and no notice for 4 minutes (finding 1). After the fix, on a fresh Play (`/staff 0`, line full, then `/staff 1`): "Sell tickets, or hire a Cashier." at 90 s, then "Train your Cashier to sell faster." at 226 s, 136 s later. Walkers kept coming while the Cashier sold. Before the fix, through A and B, all 50 tickets and 28 snacks flew to a guest |
| C | **`/staff 10`** in the starter cinema | **Pass.** The line was empty within 6 s, and each new guest was served within 0.3 s of walking in. No walkers and no notices over 70 s. From the end of B through C, 4 of 37 tickets and 1 of 22 snacks flew to nobody: the starter cinema was at its 20-guest limit, with the buyer unseen and nobody in line to stand in (finding 2) |
| D | **A busy cinema**: `/showcase` (166 things), `/staff 3`, 10 minutes | **Pass, with finding 2.** 149 new guests: 75 along the sidewalk and 74 over the crossing, none at the door. Stand-ins took over a buyer 144 times. At most 20 were drawn at once. Tickets: 153 flew to a guest and 10 to nobody (6%). Snacks: 94 and 7. "Train your Cashier to sell faster." came at 65, 186, 306, 426 and 548 s, every 2 minutes. 4 walkers came, all in the first 90 s: after that the plot never had 3 places to spare, as designed. But the ticket line you see held 1.3 people on average (0 to 4) while 10.2 guests waited in it. The 20 drawn guests were about 10 at their seats, 2 on the street and 7 elsewhere inside (finding 2) |
| D2 | **`/staff 10`** in the showcase, 2 minutes | **Notices pass, finding 2 again.** No notice came: a top Cashier who can't keep up is a busy cinema, with nothing to fix. 6 to 7 guests waited, and 0.3 showed on the line's path. 62 of 97 tickets (64%) and 36 of 58 snacks (62%) flew to nobody |
| E | **`/legendary` at the limit** | **Pass.** It was drawn at once, past the limit: 21 drawn, which is 20 plus the star. It appeared at the entrance, because a dev command's guest is already in. It walked in, bought a ticket and was seated within 21 s. A Legendary arriving in play at the limit was not set up (it needs a Config edit between plays). It is unit tested; see re-check RL3 |
| G | PR #40's R2: on `/showcase`, a wall at cell (16, 2) inside the street entrance | **Pass.** "Guests can't walk to 99 places in your cinema. Leave a way in, or build a Doorway." UNDO took it back |
| – | Output | No errors from the game in either Play |

Afterwards I put main back: the 3 changed scripts, `GuestDrawing` and `TurnedAway` deleted, and `STORE_NAME` back to "PlayerData_v1". Listing every script again showed all 89 equal to main `a03c46e`, byte for byte, with no test scripts left. The place itself was not saved; Andres saves it (Ctrl+S). The test save stays in `PlayerData_busytest`, with the showcase layout and level-10 staff, and nothing reads that store.

## Findings

1. **A slow Cashier's walk-aways were not counted.** With a level-1 Cashier in the starter cinema, the line filled again 6.25 s after each sale and stayed full only 3.75 s. `GuestQueue.tick` restarted its walk-away count at every sale, so it never reached one guest. 3.6 guests a minute were lost, with no walker and no "Train your Cashier".
   Follow-up: fixed in `dbdf9ab`. The count keeps its remainder between full spells, so they add up to one guest walking away for each arrival interval the line spends full. Two new tests: the old "counts afresh" case now adds up, and a slow seller over 60 s loses 6 of 15 guests where the old code counted 1. Arrivals, money and the rarity rolls are unchanged. Re-checked in step B: pass.
2. **The line you see was nearly empty in a busy cinema.** A guest who misses their walk in stays unseen for the visit (the PR's rule 2), and only a guest on the way home could make room. So the seats kept their places, and the lines got what was left: 1.3 people shown for 10 waiting. The full-line notice then speaks of a line nobody can see. With a top Cashier, the buyer was usually unseen with nobody to stand in for them, so 64% of tickets flew to nobody. That is worse than before this PR for the line, though nobody pops in at the door any more.
   Follow-up: fixed in `7d81181` with `GuestDrawing.whoFades` (6 tests). At the limit, the guest who set off home first still fades first. With nobody on the way home, while more guests sit (or wait by their seats) than stand in the lines, the one who went to their seat first fades out of it (never a star). It evens out: the rooms give way until the lines hold as many guests as the seats. In the test's showcase that is about 7 or 8 each instead of 10 and 1. Re-checks RL1 and RL2.

## Notes

1. **Tickets that flew to nobody at level 3 (6%)** came from an unseen buyer with no standing guest in the line to stand in. It was not a replication race: the 2-second client check saw none of those buyers' models turn up late. Finding 2's fix should cut this too.
2. **Walkers are rare in a busy cinema**: 4 in 10 minutes, all early. That is by design, since they only show while the plot has 3 places to spare. A busy cinema's sign that guests walk away is the notice. [MVP polish]: LINE FULL on the booth sign, which costs no drawn guests.
3. **The first `/staff 10` did not register** (chat focus). Typed again, it worked. The step C numbers come from after it took.
4. **The trackers started after Play began**, so the guests already inside when they started show as "elsewhere": 5 in A, 20 in D. They are not arrivals.
5. **Money per minute** was not compared against main in numbers. The change is looks only, and the full-line count changes no money: `GuestQueue` unit tests cover both.

## Re-checks for the next Studio turn

Copy `7d81181`'s `GuestDrawing` and `GuestNpcs` (or the PR head) onto main, on the test store:

- **RL1.** `/showcase`, `/staff 3`, 5 minutes. The ticket line you see holds several people while it is full: about 5 to 8 of 10 to 12, where it showed 1.3. At least 95% of tickets fly to a guest. Seated guests fade only while more sit than stand in the lines, and a star never does. At most 20 are drawn at once (+2 for stars).
- **RL2.** `/staff 10` in the showcase: most tickets fly to a guest (36% did).
- **RL3.** A Legendary arriving in play at the limit (`studio-kit/star-test-on`, Legendary weight 440, then `star-test-off`): drawn on the street at once, walks in, and is never faded from its seat.
