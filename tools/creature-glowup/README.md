# Creature glow-up renders (headless Blender)

Scripts that build the 24 concept creatures from primitives and render the
reveal cards and lineups in [docs/creatures/GLOWUP.md](../../docs/creatures/GLOWUP.md),
[WAVE-2.md](../../docs/creatures/WAVE-2.md), [FUNNIER-PASS.md](../../docs/creatures/FUNNIER-PASS.md),
[WAVE-3.md](../../docs/creatures/WAVE-3.md), [WAVE-4.md](../../docs/creatures/WAVE-4.md) and [WAVE-5.md](../../docs/creatures/WAVE-5.md).
Concept art only: the meshes are far over the game's triangle budget.

| File | What it does |
| --- | --- |
| `glowup.py` | Materials, helpers and one builder per creature, on the shared skeleton pivots (hips, spine, neck, head, mouth, arms, legs, tail) |
| `render_job.py` | Reads `job.json`, builds the scene and renders: `cards` (one hero PNG and one `.blend` per creature) or `lineup` (all creatures to scale next to a 5-stud avatar, with size and triangle stats) |
| `run-blender.ps1` | Starts a new background Blender, writes `job.json`, waits for it to finish. Never touches a Blender window you have open |
| `compose.ps1` | Turns the renders into reveal cards, a labelled lineup and the before/after image (Windows PowerShell 5.1, System.Drawing) |
| `cards_text.json` | Names, rarity, gag word and one-line description for each card |
| `contact.ps1` | Quick review sheet of one pass (for checking, not for sharing) |
| `lowpoly_pellicano.py` | **Game-ready** Pellicano: low-poly parts on the brief's skeleton, UVs into one atlas, one skinned mesh, FBX export for Roblox, preview renders. Also builds live in an open Blender (`build_live`, `finish_live`) |
| `lowpoly_stellina.py` | **Game-ready** Muah Muah Stellina: the same method on her species sheet's joints plus a `Mouth` bone; the boa is one fluffy tube and the starfish bumps are painted. Renders a MUAH! pose test from bones alone (`poses`). Imports `lowpoly_pellicano.py` for its helpers and FBX export, so keep the two in the same folder |
| `paint_atlas.ps1` + `pellicano_atlas.json`, `stellina_atlas.json` | Paints the 1024 texture atlas a game-ready model uses (the JSON is the shared layout). Each section runs only when the layout has it: swatches, gradient strips, the Pellicano's stripes, slate, eye and medal, gradient regions with bumps, the heart lens |
| `lowpoly_tricheco.py` | **Game-ready** Glu Glu Tricheco (D-090): one smooth plush body with its bendy-straw tusks, and a second FBX with three rigid props (full cups, crumpled cups, ice cap) on the same texture, which it paints itself. Tests the BRAIN FREEZE pose and its middle key. Imports `lowpoly_pellicano.py` |
| `check_fbx.py` | Re-imports an FBX into an empty scene and reports meshes (every one in the file), triangles, bones, weights and embedded textures |
| `compose_gameready.ps1` | Concept vs game-ready preview sheet with a phone-size thumbnail. Defaults make the Pellicano's; `-Prefix`, `-Bones`, `-ConceptTris` and the label options make another creature's |
| `aura_mockup.py` | Legendary "epic aura" mock-up on the game-ready model: hero pose, projector-light pillar, floor glow, star sparkles, spinning film ring, Highlight-style gold outline (compositor), lights and bloom. Built live in an open Blender through the MCP add-on; every piece is named after the Roblox effect it stands for |
| `render_aura.py` | Opens a saved copy of the aura scene in a background Blender and renders stills from several angles plus a short orbit video (MP4) |
| `compose_aura.ps1` | Review sheet of the aura stills (hero + two angles) and a JPG of the hero still |
| `lowpoly_rare.py` | Shared by the smaller **game-ready** models: the plush body, the texture painter, parts, rig, checks and renders. Imports `lowpoly_pellicano.py`, so keep them in the same folder |
| `lowpoly_tarsio.py`, `lowpoly_opossum.py`, `lowpoly_volpe.py`, `lowpoly_scoiattolo.py` + `tarsio_atlas_v02.json`, `opossum_atlas_v02.json` | **Game-ready** Tarsio and Opossum (Rares, D-091), Volpe (Epic, D-092) and Scoiattolo (Epic, D-096; imports `lowpoly_volpe.py` too): build, paint, skin, export and render each one headless with `run-blender-own.ps1` |
| `check_normals.py`, `check_poses.py`, `guest_view.py`, `compose_guestview.ps1`, `compare_lod.ps1`, `compose_preview.ps1` | Checks and sheets for them: smooth shading after the FBX, parts crossing in the fox's and the squirrel's poses (every named piece against every other, for a model that lists its pieces), readability at guest size, two versions side by side, the preview card |

