# Projector and films

**Status: DECIDED (D-033), 2026-12-06** (Andres, decision card). Built in
[PR #28](https://github.com/aruizfin/cinetycoon/pull/28). Studio test passed
after two fixes, score **7/10** ([test log](testing/PR-028-projector-films.md)).

Andres, after playing on 2026-12-05: "there is not a projector, the movie
doesn't show anything, just what movie title is showing". Today the screen
lights up with a title card while a film is on (D-028, rule 8) and nothing
moves. This plan makes a showtime look like a film is playing: a projector
throws a beam of light onto the screen and a short cartoon plays on it.

## 1. What the player sees [MVP]

1. **Doors open** (35 s): the screen counts down NEXT SHOW with the film's
   title, as today. The projector at the back stands dark.
2. **0:00**: the projector's lens lights up, its two reels spin and a cone of
   light reaches the screen. The film plays: a 3-2-1 leader, the title card
   in the film's own lettering, three short cartoon scenes, THE END.
3. Under the picture a dark strip keeps the sign's facts: NOW SHOWING and the
   title, the seats to clean, and the time left.
4. **The film ends**: the beam goes out and the audience walks out together
   (D-028 does not change).

Everyone watching a screen sees the same moment of the same film: it runs on
the show clock every client already has (ShowEpoch, the server's time).
Which film each show plays is the server's pick since D-083 (a new cinema
owns 6 films at first and wins the rest: [34-FILM-UNLOCKS.md](34-FILM-UNLOCKS.md)),
set on the screen a few seconds before its doors open.

## 2. The films [MVP]

Seven films at first, one for each fictional title the shows already use
(D-002); seven more since D-073 ([32-MORE-FILMS.md](32-MORE-FILMS.md)), so
14 take turns and a title comes back every 17:30.
Each is drawn in code from flat shapes, in the style of a paper cut-out
cartoon: no footage, no uploads, no real films or characters. A film is
40 s (`FILM_SECONDS`): leader 2.4 s, title 3.6 s, three scenes of 10 s,
THE END 4 s. If `FILM_SECONDS` changes, the scenes stretch.

| Film | Kind | Lettering | Scenes |
| --- | --- | --- | --- |
| Popcorn Planet 3 | Space adventure | Michroma | A rocket crosses a starry sky past a popcorn-yellow planet; it lands and the ground pops ("POP!"); an alien pops up and says hello |
| The Popcorn Heist | Caper | Bangers | A getaway car creeps through the city at night; the vault door spins open on a golden bucket ("JACKPOT!"); a chase down the road with a police car, popcorn flying out |
| Night of the Sticky Floor | Horror comedy | Creepster | Bats over a haunted cinema, lightning; an usher's shoes stick to the floor ("SQUELCH!"); a ghost rises ("BOO!") and the usher runs |
| The Last Usher | Western | Antique | A tumbleweed rolls past cacti at sunset; the usher walks in with a torch; a showdown: "TICKET, PLEASE." |
| Ciak Ciak in Space | Space comedy | FredokaOne | Ciak Ciak Pellicano floats past Earth in a helmet; it snaps at a comet ("CIAK!"); it lands on the moon and plants a popcorn flag |
| Love in Row F | Romance | Kalam | Two people meet on a pier at sunset, hearts float up; two heads lean together in row F; fireworks over the sea |
| Revenge of the Nachos | Monster movie | LuckiestGuy | A giant nacho rises over the city; it stomps across, cheese dripping, people running; a jet drops salsa ("SPLASH!"), the nacho shrinks: "TO BE CONTINUED?" |

Ciak Ciak in Space stars our own Legendary (D-024), so the game advertises
its rarest guest on every screen.

## 3. The projector [MVP]

| | |
| --- | --- |
| Id, name, tab | `projector`, Projector, Screens |
| Price | $150 (a first guess, like the decor prices; tune in playtests) |
| Footprint | 2 x 2 cells (4 x 4 studs), 11 studs tall: a stand, a housing, a lens at the front, two reels on top |
| Limit | Up to 4 a cinema (one per screen) |
| Paint | The stand and the housing take paint (D-030); the lens and reels stay |
| Starter cinema | One facing the screen. Until D-056 it stood in the lobby in line with the screen (cells 31, 10), which put its stand across the picture in the spawn view (playtest finding 4); new saves have it beside the seats (cells 40, 17), where from the spawn it stands beside the picture and still lights it ([25-STARTER-CINEMA.md](25-STARTER-CINEMA.md)). Saves from before D-033 have none: buy one in the Screens tab |
| What it aims at | The nearest screen in front of it (within 60 degrees of where it faces, with its picture towards the projector), up to 140 studs away. Turn it like a seat. With floors (D-037): a screen on its own floor first, else one on a floor below (a booth over a balcony), never one above or down in the basement |

**Looks only.** A screen plays its film with or without a projector; the
projector adds the beam, the lit lens and the spinning reels. Making the
film need a projector would stop every cinema without one (Andres's save has
none) and add a way to break your income for no gain. A reason to own one
can come with Atmosphere [Release] (D-030).

**This changes D-030.** D-030 (DECIDED) fixed the MVP catalog at 33 items;
the projector is the 34th, and the starter cinema (D-022: 12 seats, 2
counters, a screen) gains it. Nothing else in D-030 or D-022 changes.

**Save v5.** D-030's rule: a new item id bumps the save version (a no-op
migration), so a server that does not know the projector refuses the save
instead of dropping it.

