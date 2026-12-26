# Mah Mah Volpe: game-ready model v01

**Status:** in the game's code (D-094), built early: [In the game](#in-the-game-d-094)
below. Tag: [Release]. The Epic critic fox ([WAVE-2.md](WAVE-2.md)) with the
second beat of its joke from [FUNNIER-PASS.md](FUNNIER-PASS.md).

Imported into Studio on 2026-12-25 (23:22 UTC), on Andres's yes (the card
"Upload all three"): the four meshes and the texture are on Roblox, private to
the game's group, not for sale.

![The game model from four sides](img/gameready/Volpe_v01_preview.jpg)

![Face, MAH!, the secret sniffle and seated](img/gameready/Volpe_v01_poses.jpg)

The FBX files, texture and .blend stay out of Git. They are on the laptop in
`creature-glowup/gameready/volpe/v01/`, not on Drive yet.

## What it is

The critic fox: ears that are rating cards (five gold stars on one, one of
five on the other), red beret, gold monocle, striped scarf, pencil, notepad.
One skinned mesh on the creature bone set, plus three small props that follow
a bone.

| File | What |
| --- | --- |
| `Creature_Volpe_v01.fbx` | The fox, skeleton, texture embedded, no animation |
| `Volpe_Props_v01.fbx` | `Notepad`, `Loved`, `Hanky`, same texture |
| `Volpe_Atlas_v01.png` | The one 1024 x 1024 texture all four meshes use |
| `Volpe_v01.blend` | Source scene (new `_v02` per change, never overwrite) |
| `specs_v01.json` | Every number on this page, machine-readable |
| `tools/creature-glowup/lowpoly_volpe.py` | Builds, paints, skins, exports and renders it |
| `tools/creature-glowup/check_poses.py` | Poses the exported files with the keys below and looks for parts crossing |

## Numbers

| Check | Limit | v01 |
| --- | --- | --- |
| Triangles | Epic under 3,000 | 2,671 at rest, 2,943 in the sniffle |
| Meshes | | fox 2,647; `Notepad` 24, `Loved` 224, `Hanky` 48 |
| Material and texture | one, 1024 | one, 1024 |
| Weights | max 4 per vertex | max 2 |
| Size | Epic 5 to 7.5 tall, 5.2 wide at most | 6.29 tall, 3.32 wide, 4.41 deep; 5.33 wide in the shrug, without the notepad |

## Skeleton

Roblox model coordinates, origin = feet, front = -Z. Same names and parents
as the Pellicano and the walrus.

| Bone | Parent | Pivot |
| --- | --- | --- |
| `Root` | none | 0, 0, 0 |
| `Hips` | `Root` | 0, 1.6, 0 |
| `Spine` | `Hips` | 0, 2.1, 0 |
| `Neck` | `Spine` | 0, 3.3, -0.1 |
| `Head` | `Neck` | 0, 3.8, -0.18 |
| `Mouth` | `Head` | 0, 3.495, -0.985 |
| `LeftArm` | `Spine` | -0.72, 2.98, -0.14 |
| `RightArm` | `Spine` | 0.72, 2.98, -0.14 (carries the pencil) |
| `LeftLeg` | `Hips` | -0.42, 1.5, 0 |
| `RightLeg` | `Hips` | 0.42, 1.5, 0 |
| `Tail` | `Hips` | 0, 1.75, 0.55 |

Bone frames are expected to come in as the Pellicano's did: turned 180
degrees about Y. Every `Transform` below is already in the bone's own axes.

| Attachment | Under | Position there | For |
| --- | --- | --- | --- |
| `BeakTip` | `Mouth` | 0, 0.138, 0.809 | front of the mouth |
| `AboveHead` | `Head` | 0, 2.985, 0 | above the ears |
| `ChestFx` | `Spine` | 0, 0.5, 0.95 | in front of the belly |
| `PencilTip` | `RightArm` | 0.405, -1.581, 1.608 | the stars fly off here |
| `EarStars` | `Head` | -0.996, 1.737, 0.199 | the one-star ear, for a sparkle |

## MAH! (served moment)

