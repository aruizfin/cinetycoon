# PR #51: Settings gear: SOUNDS, EFFECTS and OTHER CINEMAS, saved in your profile

| | |
| --- | --- |
| PR | [#51](https://github.com/aruizfin/cinetycoon/pull/51) |
| Code tested | `claude/project-thread-1cubxq` @ `96c1e96`, which is main `fe9407d` (PR 50, the building pass) plus the PR. Before the test Studio held main `fe9407d` exactly (98 of 98 scripts, checked by length and checksum). The PR's 18 scripts were patched in, 12 changed and 6 new, in 3 batches; each patch checks the script before and after it changes it. The listing then matched `96c1e96`, 104 scripts. For the test only, `PlayerData` saved to a new store, `PlayerData_settingstest1`, so the first Play made a brand-new save (v11) |
| Follow-up | `c1b0dcb` fixes the finding: the choice you haven't picked is plain purple with white letters, not white with dark ones. It was patched into Studio between the two Plays of S6 (checked before and after), so the reload re-checked it: R1 passes (below) |
| Decision | D-048, Settings as built (save v11 adds `settings`): PROPOSED until Andres plays it |
| Tested | 2026-12-08, about 23:39 to 23:56 UTC. Claude played solo in Studio on a test save, approved by Andres's card "Yes, test it now" (his own save was never loaded). Listening to the volume, a real phone and 2 players are Andres's |
| Result | **Pass, with 1 finding, fixed in `c1b0dcb` and re-checked (R1 passes)**. All 9 planned steps did what they should: the volume bar dragged and tapped to the right level and the server took it at a safe pace, LOW turned off every sparkle and burst, HIDE took another cinema's guests off the screen (tags, lights, outline and sale effects too) and brought them back, the settings came back after a rejoin, and the server refused every bad value. Then the panel's first picture showed LOW and HIDE as dark blots (finding 1). Output showed no errors |
| Score | **6/10**: The settings players look for first now work and stick: a volume bar you tap or drag (with a ka-ching at the new volume), EFFECTS LOW that turns off every sparkle and coin burst, and OTHER CINEMAS HIDE that takes other players' guests off your screen with their tags, lights and sale effects while your own cinema stays whole; all three come back after a rejoin, and the server refused 13 bad values and slowed a spam of 40. Held back because settings don't make a game popular on their own and nobody has measured LOW and HIDE on a weak phone yet |
| Score before the re-check | 5/10: the choices you hadn't picked (LOW, HIDE at first) were dark blots, so a player couldn't read the very options the panel is for (fixed in `c1b0dcb`) |
| Expected score | 6/10: players expect a volume control, and LOW plus HIDE are the cheapest big wins on the weak phones most players use (6 cinemas of guests at about 5,000 triangles each); settings don't make a game popular on their own (from the PR, before the test) |

How it was checked:

- **Code and save.** I listed every script (98, all equal to main
  `fe9407d`) and patched in the 18 scripts, then pointed `PlayerData` at
  the new test store. A fresh store is a brand-new save, so the panel
  started from the defaults (100%, FULL, SHOW).
- **Helpers on the client** (kit `st-client.luau`): the `Setting_*`
  attributes the server mirrors onto you; the gear's and panel's size and
  place, whether each title and hint fits, each button's size and colour;
  points on the volume bar; the `GameSounds` group and the sound templates
  in it; a watcher that counts, for N seconds, what the effects make
  (`FxKernel` bursts, "+$" texts, sounds and their group, new particle
  emitters and whether they stay on); every particle emitter in the world,
  on or off; your plot's guests (shown, hidden, fading in or out, bubbles
  hidden from you, lights, sparkles and outlines); what a star arrival
  builds; the panel at phone size; bad and spammed requests. **On the
  server** (`st-server.luau`): every `RequestSetting` with its time, every
  change the server made, and a star arrival fired at your door.