## 4. Performance budget [MVP]

Another thread is fixing lag, so the films have a hard budget:

| Rule | Why |
| --- | --- |
| Nothing new on the server and no remotes: each client draws from the show clock it already has | Server and network cost stay zero |
| A film moves on at most **2 screens** per player: the nearest ones in view with their picture towards the camera, within 220 studs (`FILM_ANIMATED_SCREENS`, `FILM_DRAW_DISTANCE`) | 6 plots x 4 screens could otherwise be 24 films at once |
| Other screens in range show a still of the current scene, redrawn only when the scene changes; farther screens show today's title card | Most of the time only 1 or 2 films are moving |
| **15 frames a second** (`FILM_FPS`): a flip-book look, half the updates of 30 | Cheap and it reads as "old film" |
| At most 50 shapes in a scene (a unit test checks every scene) | Keeps each picture cheap to draw on phones |
| The beam is 2 `Beam` objects per projector: no lights, no particles. Projectors light up only within 220 studs and turn their reels only within 120 (`PROJECTOR_SPIN_DISTANCE`) | Beams cost the GPU almost nothing |
| MicroProfiler labels `FilmPlayer` and `Projector` | The lag thread can see the cost |

## 5. How it is built

| Piece | Where | What it does |
| --- | --- | --- |
| Film timing and maths | New `src/shared/Logic/FilmReel.luau` (pure, unit tested) | Which part of a film is on at a time (leader, title, scene N, end), keyframe positions, the flicker, and which screen a projector aims at |
| The films | New `src/shared/FilmReels.luau` (plain data, unit tested) | Each film's lettering, colours and scenes: shapes with keyframes |
| The shape budget, drawn for real | `tests/FilmShapes.spec.luau` (D-073) | Runs the real FilmPlayer in Lune: no kind makes more shapes than it says, no film more than 50 at any second |
| A look before Studio | `tools/film-render` (D-073) | Contact sheets or a video of any film from the real drawing code ([README](../tools/film-render/README.md)) |
| Drawing a film | New `src/client/Ui/FilmPlayer.luau` | Builds a scene's shapes in a frame and moves them; flicker, grain and scratches over it |
| The screen | `src/client/Controllers/ShowController.luau` | During a film: the film over the picture and the strip under it, within the budget above. Doors open: the sign as today |
| The projector's light | New `src/client/Controllers/ProjectorController.luau` | Aims each projector, turns the beam, lens and reels on during its screen's film, with the same flicker |
| The item | `BuildCatalog`, `BuildItems`, `Theme.ItemIcons`, `ProfileSchema` | The catalog entry, the starter cinema's projector, the grey model (tagged `CinemaProjector`), its card emoji, save v5 |
| Knobs | `Config` | `FILM_FPS = 15`, `FILM_ANIMATED_SCREENS = 2`, `FILM_DRAW_DISTANCE = 220`, `PROJECTOR_THROW = 140` (studs), `PROJECTOR_SPIN_DISTANCE = 120` |

