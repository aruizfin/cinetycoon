# PR #92: The real Muah Muah Stellina (v02) and her Diamond texture

| | |
| --- | --- |
| PR | [#92](https://github.com/aruizfin/cinetycoon/pull/92) |
| Follows | PR 85 (D-081): the second Legendary walked in as a blocky stand-in beside the real mesh Pellicano, and Diamond Stellina read white. Her v02 model was imported on 2026-12-25 with Andres's yes (08:56 UTC): [results](../creatures/STELLINA-GAMEREADY.md#the-studio-import-2026-12-25) |
| Code | `claude/project-thread-32pbeu`: `Creatures/MuahMuahStellina` (her `mesh` entry; her photo 0.1 further out; her kiss is `atYou`), `Creatures/DiamondStellina` (her texture on Glass), `Creatures/init` (shown parts, body colour, `playServed` says how long the gag lasts), `Logic/CreatureSpec` (`shown`, `bodyColor`, `atYou`), `Logic/CreaturePose` (the glove meets the model's lips), `Systems/GuestNpcs` (a served star's moment at the counter; snacks on a `Palm`; after the first Studio run: a star gets to the counter first, a snack's pieces come along), `Logic/StarLook` (`GLOW`, after the first run), `Creatures/CiakCiakPellicano` (types), `CreatureController` (a warning's words, the gold glow) |
| Decision | D-087 (PROPOSED). No save change, no upload in this PR |
| Tested | 2026-12-25 by Claude. Lune: locally, and CI on the PR. Studio: Andres's laptop over the Studio tools, 14:14 to 14:39 UTC, two runs, store `PlayerData_stellina2` (empty before) |
| Result | Lune **PASS**. Studio **PASS** on the second run: the first found three problems, all fixed in `f7893f0` and checked again |
| Score | **7/10** |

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
| 12 | The kiss lands: through the "mmm" of the Kiss her glove, a ball 0.82 wide, is within 0.12 studs of touching her lips and at most 0.15 into them, wherever the idle look-around had her looking (57 moments of it); thrown, it is 1.2 studs or more to the side and still in front. Both her moments turn her head to face front and give it back without a jump | PASS | `tests/Stellina.spec.luau`, `tests/CreaturePose.spec.luau`; before, the glove went to her right heart lens |
| 13 | Her popcorn stands on top of her right glove, with no gap, and clear of her head | PASS | `tests/Stellina.spec.luau` |
| 14 | A served star takes its snacks and walks on only when its gag has ended, and the snack line waits behind it | PASS | same: the wiring in `GuestNpcs`, read from its source; how it looks is S6 |
| 15 | The real mesh in every pose, offline: the uploaded FBX skinned in three.js with the game's own pose numbers. Heels never under the floor in idle, the pose, the kiss (lowest 0.00) and walking (0.00 to 0.10 above); seated, her thighs rest on the cushion (0.04 into it) and her back is clear of the seat's; nothing tears | PASS | 394 poses measured on the mesh's 13,998 corners; pictures of the pose, the wink, the kiss, the walk and the seat |
| 16 | After the first Studio run: a star served on its way up gets to the counter first; every piece of a snack is moved with it; Diamond Stellina takes a quarter of a Mythic's glow, everyone else all of it, and both lights ask for it | PASS | `tests/Stellina.spec.luau` (the wiring, read from the source), `tests/StarLook.spec.luau` |
| 17 | Whole suite and checks | PASS | 1,807 passed, 0 failed, with main `6914805` in (main alone: 1,782); StyLua, Selene (stand-in std), luau-lsp strict on both solvers clean |

## Studio test

Studio held main `6914805` byte for byte (141 scripts, listing `2861777865`),
handed over by the lighting thread. A kit put this PR's scripts in from exact
text, each checked against GitHub's length and hash: run 1 on `9ef2a03`
(`2931855655`), run 2 on `f7893f0` (`521688201`). Fresh test store
`PlayerData_stellina2`, never `PlayerData_v1`; the 4-screen `/showcase` cinema
in the evening light of PR 91. A watcher on the server timed every served
star, another on my client its words, sounds, hearts and bones. Words and
hearts are `AlwaysOnTop`, which captures leave out: my client turned that off
for the pictures (a test-only change on my screen).

| # | Check | Result | What I saw |
| --- | --- | --- | --- |
| S1 | Build | PASS | 141 scripts, this PR's equal to GitHub's. No error and no `[Creatures]` warning in either run. Three lines at join are Roblox's own, about the Diamond texture ("No asset content representation found ..."), as the Pellicano's had in PR 73; the texture shows |
| S2 | Her model on the server | PASS | `Look` = `Mesh`, 11 bones, 16 parts; only the body, the photo and its picture in view. A build, best of 5: Stellina 0.40 ms, Diamond 0.39, both Pellicanos 0.30 |
| S3 | `/legendary stellina`: arrival | PASS | Five arrivals timed, more seen. "LEGENDARY GUEST! Muah Muah Stellina is arriving! It pays x15."; her smack and "MUAH MUAH!" at 0.31 s; the shades 0.30 down her nose at 0.96 s, both eyes over them, one winking; back up. She faces where she walks, feet on the floor, nothing torn |
| S4 | Her nametag, glow and star light | PASS | LEGENDARY just over her star point, clear of it; the gold outline follows her shape; her spot reads warm, not white |
| S5 | Served by hand, a line behind her | PASS | She turns to me (0.09 to 1.00 at 0.3 s, 1 = straight at me); her glove meets her lips at 0.28 to 0.39 s (0.04 off them to 0.06 into them); at 0.50 s "MUAH!" from her lips, the second smack, five hearts; the photo held out |
| S6 | Her moment at the counter | **FAIL, fixed, PASS** | Run 1, standing at the counter: right. But with good staff 2 stars of 4 were served while they still walked up from the ticket booth, and kissed on the move, one with her back to me (-0.98, then -0.94). Run 2: three stars served 14 to 24 studs away reached the counter first, 1.2 to 2.2 s later, and all kissed facing me (1.00). In every one her snack came at 1.20 to 1.22 s, standing on her glove (half its height over the palm: popcorn 0.50, nachos 0.07), she left at 1.5 s, and the guest 3.3 studs behind her moved up at 1.25 s, never before. The Pellicano: snacks at 0.62 s, the guest behind at 0.67 s, away at 0.93 s. People take theirs at once, as before |
| S7 | Seated | PASS | Her root 1.685 over the cushion, her `SitHeight`; popcorn on her right glove, the photo in her left; up and out when the film ended. In a room with the lights down she reads clearly: gold, with her outline, over the dark seats |
| S8 | `/mythic diamond` | **FAIL, fixed, PASS** | Her texture and facets show, but in a Mythic's pink and gold lights she glowed plain white, on Glass and on Foil. Out of those lights she is ice-blue; Foil turns her violet and hides the facets, so she stays Glass. Run 2, with a quarter of the glow (0.50 and 0.38; the Golden Pellicano's still 2.00 and 1.50): ice-blue crystal, seated among the guests |
| S9 | Textures | PASS | Both fetched at join; our warning stayed silent |
| S10 | The fallback | PASS | A mesh id that can't load: three tries, then the blocky Stellina, 70 parts, after 18.4 s |
| S11 | Both Pellicanos | PASS | As before: mesh, gold wash, CIAK CIAK!, CIAK!, snacks at the wing tips |
| S12 | Cost | PASS | Four in view against none: +18,760 triangles, 4,690 each (the stand-in: about 21,000), 2 draw calls each |
| S13 | Every guest's snack (found in run 1) | **FAIL, fixed, PASS** | The popcorn everyone carried was a bare white box: its red bands and its popcorn lay at the world's origin, 230 studs away. This was on main before this PR. Run 2: 38 snacks of all five kinds in guests' hands, the farthest piece 0.76 studs from its bucket (a soda's straw) |
| S14 | Save | PASS | After Stop: 1 key, save v17 (no save change), lock none. Studio left on the empty `PlayerData_playtest3`, Edit, unsaved |