- **Another cinema, solo.** Studio's solo Play has no other owner, so for
  HIDE I set your plot's `OwnerUserId` to another id on this client only:
  to the screen, your cinema became someone else's. A star arrival goes by
  the owner in its message, so I fired one from the server for "another
  cinema" too.
- **Sales.** `/staff 3` and `/menu 2` on the test save, so the cashier and
  snack worker sold while I watched; the camera stayed 24 studs from the
  snack bar (sale effects show within reach of the camera only).
- **Clicks** with Studio's mouse input at each button's centre; the drag as
  a mouse button held down and moved along the bar. **Phone size**: the
  panel resized on the client to 531 x 279 px (an iPhone SE held sideways
  under a 58 px top bar), as in PR 41's test.

## Steps

| # | Step | Result |
| --- | --- | --- |
| S1 | **The gear on a PC** (1530 x 607 px window), open and close | **Pass, with finding 1.** The gear: 50 x 50 px at the right end of the top bar, 483 px clear of the cash pill. A click opened SETTINGS (784 x 453 px) and turned the gear gold: 3 rows, 84 px tall, every title and hint fits, every button 56 px tall, FULL and SHOW gold, the volume at 100%. The gear again closed it (gear purple again), it opened once more, and the X closed it. But LOW and HIDE read as dark blots (finding 1, picture `pr51-S1-panel-open.png`) |
| S2 | **SOUNDS**: drag the knob from 100% to 30%, wait 4 s, tap the far left, tap the far right | **Pass.** One `GameSounds` group at 1.00 with all 6 sound templates in it. The drag (about 0.7 s) left the bar at 30%, the attribute at 3 and the group at 0.30, and played one ka-ching on release. The server got 6 requests over 1.5 s, 9, 8, 6, 5, 4 then 3, 0.30 to 0.33 s apart (the client sends at most one every 0.3 s), ending on 3. 4 s later it was still 30%. The far left gave 0% (volume 0.00, fill hidden), the far right 100% (1.00). Every sale sound made in S3 (12 of 12) played through `GameSounds` |
| S3 | **EFFECTS LOW**, with sales going: 20 s on FULL, then LOW and 20 s more, a star arrival at your door, then FULL | **Pass.** FULL: 40 popcorn kernels (4 snack sales of 10), 9 "+$" texts, 3 cleaning sparkles, 5 of 5 particle emitters on. LOW: 0 of 4 emitters on at once; in 20 s 0 kernels, 9 "+$" texts and no sparkle made at all; in 15 s more a hot dog and a popcorn still flew to their guest, with no burst. A Mythic arrival at your door built its carpet, flash and 4 searchlights, and no confetti. FULL again: 5 of 5 emitters on |
| S4 | **OTHER CINEMAS HIDE**: your own cinema, then the same cinema as "another cinema", 20 s of sales, a star arrival there, SHOW, HIDE again and the owner back | **Pass.** HIDE with your own cinema: all its guests drawn (16, and 1 fading in on the street). As another cinema: 17 of 17 hidden at once, none fading. In 20 s there: 0 "+$" texts, 0 kernels and 0 sounds, and the 3 guests who walked in meanwhile were hidden from the start (20 of 20). The one rarity tag over a guest was hidden from you, and the guests' 2 lights and 1 sparkle emitter were off. A rare creature's outline, which draws on top of everything, drew nothing where it sat behind the projector (picture `pr51-S4-hide-other-cinema.png`). Its star arrival: the 4 searchlights, no carpet, flash or light. SHOW: 18 of 18 drawn, the tag, both lights and the sparkles back. HIDE again, then the owner back to you: 20 of 20 drawn at once. The staff stayed drawn throughout, as designed |
| S5 | **Build mode**: rail BUILD, then DONE | **Pass.** The gear hid in build mode and came back after DONE |
| S6 | **Saved**: 30%, LOW and HIDE, Stop, Play again on the same test store | **Pass.** The moment the client started: sounds 3, effects low, other cinemas hide, the group at 0.30 and 0 of 5 emitters on. The panel showed 30% with LOW and HIDE gold (picture `pr51-S6-reload-R1-fixed-buttons.png`). Back to 100%, FULL and SHOW: 1.00 and 5 of 5 emitters on |
| S7 | **Bad requests**: 13 bad values, then 40 requests in about 1 s | **Pass.** The server got all 13 (11, -1, 2.5, NaN, infinity, the text "5", "ultra", true, "HIDE", a "money" key, an "__index" key, a number for a key, and nothing at all) and changed nothing; no error in the output. The 40 requests (4 and 6 by turns, in 1.28 s): the server's value changed 4 times, 0.22 to 0.63 s apart (it takes one change per setting every 0.2 s), and ended on the last value sent, 4; the panel showed 40% and the group 0.40 |
| S8 | **Phone size**: the open panel at 531 x 279 px | **Pass.** Rows 52 px, buttons 93 x 44 px, the volume bar's hit area 44 px tall, every title and hint fits, and the 172 px list sits in a 189 px body with no scrolling (picture `pr51-S8-phone-size-panel.png`) |
| S9 | **`/resetdata`** (test store only) with 40%, LOW and HIDE set | **Pass.** Sounds 10, effects full, other cinemas show; the group at 1.00, 4 of 4 emitters on, the panel at 100% with FULL and SHOW gold, cash 0 |
| - | **A real phone, listening, 2 players** | Not run: the gear and a drag by thumb on Andres's phone, how 30% and 0% sound, and HIDE with a real second player. Claude can't hear Studio, and extra test windows can't be driven remotely |