## Game-ready model (Pellicano v01)

```powershell
$w = "C:\path\to\creature-glowup"; $out = "$w\gameready\v02"   # new folder per version, never overwrite
& "$w\scripts\paint_atlas.ps1" -Layout "$w\scripts\pellicano_atlas.json" -Out "$out\Pellicano_Atlas_v02.png"
$job = @{ mode = "gameready"; version = "v02"; out = $out; atlas = "$out\Pellicano_Atlas_v02.png"; layout = "$w\scripts\pellicano_atlas.json"; export = $true; render = $true; res = 1000; samples = 64 } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\lowpoly_pellicano.py" -Job $job -TimeoutSec 600
$job = @{ fbx = "$out\Creature_Pellicano_v02.fbx"; out = "$out\fbx_check_v02.json" } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\check_fbx.py" -Job $job
& "$w\scripts\compose_gameready.ps1" -Dir $out -Version v02 -Concept "$w\renders\p3\cards\CiakCiakPellicano_card_p3.jpg"
```

The FBX uses Z Forward / Y Up, so Roblox coordinates are (-x, z, y) of Blender's: the mapping of the brief's pivot table.

## Game-ready model (Stellina v01)

Same steps; see [docs/creatures/STELLINA-GAMEREADY.md](../../docs/creatures/STELLINA-GAMEREADY.md).

```powershell
$w = "C:\path\to\creature-glowup"; $out = "$w\gameready\stellina\v02"   # new folder per version, never overwrite
& "$w\scripts\paint_atlas.ps1" -Layout "$w\scripts\stellina_atlas.json" -Out "$out\Stellina_Atlas_v02.png"
$job = @{ version = "v02"; out = $out; atlas = "$out\Stellina_Atlas_v02.png"; layout = "$w\scripts\stellina_atlas.json"; export = $true; render = $true; res = 1000; samples = 64; views = @("34", "front", "side", "back34", "card"); poses = @("muah") } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\lowpoly_stellina.py" -Job $job -TimeoutSec 600
$job = @{ fbx = "$out\Creature_Stellina_v02.fbx"; out = "$out\fbx_check_v02.json" } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\check_fbx.py" -Job $job
& "$w\scripts\compose_gameready.ps1" -Dir $out -Version v02 -Prefix Stellina -Bones 10 -ConceptTris 33488 -Concept "$w\renders\p5\cards\MuahMuahStellina_card_p5.jpg" -Title "Muah Muah Stellina - game-ready" -ConceptLabel "CONCEPT (funnier pass)" -PhoneText "still reads: heart shades, lips, boa"
```

Her previews use the Standard view transform: AgX bleaches saturated gold to beige. The pose test renders after the
`.blend` is saved, so the `.blend` and the FBX keep the rest pose.

## Aura mock-up (live, then headless renders)

In an open Blender with the MCP add-on, with the game-ready scene built (`build_live` + `finish_live`):

```python
import importlib.util, sys, bpy
spec = importlib.util.spec_from_file_location("pell_aura", r"<w>\scripts\aura_mockup.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
sc = bpy.data.scenes["Pellicano game-ready v01"]
m.hero_pose(sc); m.floor_and_ring(sc); m.lights(sc); m.sparkles(sc)
m.film_ring(sc, m.film_tile(r"<w>\aura\v01\FilmStrip_tile.png")); m.bloom(sc); m.silhouette_outline(sc, px=4)
```

Then save a copy (`bpy.ops.wm.save_as_mainfile(filepath=..., copy=True)`, new file name) and render it headless with
`render_aura.py` (see the job keys at the top of the script), then `compose_aura.ps1 -Dir <w>\aura\v01`.
Camera lens note: Blender's viewport "50 mm" frames like a 25 mm camera, so a 50 mm render camera needs
about twice the viewport's distance to show the same shot. The outline is drawn in the compositor from a
Cryptomatte mask (EEVEE has no object-index pass), so it is the outer silhouette only, like a Roblox Highlight.

## Run it (Windows, Blender from the Microsoft Store)

