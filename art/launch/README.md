# Launch art: the game icon and thumbnails (D-075)

The pictures for **Creature Cinema Tycoon**'s Roblox page, made from the game
itself: the icon is a render of the game-ready Ciak Ciak Pellicano (the same
mesh and texture the game loads, D-046 and D-066), and the thumbnails are
fresh in-game shots from Studio. Plan and reasons:
[docs/17-LAUNCH-AND-MOBILE.md](../../docs/17-LAUNCH-AND-MOBILE.md) section 4.

| File | What | Roblox's rule (checked 2026-12-24) |
| --- | --- | --- |
| `png/icon_1024.png`, `png/icon_512.png` | The icon: the Pellicano's grumpy face and clapperboard beak with a red-and-white popcorn bucket (gold bands, a gold star) heaped with popcorn in cream, butter, caramel and candy pink, popcorn flying past, the projector's light and the Pellicano's aura, on the Marquee Night background ([docs/14-UI-STYLE.md](../../docs/14-UI-STYLE.md)) | Square, at least 512 x 512; shown down to about 150 px (it reads at 64); must match the game |
| `png/thumb_1_legendary.jpg` | The Legendary Ciak Ciak Pellicano in your cinema's line, the plaza's Pellicano statue behind it: "LEGENDARY GUESTS PAY x15!" | 16:9, 1920 x 1080, under 3 MB; text only about gameplay, kept short; nothing that matters at the bottom (the player count covers it); must show the game as it is |
| `png/thumb_2_full_house.jpg` | A full room watching Revenge of the Nachos from the back row: "PACK EVERY SEAT!" | as above |
| `png/thumb_3_build.jpg` | A four-screen cinema built from the catalog, seen from above, with its town around it: "BUILD YOUR DREAM CINEMA" | as above |
| `png/thumb_4_key_art.jpg` | Key art: the Pellicano render (the same model the game loads) over the town plaza, with the game's name | as above; the only one that is not a straight in-game picture |

### Waiting for Andres's pick: the same two with the friendlier Pellicano

The game loads the Pellicano's v02 model since PR #90 (D-088: big round brown
eyes instead of the half-closed yellow ones), so the icon and the key art have
a second version. The pictures above stay as they are until he picks.

| File | What is different |
| --- | --- |
| `png/icon_v02_1024.png`, `png/icon_v02_512.png` | The same idea (big face plus popcorn) with the v02 model, seen from a little higher: both eyes are clear of the clapperboard (it covers half of each eye in the first icon), the belly's outline no longer stops in a straight line, and the bucket's star and bands are gold instead of brown |
| `png/thumb_4_key_art_v02.jpg` | The v02 model waving in front of a player's cinema in the game's evening light ([docs/35-CINEMA-LIGHTING.md](../../docs/35-CINEMA-LIGHTING.md)), a warm low sun on the render too, a few pieces of popcorn. The first one shows the plaza in the old afternoon light |

The chosen files take the names in the first table (`icon_1024.png`,
`icon_512.png`, `thumb_4_key_art.jpg`) and the others go. Thumbnails 1 to 3
still show the afternoon and the first Pellicano: new shots need Studio.

Nobody uploads these but Andres. In Creator Hub: the game > Configure >
Places > the start place > **Icon** (Image), and **Thumbnails**, which has a
Home Page tab and a Game Detail Page tab set apart: keep 2 to 5 thumbnails
active on Home so Roblox can show each player the one that works for players
like them, up to 10 on the game page. Since 2026-10-19 Home recommends only
games with a custom thumbnail.

## Making them again

