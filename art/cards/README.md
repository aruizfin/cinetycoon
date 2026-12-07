# Card pictures (D-043)

A picture of every build item for its catalog card
([docs/21-CATALOG-EXPANSION.md](../../docs/21-CATALOG-EXPANSION.md) section 6).
Each one is drawn from the model the game itself builds, so the card always
shows the item you get. The icon set's plum outline
([art/icons](../icons/README.md)) makes them read like the rest of the UI.

![All 65 card pictures](preview.jpg)

| Folder | What |
| --- | --- |
| `atlas/` | The pages the game uploads (1024 x 1024, 4 x 4 cells of 256 px, each picture at most 232 px in the middle of its cell) and `index.json` (item id: page, column, row) |
| `preview.jpg` | Every picture in catalog order on the card colour, for a quick look |

The tools are in [tools/catalog-render](../../tools/catalog-render): `export.luau`
runs the game's `BuildItems` builders in Lune and writes the models as JSON,
`render.mjs` draws each one with three.js in headless Chromium, and `post.py`
crops, outlines and packs them.

## How the game shows them

`src/shared/Logic/CardPictures.luau` lists every item's cell (unit tested
against `index.json`) and the pages' image ids. A catalog card
(`Ui/CatalogDrawer`) shows its item's cell with `ImageRectOffset` and
`ImageRectSize`. While a page's id is `""` (not uploaded) the card shows the
item's icon from the icon set instead, so nothing breaks before the pictures
are in.

## Adding items or changing a model

1. Build the item in `src/shared/BuildItems.luau` and add it to
   `BuildCatalog`.
2. From the repo root (Lune, Node with Playwright, Python 3 with Pillow, and
   three.js 0.170 in a scratch folder: `npm install three@0.170.0`):

   ```text
   lune run tools/catalog-render/export /tmp/catalog-render/items.json
   THREE_DIR=<scratch>/node_modules/three/build node tools/catalog-render/render.mjs /tmp/catalog-render/items.json /tmp/catalog-render/raw
   python3 -I tools/catalog-render/post.py /tmp/catalog-render/raw /tmp/catalog-render/items.json art/cards
   ```

3. `post.py` never moves a picture: an item keeps its cell for good, and new
   items take the next free cells in catalog order. It prints the
   `CardPictures.CELLS` lines for the new items: paste them in. A new page
   needs a new entry in `CardPictures.PAGES`.
4. Upload each page that changed as a new **Image** asset of the game's group
   (the same way as the icons, see [art/icons](../icons/README.md#uploading))
   and put its id in `CardPictures.PAGES`. `lune run tests/run` checks the
   cells match the art and that every catalog item has a picture.

## Status

The 5 pages of wave 1 (65 items) are drawn but not uploaded yet: the cards
show their icons until they are.