The Store build of Blender cannot be started from its install folder ("Access
is denied"), and it drops arguments after `--`. So the scripts start it through
the app alias `%LOCALAPPDATA%\Microsoft\WindowsApps\blender-launcher.exe` and
pass settings in `job.json` instead.

```powershell
$w = "C:\path\to\creature-glowup"   # folder with scripts\, renders\, blend\, before\
$job = @{ mode = "cards"; tag = "p4"; res = 1200; samples = 128; out = "$w\renders\p4"; blend = "$w\blend\p4" } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\render_job.py" -Job $job -TimeoutSec 600
$job = @{ mode = "lineup"; tag = "p4"; res_x = 3600; res_y = 1000; samples = 128; exposure = 0.55; out = "$w\renders\p4"; blend = "$w\blend\p4" } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\render_job.py" -Job $job -TimeoutSec 600
& "$w\scripts\compose.ps1" -Tag p4 -PassLabel "glow-up pass 4" -Root $w
```

- Use a new `tag` for every pass so nothing is overwritten.
- `compose.ps1` expects the old PR #35 images in `before\` for the BEFORE insets.
- Cycles uses the GPU (OptiX) when there is one. 8 cards take a few minutes on an RTX 3060 laptop.

## Wave 2 concepts (2026-12-09)

Four more builders in `glowup.py`: `build_coccinella`, `build_opossum`, `build_volpe` and `build_formichiere` (ids `PlinPlinCoccinella`, `BuBuOpossum`, `MahMahVolpe`, `SlurpSlurpFormichiere`, listed in `WAVE2`; `ORDER_ALL` is the 12-creature lineup order). New helpers: `strip()` lays flat panels along a smooth path (the ticket tail, the red carpet), `settle()` drops a posed body onto the floor (the opossum playing dead), plus `star_pts()`, `on_ellipsoid()`, `facing()` and `facing_front()`.

A builder can return `"exposure"` for its card; a lineup job can pass `"ids"`; `compose.ps1 -NoBeforeAfter` skips the before/after sheet; a creature with `"wave"` and no `"before"` in `cards_text.json` gets a NEW badge instead of the BEFORE inset.

```powershell
$job = @{ mode = "cards"; tag = "p4"; only = @("PlinPlinCoccinella", "BuBuOpossum", "MahMahVolpe", "SlurpSlurpFormichiere"); res = 1100; samples = 96; out = "$w\renders\p4"; blend = "$w\blend\p4" } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\render_job.py" -Job $job
$ids = @("CiakCiakPellicano", "OcchioOcchioTarsio", "RonfRonfBradipo", "ClicClicLucciola", "BeBePecorcorn", "PlinPlinCoccinella", "BuBuOpossum", "TadaTadaFalena", "HopHopScoiattolo", "MahMahVolpe", "MuahMuahStellina", "SlurpSlurpFormichiere")
$job = @{ mode = "lineup"; tag = "p4"; ids = $ids; res_x = 4800; res_y = 1350; samples = 96; out = "$w\renders\p4"; blend = "$w\blend\p4" } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\render_job.py" -Job $job
& "$w\scripts\compose.ps1" -Tag p4 -PassLabel "wave 2" -Root $w -NoBeforeAfter
```

A card takes about 5 seconds on the GPU, the 13-figure lineup about 35.
## Funnier pass on wave 1 (2026-12-09)

`FUNNIER = True` in `glowup.py` gives each wave-1 served card a second comic beat (spiral eyes, a snot bubble, a rose, a signed photo, and so on) and swaps Pecorcorn's popcorn-bucket hat for a butter pat. A job with `"funnier": false` rebuilds the pass-3 look exactly. Helpers: `spiral_eye()`, `orbit_stars()`, `rose()`, `kiss_print()`, `clear_mat()` (see-through, for bubbles), `speed_arc()`. Renders and scenes for this pass use the tag `p5`:

```powershell
$job = @{ mode = "cards"; tag = "p5"; only = @("OcchioOcchioTarsio", "RonfRonfBradipo", "ClicClicLucciola", "BeBePecorcorn", "TadaTadaFalena", "HopHopScoiattolo", "MuahMuahStellina"); res = 1100; samples = 96; out = "$w\renders\p5"; blend = "$w\blend\p5"; funnier = $true } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\render_job.py" -Job $job
& "$w\scripts\compose.ps1" -Tag p5 -PassLabel "funnier pass" -Root $w -NoBeforeAfter
```

## Wave 3 and the funnier wave 2 (2026-12-09)

Four more builders: `build_lemure`, `build_mantide`, `build_binturong` and `build_geco` (ids `SsstSsstLemure`, `ZapZapMantide`, `PufPufBinturong`, `GrrGrrGeco`, listed in `WAVE3`; `ORDER_ALL` is now the 16-creature lineup order). New helpers: `chevron_eye()` (a squeezed-shut `>` `<` eye), `plus_marker()` (a flat `+` tracking marker), `keyed_mat()` (a holdout: the card shows through, with a thin green fringe), `scan_mat()` (a see-through sheet of light that fades to its rim), `fuzzy_sock()` (a furry mic windscreen of round tufts), `rim_mat()` (fur that turns grey at the silhouette) and `catmull()` (points along a smooth curve, so a tube follows its path exactly). `ZAP_CUTOUT = False` brings back the Mantide's first card, where the keyed-out half shows deep space (`space_mat()`) instead of a hole. The `FUNNIER` switch now also covers wave 2 (the blown bulb, the peeking eye, the hanky, the popcorn slurp, and the Formichiere's tux lapels, gold toe claws and hair-flag tail); `"funnier": false` rebuilds the wave-2 look of D-050.

