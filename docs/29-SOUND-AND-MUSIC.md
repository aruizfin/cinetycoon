# 29. Sound and music (D-063) [MVP]

**Status:** PROPOSED (D-063). Built on branch `claude/project-thread-qebhah`,
Studio test next. No save change (the MUSIC setting needs none, section 6).

The MVP gap list (2026-12-24, item 3) found the game almost silent: six
sounds (a cash register, a cork pop, a brush scrub, the Legendary fanfare,
the Pellicano's honk and clap) and no music. A tycoon that is silent in its
first minute feels unfinished, whatever it shows. This adds music in the
lobby and in every film, the audience's voice, and a sound for everything
the player does.

## 1. The rules for audio (checked 2026-12-24)

| Rule | Source |
| --- | --- |
| The Creator Store has free-to-use audio made by Roblox and its "top audio and music partners", more than 100,000 sound effects and music tracks | [Creator Hub: Audio assets](https://create.roblox.com/docs/audio/assets) |
| APM Music's tracks are "royalty free for use on the Roblox platform", "can only be used on the Roblox platform and may not be downloaded", and a game may use "up to 250 licensed tracks at a time" | [Roblox Help: Licensed Music Availability](https://en.help.roblox.com/hc/articles/360000927163) |
| A trailer or video outside Roblox can't use those tracks: it needs its own music | [DevForum (community answers, 2018)](https://devforum.roblox.com/t/can-i-use-roblox-music-for-trailers/217543) |

What we do with them:

* **Only partner audio.** Every sound is from APM Music (music and stings),
  Pro Sound Effects (sound effects; its assets are by "ProSoundEffects") or
  Roblox's own interface sounds. No audio uploaded by other users: nobody
  licensed it to us.
* **On Roblox only.** Nothing is downloaded. The launch trailer (docs/17)
  needs music of its own.
* **32 APM tracks** (the lobby's 3, the films' 28 and the land fanfare), far under 250.
* **A track can go.** Roblox has taken licensed tracks down before. A sound
  that doesn't load plays nothing and the game goes on (the lobby skips a
  track that hasn't loaded in 15 s), so a takedown costs a swap in
  `shared/Audio`, not a bug.
* **Streamers.** Licensed music can still draw copyright claims on a video
  outside Roblox. MUSIC at 0% stops all music (the sound effects stay).

## 2. What plays, where and when

| Sound | When | Heard | Setting |
| --- | --- | --- | --- |
| Lobby music | Always, one track after another (shuffled, never the same twice in a row, 3 s crossfade) | On your screen, the same everywhere; it sinks away as you near a film that is on (gone where the film is at full volume) and comes back when you walk out or the film ends | MUSIC |
| A film's sting | Over its title card (2.4 s into the film) | From the screen: full within 40 studs, gone at 110 | MUSIC |
| A film's score (bed) | From scene 1 (6 s) to the end (40 s), fading in over 1.2 s and out over the last 2.5 s; it dips to 45% for 1.6 s under each audience moment | From the screen, as the sting | MUSIC |
| The audience | At each FilmMoments moment (D-064): laugh, gasp, boo, aww, cheer; louder for a fuller room (35% with 1 guest, full at 12) | From the screen | SOUNDS |
| A snore, a snort, a spill | A guest dozes (snores until they wake), wakes with a start at a `wake` moment (snort), spills their popcorn | From that guest, within 45 studs | SOUNDS |
| A click | Every candy button, as it squashes | Your screen | SOUNDS |
| A star at the door (D-103) | A star guest waits outside while you are in build mode: the service bell, once | Your screen | SOUNDS |
| Buy, hire | An upgrade you bought lands (a register; a counter bell for someone hired) | Your screen | SOUNDS |
| Build mode | The server says yes: placed, moved, turned, swapped, copied up, a floor laid (a thud, a little higher or lower each time); sold (coins); painted (a spray); UNDO, a starter gift removed, a floor taken up (a swish) | Your screen | SOUNDS |
| Toasts | A success chimes, an error buzzes, land bought or a floor unlocked plays a short fanfare; info, warnings and the goal toast are quiet | Your screen | SOUNDS |
| The red carpet | A crowd cheer as it rolls out (6 s), a camera shutter with each flash (also when Reduced Motion skips the flash's light) | From the carpet: the cheer to 180 studs, a shutter to 90 | SOUNDS |
| A star creature's voice | Its arrival gag (the Pellicano honks in; Stellina's red-carpet pose lands, D-081; the walrus's teeth chatter, D-090) and its served gag (the Pellicano's beak slams; Stellina blows a kiss; the walrus slurps, gulps and freezes, each on its own beat) | From the creature: full within 10 studs (an arrival within 60), gone at 140 | SOUNDS |
| A Rare's or an Epic's voice (D-094) | Its own arrival and served gags: the tarsier's glasses boink, the opossum squeaks and thuds, the fox hums, scribbles, grunts and sniffs, the squirrel's screens flap open and it jumps to a slide whistle, popcorn popping (D-096) | From the creature, quieter than a star (a Rare at 35%, an Epic at 55%, a star at 80%): full within 10 studs, gone at 60 (Rare) or 90 (Epic) | SOUNDS |

**One film at a time.** Only the nearest screen with its film on plays its
music; walking from one room to the next fades one out and the other in
(1.2 s). The audience is heard from every screen in range, like a laugh
through the wall.

**One action, one sound.** A toast's chime keeps quiet for 0.3 s after the
sound of what you did (a hire's bell is the hire's sound, not the bell and
then a chime). The click is not counted, so an error's buzz still comes
after it. Toasts that arrive together make one sound.

**On the show clock.** Films run on the screen's `ShowEpoch` (D-028), so
each client starts the sting and the score at the same second of the film,
and a track that drifts more than 0.4 s from it is moved back. Which film's
music plays is the server's pick for the show (D-083: `ShowFilm0` /
`ShowFilm1`, [34-FILM-UNLOCKS.md](34-FILM-UNLOCKS.md)).

## 3. The picks

Picked by name, library, length and description, not by ear (Claude can't
hear Studio): **Andres keeps or swaps each one by ear.** A swap is one line
in `src/shared/Audio.luau`; `tests/Audio.spec.luau` checks every entry.

### The films

| Film | Sting (title card) | Score (scenes) |
| --- | --- | --- |
| Popcorn Planet 3 (cute sci-fi) | [Small Discoveries (sting b)](https://create.roblox.com/store/asset/9040172806) (4 s) | [Small Discoveries (a 60)](https://create.roblox.com/store/asset/9040172059) (1:00) |
| The Popcorn Heist (sneaky caper) | [Through the Roof (sting)](https://create.roblox.com/store/asset/1840076509) (2 s) | [Through the Roof (b)](https://create.roblox.com/store/asset/1840076212) (2:16) |
| Night of the Sticky Floor (silly horror) | [Pocket Ghost - Sting 1](https://create.roblox.com/store/asset/9042321434) (4 s) | [Pocket Ghost - 60](https://create.roblox.com/store/asset/9042321275) (1:01) |
| The Last Usher (western) | [Western Sting OL 1a](https://create.roblox.com/store/asset/1842188243) (6 s) | [High Noon](https://create.roblox.com/store/asset/1842188354) (51 s) |
| Ciak Ciak in Space (the Pellicano's adventure) | [Victory Fanfare Sting](https://create.roblox.com/store/asset/1836473422) (10 s) | [Into the Blue Sky (b 60)](https://create.roblox.com/store/asset/1842008726) (1:01) |
| Love in Row F (romance) | [Glistening Harp - Sting](https://create.roblox.com/store/asset/125706237686412) (4 s) | [Hollywood Romance](https://create.roblox.com/store/asset/9045322527) (2:15) |
| Revenge of the Nachos (monster film) | [Brute Force Sting 3](https://create.roblox.com/store/asset/1837950656) (6 s) | [Villain's Lair 60A](https://create.roblox.com/store/asset/1835323368) (1:02) |
| The 7 films of D-073 | [32-MORE-FILMS.md](32-MORE-FILMS.md) section 4 | Picked the same way |

A sting and its score come from the same album where the library has one.
Every score is at least 34 s (scene 1 to the end), and no two films share
one.

### The lobby (APM Music)

| # | Track | Length |
| --- | --- | --- |
| 1 | [Popcorn](https://create.roblox.com/store/asset/9044716624) (quirky synth funk pop) | 2:33 |
| 2 | [Riviera Bossa Nova](https://create.roblox.com/store/asset/1842207993) | 2:50 |
| 3 | [Smooth Elevator Operator (a)](https://create.roblox.com/store/asset/1841998269) | 2:28 |

About 7.5 minutes before a track comes round again. More tracks are one
line each (section 8).

### Menus, build mode and the carpet

| Name in `Audio` | Sound | Library | Length | Volume | Plays |
| --- | --- | --- | --- | --- | --- |
| ui.tap | [Roblox GUI - Select](https://create.roblox.com/store/asset/17208396156) | Roblox | 1 s | 0.25 | all |
| ui.buy | [Roblox GUI - Purchase](https://create.roblox.com/store/asset/17208380755) | Roblox | 1 s | 0.5 | all |
| ui.hire | [Desk Bell Counter Service 1 (SFX)](https://create.roblox.com/store/asset/9114058328) | Pro Sound Effects | 5.8 s | 0.45 | 1.6 s |
| ui.land | [Celebrate (Sting)](https://create.roblox.com/store/asset/87339438449663) | APM Music | 3 s | 0.45 | all |
| ui.success | [Roblox GUI - Notification High](https://create.roblox.com/store/asset/17208361335) | Roblox | 2 s | 0.4 | all |
| ui.error | [Roblox GUI - Negative](https://create.roblox.com/store/asset/17208353912) | Roblox | 0.5 s | 0.4 | all |
| ui.place | [Marble Table Hit On Wood Portion Thuddy Hits (SFX)](https://create.roblox.com/store/asset/9125654847) | Pro Sound Effects | 0.7 s | 0.45 | all |
| ui.sell | [Coins Or Keys Jingle 6 (SFX)](https://create.roblox.com/store/asset/9113849492) | Pro Sound Effects | 2 s | 0.4 | 1.2 s |
| ui.paint | [Roblox GUI - Spraypaint](https://create.roblox.com/store/asset/17208402198) | Roblox | 1 s | 0.4 | all |
| ui.undo | [Roblox GUI - Back](https://create.roblox.com/store/asset/17208186900) | Roblox | 1 s | 0.4 | all |
| star.cheer | [Crowd Cheer And Applause 1 (SFX)](https://create.roblox.com/store/asset/9112766176) | Pro Sound Effects | 41.5 s | 0.5 | 6 s |
| star.shutter | [Camera Shutter 1 (SFX)](https://create.roblox.com/store/asset/9113678227) | Pro Sound Effects | 1.3 s | 0.35 | all |
| star.door | [Desk Bell Counter Service 1 (SFX)](https://create.roblox.com/store/asset/9114058328) | Pro Sound Effects | 5.8 s | 0.45 | 1.6 s |

### The audience (Pro Sound Effects)

| Name in `Audio` | Sound | Length | Volume | Plays |
| --- | --- | --- | --- | --- |
| crowd.laugh | [Crowd Laugh Reverberant Interior 1 (SFX)](https://create.roblox.com/store/asset/9114011832) | 3.4 s | 0.5 | all |
| crowd.gasp | [Crowd Reaction 4 (SFX)](https://create.roblox.com/store/asset/9114013354) | 3 s | 0.5 | all |
| crowd.boo | [Crowd Disappointment 3 (SFX)](https://create.roblox.com/store/asset/9114010279) | 5.7 s | 0.45 | 2.2 s |
| crowd.aww | [Crowd Reaction Small Group Say What Sighing (SFX)](https://create.roblox.com/store/asset/9125479599) | 3.3 s | 0.45 | all |
| crowd.cheer | [Crowd Cheer And Applause 1 (SFX)](https://create.roblox.com/store/asset/9112766176) | 41.5 s | 0.45 | 3 s |
| crowd.spill | [Trash Movement 1 (SFX)](https://create.roblox.com/store/asset/9120258592) | 2.3 s | 0.4 | 1.2 s |
| crowd.snore | [Comic Snoring Male Vocals Steady Pace 5 (SFX)](https://create.roblox.com/store/asset/9113862735) | 8.3 s | 0.3 | looped |
| crowd.snort | [Comic Snoring Female Vocals Snorting 2 (SFX)](https://create.roblox.com/store/asset/9113861687) | 0.9 s | 0.45 | all |

The sale sounds stay where they were (`Config.ServiceSounds`), and the
creatures' in their species sheets.

### The creatures (Pro Sound Effects, in their species sheets)

A Mythic plays its creature's sounds (a variant changes only its look).

| Creature | Sheet key | When | Sound | Length |
| --- | --- | --- | --- | --- |
| Ciak Ciak Pellicano | `arrival` | It honks in: "CIAK CIAK!" | [Bike Horn Squeeze 2 (SFX)](https://create.roblox.com/store/asset/9113438365) | 1.3 s |
| Ciak Ciak Pellicano | `snap` | Served: the beak slams shut, "CIAK!" | [Wood Impacts 13 (SFX)](https://create.roblox.com/store/asset/9120916820) | 0.5 s |
| Muah Muah Stellina (D-081) | `arrival` | Her red-carpet pose lands: "MUAH MUAH!" | [Mouth Pop Thudding Airy Lip Smacks 6 (SFX)](https://create.roblox.com/store/asset/9117020115) | 0.6 s |
| Muah Muah Stellina (D-081) | `snap` | Served: she blows you a kiss, "MUAH!" and hearts | [Mouth Pop Thudding Airy Lip Smacks 4 (SFX)](https://create.roblox.com/store/asset/9117020129) | 0.7 s |
| Glu Glu Tricheco (D-090) | `arrival` | It shivers in, teeth chattering: "BRRR!" | [Crab Claw Repetitive Clicks 3 (SFX)](https://create.roblox.com/store/asset/9113957245) (fast comic snaps) | 2.1 s |
| Glu Glu Tricheco (D-090) | a cue, 0 s | Served: both slushies go up its straws | [Comic Slurp 1 (SFX)](https://create.roblox.com/store/asset/9113861348) | 1.4 s, plays 0.8 s |
| Glu Glu Tricheco (D-090) | `snap` | 0.9 s in, "GLU GLU!": the last gulps, the cups crumple | [Drinking Cu Gulping 7 (SFX)](https://create.roblox.com/store/asset/9114172114) (from a soda can) | 1.1 s |
| Glu Glu Tricheco (D-090) | a cue, 1.2 s | BRAIN FREEZE: the ice cap freezes on, crackling until it thaws | [Ice Freeze Large Piece Crackles Liquid Nitrogen 2 (SFX)](https://create.roblox.com/store/asset/9125611312) | 6.3 s, plays 0.9 s |
| Occhio Occhio Tarsio (D-094) | `arrival` | Its big glasses hop on its face | [Comic Tube Bounce 2 (SFX)](https://create.roblox.com/store/asset/9113863528) | 0.6 s |
| Occhio Occhio Tarsio (D-094) | `snap` | Served, "OCCHIO!": the glasses jump out at you on their springs | [Comic Boinks 1 (SFX)](https://create.roblox.com/store/asset/9113854234) (springy) | 1.1 s |
| Bu Bu Opossum (D-094) | `arrival` | It sneaks in with a glance over each shoulder | [Comic Squeak 1 (SFX)](https://create.roblox.com/store/asset/9113863337) (two small squeaks) | 0.6 s |
| Bu Bu Opossum (D-094) | `snap` | Served, "BU!": the fright | [Comic Squeak 2 (SFX)](https://create.roblox.com/store/asset/9113863341) (a squeal) | 1.0 s |
| Bu Bu Opossum (D-094) | a cue, 0.38 s | It plays dead: flat on its back | [Body Fall Thud 1 (SFX)](https://create.roblox.com/store/asset/9113480917) | 0.5 s, from 0.1 s on |
| Mah Mah Volpe (D-094) | `arrival` | The critic studies your lobby: "HMM..." | [Male Reaction 1 (SFX)](https://create.roblox.com/store/asset/9116453396) (one man's breathy "hmm") | 1.5 s |
| Mah Mah Volpe (D-094) | a cue, 0.45 s | ...and writes it down | [Pencil Scribbling 3 (SFX)](https://create.roblox.com/store/asset/9117277763) | 4.2 s, plays 1.4 s |
| Mah Mah Volpe (D-094) | `snap` | Served, "MAH!": the shrug | [Male Reaction 2 (SFX)](https://create.roblox.com/store/asset/9116453449) (the same man, shorter) | 0.9 s, from 0.18 s on |
| Mah Mah Volpe (D-094) | a cue, 0.8 s | Its notepad lands on the floor | [Book Impact 2 (SFX)](https://create.roblox.com/store/asset/9113549210) | 1.7 s, plays 0.4 s |
| Mah Mah Volpe (D-094) | a cue, 1.19 s | The secret sniffle into its hanky | [Sniff Breathe In 7 (SFX)](https://create.roblox.com/store/asset/9119305350) | 1.1 s |
| Hop Hop Scoiattolo (D-096) | `arrival` | It hops in and both cinema screens snap open: "HOP HOP!" | [Ninja Robe Swish Cloth Flaps Various Versions 15 (SFX)](https://create.roblox.com/store/asset/9125715516) | 0.7 s, from 0.14 s on |
| Hop Hop Scoiattolo (D-096) | cues, 0.4 and 0.8 s in at the door, 1.28 s at the counter | It lands on its feet | [Comic Tube Bounce 4 (SFX)](https://create.roblox.com/store/asset/9113863445) | 0.4 s |
| Hop Hop Scoiattolo (D-096) | `snap` | Served, "HOP!": the star jump | [Slide Whistle 1 (SFX)](https://create.roblox.com/store/asset/9119197896) (a classic cartoon riff: from here it slides up) | 1.3 s, from 0.64 s on |
| Hop Hop Scoiattolo (D-096) | a cue, 0.42 s | Popcorn bursts out of both its cheeks | [Popping Corn 4 (SFX)](https://create.roblox.com/store/asset/9117845085) (constant popping, its busiest second) | 18 s, from 6.15 s on, plays 1.2 s |

Stellina's arrival is a kiss, not a camera click: the carpet already
clicks a shutter with every flash. All of them were picked by name, length
and description (nobody here can listen): swap any that sounds wrong in its
sheet's `sounds`. A gag's cues can carry sounds too (D-090), and a cue's
`play` cuts a long one short, fading out over 0.3 s. A recording can also
start part-way in ("from" in the table, `START_AT` in `SoundBank`): past the
silence it begins with (the opossum's thud, the fox's MAH!, the squirrel's
swish), or at the part we want (the squirrel's slide whistle goes down before
it goes up, and its popcorn pops the fastest 6 seconds in). If you swap one of
those five, take its line out of `START_AT`.

## 4. The mix (`Audio.mix`)

| Knob | Value | What it does |
| --- | --- | --- |
| filmNear / filmFar | 40 / 110 studs | A screen's music and audience: full within 40, fading in a straight line to silent at 110 (Roblox's Linear roll-off) |
| lobbyUnder | 0 | The lobby's share where a film is at full volume: none, so two pieces of music never clash |
| lobbyFade | 3 s | A lobby track fading into the next; the lobby sinking and coming back |
| stingFade / bedFade / outFade | 0.8 / 1.2 / 2.5 s | The sting fading out as the score fades in; the score fading out at the end |
| dip / dipSeconds | 45% / 1.6 s | The score under an audience moment (FilmMoments' reactions last about 1.6 s) |
| crowdFull / crowdLeast | 12 guests / 35% | The audience at full volume from 12 guests; one guest is 35% |
| uiGap | 0.3 s | A toast's chime waits this long after the sound of what you did |

Volumes (each sound's `volume`) are the game's mix at the Settings' 100%:
clicks 0.25, music 0.3 (lobby) and 0.4 to 0.5 (films), effects 0.35 to 0.5.

## 5. The audience's hooks (D-064)

The film reactions (docs/30-AUDIENCE-REACTIONS.md section 8,
`AudienceController`) own the moments and the guests; this owns every sound.
`src/shared/FilmMoments.luau` is shared by both. The hooks, all local to
each client:

* the attribute `Audience` on each `CinemaScreen` model: guests watching it
  here, about once a second while its film is on (0 while the doors are
  open, beyond 160 studs, or hidden by OTHER CINEMAS HIDE);
* the tag `Dozing` on a sleeping guest's model, removed when they wake or
  the film ends (it moves to their seated figure on a swap);
* the tag `Spilling` on the spiller's model, for 1.6 s from the spill.

With no `Audience` (or 0) the audience is silent and the score doesn't dip,
so the music works on its own if this lands before the reactions.

## 6. Settings: MUSIC

A new row under SOUNDS (docs/05-UI.md section 8): the same volume bar, 0% to
100% in steps of 10, default 100%, in its own `SoundGroup` (`GameMusic`;
the rest stay in `GameSounds`). The music playing is the sample. At 0% no
music plays at all. `Logic/SettingsRules` gained the `music` rule; the save
keeps the settings it knows by name (save v11), so a save from before it
reads MUSIC at its default and no save version is needed.

## 7. Code map

| Piece | File | Does |
| --- | --- | --- |
| The list | `src/shared/Audio.luau` (new) | Every sound and track by name, library, length, volume and how much of it plays; the mix's numbers. Pure data, frozen |
| The maths | `src/shared/Logic/FilmAudio.luau` (new) | The sting and score's shares at a second of the film, distance, the lobby's share, the audience's loudness, the lobby's shuffle. Pure, unit tested |
| The moments | `src/shared/FilmMoments.luau` (D-064) | Shared with the reactions; byte-identical on both branches |
| Music and audience | `src/client/Controllers/MusicController.luau` (new) | The lobby, the nearest film's music, the audience, snores, snorts and spills; 10 updates a second |
| Playing | `src/client/SoundBank.luau` | Two SoundGroups and their volumes; `playUi` / `playClick` / `playCue` on your screen; `track` for music (a Sound of its own, so tracks don't stay in memory) and loops; fades a sound cut short |
| Menus | `Ui/Kit.luau`, `Ui/UpgradesPanel.luau`, `ToastController.luau` | The click, buy and hire, the toasts' sounds (topic `land`; `showQuiet` for the goal toasts); loads the menu sounds at start |
| Build mode | `BuildFx.luau`, `BuildController.luau` | A sound per yes from the server |
| Land | `src/server/Systems/Land.luau` | The land and floor toasts carry topic `land` |
| The carpet | `StarArrivalController.luau` | The cheer and the shutters |
| A star's photo (D-103) | `RedCarpetController.luau`, `PhotoController.luau`, `PhotoTapController.luau` | The crowd's cheer and gasps, the shutters, a perfect photo's cheer. No new sound: they are the carpet's and the audience's |
| Settings | `Logic/SettingsRules`, `PlayerSettings`, `SettingsController`, `Ui/SettingsPanel` | MUSIC |

**Budget.** At most two film tracks, two lobby tracks (while they
crossfade) and three snores at once, plus short effects. The short sounds
(the stings, the audience, the carpet, the menus) load at start so they play
on time; the long tracks load when asked for and are let go after.

## 8. Later

| Idea | Tag |
| --- | --- |
| A projector whirr near a projector during its film | [Release] |
| More lobby tracks (6 to 8), and a calmer one while building | [Release] |
| Trailers and "please silence your phone" while the doors are open (docs/07 section 8) | [Release] |
| A drum roll before a star's carpet, a goal jingle in place of the ka-ching | [Release] |
| Epidemic Sound or DistroKid tracks (also licensed in the Creator Store) if Andres wants a different style | [Release] |

## 9. Studio test

`tools/sound-check.luau` is the probe for it: run it on the client during
Play (Studio MCP `execute_luau` in the client, or the client's command
bar). `probe()` loads and plays every cue once and reports what loaded, its
length and whether it made a sound; `census()` lists our sounds playing
now and the SoundGroups' volumes; `screens()`, `goNear()`, `log()` and
`dump()` follow one film second by second. Claude can't hear Studio: these
are the engine's numbers, and whether a sound is right is for a person to
hear (step 10). Run `probe()` again after swapping any sound in `Audio`.

1. Join on a fresh test store: the lobby plays; MUSIC appears under SOUNDS.
2. Walk into the auditorium as a film starts: the lobby fades during the
   3-2-1; the sting plays over the title; the score fades in at scene 1;
   the lobby comes back when the film ends or you walk out.
3. Stand between two screens with films on: one film's music at a time.
4. Each film's sting and score load (Studio reports `IsLoaded` and a
   length) and play (`PlaybackLoudness` above 0).
5. With the reactions merged in: the audience at each moment, a snore, a
   snort at a wake, a spill.
6. Buy an upgrade (register), hire (bell, no chime after), place, sell,
   paint, UNDO in build mode; buy land (fanfare); a failed buy (buzz).
7. `/mythic` or a Legendary: the cheer and the shutters at the carpet.
8. MUSIC 0%: all music stops; back to 100%: it starts again. SOUNDS 0%:
   the effects stop, the music stays.
9. Rejoin: MUSIC keeps its value.
10. Andres listens and keeps or swaps each sound (section 3).

**Expected 7/10.** Sound is half of how a game feels, and every action now
answers. It is not higher because the picks are made blind: until Andres
has listened, some will be wrong for the game, and three lobby tracks repeat
in a long session.

DECISION (D-063, PROPOSED 2026-12-24): The game gets lobby music, a sting
and a score for each film from its screen, the audience's sounds at each
film moment, and a sound for every button, purchase, build action, toast
and the red carpet, all from Roblox-licensed partner audio, plus a MUSIC
volume in Settings (0% = no music) with no save change.
