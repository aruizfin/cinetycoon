# PR #101: thumbnails 1 to 3 in the evening, with all three Legendary guests

| | |
| --- | --- |
| PR | [#101](https://github.com/aruizfin/cinetycoon/pull/101) |
| Follows | [PR #78](PR-078-launch-art.md) (D-075: the first four thumbnails), PR #91 (D-085: the evening light), PR #92 and PR #93 (Stellina's and the walrus's models), [PR #95](PR-095-launch-art-v02.md) (the icon and the key art with the v02 Pellicano) |
| Code tested | No game code changed: pictures, their settings, docs, and one line in the island render tool |
| Decision | None new: the words, the order and the rules are D-075's |
| Tested | 2026-12-25, 22:03 to 22:30 UTC in Studio by Claude (Play Solo on main 2ddcd18, an empty test store of its own), then at full and phone size in the cloud |
| Result | **PASS**: 8 of 8 checks |
| Score | **6/10** |

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The pictures show the game as it is now | PASS | Taken in Play on main 2ddcd18: the evening light, lights down in the room with the film on, the v02 Pellicano, Stellina's and the walrus's own models, the crowd's own cheer |
| 2 | A player can build this cinema | PASS | The game's own rules (`BuildGrid.sanitize`) keep all 189 items (the limit is 200); guests can walk to all 96 seats, both lines and the exit. It costs about 95,700 Cash, and its land 128,700 |
| 3 | Full HD without stitching | PASS | Studio's screen size simulator at 1536 x 864 gives one 1920 x 1080 capture on Andres's screen (Windows at 125%). PR #78's were single captures scaled up 1.45x, or two stitched together |
| 4 | Roblox's rules | PASS | 1920 x 1080, RGB JPEG, 435, 398 and 532 KB (limit 3 MB); a few words about gameplay at the top; in the bottom 18% (the player count) only floor, feet, the slushie cups' ends and walking guests |
| 5 | They read small | PASS | At 320 x 180, next to the key art: the words read, and all three stars can be told apart in 1 and 2 |
| 6 | No player name or id anywhere | PASS | The name sign, the chat, the player list and the avatar were hidden before the first capture; each picture read at full size. The only words are the game's own signs and films |
| 7 | The tools make the official files | PASS | `make_thumbs.py` writes all three byte for byte again |
| 8 | Studio went back as it was | PASS | Every script the same as before (152, raw listing 3131696045), on the same empty test store as before, screen size and graphics level as before; nothing saved, published or uploaded |

## What is different

| | First version (PR #78) | New |
| --- | --- | --- |
| 1, the guests | The v01 Pellicano, half hidden by guests and its clapperboard, in the afternoon | Walrus, Stellina and Pellicano, whole, on a red carpet in front of gold arches |
| 2, the room | The backs of the audience, a bright room | The faces: the stars in the front row, the crowd with its arms up, popcorn flying, a dark room |
| 3, the cinema | The test cinema from above, half empty | A cinema built for the picture, seen from the street, guests everywhere |

## Problems and rough edges

- **Three stars side by side turn white in the game.** Each Legendary brings
  its own light, and three in one spot add up. For the pictures each star's
  light was turned down (to 28%, 70% and 60%). In play it takes several
  Legendaries at once, so it is rare. A small fix for later [Release]: stars
  that stand close together share their light.
- The three stars were called in together with the dev commands; in play they
  come one at a time, about 1 guest in 400.
- In 3 at most three of four screens can show a film at once, because the
  shows start one after the other. The other boards say NEXT SHOW and how many
  seats to clean, as they do in play. A faint searchlight of the stars'
  arrival is still over the right side.
- In 1 the Pellicano is seen from the side, and the walrus stands half behind
  Stellina.
- Nothing was uploaded: Andres uploads in Creator Hub.

## Score

**6/10.** The first thing players see of the game is now its best side: three
funny stars and a cinema worth wanting, in the light they will play in. What
holds it back: nobody has clicked on them yet, so how well they work is a
guess. What would raise it: Roblox's own numbers on which one players click
(then keep the best 2 or 3), and the 30 to 60 s video.
