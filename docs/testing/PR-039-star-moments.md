# PR #39: Star moments: a Mythic Golden Pellicano, a rarer Legendary and a red carpet (D-045)

| | |
| --- | --- |
| PR | [#39](https://github.com/aruizfin/cinetycoon/pull/39) |
| Code tested | Part 1 (steps 1 to 3): `claude/star-moments-1796618225` @ `44b20b5`, which is main `44cd438` plus the PR. Studio held main `34377cf` exactly (81 of 81 scripts, checked by length and checksum); 17 scripts were patched in or added, and all 83 were checked against `44b20b5`. Part 2 (steps 4 and 5): Studio held main `44cd438` exactly (81 of 81); the PR's 15 scripts were patched in (13 changed, plus the new `StarArrivalController` and `GoldenPellicano`) and all 83 checked again. Part 3 (step 6): main moved to `19de6d3` (PR #40, guests from the street) during the test, so it was merged into the PR as `68af498`; Studio was patched from `44b20b5` to `68af498` (13 scripts, plus the new `GuestFadeController`) and all 84 checked. For the whole test `PlayerData` saved to a test store, `PlayerData_startest1`. Andres's save was never loaded |
| Decision | D-045, DECIDED 2026-12-07 by Andres's card "Star moments now (MVP)". Design: [docs/creatures/STAR-GUESTS.md](../creatures/STAR-GUESTS.md) |
| Tested | 2026-12-07, 05:59 to 06:12 UTC (steps 1 to 3; paused for a usage limit) and 09:43 to 10:00 UTC (steps 4 to 6). Claude played solo in Studio on a test save, approved by Andres's card "Yes, on a test save" (05:02 UTC). The 2-player, Reduced Motion and phone steps are Andres's |
| Result | **Pass**, 6 of 6 steps, with 6 notes. Both stars arrived with their banner, carpet, searchlights and flashes, paid x15 and x50, and cleaned up after 14 and 20 s. A new save met its first Legendary at about ticket 44. Four carpets at once on the showcase added about 0.1 ms of script time a frame. With PR #40 merged, the carpet lies on the street's sidewalk from the door to the kerb. Output showed no errors |
| Score | **7/10**: The rarest moment in the game is now something to chase and show off: a 1-in-4,000 Golden Pellicano that pays x50 with a MYTHIC GUEST! banner on every screen, and a red carpet with searchlights over the street that the whole server sees whenever a star walks in; held back because the Mythic is the same Pellicano in gold, the Legendary still wears the old gold glow until the projector-light aura (D-047), the carpet has no sound of its own, and nobody has seen it with 2 players or on a phone yet |

How it was checked:

- **Code and save.** Every script was listed (path, length, checksum) before
  and after each copy. Each patch checks a script before and after it changes
  it. `PlayerData` pointed at the test store, so the first Play made a fresh
  save (step 3 needs one).
- **Client watcher.** It logged every `StarArrival` (which tier, whose
  cinema, where the door is), every `Announce` (banner or toast), every sale
  that paid more than x1 (`ServiceFx`), what was drawn 1.5 s after each
  arrival (carpets, edges, searchlights, carpet length), and the length of
  every frame, split by whether a carpet was out.
- **Frame cost.** For step 4 the client also averaged Roblox's own
  `Stats.HeartbeatTimeMs` (script time a frame), draw calls and triangles
  over 45 drawn frames, with no carpet out and then with four.
- **Dev commands.** `/staff 3`, `/legendary`, `/legendary 4`, `/mythic`
  and `/showcase` were typed in the chat box.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | **Legendary** (`/legendary`) | **Pass.** Banner "LEGENDARY GUEST!": "Ciak Ciak Pellicano is arriving! It pays x15." After 1.5 s: one carpet 11.0 x 6 studs (Fabric, B21226), two edges (Metal, FFC828: no glow) and two searchlights, warm white FFF4D6 and sky blue 96D2FF, with flashes beside the carpet. Main `44cd438` has no sidewalk in front of the door yet, so the carpet lay on the floor (y 0.28): step 6 checks it on the sidewalk. It rolled up after 14 s. The Pellicano's ticket paid $75 and its snack $45, both x15 |
| 2 | **Mythic** (`/mythic`) | **Pass.** Banner "MYTHIC GUEST!": "Golden Pellicano is arriving! It pays x50." Gold carpet (Fabric, F0B428) with glowing cream edges (Neon, FFFAE1), four gold searchlights (FFCD46) and one confetti burst. 45 flashes in 18.9 s, 2.3 a second, never closer than 0.35 s (the limit is 3 a second). The Golden Pellicano: feathers FFC93C gold foil, medallion FFF4C2 glowing, beret C81E2D and slate 1C1C21 kept, a pink outline, a rainbow MYTHIC tag, sparkles and a glow. Its ticket paid $250 and its snack $150, both x50. The carpet was gone after 20 s |
| 3 | **Early first Legendary** on the fresh save | **Pass.** A Legendary came on its own at about ticket 44 (the window is 30 to 60), with its banner, carpet and two searchlights |
| 4 | **Load**: `/showcase` (162 things, 20 guests drawn), then `/legendary 4` | **Pass.** Four arrivals in the same second; after 1.5 s four carpets 11.0 long, 8 edges and 8 searchlights were drawn, and all were gone after 14 s. Script time a frame (`HeartbeatTimeMs`): 0.31 ms on average (most 0.60) with four carpets out, against 0.21 ms (most 0.50) with none. Frame length: 16.7 ms on average either way, 95th percentile 18.1 ms with carpets (884 frames) and 18.2 ms without (6,000 frames). Draw calls 251 against 254, triangles 167,000 against 172,000: no change beyond the camera and guests moving |
| 5 | **Output** | **Pass.** Only the 3 start-up lines in both sessions: nothing from `StarArrivalController`, `ToastController`, `CreatureController`, `BoxOffice` or `GuestNpcs` |
| 6 | **The carpet on the street**, with main `19de6d3` (PR #40) merged in | **Pass.** The door (`GuestEntrance`) now sits on the plot's front edge at y 0.2. Under the carpet's middle and near its street end the sidewalk top measured 0.452; a stud past the kerb, the road at 0.202. The carpet's underside was at 0.472, 0.02 above the sidewalk, its edges 0.02 higher, and it was 11.0 long: it lies on the sidewalk from the door to the kerb, with the searchlights at the kerb. Picture: `/mnt/project-files/rare-guest-tiers/screens/pr39-carpet-on-sidewalk.jpg`. Output: one warning PR #40 adds on purpose ("[Build] 4 saved item(s) no longer fit and were left out of <player>'s cinema"), because the test save's showcase from before PR #40 had 4 things on the cells now kept clear for the street door. Nothing else |
| 7 | **2 players, Reduced Motion and a phone** (STAR-GUESTS.md section 6, steps 3 and 4) | Not run: needs Andres. Extra test windows can't be driven remotely |

Afterwards I put Studio back to main `44cd438`, what it held when it was
handed over: 19 scripts patched back, `StarArrivalController`,
`GoldenPellicano` and `GuestFadeController` deleted, and `PlayerData`
pointed back at "PlayerData_v1". Listing every script showed all 81 equal to
main `44cd438`, byte for byte. The test save stays in `PlayerData_startest1`,
and nothing reads that store. Main is now `19de6d3`: the next Studio test
copies in what it needs.

## Notes

1. **`/legendary 4` puts four carpets on one door**, because the dev command
   adds all four stars to one cinema. So step 4 measured four carpets' parts
   and searchlights in one spot, not four cinemas. In play a star is about 1
   guest in 370, so four at once means four cinemas, each drawing one.
2. **Four banners queue**: four stars at once show four banners one after
   another, 4 s each. Only the dev command can do that.
3. **Render cost was not measured.** Studio drew 15 frames a second while
   its window was in the background, so the step 4 numbers are script time.
   Each searchlight is one Beam, 380 studs tall, facing the camera; the phone
   check will show whether two to eight of them cost anything on a phone.
4. **No new sounds.** The carpet and flashes are silent; the Legendary's
   fanfare and honk play as before. Claude can't hear Studio.
5. **The Legendary still glows gold on arrival** (its gold pillar, sparks and
   head light). D-047 swaps them for the "projector light" look after this PR
   merges, so gold stays the Mythic's.
6. The first `/legendary 4` typed did nothing (no banner, no arrival);
   typed again, it worked at once. The chat box most likely missed the
   first entry: the command calls the same code as `/legendary`.
