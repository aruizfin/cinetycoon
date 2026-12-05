# PR #16: Showtimes and cleaning, option A

| | |
| --- | --- |
| Code tested | `feature/showtimes` @ `03ead7a` (#14's code + this feature); all 42 scripts byte-for-byte match |
| Decision | D-028 (PROPOSED when tested; Andres picked option A on 2026-12-05). Only the ticket rule differs under B |
| Tested | 2026-12-05, Claude solo in Studio, on Andres's save (walled seats with one doorway); steps 9 (2 players) and 10 (phone emulator) not run |
| Result | **Pass** on steps 1 to 8, no errors in Output; 1 design issue and 2 notes below |
| Score | **7/10**: the cinema now has a rhythm (doors open, film, everyone out together, trash, clean, SOLD OUT) that keeps your hands busy between sales; held back because cleaning will grow into a chore without a cleaner, and cleaning late in a film is undone seconds later |

How it was checked: a client probe read the screen's picture and the booth's
SOLD OUT sign 4 times a second; a server probe watched every guest 4 times a
second for two faults the steps name: standing behind a clean, empty seat,
and sitting on a seat with trash. Neither happened once in the whole run.

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. The clock | Pass | Dark picture: NEXT SHOW / Popcorn Planet 3 / 0:34. At 0:00 it lit up (blue to purple card): NOW SHOWING / Popcorn Planet 3 / 0:40. At the end, NEXT SHOW / The Popcorn Heist / 0:35, and the next title every show after that |
| 2. Sell and serve | Pass | 6 guests served during the film walked in and sat for the rest of it. In the whole run nobody stood behind a clean, empty seat |
| 3. The film ends | Pass | All 5 seated guests stood up in the same frame and walked out, none holding a bucket. Each seat they used got trash: a white bucket with a red band on its side, a red cup and a kernel. The picture said "11 SEATS TO CLEAN" in orange |
| 4. Clean | Pass | One "Clean" prompt shows, the nearest seat's only. Holding E (0.4 s) removed the trash with a sparkle and the scrub sound (11 of 11), the count on the screen went down one by one, and the guest waiting behind that seat sat down at once. 11 seats took 6 s, done by script with no walking (0.54 s each); a player walking the rows needs roughly 1 to 1.5 s a seat |
| 5. SOLD OUT | Pass | 11 guests booked the seats with trash and stood behind them; the 12th sat in the one clean seat. Then the booth showed SOLD OUT ("Clean seats to sell more"), its prompt said "Sold out", and pressing it said "SOLD OUT: every seat has a ticket holder. Clean seats to sell more." Cleaning one seat cleared SOLD OUT and the next ticket sold |
| 6. A 2nd screen | Pass | After buying 2 land tiles, the 2nd screen runs exactly 37.5 s (half a show) after the first, with a different film (Revenge of the Nachos while the first showed Love in Row F) |
| 7. Build during a show | Pass | Moved a row with trash: its trash moved with it. Sold a row with trash: its trash went. Moved a row with 4 guests sitting: they stood, walked to its new place and sat again within 0.3 s. Sold a row with 3 guests waiting behind it: they walked to free seats in another row and waited there |
| 8. `/legendary` | Pass | The Pellicano got a ticket, waited behind its seat facing the screen, sat the moment the seat was cleaned, and stood up and walked to the exit when its film ended (it was that film's whole audience), leaving its bucket as trash |
| 9. 2 players | Not run | Needs a person in the extra windows |
| 10. Phone emulator | Not run | Needs a person: Studio's device emulator can't be driven from here |

Server frames: mostly under 20 ms, at most 42 ms in the run.

## Findings

1. **Cleaning late in a film is undone seconds later.** I cleaned 11 seats
   in the last 7 seconds of a film. The guests waiting behind them sat down,
   watched the last few seconds, then left with the audience, and all 11
   seats had trash again 2 seconds later. It's by the rules (a guest who sits
   during a film stays for the rest of it), but it will feel like wasted
   work. Ideas: a guest who would sit with only a few seconds of film left
   waits for the next show, or leaves no trash if they watched only a little.

   Follow-up: fixed in `00b0454` with the first idea: nobody sits down in a
   film's last 10 s (`LATE_SEATING_SECONDS`, a playtest knob). The guest
   waits behind the seat and sits when the next show's doors open, so a seat
   cleaned as a film ends stays clean. Re-check step R1 below.
2. **Cleaning grows with the cinema.** With 12 seats, a lap of the rows is
   about 10 to 15 s in each 75 s show: a job, not a chore. With 24 seats a
   screen and 2 screens half a show apart, it would take most of the
   player's time. A cleaner (staff, D-022) is what keeps this fun at size.

   Follow-up: the cleaner is built on branch `feature/staff` (on top of this
   branch); it cleans seats with a waiting guest first.
3. Not from this branch: a 2nd screen can't be sold ("NotSellable"), because
   every screen counts as a required item. Selling a second screen should
   probably be allowed.

   Follow-up: fixed in build mode (PR #11, `11b6a57`, merged up the stack):
   any screen but the last one can be sold, for half its price, and build
   mode warns first if its seats would be left with no film. D-027's text
   (PROPOSED) says so. Re-check step R2 below.

## Re-check steps (after the fixes)

| Step | What to do | Expect |
| --- | --- | --- |
| R1 | `/skip` to end a film and leave its trash until guests stand behind those seats. Then `/skip 66` (the next film has 9 s left) and clean 3 of those seats | Those 3 guests stay standing until the film ends, then sit for the next show. When the audience leaves, the 3 seats you cleaned have no trash |
| R2 | With 2 screens (Andres's save has 2), open build mode, click the 2nd screen | SELL +$1,250, then SURE?; if seats would be left with no film, the status line says how many. Selling it refunds $1,250. The last screen says CAN'T SELL |

## Re-check results

Tested 2026-12-05 by Claude in Studio on `1a589da` (all 42 scripts
byte-for-byte match), same save.

| Step | Result | Evidence |
| --- | --- | --- |
| R1 | Pass | 12 seated guests left at a film's end and left trash on all 12 seats. 5 new guests booked trashed seats and waited behind them. I cleaned 3 of those seats with 6 to 8 s of film left: those 3 guests stayed standing, then sat the moment the next show opened (0.1 s into it). When the audience left, the 3 cleaned seats had no trash; every seat that had an audience did, and the guest by the one seat I didn't clean kept waiting |
| R2 | Pass | In build mode, clicking the 2nd screen showed "Cinema Screen" with SELL +$1,250. Two clicks sold it: "Cinema Screen sold!", cash +$1,250 exactly. No warning line, which is right: that screen had no seats of its own (12 seats, 24 places left). Clicking the last screen showed CAN'T SELL, and pressing it said "Your cinema needs at least one screen. You can move it, not sell it." My watcher missed the in-between SURE? label, but the second click within 0.9 s completed the sale, so the two-step confirm worked |

Andres's save is back to one screen (the extra one was sold in R2); the
walled seats and doorway are unchanged. No errors in Output.

## Score: 7/10

This gives the cinema a rhythm. You sell into a show, watch it light up,
then everyone stands up together and leaves trash, and the booth goes SOLD
OUT until you clean. That's the "dirty tables" loop that keeps Restaurant
Tycoon players busy, and it ties the "Busy hands" pillar to the cinema you
built (more seats, more cleaning, a second screen on its own clock). It
reads clearly: the countdown, the orange count and the SOLD OUT reason say
what to do. It's a 7 rather than an 8 because cleaning only stays fun while
the cinema is small, and finding 1 can make a cleaning run feel wasted. With
a fix for that and a cleaner to hire, it should be an 8.

After the re-check: finding 1 is fixed, and seats cleaned at the end of a
film now stay clean. It stays a 7 until the cleaner (feature/staff) is in
and tested; with it, an 8.

With the cleaner (tested on `feature/staff` @ `d5da315`, see
[PR-017-staff.md](PR-017-staff.md)): **8/10**. A $400 cleaner keeps up with a full
starter screen at level 1 and clears a whole screen in 14 s at level 10, so
cleaning stays a choice instead of turning into a chore.
