# PR #95: the icon and the key art with the friendlier Pellicano, in the evening light

| | |
| --- | --- |
| PR | [#95](https://github.com/aruizfin/cinetycoon/pull/95) |
| Follows | [PR #78](PR-078-launch-art.md) (D-075: name, icon concept "Big face plus popcorn", key art with the name), PR #90 (D-088: the game loads the Pellicano's v02 model with friendly eyes) and PR #91 (D-085: the evening light) |
| Code tested | No game code changed: pictures, the tools that make them, docs |
| Decision | None new: the concepts are D-075's. Andres picked both new pictures (card "Use both new ones", 2026-12-25 20:38 UTC) |
| Tested | 2026-12-25, about 15:20 to 15:45 UTC, by Claude in the cloud (Blender 5.3.1 and Pillow). Studio was not used |
| Result | **PASS**: 7 of 7 checks |
| Score | **5/10** |

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The pictures show the model the game loads | PASS | Rendered from `Creature_Pellicano_v02_eyesB.fbx` with `Pellicano_Atlas_v02_eyesB.png`, the pair behind the game's mesh 91315539401119 and texture 126114899951688 (PR #90) |
| 2 | The light is the game's evening | PASS | The background is a Studio shot of a starter cinema in the evening look of docs/35, taken while the mood was being chosen; its sky, haze and lit walls look the same as in PR #91's final Studio pictures. The render has a warm low sun and a lilac sky to match |
| 3 | Roblox's rules | PASS | Icon 1024 x 1024 and 512 x 512, PNG. Key art 1920 x 1080, RGB JPEG, 339 KB (limit 3 MB); its only words are the game's name; only the feet, the road and a piece of popcorn are in the bottom 18% (the player count) |
| 4 | They read small | PASS | Icon at 150, 100 and 64 px on dark and light: both eyes show at 64 px, where the first icon's eyes are two thin lines. Key art at 336 x 189: the name reads and the eyes show |
| 5 | No player name or id anywhere | PASS | Read at full size: the only words in the shot are "PREMIERE" and "NOW SHOWING" boards; the cinema's name sign is outside the crop |
| 6 | Nothing is replaced before Andres's pick, and only the picked files after it | PASS | Until 20:38 UTC the new pictures sat next to the first ones. Then the new icon and key art took the official names; `thumb_1` to `thumb_3` did not change |
| 7 | The tools make the official files | PASS | `make_icon.py` and `make_thumbs.py` write the picked icon (both sizes) and key art byte for byte, and thumbnails 1 to 3 byte for byte as in PR #78 |

## What is different

| | First version (PR #78) | New, the official one |
| --- | --- | --- |
| Icon: eyes | Half closed, yellow rims, half covered by the clapperboard | Big, round, brown, both clear of it |
| Icon: edges | The body is cut off in a straight line above the bucket | The whole outline shows |
| Icon: bucket | Star and bands look brown | Star and bands look gold |
| Key art: place | The plaza in the afternoon, strongly blurred | A player's cinema in the evening, lightly blurred, so you see what the game is about |
| Key art: pose | Wings down | Waving, with a few pieces of popcorn |

## Problems and rough edges

- From this angle the clapperboard's striped top is large in the icon, and at
  64 px it is the busiest part. A lower camera hides the stripes but also half
  of both eyes, which was the first icon's flaw.
- The wave is a pose made for the picture: in the game the wings lift less
  high. The model, the cinema and the name are the real ones.
- The background is a 1217 pixel wide crop scaled up 1.58x, so it is kept a
  little soft on purpose.
- The evening shot is of a starter cinema, not the plaza: there was no evening
  shot of the plaza, and Studio was busy with a playtest.
- Thumbnails 1 to 3 still show the afternoon and the first Pellicano. New
  shots need Studio.
- Nothing was uploaded: Andres uploads in Creator Hub.

## Score

**5/10.** The icon and the key art now show the face players meet in the
game, and it is friendly at the size Roblox shows it, with your cinema glowing
behind it. It is a better version of the same idea, not a new reason to click,
and the three in-game thumbnails still show the old look. What would raise it:
those three again in the evening light, and Roblox's own numbers on which
picture players click.
