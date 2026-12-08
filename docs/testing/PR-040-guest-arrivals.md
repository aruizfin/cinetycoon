# PR #40: Guests come from the street, players walk at 24, avatars fit the cinema (D-042)

| | |
| --- | --- |
| PR | [#40](https://github.com/aruizfin/cinetycoon/pull/40) |
| Code tested | `claude/project-thread-leezn5` @ `7e40112`, which is main `c18b3a4` plus the PR's 2 commits. Before the test Studio held main `34377cf` exactly (81 of 81 scripts, checked by length and checksum). `34377cf` has the same code as `c18b3a4`. The PR's 13 scripts were patched in: 12 changed, plus the new `GuestFadeController`. All 82 were then checked against `7e40112`. For the test only, `PlayerData` saved to a new store, `PlayerData_arrivalstest`. Andres's save was only read, for step 0 |
| Follow-up | `f4e45f9` fixes findings 1 and 2: the server now applies the 5 to 6 stud range, and the walled-off door warning asks for a way in. The same `AvatarRules` call was run on the live character in this test. The committed code has not been played yet (re-checks R1 and R2 below) |
| Decision | D-042, DECIDED 2026-12-07 from Andres's playtest asks and his card "Avatars 5 to 6 studs tall". Design: [docs/20-GUEST-ARRIVALS.md](../20-GUEST-ARRIVALS.md) |
| Tested | 2026-12-07, about 05:36 to 06:00 UTC. Claude played solo in Studio on a brand-new test save, approved by Andres's card "Yes, test PR 40 in my Studio". The 2-player and phone steps are Andres's |
| Result | **Pass**, with 2 findings fixed in `f4e45f9` and 3 notes. Over 13½ minutes, 96 guests were tracked. None appeared inside the cinema. Guests reached the door in 4.2 to 4.6 s along the sidewalk and 6.0 to 6.3 s over the crossing. All 76 who left faded out on the street. 91 tickets were sold, none to a guest still outside. Walk speed was 24 everywhere. Output showed no errors |
| Score | **6/10**: Every session looks more like a real cinema: guests walk in along the sidewalk or over the zebra crossing and leave down the street (96 in the test, none popping up inside, no ticket sold to anyone still outside), walking at 24 no longer drags, and avatars are scaled to 5 to 6 studs so the rooms and guests look the right size; held back because in a busy cinema most guests fade in right at the door (the 20-guest drawing limit), and it is polish on the loop rather than a new reason to play |

How it was checked:

- **Code and save.** I listed every script (81, all equal to main) and
  patched in the PR's scripts. Each patch checks the file before and after
  it changes it. I pointed `PlayerData` at the test store, so the first
  Play made a brand-new save with the starter cinema and the guide on.
- **Server tracker.** It sampled every guest on the plot 4 times a second,
  in plot space, where the street edge is z = −64. For each guest it kept:
  - where they first appeared;
  - when they reached the entrance;
  - whether they were marked `Vanishing` (fading out) before they went;
  - how many guests were drawn at once.
- **Second monitor.** From about minute 3 on, a second monitor read every
  walking guest's tilt every frame and logged its state changes.
- **Client listener.** It heard every ticket sale on the `ServiceFx`
  remote and checked where the buyer stood at that moment.
- **Hand sales.** The character stood at the booth and the client pressed
  its prompt.
- **Building.** Things were built with the same remotes the build mode
  uses (`RequestPlace`, `RequestUndo`).
- **Dev commands.** `/showcase`, `/staff 3` and `/legendary` were typed in
  the chat box.
- **Avatar heights.** Measured from the feet to the top of the head, with
  hats and hair left out. On plain rigs, Roblox's own `CustomWorldHeight`
  agrees with this measure exactly: rigs asked for 6 and 5 studs came out
  at 6.00 and 5.00.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 0 | **Andres's save, read only.** Do any saved items sit on the cells now kept clear round the moved doors (x 16 to 18 and 46 to 48, rows 0 and 1)? | **Pass.** His save (v6, 27 items) has nothing there. Running the real `sanitize` with the old cells and then the new ones kept all 27 items |
| 1 | **Walk speed** | **Pass.** 24 on spawn, both on `StarterPlayer` and on the character, on the server and the client. 0 in build mode. 24 again after DONE (jump back to 7.2). A 39-stud walk measured 24 studs a second |
| 2 | **Arrivals from the street**, starter cinema | **Pass.** 10 guests appeared along the sidewalk, first seen at x −72, z −67, 2 studs from where the way starts. 8 appeared on the plaza across the crossing, first seen at x −3, z −104 to −106. All walked in through the front-left door: 4.2 to 4.6 s along the sidewalk and 6.0 to 6.3 s over the crossing, against 4.75 s and 6.6 s on paper. Picture: `/mnt/project-files/guest-arrivals/screens/pr40-street-crossing.jpg` |
| 3 | **No early sale** | **Pass.** 91 tickets in all: 12 by hand at the starter booth, the rest by a level-3 cashier in the showcase. None went to a guest standing on the street, and none to a guest not drawn yet. The cashier sells the moment a guest is in, so it is the strictest check. A hand sale with only street guests in line was not set up: the starter's 12 seats sell out exactly as its 12-guest line empties |
| 4 | **Leaving** | **Pass.** All 76 guests who left were marked `Vanishing` before they went, and none was removed without a fade. They faded at the end of a way out: along the sidewalk (x 73, z −66.5) or over the crossing (x 3, z −106). One faded early at the plaza kerb to make room at the 20-guest limit |
| 5 | **Turned away**: the ticket line is shortened while a guest walks in | **Pass.** A wall on the line's 8th spot cut the line to 7. Guest 26 was walking in on the sidewalk at x −59. It turned round, walked back to x −73 where it had appeared, faded and was gone. UNDO and the wall again both worked. See note 2 for a first wall that missed the spots |
| 6 | **Busy cinema** (`/showcase`, 161 things, and `/staff 3`) over about 6 minutes | **Pass, with a limit.** At most 20 guests were drawn at once, with no errors in Output. Leavers faded early when new guests came. Most new guests stepped in at the door's sidewalk spot instead of walking from down the street: 66 of the 84 who arrived during the run (note 1) |
| 7 | **Legendary** (`/legendary`) | **Pass.** The Pellicano appeared on the sidewalk at the door, because the dev command adds a guest who is already in. It walked in and was seated within 27 s. Claude can't hear Studio, so the honk is unchecked. No errors |
| 8 | **Building at the doors** | **Pass, with a finding.** A wall at (16, 0) and plants at (46, 0) and (17, 1) were refused with "Overlap", the reason kept-clear cells give, and the cash didn't change. Then a wall at (16, 2), right inside the showcase's street entrance: it was placed, and the server warned "Guests can't walk to 99 places in your cinema. Build Stairs to them." The count is right, since the whole cinema is cut off, but the advice is wrong (finding 2) |
| 9 | **Avatar scale** | **Finding, fixed.** In Play, Andres's avatar stood 6.37 studs, with height, width, depth and head scales at 0.982. Guests stood 4.94 to 5.61 (median 5.42). The place's Avatar Settings is not at 5 to 6 (finding 1). The 5 to 6 stud rule applied by the server brought the same avatar to 5.89 standing. That is 6.00 by the rule's own measure (the idle pose takes off about 0.1). Scales went to 0.907 and walk speed stayed 24. It held when applied as the character was added and when its appearance loaded, after respawns too. Before and after, same camera: `/mnt/project-files/guest-arrivals/screens/pr40-avatar-before-after.jpg` (not in the repo: it shows his avatar) |
| 10 | **2 players and a phone** | Not run: needs Andres. Extra test windows can't be driven remotely |

Afterwards I put main's scripts back, removed `GuestFadeController` and
pointed `PlayerData` back at "PlayerData_v1". Listing every script again
showed all 81 equal to main `34377cf`, byte for byte, as before the test.
No stray scripts and no test rigs were left. The test save stays in
`PlayerData_arrivalstest`, and nothing reads that store.

## Findings

1. **Avatar Settings was not at 5 to 6 studs.** Andres was asked to set it
   himself. Studio's avatar window can't be driven remotely, and code can't
   read that setting. In Play his avatar stood 6.37 studs at scale 0.982.
   With 5 to 6 it would be 6.00, and his own scales are 1. The 0.982 fits a
   maximum of 6.5, or a setting other than the one planned.
   Follow-up: fixed in `f4e45f9`. `Plots` now gives every R15 character an
   `AvatarRules` tree as it spawns: `AvatarBodyRules` set to CustomScale
   with `Config.AVATAR_HEIGHT_MIN`/`MAX` = 5 and 6. Nothing needs setting
   in Studio, and it is the same in every copy of the place. This test
   checked the same call on the live character and on respawns. Re-check
   R1 plays the committed code.
2. **The walled-off door warning asked for stairs.** With the street
   entrance shut, the showcase's balcony seats counted as "upstairs", so
   the hint was "Build Stairs to them". The real fix is a way in, and
   nothing upstairs can be reached until there is one.
   Follow-up: fixed in `f4e45f9`. When a counter's line or the exit can't
   be reached, the ground floor is shut, and the warning now says "Leave a
   way in, or build a Doorway". The street door makes this mistake likelier:
   players build their front wall a row inside the kept-clear door cells.
   Re-check R2.

## Notes

1. **In a busy cinema, most guests step in at the door.** Seated guests
   count toward the 20-guest drawing limit. A new guest waits undrawn until
   a slot frees, and by then they count as in, so they fade in on the
   sidewalk spot right in front of the door. Starting them farther out
   would let the cashier sell to someone still outside. In the starter
   cinema, guests walk the street as designed. [Release]: keep about 4 of
   the 20 for people walking in, or draw far seated guests more cheaply so
   the limit can rise (docs/performance budget).
2. **A wall between two line spots doesn't shorten the line.** This rule
   is older than this PR. The first test wall stood 1 cell thick between
   the line's 7th and 8th spots, on none of the spots' cells. The line kept
   12 places, and a waiting guest stood partly inside the new wall.
   `BuildGrid.lineRoom` only checks the cells the spots stand on. A wall on
   a spot works (step 5). Worth checking the cells between spots too, in a
   later building PR.
3. **One odd pose, seen once.** One screenshot caught a guest lying across
   the plaza kerb at the crossing: `screens/pr40-odd-pose-at-kerb.jpg`.
   Guests can't fall over, because FallingDown and Ragdoll are off.
   A monitor then read every walking guest's tilt every frame for the
   rest of the run, about 10 minutes. It saw none, across more crossings
   both ways and dozens of street walks. Watch for it in the next playtest.
4. **The fades themselves** were not measured on screen frame by frame.
   The server marked every leaver `Vanishing`, which is what the client
   fades out, and `GuestFadeController` ran with no errors.
5. **`/legendary`** brings its guest in at the door, because the dev
   command adds a guest who is already in. A Legendary that arrives in play
   walks the street like everyone else when it is drawn on time.

## Re-checks for the next Studio turn

- **R1 (`f4e45f9`).** Play and run `measure-avatar.luau`: the player
  stands 6.0 or less (about 5.9 standing). Reset the character: still 5.9.
  Walk speed is 24, and Output has no "[Plots] could not scale".
- **R2 (`f4e45f9`).** `/showcase`, then a wall at (16, 2) inside the street
  entrance. The warning says "Guests can't walk to N places in your
  cinema. Leave a way in, or build a Doorway."

Both played on 2026-12-07 in the PR #44 Studio test (main `a03c46e` plus
PR #44: [PR-044-busy-cinema-arrivals.md](PR-044-busy-cinema-arrivals.md)):

- **R1: pass.** 5.89 studs standing (height scale 0.91), walk speed 24;
  after a reset (respawn in 3.4 s) 5.89 and 24 again. No "[Plots] could
  not scale" in Output.
- **R2: pass.** "Guests can't walk to 99 places in your cinema. Leave a
  way in, or build a Doorway." UNDO took the wall back.
