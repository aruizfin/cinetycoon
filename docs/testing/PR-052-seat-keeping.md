# PR #52: Busy cinemas: a guest who sits down keeps their seat with a top Cashier

| | |
| --- | --- |
| PR | [#52](https://github.com/aruizfin/cinetycoon/pull/52) |
| Follows | [PR #44](PR-044-busy-cinema-arrivals.md), finding 3 (a top Cashier's pace emptied the rooms) and its re-check RL4 (rooms only eased: 3.7 guests seated) |
| Code tested | `claude/project-thread-leezn5` @ `425bd26`, which is main `fe9407d` (PR 50, the building pass) plus the PR. Before the test Studio held main `fe9407d` exactly (98 of 98 scripts, checked by length and checksum). The PR's 2 scripts were patched in and checked the same way: `Logic/GuestDrawing` and `Systems/GuestNpcs`. Main `bdd9d99` (PR 51, the Settings gear) was merged into the branch after the test; the two share no files, and 1,059 Lune tests pass on the merge |
| Decision | None: no save change, no new decision (a tuning of docs/20's "Lines before rooms" row) |
| Tested | 2026-12-09, about 00:00 to 00:13 UTC. Claude played solo in Studio on a fresh test save, approved by Andres's card "Test PR 52 in Studio now" (his own save was never loaded). A real phone and 2 players are Andres's, though the PR changes nothing on screen but who is drawn |
| Result | **Pass, no findings.** With a top Cashier the rooms held 10.2 seated guests on average (3.7 in RL4), no guest faded from a seat sooner than 20 s after sitting down, and nobody faded on the way to a seat (59 did in RL4's 171 s). The trade the PR expected: 70% of tickets flew to a guest you can see (89% in RL4). With a level-3 Cashier nothing changed: 6.5 seated, the line you see 6.2 of 9.4, every ticket to a guest |
| Score | **6/10**: With a top Cashier the rooms now keep their guests: about 10 sit at a time instead of 3.7, each keeps their seat for at least 20 s after sitting down, and nobody fades on the way to a seat, while a level-3 Cashier's cinema looks just as before. Held back because the 20-guest limit still turns the rooms over faster than a film: the guests sit in one room at a time and leave about 21 s after sitting down, before their film ends, and 30% of tickets now fly to a guest you can't see (11% before) |
| Expected score | 6/10: rooms that stay fuller with a top Cashier make a late-game cinema look busy, but the 20-guest limit still caps a 96-seat cinema; the real cure is a cheaper seated guest so the limit can rise [Release]. 7 if the rooms hold about 8 or more with 70% or more of tickets to a guest (from the PR, before the test) |
| Why not 7 | The PR's bar for a 7 was met on the numbers (10.2 seated, 70% of tickets), but it counted seated guests across the whole cinema. The test showed what it missed: they sit in one room at a time, and each leaves before their film ends. And 70% is the bar's floor |

How it was checked:

- **Code and save.** I listed every script (98, all equal to main
  `fe9407d`, listing hash 3317851114), patched in the 2 scripts, then
  pointed `PlayerData` at a new test store, `PlayerData_seatkeep1`. A
  fresh store is a brand-new save. The listing with the test store
  matched the expected hash (1912206836) before the first Play.
- **The probe** (client, read-only, kit `watch-seats.luau`): every 0.2 s
  it sorts your plot's drawn guests into seated (anchored in a seat),
  in the ticket line, walking inside, standing still inside, and on the
  street, and keeps each guest's sit time and fade time in a plain table
  (not one keyed weakly by instances: RL4's first probe lost guests that
  way). Each ticket and snack sale (`ServiceFx`) counts as "to a guest"
  when its guest is drawn.
- **Busy cinema.** `/showcase` (166 things, 4 staggered screens, 96 seats)
  with `/staff 10` (a top Cashier, a ticket about every 1.2 s), measured
  after a warm-up. Then a fresh Play with `/staff 3`, since minutes at
  level 10 leave the rooms thin for minutes after a drop to level 3.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | Studio holds main `fe9407d`: list every script and check it | Pass: 98 of 98 equal |
| 2 | Patch in the PR's 2 scripts, point `PlayerData` at the fresh test store | Pass: both equal to `425bd26` by length and checksum |
| 3 | Top Cashier: Play, `/showcase`, `/staff 10`, 55 s warm-up, then 231 s measured | Pass: table below |
| 4 | Level 3: fresh Play, `/showcase`, `/staff 3`, 80 s warm-up, then 154 s measured | Pass: unchanged from RL4 |
| 5 | A star at the limit never fades from its seat | Pass: no star faded from a seat; the drawn count went to 21 once, a star arriving past the limit (as designed) |
| 6 | Output | No game errors |
| 7 | Put main `fe9407d` back | Pass: 98 of 98 equal, listing hash 3317851114, `PlayerData_v1`, Edit mode |
| 8 | Phone, 2 players | Andres's |

| Run | Seated (drawn, average) | Line you see | Tickets to a guest | Faded from a seat: sat before fading | Faded on the way to a seat |
| --- | --- | --- | --- | --- | --- |
| RL4 (PR #44's rule), top Cashier | 3.7 | 1.4 of 6.9 | 89% | about 7 s on average, some 0 s | 59 in 171 s |
| **PR #52, top Cashier** | **10.2** (2 to 19) | 1.6 of 3.4 | **70%** (111 of 158); snacks 73% | 110 guests, 21.0 s on average, the shortest 19.9 s | **0** |
| RL4, level 3 | 6.5 | 6.2 of 10.2 | 100% | 23.8 s on average, the shortest 18.4 s | 0 |
| **PR #52, level 3** | **6.5** (5 to 8) | **6.2 of 9.4** | **100%** (41 of 41); snacks 27 of 27 | 41 guests, 24.5 s on average, the shortest 20.3 s | **0** |

The probe samples every 0.2 s, so a sit time can read up to 0.2 s short:
the shortest, 19.9 s, is the 20 s rule held (none read under 19.5 s). In
the warm-up at level 10, 29 guests faded from their seats, none sooner
than 20.0 s after sitting down. Two more guests faded out on the street
at level 10 (the probe doesn't tell whether they were coming or going).

## Findings

None.

## Notes

1. **The waiter rule was not exercised.** A guest who reaches their seat
   while the film before theirs still runs waits by it, and the PR fades
   such a waiter first (after 2 s), before anyone seated. In the showcase
   guests hardly waited (0.3 standing still inside, on average, at level
   10), so no guest faded from the aisle. It is covered by unit tests only
   (`GuestDrawing.spec`: longest waiter first, the 2 s moment, and the
   show-cycle run).
2. **One room at a time.** At level 10 the seated guests sit in one room
   at a time (9 or 10 in one quarter of the showcase) and each fades about
   21 s after sitting down, so a room looks full while its film starts but
   loses its audience before the film ends. Screenshot, with the plot
   sign's text hidden on the client:
   `/mnt/project-files/busy-cinemas/seat-keeping/screens/pr52-L10-top-1.jpg`
   (the Blue Room about 10 seated during its film, the other rooms empty).
3. **The trade.** Guests who keep their seats leave fewer places for new
   arrivals, so at a top Cashier 30% of tickets fly to nobody (a ticket
   with no drawn guest flies 4 studs out of the booth and fades). The PR's
   model of the showcase predicted 76%; Studio measured 70%.
4. **The cure is not in this PR.** Every room full through its film needs
   more drawn guests than 20 at a top Cashier's pace: a cheaper seated
   guest (a still model without a Humanoid) so the limit can rise
   [Release] (docs/15, section 5).

## Re-checks

None needed: no findings. Phone and 2 players are Andres's.
