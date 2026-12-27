# Card pictures (D-043)

A picture of every build item for its catalog card
([docs/21-CATALOG-EXPANSION.md](../../docs/21-CATALOG-EXPANSION.md) section 6).
Each one is drawn from the model the game itself builds, so the card always
shows the item you get. The icon set's plum outline
([art/icons](../icons/README.md)) makes them read like the rest of the UI.

![All 105 card pictures](preview.jpg)

| Folder | What |
| --- | --- |
| `atlas/` | The pages the game uploads (1024 x 1024, 4 x 4 cells of 256 px, each picture at most 232 px in the middle of its cell), `index.json` (item id: page, column, row, then the picture's box in its cell: x, y, width, height in px) and `uploaded.json` (each uploaded page's id and the SHA-256 of its file) |
| `preview.jpg` | Every picture in catalog order on the card colour, for a quick look |

The tools are in [tools/catalog-render](../../tools/catalog-render): `export.luau`
runs the game's `BuildItems` builders in Lune and writes the models as JSON,
`render.mjs` draws each one with three.js in headless Chromium, and `post.py`
crops, outlines and packs them.

## How the game shows them

`src/shared/Logic/CardPictures.luau` lists every item's cell and the
picture's box in it (unit tested against `index.json`) and the pages' image
ids. A catalog card (`Ui/CatalogDrawer`) shows only that box with
`ImageRectOffset` and `ImageRectSize`, so a wide picture fills the card's
width. The boxes are data in the code, not in the pages: they can change
without a new upload. While a page's id is `""` (not uploaded) the card shows the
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

   The booths and the Grand Entrance are Blender meshes (D-102), so drawing
   them also needs `MODELS_DIR`, a folder with the pictures and `meshes.json`
   from [tools/booth-models](../../tools/booth-models) and
   `LuckiestGuy-Regular.ttf`.

3. `post.py` never moves a picture: an item keeps its cell for good, and new
   items take the next free cells in catalog order. It prints the
   `CardPictures.CELLS` line of every item (its cell, then its picture's
   box): paste in the new items' lines, and the changed boxes of any picture
   drawn again. A new page needs a new entry in `CardPictures.PAGES`.

   Filling a free cell changes a page that is already uploaded, so its id
   goes back to `""` until the new file is up. With `new-page` after
   `art/cards`, `post.py` starts a page for the new items instead and leaves
   the uploaded ones alone. Either way only what is new or changed needs
   drawing: give `export` those ids after the file, and give `post.py` an
   export of all items for the preview.
4. Upload each page that changed as a new **Image** asset of the game's group
   (the same way as the icons, see [art/icons](../icons/README.md#uploading)),
   put its id in `CardPictures.PAGES` and record the upload in
   `atlas/uploaded.json` (`{"5": {"id": "rbxassetid://...", "sha256": "..."}}`,
   the SHA-256 of the repo's page, `atlas/cinetycoon-cards-5.png`). Hash the
   repo's file, not the copy you uploaded: a copy that went through the
   project's file share or another PC can carry extra metadata (C2PA), so it
   has the same pixels but other bytes. Check the pixels match before you
   upload. `lune run tests/run` checks the cells
   match the art, that every catalog item has a picture, and that no page
   keeps an id after it is drawn again: until the new page is up, set its id
   back to `""` (its cards show their icons).

## Status

Wave 1's 5 pages (65 items) were uploaded on 2026-12-07 and passed
Roblox's moderation; their ids are in `CardPictures.PAGES` and
`atlas/uploaded.json`. Wave 2 draws page 5 again with 15 more items and
adds page 6 with 15 (95 items): both were uploaded on 2026-12-07 too
(Andres's OK on his card) and passed moderation, so page 5 has a new id
and the old one is no longer used.

The nine awards (D-093, [docs/24-GOALS.md](../../docs/24-GOALS.md)) have a
page of their own, page 7, with 7 cells free, uploaded on 2026-12-25
(Andres's OK on his card). Drawing them turned up a mistake in
`render.mjs`: every wedge was drawn inside out, so the ones on pages 1 to 6
look a little hollow. Those pages stay as uploaded; the next time one is
drawn again it comes out right.

The booths and the Grand Entrance (D-102, 105 items): the Ticket Booth, the
Snack Bar and their seven styles were drawn again from their Blender meshes
(pages 1 and 5), and the Grand Entrance took page 6's last cell. The three
pages wait for their upload (Andres's yes), so their ids are `""` and the
items on them show icons until then.
