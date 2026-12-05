# PR #3: Service animations and effects on every sale

| | |
| --- | --- |
| PR | [#3](https://github.com/aruizfin/cinetycoon/pull/3), merged 2026-12-05 |
| Code tested | `feature/service-feel` @ `32c46fc` (24 scripts, byte-for-byte match) |
| Tested | 2026-12-05, Claude solo in Studio; 2-player check by Andres |
| Result | **Pass**, no red errors in Output |
| Score | **6/10**: every sale now feels like a reward, but there are no sounds yet and the emotes are generic |

## Checks

| Check | Result | Evidence |
| --- | --- | --- |
| Tap E at tickets: your arm moves, a ticket flies to the guest, green "+$5" | Pass | Point emote played (loaded, 1.79 s), FxTicket flew 0.33 s, "+$5" in green, $5 paid |
| Hold E at popcorn: kernels pop while held, then a bucket flies, "+$3" | Pass | Kernels during the hold, prompt fired after 0.5 s, FxBucket flew, $3 paid |
| The served guest waves and carries a popcorn bucket, keeps it while seated | Pass | Wave emote playing (1.75 s), bucket welded to the right hand, still there when seated |
| Legendary: gold "+$75 (x15)" and "+$45 (x15)", gold coins, cheer | Pass | Gold text, 24 gold coins, cheer emote (2.5 s), bucket scaled x1.5 |
| Snack left alone: grumpy face for 3 s, no money, no bucket | Pass | 😠 shown for 3.0 s, cash unchanged, no bucket |
| 2 players: you see the other player's ticket, popcorn and "+$" | Pass | Andres |

## Problems and rough edges

- No sounds yet: 3 sound IDs are needed in `Config.ServiceSounds` (cash
  register, popcorn pop, fanfare). Sound is half of game feel.
- When seated, the bucket tilts with the hand. Cosmetic.
- The hand-over, wave and cheer are Roblox's built-in emotes. Our own
  animations are [Release].

## Score: 6/10

Every sale is now a small reward: the ticket flies, "+$" pops, coins burst,
and the guest waves and walks off with popcorn. That is the "Busy hands"
pillar working, and juice like this is what keeps players on clicker loops.
It is still standard for the genre, so it stops the game feeling cheap rather
than making it stand out, and without sounds it is half done. Adding the 3
sounds is the cheapest point we can get anywhere.
