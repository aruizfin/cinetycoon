# PR #1: Player plots, guest rarity and avatar guests

| | |
| --- | --- |
| PR | [#1](https://github.com/aruizfin/cinetycoon/pull/1), merged 2026-12-05 |
| Code tested | `feature/plots-and-guests` @ `1eeaa68` (22 scripts, byte-for-byte match) |
| Tested | 2026-12-05, Claude solo in Studio; 2-player check by Andres |
| Result | **Pass**, no red errors in Output |
| Score | **6/10**: the base everything else needs, plus the first shareable moment, but not fun on its own yet |

## Checks

| Check | Result | Evidence |
| --- | --- | --- |
| You get your own plot, your name on its sign; the other 5 say "Free plot" | Pass | Plot1 owner = Andres, sign "17_LordAndresRVF's Cinema" |
| A guest arrives every 4 s; the line stops at 5 | Pass | GuestsWaiting held at 5 |
| Ticket counter, E: +$5 and the guest moves to the snack line | Pass | Cash 0 to 5 |
| Snack counter, E: +$3, guest sits facing the screen, leaves after the film | Pass | Guest anchored on its seat, facing +Z; seated guests gone after 40 s |
| Snack order left alone gives up after 30 s and pays nothing | Pass | Snack orders 1 to 0, cash unchanged, guest went to a seat |
| `/legendary`: big gold glowing guest, "LEGENDARY" label, banner and chat line | Pass | Scale 1.5, highlight, billboard, banner text received |
| Legendary pays x15: $75 ticket, $45 popcorn | Pass | Cash 8 to 33 to 108 (5 commons + Legendary), then +$15 + $45 |
| Cash saves between sessions | Pass | $173 back after Stop and Play |
| `/guests 20`: drawing stops at the 20-guest cap, no lag | Pass | 20 NPCs for 25 in line; server at 60 Hz |
| Cheating: forcing a prompt on another player's plot | Pass | Server refused, cash unchanged |
| 2 players: different plots, no prompts on the other plot | Pass | Andres |

## Problems and rough edges

- The Legendary sits a little high and its legs clip into the seat block.
  Cosmetic; one number (`SIT_HEIGHT`).
- Past 12 people the ticket line ran into the seats (only reachable with
  `/guests`). PR #4 fixed it with a two-lane line.
- Guests have no faces and wear plain colours until outfit IDs are picked.

## Score: 6/10

Everything else stands on this: your own plot, live guests, safe saves and the
server-wide Legendary announcement, which is the first moment worth sharing.
On its own it is still press E for $5, and the Legendary is a gold-painted
person, so nobody would play it for fun yet. The score goes up when the
Legendary becomes a real creature (pillar "Creature chaos").
