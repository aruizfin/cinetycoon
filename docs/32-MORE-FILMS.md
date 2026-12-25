# More films

**Status: DECIDED (D-073), 2026-12-25** (Andres's card "Merge each one that
passes" (PRs 74 to 77), 2026-12-25 00:19 UTC, which merges each of those PRs
that passes its Studio test). Built in
[PR #77](https://github.com/aruizfin/cinetycoon/pull/77). Checked offline
(tests, a preview of every frame through the game's own drawing code) and
tested in Studio on 2026-12-25: PASS, 6/10 ([test log](testing/PR-077-more-films.md)).

Claude's round 2 playtest (2026-12-24, "Boring, and when"): "From about
minute 10, the films repeat. There are 7 films and a show every 75 seconds,
so each film comes back every 8:45. By minute 20 you have seen every title
twice." Andres wants the game funny. This adds 7 original cartoon films, each
built on the systems the first 7 use: drawn in code on the screen (D-033),
its own sting and score (D-063) and audience reactions at its big moments
(D-064).

## 1. What the player sees [MVP]

1. **14 films instead of 7.** A screen shows each title once every 17:30
   (14 shows of 75 s) instead of every 8:45. In a player's first 20 minutes a
   screen plays 16 shows: all 14 films, 2 of them twice (before: all 7 twice,
   2 of them three times).
2. **Old and new take turns** (`Config.FILM_TITLES`): every other show is a
   new film, and the 1st and 2nd screens play one of each. Each screen
   starts the loop at its own place (`FilmLoop.offset`, since the round 3
   playtest, 2026-12-25, finding 2): the 2nd screen 7 titles on, so a film
   comes back on the other screen 8 minutes later, not 37 s; with 3 or 4
   screens, at least 4 minutes later. Since D-083
   ([34-FILM-UNLOCKS.md](34-FILM-UNLOCKS.md)) a new cinema starts with 6 of
   the 14 and wins the others from goals; saves from before keep all 14.
3. **Each new film** has its own lettering, a sting over its title card and a
   score under its scenes, and 5 or 6 big moments the audience acts out
   (laughs, gasps, boos, "aww", cheers), with a dozer who wakes at one of
   them (none in the race, two in the slow detective film) and one popcorn
   spill.
4. **The town's billboards:** the island has 12 rooftop billboard spots and
   used 7 of them; all 12 now show a film (the 7 first films and the first 5
   new ones, in `FilmReels` order). Don't Feed the Shark and Granny's Grand
   Prix have no billboard.

No save change, no new remote, nothing new on the server.

## 2. The seven new films

All original: no real films, characters, brands or songs (D-002). Each title
was searched on 2026-12-24 for a film or game of the same name (none found;
Super Usher, A Knight at the Movies and Pop Goes the Dragon were dropped for
clashes). Most jokes are about going to the cinema, so the films sell the
game's own fantasy; two star Ciak Ciak Pellicano, the Legendary (D-024).

| Film | Kind | Lettering | The joke, scene by scene |
| --- | --- | --- | --- |
| Captain Shush | Superhero | Bangers | A phone rings in a dark cinema and its owner answers ("HELLO? I'M AT THE MOVIES!"), the audience goes "SHHHHHH!"; a caped hero flies over the city, overshoots ("OOPS. MISSED IT."), backs up ("BEEP... BEEP... BEEP...") and dives; he lands in the aisle (THUD!), one giant SHHH! and the phone goes dark: "sorry...", "ENJOY THE SHOW." |
| One Adult, Please | Sneaky caper | PermanentMarker | A very tall grown-up in a long coat walks up to the box office: "ONE ADULT, PLEASE."; the usher squints ("HMMM..."), the coat sneezes from its middle (ACHOO!): "...BLESS YOU?"; the coat falls (FLUMP!) on three kids: "THAT'S THREE KIDS' TICKETS.", YAY! |
| Rex Can't Reach | Dinosaur comedy | DenkOne | A T. rex roars at a volcano sunset (ROAR!) and its tummy grumbles; a popcorn bucket on a rock, tiny arms at full stretch ("SO... CLOSE...", NNNGH!), a tear ("sniff..."); a pelican drops the bucket into its mouth (CHOMP!), BURP! |
| The Butter Did It | Detective film | SpecialElite | Rain and a street lamp: "SOMEONE ATE MY POPCORN."; a line-up of suspects (an alien, a cowboy, a ghost, the pelican, which snaps CIAK! at the magnifier): "WHO DID IT?!"; butter drips onto his own coat ("...BUTTER?"): "IT WAS ME.", CASE CLOSED. |
| Rescue Me Later | Fairy tale | Fondamento | A dragon's fire (FWOOSH!) leaves a knight sooty: "...OUCH."; he climbs the ivy up the tower ("HUFF... PUFF...") and shouts "I'M HERE TO RESCUE YOU!"; the princess is watching a film: "NOT NOW! IT'S THE BEST PART!", so he sits down, the dragon peeks in, hearts |
| Don't Feed the Shark | Beach film | LuckiestGuy | A boat, a kid with popcorn: "AHH... PEACE AND QUIET.", a kernel tossed, a fin ("DUN DUN..."); the fin circles ("UH-OH.") and bumps the boat (BONK!); the shark leaps out (SPLASH!) wearing a bib: "CAN I HAVE SOME?", popcorn, hearts, YUM! |
| Granny's Grand Prix | Race | Arcade | READY... GO! Three race cars zoom off and Granny putters behind: "WAIT FOR ME, DEARS!"; a spilled slushie spins the cars out (WHOOPS!) and Granny putters past (TOOT TOOT!); GRANNY WINS!, a firework, "NOW, WHERE'S MY POPCORN?" |

Rough pictures of every scene: `/mnt/project-files/more-films/round1/`
(project files, posted in the thread on 2026-12-24).

## 3. Their big moments (D-064)

Times are seconds into the 40 s film (scenes 6 to 16, 16 to 26, 26 to 36).
Each sits within 0.6 s of something on the picture (`tests/FilmMoments.spec`).

| Film | Dozes at | Moments |
| --- | --- | --- |
| Captain Shush | 14 | 8.2 boo (the phone rings), 12.6 laugh ("HELLO? I'M AT THE MOVIES!"), 21.2 laugh (BEEP... BEEP...), 27.8 gasp + spill (THUD!), 30.8 laugh + wake (the big SHHH!), 33.9 cheer ("ENJOY THE SHOW.") |
| One Adult, Please | 14 | 12.4 laugh ("ONE ADULT, PLEASE."), 21.1 laugh + spill (ACHOO!), 28.1 gasp + wake (FLUMP!), 31.0 laugh ("THAT'S THREE KIDS' TICKETS."), 34.1 cheer (YAY!) |
| Rex Can't Reach | 16 | 11.6 gasp + spill (ROAR!), 14.3 laugh ("grumble..."), 21.6 laugh (NNNGH!), 24.6 aww ("sniff..."), 31.1 cheer + wake (CHOMP!), 34.5 laugh (BURP!) |
| The Butter Did It | 13 (2 guests) | 12.1 boo ("SOMEONE ATE MY POPCORN."), 20.1 gasp + spill ("WHO DID IT?!"), 24.1 laugh (CIAK!), 29.1 gasp + wake ("...BUTTER?"), 31.9 laugh ("IT WAS ME."), 34.7 cheer (CASE CLOSED.) |
| Rescue Me Later | 15 | 10.3 gasp + spill (FWOOSH!), 13.1 laugh ("...OUCH."), 23.3 cheer ("I'M HERE TO RESCUE YOU!"), 29.9 laugh + wake ("NOT NOW!"), 34.1 aww (hearts) |
| Don't Feed the Shark | 9 | 14.5 gasp (the fin), 24.1 laugh + wake (BONK!), 28.1 gasp + spill (SPLASH!), 30.7 laugh ("CAN I HAVE SOME?"), 34.1 aww (hearts) |
| Granny's Grand Prix | nobody dozes | 10.3 cheer (GO!), 13.1 laugh ("WAIT FOR ME, DEARS!"), 20.3 gasp + spill (WHOOPS!), 24.1 laugh (TOOT TOOT!), 31.1 cheer (GRANNY WINS!), 33.9 laugh ("NOW, WHERE'S MY POPCORN?") |

**This widens D-064's "3 or 4 big moments":** the new films have 5 or 6,
because their jokes come faster (a setup and a punchline in most scenes).
D-064's rules all still hold: moments at least 2.5 s apart (an act lasts at
most 2 s plus a 0.25 s start, so every guest is done before the next), one
spill, at most one wake, everything over before THE END. Two crowd sounds
2.6 to 3.1 s apart can overlap by up to a second (a laugh is 3.4 s): a room
laughing into a cheer, to check by ear in Studio. The first 7 films keep
their 3 or 4 (section 7).

## 4. The music (D-063)

Picked by name, library, length and description, not by ear, like the first
7: **Andres keeps or swaps each by ear.** All APM Music (licensed for
Roblox games, 250 tracks a game): 18 tracks before, 32 now.

| Film | Sting (title card) | Score (scenes) |
| --- | --- | --- |
| Captain Shush | [A Superhero Awakens (sting)](https://create.roblox.com/store/asset/1842059855) (7 s) | [A Superhero Awakens (a 60)](https://create.roblox.com/store/asset/1842058024) (1:00) |
| One Adult, Please | [Sneaky Schemes - Tag1](https://create.roblox.com/store/asset/9045118431) (5 s) | [Sneaky Schemes - 60](https://create.roblox.com/store/asset/9045117895) (1:01) |
| Rex Can't Reach | [Funny Bones (Sting)](https://create.roblox.com/store/asset/9048064837) (6 s) | [Jungle Adventure](https://create.roblox.com/store/asset/1835780881) (2:34) |
| The Butter Did It | [Case Cracker - Sting](https://create.roblox.com/store/asset/1842853798) (8 s) | [Detective Noir](https://create.roblox.com/store/asset/1842183430) (1:01) |
| Rescue Me Later | [Medieval (sting b)](https://create.roblox.com/store/asset/9045868459) (8 s) | [Medieval Fantasy Cartoon Action](https://create.roblox.com/store/asset/1836102180) (1:08) |
| Don't Feed the Shark | [Sea Breeze - Sting 1](https://create.roblox.com/store/asset/9038648999) (4 s) | [Sea Breeze - 60](https://create.roblox.com/store/asset/9038648360) (1:00) |
| Granny's Grand Prix | [Move to the Finish Line (sting a)](https://create.roblox.com/store/asset/9043512323) (4 s) | [Move to the Finish Line (a 60)](https://create.roblox.com/store/asset/9043511349) (1:00) |

Every id was checked in the Creator Store's catalog as an APM Music audio
asset. A sting longer than the title card fades out as the score comes in
(`FilmAudio`), as The Last Usher's does.

## 5. Adding a film: the rules

A film is data: no new code unless it needs a new kind of shape.

| Step | Where | Rule (checked by) |
| --- | --- | --- |
| The film | `src/shared/FilmReels.luau` | A title, a lettering (an `Enum.Font` name), paper and ink colours, a tagline (its billboard) and 3 scenes of actors with keyframes (`FilmReel.spec`) |
| Its place in the loop | `Config.FILM_TITLES` | Every film once, one film for each title (`FilmReel.spec`); keep the film kinds mixed, not two of a kind in a row |
| Its moments | `src/shared/FilmMoments.luau` | At least 2, 2.5 s apart, inside the scenes, each within 0.6 s of something on the picture, one spill at most, a wake 2.5 s or more after the doze (`FilmMoments.spec`) |
| Its music | `src/shared/Audio.luau` `films` | An APM sting and a score of 34 s or more, a score no other film uses (`Audio.spec`) |
| The budget | Its scenes | At most **50 shapes a scene**, counting every actor of the scene whenever it shows (`FilmReel.spec`); drawn for real, no kind may make more shapes than it says, and no moment of any film more than 50 (`FilmShapes.spec`, new) |
| A look before Studio | `tools/film-render` | Contact sheets or a video of the real drawing code ([README](../tools/film-render/README.md)) |

New shapes for these films (`FilmPlayer` builders, counted in
`FilmReels.kinds`): hero, coat, trex, dragon, volcano, palm, lamp, tower,
banner, cup, phone, magnifier, shield, shark, puddle and full-picture rain;
person hats (knight, fedora, crown, bun); a bucket's popcorn `count`; the
shark's bib (`color3`).

## 6. Cost (phones)

| | Before | After |
| --- | --- | --- |
| Shapes on a moving picture, busiest moment of any film | 50 (The Popcorn Heist's first scene) | 50 (the same cap; Granny's Grand Prix's first scene) |
| Screens moving, frame rate | The 2 nearest in view, 15 fps | The same |
| Sounds loaded when a player joins | 7 stings | 14 stings (4 to 8 s each); scores still load when they play |
| `FilmReels` module (sent to every player once) | 31 KB | 66 KB |
| Town parts | 7 billboards | 12 billboards (+15 parts and 5 SurfaceGuis with 3 labels each; the 5 roofs under them lose their water tank or fan box) |

A scene is built when it starts and only moved after, so a busier film costs
nothing more per frame than the first 7 did.

## 7. Later

| Idea | Tag | Note |
| --- | --- | --- |
| 1 or 2 more moments for the first 7 films | [MVP] if the playtest asks | They react 3 or 4 times a film, the new ones 5 or 6: if Andres's playtest finds the old ones slow next to the new, add moments to their gags (SQUELCH! and BOO! already have one) |
| Films unlocked as the cinema grows | [Release] | A reward for growing: start with a few, add a film at milestones. Needs a save field and a rule for which film a screen picks |
| Billboards that change with the films | [Release] | 12 spots for 14 films; they could rotate, or show what a nearby cinema is playing |
| Seasonal films (a Halloween or a winter special) | [Post-release] | Live-ops content: a film is data, 150 to 200 lines |
| Real video films | [Release] candidate | Unchanged, docs/12 section 6 |

## 8. Studio test plan (for the test log, D-026)

1. Studio holds main plus this PR (after Andres's yes to use it) on a fresh
   test store, never `PlayerData_v1`.
2. `/showcase` (4 screens): skip through shows (`/skip`) until each new film
   has played on a screen, and watch each whole once from a seat in its room
   and once from the build camera: do the scenes read, is any word cut off or
   hidden behind another shape, do the letterings load (Bangers,
   PermanentMarker, DenkOne, SpecialElite, Fondamento, LuckiestGuy, Arcade)?
3. Audience: at each moment of section 3 most of the room reacts with the
   right act; the dozer nods off and wakes on time; one spill a film.
4. Sound: each new sting and score plays (Output says nothing about a failed
   load); the crowd sounds 2.6 to 3.1 s apart don't turn into noise.
5. The loop: the 1st and 2nd screens play one old and one new film (since
   the round 3 fixes: no film starts on two screens within 4 minutes).
6. The town: 12 billboards, each lettering readable from the plaza.
7. Cost: script time and frame time with the busiest scene (Granny's Grand
   Prix's first, 50 shapes) on the 2 moving screens, against an old film.
8. No error or warning from the game in Output.
9. End on the build Studio held before, on the empty playtest store, unsaved.

## 9. Expected score

**Expected 6/10.** It doubles what a screen can show, so the films stop
repeating at minute 10 and a player sees every title once in their first
17 minutes, and the new films pack more jokes (5 or 6 reactions a film, not
3 or 4) that are about the cinema the player runs. Held at 6 because it is
more of the same kind of thing (flat cut-out cartoons, 40 s each), most
players watch from the tycoon camera rather than a seat, and nobody has
laughed at them yet. What would raise it: Andres laughing in his playtest,
the music picks surviving his listening pass, and films as unlocks [Release].

DECISION (D-073, DECIDED 2026-12-25): The screens play 14 original films:
7 more (Captain Shush, One Adult, Please, Rex Can't Reach, The Butter Did
It, Rescue Me Later, Don't Feed the Shark, Granny's Grand Prix) take turns
with the first 7, so a title comes back every 17:30 instead of 8:45. Each has
its own lettering, an APM sting and score, and 5 or 6 audience moments;
50 shapes a scene as before; no save change.
