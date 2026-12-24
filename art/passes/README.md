# Pass icons (D-059)

The pictures for the gamepasses on Roblox, in the Marquee Night style
([docs/14-UI-STYLE.md](../../docs/14-UI-STYLE.md)): a ring of marquee bulbs
round a plum spotlight, then the pass's own picture drawn with the game's
icon kit (thick plum outline, flat colours, a white shine).

| Pass | Picture | File |
| --- | --- | --- |
| 2x Cash | Two dollar coins and a gold **2X** | `png/double_cash.png` |
| Star Paint | A palette with the four Star finishes (neon, foil, glass, hologram) and a gold star | `png/star_paint.png` |

Roblox takes a pass icon of 512 x 512 at most and shows it cut to a circle,
so everything that matters sits inside the circle (the outer gold ring ends
8 px in from its edge). The PNGs are what gets uploaded when a pass is created
(Creator Hub > Monetization > Passes > Create pass), only after Andres's yes
to that step ([docs/26-GAMEPASSES.md](../../docs/26-GAMEPASSES.md)).

| Folder | What |
| --- | --- |
| `tools/pass_icons.py` | Draws the SVGs, with the helpers and the coin and sparkle from `art/icons/tools/icons.py` |
| `svg/` | One SVG per pass, 512 x 512. Made by the tool, don't edit by hand |
| `png/` | The 512 x 512 PNGs to upload |

From the repo root (Python 3, Node with Playwright, and the Luckiest Guy
font in `art/icons/tools/fonts/` as for the icons, see
[art/icons/README.md](../icons/README.md)):

```text
python3 art/passes/tools/pass_icons.py art/passes/svg
node art/icons/tools/export.js art/passes/svg art/passes/png 512
```
