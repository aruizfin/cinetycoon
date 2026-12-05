# PR #11: Build mode (players build their own cinema)

| | |
| --- | --- |
| PR | [#11](https://github.com/aruizfin/cinetycoon/pull/11) |
| Code tested | `feature/build-mode` @ `42dcff6` (includes #9 and #10); all 36 scripts byte-for-byte match |
| Tested | 2026-12-05, Claude solo in Studio (steps 1 to 12); step 13 (2 players) not run |
| Result | **Pass** on every step that was run, no red errors in Output; 2 usability findings below |
| Score | **7/10**: the "build your own cinema" hook finally exists and building is what raises income, but the controls are rough placeholders and guests still walk through what you build |

The save was backed up before testing, because this PR upgrades saves to v3
(`save-backups/PlayerData-v2-before-PR11.json` on the test PC).

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. Starter cinema on the start tiles | Pass | 8 items: ticket booth and snack bar at the front, 3 rows of 4 seats facing the screen, 2 plants. The v2 save upgraded on its own ($700 kept, Lobby upgrade gone) |
| 2. A guest every ~6 s, queue in front of the booth, sit, leave | Pass | 12 seats = one guest per 6.25 s (2 to 7 waiting in ~30 s). The line goes straight through the lane, then folds beside it. Served guests sit exactly on the cushions (0.00 studs off, 1.6 above), facing the screen, with popcorn, and leave after the film |
| 3. Build mode opens (B) | Pass | 6 tabs in order, DONE button, upgrade buttons hidden, 2 yellow lane strips, 27 white squares (3 spots x 9 cells) |
| 4. Row of 4 Seats ($200) | Pass | At $0: red "You need more cash for that.". After `/cash 20000`: green "Row of 4 Seats: $200" with a white front strip, click: "Row of 4 Seats placed!", -$200 |
| 5. Every refusal message | Pass | Grass: "Buy this land first." Lane: "Keep the space in front of the counters clear for the line." Item: "Something is already there." White squares: "Keep the white squares clear: guests and players walk in there." |
| 6. 24 seats per screen | Pass | 6 rows = 24 seats; the 7th: "Each screen seats 24. Add a screen for more seats." |
| 7. Screen #2 needs land | Pass | "Own 6 land tiles to add Cinema Screen #2 (you own 4)." After buying 2 tiles ($500, $750): "Cinema Screen placed!" for $2,500, and a 7th row now fits |
| 8. Click the booth, MOVE, ROTATE | Pass | MOVE / ROTATE (R) / CAN'T SELL / DONE (Q). "Ticket Booth moved!", and all 12 guests in line walked to the new line in front of it. ROTATE: "Ticket Booth turned!" in place (see finding 1) |
| 9. Sell a row with guests sitting in it | Pass | SELL +$100, then SURE? +$100: sold, +$100, and both seated guests stood up and sat on the next row within about a second |
| 10. Plants shorten the line | Pass for the rule (see finding 2) | 2 plants just past the lane: the ticket line's room went 12 to 6, so arrivals stop at 6. Selling them: room 18, cap back to 12 (+$10 each) |
| 11. Stop, Play again | Pass | Layout (12 items), cash $15,578 and 6 land tiles identical to before Stop |
| 12. `/resetdata` | Pass | Back to the 8-item starter cinema, $0, 4 start tiles |
| 13. 2 players (optional) | Not run | Needs a person in the extra windows. Code review: every request only acts on the sender's own layout, and clicks only hit your own plot's items |

## Findings

1. **ROTATE can get stuck.** Turning an item in place only tries the next
   quarter turn. If that turn is not allowed (a counter whose line space
   would point off the plot), the player sees "That is outside your plot."
   and pressing ROTATE again does nothing, so they can't reach the turn after
   it. MOVE + R works. Suggestion: skip to the next turn that fits, or say
   "No room to turn it here". The message is also confusing, because the item
   itself is in the middle of the plot.
   **Follow-up:** fixed in `1476c69` after this test: ROTATE now skips to the
   next turn that fits, and says "No room to turn it here. Press MOVE, then
   ROTATE." when none does. Needs a quick re-check in Studio.
2. **`/guests 20` doesn't stop at the plants.** The dev command adds guests
   past the line limit on purpose, so the drawn line runs on through the
   plants. The real rule works: arrivals stop when the line is full, and
   plants cut the room to 6. The same happens in normal play when you build
   into a line that is already full: the guests already in it keep standing
   inside the new items until they are served (guests walk through items
   until pathfinding, PR #14).
3. Selling asks for a second tap within 3 seconds. A slower second tap just
   re-arms "SURE?" (by design).
4. Test note: counter prompts only show when the counter is on screen
   (standard Roblox), so the test camera had to face the counter. Players
   always do.

## Score: 7/10

This is the hook the game is built on (pillar "Your cinema", D-016): you pick
where things go, the line folds around your counters, seats and screens are
what bring guests, and the server checks every placement with clear, friendly
reasons. Moving a counter and watching the whole line walk over, or selling a
row and watching guests find new seats, feels like a real game. It's held back
by the placeholder controls (no build camera, fiddly aiming, the ROTATE issue),
grey placeholder art, and guests walking through walls. With the real build
UI, item art and pathfinding (PR #14) it should reach 8 or 9, as the PR says.
