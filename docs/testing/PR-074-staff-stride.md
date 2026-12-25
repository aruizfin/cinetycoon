# PR #74: Staff and guests' feet keep pace with the ground (D-072 follow-up)

| | |
| --- | --- |
| PR | [#74](https://github.com/aruizfin/cinetycoon/pull/74) |
| Follows | Finding 2 of PR #72's Studio test: the cleaner's feet may slide from level 6, where D-072 makes it walk faster than 16 studs a second |
| Decisions | None. No save change, no new remote. Server: the cleaner's point stops as it walks off. Client: the staff stride's pace. Server: the guests' walk pace |
| Approval | Studio: the coordinator's handover at 2026-12-25 00:19 UTC, on Andres's message of 00:18 UTC ("use the studio"). Merge: Andres's card "Merge each one that passes" (PRs 74 to 77), 2026-12-25 00:19 UTC |
| Tested | Run 1: 2026-12-25 00:19 to 00:40 UTC, on main `63403e9`, on the fresh test store `PlayerData_pace1`. Re-check: 01:25 to 01:38 UTC, on main `d8729f2` (PRs 75, 76 and 77 merged), on the fresh test store `PlayerData_pace2`. Both by Claude, solo, never on `PlayerData_v1` |
| Result | **Run 1: fail**, with two findings, both fixed in `d25e1cb`. **Re-check: pass**, all 8 steps |
| Score | **4/10** ([scoreboard](../FEATURE_SCORES.md)) |
| Expected score | **4 to 5/10**, given before the test (in the PR) |

How it was checked:

- **Code and stores.** The scripts went in as segments checked against
  their base text and the result's length and checksum (kit
  `/mnt/project-files/staff-four-screens/studio-kit-74/`). The whole script
  listing was checked before and after. `PlayerData_pace1` had 0 keys before
  its first Play. `PlayerData_playtest3` (Andres's playtest store) had 0 keys
  before and after and was never written.
- **Driving it.** Dev commands sent through the chat: `/showcase` (a
  finished 4-screen cinema), `/staff 5` and `/staff 10`. The avatar was
  parked, anchored, 300 studs above the plot.
- **Foot probe** (`probe/pace-client.luau`, Client). Every frame it records
  the walker's root and both feet, which stride plays and how fast, and
  whether an emote (Action priority or above) plays over it. In each step's
  planted spell, a foot is within 0.08 studs of its lowest point and moves
  back relative to the body, while the body moves steadily straight on.
  Slip = how far the planted foot moved over the ground ÷ how far the body
  moved: 0% is planted, +50% is skating, and a negative slip means the legs
  run ahead of the body. It also gives how many studs a second the stride
  covers at 1x on that rig. Steps with an emote over them are counted apart.
  It was checked first on made-up walkers in Lune, and it read each one
  right. A close camera followed the walker. Pass: slip within ±15%.

## Run 1: main `63403e9`, then PR 74 at `2e38e31`

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Start state | Edit, nobody playing; the build the coordinator named | **Pass.** 128 scripts, listing hash 1319040090 on `PlayerData_playtest3` (0 keys) = main 63403e9. Switched to `PlayerData_pace1` (0 keys) |
| 2 | Before, the Cleaner at level 5 (16 studs a second), main's walk at 1x | About +60% slip (the PR's guess) | **Not what the PR thought.** Steps with only the walk playing: **+12%** (39 steps); the walk covers 13.8 studs a second at 1x on this rig. Steps with the point emote over them: **+91%** (50 steps). The point played over **61%** of the cleaner's walking frames (1,358 of 2,227) |
| 3 | Before, guests (10 studs a second), main's walk at 1x | About +36% (the PR's guess) | **-41%** (26 steps): the legs ran ahead of the ground. The walk covers 14.35 studs a second at 1x on that guest (hip height 2.277) |
| 4 | Copy PR 74 (3 scripts) | Listing 129 / 911549571 | **Pass** |
| 5 | After, the Cleaner at level 5: the run at 1.14x | Slip within ±15% | **Pass for the stride: -3%** (49 steps); the run covers 14.49 studs a second at 1x on this rig. **Fail overall:** the point still froze the legs, **+92%** (18 steps), over 31% of the walking frames |
| 6 | After, the Cleaner at level 10 (24): the run at 1.71x | Slip within ±15% | **Fail:** the point played over **59%** of the walking frames, **+95%** (32 steps). Only 2 steps without it (+12%): too few to read |
| 7 | After, guests: the walk at 1.46x to 1.52x | Slip within ±15% | **Fail: -106% and -107%** (24 and 26 steps): the legs moved twice as fast as the body. The walk covers 13.12 and 14.07 studs a second at 1x on those two guests |
| 8 | Back to the start | 128 / 1319040090 on `PlayerData_playtest3` | **Pass.** 0 keys there, as found; the place was never saved |

