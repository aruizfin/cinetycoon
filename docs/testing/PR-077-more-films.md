# PR #77: Seven more funny films

| | |
| --- | --- |
| PR | [#77](https://github.com/aruizfin/cinetycoon/pull/77) |
| Follows | Claude's round 2 playtest (2026-12-24, "Boring, and when"): 7 films with a show every 75 s come back every 8:45, so by minute 20 a player has seen every title twice. The coordinator's brief, 2026-12-24 23:05 UTC, after Andres asked for every thread to be working |
| Decision | D-073, DECIDED (Andres's card "Merge each one that passes" (PRs 74 to 77), 2026-12-25 00:19 UTC, approves it with D-074 and D-076; [docs/32-MORE-FILMS.md](../32-MORE-FILMS.md)). It widens D-064's "3 or 4 big moments" to 5 or 6 for the new films and D-033's 7 films to 14. No save change, no new remote |
| Code tested | `claude/project-thread-3hgz4i`, offline on main `63403e9` + this PR, in Studio on main `befb0c2` (PRs 75 and 76 in) + this PR: `FilmReels`, `FilmMoments`, `Audio`, `Config.FILM_TITLES` (data), `Ui/FilmPlayer` (16 new shapes); new `tests/FilmShapes.spec.luau` and `tools/film-render` |
| Tested | 2026-12-24 and 25, by Claude, offline: Lune with the real drawing code, and pictures of every scene drawn from it. Studio: 2026-12-25 01:04 to 01:40 UTC, Andres's Studio over MCP, handed over by the coordinator: main `befb0c2` byte for byte (128 scripts, listing hash 1676083551), PR 77's 5 scripts copied in byte for byte (listing 1846105218) on a fresh test store `PlayerData_films1`; `/showcase` (4 screens) and `/staff 10` |
| Result | **PASS**, offline and in Studio. Left in Studio as the coordinator asked: main `befb0c2` + PR 77 on the empty `PlayerData_playtest3` (0 keys), 128 scripts, listing hash 2857057876, Edit mode, unsaved |
| Score | **6/10** (after the Studio test, as expected). The films stop repeating at minute 10: a screen goes 17:30 before a title comes back, and every other show is a new film with 5 or 6 jokes the room reacts to, most of them about going to the cinema. Held at 6: more of the same flat cut-out cartoons, mostly seen from the tycoon camera, and nobody has laughed at them yet |

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Whole suite | PASS | 1,471 passed, 0 failed (main 1,468; +3 in `FilmShapes.spec`). `Compile.spec` (Studio's 200-locals limit) passes: `FilmReels` 50 top-level locals, `FilmPlayer` 30 |
| 2 | StyLua, Selene, types | PASS | `stylua --check src tests` clean; Selene 0 errors, 0 warnings (local stand-in std; CI runs the real one); luau-lsp `--!strict` analyze of `src` clean on the old and the new solver |
| 3 | Every title has one film, real lettering, colours, a tagline (`FilmReel.spec`) | PASS | 14 titles, 14 films |
| 4 | Every scene within 50 shapes, counting every actor of the scene (`FilmReel.spec`) | PASS | Fullest: Granny's Grand Prix's first scene, exactly 50 |
| 5 | Drawn for real, every kind and every variant (hats, mirrored, the bucket's count, the shark's bib) makes no more shapes than its budget says (`FilmShapes.spec`, new) | PASS | The test fails when it should: with the hero's budget set 1 lower it reported the hero's 9 shapes; set back. A first run flagged false overruns because test films shared a title and the player kept the old scene: each test film now has its own title |
| 6 | Every film played second by second from 0 to 40 s holds 50 shapes or fewer on its picture (`FilmShapes.spec`) | PASS | Busiest moment, sampled 5 times a second: the first 7 films 21 to 50 (The Popcorn Heist 50); the new 7: Shush 47, Adult 47, Rex 48, Butter 44, Rescue 49, Shark 35, Granny 50 |
| 7 | Moments: in the scenes, 2.5 s apart, each within 0.6 s of something on the picture, one spill, the wake after the doze, all over before THE END (`FilmMoments.spec`) | PASS | 39 new moments |
| 8 | Music: an APM sting and a score for every film, scores 34 s or more and all different, 32 APM tracks of 250 (`Audio.spec`) | PASS | Each of the 14 new ids looked up in the Creator Store's catalog: APM Music audio, length as listed in `Audio` |
| 9 | Pictures: every film drawn through the real `FilmPlayer` at its title card, 4 times a scene and every moment (`tools/film-render`) | PASS after 10 fixes | Round 1 sheets: `/mnt/project-files/more-films/round1/`. Fixed after the first look: a lamp's light that read as a grey slab, bubbles over the CINEMA signs, the pelican cut off at the top, a bubble over SUSPECTS, a cross on the shield (now a chevron), a weak "...OUCH." (the knight is now sooty), the boat's kid hidden by the sea, hills that didn't show, a puddle that looked like a log (now a blue slushie), a firework over a caption |
| 10 | The town: 12 billboard spots on the island, all filled now (was 7) | PASS | Lune probe of `IslandLayout.townSpots` with the game's defaults: 12 spots, 48 town lots; the billboard code takes films in `FilmReels` order |
| 11 | Studio, fresh test store: each new film plays whole on `/showcase`, read from a seat and from the build camera; the 7 letterings load | PASS, with a gap | Every new film played whole 2 or 3 times with 12 to 24 guests in. A client probe switched a screen's title on this client only, keeping the server's show clock and seated guests (the film, its music and the reactions all follow the title). Watched from behind the seats; frames seen in Studio (Captain Shush's THUD!, Rescue Me Later's princess on her couch, the NOW SHOWING strip) match the offline pictures. Not checked one by one in Studio: each film's title-card lettering, and the build camera view |
| 12 | Studio: the room reacts on each moment of docs/32 section 3, the dozer wakes, one spill a film | PASS | All 39 moments got words over heads on the right screen within 2.6 s (3 to 6 words each, the right act: BOO! on boos, AWW on awws, MY HEART! on the fin), 265 words logged. Dozers nodded off at each film's dozeAt (Butter's two together) and woke on the wake moment; Granny's Grand Prix has none, as written. A spill on cue in 6 films; One Adult, Please's spill wasn't seen (in its one close run no guest holding popcorn was in view, which a spill needs). Words show only for heads within 80 studs that are on screen, by design (AudienceController): the first runs, with the camera across the room, showed only the wake words, so each film was watched again with the camera behind its audience |
| 13 | Studio: each new sting and score plays; crowd sounds 2.6 to 3.1 s apart don't turn into noise | PASS, not by ear | All 14 new ids load in Studio, lengths as in `Audio` (Rex's score 153.6 s, the rest 4 to 68 s). Heard in the game on cue from the nearest screen: stings over title cards, each score from film second 6.0 at volume 0.40, ducking under the crowd sound at each moment. Nobody listened: the laptop had no one at it, so whether the picks fit, and the crowd sounds' spacing, is Andres's listening pass |
| 14 | Studio: the 4 screens' titles go old, new, old, new | PASS | Right after `/showcase`: Popcorn Planet 3, Captain Shush, The Popcorn Heist, Rex Can't Reach; each screen's next show moved one title on (the next screen's film) |
| 15 | Studio: 12 billboards in town, each readable from the plaza | PASS, count and titles | Server Output: `[Greybox] built the island in 0.09 s: 1466 parts` (1,454 with PR 76's 7 billboards, so +12; budget 1,500; sent to the town thread). Probe: 12 billboards, the first 12 films in FilmReels order, each in its film's lettering. Not looked at from the plaza in this test |
| 16 | Studio: script and frame time with Granny's Grand Prix's first scene on 2 moving screens, against an old film | PASS | ScriptProfiler on the client, 6 s each, 2 of the 4 screens moving, the same camera: the four busiest new films (Granny, Rescue, Rex, Shush) against four old ones (Heist, Sticky Floor, Ciak, Planet 3). FilmPlayer 0.05 ms a frame both ways (0.028 + 0.018 + 0.004 against 0.025 + 0.012 + 0.007); 59 and 60 fps, 16.9 and 16.7 ms frames; 51 to 70 objects on a moving picture against 52 to 76 for the old films. Blender was rendering on the same laptop |
| 17 | Studio: no error or warning from the game in Output | PASS | Server and client: none from the game. The client's list held only the MCP tool's camera notice and 14 failed loads from the probe's own first music check, which wrote `rbxassetid://` twice (fixed and run again: all load) |

## Problems and rough edges

- Studio: One Adult, Please's popcorn spill and each film's title-card
  lettering weren't seen in Studio (row 11 and 12). The spill is the same
  code that spilled on cue in the other 6 films; the lettering is in the
  offline pictures and on the 12 billboards.
- The pictures are a preview, not Roblox: text sizes, strokes and the
  Arcade and Antique letterings are close, not exact (Press Start 2P and
  Balthazar stand in). Studio decides whether a word fits.
- The music was picked by name and length, not by ear. Andres keeps or swaps
  each (docs/32 section 4).
- The first 7 films react 3 or 4 times, the new ones 5 or 6. If the old ones
  feel slow next to the new in Andres's playtest, they get a moment or two
  more (docs/32 section 7).
- Don't Feed the Shark and Granny's Grand Prix get no billboard: the island
  has 12 spots.

## Score

**6/10**, as expected, after the Studio test: the 7 films play whole on a
busy 4-screen cinema, the room reacts on all 39 moments, and they cost what
the old films cost. Held at 6 for the reasons in docs/32 section 9: flat
cut-out cartoons like the first 7, mostly seen from the tycoon camera, music
picked by name, and nobody has laughed at them yet. What would raise it:
Andres laughing in his playtest, the music surviving his listening pass,
films as unlocks [Release].
