# Blender brief: Ciak Ciak Pellicano (final model)

**For:** whoever models it (Andres or the friend). **Tag:** [Release], or
[MVP] if there is time: the blocky version already works in game, so the
Blender model is polish, not a blocker.
**Estimate:** 12 to 20 hours for a first creature (model 4 to 6, texture 2 to
4, rig and weights 3 to 5, animations 3 to 5).
Design and reasons: [PELLICANO-DESIGN.md](PELLICANO-DESIGN.md). Pipeline
basics (scale test, export settings, versioning):
[../03-ART-PIPELINE.md](../03-ART-PIPELINE.md).

![Turnaround of the blocky version: match these proportions](img/pellicano-turnaround.png)

## 1. What to deliver

| File | Where |
| --- | --- |
| `Pellicano_v01.blend` (new `_v02`, `_v03` per change, never overwrite) | Drive: `01 Art/Creatures/Pellicano/` |
| `Creature_Pellicano_v01.fbx` (mesh + armature, no animation) | Same folder |
| `Pellicano_Idle.fbx`, `_Walk`, `_Sit`, `_Munch`, `_Snap`, `_Honk` (one animation each) | Same folder, `Animations/` |
| A 1024 x 1024 PNG texture (512 is fine) | Embedded in the FBX |
| 3 screenshots: front, side, 3/4 | Same folder, for the PR |

## 2. Look

- **Keep the blocky charm, round the edges.** Chunky low-poly: a pear-shaped
  body, an S-curved neck, a slightly bigger head than real life (cartoon), a
  long flat box beak. Small bevels on the beak so it still reads as a
  clapperboard. No realistic feathers: a few big feather "steps" at the wing
  tips and tail.
