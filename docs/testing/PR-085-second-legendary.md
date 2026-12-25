# PR #85: Muah Muah Stellina, a second Legendary, and Diamond Stellina

| | |
| --- | --- |
| PR | [#85](https://github.com/aruizfin/cinetycoon/pull/85) |
| Follows | Claude's round 3 playtest (2026-12-25, finding 5: both early stars were the same Pellicano). Started by the coordinator after Andres's "put everything to work" (2026-12-25 07:32 UTC); his card "Merge what passes" (07:33 UTC) covers the merge after green CI and a passed Studio test, not the model import |
| Code | `claude/project-thread-32pbeu`: `Creatures/MuahMuahStellina` (new), `Creatures/DiamondStellina` (new), `Logic/SpeciesPick` (new), `Logic/CreatureSpec`, `Logic/CreaturePose`, `Logic/GuestQueue`, `Logic/Rarity`, `Creatures/init`, `Creatures/CiakCiakPellicano` (its gags as data), `Systems/BoxOffice`, `Systems/GuestNpcs`, `Systems/DevCommands`, `CreatureController` |
| Decision | D-081 (PROPOSED); D-087 (PROPOSED), her v02 model, whose files and `Shades` pivot came in on 2026-12-25 08:50 UTC. No save change. Vision 0.71 (main's 0.70 plus 0.01, taken when main came in) |
| Tested | Lune: 2026-12-25 by Claude (locally; CI on the PR). Studio: 2026-12-25 09:10 to 09:33 UTC by Claude, in Andres's Studio over MCP, on main `c6f0588`'s code (132 scripts) plus PR 85 (135 scripts, listing `4053351808`), on the fresh test store `PlayerData_stellina1` |
| Result | Lune **PASS**. Studio **PASS**, 12 of 12 checks (S1 to S12), no fixes needed; four rough edges below |
| Score | **6/10** |

## Checks in Lune

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Stellina's sheet passes every rule; a Legendary; on the floor; 7.90 tall (6.5 to 8.5); 69 parts (at most 80) | PASS | `tests/Stellina.spec.luau` |
| 2 | She sits on the cushion at her own seat height (belly 1.90 = cushion 1.90), and GuestNpcs seats creatures at the model's `SitHeight` | PASS | same |
| 3 | Every hinge sits where its two parts meet, with the parts' rotations counted | PASS | same |
| 4 | Exactly the v02 model's bones (D-060, D-087): the eight, `Mouth` at 0, 5.03, -0.72 and `Shades` at 0, 5.78, -0.862, both under `Head`; the mesh gets 11 bones (Root + 10), as `Stellina_specs_v02.json` lists | PASS | same |
| 5 | The heart shades hang on `Shades`, her eyes on `Head`, her upper lip on `Mouth`; the popcorn glove moves with her right arm; the signed photo with her left | PASS | same |
| 6 | The wink is hidden behind the shades at rest and shows once they slide down in the StarPose | PASS | same: every eye part is under the frames' top at rest; at the wink the frames' top is below the open eye and the wink |
| 7 | Gags: she arrives in a StarPose ("MUAH MUAH!") and is served a Kiss ("MUAH!", hearts, from her lips); the Pellicano's honk and CIAK! with chalk are unchanged | PASS | same |
| 8 | Diamond Stellina: a Mythic, Stellina's exact rig, points, seat, sounds and gags; body ice-blue Glass, freckles Neon; shades, lips, boa, gloves, heels and pearls unchanged; no gold; recolours only colours Stellina has; no mesh until her texture uploads | PASS | same |
| 9 | `validate` rejects a gag with an unknown action, point, burst or colour, and wants a gag's point on the game-ready mesh too | PASS | same |
| 10 | A variant with no mesh look of its own shows its recoloured stand-in, not the base's mesh (the Golden Pellicano keeps its gold wash over the mesh) | PASS | same |
| 11 | Species pick: nothing for people; the only species when there is one; a save's first star is the headliner whatever the dice; then the unmet one; never twice in a row (50 picks); each rarity apart; a dev command's pick is remembered; a die that rolls 1 stays in the list | PASS | `tests/SpeciesPick.spec.luau` |
| 12 | With the real luck rules (`Config`), 300 new saves: the first star is always the Pellicano (or the Golden one), the second never the plain Pellicano again after it, and Stellina in 286 of 300; players coming back past ticket 2,000 meet either first (of 300 simulated: the Pellicano 148, Stellina 129, a Mythic 23; the test asks more than 50 of each in 200) | PASS | same |
| 13 | Poses: `Shades` joint; actions = the sheet's gag actions; Kiss and StarPose curves start and end at rest, stay in 0 to 1 and move without jumps; the Kiss's moment comes as the glove leaves the lips; the shades stay up for the landing and are back up before the pose lets go | PASS | `tests/CreaturePose.spec.luau` |
| 14 | Her wide-set heels stay on or above the floor through both poses (lowest corner of every leg part, through the leg and hip joints): 0.00. Before the fix (legs tilting with the hips) they went 0.05 and 0.11 studs into the floor | PASS | same |
| 15 | The Pellicano's Snap and Honk move nothing new; no pose changes the base pose; no NaN | PASS | same |
| 15b | The peek is the one tested on the v02 model: at its fullest `CFrame.new(0, -0.3, -0.15) * CFrame.Angles(math.rad(-20), 0, 0)`; slide, push and tilt move as one; the slide stays between 0.3 and 0.35 (0.4 touches her lip) | PASS | `tests/CreaturePose.spec.luau` |
| 16 | A guest keeps the species rolled with its rarity through the ticket and the snack order; a person has none; a dev command's guest can bring a named creature | PASS | `tests/GuestQueue.spec.luau` |
| 17 | `/legendary stellina`, `/mythic 2 diamond`, `/legendary  pell 3` and `/legendary` reach `BoxOffice.addGuestsForTesting` with the right count, rarity and name | PASS | `tests/DevCommands.spec.luau` |
| 18 | Her two sounds are asset ids, her own (not the Pellicano's, not the carpet's shutter), and every creature sound is in docs/29 | PASS | `tests/Sounds.spec.luau`, `tests/Stellina.spec.luau` |
| 19 | Creatures lists Stellina after the Pellicano for Legendary and Diamond Stellina after the Golden Pellicano for Mythic, built from her sheet | PASS | `tests/Stellina.spec.luau`, `tests/CreatureSpec.spec.luau` |
| 20 | Whole suite and checks | PASS | 1,642 passed, 0 failed with main `c6f0588` merged in (main alone: 1,572); StyLua, Selene (stand-in std), luau-lsp strict on both solvers clean. Re-run after the v02 fit (Shades pivot, peek constants) and after each merge of main |
| 21 | The renderer's 8 rig checks for both sheets, and the pictures | PASS | `tools/creature-render/export.luau`; [her moments](../creatures/img/roster/MuahMuahStellina_MOMENTS.jpg), [sheet](../creatures/img/roster/MuahMuahStellina.jpg), [Diamond](../creatures/img/roster/DiamondStellina.jpg), [lineup](../creatures/img/roster/LINEUP.jpg) |

## Studio test

On the build the coordinator hands over, with PR 85 copied in and checked
against GitHub, on a fresh test store (`PlayerData_stellina1`), never
`PlayerData_v1`. Ends with Studio as it was handed over, on the empty
`PlayerData_playtest3`, unsaved.

| # | Check |
| --- | --- |
| S1 | Build: the handed-over script count plus 3 (`MuahMuahStellina`, `DiamondStellina`, `SpeciesPick`), every changed script byte-equal to the PR; no error at Play |
| S2 | New save, staff hired: the first star (ticket 30 to 60) is the Pellicano, the real mesh, with its honk, CIAK CIAK! and the red carpet as before |
| S3 | `/luck minutes 15`: the next guest is the second star, and it is Stellina; the banner says "Muah Muah Stellina is arriving!" |
| S4 | Her arrival: the red carpet; the pose lands with "MUAH MUAH!" over her head (in the projector's warm white, like the Pellicano's CIAK CIAK!) and the lip smack; the shades slide down and the open eye and the wink show; they slide back up |
| S5 | She queues, is served: the glove to her lips, "MUAH!" in pink from her lips, hearts float out toward the camera, the second lip smack; the popcorn is in her right glove |
| S6 | She sits on the cushion (belly on the seat, not in it, not floating), watches, stands up and leaves; heels never in the floor while posing |
| S7 | `/mythic diamond`: Diamond Stellina, ice-blue glass with glowing sparkles, the rainbow MYTHIC tag, the gold carpet, "MUAH MUAH!" in gold; her kiss when served |
| S8 | `/legendary pellicano`, `/mythic golden`: the Pellicano and the Golden Pellicano exactly as before (mesh, gold wash, CIAK!) |
| S9 | `/legendary` five times: they take turns, never the same one twice in a row; `/legendary bob` warns and picks one |
| S10 | EFFECTS LOW: no hearts, the word still pops |
| S11 | The preview: `require(game.ReplicatedStorage.Shared.Creatures).preview("MuahMuahStellina")` |
| S12 | Cost: her build time and parts against the Pellicano's stand-in; four Stellinas in view |

### Results

Studio held main `c6f0588`'s code byte for byte (132 scripts, listing
`2339707607`); the kit put PR 85's 13 scripts in from exact-text hunks on
Studio's own text, each checked against the PR's length and hash, and the
listing said `135/4053351808 (= main + PR 85)`. `PlayerData_stellina1` was
empty before Play. Dev commands were typed through the chat channel; words
and hearts are `AlwaysOnTop` billboards, which screen captures leave out, so
my client turned that off for the pictures (a test-only change on my screen).
Sounds can't be heard over the remote tools: a logger on my client recorded
each Sound as it was made, its id and when it started.

| # | Result | What I saw |
| --- | --- | --- |
| S1 | PASS | 135 scripts, every one of the 13 equal to the PR; Output clean all session (no error, no `[Creatures]` warning, no "sheet has problems"; the one error line was my own test script's). Server: `speciesList("Legendary")` = Pellicano, Stellina; Mythic = Golden Pellicano, Diamond Stellina |
| S2 | PASS | `/staff 1`, `/luck tickets 60`: the next guest was the first star, the real Pellicano mesh (Guest12); `/luck` then said "1 star(s) this session ... second star due at ticket 283 or in 14.1 min". Its arrival came before my watcher was running, so its look and sounds were checked in S8 |
| S3 | PASS | `/luck minutes 15`: 4.2 s later the next guest was Stellina; banner "LEGENDARY GUEST! Muah Muah Stellina is arriving! It pays x15." over the sky-blue light pillar, her pose already up at 0.73 s |
| S4 | PASS | The pose lands at 0.3 s: her lip smack (`9117020115`) and "MUAH MUAH!" over her head in `FFF4D6`, the projector's warm white, the colour the Pellicano's "CIAK CIAK!" has always had (the plan said sky blue: the plan was wrong, the comments too, fixed in the next PR). At 1.17 s the heart shades are down her nose, her left eye open with its lash, her right eye a winking "^", her head tipped; back up by 1.85 s (close-up taken on a copy of her built on my client with `Creatures.build`, the same controller animating it) |
| S5 | PASS | Served (a real `Kiss:2` from the server, then one replayed on my client): at 0.50 s her second lip smack (`9117020129`) and "MUAH!" in `FF4F7B` from her lips, then 5 hearts 0.06 s apart (0.53 to 0.77 s) in the three heart pinks; popcorn in her right glove, the signed photo in her left |
| S6 | PASS | Sat at 616.7 s, stood at 671.5 s, gone 1.6 s later. Seated, her root was 1.20 above the cushion top (Y 2.90 vs 1.70, her `SitHeight`) and her body's lowest corner 0.05 below it: on the cushion, not in it, not floating. Heels never went into the floor in any pose I saw |
| S7 | PASS | `/mythic diamond`: "MYTHIC GUEST! Diamond Stellina is arriving! It pays x50.", the gold searchlights, "MUAH MUAH!" in gold (`FFC828`), the rainbow outline; served: her kiss and 5 hearts. Her body is ice-blue Glass (`BDEBFF`), but in the Mythic spotlight and glow it reads glowing white; pale ice-blue only out of it (rough edge 2) |
| S8 | PASS | `/legendary pellicano`: the real mesh, honk pose, its honk (`9113438365`) and "CIAK CIAK!" in `FFF4D6` at once, as before; `/mythic golden`: gold wash, "CIAK CIAK!" in gold. Served, both: "CIAK!" in chalk white and the snap sound at 0.37 s, as before |
| S9 | PASS | `/legendary` five times: Stellina, Pellicano, Stellina, Pellicano, Stellina (the last before them was the named Pellicano); `/legendary bob`: one line, `[BoxOffice] no Legendary creature called "bob": picking one`, and a Pellicano came |
| S10 | PASS | EFFECTS LOW: three served kisses with "MUAH!" and the sound and no hearts at all; the Pellicano's "CIAK!" still pops. Back to FULL (`Setting_effects=full`) |
| S11 | PASS | `preview("MuahMuahStellina")`: arrival word and smack at 0.32 s, kisses with hearts at 8.0 and 9.7 s, sat on the test seat, stood, left; nothing left in Workspace. `preview("DiamondStellina")` the same |
| S12 | PASS | Build, best of 5: Stellina 1.30 ms and 70 parts, Diamond 1.07 ms and 70, the Pellicano's mesh 0.57 ms and 14. `/legendary 4 stellina`, all four on screen, shown vs hidden on my client: +85,000 triangles (about 21,000 each: her pearls, boa and freckles are balls) and +11 to 17 draw calls; render time moved within its own noise (13.1 to 17.2 ms either way) |
| S15 | PASS | After Stop: `PlayerData_stellina1` has 1 key, save v17 (no save change), lock none |

Pictures (on the project drive, `second-legendary/screens/pr85-studio/`, not
in the repo): her arrival with the banner, close in the line, served with
"MUAH!" and hearts, seated, the peek and wink, the arrival word in the
pillar, Diamond's arrival and her served hearts, both Pellicanos unchanged,
and both previews on the test seat.

## Problems and rough edges

1. She is still the blocky stand-in beside the real Pellicano mesh. Her v02
   model's import is approved (Andres, 2026-12-25 08:56 UTC) and comes next,
   with its own Studio check.
2. Diamond Stellina reads glowing white, not ice-blue, in the Mythic
   spotlight and glow. Her v02 Diamond texture, imported with the model,
   replaces this look.
3. A stand-in Stellina costs about 21,000 triangles (balls are dense), five
   times the Pellicano's mesh. Fine for one or two at a time; the v02 mesh
   (4,666 triangles) fixes it.
4. "MUAH!" pops at her lips, so for its first moment it covers her face
   before it rises. Small; the Pellicano's word sits out on its beak tip.
   [Release] idea: a little more lift for words that start on a face.
5. Her sounds play at the right moments with the right ids, but nobody has
   heard them yet (Andres, when he plays).
6. A Mythic second star (about 1 save in 20) can be the Golden Pellicano right
   after the Pellicano: each rarity keeps its own list, and a gold, x50
   jackpot is a moment of its own.

## Score

**6/10.** The minute-20 star is now a surprise: in Studio the first star was
the Pellicano and the second Stellina, with a banner that names her, a pose,
a peek over her shades with a wink, and a kiss with hearts when served, while
the Pellicano plays exactly as before. Held at 6 because she is the blocky
stand-in beside a real mesh Pellicano, Diamond reads white in her own
spotlight, and nobody has heard her sounds.
**What would raise it:** her v02 model and Diamond texture in the game (next,
approved), Andres hearing her two sounds: about 7.
