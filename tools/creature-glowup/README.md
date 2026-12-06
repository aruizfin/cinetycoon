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
