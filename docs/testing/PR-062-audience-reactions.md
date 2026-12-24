# PR #62: Audiences react to their film

| | |
| --- | --- |
| PR | [#62](https://github.com/aruizfin/cinetycoon/pull/62) |
| Follows | Claude's MVP gap list (2026-12-24), item 5: the Commons, most of every audience, never react, so every film plays to a still room. During the test, the new-player playtest's finding 8 (2026-12-24): guests in seats turned sideways happily watch the wall |
| Decision | D-064, PROPOSED ([docs/30-AUDIENCE-REACTIONS.md](../30-AUDIENCE-REACTIONS.md)); it replaces D-028's "during the film guests sit still" line. No save change |
| Code to test | `claude/project-thread-fejtyt`: first run on `806b9c8` (main `0b0de1d`, PR 61, merged in), then `75ea720` (fixes 1 and 2) and `9b47ee0` (finding 3: `a071add` + `9b47ee0`). The PR's scripts: 3 new ModuleScripts (`Shared.FilmMoments`, `Shared.Logic.CrowdReactions`, `Client.Controllers.AudienceController`) and one entry in `Client.Main`. Copied with the segmented kit (`/mnt/project-files/audience-reactions/studio-kit/`), every script checked by length and checksum |
| Tested | 2026-12-24 03:24 to 04:01 UTC, on Andres's card "Yes, test on a fresh test save" (02:24 UTC), after the coordinator handed Studio over (03:22 UTC: the playtest build, main `0b0de1d`, on the empty `PlayerData_playtest3`, 116 scripts, listing hash 1925042361, checked before writing). Test store `PlayerData_audience1` (0 keys before the first Play), 3 Plays. Andres's save `PlayerData_v1` was never loaded, read or written |
| Result | Pass, after 2 fixes and 1 addition, all checked in Studio. Rooms act out their films on the moments, every guest goes back exactly to how they sat, and the cost stays under 0.1 ms of script time a frame. Studio left with the PR in the playtest build: 119 scripts, listing hash 599921488, `PlayerData_playtest3` still empty, Edit mode, not saved |
| Score | **6/10** |
| Expected score | 6/10: the room finally comes alive at the films' funny bits, but the poses are made in code and stay small, and without crowd sounds a laugh is silent; the sound PR and Andres's playtest decide whether it's funny (from the plan, before the test) |

## Steps

| # | Step (docs/30 section 9) | Result |
| --- | --- | --- |
| 1 | Studio holds the handover's build; copy the PR; point `PlayerData` at a new test store | PASS. 116 scripts, listing hash 1925042361, `PlayerData_playtest3`, PR 62's scripts absent, ServerStorage empty: as handed over. The 4 scripts written byte-exact; `PlayerData_audience1` had 0 keys; listing 119, 1468180248 as expected. Each later fix copied the same way (119, 311946313 on `75ea720`; 119, 2285117190 on `9b47ee0`) |
| 2 | A starter cinema with guests (fresh save: 1 screen, 12 seats, `/staff 3`): watch whole films | PASS, with findings 1 and 2. The Popcorn Heist: the gasp at 11.0 moved 4 of the 5 seated guests by +0.75 s with 2 words (OOH!, WHOA!, 8 studs apart); at +3.6 s everyone was back to rest within 0.001 studs but the dozer. The doze began at 13.08 with Z's every 1.6 s, the wake at 22.03 ("WHA-?", `Dozing` removed); the spill at 32.08 ("MY POPCORN!", `Spilling` for 1.6 s, 14 kernels). The `Audience` attribute counted 1 to 11 as guests sat down. The Last Usher: 2 dozers with Z's; the spill and gasp at 30.5 (pictures `01` to `04`) |
| 3 | `/showcase`: a big room with seated figures (96 seats) | PASS. On `75ea720`, Night of the Sticky Floor, gasp + spill + wake at 30.8: 11 of 33 seated guests moved (the cap is 24), the waking dozer said "!?", the spiller "OOPS!" and one more "WHOA!", 10.1 studs apart at the closest; 14 kernels. At +3.6 s: 27 still within 0.001 studs and 0.05 degrees; the 2 that differed were dozers (the one that woke sitting up again, the other still nodding) and 3 had left their seats. The Last Usher's gasp + spill at 30.5: WHOA!, OOPS!, OOH!, 7.1 studs apart, its 2 dozers' Z's, kernels on the floor (pictures `05`, `06`) |
| 4 | Words: at most 3, apart, different, readable from 20 to 60 studs | PASS after fixes 1 and 2: 2 or 3 words a moment, never closer than 7.1 studs; readable in every picture |
| 5 | A dozer: Z's, the `Dozing` tag, the wake on its moment; a doze to the film's end eases out | PASS for the Z's, the tag and the wake (Heist, Sticky Floor). The Last Usher's 2 dozers slept on to the end; the ease-out itself wasn't timed |
| 6 | The spill: kernels out of the bucket, bouncing, gone after about 2.8 s; `Spilling` for 1.6 s | PASS. 14 kernels a spill, gone after 2.80 to 2.83 s; `Spilling` 32.08 to 33.70 |
| 7 | A dozer caught by the swap from a person to a figure keeps dozing | Not seen: no swap happened during a doze. The code moves the reaction and the tag to the figure (docs/30 section 4) |
| 8 | Effects: Low; Other cinemas: Hide | PASS for Low (`effects` = low through `RequestSetting`): Ciak Ciak in Space's gasp + spill moved 6 of the VIP Lounge's 7 watchers (cap 10), 2 words (!!, MY POPCORN!); a spill on Low threw 6 kernels in one frame; back to full after. Hide needs a second player's cinema: Andres's 2-player check |
| 9 | Seats turned the wrong way (the playtest's finding 8, from the coordinator) | PASS after finding 3. On `9b47ee0`, with two love seats turned edge on in front of the VIP Lounge's screen and a sofa turned to face the side wall: at the gasp at 9.0 the room said WHOA! (9.06) and OOH! (9.23), then a love seat's guest CAN'T SEE! (9.38); at 30.8 the same guest after the wake's "!?" and the spill's "OOPS!" (31.21); at 34.6 the seat's other guest (35.00). The sofa facing the wall had been sold for the Red Room's screen behind that wall (note 4): its guests said WHERE?! and CAN'T SEE! on that film's moments (picture `07`). No guest in a row facing its screen ever said it |
| 10 | Cost in a full room | PASS. Script time (ScriptProfiler, own time): PR 62 0.050 ms per Heartbeat between moments and 0.070 at one in the starter cinema, 0.017 and 0.084 in the big room (all our client scripts 0.12 and 0.21). The frame from PreAnimation to PostSimulation: 0.73 ms quiet and 0.92 at a moment (starter), 1.17 and 1.83 (p90 2.29) in the big room with 11 guests moving and 14 kernels bouncing (note 5). Server and network: nothing (client only) |
| 11 | No errors | PASS. 3 Plays, no error or warning from the game in the output |
| 12 | A phone, and two players seeing the same guests react | Andres's |

## Findings

1. **The spill's word sat on top of a gasp's word.** "MY POPCORN!" covered
   "OOH!" in The Last Usher: a waking dozer's and a spiller's words weren't
   counted in the moment's word cap or its 6-stud spacing. Fixed in
   `75ea720`: they count toward both, and the spill goes to the nearest
   popcorn holder whose word has room (else the nearest one, without the
   word). Re-checked in step 3: 7.1 and 10.1 studs at the closest.
2. **Two guests both said "ENCORE!" in one cheer.** The odd word was rolled
   per guest. Fixed in `75ea720`: one roll per moment picks which of its
   words, if any, is the odd one, as often as before (new unit test).
3. **Seats turned away from the screen sit through every moment without a
   word.** The playtest's finding 8 in this feature's terms: a seat that faces
   away from every screen still sells (Showtimes rule 3), and its guests
   never reacted, so nothing showed it was wrong. Seats turned along the
   screen counted as watching it. Added in `a071add` and `9b47ee0`, as the
   playtest report suggested: a guest sees their screen only when they face
   its picture's front within 70 degrees and the way they face crosses it or
   an end of it is within 45 degrees (`CrowdReactions.sees`, unit-tested).
   The others never laugh, doze or spill; at each moment one of them looks
   round and says CAN'T SEE! or WHERE?!, 0.35 s after the room. Re-checked in
   step 9.
4. **Note, not fixed here: rule 3 has no walls.** The sofa turned to face
   the VIP Lounge's side wall was sold for the Red Room's screen on the
   other side of it, because that screen is "in front" of it through the
   wall. Its guests' CAN'T SEE! comes on that film's moments, which is still
   right for them. Walls in rule 3, or new rows turned toward the nearest
   screen, belong to the building and seats work [Release].
5. **Note: a big room's moment costs the frame about 0.7 ms.** Our scripts
   are under 0.1 ms of that; the rest is Roblox moving the reacting
   figures' parts and the kernels' physics. Effects: Low cuts both (10
   guests, 6 kernels). The phone check is Andres's.

Pictures: `/mnt/project-files/audience-reactions/studio/` (`01` to `04` the
starter cinema, `05` and `06` the showcase's big room, `07` and `08` CAN'T
SEE!).
