# Launch art: the game icon and thumbnails (D-075)

The pictures for **Creature Cinema Tycoon**'s Roblox page, made from the game
itself: the icon is a render of the game-ready Ciak Ciak Pellicano (the same
model the game loads, D-066 and D-088), and the thumbnails are
fresh in-game shots from Studio. Plan and reasons:
[docs/17-LAUNCH-AND-MOBILE.md](../../docs/17-LAUNCH-AND-MOBILE.md) section 4.

| File | What | Roblox's rule (checked 2026-12-24) |
| --- | --- | --- |
| `png/icon_1024.png`, `png/icon_512.png` | The icon: the Pellicano's face with its big brown eyes above its clapperboard beak, and a red-and-white popcorn bucket (gold bands, a gold star) heaped with popcorn in cream, butter, caramel and candy pink, popcorn flying past, the projector's light and the Pellicano's aura, on the Marquee Night background ([docs/14-UI-STYLE.md](../../docs/14-UI-STYLE.md)) | Square, at least 512 x 512; shown down to about 150 px (it reads at 64); must match the game |
| `png/thumb_1_legendary.jpg` | The three Legendary guests in your cinema's ticket line on the red carpet, Glu Glu Tricheco, Muah Muah Stellina and Ciak Ciak Pellicano, a front of gold arches behind them: "LEGENDARY GUESTS PAY x15!" | 16:9, 1920 x 1080, under 3 MB; text only about gameplay, kept short; nothing that matters at the bottom (the player count covers it); must show the game as it is |
| `png/thumb_2_full_house.jpg` | A full, dark room seen from the screen while Popcorn Planet 3 plays: the three stars in the gold front row, the crowd cheering behind them, popcorn flying: "PACK EVERY SEAT!" | as above |
| `png/thumb_3_build.jpg` | A four-screen cinema built from the catalog, seen from the street in the evening, guests at the snacks and the three stars in line for tickets: "BUILD YOUR DREAM CINEMA" | as above |
| `png/thumb_4_key_art.jpg` | Key art: the Pellicano render (the same model the game loads) waving in front of a player's cinema in the evening light, with the game's name | as above; the only one that is not a straight in-game picture |

The icon and the key art show the Pellicano's v02 model, the one the game
loads since PR #90 (D-088); Andres picked both on 2026-12-25 (PR #95). The
first versions, with the v01 model, are in the Git history (PR #78).
Thumbnails 1 to 3 were taken again in the evening light
([docs/35](../../docs/35-CINEMA-LIGHTING.md)) with all three Legendary guests
in PR #101.

Those three are straight Studio pictures: Play mode on a test save, main
2ddcd18, 2026-12-25, one 1920 x 1080 capture each; only the words and a light
colour grade were added after. What was arranged for them:

- The cinema is one a player can build: 189 of the 200 items a cinema can
  hold, about 95,700 Cash of items on 128,700 Cash of land, checked with the
  game's own building rules. For 1 and 2 only the back right room had seats.
- The three stars were called in together with the dev commands. In play about
  1 guest in 400 is a Legendary.
- The stars' own lights were turned down to 28% (1), 70% (2) and 60% (3):
  three of them side by side add up to plain white.
- In 1, guests who walked in right in front of the stars were left out. In 2,
  the film's clock was held on a moment the audience cheers (Popcorn Planet 3,
  seconds 21 to 23).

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
| `shots/launch.json` | The renders the icon and the key art use: camera, lens, pose, lights (a low evening sun on the key art's) |
| `tools/make_icon.py` | Composes the icon (`mix`, the chosen one; `face` and `popcorn` were the other drafts) and a preview at phone sizes |
| `tools/make_thumbs.py` | Composes the thumbnails from in-game shots taken in Studio with the HUD, chat, name sign and avatar hidden: a 16:9 crop scaled to 1920 x 1080 (lightly sharpened when scaled up), a few words about gameplay at the top, an optional gold burst; the key art puts the Pellicano render over a softened shot. Each file stays under 3 MB |
| `tools/artlib.py` | Outlines, glows, the background, the projector's beam, twinkles, out-of-focus bulbs, text in the game's fonts |
| `shots/thumbs.json`, `shots/key-art.json` | Which shot, crop and words each thumbnail uses: the three in-game ones, and the key art |
| `shots/studio/` | The in-game shots behind thumbnails 1 to 3, as Studio captured them |

New in-game shots need Studio. The kit that took these is in the project files
(`launch-art/thumbs-evening/studio-kit`): the cinema, the three cameras, full
HD in one capture, everything with a player's name on it hidden, and the steps.
Take shots on a test store, never on PlayerData_v1.

The FBX and its atlas stay out of Git (D-046): `Creature_Pellicano_v02_eyesB.fbx`
and `Pellicano_Atlas_v02_eyesB.png` are in the project files; keep the PNG next
to the FBX. The evening shot behind the key art is there too
(`launch-art/shots-evening/evening_street.jpg`, Studio, 2026-12-25). Fonts as for the
icons ([art/icons/README.md](../icons/README.md)): Luckiest Guy and Fredoka
from Google Fonts in `art/icons/tools/fonts/` (gitignored), or point
`LAUNCH_FONTS` at a folder that has them.

```text
pip install bpy==5.3.1 pillow numpy      # Blender's Python module (Python 3.13)
python art/launch/tools/render_pellicano.py -- <path>/Creature_Pellicano_v02_eyesB.fbx art/launch/shots/launch.json /tmp/launch-renders
python art/launch/tools/make_icon.py /tmp/launch-renders art/launch/png mix
python art/launch/tools/make_thumbs.py art/launch/shots/thumbs.json art/launch/shots/studio /tmp/launch-renders art/launch/png
python art/launch/tools/make_thumbs.py art/launch/shots/key-art.json <path>/shots-evening /tmp/launch-renders art/launch/png
```

`blender -b -P art/launch/tools/render_pellicano.py -- ...` works too. The
renders take about four minutes on 4 CPU cores.
