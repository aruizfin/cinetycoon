# PR #4: Land you can expand (FOR SALE tiles)

| | |
| --- | --- |
| PR | [#4](https://github.com/aruizfin/cinetycoon/pull/4), merged 2026-12-05 |
| Code tested | `feature/land` @ `86d8db8` (smoke test and 2-player check), then `main` @ `c3ef59c` (full checklist); 26 scripts, byte-for-byte match |
| Tested | 2026-12-05, Claude solo in Studio; 2-player check by Andres |
| Result | **Pass**, no red errors in Output |
| Score | **5/10**: the start of the "build your own cinema" hook, but bought land has no use until build mode |

## Checks

| Check | Result | Evidence |
| --- | --- | --- |
| Old save upgrades to the new format on its own | Pass | Save v1 to v2, $346 kept, no land bought |
| Spawn behind the counters, 4 floor tiles, the rest grass | Pass | 4 floor tiles, 12 grass |
| 6 red "FOR SALE $500" signs: 2 left, 2 right, 2 behind the screen | Pass | Tiles 1_1, 1_2, 4_1, 4_2, 2_3, 3_3 |
| Less than $500: "You need $500 to buy this land." and nothing changes | Pass | Message received, tile still grass, cash $346 |
| `/cash 5000` and buy: tile turns to floor, "Land bought!", cash -$500, signs now $750, a new sign next to the new tile | Pass | Cash 5,346 to 4,846, new sign on tile 1_3 |
| 2 more purchases cost $750 and $1,125; next price $1,688 | Pass | Cash 4,846 to 4,096 to 2,971 |
| Stop and Play: bought tiles stay, signs show the next price | Pass | 7 floor tiles, signs $1,688, cash $2,987 |
| `/resetdata`: back to 4 start tiles and $500 signs | Pass | 4 floor tiles, 6 signs at $500, cash $0 |
| A long line bends into a second lane without getting stuck | Pass | 16 guests: 1 to 8 in lane 1, 9 to 16 in lane 2, each within 1 stud of its spot |
| Guests sit in the 10 seats facing the screen | Pass | 10 seat markers; seated guests face +Z with their buckets |
| 2 players: you see the other cinema's signs, but no "Buy land" prompt | Pass | Andres |

## Problems and rough edges

- **Bought land has no use yet.** It turns grey and that is all, until build
  mode lets you place seats and screens on it. A player who buys a tile today
  will ask "now what?".
- The signs read well up close but are small from across the plot. They could
  be taller, or show a price label above them.
- A 17th guest and beyond keeps walking past the last line spot toward the
  counter. Only reachable with `/guests`; more `TicketLine` spots fix it.
- 10 seats fill fast with `/guests`, but felt fine at the normal arrival rate.

## Score: 5/10

Buying land you can see grow is the hook that Restaurant Tycoon 3 and Retail
Tycoon 2 are built on, and it gives cash a long-term goal (pillar "Your
cinema"). Today, though, new land is empty grass you cannot use, so it changes
nothing about how the game plays. Expect about 8/10 once build mode lets
players fill that land and show it off.
