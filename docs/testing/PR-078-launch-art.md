# PR #78: Creature Cinema Tycoon: the game's name, icon and thumbnails for its Roblox page

| | |
| --- | --- |
| PR | [#78](https://github.com/aruizfin/cinetycoon/pull/78) |
| Follows | Item 8 of Claude's MVP gap list (playtest of 2026-12-24) and [docs/17-LAUNCH-AND-MOBILE.md](../17-LAUNCH-AND-MOBILE.md) section 4. Andres's cards: the name "Creature Cinema Tycoon" (2026-12-24 23:36 UTC) and the icon "Big face plus popcorn (mix)" (2026-12-25 00:19 UTC); his ask at 00:45 UTC for richer art made in Blender (icon v2). Studio handed over by the coordinator at 01:43 UTC on Andres's yes of 00:18 UTC |
| Code tested | None changed: art, tools and docs only. In Studio: main `ef1c54b` (PRs #74 to #77 and #79), 129 scripts, listing hash 2176796285 |
| Decision | D-075 (name and launch package) |
| Tested | 2026-12-25, about 01:44 to 02:07 UTC, by Claude in Andres's Studio (Play Solo on the fresh test store `PlayerData_launchart1`, never `PlayerData_v1` or `PlayerData_playtest3`) |
| Result | **PASS**: 8 of 8 checks. Four thumbnails made; two more wanted later (see below) |
| Score | **6/10** |

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Studio starts as handed over | PASS | 129 scripts, listing hash 2176796285; `PlayerData_playtest3` 0 keys, `PlayerData_launchart1` 0 keys |
| 2 | Pointing the game at the test store changes only the store line | PASS | `PlayerData`: 13897 bytes, hash 1548224051 -> 13898, 4218348481 (only `local STORE_NAME = ...`) |
| 3 | The pictures show the game as it is | PASS | Play mode on a new save: `/staff 3`, `/guests 12`, `/legendary`, `/mythic`, `/showcase`, `/guests 20` (dev commands). Nothing was added to or moved in the place; on my client only the HUD, chat, the cinema's name sign and my avatar were hidden and the camera was held. The real Pellicano (D-066), dressed guests (D-062), the town art (D-074) and the new films (D-073) are all in the pictures. Every film frame shown is the one playing at that moment |
| 4 | A full-HD picture from Studio's small viewport | PASS | The viewport was 1530 x 596 (captures 1913 x 745). Two captures from one eye, pitched up and down 7.5 degrees at FOV 38.5, joined by `tools/stitch_tiles.py` into 1920 x 1080 at FOV 50 with 0 uncovered pixels. The seam was moved up to 42% of the height so a guest who walked between the two captures shows once, not as a ghost |
| 5 | Roblox's rules for thumbnails and icons | PASS | 16:9, 1920 x 1080, RGB JPEG, 475, 358, 513 and 261 KB (limit 3 MB); a few words each, all about gameplay except the key art's name; nothing needed in the bottom 18% (the player count); icon 1024 and 512 square |
| 6 | They read small | PASS | At 384 x 216 every title reads and the Pellicano is recognisable by its CIAK! beak |
| 7 | No player name or id anywhere | PASS | Name sign text hidden, avatar hidden, chat off; nothing printed |
| 8 | Studio ends as handed over | PASS | Stop; store line back (13898 4218348481 -> 13897 1548224051); 129 scripts, listing hash 2176796285; `PlayerData_playtest3` 0 keys; `PlayerData_launchart1` 1 key (my test save); Edit `_G` empty; unsaved |

## The thumbnails

| File | Shot | Words |
| --- | --- | --- |
| `thumb_1_legendary.jpg` | The Legendary Pellicano in the line at the cinema's door, guests around it, the plaza's Pellicano statue and the projector behind (stitched, full HD) | LEGENDARY GUESTS PAY x15! |
| `thumb_2_full_house.jpg` | A full room from the back row, Revenge of the Nachos on the screen, the projector's beam across (single capture, scaled 1.45x) | PACK EVERY SEAT! |
| `thumb_3_build.jpg` | The four-screen `/showcase` cinema from above, films on two screens, a line at the box office, the town and beach around (single capture, scaled 1.45x) | BUILD YOUR DREAM CINEMA |
| `thumb_4_key_art.jpg` | The Pellicano render (the in-game model) over a blurred shot of the plaza | CREATURE CINEMA TYCOON |

## Problems and rough edges

- Studio's viewport was not maximised, so thumbnails 2 and 3 are 16:9 crops
  scaled up 1.45x with a light sharpen. The stitch needs still subjects: a
  stitched full room doubled a walking Cleaner's tag in the seam band, so the
  full room is a single capture.
- A Projector item's beam whites out the white Pellicano when the camera
  looks through the beam (known since PR #70). The close-up was taken from
  outside it.
- One `/mythic` sent from the Studio MCP (chat `SendAsync` in a
  `task.spawn`) brought two Golden Pellicanos 16 s apart. Commands sent this
  way are known to run twice at times, so it is most likely the tool, not the
  game; worth one check by typing `/mythic` by hand in a playtest. Two Mythics
  at once never happens in play, so no Mythic picture was used.
- The four-screen cinema is the dev `/showcase` layout (166 items from the
  real catalog). In the 4 minutes I had, its rooms filled slowly: one room had
  6 seats to clean, and a guest in the box office line showed an angry face
  in a later capture (not the one used). It is the least lively picture.
- Thumbnail 4 is key art, not a straight capture: the model, the plaza and
  the name are the real ones. Put it last.
- Not made: the Golden Pellicano's gold carpet ("x50"), a fuller four-screen
  overview, the 30 to 60 s video (Studio's video capture saves on the laptop,
  out of reach from here). Nothing was uploaded: Andres uploads in Creator Hub.

## Score

**6/10.** Since 2026-10-19 Roblox recommends on Home only games with a
custom thumbnail, so these decide whether the game is shown at all. The icon
stands out at 64 px, and the first thumbnail shows the hook, a Legendary
creature guest worth x15, with the real model in a real cinema. Held back by
two of the four pictures being scaled up, a sparse overview, no Mythic
picture, and no player data yet. What would raise it: a full four-screen
overview and the gold carpet shot in a maximised Studio, the video, and
keeping the 2 or 3 best on Home once Roblox's thumbnail personalization shows
which ones players click.
