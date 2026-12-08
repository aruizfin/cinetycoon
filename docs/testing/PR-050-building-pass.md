# PR #50: The building pass (walls across floors, free height, 1-stud floors, your door, sprint)

| | |
| --- | --- |
| PR | [#50](https://github.com/aruizfin/cinetycoon/pull/50) |
| Code tested | `claude/project-thread-meh52a` @ `3685911` (on main `f1208a1`), then the fix `3afc39a` for the re-checks. Studio held main `f1208a1` (95 scripts) when it was handed over, so I copied in the 21 scripts the PR lists (18 changed, 3 new), each checked by length and checksum: afterwards all 98 scripts matched `3685911` byte for byte, with `PlayerData` different only in its store name (the test store, below) |
| Decision | D-049 (Andres's playtest #2, 2026-12-08 06:05 UTC; "yes start it go" 06:06 UTC). Plan and rules in [docs/22-BUILDING-PASS.md](../22-BUILDING-PASS.md). Save v10 |
| Tested | 2026-12-08, about 07:02 to 07:28 UTC, re-checks 07:36 to 07:42 UTC (Andres approved the test on his card "Test it now" at 07:01 UTC). Claude played solo in Studio on a new test store, `PlayerData_buildpass1` (Studio only, never committed), so the v10 code never touched Andres's save. The phone and 2-player steps are Andres's |
| Result | **Pass** after 3 fixes (`3afc39a`), all re-checked in Studio |
| Score | **7/10**: Building across floors finally works the way Andres asked in playtest #2: walls go up floor after floor and meet the wall above, lamps and signs hang at any height (guests walk under anything 7 studs up), floors are half as thick, guests walk in and out through the door you built (the street walks are aimed at it, nobody buys a ticket before reaching the booth, and a cinema walled shut warns you), and Shift runs. Held back from 8 by what's still missing around it: no roofs or railings, nothing in build mode shows where guests come in, a raised item's click box still spans its full height, and nobody has tried the RUN button on a phone or the building with 2 players. One score per part below |

How it was checked:

- I pointed Studio's `PlayerData` at the test store and copied the 21
  scripts in with a segmented kit: every new piece of text went up with
  its own length and checksum, and each script was rebuilt from what
  Studio held plus those pieces and checked again before it was written.
  The kits are in the project files, `building-pass/studio-kit/`
  (`to-pr50-3685911-from-f1208a1/`, the fix `fix-3afc39a-from-3685911/`,
  the way back `back-to-main-f1208a1-from-3afc39a/`, the store scripts).
- Build actions went through build mode (keys, clicks on the HEIGHT
  switch) and, for setups, as requests from the client with the same
  remotes build mode uses. A client probe logged every build reply, the
  character's walk speed, every toast, and where each ticket buyer stood
  (plot-local) when the booth sold to them. Screenshots for the looks;
  they stay in the project files (`building-pass/studio-test/screens/`).
- Afterwards I put main `f1208a1` back: all 95 scripts byte-exact
  (listing checksum 441924013), the 3 new modules deleted,
  `STORE_NAME = "PlayerData_v1"`, no test scripts anywhere, Edit mode.
  The place itself is not saved; Andres saves it (Ctrl+S).

## Scores by part

| Part | Score | Why |
| --- | --- | --- |
| Walls across floors | 7/10 | A wall on Floor 2 stands with no floor laid under it, and the wall below grows to meet it, so a building goes up floor after floor the way Andres tried to build it. No roofs or railings yet |
| Free height | 7/10 | ▲ ▼ and T / G raise a lamp or sign stud by stud, each item remembers its height, a move keeps it, and anything 7 studs up hangs over a seat row with guests walking under it. A raised item's click box still spans its full height |
| 1-stud floors | 6/10 | Floors look half as heavy and rooms gain a stud; a screen and the projector fit under them. Small on its own |
| Your door | 7/10 | Guests walk in and out through the door you built, two doors split in and out, the red carpet rolls out there, and the old squares are free to build on. After the fixes nobody buys on the sidewalk and a cinema walled shut warns you. Nothing in build mode shows where guests come in |
| Sprint | 7/10 | Shift runs at 36 and walks again at 24, build mode doesn't break it, and Shift Lock is gone. The phone RUN button is untested |

## Checks

| Step (PR body) | Result | Evidence |
| --- | --- | --- |
| 0. Setup | Pass | 98 scripts byte-exact with `3685911` (only `PlayerData`'s store name differs); a fresh v10 save on the test store |
| 1. Walls across floors | Pass | A wall placed on Floor 2 over a ground wall, with no floor laid there: both stand, and the ground wall is drawn 16 tall to meet it; next to laid floor a wall stops at the floor (15). ERASE of the floor round a floating wall is allowed; ERASE under an item that stands on the floor is refused (`FloorInUse`), as before. Screenshot `pr50-step1-walls-stacked.jpg` |
| 2. Height | Pass (COPY not run) | Lamp: HEIGHT shows, ▲ to the top (+7) and ▼ to the floor, T and G the same, stopping at both ends. A wall sign comes down to 6 below its own spot (to the floor). Each item keeps its own height in the switch. Hung 7 studs up or more, items count as overhead: a TICKETS sign over a seat row with guests walking under it and sitting (screenshot `pr50-step2-sign-over-seats.jpg`). Moved, it keeps its height. A lamp floats on Floor 2 with no floor laid. Heights the client can't pick are refused by the server (`Invalid`). COPY keeping the height was not tried (see notes) |
| 3. Floors | Pass | The slab is 1 stud; the 14-stud screen and the projector stand under a laid floor (screenshot `pr50-step3-screen-under-1-stud-floor.jpg`) |
| 4. The way in | Pass after fixes 1 and 2 | The front walled shut with one Doorway away from the old squares: guests walk the street to it, come in and leave by it (screenshot `pr50-step4-guest-through-built-door.jpg`). A second doorway: they come in by the one at cell 22 (by the booth) and leave by the one at cell 41 (the shorter walk from the seats). Walls built on the old squares. A star's red carpet rolls out at the door. Tickets on the sidewalk and the walled-shut warning: findings 1 and 2 |
| 5. Sprint | Pass | Shift held: walk speed 36; let go: 24. Build mode opened while running and closed again: 24 (build mode's own hold at 0 in between). Shift Lock doesn't come on. One warning in the output: finding 3 |
| 6. Save | Pass | Stop, then Play: 30 items back as left, the 4 raised ones at their heights (2, 3, 2 and 2), the walls on Floor 2 and the laid floors; the save is v10 |
| 7. Frames | Pass | On the 166-item showcase: 34.8 to 37.8 ms on the server per accepted build action, in the same range as the 30 to 43 ms measured at PR #43, with the door pick now running after every change |
| 8. Main back | Pass | All 95 scripts match main `f1208a1` byte for byte (listing checksum 441924013); `STORE_NAME = "PlayerData_v1"`; no other scripts anywhere |
| Phone | Not run | Andres's phone: the RUN button and the HEIGHT switch |
| 2 players | Not run | Andres |

## Findings

1. **A cinema walled shut gave no warning** (fixed in `3afc39a`). With the
   whole front row walled (8 walls, no doorway), no front square led to
   the ticket line or a seat, so the plot's own squares stood in for the
   door; the walk from there started on the inside of the wall, so every
   seat counted as reached, nothing warned, and guests walked through
   the wall. Now when no front square leads to the ticket line or any
   seat, every line and seat counts as out of reach.
   *Re-check (R1) on `3afc39a`*: on joining, the plot marked 12 seats
   and 2 counter lines (5 items); a Doorway swapped into the front wall
   cleared it; swapped back to a wall, the toast "Guests can't walk to 14
   places in your cinema. Leave a way in, or build a Doorway." and the
   marks came back. The exit is not outlined in that case (it would be
   the plot's own square, not one the player chose). **Pass.**
2. **Tickets were sold to guests still on the sidewalk** (fixed in
   `3afc39a`). Of 169 tickets sold in the first run, 25 went to a guest
   still walking along the sidewalk and 17 to one at the door: the booth
   waits a set time for every guest (6 s plus the extra for an aimed
   walk), and many street walks are longer than that. Now a guest drawn
   walking in can't buy before they could have walked their way in and
   on to the booth (`GuestQueue.holdFor`, from `GuestNpcs`).
   *Re-check (R2) on `3afc39a`*: one Doorway by the booth, 201 s: 32
   tickets, all 32 to a guest standing at the booth's line (within 3
   studs of its first spot), none on the sidewalk or at the door. One
   sale every 6.3 s, the same as guests arrive (75 s over 12 seats), so
   the line is no slower. **Pass.**
3. **A warning in the output when the game started** (fixed in
   `3afc39a`): "Insufficent permissions to set DevEnableMouseLockOption".
   The client tried to turn Shift Lock off itself, which Roblox refuses;
   the server's default (`StarterPlayer.EnableMouseLockOption = false`)
   already does it, so the client line is gone.
   *Re-check (R3) on `3afc39a`*: the output held only the 3 start-up
   lines for the whole re-check, and Shift still ran. **Pass.**

## Notes

1. **A raised item's click box spans its full height.** A lamp hung high
   has a tall selection box, and it catches clicks meant for what stands
   under it. [Release]
2. **The Legendary guest (1.5 times as big) can brush a sign hung 7 to
   9 studs up** as it walks under. Cosmetic.
3. **COPY keeping the height was not tried.** The code starts the copy
   at the copied item's height (`Height.start(def.id, placed.lift or
   0)`); worth a look in Andres's playtest. UP (U) copying a wall to the
   floor above without laid floor was not tried either.
4. **Walkers stay in the line's count a little longer.** A guest walking
   in counts toward the line's cap (12, or the room the lobby leaves)
   until they buy; now that they buy at the booth, that is a few seconds
   more per drawn guest. At 12 seats it changed nothing (one sale per
   arrival). Worth watching at a top cashier in a big cinema, where a
   full line turns guests away. [MVP polish]
5. **A swap gives the item a new id.** Swapping a wall for a doorway and
   back works, but a second swap must use the new item (as build mode
   does).
