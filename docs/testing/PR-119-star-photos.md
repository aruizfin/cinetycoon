# PR #119: Catch it on camera, photos of the stars

| | |
| --- | --- |
| PR | [#119](https://github.com/aruizfin/cinetycoon/pull/119) |
| Follows | Andres's playtest of the beta, 2026-12-27: "I can only see him and he pays me more. I don't grab nothing from him", and "there's a legendary. Oh, you can catch it" |
| Tag | [Release] |
| Code tested | `catch-on-camera`: round 1 at 0b2f781, round 2 with the three fixes it led to (3dff498, 863eea6, fb6fe86). What came later is documents, tests, a drawing tool, the photo spot's places worked out from the kerb instead of written down (the same places), and the join with the early game (PR #116), all checked outside Studio |
| Decision | D-103, second part (DECIDED by Andres's card, 2026-12-27 10:08 UTC). Replaces D-013's guestbook menu, adds a stop to D-045's way in, adds photos to D-082's appeal |
| Tested | 2026-12-27, by Claude: the test suite, the whole game played outside Studio, then two rounds in Studio on new test cinemas (stores `PlayerData_photo1` and `PlayerData_photo2`), desktop view and the iPhone 7 simulator |
| Result | **PASS** after a fix: round 1 found the Star Wall's frames empty, round 2 has every photo in them |
| Score | **7/10** (Andres's card promised 8): the arrival, the catch and the wall all work, but from a star's 4th to its 9th visit there is nothing new to win |

## What changed

| | Before | Now |
| --- | --- | --- |
| A Legendary or Mythic arrives | Walks in at the door; a banner for 4 seconds | Stops on a red carpet in the street, before a wall with your cinema's name, a dozen fans and lights, for 45 seconds at most |
| What you do | Nothing | A button takes you behind the camera from anywhere, build mode too. Three photos to catch its one perfect moment |
| What you keep | Its ticket | The best photo of each of the nine creatures, on your Star Wall, in the pose you caught |
| Coming back | Nothing | A better photo, then a signed one; the frame is silver at 3 visits and gold at 10 |
| Rares and Epics | Watch them | A "Photo" button over them until theirs is on the wall: one tap |
| What it is worth | | 10 appeal for each photo star while the wall stands (190 for all nine). No cash |

Save change: v23 adds a map `photos`, empty in older saves. No upload: a photo
is the game's own model in the caught pose.

## Checks

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The game as it stands in Studio, and an older save | PASS | 67 of 67 changed scripts right; a v21 save opens with an empty album, no errors |
| 2 | Before the first Legendary | PASS | A Rare's visit says nothing about photos |
| 3 | The first star: carpet and invitation | PASS | Glu Glu's banner, the carpet with its fans, "Glu Glu poses for you!" for 45 seconds |
| 4 | The camera, on time | PASS | A photo at 1.6 s of his brain freeze: "Perfect!", 3 stars, the card with "+30" and Hang it |
| 5 | Hang it | PASS | The Star Wall is in the hand in build mode, free; placed, appeal goes from 130 to 160 and the first cinema star comes with it |
| 6 | The photos on the wall | PASS after a fix | Round 1: every frame was empty. Roblox draws no model in a board under a part in the world; the boards hang in PlayerGui now. Round 2: all ten prints draw, "2 of 9 photos", "???" and "Not met yet" for the others |
| 7 | The other two moments | PASS | Stellina's wink at 1.2 s: perfect. The Pellicano: his honk is "Cute! But wait for it." with 2 stars, a photo at 0.6 s "Too late!" with 2, then the time ran out and the best one stayed |
| 8 | Next visits | PASS | Third visit: a silver frame. After a perfect photo the next one is signed, letter by letter, and a worse photo that gets signed doesn't replace a better one. `/photo visits 10`: gold |
| 9 | One tap on a Rare | PASS | Hop Hop: "+10", "It's on your Star Wall now!" |
| 10 | A star while you build | PASS | A notice; a tap on it closes build mode and is behind the camera in 1.1 s. The X sends the star on |
| 11 | A star nobody comes to | PASS | Leaves after exactly 45.0 s and buys its ticket |
| 12 | Another star at the same time | PASS | It waits outside and comes as the first one leaves |
| 13 | A Mythic | PASS | Diamond Stellina: "MYTHIC GUEST!", four gold searchlights, a gold frame |
| 14 | Take the wall away, UNDO | PASS | The photos go, appeal falls from 200 to 130 and a cinema star with it; UNDO brings all of it back |
| 15 | One floor down, leave and come back, start over | PASS | 0 of 10 prints drawn below, 10 back up; the album is still there after leaving; `/resetdata` empties it |
| 16 | iPhone 7 simulator (666 x 374) | PASS | The invitation, the camera and the card fit |
| 17 | Output | PASS | No error of ours in both rounds |
| 18 | Whole suite and checks | PASS | 2,683 passed, 0 failed (209 new) on the joined code; StyLua, Selene and luau-lsp clean. One test plays a cheater: photos of someone else's star, too many, from far away, after the time |
| 19 | The whole game outside Studio | PASS | Joined with the early game, a bot plays all 57 goals with a mouse and on a phone, 0 wrong. Before the join: two players at once, 41 right, 0 wrong; 24 star visits in a row: every stop ends, no carpet and no fan stays |
| 20 | Cinemas saved by the beta | PASS | 12 real test saves (v21), from the 3rd goal to the last: each opens as v23 with every thing in its place and an empty album |

Two smaller things Studio showed, both fixed and checked there: the camera
rises when the card comes, so the star walks off under it and not through it;
and the door's carpet has no searchlights after a photo stop, because they
stood where the camera is.

## The score, honestly

| Question | Score | Why |
| --- | --- | --- |
| Does it impress? | 8 | A crowd, a wall with your name and a star in front of your own cinema |
| Do you catch it? | 7 | One tap at the right time, with a clear picture of what to wait for. One game a star |
| Do you keep something? | 8 | Your photo, in the pose you caught, on a wall everybody sees |
| Does the 5th visit still matter? | 5 to 6 | From the 4th to the 9th visit nothing new |
| Rares and Epics | 6 to 7 | A photo each, once |

Seen and left alone: a star's gold outline shows through walls, as before;
the "Photo" button over a Rare has no gamepad key yet.

The last look in Studio at the photos and the early game together, with the
building rebuild joined in too, was on 2026-12-28 (store `PlayerData_photo3`):
**PASS**, 7 of 7. It showed two things to polish, and
[PR #120](PR-120-photo-notice.md) does both: the notice of check 10 lay as a
wide bar over the cinema, and a star's gold outline ran over the photos.

Pictures: `/mnt/project-files/star-ideas/catch-on-camera/studio/`, 01 to 19.