### Finding 1: the point after each clean freezes the cleaner's legs [MVP, fixed]

The server plays Roblox's "point" emote (1.8 s) as the cleaner cleans a
seat, and the cleaner sets off for the next seat at once. That emote poses
the whole body, legs too, at Action priority, above the stride. So the legs
stood still while the body glided on, on almost every walk and at every
level. This was most of the sliding anyone could see. **Fix:** the server
stops the point (0.15 s fade) as the cleaner walks off (`Staff.walkCleaner`).
The point still plays in full when there is nothing left to clean. The
Cashier and Snack Worker don't walk, so their point on each sale is
unchanged.

### Finding 2: Roblox's walk covers about 12.8 studs a second at 1x, not 6.4 [MVP, fixed]

PR 74 took 6.4 studs a second for the walk from Roblox's Animate script.
Measured on four rigs, the walk (507777826) covers 12.6 to 13.1 studs a
second at 1x per 2 studs of hip height, and the run (507767714) 13.2. The
run agrees with Roblox's 12.8 within 3%, so the staff run was right. The
walk does not, so PR 74 played the guests' walk twice too fast. **Fix:**
`WalkPace.WALK_SPEED` = 12.8. Guests now play the walk at about 0.75x, and
the staff run is unchanged. Two new tests pin the Studio readings: each
stride's ground within 5%, and the feet within 5% of planted at the pace
WalkPace gives, at 10, 16 and 24 studs a second.

### Finding 3: a guest's wave or cheer after buying a snack freezes its legs too [Release, not changed]

