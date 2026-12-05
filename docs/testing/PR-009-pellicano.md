# PR #9: Ciak Ciak Pellicano, the blocky Legendary stand-in

| | |
| --- | --- |
| PR | [#9](https://github.com/aruizfin/cinetycoon/pull/9) |
| Code tested | `claude/project-thread-5x4p6r` @ `b6e4f65` (31 scripts, byte-for-byte match; includes PR #7) |
| Tested | 2026-12-05, Claude solo in Studio, with the PR's preview command |
| Result | **Pass**: renders and animates correctly, no red errors in Output |
| Score | **5/10**: a funny, readable Legendary with a real arrival moment, but players can't meet it yet (not wired into the guest line) and it has no sounds |

Andres has not confirmed yet which creature is the MVP Legendary (D-024 is
PROPOSED), so this test checks that the creature renders and animates, not
the design choice.

## Checks

Run with `require(game.ReplicatedStorage.Shared.Creatures).preview()` on the
server. A client probe sampled the creature every 0.2 s for the whole
25-second preview.

| Check | Result | Evidence |
| --- | --- | --- |
| No red errors in Output | Pass | Output clean |
| Feet on the floor | Pass | Standing root at exactly floor + 3.2 studs (hipHeight 2.2 + half root); lowest part within 0.05 studs of the floor top |
| Arrival: gold beam, gold sparkles, "CIAK CIAK!", wings spread | Pass | Gold spotlight part, gold particles at the chest, "CIAK CIAK!" above the head; honk pose: beak open 0.63 rad, wings out 1.21 rad |
| Waddles when walking, looks around when standing | Pass | Legs swing ±0.38 rad and wings lift while walking; head sweeps -0.35 to +0.40 rad when idle |
| Snap: beak opens and slams, white puff, "CIAK!" at the beak | Pass | 3 snaps (2 standing, 1 seated): beak 0.75 rad open, then shut in 0.06 s, chalk particles and "CIAK!" at the beak tip each time |
| Sits on the red test seat, body on the cushion, legs forward, munches | Pass | Root 1.6 studs above the cushion, body lowered 0.6 (hips bottom level with the cushion), legs 1.35 rad forward, beak chews 0.04 to 0.15 rad now and then |
| Slate reads "CIAK!" on both sides | Pass | Left and Right faces: "CIAK! / SCENA 1 - CIAK 15"; readable in the seated screenshot |
| Leaves and cleans up | Pass | Stood up at 20 s, walked off, model and test seat removed at 25 s |
| Rig is complete for the guest code | Pass | 45 parts, 10 bones (Motor6D), 34 welds, Humanoid HipHeight 2.2, `Head` and `RightHand` present; `speciesFor("Legendary")` gives Pellicano, Common gives nil |
| Phone emulator stays smooth (optional) | Not run | |

## Problems and rough edges

- **Not in the game yet.** GuestNpcs is unchanged, so `/legendary` still sends
  the big golden avatar down the line. Wiring the hooks in (design sheet,
  section 10) is what makes players actually meet it.
- **No sounds.** The arrival fanfare and the "CIAK!" snap have empty IDs.
  A loud clapperboard clap is half of this creature's joke.
- Mid-waddle, the toe corners dip up to about 0.3 studs into the floor for a
  moment. Hard to notice; a slightly smaller leg swing would fix it.
- Preview only: it spawns about 0.6 studs in the air and drops, because it
  assumes an avatar's root is 3 studs up (Andres's avatar is taller). It also
  spawned right beside the ticket line. Neither affects the real game.
- There's no "LEGENDARY" nametag in the preview. GuestNpcs adds that.

## Score: 5/10

The creature works and has personality: a pelican with a clapperboard beak, a
director's beret and a gold film-reel medallion that honks under a spotlight
and snaps "CIAK!". That's the "Creature chaos" pillar and the moment the game
pitch says players will clip. Today, though, nobody playing can meet it (the
line still shows the gold avatar), and without its sounds the joke only lands
halfway. Wire it into the guest line and add the CIAK sound, and this is
roughly a 7 to 8, the most shareable thing in the game so far.
