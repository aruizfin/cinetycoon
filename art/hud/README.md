# HUD art (D-104)

The small 3D objects the interface is made of: 64 icons and 38 pieces
(buttons, cards, frames, the lit sign, tags, bars, bulbs, speech bubbles).
Each one is modelled in code in Blender, lit by the same lamps and shot by the
same camera, so they look like they came out of one prop cupboard. All
original. What each piece means and how the game uses it:
[docs/14-UI-STYLE.md](../../docs/14-UI-STYLE.md).

![Every icon and every piece with its name](preview.jpg)

| What | Where |
| --- | --- |
| The icons' 4 pages, for upload | [art/icons/atlas](../icons/atlas) `icons-6.png` to `icons-9.png` (1024 x 1024, 4 x 4 cells of 256 px), listed in its `index.json` |
| The pieces' page, for upload | `skin/skin.png` (1024 x 1024), listed in `skin/index.json`: where a piece is, the soft shadow round it, and the ends that never stretch |
| The tools | `tools/`, see below |

| Tool | What it does |
| --- | --- |
| `kit3d.py` | The workshop: colours, materials (enamel, brass, velvet, card, popcorn), shapes (box, lathe, slab, tube, words), the lamps and the camera |
| `props.py`, `props_more.py` | One function per icon |
| `parts.py` | One function per piece, seen flat from the front |
| `render.py`, `render_parts.py` | Render icons, render pieces |
| `finish.py` | Gives an icon the thin plum outline and soft shadow the key art's creatures have |
| `pack.py` | Puts the finished pictures on the pages and writes both `index.json` files |
| `preview.py` | Draws the picture above |

## Setting it up

Blender's own Python module does the rendering, so no Blender window opens:

```text
python3 -m venv hud-venv
hud-venv/bin/pip install bpy numpy pillow scipy scikit-image
```

Three free fonts from Google Fonts (Open Font License or Apache) are used for
the words **on** a prop, like "NOW" and "2x". They are not in the repo: save
`LuckiestGuy-Regular.ttf`, `Fredoka.ttf` and `Oswald.ttf` in
`art/hud/tools/fonts/`, or point `HUD_FONTS` at the folder that has them. The
words on the screen itself are Roblox's own fonts (`src/shared/Fonts.luau`).

## Making the pictures

From the repo root:

```text
python art/hud/tools/render.py /tmp/hud/props            every icon (or add names: ... star coin)
python art/hud/tools/finish.py /tmp/hud/props /tmp/hud/final
python art/hud/tools/pack.py icons /tmp/hud/final

python art/hud/tools/render_parts.py /tmp/hud/parts      every piece (or add names)
python art/hud/tools/pack.py skin /tmp/hud/parts         also prints the lines for Logic/Skin

python art/hud/tools/preview.py                          art/hud/preview.jpg
```

`pack.py` writes every page again, so it needs every icon (or every piece) in
its folder, not only the one you changed.

## Changing or adding one

**An icon**

1. Write a function for it in `props_more.py` and add it to `MORE` with its
   camera. Build it from the shapes and materials in `kit3d.py`: no flat
   drawings, no text except on a real sign, and make it readable at 30 px (big
   shapes, two or three colours, one clear silhouette).
2. Put its name in `PAGES` in `pack.py`. Pages 6 to 9 are full, so the next
   new icon starts page 10, or takes the place of one the game no longer uses.
3. Render, finish, pack. Add the same cell to `IconAtlas.CELLS`
   (`src/shared/Logic/IconAtlas.luau`).
4. Upload the page that changed (below) and run `lune run tests/run`: the
   tests compare the code with `index.json`.

**A piece**

1. Write it in `parts.py` and add it to `PARTS`: its size, how far it leans
   back, and its slice, the ends that must keep their shape. Between them
   it has to be plain, or it will smear when Roblox stretches it.
2. Render, then `pack.py skin`. It prints every line of `Skin.PIECES`
   (`src/shared/Logic/Skin.luau`): copy **all** of them, since a new piece can
   move the others on the page.
3. If the piece has a plain look too (it should), add it to `Theme.Plates`.

## Uploading

A page goes to the game's Roblox group as an **Image** (not a Decal: a
Decal's id points at another picture). Its id goes in `IconAtlas.PAGES` or
`Skin.PAGE` as `rbxassetid://<id>`. A changed page is a new upload with a new
id. While an id is `""` the game draws the older flat icons
([art/icons](../icons/README.md)) and plain shapes instead, so nothing breaks
before the upload.

Uploads need Andres's yes.
