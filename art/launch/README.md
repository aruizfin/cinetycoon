# Launch art: the game icon and thumbnails (D-075)

The pictures for **Creature Cinema Tycoon**'s Roblox page, made from the game
itself: the icon is a render of the game-ready Ciak Ciak Pellicano (the same
mesh and texture the game loads, D-046 and D-066), and the thumbnails are
fresh in-game shots from Studio. Plan and reasons:
[docs/17-LAUNCH-AND-MOBILE.md](../../docs/17-LAUNCH-AND-MOBILE.md) section 4.

| File | What | Roblox's rule (checked 2026-12-24) |
| --- | --- | --- |
| `png/icon_1024.png`, `png/icon_512.png` | The icon: the Pellicano's grumpy face and clapperboard beak with a red-and-white popcorn bucket (gold bands, a gold star) heaped with popcorn in cream, butter, caramel and candy pink, popcorn flying past, the projector's light and the Pellicano's aura, on the Marquee Night background ([docs/14-UI-STYLE.md](../../docs/14-UI-STYLE.md)) | Square, at least 512 x 512; shown down to about 150 px (it reads at 64); must match the game |
| `png/thumb_*.jpg` | The thumbnails (after the Studio shots) | 16:9, 1920 x 1080, under 3 MB; text only about gameplay, kept short; nothing that matters at the bottom (the player count covers it); must show the game as it is |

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
| `shots/launch.json` | The renders the icon and the hero thumbnail use: camera, lens, pose, lights |
| `tools/make_icon.py` | Composes the icon (`mix`, the chosen one; `face` and `popcorn` were the other drafts) and a preview at phone sizes |
| `tools/make_thumbs.py` | Composes the thumbnails from in-game shots taken in Studio with the HUD, chat, name sign and avatar hidden: a 16:9 crop scaled to 1920 x 1080 (lightly sharpened when scaled up), a few words about gameplay at the top, an optional gold burst; the hero thumbnail puts the Pellicano render over a blurred shot. Each file stays under 3 MB |
| `tools/artlib.py` | Outlines, glows, the background, the projector's beam, twinkles, out-of-focus bulbs, text in the game's fonts |

The FBX and its atlas stay out of Git (D-046): `Creature_Pellicano_v01.fbx`
and `Pellicano_Atlas_v01.png` are in the art drive and in the project files
(`Pellicano_v01_art.zip`); keep the PNG next to the FBX. Fonts as for the
icons ([art/icons/README.md](../icons/README.md)): Luckiest Guy and Fredoka
from Google Fonts in `art/icons/tools/fonts/` (gitignored), or point
`LAUNCH_FONTS` at a folder that has them.

```text
pip install bpy==5.3.1 pillow numpy      # Blender's Python module (Python 3.13)
python art/launch/tools/render_pellicano.py -- <path>/Creature_Pellicano_v01.fbx art/launch/shots/launch.json /tmp/launch-renders
python art/launch/tools/make_icon.py /tmp/launch-renders art/launch/png mix
```

`blender -b -P art/launch/tools/render_pellicano.py -- ...` works too. The
renders take about five minutes on 4 CPU cores.
