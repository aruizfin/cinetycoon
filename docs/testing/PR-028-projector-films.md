# PR #28: Films on the screens and a projector

| | |
| --- | --- |
| PR | [#28](https://github.com/aruizfin/cinetycoon/pull/28) |
| Code tested | `claude/project-thread-gd1ylm`: run 1 at `ca5f13a` (main `fe5704b`'s game code plus the PR's 10 files, the old map); runs 2 and 3 at `fa26d4f` and `20c67e0` (main `599ea94` merged in, so the city island map from #25, plus the PR's files and its two fixes). Each copied script was checked byte for byte against the branch (length and checksum). `ProfileSchema` was not copied, so Studio stayed on save v4 (the projector id needs no migration to load) |
| Decision | D-033 (PROPOSED when tested; DECIDED 2026-12-06 by Andres's decision card): films drawn in code on every screen, a Projector item, looks only, save v5. Plan in [docs/12-PROJECTOR-AND-FILMS.md](../12-PROJECTOR-AND-FILMS.md) |
| Tested | 2026-12-06, Claude solo in Studio (a 1278 x 607 window) on Andres's save (his walled-in cinema with 3 seat rows, all 3 staff hired, guests coming and going). Run 1 about 01:05 to 01:23 UTC on the old map; runs 2 and 3 from 01:33 to 01:43 UTC on the island, where plot 1 is turned 210 degrees. Step 1 (a new save) needs a test account, step 9 (phone and 2 players) is Andres's |
| Result | **Pass** after two fixes. Run 1 found that the popcorn bucket and the Pellicano's beak, both striped, failed to draw, and that the error froze every screen's sign. Run 2, on the turned island plot, found that the beam's far edge missed the picture by up to 5 studs when the projector stands off to one side. Both fixed and re-checked |
| Score | **7/10**: the screen finally plays something: during every showtime a projector throws light onto the screen and a short original cartoon plays (a 3-2-1 leader, the title, three scenes, THE END), at the same moment for everyone, so a cinema looks like a cinema in any screenshot or clip, at no measurable cost to the frame rate; held back by simple flat-shape cartoons, no sound, guests who don't react, and 7 films that repeat |

How it was checked: I copied the files into the DEV place, pressed Play,
bought a projector in build mode ($150) and placed it at the back of
Andres's auditorium facing his screen, then watched shows from the client's
camera. To look at one moment of a film for as long as I needed, the test
held the screen's show clock still on my client only (it set the screen's
`ShowEpoch` attribute every frame); the server's shows ran on as normal. I
hid the walls on my client (`LocalTransparencyModifier`) for the views from
above and from the side. A smoke test drew every film from start to end in
a hidden frame. Afterwards I sold the projector, gave back the other $75 it
cost (`/setcash`), put main's scripts back and deleted the 4 new modules.
Screenshots are in the project files, `projector/screens/`.

## Checks

| Step (docs/12 section 7) | Result | Evidence |
| --- | --- | --- |
| 1. A new save has the starter projector | Not run | Needs a test account; never `/resetdata` on Andres's save. The unit tests check that the starter cinema's projector lights its screen from the picture's middle line, and the guest path tests run on the starter cinema with it (every seat, both lines and the exit reachable, also with the seats walled in) |
| 2. Doors open: sign as before, projector dark | Pass | NEXT SHOW, the title and the countdown as on main (`pr28-01-doors-open-sign.jpg`). Run 3: with the clock held 10 s before the film, both beams off and the lens back to glass |
| 3. 0:00: beam, reels, the film | Pass | At 0:00 the lens turns neon, both beams switch on and the reels' spokes turn; the film runs leader 3-2-1 (`pr28-02-film-leader.jpg`), title card, three scenes (`pr28-03` to `pr28-05`, Popcorn Planet 3: the rocket, the landing that pops, the alien), THE END, then back to NEXT SHOW (`pr28-06-back-to-next-show.jpg`). Run 3: lit at 0.5 s and at 39.5 s of the film |
| 4. Whole films, readable? | Pass after fix 1 | Popcorn Planet 3 watched start to end; the Heist's title card (`pr28-07-heist-title-card.jpg`). Every film drawn start to end by the smoke test (below). The scenes read from the back row and from above; the strip under the picture is the smallest text |
| 5. Seats to clean in the strip | Pass | The strip shows NOW SHOWING, the title, "7 SEATS TO CLEAN" and the time left (`pr28-13-budget-three-screens.jpg`) |
| 6. Buy, place, aim, turn away | Pass | Bought for $150 in the Screens tab and placed facing the screen: the beam runs from the lens to the picture (`pr28-09-beam-from-above.jpg`, `pr28-10-beam-from-the-side.jpg`, `pr28-11-reels-and-beam-popcorn-planet.jpg`). Turned away from the screen: no beam, even during the film. Aiming at the nearest of several screens is covered by the unit tests (`FilmReel.aim`), not by Studio |
| 7. Paint, sell | Pass | Painted red with a wood finish: the foot, stand and housing change, the lens and reels don't (`pr28-12-projector-painted.jpg`). Sold at the end: $75 back (cash 11,291 to 11,366) |
| 8. Budget and frame rate | Pass | Three screens in view (two client-side copies of Andres's screen): two films move, the third holds a still (`pr28-13-budget-three-screens.jpg`). 59.9 fps with Studio in front, no frame over 25 ms, render CPU 10.3 ms a frame (the lag check's baseline: 8 to 11 ms), our client scripts 0.033 ms a frame (baseline 0.027) |
| 9. Phone emulator, 2 players | Not run | Andres's step |
| Turned plot (island) | Pass after fix 2 | The projector came back from the save on plot 1, turned 210 degrees, aimed at its screen and lit during the film (`pr28-14-island-turned-plot-ciak-in-space.jpg`, `pr28-19-island-beam-from-the-side.jpg`) |

### Smoke test

On the client, a hidden 320 x 180 frame drew each of the 7 films every
0.25 s from 0 to 40 s, once moving and once as a still: 2,254 frames, no
errors, at most 68 GUI objects in one film at a time, and every kind of
actor the films use has a way to draw it.

## Findings

1. **Striped shapes failed to draw, and froze the signs.** Roblox refuses a
   colour gradient whose last point isn't at exactly 1.0, and the stripes'
   last point was at 0.999. So the popcorn bucket (The Popcorn Heist, scene
   2) and Ciak Ciak Pellicano's clapperboard beak (all three scenes of Ciak
   Ciak in Space) and a striped shape in Love in Row F's second scene never
   appeared: the
   JACKPOT! scene showed only the burst behind an empty spot
   (`pr28-08-before-fix-heist-bucket-missing.jpg`). The same error inside
   the screens' update loop stopped the loop, so every sign and countdown
   froze until the next Play. Lune can't see this rule of the engine, which
   is why only Studio caught it.

   **Follow-up:** fixed in `5a6cfb7`. The stripes end at exactly 1.0 (a
   unit test checks every stripe count from 0 to 14: starts at 0, ends at
   1, rising, at most 20 points), a film that fails to draw shows the sign's
   title card instead and warns once, and the projector's loop can't stop on an
   error either. Re-checked in run 2: the smoke test above has no errors,
   the striped bucket shows under JACKPOT! (`pr28-16-island-heist-jackpot-bucket.jpg`)
   and the Pellicano snaps CIAK! with its striped beak
   (`pr28-15-island-ciak-close.jpg`).
2. **The beam's far edge missed the picture when the projector stood off
   to one side.** Andres's projector stands about 15 degrees off the
   screen's middle line. The wide beam's far edge was squared to the beam,
   not laid along the picture, so from above one end stopped 5 studs short
   of the screen and the other went 5 studs behind it
   (`pr28-17-before-fix-beam-edge-off-the-screen.jpg`). Run 1 had looked
   from above at an angle and missed it.

   **Follow-up:** fixed in `20c67e0`: the beam's width runs exactly along
   the picture (and, for the tall beam, up it). Re-checked in run 3 by
   measuring where both beams end: each end 0.05 studs off the picture's
   face (the gap on purpose), the wide beam from -20 to +20 studs across
   the middle and the tall beam from -6 to +6 up it, so exactly the
   picture's 40 x 12; from above the edge now lies on the screen
   (`pr28-18-beam-edge-on-the-screen.jpg`).

Notes, not bugs:

1. In `pr28-13-budget-three-screens.jpg` the left screen looks washed out:
   it was caught during a lightning flash in Night of the Sticky Floor
   (scene 1 flashes at 9.0 s of the film, for 0.15 s). Flashes, shakes and
   the film grain only show on moving films, never on a still.
2. Andres's walls are 10 studs tall and his screen's picture starts 2.2
   studs up, so the side walls hide the picture's lower corners from some
   seats (`pr28-15-island-ciak-close.jpg`). That is his layout, not the
   film.
3. Standing in the beam washes the view a little (it is a light cone in
   front of the camera); from the seats it passes over the guests' heads
   (lens 6.9 studs up, the picture's middle 8.2).
4. Andres's save has no projector now (I sold the test one): the starter
   cinema only gives one to new saves, so he would buy one in the Screens
   tab.

## Re-checks

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| R1 | The smoke test: every film, every 0.25 s, moving and still | No errors | Pass (2,254 frames, run 2) |
| R2 | Hold the clock at The Popcorn Heist 23 s and Ciak Ciak in Space 20.2 s | The striped bucket under JACKPOT!, the Pellicano with its striped beak under CIAK! | Pass (`pr28-15`, `pr28-16`) |
| R3 | With the projector off the screen's middle line, measure where the beams end and look from above | Both far edges on the picture's face, as wide and as tall as the picture | Pass (`pr28-18`) |
| R4 | A whole film on Andres's PC and on the phone emulator | Reads well, nothing stutters | Not run (Andres) |

## Score

**7/10.** The screen finally plays something: during every showtime a
projector throws light onto the screen and a short original cartoon plays
(a 3-2-1 leader, the title, three scenes, THE END), at the same moment for
everyone, so a cinema looks like a cinema in any screenshot or clip, at no
measurable cost to the frame rate; held back by simple flat-shape cartoons,
no sound, guests who don't react, and 7 films that repeat.

Expected before the test: 7/10 (docs/12 section 8). It held: the films read
well and cost nothing measurable, and nothing in the test lifted them past
"charming, not impressive".

What would raise it: a projector whirr and a short sting as each film
starts, guests reacting to the big moments (jumping at BOO!, laughing at
SPLASH!), and a phone check: about 8. Real animated shorts in a video frame
[Release] later.
