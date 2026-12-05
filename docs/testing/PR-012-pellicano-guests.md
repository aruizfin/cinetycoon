# PR #12: Ciak Ciak Pellicano is every Legendary guest

| | |
| --- | --- |
| PR | [#12](https://github.com/aruizfin/cinetycoon/pull/12) |
| Code tested | `feature/pellicano-guests` @ `79c46de` (on top of #11, with #11's ROTATE fix); all 36 scripts byte-for-byte match |
| Tested | 2026-12-05, Claude solo in Studio (steps 1 to 9); step 10 (2 players) not run |
| Result | **Pass**, no red errors in Output; 2 small visual notes |
| Score | **6/10**: the Legendary moment now happens in your own cinema with the real creature, but it's silent until the sound PR |

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. Play, Common guests arrive, no errors | Pass | Output clean |
| 2. `/legendary`: arrival show | Pass | Server-wide "A LEGENDARY guest just joined the line..." announcement, gold spotlight, gold sparkles at the chest, "CIAK CIAK!" above the head, LEGENDARY nametag, gold **outline only** (fill transparency 1, so its own white, red and black colours show) |
| 3. Waddles into the line, looks around, feet on the floor | Pass | Walked to the front spot. Root at exactly floor + 3.2, lowest part exactly on the floor top, head yaw sweeping while it waits |
| 4. Sell its ticket: x15 | Pass | +$75 |
| 5. Serve its popcorn | Pass | +$45, gold coin burst, beak opens and slams with a chalk puff and "CIAK!" at the beak; **no** emote tracks (no cheer); bucket welded to its right wingtip |
| 6. Sits in a seat | Pass | On the cushion centre (0.00 studs off), root 1.60 above the cushion = its SitHeight, facing the screen; body lowered 0.6, leaning back 0.1, legs 1.35 forward, head up, munching now and then; the beak hangs over the row in front (the intended gag) |
| 7. Move its row while it sits | Pass | Its row moved 8 studs; it stood up, walked over and sat in the moved row within about 0.6 s |
| 8. Leaves after the film | Pass | About 40 s after sitting it walked toward the exit marker and was removed when it got there |
| 9. `/legendary 3` | Pass | 3 Pellicanos plus 12 avatar guests: client 60 fps (59.5 before), server 59.5 Hz, no errors |
| 10. 2 players (optional) | Not run | Needs a person in the extra windows |
| Bonus: #11's ROTATE fix | Pass | Ticket booth at its starter spot: R turned it 2 to 3, then 3 to 2, skipping the two blocked turns ("Ticket Booth turned!" both times) |

## Visual notes (not blocking)

1. **Its beak pokes into the ticket booth at the front of the line.** The
   first line spot is 2 studs from the counter, which fits people, but the
   Pellicano's beak sticks out about 5 studs in front of its body. A
   per-species line gap, or standing it back by its beak length, would fix it.
   **Follow-up:** fixed in `f300779` (merged into #13 as `3aa563d`) and checked
   on `249c8fb` (PR #13's head): the beak tip now stops 1.97 studs short of the
   booth. See [PR-013](PR-013-service-sounds.md).
2. **The popcorn bucket hides when it sits.** The bucket is red like the
   seats and ends up low beside the cushion, so it's hard to spot. A
   different bucket colour, or holding it higher, would read better.
   **Follow-up:** fixed in `f300779` and checked on `249c8fb`: buckets are now
   white with two red bands and stand out on the red seats.

## Score: 6/10

The x15 moment is now the real creature, in the player's own cinema: an
announcement to the whole server, a spotlight, "CIAK CIAK!", and a pelican
that waddles through your line, snaps "CIAK!" when you serve it and sits
watching your screen. That's the clip-and-share moment from the pitch
(pillar "Creature chaos"). It is still silent, though, and a clapperboard
without its clap is half the joke. With the sounds (PR #13) this should be
about 7 or 8.
