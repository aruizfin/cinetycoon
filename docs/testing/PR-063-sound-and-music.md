# PR #63: Sound and music

| | |
| --- | --- |
| PR | [#63](https://github.com/aruizfin/cinetycoon/pull/63) |
| Follows | Item 3 of the MVP gap list (2026-12-24): the game was silent apart from a few build-mode sounds |
| Decision | D-063 PROPOSED ([docs/29-SOUND-AND-MUSIC.md](../29-SOUND-AND-MUSIC.md)): lobby music, a sting and a score for each film from its screen, the audience's sounds at each film moment, a sound for every button, purchase, build action, toast and the red carpet, all Roblox-licensed partner audio, and a MUSIC volume in Settings (0% = no music). No save change |
| Code tested | This PR's code at `535e160` (feature `52e0e56` with main merged in) on top of what Studio held at the handover: main `105972e` (the playtest build with PR 62, audiences react to films, and PR 64, guest outfits). In Studio: 122 scripts, listing hash 1005902395 on the test store. Copied with the kit at `3c0e81d` (`tools/studio-kit-pr63/`): 14 scripts by exact text edits, 4 whole files (new `Audio`, `FilmAudio`, `MusicController`; `SoundBank` replaced), PR 62's 3 files checked as already there. Probe: `tools/sound-check.luau` |
| Approval | Andres's card "Yes, test it in Studio" (2026-12-24 02:24 UTC), and again "Yes, run it now" (07:21 UTC) when his PC asked for his answer before changing Studio |
| Tested | 2026-12-24 07:31 to 07:47 UTC, by Claude on Andres's PC, solo, two Plays, on the new test store `PlayerData_sound1` (empty before; never `PlayerData_v1`). The place was never saved or published |
| Result | **Pass.** Every step did what the plan says by the engine's own numbers. No fix needed; findings 1 to 4 are notes for Andres's listening pass |
| Score | **7/10**: Every sound did its job in Studio: the lobby music gives way to each film's sting and score, the score dips while the audience laughs or gasps at the screen, a dozer snores and snorts awake, and every button, purchase, build action, land buy, error and the red carpet answers with its own sound, with MUSIC and SOUNDS volumes that hold after a rejoin; held back because all 36 sounds were picked blind and nobody has listened yet, three lobby tracks repeat in a long session, and the carpet's 35 shutter clicks may be busy |
| Expected score | 7/10: sound is half of how a game feels, and every action now answers. Not higher because the picks are made blind: until Andres has listened, some will be wrong for the game, and three lobby tracks repeat in a long session (from the plan, before the test) |

Claude can't hear Studio: every result below is what Roblox reports (the
sound loaded, its length, its PlaybackLoudness, volumes and times). Whether
each sound is right for the game is Andres's call (step 10).

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | Fresh join on `PlayerData_sound1`: the lobby plays; the Settings gear shows SOUNDS, MUSIC ("Lobby and film music"), EFFECTS, OTHER CINEMAS | PASS. One lobby track on the player's own screen at volume 0.30 (loudness 82 to 140), groups GameSounds 1.00 and GameMusic 1.00. The Settings panel shows the four rows (picture: Settings panel) |
| 2 | A film from its first second, 20 studs from its screen: the lobby fades out; the sting plays from the screen at 2.4 s; the score comes in from 6 s and fades over its last 2.5 s; the lobby comes back after the film | PASS on Night of the Sticky Floor, screen 1. The lobby went 0.30 at 0.12 s, 0.05 at 2.49 s, 0 at 3.02 s (it keeps playing silently under the film). The sting started at 2.49 s at the screen (0.50). The score came in at 6.16 s (0.04), reached 0.40 at 7.44 s, and faded from 0.37 at 37.69 s to 0.05 at 39.75 s; the sting faded from 0.43 to 0.09 between 6.16 and 6.67 s as it came in. The lobby was back at 0.30 after the film (picture: film on screen) |
| 3 | Between two screens with films on: one film's music at a time | Not run: a new save has one screen. The code picks the nearest film (`FilmAudio.presence`, Lune tests) |
| 4 | `probe()`: every sound loads, has about the length `Audio` says, and plays | PASS with notes. 36 distinct sounds (37 cues: the cheer serves the carpet and the crowd): all loaded, all louder than 0. 35 ok, 1 to look at (finding 1); five short ones a little shorter than written (finding 2). crowd.snore, boo and gasp start soft (loudest 3 in the first 0.8 s; the gasp reached 27 and the snore 7 in the film) |
| 5 | With an audience: a crowd sound from the screen at each moment, the score dipping to 45% for 1.6 s; a snore at a dozing guest, a snort at a wake, a rustle at a spill | PASS. `/guests 10` alone left the Audience at 0 on a new save (nobody sold them tickets); after `/staff 1` it went 5, 6, 7, 10. Moments 9.0 gasp, 21.0 laugh, 30.8 gasp + spill + wake, 34.6 laugh: each played its crowd sound at screen 1 (0.32, 0.38, 0.44, 0.44, louder as the room filled) and the score dipped from 0.40 to 0.18 for about 1.6 s. crowd.snore played at the Dozing guest from about 20 s; at 30.9 s crowd.spill played at the Spilling guest and crowd.snort as the dozer woke |
| 6 | Through the real UI: buy an upgrade, hire, place, sell, paint, UNDO, buy land, a failed buy; every button clicks | PASS. Popcorn upgrade: ui.tap then ui.buy. Hiring a Cashier (after `/staff 0`): ui.tap, ui.hire, toast "Cashier hired!", no ui.success. Seat placed: ui.place; sold: ui.sell; wall painted: ui.paint; UNDO: ui.undo with "Paint taken back!". Land (1, 2) by its remote: ui.land with "Land bought!", no ui.success. `/setcash 0` then an upgrade: ui.error with "You need $60 more for that.", no ui.buy. Every button clicked ui.tap |
| 7 | `/mythic`: the cheer as the red carpet rolls out, a shutter with each flash | PASS. star.cheer at the carpet, then star.shutter about every 0.4 s for 14 s (35 clicks; finding 3) |
| 8 | MUSIC 0%: all music stops; 100%: it starts again. SOUNDS 0%: effects stop, music plays on | PASS. Music 0: GameMusic 0.00, no music track left. Music 10: a lobby track again within 5 s (lobby 2, 0.25). Sounds 0: GameSounds 0.00 while the music played on |
| 9 | Rejoin: MUSIC keeps its value | PASS. Music 5, Stop, Play: GameMusic 0.50 after the rejoin (then set back to 10) |
| 10 | Andres listens: keep or swap each sound (docs/29 section 3) | Andres's |

