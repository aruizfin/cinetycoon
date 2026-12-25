# film-render: look at a film before Studio

Plays the films in `src/shared/FilmReels.luau` through the game's own drawing
code (`src/client/Ui/FilmPlayer.luau`) in Lune, then draws the shapes it made
in Chromium the way Roblox lays out a SurfaceGui. Use it to see a new or
changed film frame by frame without opening Studio (docs/32-MORE-FILMS.md
section 5).

| File | What it does |
| --- | --- |
| `host.luau` | Loads the real FilmPlayer with stand-ins for `game`, `require` and the Roblox types (from `@lune/roblox`). `tests/FilmShapes.spec.luau` uses it too |
| `export.luau` | Plays films and writes the GUI tree of each frame asked for as JSON |
| `render.mjs` | Draws that JSON with Playwright's Chromium: contact sheets, single frames or a video (ffmpeg) |
| `fetch-fonts.sh` | Downloads the open fonts the films' lettering uses (Roblox's own, or the nearest open one) |

## Use

From the repo root, with Lune, Node, Playwright and (for videos) ffmpeg:

```
bash tools/film-render/fetch-fonts.sh                     # once per machine
lune run tools/film-render/export /tmp/frames.json        # every film: title card, 4 frames a scene, every FilmMoments moment
node tools/film-render/render.mjs /tmp/frames.json /tmp/out sheet

lune run tools/film-render/export /tmp/one.json "Captain Shush" all
node tools/film-render/render.mjs /tmp/one.json /tmp/out video
```

`export`'s third argument picks the times: `sheet` (default), `all` (every
frame at 15 fps) or a list of seconds such as `8.2,12.6,21.2`. The second
picks one film by title, or `*` for all of them.

## Limits

It is a preview, not Roblox: text sizes, strokes and fonts are close, not
exact (Roblox's Arcade is drawn with Press Start 2P, Antique with Balthazar,
GothamBlack with Montserrat). Check the real thing in Studio before a merge.
