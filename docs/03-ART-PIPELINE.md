# 03. Art pipeline: Blender, creatures and "cool graphics"

## What "cool graphics" means on Roblox

Most players are on phones. Games that look great on Roblox get there with
**strong style, good lighting and juicy effects**, not with heavy models. A
cinema is perfect for this: dark rooms, glowing screens, neon signs.

**Our look (PROPOSED):** stylized, colourful, chunky low-poly. "Toy cinema at
night": warm lobby, neon signage, dark auditoriums lit by the screen, a
normal Roblox-avatar crowd, and loud creature stars with big readable
silhouettes. Blender work is for the creatures (Rare and up) and props only.

### The lighting recipe (in Studio)

| Setting | Where | Suggested start |
| --- | --- | --- |
| Lighting technology | Lighting > Technology | **Future** (best quality; Roblox scales it down on weak phones) |
| Atmosphere | Insert into Lighting | Density 0.3, warm colour, for depth |
| Bloom | Insert into Lighting | Intensity 0.6, Size 24, Threshold 1.5, makes neon glow |
| ColorCorrection | Insert into Lighting | Saturation 0.1, Contrast 0.1 |
| Neon signs | Parts with Neon material | Plus a few PointLights, not dozens |
| The screen | SurfaceGui on the screen part | Animated flipbook images of our fictional films |
| Popcorn, coins, sparkles | ParticleEmitters | Short bursts on every sale = game feel |

Make a "lighting preset" Model once and reuse it, so every room matches.

### Budgets that keep phones smooth

| Thing | Budget |
| --- | --- |
| Creature mesh | under **5,000 triangles** (Roblox hard limit is 20,000 per mesh) |
| Prop (seat, popcorn machine) | under 1,500 triangles; reuse one seat model everywhere |
| Textures | **1024 x 1024 max** (Roblox downsizes larger ones); 512 for props |
| Materials | Prefer one shared colour palette texture for many props |
| Lights | A handful of PointLight / SurfaceLight per room, no shadows on small lights |
| Guests on screen | Test with 40 guests on a phone; cap per plot if it drops below 30 FPS |

## Blender to Roblox, step by step

### 1. Set up the scene once

- Fix a scale and never change it: import a test cube 1 m tall into Studio,
  note how many studs tall it is, and write it here: **1 m = ____ studs**.
  A creature should be about 4 to 6 studs tall, close to a Roblox avatar, so
  both fit the same seats.
- Model facing **-Y** in Blender (front view), standing on the origin.
- Apply all transforms before export: **Ctrl+A > All Transforms**.

### 2. Model and texture

- Low-poly, chunky shapes, clean silhouettes. Readable from far away on a phone.
- UV unwrap, paint or use a palette texture. Keep it to **one material per
  creature** if possible.

### 3. Rig (creatures only)

- Use **one shared skeleton for every species** (same bone names, same
  hierarchy). One set of animations then works for all species. This is the
  most important art decision for our scope (Decision D-008).
- Root bone at 0, 0, 0; bones with scale 1 and rotation 0, transforms frozen.
- Max **4 bone influences per vertex** (Roblox limit). Normalize weights.
- Skeleton (used by the code since D-025): Root > Hips > Spine > Neck > Head;
  Hips > LeftLeg, RightLeg, Tail; Spine > LeftArm, RightArm; Head > Mouth
  (beak or jaw). Tail and Mouth are optional; every species walks upright,
  cartoon style. Short, stubby limbs hide animation flaws. Bone names and
  pivots for the first species: [creatures/PELLICANO-BLENDER-BRIEF.md](creatures/PELLICANO-BLENDER-BRIEF.md).

### 4. Export FBX (Roblox's recommended settings)

File > Export > FBX:

- Path Mode: **Copy**, and click the box icon to **Embed Textures**
- Transform > Apply Scalings: **FBX Units Scale**
- Armature: **untick "Add Leaf Bones"**
- Bake Animation: **off** for models; **on** only when exporting an animation
- Export selected objects only; name the file `Creature_Pellicano_v01.fbx`

### 5. Import into Studio

- Home or Avatar tab > **Import 3D** > pick the FBX.
- Check the preview: size, textures, no warnings. Rigged models come in as a
  Model with bones.
- Put it in `ReplicatedStorage > Assets > Creatures` (or Props). Name it
  clearly. The code finds assets by these names.
- Tag props that code uses (for example a counter part gets the
  `TicketCounter` tag with the Tag Editor). **Tag parts and models, never
  scripts.**

### 6. Animations

Common guests are Roblox avatars and use Roblox's default animations. Every
creature species needs the same set, made once on the shared skeleton:

| Animation | Tag | Used when |
| --- | --- | --- |
| Idle | [MVP] | Waiting in line |
| Walk | [MVP] | Moving |
| Sit | [MVP] | Watching the film |
| Eat | [MVP] | Has a snack during the film |
| Cheer / Scared / Laugh | [Release] | Film reactions by genre |
| Angry | [Release] | Waited too long |

Animate in Blender and import through Studio's **Animation Editor**
(import from FBX), or animate directly in the Animation Editor. Publish each
animation **to the group**, otherwise it will not play in the group's game.

### 7. Versioning art

- `.blend` source files live in the team's [Google Drive folder](https://drive.google.com/drive/folders/1TUfICKCJCiGsHO9CDvnmysoaFq2WDmuq), under 01 Art: `Art/Creatures/Pellicano/Pellicano_v03.blend`.
  Never overwrite: save a new `_v04`.
- In Studio, the place history (File > Version History) records map and model
  changes. Write a line in CHANGELOG.md when a new model goes in.

## Creature species sheet (Andres keeps this current)

Commons are Roblox avatars, so this sheet starts at Rare. Full roster ideas
are in GAME_VISION.md section 6; the proposed wave 1 (D-038), with design
cards and concept sheets, is in [creatures/ROSTER.md](creatures/ROSTER.md).

| Species | Tier | Look | Favourite genre | Favourite snack | Quirk | Tag |
| --- | --- | --- | --- | --- | --- | --- |
| [Ciak Ciak Pellicano](creatures/PELLICANO-DESIGN.md) | Legendary | Pelican whose beak is a clapperboard; red beret, gold film-reel medallion | Action | Nachos | Snaps "CIAK!" when served; [Release]: scoops up the trash in its row, startling nearby guests | [MVP] (blocky version in code; Blender model: [brief](creatures/PELLICANO-BLENDER-BRIEF.md)) |
| | Rare | | | | | [Release] |
| | Epic | | | | | [Release] |
