# PR #29: City island, round 2 (more detail and beauty)

| | |
| --- | --- |
| PR | [#29](https://github.com/aruizfin/cinetycoon/pull/29) |
| Code tested | `claude/project-thread-uwwbi7` @ `de8a147` for the first run, then the fixes `4711168`, `fc8f5ec` and `c0fd2fb` for the re-checks: main's game code (`ea1be10`) plus the 3 files listed in the PR (`IslandGreybox`, `Greybox`, `Plots`). Each copy was checked byte for byte against the branch (length and checksum) |
| Decision | None new: D-034 (the island map); plan in [docs/13-CITY-ISLAND-MAP.md](../13-CITY-ISLAND-MAP.md) section 10 |
| Tested | 2026-12-06, about 03:35 to 04:05 UTC, Claude solo in Studio (a 1278 x 607 window), on Andres's save (his cinema on plot 1, guests and staff running). Two players and a phone were not tried |
| Result | **Pass** after fixes. The test found 5 things (flat-looking umbrellas, umbrellas over sloping sand, a roof tank poking into a billboard, a fountain spray too faint to see, the template spawn pad next to the statue). All 5 were fixed and re-checked |
| Score | **6/10**: the island now looks lived-in from the plaza (sunny light, our 7 films on rooftop billboards, the Legendary Pellicano as a statue, a fountain, lamps and parked cars, a beach with umbrellas and boats) at almost no cost (1,329 parts, at most +7.6k triangles in a view); held back by boxes instead of models, nothing moving in town except the fountain, and a hub players cross in seconds on the way to their cinema |

How it was checked: I copied the 3 modules into the DEV place, pressed Play,
read the Output, looked from the client's camera (plaza, statue, fountain,
billboards, a town street, the pier, the beach, above), checked positions
with scripts on the server (cars against buildings and streets, rays at the
sand under every umbrella, towel and tower leg), and measured triangles,
draw calls and render time with round 2's parts shown and hidden. For each
fix I stopped Play, patched `IslandGreybox` (base and result checksums
checked), and played again. Afterwards I put main's 3 modules back from
backups and deleted the backups. Screenshots are in the project files,
`city-island/screens/pr29-*.jpg`.

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. The island builds | Pass | Output: `[Greybox] built the island in 0.09 s: 1336 parts` on the first run, `0.09 s: 1329 parts` after the fixes (7 roof props fewer). No warnings |
| 2. Spawn and plaza | Pass after a fix | A sunny afternoon with clouds; the far side of the island visible from the plaza. The statue stands on its plinth facing out, with its plaque (`pr29-statue.jpg`): no Creature tag, no Humanoid, anchored. Flower beds on the other 5 bisectors. The fountain's spray was hard to see (finding 3) and the template spawn pad sat by the plinth (finding 5) |
| 3. Town buildings and billboards | Pass after a fix | Windows on every upper storey split by two columns, cornices, doors, tanks and fan boxes on big roofs. Billboards read clearly up close in each film's colours and lettering (`pr29-billboard-close.jpg`) and from the plaza (`pr29-plaza-to-lot1.jpg`). One roof tank poked into a billboard (finding 2) |
| 4. Town streets | Pass | 24 lamps and 18 parked cars. A footprint check found no car or lamp inside a building, and all 18 cars fully on a town street, none touching a sidewalk (`pr29-town-street.jpg`) |
| 5. Your lot | Pass | The pylon sign on the sidewalk reads "&lt;owner&gt;'s Cinema" on both faces; the other 5 lots read "Free plot". The cinema's front shows from the plaza, no longer behind the sign (`pr29-plaza-to-lot1.jpg`) |
| 6. Beach | Pass after fixes | Boats float by the pier (hull -4.6 to -2.2, sea at -4; `pr29-pier-boats.jpg`); rocks sit in the sand at the water's edge; the lifeguard tower's legs stand on the sand (rays: 0.00 gap). The umbrellas looked like planks (finding 1) and half of them stood over sloping sand (finding 4) |
| 7. A Pellicano guest still animates | Pass | `/legendary` brought a Ciak Ciak Pellicano guest to the cinema. While it walked the line, 6 of its 10 joints moved within a second (the client's procedural pose). The statue has no tag, so nothing animates it |
| 8. Performance | Pass | Table below |

### Performance

Each view held for 1.5 s, then 45 to 60 frames averaged with round 2's 566
parts shown, and again with them hidden on the client (`LocalTransparencyModifier`,
their particles and labels off). Guests moving in and out of view change the
count by up to 10k triangles between samples.

| View | Round 2 shown | Round 2 hidden | Cost of round 2 |
| --- | --- | --- | --- |
| Plaza to plot 1, player height | 209,774 triangles, 240 draw calls, 10.8 ms | 209,335, 236, 10.3 ms | +0.4k triangles, +4 draw calls |
| A town street | 88,116, 152, 10.5 ms | 86,741, 148, 9.8 ms | +1.4k, +4 |
| Over the plaza, 90 studs up | 174,321, 204, 9.8 ms | 168,520, 192, 10.3 ms | +5.8k, +12 |
| By the statue | 125,856, 177, 10.1 ms | 118,264, 168, 10.8 ms | +7.6k, +9 |

Clouds off, plaza view: 217,036 triangles, 244 draw calls, 10.45 ms; on
again a moment later: 222,011, 249, 10.33 ms. No measurable cost. Render
CPU stays near 10 ms in every case, which PR 22 found is Studio's own cost
on this laptop. Within the budget in [docs/15-PERFORMANCE.md](../15-PERFORMANCE.md):
under 1,500 parts, and the busiest view (with Andres's cinema and its
guests) stays under 350k triangles.

## Findings

1. **The beach umbrellas looked like planks.** Their canopies were flat
   discs 0.6 studs thick: seen from the sand, edge-on, they read as boards on
   poles (`pr29-umbrellas-before-fix.jpg`).

   **Follow-up:** fixed in `4711168`: each canopy is a sphere mesh squashed
   to 9 x 2.6 x 9, a dome from every side. Re-check R1 passes.
2. **A roof water tank poked into a billboard** (the bottom of the Revenge
   of the Nachos board, `pr29-billboard-close.jpg`). Also, which buildings
   got billboards depended on table order: 12 big buildings tie for nearest
   to the plaza.

   **Follow-up:** fixed in `4711168`: a roof with a billboard gets no tank
   or fan box (the dice still roll, so the other roofs keep theirs), and the
   billboards go on the nearest big building on one side of every town
   street, then the other sides: each of the 6 streets shows the plaza a
   film. Re-check R2 passes.
3. **The fountain's spray was almost invisible:** small sparkles, a few
   dots by the tower (`pr29-fountain-before-fix.jpg`).

   **Follow-up:** fixed in `4711168`, then tuned live in Studio and
   committed as `fc8f5ec`: soft white puffs (the engine's smoke texture),
   60 a second from each of 4 jets, rising about 8 studs. Re-check R3
   passes.
4. **Half the umbrellas stood over sloping sand.** 9 of 18 poles stood 0.2
   to 2.95 studs above the sand, one over the water: the dry sand is flat
   only to about 40 studs out from the grass, and they stood 38 to 46 out.

   **Follow-up:** fixed in `c0fd2fb`: they stand 28 to 34 studs out. Rays
   under every pole, canopy edge and towel hit sand at exactly -2; the
   nearest palm trunk is 10.4 studs away. Re-check R4 passes.
5. **The template spawn pad sat next to the statue,** a grey square with a
   black decal overlapping the plinth's corner (`pr29-statue.jpg`).

   **Follow-up:** fixed in `4711168`: the pad is invisible and lets players
   through. Players still appear there and the game moves them to their plot
   within 0.3 s (checked with `LoadCharacter`). Re-check R5 passes.

Notes, not bugs:

1. Right after the capture camera jumps, labels that were not on screen yet
   draw blank for a frame: shop signs and billboards looked empty in the
   first shot of a view and fine in the next
   (`pr29-town-street-first-frame-signs-blank.jpg` against
   `pr29-town-street.jpg`, `pr29-plaza-to-lot1-first-frame.jpg` against
   `pr29-plaza-to-lot1.jpg`). Players' cameras move smoothly, so they should
   not see it. This also explains note 4 of the PR 25 log.
2. From high up, Studio's automatic graphics quality still drops the far
   half of the island (`pr29-aerial-far-parts-culled.jpg`), as in PR 25.
3. 4 of the 7 films have dark posters, so from across the plaza those
   billboards read as dark boards with gold edges; the titles are readable
   from the middle of the plaza.
4. Andres's save gained normal income while Play ran, plus one Legendary
   visit from `/legendary`; no `/setcash`.
5. Not tried: a phone, 2 players, walking every street.

## Re-checks after `4711168`, `fc8f5ec` and `c0fd2fb`

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| R1 | Look at an umbrella group from the sand | Domed canopies on poles | Pass (`pr29-umbrellas-after-fix.jpg`) |
| R2 | Check the 7 billboards' roofs; look at the one that had a tank | No tank or fan box under a billboard; one billboard on each street | Pass: no tank or fan box within 20 studs of a billboard; billboards on all 6 streets (`pr29-billboard-roof-after-fix.jpg`) |
| R3 | Hold the camera on the fountain for 2 s | 4 jets that read from the plaza | Pass (`pr29-fountain-after-fix.jpg`) |
| R4 | Rays at the sand under every umbrella pole, towel and tower leg | Everything on the sand | Pass: gaps 0.00 to 0.01 studs |
| R5 | Look at the statue; respawn | No pad by the plinth; spawning still works | Pass (`pr29-statue-no-spawn-pad.jpg`; respawned at the hidden pad, moved to plot 1 within 0.3 s) |

After the test, Studio went back to main's code: `IslandGreybox`,
`Greybox` and `Plots` restored from backups (checksums match `ea1be10`),
the backups deleted, and all 76 scripts listed against main's: identical
except `StaffAnimationController`, which already differed before the test.

## Score

**6/10.** The island now looks lived-in from the plaza (sunny light, our 7
films on rooftop billboards, the Legendary Pellicano as a statue, a fountain,
lamps and parked cars, a beach with umbrellas and boats) at almost no cost
(1,329 parts, at most +7.6k triangles in a view); held back by boxes instead
of models, nothing moving in town except the fountain, and a hub players
cross in seconds on the way to their cinema.

Below the expected 7: up close it is clearly nicer than PR 25, but a town
with nobody in it still feels empty, and the buildings are still boxes.

What would raise it: something alive in town (cars driving the ring road,
people on the sidewalks) [Post-release] or modelled buildings and props from
Blender [Release]: about 7. Day and night with lit windows and billboards
[Release]: about 7 to 8 with the models.
