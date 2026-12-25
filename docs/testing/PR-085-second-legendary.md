# PR #85: Muah Muah Stellina, a second Legendary, and Diamond Stellina

| | |
| --- | --- |
| PR | [#85](https://github.com/aruizfin/cinetycoon/pull/85) |
| Follows | Claude's round 3 playtest (2026-12-25, finding 5: both early stars were the same Pellicano). Started by the coordinator after Andres's "put everything to work" (2026-12-25 07:32 UTC); his card "Merge what passes" (07:33 UTC) covers the merge after green CI and a passed Studio test, not the model import |
| Code | `claude/project-thread-32pbeu`: `Creatures/MuahMuahStellina` (new), `Creatures/DiamondStellina` (new), `Logic/SpeciesPick` (new), `Logic/CreatureSpec`, `Logic/CreaturePose`, `Logic/GuestQueue`, `Logic/Rarity`, `Creatures/init`, `Creatures/CiakCiakPellicano` (its gags as data), `Systems/BoxOffice`, `Systems/GuestNpcs`, `Systems/DevCommands`, `CreatureController` |
| Decision | D-081 (PROPOSED); D-087 (PROPOSED), her v02 model, whose files and `Shades` pivot came in on 2026-12-25 08:50 UTC. No save change. Vision 0.64 |
| Tested | Lune: 2026-12-25 by Claude (locally; CI on the PR). Studio: next, when it is handed over |
| Result | Lune **PASS**. Studio: to do |
| Score | After the Studio test (expected 6) |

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
| 20 | Whole suite and checks | PASS | 1,641 passed, 0 failed (main `974c531`: 1,571); StyLua, Selene (stand-in std), luau-lsp strict on both solvers clean. Re-run after the v02 fit (Shades pivot, peek constants) |
| 21 | The renderer's 8 rig checks for both sheets, and the pictures | PASS | `tools/creature-render/export.luau`; [her moments](../creatures/img/roster/MuahMuahStellina_MOMENTS.jpg), [sheet](../creatures/img/roster/MuahMuahStellina.jpg), [Diamond](../creatures/img/roster/DiamondStellina.jpg), [lineup](../creatures/img/roster/LINEUP.jpg) |

## Studio test (plan)

On the build the coordinator hands over, with PR 85 copied in and checked
against GitHub, on a fresh test store (`PlayerData_stellina1`), never
`PlayerData_v1`. Ends with Studio as it was handed over, on the empty
`PlayerData_playtest3`, unsaved.

| # | Check |
| --- | --- |
| S1 | Build: the handed-over script count plus 3 (`MuahMuahStellina`, `DiamondStellina`, `SpeciesPick`), every changed script byte-equal to the PR; no error at Play |
| S2 | New save, staff hired: the first star (ticket 30 to 60) is the Pellicano, the real mesh, with its honk, CIAK CIAK! and the red carpet as before |
| S3 | `/luck minutes 15`: the next guest is the second star, and it is Stellina; the banner says "Muah Muah Stellina is arriving!" |
| S4 | Her arrival: the red carpet; the pose lands with "MUAH MUAH!" over her head (sky blue) and the lip smack; the shades slide down and the open eye and the wink show; they slide back up |
| S5 | She queues, is served: the glove to her lips, "MUAH!" in pink from her lips, hearts float out toward the camera, the second lip smack; the popcorn is in her right glove |
| S6 | She sits on the cushion (belly on the seat, not in it, not floating), watches, stands up and leaves; heels never in the floor while posing |
| S7 | `/mythic diamond`: Diamond Stellina, ice-blue glass with glowing sparkles, the rainbow MYTHIC tag, the gold carpet, "MUAH MUAH!" in gold; her kiss when served |
| S8 | `/legendary pellicano`, `/mythic golden`: the Pellicano and the Golden Pellicano exactly as before (mesh, gold wash, CIAK!) |
| S9 | `/legendary` five times: they take turns, never the same one twice in a row; `/legendary bob` warns and picks one |
| S10 | EFFECTS LOW: no hearts, the word still pops |
| S11 | The preview: `require(game.ReplicatedStorage.Shared.Creatures).preview("MuahMuahStellina")` |
| S12 | Cost: her build time and parts against the Pellicano's stand-in; four Stellinas in view |

## Problems and rough edges

- She is the blocky stand-in beside the real Pellicano mesh until her model is
  imported (the import uploads, so it waits for Andres's yes).
- Her sounds were picked by name and length; nobody has heard them yet.
- A Mythic second star (about 1 save in 20) can be the Golden Pellicano right
  after the Pellicano: each rarity keeps its own list, and a gold, x50
  jackpot is a moment of its own.

## Score

After the Studio test.
