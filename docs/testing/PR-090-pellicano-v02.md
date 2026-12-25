# PR #90: the friendlier Pellicano (v02, big round eyes)

| | |
| --- | --- |
| PR | [#90](https://github.com/aruizfin/cinetycoon/pull/90) |
| Follows | Andres liked the new Pellicano but not its icy eyes (2026-12-25 05:10 UTC). Of five eye options he took Claude's pick, B (card "Yes, use your picks", 08:55 UTC, which also approves the upload). His card "Yes, merge all that pass" (08:55 UTC) covers the merge after green CI and a passed Studio test on a test save |
| Code | `claude/project-thread-zkdveo`: `Creatures/CiakCiakPellicano` (both models, one setting), `Logic/CreatureSpec` (a model's version and fallback), `Creatures/init` (loads v02, then v01, then the blocky stand-in) |
| Decision | D-088. No save change. Vision 0.75 |
| Tested | 2026-12-25 by Claude. Lune: locally, and CI on the PR. Studio: Andres's laptop over the Studio tools, 14:46 to 15:07 UTC, one run, store `PlayerData_creatures1` (empty before) |
| Result | Lune **PASS**. Studio **PASS**, 8 of 8, with no code change after it |
| Score | **6/10** |

## Checks in Lune

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The sheet shows v02 with v01 behind it; v01 keeps its import test's mesh and texture; v02 has the ids its own import uploaded | PASS | `tests/CreatureSpec.spec.luau` |
| 2 | v02's box is its FBX's (3.830 x 8.408 x 8.430 studs, middle 0, 4.204, -1.455): narrower than v01, a longer tail fan, the beak tip where it was, the belly where it was, so its seat height (1.85), its effect points and its poses are unchanged | PASS | same |
| 3 | The Golden Pellicano is gold on every model of the chain, on the same meshes and bones | PASS | same |
| 4 | `validate` checks every model of the chain: a broken fallback, one that misses a point, the same mesh twice; a loop of fallbacks ends after three models | PASS | same |
| 5 | Clients fetch the shown model's texture only, once, at join | PASS | same |
| 6 | Whole suite and checks | PASS | 1,814 passed, 0 failed with main `3fcdb4e` in (main alone: 1,807); StyLua, Selene (stand-in std) and luau-lsp clean |

## Studio test

Studio held main `3fcdb4e` byte for byte (141 scripts, listing `307252869`),
handed over by PR 92's thread. A kit put in the nine scripts that this PR and
PR 93 (the walrus) change, from exact text: both change the same loading code
and main gets both, so one build tested both (142 scripts, listing `329152354`,
the scripts of `94cf4a9`). Fresh test store `PlayerData_creatures1`, never
`PlayerData_v1`.

| # | Check | Result | What I saw |
| --- | --- | --- | --- |
| P1 | A build of each | PASS | The Pellicano and the Golden one are both `Mesh`, version v02: 11 bones, 14 parts with only the body in view, 3.830 x 8.408 x 8.430, seat height 1.850. A build takes 0.33 ms |
| P2 | The plaza statue, and the textures | PASS | The statue is v02, three times as big (11.49 x 25.22 x 25.29). Every texture's fetch ended in Success |
| P3 | It walks in and stands in line | PASS | "CIAK CIAK!", honk and sparkles; big, friendly eyes, easy to read in the line; no grey or blank body |
| P4 | Its bones | PASS | Hips, head and beak on the sheet's joints, the body's middle 0, 4.204, -1.455, so v01's poses move it as they should |
| P5 | Served by hand at the snack counter | PASS | The beak slams shut with the clap and "CIAK!" at 0.37 s; its popcorn is in its wing at 0.62 s; the guest behind it steps up at 0.65 s; it walks off at 0.93 s. The same as v01 in PR 92's test |
| P6 | Seated | PASS | Its root is 1.85 over the cushion, its seat height, so the belly rests on the cushion |
| P7 | The Golden Pellicano | PASS | "Golden Pellicano is arriving! It pays x50."; v02 in Foil under the gold wash; its eyes and slate stay readable |
| P8 | A model that can't load | PASS | Tried on copies of the sheet, on the server. v02 broken: v01 stood there after 18.2 s, with v01's own size and seat height. v02 and v01 broken: the blocky one after 36.5 s. `MODEL = "v01"`: v01 at once, no warning. The Output names each step ("... mesh v02 failed: trying ... v01") |

The Output had no error of ours. Roblox's own "No asset content representation
found" came for v02's texture, as it did for v01's in PR 73, and the texture
showed.

Pictures (on the project drive, `real-pellicano/screens/v02/`, not in the
repo): walking in, in line, seated with the statue behind it, at the snack
counter, the golden one.

## Problems and rough edges

1. In line beside a Golden Pellicano in the evening, the white one glowed
   plain white from behind. A Mythic's lights do that to any white thing next to
   it (PR 92's log, note 4); v01's body has the same white. [Release]
2. The game's icon and the key-art thumbnail still show v01's eyes (D-075).
3. The guest behind a served star steps up about 0.25 s before the star walks
   off, for every star (PR 92's timing), so for a moment the two overlap.
4. Not checked: a phone, 2 players, and a player whose texture is still on its
   way (it was in this laptop's cache).

## Score

**6/10.** The star every new player meets first now looks at you with big, friendly eyes instead of icy ones. You can read them from the line, at the counter, in its seat and under the golden wash, and every pose, snack and seat works as before. Held at 6 because it only looks better (it does nothing v01 didn't), and the game's icon and thumbnails still show the old eyes.
**What would raise it:** the icon and thumbnails rendered again with this model, and its own animations instead of poses in code: about 7.