Show `Notepad` from the start; hide `Loved` and `Hanky`. `Notepad` and
`Hanky` follow `LeftArm`, `Loved` follows `Head` (RigidConstraint, or set
from the bone's `TransformedWorldCFrame` every frame).

1. **The shrug, "MAH!"** Tween from rest:
   - `Head` `CFrame.fromAxisAngle(Vector3.new(-0.485, -0.038, 0.874), math.rad(10.3))`
   - `Mouth` `CFrame.fromAxisAngle(Vector3.new(1, 0, 0), math.rad(26))`
   - `LeftArm` `CFrame.fromAxisAngle(Vector3.new(-0.681, 0.705, -0.197), math.rad(110.6))`
   - `RightArm` `CFrame.fromAxisAngle(Vector3.new(-0.681, -0.705, 0.197), math.rad(110.6))`
   - `Tail` `CFrame.fromAxisAngle(Vector3.new(0, -1, 0), math.rad(12))`
2. **The notepad drops**, face down, so the five stars it secretly gave show.
   Let go of the arm, then `Notepad:PivotTo(root * CFrame.new(-0.157, 2.158, -0.781, 0.8417, -0.4412, -0.3115, 0.1632, -0.342, 0.9254, -0.5148, -0.8297, -0.2159))`,
   where `root` is the fox's pivot. Use `PivotTo`, not `.CFrame`: the numbers
   are for the prop's pivot at the model origin.
3. **The secret sniffle.** Tween on from the shrug; show `Loved` and `Hanky`
   in the last fifth of the move. `RightArm` and `Tail` stay.
   - `Head` `CFrame.fromAxisAngle(Vector3.new(-0.919, -0.024, 0.393), math.rad(7.6))`
   - `Mouth` `CFrame.fromAxisAngle(Vector3.new(1, 0, 0), math.rad(5))`
   - `LeftArm` `CFrame.fromAxisAngle(Vector3.new(-0.963, -0.058, -0.262), math.rad(98.4))`
4. **Back the same way:** sniffle, shrug, rest. I only checked that path.

## Seated

`Hips` stays; the seat surface goes 0.376 below the `Hips` pivot.

- `LeftArm` and `RightArm` `CFrame.fromAxisAngle(Vector3.new(-1, 0, 0), math.rad(32))`
- `LeftLeg` `CFrame.fromAxisAngle(Vector3.new(-0.997, 0.058, 0.052), math.rad(84.2))`
- `RightLeg` `CFrame.fromAxisAngle(Vector3.new(-0.997, -0.058, -0.052), math.rad(84.2))`
- `Tail` `CFrame.fromAxisAngle(Vector3.new(-0.052, -0.992, -0.112), math.rad(50.3))` (it lies beside the body, out of the backrest)

## Checked

Both FBX files were re-imported into an empty Blender and posed with the keys
above. Every triangle of both arms, and of what they hold, was tested against
the rest in 25 steps along each move, and every body part against every other
at the end of each move.

| Move | Result |
| --- | --- |
| Rest to shrug | Nothing crosses |
| Shrug to sniffle | Only the hanky touches, against the side of its snout. The arm stays 0.05 clear of the head |
| Rest to seated | Nothing crosses. The tail clears the cheek by 0.29, the arm by 0.35 and the leg by 0.26 |
| Dropped notepad | Lies on the floor, crosses nothing |

The first export failed this: seated, the tail went through its left elbow and
cheek, and the notepad sank 0.02 into the floor. Both are fixed here.

In Studio's light and in a real seat (PR 99, [log](../testing/PR-099-rares-and-first-epic.md)): right.
Seated, the tail reaches 1.28 behind the hips and 2.32 to its left; as the game
turns it, it stays clear of the backrest. The props keep to their bones.

## The import (2026-12-25)

Done with the Pellicano's settings: Import Only as a Model ON, Upload to Roblox
ON, Import as Package OFF, Add to Workspace ON, Insert Using Scene Position ON,
Keep Zero Influence Bones OFF, Set Pivot to Scene Origin ON, Anchored ON, Uses
Cages OFF, World Forward **Front**, World Up **Top**, Scale Unit **Stud**, Creator the
game's group. The code loads the model by its ids when a server starts (D-066)
and adds its points itself; no model is kept in the place.
The props file came in the same way, and Roblox gave it the fox's own texture id.

| Mesh | Asset id | Size | Centre from the feet |
| --- | --- | --- | --- |
| Body `Volpe` (11 bones) | `120499883457615` | 3.3227 x 6.2897 x 4.4131 | -0.1892, 3.1398, 0.1628 |
| `Notepad` | `109153809210516` | 0.6246 x 0.7439 x 0.4307 | -0.6548, 1.7027, -1.5135 |
| `Loved` | `71099296558675` | 2.0949 x 2.5313 x 1.0742 | 0.2581, 4.7612, -0.7990 |
| `Hanky` | `100571161141627` | 0.8687 x 0.5699 x 1.1060 | -0.7468, 1.6024, -1.2310 |
| Texture, all four | `95428480580655` | 1024 x 1024 | |

They face -Z with the feet at 0, the boxes match the FBX files, every bone
stands on its pivot, and the texture shows on all four
([picture](TARSIO-GAMEREADY.md#the-import-2026-12-25)). `Root` is turned 180
degrees about Y; the other bones and the props are not turned.

## Different from the concept

- It does not roll its eyes: they have no bone. The half-closed lids and the
  side glance do that job.
- It does not flip an ear card. The one-star ear turns gold instead.
- The four empty stars are darker than in the concept, because they washed out
  on the white card in bright light.

## Score: 8/10

- **For:** you get the character at once (bored eyes, monocle, beret), the star
  ears read from a distance, and the soft side under the grumpy one is a joke
  with a heart.
- **Against:** the arms are thin tubes with ball paws, which shows in the
  shrug and the sniffle. The ears are flat cards from the side. The sniffle
  needs three props switched at the right moment, so it is more code than the
  other creatures.
- It is a score for renders. It can drop once it is seen in the game's light.

## Scope and decision

D-010 and D-012 keep the MVP to one Legendary, the Pellicano. Putting the fox
in the game goes ahead of that; Andres said yes on 2026-12-25.

DECISION (D-092, DECIDED): Mah Mah Volpe v01 is the game model for the fox,
[Release], 2,943 triangles at most. It goes into Studio only on Andres's yes,
because the import uploads it.

## In the game (D-094)

**Status: DECIDED (D-094), in the game, [Release] built early.**
The game's first Epic: 1 guest in 57, paying five times what a person pays
(since D-096 it takes turns with the [squirrel](SCOIATTOLO-GAMEREADY.md)). **D-010 and D-012 keep the MVP to
people and one Legendary; that still stands.** No save change.

![Its moments on its blocky stand-in: idle, HMM..., MAH!, the secret sniffle](img/roster/MahMahVolpe_MOMENTS.jpg)

| Piece | Where | What it does |
| --- | --- | --- |
| Its sheet | `src/shared/Creatures/MahMahVolpe.luau` | The model's ids, boxes, points and three props, and the blocky stand-in: 75 parts on the model's exact joints, 6.28 tall, 3.15 wide, its props named like the model's. If the model or one prop can't load, the whole stand-in walks in with the same moments |
| Props that fall | `Logic/CreatureSpec` (`Cue.drop`, `Cue.pick`), `CreatureController` | New for every creature: a cue lets a prop fall to a spot on the floor and another picks it up. If the gag stops half way, it goes back to the paw at once |
| Poses | `Logic/CreaturePose` | `Review` and `Mah`, from the model's keys, only along the path its maker checked (rest, shrug, sniffle, and back the same way) |
| Effect | `Controllers/CreatureFx` | `stars`: five gold stars open like a fan off the pencil, and later off its one-star ear |
| Dev command | `DevCommands` | `/epic volpe` |

**Arrival (Review, 2.4 s).** It comes in your door already judging: "HMM...",
notepad up, it scribbles, looks up at your lobby, scribbles again. Gold stars fly
off the pencil: nobody sees what it wrote.

**Served (Mah, 2.5 s)**, at the counter, turned to you if you are within 30
studs. **Half a second longer than ROSTER.md's "1 to 2 seconds" for an Epic**:
the joke needs both halves, and the snack line waits for it.

| At | What happens |
| --- | --- |
| 0.2 s | "MAH!": the big shrug, with a grunt |
| 0.5 s | The notepad slips out of its paw... |
| 0.8 s | ...and slaps the floor, face up: five stars |
| 1.19 s | It turns out it loved the film: a hanky, wet eyes, five gold stars on its ear, a sniff |
| 1.91 s | Nothing happened. The hanky and the tears are gone |
| 2.15 s | It picks up the notepad |

**Seated** its big tail swings out past the backrest and its forearms rise over
its legs. Its snacks stand on its paw and on the notepad, its tray.

**No star.** A small tag with its name and EPIC in purple, seen from 40 studs
and gone once it sits, and a few violet glints round it; no outline, no light,
no carpet, no banner, no fanfare. Its sounds are heard from 90 studs, not 140.

**Sounds**: [docs/29](../29-SOUND-AND-MUSIC.md), section 3.

Studio test, 2026-12-26 (PR 99, [log](../testing/PR-099-rares-and-first-epic.md)): passed. A build
takes 0.42 ms and one draws 2,945 triangles, props included. Its five stars flew
off in one clump; they open like a fan now.

![All three new guests in the game: at the door, being served, and in their seats](img/gameready/Rares_and_fox_in_game.jpg)

Still to do: its Blender animations (procedural poses stand in), and its
release quirk ([Release], WAVE-2.md).

DECISION (D-094, DECIDED 2026-12-26): Mah Mah Volpe is the first Epic guest, 70 in 4,000
(half of D-045's 140), x5, with its game-ready model v01 and the blocky stand-in
behind it.
