# PR #37: Fill balconies, and the cleaner climbs (D-037 floors)

| | |
| --- | --- |
| PR | [#37](https://github.com/aruizfin/cinetycoon/pull/37) |
| Code tested | Run 1: `claude/project-thread-eqk21w` @ `f433cc7` (main `34377cf` plus the balcony spread). Run 2: @ `1fb800b` (plus the cleaner fix). Before each run Studio held main `34377cf` exactly (81 of 81 scripts, length and checksum); the PR's scripts (`Logic/Showtimes`, `Systems/Shows`, and in run 2 `Systems/Staff`) were patched in and checked the same way. For both runs `PlayerData` saved to the test store `PlayerData_floorstest` (Studio only, never committed: its v6 showcase profile, 162 items), so Andres's own save was never loaded |
| Decision | None new: a tie-break inside rule 4 (D-028) and an order inside rule 7, for floors (D-037) |
| Tested | Run 1: 2026-12-07, about 02:36 to 02:44 UTC. Run 2: 2026-12-07, about 05:22 to 05:33 UTC. Claude played solo in Studio; the phone and 2-player checks are Andres's |
| Result | **Pass** after 1 fix. Run 1 found that the cleaner never climbed to the balcony (its trash piled up 2, 4, 6 over 3 shows); fixed in `1fb800b`. Run 2: after each of 3 Red Room films in a row the cleaner cleaned the ground seats, climbed, cleaned the balcony and came down; the balcony was clean again 38 to 52 s after each film ended and never had more than 2 seats of trash. Selling a balcony row while a guest sat in it sent that guest down the stairs to another seat, where they sat 15 s later. No errors in Output |
| Score | **6/10**: a balcony now fills like the floor below it and stays clean (guests on both floors every show, and the cleaner climbs after each film), so building up pays off the way players expect; held back because floors still add no income by design, building a floor still feels off (in Andres's playtest, buying a floor tile lays its floor at once and upper floors look like they float: the next PR, D-044), and nobody has tried it on a phone or with 2 players yet |

How it was checked:

- Both runs used the showcase cinema (`/showcase`, 4 screens, 96 seats).
  Its Red Room has 2 rows of seats on the ground (x 9 to 20, z 47 to 51)
  and 2 rows of 6 on a balcony on Floor 2 (z 42 to 46), with stairs at
  (26, 34). Staff at level 3: a cashier, a snack worker and one cleaner.
- On the server, a tracker read the cleaner's floor and the trash on the
  Red Room's ground, its balcony and every other room every half second,
  and logged each change. A second script counted the drawn guests seated
  on each of the Red Room's floors (a plot draws at most 20 guests, so
  that count is a sample). The kit, with both scripts, is in the project
  files, `balcony/studio-kit-2026-12-07/`.
- For step 4 I waited for a guest seated on the balcony early in a film,
  sold the row of seats under them through the client's own `RequestSell`
  remote, logged where that guest went every quarter second, then took the
  sale back with `RequestUndo` (the row came back, 162 items as before).
- Afterwards I put main `34377cf` back: all 81 scripts byte-exact, with
  `STORE_NAME = "PlayerData_v1"` and no test scripts left anywhere. Every
  script is as it was before the test, so the place needs no new save for
  it.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | **The Red Room fills both floors.** Watch 3 shows; count guests seated on its ground rows and on the balcony | Run 1: **Pass.** Guests on both floors every show; at peaks about 3 seated below and 2 on the balcony. Run 2: **Pass.** 3 below and 2 on the balcony at the first count; every film left trash on 3 ground seats and 2 balcony seats, so both floors were used every show |
| 2 | **The cleaner cleans the balcony's trash** (climbs the stairs) | Run 1: **Fail, fixed.** The cleaner never climbed: the balcony's trash went 2, 4, 6 of its 12 seats over 3 shows while it stayed on the ground. Cause: it took the nearest seat with trash, a floor away counting 200 studs more, and the showcase's 4 rooms always left some trash on the ground. Fixed in `1fb800b`: it cleans up after the films in the order they ended (the oldest trash first), the nearest of one film's seats first, its own floor before another. Run 2: **Pass**, 3 films out of 3 (table below) |
| 3 | **The one-floor rooms still fill** (VIP, Love, Blue) | Run 1: **Pass.** 5 seated in each at peaks. Run 2: they kept filling (7 to 11 drawn guests seated outside the Red Room at each count) |
| 4 | **Sell a balcony seat a guest holds** during a show: the guest gets another seat and walks to it | Run 2: **Pass.** Sold the balcony row a guest sat in, 36 s into a 75 s show: the guest stood up at once, walked to the stairs, came down, crossed the cinema and sat in a free seat 15 s later. The sale was then undone |
| 5 | **SOLD OUT still says why** | Not seen in Studio: the booth never sold out (its `SoldOut` sign attribute stayed empty, meaning it could sell, at every check), because 96 seats are more than the guests this test brought. `Showtimes.soldOut` is unchanged by this PR and its unit tests pass |
| 6 | **Phone** and **2 players** | Not run: needs Andres |
| 7 | **Put main back**, `PlayerData_v1`, every script byte for byte | Run 1: done at 04:10 UTC (81 of 81). Run 2: done at 05:33 UTC (81 of 81, no stray scripts) |

What the cleaner did in run 2 (times UTC; "clean" = the Red Room's balcony
has no trash left):

| Red Room film | Ended | Trash left (ground, balcony) | Ground clean | Climbed | Balcony clean | Back down |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 05:26:20 | 3, 2 | 05:26:49 | 05:26:52 | 05:26:58 (38 s) | 05:27:01 |
| 2 | 05:27:34 | 3, 2 | 05:28:11 | 05:28:14 | 05:28:20 (45 s) | 05:28:23 |
| 3 | 05:28:49 | 3, 2 | 05:29:32 | 05:29:36 | 05:29:41 (52 s) | 05:29:44 |
| 4 | 05:30:04 | 3, 2 | 05:30:55 | (no need) | the 2 went with the sold row at 05:30:45 | |

Between films the cleaner worked through the other rooms' trash in the
order their films ended, so the Red Room's ground seats were all clean 29
to 51 s after its film.

## Findings

| # | Finding | Fix | Re-check |
| --- | --- | --- | --- |
| F1 | Run 1: the cleaner never climbed, so a balcony's trash piled up show after show (2, 4, 6 of its 12 seats) | `1fb800b`: the cleaner takes the oldest trash first (`Seat.trashedAt`), then the nearest of one film's seats, its own floor first. New unit tests, one a busy cinema whose cleaner never quite keeps up: in a 3,000 s run the old order left balcony trash for up to 2,793 s (8 balcony seats cleaned), the new one at most 152 s (193 cleaned) | Run 2: **Pass** (above) |

## Notes

1. Run 1 was cut short by Andres's laptop restart, after Stop Play and
   before the restore. Studio reopened in the test state; the restore ran
   then, and every script matched main again before Andres played.
2. The tracker's own count said "balcony seats cleaned 8": 6 by the
   cleaner and 2 that went with the row sold in step 4.
3. One cleaner at level 3 kept the showcase's 4 rooms about 5 to 14 seats
   of trash behind all through run 2, and the number did not grow. That is
   staffing balance, not this PR; worth a look when the cleaner's levels
   are tuned.
4. In step 4 the guest's new seat was in another room. That is rule 4 as
   written (a moved ticket takes the best seat anywhere, the one whose show
   starts soonest) and older than this PR. Keeping a moved guest on the
   same film when a seat is free there would read better [Release].

## Score

**6/10**: a balcony now fills like the floor below it and stays clean
(guests on both floors every show, and the cleaner climbs after each film),
so building up pays off the way players expect; held back because floors
still add no income by design, building a floor still feels off (in
Andres's playtest, buying a floor tile lays its floor at once and upper
floors look like they float: the next PR, D-044), and nobody has tried it
on a phone or with 2 players yet.

Expected before the test: 7/10, written before Andres's playtest. This PR
does what #34's log asked for first (a balcony that fills), and the
cleaner fix makes it hold up show after show. But it adds no new fun on
its own: it makes floors work as players will expect. What Andres
disliked in his playtest is how floors are built, and that is the next
PR's job.

What would raise it: floors you lay with a FLOOR tool, resting on walls
and pillars, with walls copied up (D-044, the next PR); roofs and railings
round floor edges [Release]; the phone and 2-player checks. About 7.
