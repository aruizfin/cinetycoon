# PR #45: The Legendary's "projector light": a warm spotlight, a sky-blue arrival pillar and star sparkles instead of gold (D-047)

| | |
| --- | --- |
| PR | [#45](https://github.com/aruizfin/cinetycoon/pull/45) |
| Code tested | `claude/star-moments-1796618225` @ `2b8d1fd` (main `a03c46e` plus the PR) for the first look (step 1), then the two tuning commits it led to, `2b6b032` and `f540c13`, for steps 2 to 7. Studio held main `a03c46e` exactly (89 of 89 scripts, checked by length and checksum); the PR's 3 scripts were patched in (`CreatureController` and `GuestNpcs` changed, `StarLook` new) and all 90 checked against `2b8d1fd`; then 2 scripts were patched to `2b6b032` and 1 to `f540c13`, and all 90 were checked again each time. For the whole test `PlayerData` saved to a test store, `PlayerData_startest1`. Andres's save was never loaded. Main moved to `73a454d` (PR #42, catalog wave 1) during the test and was merged into the PR afterwards as `18746b3`; it changes none of the 3 scripts |
| Decision | D-047, DECIDED 2026-12-07 by Andres's card "Yes, after PR 39 merges" (05:55 UTC), whose answer names this Studio test on a test save. Design: `docs/creatures/PELLICANO-AURA.md` (on PR #35) |
| Tested | 2026-12-07, 20:52 to 21:22 UTC. Claude played solo in Studio on a test save. The 2-player and phone steps are Andres's |
| Result | **Pass** after one round of tuning: 6 of 6 steps on the tuned code, with 9 notes. The first look (`2b8d1fd`) drew every part as specified, but in the island's sunny afternoon it hardly showed: the lights were too dim, the sparkles rose inside the Pellicano and the pillar was a flat white panel. Tuned in Studio, the Legendary walks in inside a glowing sky-blue pillar while sparkles pour out, and a warm pool of light follows it for its whole visit. The Mythic's gold look is unchanged. Four Legendaries at once added no measurable script time. Output showed no errors |
| Score | **6/10**: The Legendary now shines in its own colours for its whole visit (a warm spotlight pool that shows even in the sunny afternoon, and a glowing sky-blue pillar with sparkles pouring out as it walks in), so a Legendary and the gold Mythic read apart at a glance; held back because it polishes a moment players already had rather than adding a new one, the steady sparkles thin out on low graphics quality (most phones), the rim light barely shows, the pillar is a plain glowing tube, and it has no sound of its own |

How it was checked:

- **Code and save.** Every script was listed (path, length, checksum) before
  and after each copy. Each patch checks a script before and after it changes
  it. `PlayerData` pointed at the test store.
- **Client reads.** After each arrival a client script read what was drawn
  at set times (the pillar's transparency and where it sits, the colour and
  life of "CIAK CIAK!", the sparkle rate, each light's values), because
  screenshots leave out text drawn on top of everything. Screenshots were
  taken with the camera held by a RenderStep binding.
- **Stand-ins.** For spots a real guest doesn't stand in on cue (an upper
  floor, under its slab), copies of a Legendary with its aura were placed on
  the client only (note 5).
- **Frame cost.** The client averaged Roblox's own `Stats.HeartbeatTimeMs`
  (script time a frame), draw calls and triangles over drawn frames, with no
  Legendary and then with four.
- **Dev commands.** `/legendary` and `/mythic` were typed in the chat box.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | **First look** on `2b8d1fd` (`/legendary`) | **Tuned.** Every part was drawn as specified: the spotlight and rim light, the sparkle ring and its emitter, the Beam pillar, a warm white "CIAK CIAK!", no head light and no gold. In game it hardly showed. The island's sunny afternoon (ClockTime 14.5, Brightness 2.2) drowned the spotlight at 3 and the rim light at 1.5. The sparkles rose from a 4-stud ring, inside the Pellicano's body, which reaches 2.56 studs out from its middle (its hips; wingtips 2.48), and Studio's automatic graphics quality thinned their rate (note 2). The pillar, a Beam with no texture, read as a flat white panel (note 1). Fixed in `2b6b032`: spotlight 16, rim light 4, sparkles of 0.5 from a 6.6-stud ring (they start 2.64 studs out) at 10 a second, 20 while the pillar is up and 30 at once on arrival, and the pillar as a glowing sky-blue Neon tube. Then `f540c13` (step 2) |
| 2 | **Arrival** on `f540c13` (`/legendary`) | **Pass.** The pillar, a sky-blue tube 12 tall and 6.5 across, welded to the creature so it follows it in, faded in to 0.80 transparent at 0.15 s and 0.78 at 0.6 s, was still 0.78 at 2.0 s and was gone at 3.7 s. On `2b6b032` it sat inside the creature's model, so the gold outline drew round it like a jar (note 4); on `f540c13` it sits outside the model, with no outline. "CIAK CIAK!" in warm white (FFF4D6) at 0.15 and 0.6 s, gone by 2 s. Sparkles 20 a second while the pillar was up, then 10. No head light, no gold light, no gold sparkle |
| 3 | **The whole visit** | **Pass**, with 2 rough edges. A warm pool of light (the spotlight: 16 bright, 18 studs, 50 degrees, 11 studs over the floor) shows round it on the wooden floor and the carpet, in the line and at the counter; on the red carpet it looks pink (note 6). The sky-blue rim light behind its head is hard to see from the front. Sparkles rise from round its feet, sparse on Studio's automatic graphics quality. Its gold outline stays. On the client the model holds the spotlight and rim light (on its `ProjectorSpot` and `ProjectorRim` attachments) and the invisible `ProjectorSparkles` ring with its `ProjectorStars` emitter; its head has no light |
| 4 | **On an upper floor and under one** (stand-ins, note 5) | **Pass.** One Legendary on an upper floor (level 1, its middle 19.4 studs up) and one under that floor's slab (3.4 up). Neither lit the floor above it, and no light came through the slab: the views matched with the stand-ins' lights on and off |
| 5 | **Mythic unchanged** (`/mythic`) | **Pass.** Its gold pillar, gold glow and gold sparkles, gold "CIAK CIAK!" (FFC828), pink head light (FF50C8) and MYTHIC tag, as in PR #39; no projector part on it |
| 6 | **Cost**: four Legendaries at once | **Pass.** Script time a frame (`HeartbeatTimeMs`) 0.16 ms with four against 0.23 ms with none: no rise beyond noise. Lights 14 against 6 (2 more per Legendary) and 4 sparkle emitters. Draw calls 202 against 217 and triangles 126,884 against 133,640: they moved with the camera and the guests, not the aura. Render cost was not measured (note 3) |
| 7 | **Output** | **Pass.** Only the 3 start-up lines: nothing from `CreatureController` or `GuestNpcs` |
| 8 | **2 players and a phone** | Not run: needs Andres. Each player's client draws the aura for itself, so a second player should see the same; a phone shows whether the steady sparkles survive low graphics quality and what 2 lights per Legendary cost there |

Afterwards I put Studio back to main `a03c46e`, what it held when it was
handed over: `CreatureController` and `GuestNpcs` patched back, `StarLook`
deleted, and `PlayerData` pointed back at "PlayerData_v1". Listing every
script showed all 89 equal to main `a03c46e`, byte for byte, with Play stopped
and none of the test's objects left in the place. The test save stays in
`PlayerData_startest1`, and nothing reads that store. Main is now `73a454d`:
the next Studio test copies in what it needs.

## Notes

1. **Why a glowing tube and not a Beam.** The design sheet's pillar is a Beam
   (a strip that turns to face the camera). With no texture it is a flat strip
   with hard edges: with LightEmission 1 it read as a white panel, with 0 as
   grey glass. Roblox's smoke texture made it invisible, and three strips
   stacked gave stepped bands. A Neon cylinder 0.78 transparent, like the
   Mythic's gold pillar, reads as a tube of sky-blue light from every side,
   and it is one part for about 3 seconds.
2. **Roblox thins sparkles on low graphics quality.** With Studio's graphics
   on automatic, an emitter's steady rate showed about a tenth of its
   sparkles. `ParticleEmitter:Emit` is not thinned, so the arrival now throws
   30 at once, which every device shows. If the steady 10 a second vanishes on
   a phone, small timed bursts (a few every half second) would keep them.
3. **Render cost was not measured.** Studio drew about 15 frames a second
   while its window was in the background, so step 6 measured script time.
   Each Legendary adds 2 lights (no shadows) and 1 emitter; the phone check
   will show what they cost there.
4. **The gold outline drew round the pillar.** A Highlight outlines every part
   of its model, see-through ones too. The pillar now sits in Workspace,
   welded to the creature, and is removed when the creature leaves (or 3.3 s
   after it opens).
5. **Stand-ins.** For step 4, copies of a Legendary with its aura were placed
   on the client only (the server never saw them) and deleted afterwards. The
   lights and sparkles are drawn by each client anyway, so a copy shows what a
   real one would.
6. **The pool looks pink on the red carpet**: warm white light on red. It
   still reads as a spotlight.
7. **Lighting technology** could not be read (`Lighting.Technology` is closed
   to scripts), but the pools of light had smooth edges, so it is not the
   blocky Voxel mode.
8. **"CIAK CIAK!" is drawn on top of everything** (an AlwaysOnTop
   billboard), which screenshots leave out, so its colour and timing were
   read from the client.
9. **No new sounds.** The honk and fanfare play as before. Claude can't hear
   Studio.