`render_job.py` now frames cards on the real mesh of curve objects (tubes): Blender 5.x pads a curve's bound box, so thin parts such as antennae made the camera back off and the creature looked small in its card.

```powershell
$ids8 = @("PlinPlinCoccinella", "BuBuOpossum", "MahMahVolpe", "SlurpSlurpFormichiere", "SsstSsstLemure", "ZapZapMantide", "PufPufBinturong", "GrrGrrGeco")
$job = @{ mode = "cards"; tag = "p6"; only = $ids8; res = 1100; samples = 96; out = "$w\renders\p6"; blend = "$w\blend\p6"; funnier = $true } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\render_job.py" -Job $job
$all = @("CiakCiakPellicano", "OcchioOcchioTarsio", "RonfRonfBradipo", "ClicClicLucciola", "BeBePecorcorn", "PlinPlinCoccinella", "BuBuOpossum", "PufPufBinturong", "TadaTadaFalena", "HopHopScoiattolo", "MahMahVolpe", "SsstSsstLemure", "ZapZapMantide", "MuahMuahStellina", "SlurpSlurpFormichiere", "GrrGrrGeco")
$job = @{ mode = "lineup"; tag = "p6"; ids = $all; res_x = 6400; res_y = 1500; samples = 96; out = "$w\renders\p6"; blend = "$w\blend\p6"; funnier = $true } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\render_job.py" -Job $job
& "$w\scripts\compose.ps1" -Tag p6 -PassLabel "wave 3 + funnier wave 2" -Root $w -NoBeforeAfter
```

The 8 cards take about 40 seconds on the GPU, the 17-figure lineup about 50. The Mantide's cut-out lives in the hero PNG's alpha: `render_job.py` renders on a transparent film and `compose.ps1` puts the card behind it.

## Wave 4 (2026-12-23)

