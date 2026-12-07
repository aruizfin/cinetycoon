# Creature glow-up renders (headless Blender)

Scripts that build the 8 concept creatures from primitives and render the
reveal cards and lineups in [docs/creatures/GLOWUP.md](../../docs/creatures/GLOWUP.md).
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
| `paint_atlas.ps1` + `pellicano_atlas.json` | Paints the 1024 texture atlas the game-ready model uses (the JSON is the shared layout) |
| `check_fbx.py` | Re-imports an FBX into an empty scene and reports meshes, triangles, bones, weights and embedded textures |
| `compose_gameready.ps1` | Concept vs game-ready preview sheet with a phone-size thumbnail |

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
