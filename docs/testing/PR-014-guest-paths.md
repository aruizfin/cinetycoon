# PR #14: Guests walk around what players build, and through doorways

| | |
| --- | --- |
| PR | [#14](https://github.com/aruizfin/cinetycoon/pull/14) |
| Code tested | `feature/guest-paths` @ `319a685` (on top of #13 @ `95deaee`); all 38 scripts byte-for-byte match. Steps 1 and 2 were also run on the earlier head `213c268` |
| Tested | 2026-12-05, Claude solo in Studio; 2 players not run |
| Result | **Pass** on all 9 steps, no red errors in Output; 1 visible flaw (finding 1) |
| Score | **6/10**: guests now walk around what you build and through doorways, and walled-in seats get a clear warning, so a built cinema behaves like a real one; but every guest's arm passes through the doorway post, and it adds no new fun by itself |

How it was checked: build requests were sent the same way the build menu sends
them (the menu itself was tested in PR #11). A server probe watched every
walking guest 20 times a second: whether its feet were inside a built item,
where it crossed the wall line, whether it stalled while it still had
somewhere to go, and how far its body went into a doorway.

For steps 2 to 9 the seats were walled in on three sides (10 walls, the
screen as the fourth side) with one Doorway in the front wall. That walled area
with its doorway is still in Andres's save, so the feature can be seen by
pressing Play.

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. Starter cinema | Pass | Before any walls (on `213c268`; `319a685` only changed how guests face in lines), 8 guests walked entrance, ticket line, snack line, seat. Feet never inside an item while walking, here or in any later step (the only hits: a few frames standing up out of their own seat). 0 stalls. Server frames at most 20 ms. No "can't walk" message |
| 2. Walls with one Doorway | Pass, but see finding 1 | Every guest went in and out through the doorway: 45 crossings checked, all inside the opening. No message while the doorway was there |
| 3. Doorway swapped for a wall | Pass | At once: "Guests can't walk to 12 places in your cinema. Leave a way in, or build a Doorway." (12 = the seats). Guests then walked through the wall to their seats, no stalls |
| 4. Doorway back | Pass | No message; guests used the doorway again |
| 5. `/guests 20` | Pass | 30 in line. One 70 ms server frame (66 ms on the client) when the 20 appeared, otherwise at most 20 ms. 0 stalls, no pausing at corners, feet never inside an item |
| 6. `/legendary` | Pass, but see finding 1 | The Pellicano went around too: in through the doorway (crossing the middle, x = -400.0) to a seat, fitting under the 8-stud opening. On its diagonal approach its beak went 1 stud into a post, and its wings touch both posts |
| 7. Walled in, Stop, Play | Pass | The message showed once on joining, and nothing more in the next 8 s |
| 8. Plants shorten the line | Pass (see finding 3) | With 2 plants where the line folds at the end of the yellow strip, the line went from 12 to 6 at once. The 6 behind got a 😠 marker and walked out to the exit around the plants (all gone within 7 s); the 6 in front stayed; no new guests joined |
| 9. Wall built in front of a walking guest | Pass | The guest turned and went around the end of the new wall (its middle never closer than 0.23 studs), then later reached its seat through the doorway. That guest was walking from the ticket booth to the snack bar, not to a seat; the same reroute code handles both |
| 10. 2 players (optional) | Not run | Needs a person in the extra windows |

## Findings

1. **Every guest's arm goes through a doorway post.** Guests are 3.7 to 4.7
   studs wide with their arms, and the opening is exactly 4 studs (2 cells).
   Routes run through the middle of one of the two opening cells, 1 stud off
   the doorway's centre, so one arm passes 0.75 to 1.0 studs into a post: 22
   of 22 guests measured. The Pellicano (4 studs across the wings) touches
   both posts and its beak went 1 stud in. Since every guest uses the doorway,
   this is the most visible flaw. Fix: walk doorways on their centre line (a
   corner in the middle of the opening), and maybe a 3-cell opening or
   thinner posts.

   Follow-up: fixed in `94f0f08`. A walk through a doorway now follows the
   opening's middle line, lined up 3 cells before it (1 cell where something
   is built closer, and not at all where even that is blocked), and the posts
   are 1 stud thick instead of 2, so the opening is 6 studs wide: 0.65 studs
   to spare for the widest guest, 1 stud for the Pellicano's wings, and the
   beak is lined up before it reaches the wall. Re-check: steps 2 and 6.
2. **Arms also brush walls that guests walk beside.** Routes keep a guest's
   centre 0.6 studs (0.3 cells) from a blocked cell, about half a guest's
   width, so walking along a wall puts the near arm up to 1 stud into it (seen
   on guests walking out past the front wall). Feet never go in. Cosmetic,
   but it adds to finding 1.

   Follow-up: in `94f0f08` straight walks keep 0.45 cells (0.9 studs) from a
   blocked cell instead of 0.3, the most that still lets guests walk a
   1-cell aisle. Arms brush less, but not never: a guest walking the middle
   of the cell next to a wall still puts the widest arm about 0.85 studs
   past the wall's face. Keeping guests a whole cell off walls needs the
   route search to prefer the middle of an aisle; left for later.
3. **Step 8's wording.** Plants placed straight past the end of the yellow
   strip do nothing, because the line doesn't continue straight there: it
   folds sideways, and spots 7 to 12 come back along the other side. The
   plants have to go on the fold. Also, the 6th guest stands at the very end
   of the strip, so an item placed right past it touches that guest (feet
   against the pot, about 0.1 studs in). Suggest rewording the step, and
   maybe ending the last spot half a cell earlier.

   Follow-up: in `94f0f08` guests within a fold of a long lane stand 3.25
   studs apart instead of 3.5, so the 6th stands 1.75 studs inside the end
   of the strip (was 0.5). Step 8 in the PR now says to put the plants on
   the fold.
4. Small code nit: in `Build.luau` the comment "The same quarter turns as
   BuildGrid.rotate." now sits above `cellOf` instead of `turn`.

   Follow-up: fixed in `94f0f08`.

## Re-check after the fixes

Tested 2026-12-05 by Claude in Studio on `8f7327e` (all 38 scripts
byte-for-byte match), with the same walled seats and doorway. Collisions were
checked with exact part geometry this time (`GetPartsInPart`), not only
bounding boxes.

| Step | Result | Evidence |
| --- | --- | --- |
| R1. Through the middle, lined up, no arm in a post | **Partly** | The doorway is now 6 studs wide (1-stud posts, x -403 to -397). Guests cross the doorway line 0.4 to 0.5 studs from its middle (16 crossings, in and out; was 1 to 1.5). But they are not lined up before it: coming from the snack bar they are 5.4 to 7.4 studs off the middle 6 studs before the doorway, 3.3 to 4.2 at 4 studs, and still 0.7 to 1.1 at 2 studs. In the last batch, 4 of 6 guests touched a post or the wall beside it with an arm, their popcorn bucket or both arms (exact contacts in 2 to 55 checks); 2 were clean |
| R2. The Pellicano lined up, beak and wings off the posts | **Fail** | It crossed the doorway's middle (x -399.7) to a front-row seat, but its beak (mouth, slate, hook) touched a post in 58 checks on the way in |
| R3. Plants on the fold; the 6th guest clear of a plant right past the strip | Pass | Line 12 to 6 at once; 6 grumpy guests walked out (all gone within 7 s); no new guests joined. The 6th spot is now 1.75 studs inside the strip, and the two plants placed right past the strip touch nobody. The 6th guest's arm does reach into the leaves of the fold plant right beside it (cosmetic) |
| R4. Arms brush walls less | Not seen | Guests walking along the outside of the front wall still put an arm into it (exact contacts with both arms for 2 of 6; bounding-box overlap up to a whole arm on the way out). 0.9 studs of clearance is still less than half a guest's width (1.9 to 2.4 studs) |

**Likely cause of R1 and R2:** the line-up is only added on the route leg
that crosses the doorway. Coming from the side, the route's previous corner
sits right in front of the doorway, so the 3-cell run-up point would be
behind that corner and is rejected ("no walking back"). The 1-cell run-up is
used instead, and the guest still arrives diagonally, sweeping past the post
and the wall beside it. Walks to the front row of seats (about 2 cells past
the doorway) can't use the 3-cell run-up on the far side either. Suggestion:
plan the run-up from the corner before the doorway (replace that corner with
the run-up point), and choose the distance before and after the doorway
separately.

Follow-up (R1, R2, R4): fixed in `ceb8053`. A walk through a doorway is now
planned in three parts: on to the run-up point 2.5 cells (5 studs) in front
of the opening's middle, straight along the middle line, then on from the
run-up point past it. The two run-ups are chosen separately (2.5, 1.5 or 0.5
cells, as far as the middle line is clear), and the one before the doorway
reaches further out than where the guest comes from only when the guest
comes from the side. In a copy of this save's layout every walk from the
snack line to each of the 12 seats joins the middle line 2.5 cells out; the
Pellicano's beak (2.6 cells) clears the posts when it turns onto the line
from 1.9 cells out. For R4, routes keep a cell off walls where there is
room: A* adds a cost to steps next to a blocked cell, and straight lines keep
0.95 cells (1.9 studs) from blocked cells away from the ends of a walk, so
the walk out to the exit no longer runs along the front wall. In a 1-cell gap
(like the one between the front wall and the front row here) an arm still
reaches the wall: that is the layout, not the route. Re-check: R5 to R7 in
the PR.

## Re-check round 2 (last round)

Tested 2026-12-05 by Claude in Studio on `18afe41` (GuestPath was the only
script that changed; it matches byte for byte), same save. Two batches: 22
guests, 2 of them Pellicanos, went in through the doorway; 10, both
Pellicanos included, also walked out to the exit. Collisions checked with
exact part geometry.

| Step | Result | Evidence |
| --- | --- | --- |
| R5. In and out down the doorway's middle, no arm, bucket or both arms in a post or the wall beside it | **Pass going in, fail going out** | In: every guest lined up on the middle line before the doorway (0.6 to 0.9 studs off it 6 studs out, 0.3 to 0.5 at 2 studs) and crossed 0.2 to 0.4 off the middle, with no contact at all with the doorway or the wall beside it (22 of 22). Out: guests come from their seats beside the front row, so the run-up inside is short. They were 1.3 to 1.8 studs off the middle 2 studs before the doorway, crossed 0.4 to 1.4 off, and 6 of 10 touched a post with a hand, an arm or their popcorn bucket (3 to 19 contacts each) |
| R6. The Pellicano lines up; beak and wings off the posts, in and out | **Pass going in, fail going out** | Both Pellicanos lined up 5 studs out (0.6 off), crossed 0.2 off the middle and touched nothing going in. Going out, one touched a post with its wing (19 contacts) and the other with its popcorn bucket (10) |
| R7. Walking out, about a cell off the walls and around the corner | Pass | After the doorway, the closest any of the 10 came to a wall was 2.33 to 2.58 studs (their middle to the wall's face); 3 brushed the front wall's corner with a hand for a single check each |

Known limits seen (cosmetic, left for later as agreed):

- **On the way out of a doorway**, guests sitting near it get only a short
  run-up, so arms and buckets still catch the posts.
- **1-cell gaps** (between the front wall and the front row, and between the
  side walls and the row ends in this layout): every guest who walks one puts
  an arm, and often the popcorn bucket, into the wall. There is no room.
- **Lines beside a wall**: in this layout the walled area was built right
  next to both counters' lanes, so guests standing in the lines touch it with
  an arm. Same cause as the 1-cell gaps.

## Score: 6/10

This is the piece that makes the "Your cinema" pillar work: aisles and doors
now matter, guests behave like people instead of ghosts, and a walled-in
cinema says what's wrong instead of breaking. Building into a line now shortens
it on the spot, with grumpy guests walking out, which is a nice small moment.
It doesn't add a new reason to play by itself, though, and the arm through the
doorpost is visible every time a guest walks in. Walking doorways down their
middle and the build UI pointing at unreachable seats would make it a 7, and
together with build mode's real UI and art it carries "Your cinema" toward the
8 or 9 that PR #11 aims at.

After round 2 it stays a 6: going in, the doorway is now clean every time,
and the walk out keeps a cell off the walls. Arms and buckets still catch the
posts on the way out, though, and in 1-cell gaps. The build UI pointing at
unreachable seats is still the step to a 7.