| Folder | What |
| --- | --- |
| `tools/render_pellicano.py` | Renders the Pellicano FBX (bones posed in code), a pleated popcorn bucket and popcorn modelled piece by piece (4 to 7 crinkled puffs around a brown hull, soft see-through skin, toasted patches, a glaze on caramel and candy) with Blender's Cycles on a transparent background |
| `shots/launch.json`, `shots/launch-v02.json` | The renders the icon and the hero thumbnail use: camera, lens, pose, lights. The second is for the v02 model, with the evening sun on the hero |
| `tools/make_icon.py` | Composes the icon (`mix`, the chosen one; `friendly`, the same with the v02 model; `face` and `popcorn` were the other drafts) and a preview at phone sizes |
| `tools/make_thumbs.py` | Composes the thumbnails from in-game shots taken in Studio with the HUD, chat, name sign and avatar hidden: a 16:9 crop scaled to 1920 x 1080 (lightly sharpened when scaled up), a few words about gameplay at the top, an optional gold burst; the hero thumbnail puts the Pellicano render over a blurred shot. Each file stays under 3 MB |
| `tools/artlib.py` | Outlines, glows, the background, the projector's beam, twinkles, out-of-focus bulbs, text in the game's fonts |
| `shots/thumbs.json`, `shots/thumbs-v02.json` | Which shot, crop and words each thumbnail uses; the second holds the evening key art |
| `shots/studio/` | The in-game shots (Studio Play mode on a test store, 2026-12-25, main ef1c54b): `legendary_close.jpg` is stitched from the two `legendary_tile_*.jpg` captures; the others are single captures scaled up 1.45x |
| `tools/stitch_tiles.py` | Joins two captures taken from one eye, pitched up and down, into one sharp 1920 x 1080 picture (Studio's viewport is smaller than full HD); for still subjects |
| `tools/la-helpers.luau` | Shot helpers for Studio's client (paste with the Studio MCP's execute_luau in Play mode): hide the HUD, name sign, chat and your avatar, hold the camera, freeze a screen's film, `LA.tile` for the two stitch captures, dev commands. Take shots on a test store, never on PlayerData_v1 |

The FBX and its atlas stay out of Git (D-046): `Creature_Pellicano_v01.fbx`
and `Pellicano_Atlas_v01.png` are in the art drive and in the project files
(`Pellicano_v01_art.zip`); keep the PNG next to the FBX. The v02 pair the game
loads now is in the project files too (`Creature_Pellicano_v02_eyesB.fbx`,
`Pellicano_Atlas_v02_eyesB.png`), and so is the evening shot behind the new
key art (`launch-art/shots-evening/evening_street.jpg`, Studio, 2026-12-25,
the evening look of docs/35). Fonts as for the
icons ([art/icons/README.md](../icons/README.md)): Luckiest Guy and Fredoka
from Google Fonts in `art/icons/tools/fonts/` (gitignored), or point
`LAUNCH_FONTS` at a folder that has them.

```text
pip install bpy==5.3.1 pillow numpy      # Blender's Python module (Python 3.13)
python art/launch/tools/render_pellicano.py -- <path>/Creature_Pellicano_v01.fbx art/launch/shots/launch.json /tmp/launch-renders
python art/launch/tools/make_icon.py /tmp/launch-renders art/launch/png mix
python art/launch/tools/stitch_tiles.py art/launch/shots/studio/legendary_tile_up.jpg art/launch/shots/studio/legendary_tile_down.jpg art/launch/shots/studio/legendary_close.jpg 7.5 38.5 50 0.42 120
python art/launch/tools/make_thumbs.py art/launch/shots/thumbs.json art/launch/shots/studio /tmp/launch-renders art/launch/png

# the v02 model's icon and key art
python art/launch/tools/render_pellicano.py -- <path>/Creature_Pellicano_v02_eyesB.fbx art/launch/shots/launch-v02.json /tmp/launch-renders-v02
python art/launch/tools/make_icon.py /tmp/launch-renders-v02 art/launch/png friendly icon_v02
python art/launch/tools/make_thumbs.py art/launch/shots/thumbs-v02.json <path>/shots-evening /tmp/launch-renders-v02 art/launch/png
```

`blender -b -P art/launch/tools/render_pellicano.py -- ...` works too. The
renders take about five minutes on 4 CPU cores.
