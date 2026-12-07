# Icons (D-035)

The game's own icon set, drawn for Cinema Tycoon in the Marquee Night style
([docs/14-UI-STYLE.md](../../docs/14-UI-STYLE.md)): thick plum outline, two
flat colours per part, a white shine top left. 65 icons, all original.

![All 65 icons](preview.jpg)

| Folder | What |
| --- | --- |
| `svg/` | One SVG per icon (128 x 128 grid). Made by the tools, don't edit by hand |
| `atlas/` | The 5 pictures the game uploads (1024 x 1024, 4 x 4 cells of 256 px, each icon 240 px in the middle of its cell) and `index.json` (name: page, column, row) |
| `tools/` | `icons.py` and `food_icons.py` draw the SVGs, `export.js` turns them into PNGs, `pack.py` builds the atlas pages, `preview.py` draws `preview.jpg` |

## How the game shows them

`src/shared/Logic/IconAtlas.luau` lists every icon's cell (unit tested
against `index.json`) and the pages' image ids. `Kit.icon(parent, "coin")`
makes an ImageLabel that shows only that cell (`ImageRectOffset`,
`ImageRectSize`). 4 uploads instead of 60, and 4 textures to load instead of 60.

While a page's id is `""` (not uploaded), `Kit.icon` shows the icon's emoji
from `Theme.Emoji` instead, so the game never breaks before the art is in.

## Adding or changing an icon

1. Draw it in `tools/icons.py` (or a new file like `tools/food_icons.py`) with
   the helpers there (`S` = a part with an outline, `SH` = a flat shade,
   `HL` = a white shine).
2. Give it a free cell in `atlas/index.json` and in `IconAtlas.CELLS`.
   Pages 1 to 4 are full; page 5 has the Staff icon and room from column 1,
   row 0. Only re-pack and re-upload the page you changed: `pack.py` writes
   every page, so run it into a scratch folder and copy that page back (the
   other pages' uploaded pictures must not change).
3. From the repo root (Python 3 with Pillow, Node with Playwright, and the
   free Luckiest Guy font from Google Fonts saved as
   `art/icons/tools/fonts/LuckiestGuy-Regular.ttf`):

   ```text
   python3 art/icons/tools/icons.py art/icons/svg
   python3 art/icons/tools/food_icons.py art/icons/svg
   node art/icons/tools/export.js art/icons/svg /tmp/icons-png 240
   python3 art/icons/tools/pack.py /tmp/icons-png art/icons/atlas
   python3 art/icons/tools/preview.py art/icons/atlas art/icons/preview.jpg
   ```

   `preview.py` writes the names in Fredoka (`Fredoka.ttf` or
   `FredokaOne-Regular.ttf` from Google Fonts in the same `fonts` folder).

4. Upload the changed page to the group as a new **Image** asset (not a
   Decal: a Decal id points at a different image id) and put its id in
   `IconAtlas.PAGES`. `lune run tests/run` checks the cells match the art.

## Uploading

The pages are uploaded with Studio's MCP (`open_cloud_invoke`, `POST
/assets/v1/assets`, assetType `Image`, creator = the game's group). Studio
only uploads files from a folder approved in Assistant Settings > MCP
Permissions. The ids go in `IconAtlas.PAGES`.

The 4 pages were uploaded on 2026-12-06 as the group's Images
`cinetycoon-icons-1` to `-4` (all 4 passed moderation the same day). Page 4
went up with its last 2 cells already drawn (the room and stairs icons, for
the Room card and the Stairs item); `atlas/` and `IconAtlas.CELLS` get those 2
cells with the Room card's pull request.

Page 5 (`cinetycoon-icons-5.png`, the Staff icon, D-041) was uploaded on
2026-12-07 as the group's Image `cinetycoon-icons-5` (passed moderation the
same minute), with PR #41's Studio test.
