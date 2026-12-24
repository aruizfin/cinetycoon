# PR #58: A furnished starter cinema for new players

| | |
| --- | --- |
| PR | [#58](https://github.com/aruizfin/cinetycoon/pull/58) |
| Follows | Claude's new-player playtest (2026-12-09), finding 4: a new player spawned on a bare grey slab, and the projector's stand cut through the screen |
| Code to test | `claude/project-thread-ngql3t` @ `4322ca3`: main `e00ffe1` (PR 56) plus the PR: 8 scripts (`BuildCatalog`, `Logic/BuildGrid`, `Logic/BuildJournal`, `Logic/GoalChain`, `Logic/ProfileSchema`, `Systems/Build`, `Systems/Goals`, `Controllers/BuildController`). The fix re-check ran on `8f1ef9c` (`BuildController` only). Main `94f283a` (PR 53: docs, art and tools only) was merged in at `de3b1f4` before the test, and main `3df2644` (PR 57) at `4891e32` after it |
| Decision | D-056, PROPOSED (docs/25-STARTER-CINEMA.md). Save v14 (`gift` on layout entries) |
| Tested | 2026-12-23, 22:38 to 23:10 UTC, by Claude, solo, 4 Plays, on the test stores `PlayerData_starter1` (a brand-new save) and `PlayerData_starterold1` (a copy of a v13 save). Andres's save was never loaded |
| Result | Pass, after 1 wording fix (re-checked). All 10 steps of the PR's plan pass. Studio also showed that the docs named the wrong doors; the docs and the test are fixed. Phone and 2 players are Andres's |
| Score | **7/10**: The first thing a new player sees is now a cinema: from the spawn, a tiled lobby, red carpet, walls with posters and film strips, lit marquee posts and NOW SHOWING signs, and the projector beside the picture instead of through it. It costs nothing the game needs: starter pieces gave $0 back through remove, undo, swap, move and rejoin, guests walked in and out between the marquee posts, the guide and goal 3 work, Studio held 60 fps, and an old save loaded unchanged. Held back because there is one look for everyone, the pieces take 57 of the 200 items, the side walls stand where the next land tile joins, a guest's arm brushes a marquee post for a moment on the way in, and phone and 2 players aren't tried |
| Expected score | 7/10. The first minute finally looks like a cinema tycoon, which is what a new player judges the game on. It would score higher with a starter style to pick, and if the starter didn't take 57 of the 200 items |

## Plan

- **Code and save.** Studio held main `e00ffe1` (107 scripts). Copy the 8
  scripts in with the segmented kit (each piece and each script checked by
  length and checksum), then point `PlayerData` at the new test store
  `PlayerData_starter1` (a fresh store is a brand-new save). Expected
  listing: 107 scripts, hash 1644772805.
- **Old save.** Copy the v13 save in the test store `PlayerData_goalsold1`
  into a new store, `PlayerData_starterold1` (lock cleared), so the v13 to
  v14 step runs on real data and the source stays as it was. A layout
  fingerprint (every entry's item, cell, turn, level, lift, height and
  paint, sorted and hashed) before and after shows whether anything moved.
- **Probes** (client, read-only): cash changes, build results, the build
  status line, goal attributes, where guests cross the plot's front edge,
  frame rate and render times.

| # | Step | Pass when | Result |
| --- | --- | --- | --- |
| 1 | Join a new save; look from the spawn before moving; screenshot | Floors, walls, posters, marquee lights, NOW SHOWING signs; the projector beside the screen, its beam on the picture | Pass: 57 pieces, every one a gift, cash $0; tiled lobby, red carpet, wine walls with posters, lit marquee posts, NOW SHOWING signs; the projector stands beside the picture and its beam lands on it (`pr58-01-spawn-view`, `pr58-spawn-before-after`) |
| 2 | Guests walk in, buy tickets, queue, get popcorn, sit, leave | In and out between the marquee posts; lines fold without running into a wall | Pass: guests turned in from the sidewalk at cell 24 and left at cell 34, both inside the open front (24 to 39); 8 tickets sold; guests who found the line full stopped on the sidewalk. How the full line folded wasn't watched closely; the unit test keeps all 24 spots of both lines clear of walls. See finding 2 and note 1 |
| 3 | The guide's 5 steps | Work as before | Pass: sell a ticket, serve popcorn, buy an upgrade ($40), clean a seat, then ALL DONE (the build step had already counted: build mode was opened before it) |
| 4 | Tap a starter wall in build mode; remove it; UNDO | REMOVE and the "no cash back" question; cash unchanged both ways; the wall back | Pass, with finding 1 (wording; fixed in `8f1ef9c` and re-checked) |
| 5 | Swap a starter wall into a Doorway; sell the Doorway | Full Doorway price; half of it back | Pass: the ghost read "Swap in Doorway: $30" (gold); cash $100 to $70; the Doorway was bought (no gift) and kept the wall's cream paint; selling it said "SELL +$15" and gave +$15; UNDO twice took the $15 back, then "Swapped it back +$30!", and the poster wall came back a gift |
| 6 | Move a starter plant, then remove it | Still a gift after the move; $0 | Pass: "Plant moved!", still a gift showing REMOVE; removed for $0; UNDO twice put it back where it started, a gift |
| 7 | Goal 3 | "Buy 3 decorations" 0/3; a bought plant counts, a moved starter plant doesn't | Pass: the card read "NEXT GOAL 3/24 · Buy 3 decorations · +$100 · 0/3 decorations" (`pr58-07-goal3-chip`); a bought plant ($20) made it 1/3; moving a starter plant away and back left it at 1/3 |
| 8 | Rejoin | Same cinema; starter pieces still REMOVE | Pass: 58 items (57 gifts and the bought plant), the same paint (charcoal 8, cream 12, wine 12) and wall heights (4 at 14 studs), cash $108, goal 3 at 1/3; a starter window wall showed REMOVE, the bought plant "SELL +$10" |
| 9 | Frame rate against the old starter | No real drop | Pass: 59.8 fps with the new pieces, 59.9 with them hidden, 60 again shown (Studio caps at 60); render CPU 10.03 ms shown, 9.69 hidden, 9.78 shown; GPU 3.07, 2.83, 2.88 ms. The new pieces are 220 parts, 4 lights and 14 GUIs |
| 10 | Load an old save (a copy of a v13 save) | Cinema unchanged; the save turns v14 | Pass: before, v13 with 17 items, fingerprint 2315023491, 0 gift flags; in Play, the same 17 items and fingerprint, 0 gifts, no starter piece added (its goal chain went on at goal 11); after, v14, the same fingerprint, 0 gift flags, no lock |
| 11 | Output | No game errors | The last Play's output held only the island and server start lines. Studio clears the log each Play, and the first 3 Plays' output wasn't read |
| 12 | Put main `e00ffe1` back | Byte-exact, `PlayerData_v1`, Edit mode | Pass: 107 scripts, listing hash 2123474204, `PlayerData_v1`, ServerStorage empty, Edit mode, the place not saved |
| 13 | Phone, 2 players | Andres's | |

## Run: 2026-12-23, 22:38 to 23:10 UTC

Studio was in front (60 frames a second), so this run has pictures. The plot
sign was hidden on the client before every picture. Pictures are in
`/mnt/project-files/starter-cinema/screens/` (Studio screenshots stay out of
the repo).

| Play | Code, store | What |
| --- | --- | --- |
| 1 | `4322ca3`, `PlayerData_starter1` (new) | Steps 1 to 7 and 9 |
| 2 | the same | Step 8 (rejoin) |
| 3 | `4322ca3`, `PlayerData_starterold1` | Step 10 (old save) |
| 4 | `8f1ef9c`, `PlayerData_starter1` | Finding 1 re-check |

Code checks: Studio held main `e00ffe1` byte-exact (107 scripts, listing
hash 2123474204) at the start. The kit wrote all 8 scripts, each equal by
length and checksum, and the listing with the test store was 107 scripts,
1644772805, as expected. For Play 4 only `BuildController` changed
(listing 3508758904, as expected).

| What | Result |
| --- | --- |
| New save | 57 items, 57 gifts, cash $0, the owner at the spawn (plot-local 0, -58), guide started |
| Swap price | A gift is worth $0 in a swap: the Doorway cost its full $30, never $30 minus a refund |
| Refunds seen | Starter pieces removed: $0 (a window wall twice, the moved plant); a NOW SHOWING sign showed REMOVE too. A starter poster wall swapped: $0 credit. Bought pieces: half price (Doorway $15, plant $10) |
| Gift kept | Through move, undo of a removal, undo of a swap and rejoin; never on a swapped-in or bought piece |
| Guest walks (client probe, plot-local studs) | Along the sidewalk at z = -67, in at x = -15 (the middle of cell 24, right beside the marquee post at cell 23), round the booth's left side to the line; out at x = 5 (cell 34) |
| Cost | Render CPU about 0.3 ms a frame for the new pieces, frame rate unchanged at Studio's cap |

### Finding 1: removing a starter piece said "sold!"

Removing a starter window wall asked the right question ("Remove your window
wall? Starter pieces give no cash back.", KEEP and REMOVE) and kept the cash
at $0, but then said "Window Wall sold!", and its UNDO said "Bought it back!"
though nothing was paid. Removing a moved starter plant said "Plant sold!".

Follow-up: fixed in `8f1ef9c` (`BuildController` only). The sell request
remembers the gift flag, so the answer reads "Window Wall removed!", and an
undone sale that moved no cash reads "Put it back!". Re-checked in Play 4:
removing a starter window wall said "Window Wall removed!" with cash
unchanged at $108, and UNDO said "Put it back!" (`pr58-08-undo-put-it-back`),
the wall back as a gift in its cream paint. A bought plant still asked "Sell
your plant for $10?", said "Plant sold!" (+$10) and, undone, "Bought it back
-$10!".

### Finding 2: the docs named the wrong doors

The docs and the PR said Build.doors picks cell 27 to walk in and 35 to leave
by. In Studio, guests walked in at cell 24 and out at cell 34. The ticket
line's first spot (x = -14 studs) and all 12 seats' approach spots (x = -6,
-2, 2 and 6) sit on cell edges, so the game's world-to-plot sum can put them
on either side. The test's exact sum put them on the high side (way in 27,
way out 35); on the low side the picks are 24 and 34, what Studio showed.
Both pairs are inside the open front, so no player sees a problem, but the
test had only checked the walks from its own picks.

Follow-up: fixed in `4f5d34a`. The walk test now checks every open front
cell (24 to 39) as the way in and the way out (every line spot reached,
clear walks to the ticket line and from every seat), so it holds whichever
cell Build.doors picks. docs/25 says what Studio saw.

### Note 1: an arm brushes the marquee post

Guests walk in along the middle of cell 24, 2 studs from the middle of the
marquee post at cell 23 (a 0.8-stud pole). A guest is 4.1 to 4.5 studs
across, so an arm overlaps the pole by about half a stud for under a tenth
of a second at walking speed. Not worth a fix now. [Release]: walks that
keep a guest's width from posts.

## After the test

- Main `3df2644` (PR 57) was merged into the branch at `4891e32`:
  DECISION_LOG keeps D-055, D-056, D-057 in order, GAME_VISION is 0.38, no
  script conflicts, 1,160 Lune tests pass. The two PRs weren't played
  together in Studio; loading main `3df2644` into Studio waits for Andres.
- Studio must run this branch's code (or main after the merge) before anyone
  plays on a save it has touched: older code refuses a v14 save.
- The test stores `PlayerData_starter1` (58 items, 57 gifts, cash $108) and
  `PlayerData_starterold1` (17 items, v14) are kept for re-checks.

## Problems and rough edges

- One look for everyone. [Release]: pick a starter style.
- The pieces use 57 of the 200-item cap (floors count). [Release] idea:
  floors don't count toward the cap.
- The side walls stand where the next land tile joins: a player who buys
  that tile has to MOVE (free) or REMOVE them.
- A guest's arm brushes the marquee post by cell 24 (note 1).
- Phone and 2 players not tried.