Four more builders: `build_lontra`, `build_scarabeo`, `build_pipistrello` and `build_tricheco` (ids `FiuFiuLontra`, `TonfTonfScarabeo`, `OpsOpsPipistrello`, `GluGluTricheco`, listed in `WAVE4`; `ORDER_ALL` is now the 20-creature lineup order). `build_canguro` and `build_criceto` (a kangaroo and a hamster) were dropped because Steal a Brainrot already has both animals; they stay in the file, listed in `DROPPED`, so their cards can still be rebuilt. `film_ribbon()` lays a strip of film (dark panels, lit frames, sprocket holes) along a path as three meshes: the beetle's unspooled film. New helpers: `lathe()` (revolves a radius/height profile into a cup, bucket or bottle; its `warp(r, z, angle)` callback moves each vertex, and a warped lathe is flat-shaded so the dents read), `crumple()` (a warp that pinches a cup into lobes: the walrus's sucked-flat slushies), `membrane()` (a thin skin through a ring of points: the bat's open wing), `holed_disc()` (the film reel with its round cut-outs), `box_batch()` (many boxes in one mesh: the film frames and sprocket holes), `frame_zx()`, `music_note()`, `snowflake()`, `ice_crystal()` and `icicle()`. `compose.ps1` gives gags longer than 7 letters a smaller font, so "GLU GLU!" fits its burst.

```powershell
$ids4 = @("FiuFiuLontra", "TonfTonfScarabeo", "OpsOpsPipistrello", "GluGluTricheco")
$job = @{ mode = "cards"; tag = "p7"; only = $ids4; res = 1100; samples = 96; out = "$w\renders\p7"; blend = "$w\blend\p7"; funnier = $true } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\render_job.py" -Job $job
$all = @("CiakCiakPellicano", "OcchioOcchioTarsio", "RonfRonfBradipo", "ClicClicLucciola", "BeBePecorcorn", "PlinPlinCoccinella", "BuBuOpossum", "PufPufBinturong", "FiuFiuLontra", "TonfTonfScarabeo", "TadaTadaFalena", "HopHopScoiattolo", "MahMahVolpe", "SsstSsstLemure", "ZapZapMantide", "OpsOpsPipistrello", "MuahMuahStellina", "SlurpSlurpFormichiere", "GrrGrrGeco", "GluGluTricheco")
$job = @{ mode = "lineup"; tag = "p7"; ids = $all; res_x = 7800; res_y = 1500; samples = 96; out = "$w\renders\p7"; blend = "$w\blend\p7"; funnier = $true } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\render_job.py" -Job $job
& "$w\scripts\compose.ps1" -Tag p7 -PassLabel "wave 4" -Root $w -NoBeforeAfter
```

The 4 cards take about 25 seconds on the GPU, the 21-figure lineup about 60 to 70.

## Wave 5 (2026-12-23)

Four more builders: `build_fregata`, `build_scinco`, `build_alpaca` and `build_iena` (ids `CiompCiompFregata`, `BleahBleahScinco`, `BoingBoingAlpaca`, `AhAhIena`, listed in `WAVE5`; `ORDER_ALL` is now the 24-creature lineup order). New helpers: `screen_axes()` (the screen's right and up for a card camera, so props stick out where they read) and `blade_W()` (lays a `prism()` along a direction with its flat side to the camera: hearts, gum bits), `posed()` (where a rest-pose point ends up after posing), `spot_on()` and `spots_on_path()` (flat spots on an ellipsoid or along a tube: the hyena), `droplet()` (tears and sweat), `sag_strand()` (a sagging string of gum), `patch()` (a smooth skin laid on an ellipsoid with a torn or wavy edge: the gum on the frigatebird's face and its torn pouch), `feather_pts()` and `scalloped_wing()` (feather and bird-wing outlines), `scale_mat()` (glossy reptile skin: optional bands, a Voronoi line round every scale and a little bump), `loft()` (a flat body swept along a path: the skink's tongue) and `fleece()` (a core ellipsoid covered in puffs: the alpaca; it adds hundreds of parts, so it is for concept renders only). `compose.ps1` reads an optional `gag_size` per card from `cards_text.json`, for gags of wide letters ("AHAHAH!" uses 42); the other cards keep the automatic size.

```powershell
$ids5 = @("CiompCiompFregata", "BleahBleahScinco", "BoingBoingAlpaca", "AhAhIena")
$job = @{ mode = "cards"; tag = "p8"; only = $ids5; res = 1100; samples = 96; out = "$w\renders\p8"; blend = "$w\blend\p8"; funnier = $true } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\render_job.py" -Job $job
$all = @("CiakCiakPellicano", "OcchioOcchioTarsio", "RonfRonfBradipo", "ClicClicLucciola", "BeBePecorcorn", "PlinPlinCoccinella", "BuBuOpossum", "PufPufBinturong", "FiuFiuLontra", "TonfTonfScarabeo", "CiompCiompFregata", "BleahBleahScinco", "TadaTadaFalena", "HopHopScoiattolo", "MahMahVolpe", "SsstSsstLemure", "ZapZapMantide", "OpsOpsPipistrello", "BoingBoingAlpaca", "MuahMuahStellina", "SlurpSlurpFormichiere", "GrrGrrGeco", "GluGluTricheco", "AhAhIena")
$job = @{ mode = "lineup"; tag = "p8"; ids = $all; res_x = 9400; res_y = 1500; samples = 96; out = "$w\renders\p8"; blend = "$w\blend\p8"; funnier = $true } | ConvertTo-Json -Compress
& "$w\scripts\run-blender.ps1" -Script "$w\scripts\render_job.py" -Job $job
& "$w\scripts\compose.ps1" -Tag p8 -PassLabel "wave 5" -Root $w -NoBeforeAfter
```

The 4 cards take about 40 seconds on the GPU, the 25-figure lineup about 90.