The same thing happens on the first steps to the seat: +91% (5 steps), over
14% of one guest's walking frames. It is left as is, because stopping the
emote as the guest walks off would cut the wave that rewards the sale
(D-018). The fix is our own wave and cheer that move only the arms
(D-018's [Release] animations).

## Re-check: PR 74 at `d25e1cb` on main `d8729f2`

Studio held main `d8729f2` (PRs 75, 76 and 77 merged), whose staff and guest
scripts are main `63403e9`'s, so run 1's "before" readings still stand. The
probe was run 1's. Two read-outs were added on the client for this run: the
**ground under an emote** (of the ground the walker covers while a stride
plays, how much it covers with an emote over the legs, also weighted by how
much the emote still holds as it fades), and a **looser planted test** for
fast strides (below). Blender was rendering on the same laptop: the
recordings ran at about 52 frames a second, the 10 s frame check at 60.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| 1 | Start state | Edit, nobody playing; main `d8729f2` on `PlayerData_playtest3`, as the coordinator handed it over | **Pass.** 128 scripts, listing hash 2857057876, `PlayerData_playtest3` 0 keys, `PlayerData_pace2` 0 keys. Switched to `PlayerData_pace2` |
| 2 | Copy PR 74 `d25e1cb`: WalkPace (new), StaffAnimationController, GuestNpcs, Staff | Listing 129 / 3068144782 | **Pass** |
| 3 | The Cleaner at level 5 (16 studs a second): the run at 1.14x | Slip within ±15%; the point over almost none of its walking | **Pass: +5%** (33 steps); the run covers 13.52 studs a second at 1x on this rig. The point played over 57 of 2,208 walking frames (2.6%; run 1: 61%) and over none of the planted steps |
| 4 | The Cleaner at level 10 (24): the run at 1.71x | Slip within ±15% | **Pass, read with the looser test: -1% to +4%** (12 to 96 steps over four settings). The probe's own test found no planted steps: at 1.71x a planted foot stays within 0.08 studs of its lowest point for only 1 to 3 frames, and the test needs 4. Allowing 0.15 or 0.25 studs, or keeping each step's end frames, it finds them, and on step 5's recording it reads +3% to +6% where its own test reads +7%. The point's 0.15 s fade overlapped 75 walk-offs: 14.8% of the ground the cleaner ran, 3.1% weighted by how much the point still held |
| 5 | Trained from level 5 to 6 while it runs | "WalkSpeed seen" 16 and 17.6; the run keeps playing and speeds up | **Pass.** WalkSpeed went 16 to 17.6 in mid-run, and 3 frames (0.068 s) later the run played at 1.254x instead of 1.140x; it never stopped. Over the recording: +7% (17 steps), the point over 0.6% of the ground, weighted |
| 6 | Guests (10 studs a second): the walk at about 0.7x | Slip within ±15% | **Pass.** Two guests (hip height 2.095 and 2.096), the walk at 0.746x: **0%** (22 steps) and **+2%** (12 steps); +8% and +9% with the looser test. The walk covers 13.44 and 13.19 studs a second at 1x on them (12.8 × hip height ÷ 2 = 13.4). The second guest's cheer after its snack froze 2 steps (+100%) over 0.5 s: finding 3, as in run 1 |
| 7 | Frame rate and Output | Steady; 0 errors | **Pass.** 60.0 frames a second over 10 s, the worst frame 31 ms, 30 guests and 3 staff drawn. The Output had only our own info lines and Studio's notes on the probe's camera: 0 errors, 0 warnings |
| 8 | Hand back with PR 74 in the build | 129 / 1290831598 on `PlayerData_playtest3` | **Pass.** 0 keys there; Edit, never saved |

**Result: pass.** The cleaner now runs in step at every level: its planted
feet slide 5% at level 5 and -1% to +4% at level 10, where main's slid 12%
with the walk and 91% under the point, which held its legs on 61% of its
walking. The point now fades as it walks off, so it holds the legs over
about 1% to 3% of the ground, in the first 0.15 s of each walk-off. A
cleaner trained mid-walk keeps running and speeds up within 0.07 s. Guests'
feet slide 0% to +8%, where main's legs ran 41% ahead of the ground.

## Score: 4/10

**Why:** In Studio (2026-12-25, on main d8729f2 with PRs 75 to 77) the
cleaner's planted feet slid 5% as far as its body moved at level 5 and -1%
to +4% at level 10, where on main they slid 12% with the walk and 91% under
the point, which held its legs on 61% of its walking; a guest's feet slid 0%
to +8% instead of -41% (legs running ahead), and a cleaner trained mid-walk
kept running and sped up within 0.07 s, at 60 fps with no errors. Held at 4
because it fixes a glitch more than it adds fun: players feel a cinema that
looks finished rather than notice feet, and a guest's wave or cheer after a
snack still freezes its first steps to the seat.

**What would raise it:** our own wave, cheer and point that move only the
arms (D-018's [Release] animations), so no emote holds a walker's legs, and
a real hand-over and wipe for staff: about 5.

## Follow-ups

- [Release] Arms-only wave, cheer and point (finding 3; D-018).
- [Release] The cleaner stands still about a third of the time at level 10
  (0.25 s ticks; PR-072 follow-up 3): only if guests per minute ever pass
  76.8.
- The probe (`studio-kit-74/probe/`) needs its looser test for strides faster
  than about 1.5x: a planted foot spends too few frames near its lowest
  point for the 4-frame test at 50 to 60 frames a second.