Afterwards I put back main's 12 changed scripts, removed the 6 new ones and
pointed `PlayerData` back at "PlayerData_v1". Listing every script showed
all 98 equal to main `fe9407d`, byte for byte, with nothing in
ServerStorage, and Studio was left in Edit mode with Play not pressed. The
test save stays in `PlayerData_settingstest1`; nothing reads that store.
The pictures are in the project files (`menus/settings/screens/`), not in
the repo.

## Findings

1. **The choices you hadn't picked were dark blots.** An unpicked choice
   used Theme's "light" button style: a white face with plum letters. But
   every candy button's label also gets a plum outline (`Kit.outline`), so
   plum letters inside a plum outline ran together: "LOW" was barely
   readable and "HIDE" not at all. They are the very options the panel
   exists for, and players pick by reading them. Only the Settings panel
   used "light" for a button with words (paint swatches have no words).
   Follow-up: fixed in `c1b0dcb`. The unpicked choice uses "plain", white
   letters on purple like an unpicked tab elsewhere in the game, and the
   picked one stays gold. Re-checked: R1 passes.

## Notes

1. **A hidden creature's outline draws nothing.** The guest fade's comment
   says a rarity outline (`Highlight`) draws only on parts you can see; this
   test confirmed it for HIDE: the creature behind the projector, outline
   set to draw on top of everything, showed nothing.
2. **The frame-rate gain is not measured here.** Studio on a PC can't stand
   in for a weak phone: this test checks what is and isn't drawn, not how
   much faster it runs. That needs Andres's phone next to busy cinemas.
3. **The ka-ching plays at 0% too**, silently. Harmless.
4. **A star visit started on LOW keeps no confetti** if you switch to FULL
   halfway: confetti is one burst on arrival. As designed.

## Re-checks

Played in the same session, on the same test store, between the two Plays
of S6.

| # | Check | Result |
| --- | --- | --- |
| R1 | **`c1b0dcb`, finding 1**: patch `Ui/SettingsPanel` in Edit (`9517\|3970992834` to `9665\|1004092344`, checked before and after), Play, open the panel | **Pass.** FULL and SHOW (not picked) are plain purple with white letters, LOW and HIDE (picked) gold, every label readable, at PC size and at phone size (S8) |
