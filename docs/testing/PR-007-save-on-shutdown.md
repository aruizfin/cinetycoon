# PR #7: Wait for every save before the server closes

| | |
| --- | --- |
| PR | [#7](https://github.com/aruizfin/cinetycoon/pull/7) |
| Code tested | `fix/save-on-shutdown` @ `d3ba9d4` on top of `main` @ `c3ef59c` (only `PlayerData.luau` changed; byte-for-byte match) |
| Tested | 2026-12-05, Claude solo in Studio |
| Result | **Pass**, no "shutdown timed out" warning and no red errors |
| Score | **4/10**: invisible to players, but it prevents lost progress and lock-outs that would hurt ratings |

## Why this PR exists

Found while testing PR #4: in Studio, 2 of 3 earlier Stops left the player's
save locked, and reading the code showed why. When a server closed, the
shutdown step counted a save that had already started as finished and let the
server close mid-save. Live, that loses up to a minute of progress and locks
the player out for 3 minutes ("Your cinema could not load safely") after every
game update.

## Checks

| Check | Result | Evidence |
| --- | --- | --- |
| Play, `/cash 500`, Stop at once; Play again: cash kept, not kicked | Pass | Loaded with $500 |
| Same test, 3 rounds in a row | Pass | After each Stop the saved record held the new cash ($500, $600, $700) and **no lock** |
| No "shutdown timed out" warning, no red errors | Pass | Output clean |

The race itself cannot be forced by hand. The PR's unit tests cover it, and
two of them fail on the old code.

## Score: 4/10

Players never see this, so it adds nothing to the fun. Without it, though,
every update could wipe a minute of progress and kick returning players for 3
minutes, which is how a game collects angry reviews and dislikes. Low score
for fun, but a must-have before any live test.