Pictures (on the project drive, `second-legendary/screens/pr92-studio/`, not
in the repo): the served kiss with "MUAH!" and two guests waiting, all her
poses in a row at sunset, Diamond on Glass, Foil and Plastic, Diamond seated
with her popcorn, the dark room, and Diamond and the white bucket before the
fixes.

## Problems and rough edges

1. **Fixed: served on the way.** The snack worker can serve a guest from the
   moment their ticket is sold, so a star with a quick worker played its gag
   on the move. `starMoment` waits for the walk to end, 8 s at most.
2. **Fixed: the bare white box.** A weld carries its parts only in the
   Workspace, and a snack is placed just before it goes there, so only its
   first piece moved. `moveSnack` takes every piece along.
3. **Fixed: white Diamond.** `StarLook.GLOW`.
4. A Mythic's full lights also wash out white things next to it: a white
   Pellicano in line beside the Golden one glows. PR 91 looked at the stars'
   lights and left them; not changed here. [Release]
5. Served on the way, the money and the flying bucket come at the sale, up to
   about 2 s before her kiss at the counter. It reads as "she got there, then
   thanked you".
6. Nobody has heard her two sounds yet (Andres, when he plays). They start at
   the right moments with the right ids.
7. Not checked: a phone, and a player whose textures are still loading (they
   were in this laptop's cache).

## Score

**7/10.** She is a star now: the real model walks in under the lights, peeks over her heart shades with a wink, and when you serve her she stops, turns to you and blows you the kiss while the line waits, then takes her popcorn on her glove like a waiter. Diamond Stellina reads as ice-blue crystal, and every guest's popcorn bucket has its red bands and popcorn back. Held at 7 because a new player first meets her around minute 20, there is nothing to do with her after the kiss, and nobody has heard her sounds.
**What would raise it:** something to keep from meeting a star (a signed photo for your wall, a collection), and Andres hearing her two sounds: about 8.
