# PR #70: The real Ciak Ciak Pellicano

| | |
| --- | --- |
| PR | [#70](https://github.com/aruizfin/cinetycoon/pull/70) |
| Follows | The MVP gap list (2026-12-24), item 4: the Legendary, the game's clip-and-share moment, was still the blocky stand-in, and the Studio import test of the game-ready model v01 (D-046) had passed |
| Code tested | `claude/project-thread-zkdveo` @ `4dbc9a8` (main `85801c0` + this PR; its 7 scripts are the same as at `7cb6e1a`): `Creatures` (init), `Creatures/CiakCiakPellicano`, `Creatures/GoldenPellicano`, `Logic/CreatureSpec`, `Controllers/CreatureController`, `Systems/GuestNpcs`, `Systems/IslandGreybox`. Studio held main `85801c0` + PR 68 + those 7 scripts, byte for byte: 128 scripts, listing hash 2115823828 with `PlayerData_pellicano1` |
| Decision | D-066 (the Mythic's gold wash is Claude's pick, Andres's to change). No save change, no uploads |
| Tested | 2026-12-24, 09:40 to 09:59 UTC, in Studio on Andres's laptop over MCP: fresh test store `PlayerData_pellicano1` (0 keys before), Studio's window 1530 x 416 pixels. The place was never saved |
| Result | **PASS**, all 7 steps. One change from the test: the Mythic's gold wash goes from 0.45 to 0.35 (0.45 read pale, 0.25 flat yellow), commit `95644ae`, copied into Studio and checked byte for byte. No script errors |
| Score | **7/10**. The star moment finally looks like a real creature: the textured model walks in on the red carpet under its banner, snaps its clapperboard beak open at the counter, sits with its belly on the cushion holding its popcorn, the Golden Pellicano reads as gold with its eyes and slate clear, and the plaza statue matches, at no measurable cost (a build takes 0.5 ms, cheaper than the blocky one; 4 in view add about 13,000 triangles and no draw calls). Held at 7 because it still moves with the stand-in's procedural poses (no Idle or Honk, the walk is the old waddle) and the gold is a wash over the white texture, not a gold texture |

## Plan

- **Code and save.** Copy the 7 scripts with the checked kit
  (`real-pellicano/studio-kit/`: each script checked against main's text
  before it is written and against the PR's after, by length and checksum).
  Point `PlayerData` at the fresh `PlayerData_pellicano1`. Never
  `PlayerData_v1`. If it passes, leave the PR in the build on the empty
  `PlayerData_playtest3` (coordinator's ask).
- **Probes.** Edit: load the mesh with `CreateMeshPartAsync` and read its
  bind pose with an `EditableMesh`. Client: the creature's attributes, its
  bones' `Transform`s, the Highlight, positions against the seat. Server, in
  the tool's own VM: build times and the fallback with a bad mesh id (builds
  nothing into the game).
- **Dev commands** on the test save only: `/staff 3`, `/legendary`,
  `/legendary 4`, `/mythic`.

| # | Step | Pass when | Result |
| --- | --- | --- | --- |
| 0 | Start check; mesh probe (Edit) | Studio holds the handed-over build; the mesh loads, skinned, with the sheet's size and bind pose | PASS. 128 scripts, listing hash 2443075146, as handed over. `CreateMeshPartAsync` took 0.26 s: 4.257 x 8.408 x 8.262, `HasSkinnedMesh` true, no texture until `TextureContent` is set (it takes); the `EditableMesh` has 2,920 vertices, box-centred, and its 11 bones' bind CFrames match `CreatureSpec.meshBones` exactly (every bone turned 180 degrees round Y) |
| 1 | Copy, store, listing | Every script written and checked; the expected hash | PASS. 4 + 3 scripts written, no bad pieces; `PlayerData_pellicano1` 0 keys; 128 scripts, 2115823828 |
| 2 | Plaza statue | The real model at 3 times on its plinth, textured, undeformed | PASS. Look `Mesh`, 11 bones scaled with it, standing on the plinth, the texture showing (picture 5) |
| 3 | `/staff 3`, `/legendary`: arrival, line, counter | Look `Mesh`, only the body shows, under the projector light and the banner; served, the beak opens upward with "CIAK!" | PASS. Look `Mesh`, 11 bones, only `Body` visible (the stand-in's parts invisible), gold outline; the banner, sparkles and light on arrival (picture 1). At the serve `Action` Snap, the Mouth bone went to -43 degrees in its own frame, +43 in the model's: the clapperboard beak's top opens upward (picture 8, a posed copy from behind). The munch pose plays with the popcorn |
| 4 | Seated | Belly on the cushion (no sinking, no floating), popcorn in its wing, the nametag above the beret | PASS. Root 3.55, hips 2.95 in the world: the belly's bottom at 1.70, the cushion's top at 1.70. The popcorn shows in its wing, the rarity tag sits on the head. `/legendary 4`: four sat in one row (picture 2) |
| 5 | Bind pose of still copies | No stretched vertices, the import test's shape | PASS. Client-only still copies on the plaza, plain and gold, all undeformed and the same shape as the import test's pictures |
| 6 | `/mythic` | Look `Mesh`, Foil, the gold wash, no gold through walls; pick the wash by eye | PASS, wash changed. Foil, Highlight fill `FFC93C` at 0.45, outline pink, `DepthMode` Occluded: no gold through walls. On a real Mythic, 0.25 went to a flat yellow shape with its face lost; on still copies in daylight 0.35 was the richest gold with the eyes and slate readable, 0.45 paler, 0.55 more texture than gold, amber `E8A317` duller. Picked 0.35: the next Mythic wore it (set on the client, the same Highlight property the server sets) in line, walking in and seated (pictures 3, 4, 6), then the code changed to 0.35 |
| 7 | Cost and fallback | Builds cheap, no extra draw calls; a bad mesh id brings the blocky stand-in | PASS. Server: 10 warm builds 0.50 ms each (the blocky one 0.85 ms). A bad mesh id: 3 tries over 18.3 s, then the blocky stand-in (46 parts), a warning per try. Client, a fixed view of the lobby, 0 then 4 Legendaries walking in: triangles 384,245 to 397,463, draw calls 486 to 485, Heartbeat 0.06 to 0.21 ms (everything the four arrivals start); writing all 44 bones' `Transform`s takes 0.010 ms a frame |
| 8 | Output; end state | No errors from our scripts; the build left on the empty playtest save | PASS. Only the engine's texture note and the fallback probe's own messages. Left on purpose with this PR in it: main `49f348d` + this PR (gold 0.35) on the empty `PlayerData_playtest3` (0 keys): 128 scripts, listing hash 3078411558, Edit mode, the place never saved |

## Findings

1. **An engine note about the texture** (no action). At each Play the
   Output says three times: "ContentId: rbxassetid://85688487839388 failed
   due to: No asset content representation found while
   do_not_fallback_to_baseline is set to true." The texture shows on every
   copy anyway (statue, guests, Mythic): Roblox asks for a texture variant
   first and falls back.
2. **The Projector item's beam whites out the body.** A Legendary sitting
   or queueing in a Projector item's beam turns to a white glare (the first
   seated and counter pictures). An A/B on the plaza showed the creature's
   own projector light doesn't do it in daylight; the stand-in's white
   feathers glared the same way, so it isn't new. [Release] idea: dim the
   item's beam where it crosses seats.
3. **Gold wash 0.45 to 0.35** (fixed in this PR, `95644ae`). See step 6.
   A gold texture with the same layout stays the better gold [Release]: one
   more upload, Andres's yes first.
4. **The fallback warns once per try** (docs corrected). The PR said one
   warning; a mesh that can't load gives three over about 18 s, then the
   stand-in. A guest waits up to 8 s for the mesh (the statue 20 s), so
   during an outage guests still walk in, blocky. Not played in the game with
   a bad id: the server probe built the fallback in its own VM.

Not covered: two players, a phone, a cold server start on a live server
(Studio caches the mesh after the first load: the probe's second VM loaded
it at once).

## Pictures

On the project's shared drive (`real-pellicano/screens/`), not in the repo:

| # | What |
| --- | --- |
| 1 | The Legendary arriving under its banner |
| 2 | Four Legendaries seated in one row |
| 3 | The Golden Pellicano in the ticket line (wash 0.35) |
| 4 | The Golden Pellicano seated, close |
| 5 | The plaza statue |
| 6 | The Golden Pellicano walking to its seat |
| 7 | Four Legendaries arriving, from above |
| 8 | The Snap pose on a still copy, from behind: the beak's top opens upward |