- **The beak is the logo.** Upper beak = clapper stick with **diagonal**
  black and white stripes (the blocky version uses straight ones because
  Parts can't do diagonals). Lower beak and pouch = the black slate with chalk
  writing on both sides: **"CIAK!"** big, **"SCENA 1 - CIAK 15"** small,
  hand-drawn style. Orange hook at the tip.
- **Face:** eyes on the sides, set forward so you see both in a 3/4 view, an
  orange bare-skin patch round each eye, black slanted brows (a serious
  director), no mouth other than the beak.
- **Props on the body:** red beret tilted to one side (with the little stem),
  gold film-reel medallion on a thin gold chain.
- **Colours:** use the palette in [PELLICANO-DESIGN.md](PELLICANO-DESIGN.md)
  section 4, exactly (hex values), so it matches the lighting and the gold
  nametag.

## 3. Size and proportions (match the blocky version)

Measured in **studs**, standing on the floor, facing **-Y in Blender** (front
view), which is -Z (forward) in Roblox. Convert with the "1 m = ___ studs"
number from the pipeline scale test.

| Part | Size (studs) | Top of it, from the floor |
| --- | --- | --- |
| Whole creature | 7.95 tall, 4 wide (wings), 8.7 long (tail to beak tip) | 7.95 (beret stem) |
| Legs | 0.45 thick, hip joint at 2.4 | 2.4 |
| Feet | 1.0 wide, 1.3 long, mostly under the leg: toe 0.85 in front of the hip joint, heel 0.45 behind | 0.25 |
| Body (hips + chest) | 3.2 wide, 3.4 deep at the bottom; 2.8 at the chest | 5.3 |
| Neck | 1 thick, from 5.0 to 6.4 | 6.4 |
| Head | 1.5 wide, 1.3 tall, 1.7 deep | 7.4 |
| Beak | 1.3 wide, 3.5 long; slate 1.3 deep below it | 6.7 |
| Wings | 0.4 thick, 2.4 tall, 2.2 deep, hanging at the sides | 5.1 |

Seated, the bottom of the body must rest on the seat cushion when the root is
1.6 studs above it (GuestNpcs `SIT_HEIGHT`).

## 4. Budget

| Thing | Budget |
| --- | --- |
| Triangles | **under 5,000** (aim for 3,000 to 4,000) |
| Meshes | One skinned mesh; the beret and medallion can be part of it |
| Material and texture | One material, one 1024 x 1024 texture (or palette swatches + painted beak) |
| Bone influences | Max 4 per vertex, weights normalized |

## 5. Skeleton: use these exact bone names

Every creature uses this skeleton (one set of animations for all species).
The names and pivots are the same as the blocky version's joints, so the code
and the animations line up.

| Bone | Parent | Pivot (x, y-up, z-forward-is-minus), studs | Weights |
| --- | --- | --- | --- |
| `Root` | none | 0, 0, 0 (on the floor) | none |
| `Hips` | Root | 0, 3.2, 0 | Lower body, tail base |
| `Spine` | Hips | 0, 3.9, 0 | Chest, medallion, chain |
| `Neck` | Spine | 0, 5.1, -0.9 | Neck |
| `Head` | Neck | 0, 6.2, -1.0 | Head, beret, eyes, **slate (100%, rigid)** |
| `Mouth` | Head | 0, 6.55, -1.9 | **Clapper stick and hook (100%, rigid)** |
| `LeftArm`, `RightArm` | Spine | -1.6 / 1.6, 5.0, -0.1 | Wings |
| `LeftLeg`, `RightLeg` | Hips | -0.8 / 0.8, 2.4, 0.3 | Legs and feet |
| `Tail` | Hips | 0, 3.4, 2.0 | Tail feathers |

Rules from the pipeline: `Root` at the origin, transforms applied (Ctrl+A >
All Transforms), no leaf bones on export. In game, the invisible
HumanoidRootPart sits where `Hips` starts (3.2 studs up). The clapper stick
and slate are **rigid** (100% one bone): a bending clapperboard looks broken.

## 6. Animations

Same timings as the code version, so the "CIAK!" sound and effects still land
on the slam. 30 fps.

| Animation | Length | Loop | Key moments |
| --- | --- | --- | --- |
| Idle | 2 s | Yes | Breathing; slow look left, hold, look right |
| Walk | 0.6 s (one full stride) | Yes | Waddle: body rolls 8 degrees each step, legs swing 25 degrees each way, head bobs twice, wings slightly out. Lift the body just enough (up to about 0.15 studs) that no sole goes through the floor |
| Sit | 2 s | Yes | Body down 0.6 studs, legs forward 80 degrees, leaning back, looking up |
| Munch | 1.2 s | No | Three small beak chomps |
| Snap | 0.6 s | No | Beak open by frame 5 (0.18 s), hold to frame 9, **slam on frame 11 (0.36 s)**, small bounce |
| Honk | 1.4 s | No | Head up, beak open and fluttering, wings spread wide, back down from 1.0 s |

Publish each animation **to the group** from Studio's Animation Editor, then
paste the IDs in the PR. Until then the code animates the joints itself.

## 7. Into Studio

1. **Import 3D** the FBX; check size against an avatar (a bit over 1.5x as
   tall) and that it stands on the floor.
2. Name the Model `CiakCiakPellicano` and put it in
   `ReplicatedStorage > Assets > Creatures`.
3. Add Attachments named `BeakTip` (beak tip), `AboveHead` (1.6 studs above
   the head) and `ChestFx` (front of the chest): the effects come out of them.
4. Open a PR (or ask Claude) to switch `Creatures.build` from the blocky parts
   to this model and to play the published animations. That is a small code
   change: the nametag, popcorn and effects need points on the new model.

## 8. Done when

- [ ] Under 5,000 triangles, one material, texture 1024 or less
- [ ] Bone names and pivots match the table above
- [ ] Stands on the floor at 1.6x avatar height; seated, it rests on the cushion
- [ ] Clapperboard reads at phone distance: stripes, slate, "CIAK!"
- [ ] Six animations published to the group, IDs in the PR
- [ ] Screenshots in the PR next to the blocky version
