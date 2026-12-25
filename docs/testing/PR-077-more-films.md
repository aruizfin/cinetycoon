# PR #77: Seven more funny films

| | |
| --- | --- |
| PR | [#77](https://github.com/aruizfin/cinetycoon/pull/77) |
| Follows | Claude's round 2 playtest (2026-12-24, "Boring, and when"): 7 films with a show every 75 s come back every 8:45, so by minute 20 a player has seen every title twice. The coordinator's brief, 2026-12-24 23:05 UTC, after Andres asked for every thread to be working |
| Decision | D-073, DECIDED (Andres's card "Merge each one that passes" (PRs 74 to 77), 2026-12-25 00:19 UTC, approves it with D-074 and D-076; [docs/32-MORE-FILMS.md](../32-MORE-FILMS.md)). It widens D-064's "3 or 4 big moments" to 5 or 6 for the new films and D-033's 7 films to 14. No save change, no new remote |
| Code tested | `claude/project-thread-3hgz4i` (main `63403e9` + this PR): `FilmReels`, `FilmMoments`, `Audio`, `Config.FILM_TITLES` (data), `Ui/FilmPlayer` (16 new shapes); new `tests/FilmShapes.spec.luau` and `tools/film-render` |
| Tested | 2026-12-24 and 25, by Claude, offline: Lune with the real drawing code, and pictures of every scene drawn from it. Studio: **pending**, waiting for Studio to be free (Andres may be playing) |
| Result | **PASS** offline. Studio: pending |
| Score | **6/10** (expected, before the Studio test). The films stop repeating at minute 10: a screen goes 17:30 before a title comes back, and every other show is a new film with 5 or 6 jokes the room reacts to, most of them about going to the cinema. Held at 6: more of the same flat cut-out cartoons, mostly seen from the tycoon camera, and nobody has laughed at them yet |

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
| 11 | Studio, fresh test store: each new film plays whole on `/showcase`, read from a seat and from the build camera; the 7 letterings load | PENDING | |
| 12 | Studio: the room reacts on each moment of docs/32 section 3, the dozer wakes, one spill a film | PENDING | |
| 13 | Studio: each new sting and score plays; crowd sounds 2.6 to 3.1 s apart don't turn into noise | PENDING | |
| 14 | Studio: the 4 screens' titles go old, new, old, new | PENDING | |
| 15 | Studio: 12 billboards in town, each readable from the plaza | PENDING | |
| 16 | Studio: script and frame time with Granny's Grand Prix's first scene on 2 moving screens, against an old film | PENDING | |
| 17 | Studio: no error or warning from the game in Output | PENDING | |

## Problems and rough edges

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

**6/10, expected** (to be confirmed or changed by the Studio test). Section 9
of docs/32 has the reasoning; what would raise it: Andres laughing in his
playtest, the music surviving his listening pass, films as unlocks [Release].
