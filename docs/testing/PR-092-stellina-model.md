# PR #92: The real Muah Muah Stellina (v02) and her Diamond texture

| | |
| --- | --- |
| PR | [#92](https://github.com/aruizfin/cinetycoon/pull/92) |
| Follows | PR 85 (D-081): the second Legendary walked in as a blocky stand-in beside the real mesh Pellicano, and Diamond Stellina read white. Her v02 model was imported on 2026-12-25 with Andres's yes (08:56 UTC): [results](../creatures/STELLINA-GAMEREADY.md#the-studio-import-2026-12-25) |
| Code | `claude/project-thread-32pbeu`: `Creatures/MuahMuahStellina` (her `mesh` entry; her photo 0.1 further out), `Creatures/DiamondStellina` (her texture on Glass), `Creatures/init` (shown parts, body colour), `Logic/CreatureSpec` (`shown`, `bodyColor`), `Creatures/CiakCiakPellicano` (a type), `CreatureController` (a comment) |
| Decision | D-087 (PROPOSED). No save change, no upload in this PR |
| Tested | Lune: 2026-12-25 by Claude (locally; CI on the PR). Studio: waiting for its turn |
| Result | Lune **PASS**. Studio: to do |
| Score | After the Studio check |

## Checks in Lune

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Her sheet passes every rule with the mesh on it; the ids are the import's; the size is what Studio measured (4.971 x 7.849 x 2.348), feet on the floor, within the Legendary's 6.5 to 8.5 tall and 5.2 wide | PASS | `tests/Stellina.spec.luau`, "Stellina's game-ready model v02" |
| 2 | Her mesh is within 0.6 of the stand-in's height, so lines, seats, the star light and the nametag still fit | PASS | same |
| 3 | All 11 bones are inside the mesh's box (a wrong centre would push some out) and she came in with `boneTurn` 180, as the Pellicano | PASS | same |
| 4 | Seated, her belly rests on the cushion: `seatHeight` 1.685 less `sitDrop` 0.6 is her belly's 1.085 below the root centre | PASS | same |
| 5 | The effect points sit at her lips (on `Mouth`, in front of her face), 0.93 over her star point (on `Head`) and in front of the boa (on `Spine`) | PASS | same |
| 6 | Of the stand-in, only her signed photo and its picture stay in view, with "xoxo" on it, moving with her left arm; the photo touches her round glove and its front is clear of it | PASS | same; a three.js render of the FBX with the photo in place, front and side |
| 7 | Diamond Stellina is the same mesh, box, bones, seat and points in her own texture, on Glass, with no colour over it; Stellina herself stays gold | PASS | same, "Diamond Stellina" |
| 8 | While a texture is on its way the body is drawn in the creature's own colour: a white and a gold pelican, a gold and an ice-blue star, never grey | PASS | `tests/CreatureSpec.spec.luau`, `tests/Stellina.spec.luau` |
| 9 | Clients fetch her two textures at join, each once, with the Pellicano's | PASS | same |
| 10 | `validate` turns down a `shown` part that isn't a part, is listed twice, or is one the mesh draws (a bone part or a hand) | PASS | `tests/CreatureSpec.spec.luau` |
| 11 | The Pellicano shows nothing of its stand-in, as before | PASS | same |
| 12 | Whole suite and checks | PASS | 1,655 passed, 0 failed (main `ef03948`: 1,642); StyLua, Selene (stand-in std), luau-lsp strict on both solvers clean |

## Studio test (to do)

On the build the coordinator hands over, with this PR copied in and checked
against GitHub, on a fresh test store (`PlayerData_stellina2`), never
`PlayerData_v1`. Ends with Studio as it was handed over, on the empty
`PlayerData_playtest3`, unsaved.

| # | Check | Pass when |
| --- | --- | --- |
| S1 | Build | The handed-over script count, this PR's scripts equal to GitHub's; no error or `[Creatures]` warning at Play |
| S2 | Her model on the server | `Look` = `Mesh`, 11 bones; only the body, the photo and its picture visible; a build costs about the Pellicano's 0.5 ms |
| S3 | `/legendary stellina`: arrival | She faces where she walks, feet on the floor; the pose lands with "MUAH MUAH!"; the shades slide down on their own bone, both eyes show over them (one winking), and slide back up; nothing tears |
| S4 | Her nametag, glow and star light | The tag sits above her star point, the glow follows her shape |
| S5 | In line and served | She walks without tearing; the glove goes to her lips, the lips pucker, "MUAH!" and the hearts leave from her lips, the photo is held out |
| S6 | Seated | Her belly on the cushion within 0.1, popcorn in her right glove, the photo in her left; she stands up and leaves |
| S7 | `/mythic diamond` | Her diamond texture shows, and she reads ice-blue and shiny in the Mythic's light: Glass against Foil side by side in the game's own light |
| S8 | Textures | Both textures fetched at join without a warning; without its texture the body is gold (Diamond: ice-blue) |
| S9 | The fallback | A mesh id that can't load brings the blocky Stellina |
| S10 | Both Pellicanos | As before: mesh, gold wash, CIAK! |
| S11 | Cost | Four in view against none: far under the stand-in's +85,000 triangles |