## 6. Later

| Idea | Tag | Note |
| --- | --- | --- |
| A music sting as each film starts, and a score under it | [MVP] | **Built** (D-063, [29-SOUND-AND-MUSIC.md](29-SOUND-AND-MUSIC.md)): each film's sting over the title card and its bed under the scenes, from the screen, on the show clock. Andres keeps or swaps each by ear |
| A projector whirr near the projector | [Release] | Andres picks it by ear (studio-testing rule) |
| Trailers and "please silence your phone" while the doors are open | [Release] | Already in docs/07-SHOWTIMES.md section 8 |
| Guests react to the film: jump at "BOO!", laugh at "SPLASH!" | [MVP] since D-064 | Built: [docs/30-AUDIENCE-REACTIONS.md](30-AUDIENCE-REACTIONS.md), client only, no guest animations needed |
| Projection booth wall (a wall piece with a window and a projector behind it) | [Release] | Fits players who wall in their auditoriums |
| Dust drifting in the beam | [Release] | Particles cost; only if the lag budget allows |
| More films, unlocked as the cinema grows | [Release] | 14 films since D-073 ([32-MORE-FILMS.md](32-MORE-FILMS.md), [MVP]); unlocking them as the cinema grows stays [Release]. A film is 150 to 200 lines of data |
| Card picture for the projector | [Release] | Same as every card: one Studio screenshot, uploaded with Andres's account |
| **Real video films** (Roblox `VideoFrame`) | [Release] candidate | Original shorts the team animates in Blender. Roblox's rules today ([video frames docs](https://create.roblox.com/docs/ui/video-frames)): only a 13+ ID-verified account can upload, **2,000 Robux per video**, up to 5 minutes, and **only 2 videos can play at once** on a player's device, so the other screens would still need the drawn films. The newer VideoPlayer API that shows one video on many surfaces was still a Studio beta in October 2025 ([announcement](https://devforum.roblox.com/t/studio-beta-advanced-video-api-synchronize-video-control-3d-audio-and-more/3972775)). Decide after a playtest says films matter |
| Premieres and special screenings | [Post-release] | Already in the Vision |

## 7. Studio test steps (for the PR's test log, D-026)

1. A new save (a test account, never `/resetdata` on Andres's save): the
   starter cinema has a projector in the lobby, facing the screen. On an
   older save, buy one in the Screens tab ($150).
2. Doors open: the screen shows NEXT SHOW as before; the projector is dark.
3. `/skip 35` (or wait): at 0:00 the beam lights up from the lens to the
   picture, the reels spin, and the film plays: 3-2-1, title, three scenes,
   THE END. The strip shows NOW SHOWING, the title, the time left.
4. Watch two whole films (different titles): do the scenes read from the
   back row and from the build camera? Is anything ugly or confusing?
5. Leave trash on seats during a film: the strip shows "N SEATS TO CLEAN".
6. Build mode: buy a projector ($150), place it facing a 2nd screen: its
   beam goes to that screen during that screen's film. Turn it away: no beam.
7. Paint the projector: the housing and stand change, the lens and reels
   don't. Sell it: half back.
8. Budget: with 2+ screens in view, only the nearest 2 move; turn the camera
   away from a screen and back. FPS in Studio before and after (Shift+F5).
9. Phone emulator: the strip is readable, the beam does not hide the
   picture. 2 players: each sees the same film at the same moment.

## 8. Expected score

**Expected 7/10.** A cinema whose screen plays nothing is the most visible
hole in the fantasy, and Andres spotted it first. Moving films and a
projector beam make every showtime look like a cinema in a screenshot or a
clip, which is how Roblox games spread. It stays a 7 and not more because
the films are drawn from simple shapes (charming, not impressive), they are
silent, and guests do not react to them. What would raise it: sound
(projector whirr, a sting per film), guests reacting to big moments, and,
later, real animated shorts in a video frame.

DECISION (D-033, DECIDED 2026-12-06): During each film the screen plays a short
original cartoon drawn in code (7 films, one per title) with the sign's facts
in a strip under it, and a new Projector item ($150, Screens tab, up to 4,
one in the starter cinema) throws a light beam onto the screen it faces.
Looks only: films play with or without a projector. Save v5.
