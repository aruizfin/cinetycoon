# Staff: cashier, snack worker and cleaner (branch, no PR yet)

| | |
| --- | --- |
| Code tested | `feature/staff` @ `d5da315` (the showtimes branch with its fixes, plus staff); all 44 scripts byte-for-byte match |
| Decision | D-022 (DECIDED): staff are hired and trained, no wages. Numbers in docs/ECONOMY.md sections 4 and 5 |
| Tested | 2026-12-05, Claude solo in Studio, on Andres's save (12 seats walled in with one doorway, one screen) |
| Result | **Pass** on all 7 steps, no errors in Output; 3 findings below (cleaning order, a short glide at the end of each walk, cramped buttons) |
| Score | **7/10**: watching your cinema run itself is the tycoon payoff, and it runs exactly to the planned numbers with workers you can see; held back by placeholder people who only point, and a cleaner who crosses the room in build order instead of cleaning the nearest seat |

How it was checked: a client probe logged every sale and clean the server
announced (who made it, which guest), the effects and sounds they made, and
my own character's hand-over animation. A server probe logged the workers
appearing and pointing, every trash change, the SOLD OUT sign, every server
frame, and the cleaner's position 10 times a second, with an exact touch test
(GetPartsInPart) against everything built. A second client probe read the
cleaner's real animation weights while it walked.

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. Buttons | Pass | 5 buttons, left to right: "Ticket Booth Lv0 $ 50", "Popcorn Machine Lv0 $ 40", "Hire Cashier $ 750", "Hire Snack Worker $ 1000", "Hire Cleaner $ 400". All green with $5,658 (I never had less than a price, so the grey state wasn't seen) |
| 2. Hire the cleaner | Pass | `/cash 5000` added $5,000; Hire Cleaner took exactly $400. A cleaner in a green shirt with "CLEANER Lv 1" over the head appeared at the entrance within 1 s. The button said "Cleaner Lv1 · 10/min, Train $ 580". When the film ended (12 seats of trash) they set off 0.2 s later, walked around the outside of the walls to the doorway, in through it, up the side aisle, and cleaned the first seat 5.0 s after the film ended. Then one seat every 5.94 to 6.03 s (8 in a row, 10/min). At each seat: stops on the spot behind it where a waiting guest stands, turns to face the way the seat faces, points, and the seat cleans with the sparkle and scrub sound. Hired while trash was already there, they set off 0.15 s after appearing |
| 3. Cashier and snack worker | Pass | Red cashier 2.9 studs behind the booth, yellow snack worker behind the snack bar, both facing the line; the exact touch test found them touching nothing. Without me: a ticket every 9.82 to 10.15 s (mean 10.0 s, 6/min) and a popcorn every 11.88 to 12.16 s (mean 12.0 s, 5/min). Every staff sale made its effect (flying ticket or bucket) and sound on my screen, the worker pointed (one point per sale), and my character played no hand-over for them (it did for mine). I sold 2 tickets and served 2 popcorns by hand while they worked |
| 4. Train to 10 | Pass | `/staff 10`: tags "CASHIER Lv 10", "SNACK BAR Lv 10", "CLEANER Lv 10"; buttons "Cashier MAX · 51/min", "Snack Worker MAX · 41/min", "Cleaner MAX · 64/min". 19 tickets in 21.2 s (one every 1.18 s) until the booth sold out; 21 popcorns in 29.3 s (one every 1.46 s). At the next film's end all 12 seats got trash and all 12 were clean **14.1 s** later |
| 5. Move a counter | Pass | Moved the booth 8 studs west: the cashier went with it, behind it, facing the line. Turned it to face east (rotation 3): the cashier stood 2.9 studs behind it facing east. Moved it back: the cashier back in place. (Moves sent through build mode's own remote, not by dragging) |
| 6. SOLD OUT with a cashier | Pass | `/staff 0` removed all three at once and the buttons went back to "Hire". The booth was SOLD OUT (every seat held, 12 with trash). Bought only the Cashier ($750): it sold nothing for 39 s while SOLD OUT showed. I cleaned one seat: SOLD OUT cleared, the cashier sold one ticket within 0.02 s, and SOLD OUT came back |
| 7. Rejoin | Pass | Stop, Play: the cashier came back at level 1 behind the booth, the other two (let go) didn't, cash was kept. Trash isn't kept across a rejoin (the cinema starts clean) |

Server frames with `/guests 20` (28 in line, 20 guest NPCs) and all three
staff at level 10, over 216 s: mean 16.7 ms, 99% under 19.1 ms. One frame
took 42.7 ms, right as `/guests 20` added its guests; no other frame took
over 33 ms. During the 12-seat clean-up at level 10 the slowest frame was
24.1 ms.

## Rates against the plan

| Staff | Level 1, plan | Level 1, measured | Level 10, plan | Level 10, measured |
| --- | --- | --- | --- | --- |
| Cashier | 6/min (10 s) | 10.0 s | 51/min (1.18 s) | 1.18 s |
| Snack worker | 5/min (12 s) | 12.0 s | 41/min (1.46 s) | 1.46 s |
| Cleaner | 10/min (6 s) | 5.97 s | 64/min (0.94 s); a screen within about 15 s | 0.76 to 1.06 s between seats in a row; 12 seats in 14.1 s |

## Findings

1. **The cleaner cleans in build order, not the nearest seat.** After a
   film it cleaned the back row (by the screen), then the front row (by the
   door), then the middle row, walking past the middle row's trash twice. At
   level 10 those two row changes took 1.8 s and 2.65 s of the 14.1 s, and
   it looks aimless. Idea: among seats with the same priority, clean the one
   nearest the cleaner first.

   **Follow-up: fixed in `403453f`.** Among seats alike (a waiting guest's
   seat first, then a held one, then the rest) the cleaner takes the one
   nearest to where it stands, so it works along a row. Re-check R1 below.
2. **Each walk ends with a short glide.** On my screen the walk animation
   switches to idle about 0.2 s before the cleaner stops, so the last 1.3 to
   2.4 studs of every walk slide in the idle pose (3 of 3 walk ends I
   measured). It shows most on the 4-stud hops between neighbouring seats,
   where about half the hop is a glide. The rest of each walk plays the walk
   animation, and the cleaner never walked on the spot or tipped over. Idea:
   switch to idle only once the cleaner has actually stopped (its speed, not
   the end of the route).

   **Follow-up: fixed in `403453f`.** The server no longer plays the staff
   walk and idle. Each client plays them (`StaffAnimationController`) from
   how fast it sees the worker move, measured every 0.05 s, so the legs stop
   when the body stops on that screen. The point on each sale still comes
   from the server. Re-check R2 below.
3. **The staff buttons are cramped.** "Snack Worker Lv1 · 5/min, Train
   $ 1450" wraps into 3 lines in a 1278 px wide window. Fine for a
   placeholder; the real Upgrades panel is PR #5's.

   **Follow-up:** the Upgrades panel on `feature/hud` (`0dd039a`) replaces
   these buttons: one row per upgrade, with the rate and price on their own
   lines.

Notes, not bugs:

- **Waiting guests first.** In the 12-seat clean-up at level 10, the 7
  seats with a guest waiting behind them were all cleaned before the 4
  without one (for the very first seat cleaned I couldn't tell). That is
  consistent with the rule, but not separately proven: tickets are sold
  seat by seat in the same build order, so with one screen the waiting
  guests always hold the first seats in that order anyway. A cinema with 2
  screens would show it.
- **Touches.** The cleaner's body grazes the seat back while it stands
  behind a seat (under 0.25 studs, the spot a waiting guest uses: a known
  limit), and its shoulder now and then brushed the end of a seat row
  walking the 2.75-stud aisles between the rows and the side walls (11 of
  about 5,800 position samples). It never touched
  a wall, the doorway or the screen, never got stuck, and never jumped: top
  speed 17.4 studs/s against a walk speed of 16, and the "step there"
  fallback never fired.
- **Balance.** A level 1 cleaner just keeps up with the starter cinema: 10
  seats a minute against 9.6 seats of trash a minute from 12 full seats on a
  75 s show. A full 24-seat screen needs level 3 (22/min) and two full
  screens about level 6 (40/min), so training is a real choice. Likewise a
  level 1 snack worker (5/min) falls behind a level 1 cashier (6/min) by
  about one order a minute, so your hands still matter until you train it.

## Does the cleaner lift showtimes to 8?

Yes. The showtimes log held it at 7 because hand cleaning would turn into a
chore as the cinema grows. A $400 cleaner now keeps up with a full starter
screen at level 1, clears a whole screen in 14 s at level 10, and the
cashier waits on SOLD OUT and starts again the moment a seat is clean. The
film, trash, clean, sell rhythm keeps going without you, and your hands are
free to build. Showtimes and cleaning with a cleaner to hire: **8/10**.

## Score: 7/10

Hiring staff and watching them work is the moment a tycoon pays off, and
many Roblox players leave a tycoon running while they do something else.
This works: three visible workers at their counters and in the rows, at
exactly the planned rates, through the same code as your hands, with a
level over each head and a rate on each button. Training is a clear next
purchase. It's a 7 rather than an 8 because the workers are generic
placeholder people who only point (no hand-over or wiping), hiring has no
moment of its own (they just appear), and the cleaner's build-order route
and end-of-walk glide make it look less smart than it is. With a nearest-seat
route, a proper hand-over and wipe, and a small "hired!" moment: about 8.

## Re-checks (after the fixes)

To run on the next build that holds `403453f`, with the cleaner hired and
the starter cinema's 12 seats full of trash (`/skip` to a film's end).

| # | Check | Pass if |
| --- | --- | --- |
| R1 | Cleaning order | The cleaner cleans a row seat by seat, neighbour to neighbour, and moves to the next row at the nearer end; it never crosses the room past seats with trash (seats with a guest waiting still come first) |
| R2 | End of a walk | On the client, the walk animation keeps playing until the cleaner stops, then idles: no glide of more than about half a stud at the end of a walk or a 4-stud hop, and no walking on the spot for more than a moment. The cashier and snack worker stand idle at their counters and still point on each sale |

## Re-check results

Tested 2026-12-05 by Claude in Studio on `feature/hud` @ `416c60d`, which
holds `403453f` (all 52 scripts byte-for-byte match), same save. Four
clean-ups after a film: one at level 10 (11 seats) and three at level 1
(11 or 12 seats each).

| Check | Result | Evidence |
| --- | --- | --- |
| R1 | Pass | Every clean-up went row by row, neighbour to neighbour, and moved to the next row at the nearer end. Level 10: 6:4, 6:3, 6:2, 6:1, then 36:1, 36:2, 36:3, then 35:3, 35:4, 35:2, 35:1, all 11 in 9.8 s after the cleaner arrived. Level 1: 35:1 to 35:4, then 36:4 to 36:1, then 6:1 to 6:4, one seat every 6 s. Seats with a guest waiting came first: the cleaner crossed the room past dirty seats only to reach one, e.g. from the back row to the front row where guests stood (see the note below) |
| R2 | Pass | I read the cleaner's walk and idle weights on the client 60 times a second over 40 walks (417 studs). At all 40 ends the walk played until the body stopped (0.00 studs of glide), and idle took over 0.08 to 0.17 s later (the fade). It never walked on the spot and the walk never flickered mid-walk. The cashier and snack worker were idle in every sample, never walking, and pointed on their sales. No "[StaffAnimation]" warnings in Output |

Notes from the re-check:

- **Invisible waiting guests.** Three times the cleaner went first to a seat
  with nobody behind it while guests stood behind other dirty seats (seat
  36:4 at level 1, row 36 at level 10, and once from the back row across
  the room to seat 35:2). Each time the cinema was at its cap of 20 guest
  NPCs, so some ticket holders were not drawn. The server counts them as
  waiting, which is the rule working, but on screen the cleaner looks as if
  it ignores the guests who are standing there. It only happens in a busy
  cinema. Idea: rank a seat as "a guest waits here" only when that guest is
  drawn.
  *Follow-up: fixed in `8779a30`: a waiting guest who is not drawn counts
  as holding a ticket (`Showtimes.nextToClean`'s new `seen`, from
  `GuestNpcs.isDrawn`). Re-check R3 below.*
- **The legs start a beat late.** The body moves 0.03 to 1.9 studs (0.7 on
  average) before the walk shows, so each hop starts with a short slide.
  That is the 0.05 s measure plus the 0.15 s fade-in; a shorter fade-in
  when starting would hide it.
  *Follow-up: fixed in `8779a30`: a walk starts on the first frame the
  worker moves faster than 3 studs a second and fades in over 0.05 s;
  stopping is unchanged. Re-check R4 below.*

Score after the re-check: still **7/10**, now close to 8. Two of the three
things that would make it an 8 are in: the nearest-seat route, and a
"Cashier hired!" note (the HUD branch). What is left is a real hand-over and
wiping animation instead of the point.

## State left behind

Andres's save: the cashier at level 1 (the snack worker and cleaner not
hired), $6,757, same layout (the booth moved back to where it was). DEV
place saved as version 28, not published.

## Re-checks after `8779a30`

| Check | How | Expect | Result |
| --- | --- | --- | --- |
| R3 | Fill the cinema past 20 guests (`/guests 25` near a film's end, then `/skip`) with the cleaner hired, and watch a clean-up | The cleaner goes first to seats where a guest can be seen standing, never past them to a seat with nobody by it | **Pass** (2026-12-05, on `feature/build-ui` @ `e22a8f3`). With the plot at its 20 drawn guests and 10 seats of trash, the level 1 cleaner cleaned 6:2, 6:4, 35:4, 35:3, 35:2, 35:1, 6:1, 6:3: every one had a guest standing behind it when it was cleaned, and the three seats of row 36, where nobody stood, came last. It crossed the room twice (back row to front row and back), each time past row 36, where nobody waited, to seats where guests stood |
| R4 | Watch the cleaner set off from a seat (or read the walk weight on the client) | The legs move from the first step: under 0.3 studs of slide at the start of a walk, and still no glide at the end or flicker mid-walk | **Pass** (same run). Walk weights read on the client every frame over 14 walks (196 studs): the body moved 0.16 studs on average (0.28 at most) before the walk showed, 0.00 studs of glide at every end, no flicker mid-walk, no walking on the spot |