Phone in hand and 2 players are Andres's too (a phone's speaker for the mix;
another player hears your film only near your screen).

## Findings

1. **The Last Usher's sting is 11.3 s long; `Audio` says 6.** Harmless in
   play: the sting fades out as the score comes in at 6 s (seen above). Fix
   the length when Andres listens, or swap it for a shorter western sting.
2. **Five short sounds are shorter than `Audio`'s rounded lengths:**
   ui.success 1.5 s (2), ui.tap 0.5 (1), ui.undo 0.5 (1), ui.sell 1.2 (2),
   crowd.snort 0.6 (0.9). Nothing waits on these lengths; correct them with
   the next change to `Audio`.
3. **The red carpet's shutter clicks 35 times in 14 s** (one per flash, as
   designed). It may be busy to the ear: if so, one line plays it on every
   other flash. Andres's call.
4. **The client's Output couldn't be read from the test session**: Studio's
   log history for the client came back empty, so "no errors" rests on an
   error and warning listener added on the client for steps 8 and 9 (it
   caught nothing), the server's lines (only its start lines) and every step
   working. Andres:
   glance at the Output window during the playtest.

## End state

Studio holds main `105972e` + this PR (the code at `535e160`) on the empty
store `PlayerData_playtest3` (checked: no saves), 122 scripts, listing hash
3420322172, Edit mode, unsaved, the kit's backups removed. This is the build
for Andres's playtest. The test save stays in `PlayerData_sound1`.

Pictures (Settings panel, film on screen) are on Andres's PC in
`cinematycoondev\sound-kit\screens\`, not in the repo (names kept out).
