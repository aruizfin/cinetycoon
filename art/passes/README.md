# Pass icons (D-059)

The pictures for the gamepasses on Roblox, in the game icon's 3D look
([art/launch](../launch/README.md)): 3D pieces rendered in Blender, a thick
plum outline and a warm glow, on the Marquee Night background (plum to
purple, gold rays, out-of-focus marquee bulbs) with a gold rim.

| Pass | Picture | File |
| --- | --- | --- |
| 2x Cash | The game icon's red-and-white popcorn bucket heaped with gold coins, coins flying, a chunky gold **2X** | `png/double_cash.png` |
| Star Paint | A wooden palette with the four Star finishes (pink Neon, crinkled gold Foil, see-through Glass, cyan-to-violet Hologram), a brush dipped in Neon and a gold star | `png/star_paint.png` |

Roblox takes a pass icon of 512 x 512 at most and shows it cut to a circle,
so everything that matters sits inside the circle: the compositor shrinks
any piece that reaches past 46% of the width from the centre. The PNGs are
what gets uploaded when a pass is created, only after Andres's yes to that
step ([docs/26-GAMEPASSES.md](../../docs/26-GAMEPASSES.md) section 6).

| File | What |
| --- | --- |
| `tools/render_passes.py` | Renders the 3D pieces with Blender's Cycles on a transparent background (one PNG per piece, plus `layers.json`: where each finish sits on the palette, for the glows) |
| `tools/make_pass_icons.py` | Composes the icons from those pieces with the launch art helpers (`art/launch/tools/artlib.py`), and a preview of both icons cut round at 512, 150, 100 and 64 px on dark and light backgrounds |
| `png/` | The 512 x 512 PNGs to upload |

From the repo root, with Blender's Python module (`pip install bpy==5.3.1`,
Python 3.13), Pillow and NumPy, and the fonts as for the launch art
([art/launch/README.md](../launch/README.md)): Luckiest Guy and Fredoka in
`art/icons/tools/fonts/` (gitignored), or `LAUNCH_FONTS` pointing at a
folder that has them. The preview lands beside the renders:

```text
python art/passes/tools/render_passes.py -- /tmp/pass-renders 128 1024
python art/passes/tools/make_pass_icons.py /tmp/pass-renders art/passes/png
```

The render takes about 2 minutes on 4 CPU cores (128 samples, 1024 px).
`render_passes.py -- <dir> 16 512` is a quick draft, and a fourth argument
renders some layers only (`paint_palette,paint_star`).
