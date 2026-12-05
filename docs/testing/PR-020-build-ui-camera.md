# PR #20: Build mode UI slice 1: the build camera

| | |
| --- | --- |
| Code tested | `feature/build-ui` @ `e22a8f3` (the onboarding branch plus the build camera and the HUD test's fixes); all 57 scripts byte-for-byte match |
| Decision | D-020 (the UI plan), docs/05-UI.md 5.1, 5.2 and 4.2 |
| Tested | 2026-12-05, Claude solo in Studio (a 1278 x 607 window, chat open), on Andres's save. Step 10 (phone emulator) not run: Studio's emulator can't be driven from here. Step 11 not run: shift lock is off in this Studio's user settings (Shift does nothing). Step 12 (pinch on a real phone) is Andres's |
| Result | **Pass** on steps 1 to 9 apart from 1 bug: in build mode WASD and the arrow keys still walk your character while they pan the camera. No errors in Output |
| Score | **6/10**: building is the core of the game, and you can now see your whole cinema from above and move around it smoothly, with no prompts going off by mistake; held back by your character walking off while you pan with WASD, and the catalog and action bar still being placeholders |

Part A (re-checks of the HUD test's fixes) went into the two logs it names:
HUD R1 in [PR-018-hud.md](PR-018-hud.md) and staff R3 and R4 in [PR-017-staff.md](PR-017-staff.md). All
three pass.

How it was checked: a client probe recorded the camera every frame
(position, direction, type), the character's position and move direction,
the build-mode and HUD objects, the proximity prompt service and the touch
controls, while I pressed the real keys and clicked and dragged with the
real mouse.

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. Enter | Pass, see finding 1 | B on the plot: the rail went, and the camera flew in 0.40 s from behind my character to 55 degrees down, looking from the street side over the cinema. All 7 land tiles I own were on screen above the catalog (screen y 135 to 409; the catalog starts at 464). Top right: `<`, `>` (71 px) and a gold DONE (142 x 71). No prompts (ProximityPromptService off) and no touch buttons. But WASD still walked my character (finding 1) |
| 2. Pan with keys | Pass | W, A, S, D and the arrow keys moved the view along the screen (W up the screen), about 100 studs a second at the starting zoom, and it stopped at the plot's edges (the camera stayed between x -437 and -336) |
| 3. Zoom | Pass | The wheel zoomed smoothly from 140 studs down to 30.0 and back out to 140.0, and stopped at both. Holding I for 1 s took it from 140 to 30.5; holding O, back to 140. Five wheel notches with the mouse over the catalog left the zoom unchanged |
| 4. Right mouse button | Pass | A right-drag of 100 px left moved the view 32 studs; the floor point I grabbed stayed under the mouse (within 0.2 studs across the screen, 1.9 studs up and down for a 10 px vertical drag). A right click without a drag while browsing changed nothing |
| 5. Turn | Pass | E and `>` turned the view 90 degrees one way, Q and `<` the other; each was within 5 degrees of the new side after 0.23 s and fully settled by 0.48 s. After a turn, W moved the view 69.8 studs along the new forward and 0.0 across. Four E presses came back to the street side |
| 6. E does not sell | Pass | Standing at the booth with 12 waiting, 4 presses of E in build mode turned the camera and sold nothing (cash unchanged, no sale of mine). After DONE, E sold a ticket again |
| 7. Build with the new camera | Pass | Seating, Seat ($50), aimed with the mouse, R, click: "Seat placed!" (seat_37, $50 taken), with the ghost kept for another. A right click took the ghost away. Clicking the seat showed MOVE / ROTATE (R) / SELL +$25 / BACK; a right click deselected it. Selected again and sold with two presses: "Seat sold!", the layout back as it was |
| 8. Leave | Pass | DONE: the camera flew back in 0.35 s to where it was, the rail and the prompts came back, and S walked my character again. Six quick B presses left me out of build mode with the normal camera, prompts and touch buttons; one more B gave the build camera and top bar as in step 1 |
| 9. Away from your plot | Pass | 30 studs past the plot's east edge, Build turned half transparent, pressing it showed the note "Go back to your cinema to build.", and B showed the same words just above the catalog's spot. Back on the plot, Build looked normal and B opened build mode |
| 10. Phone | Not run | Needs a person with Studio's device emulator |
| 11. Shift lock | Not run | The place allows it, but this Studio's user setting has shift lock off, so Shift does nothing; turning it on means changing Andres's settings |
| 12. Pinch | Not run | Andres's step, on a real phone |

No errors in Output from the game (one line from my own probe script).

## Findings

1. **WASD and the arrow keys still walk your character in build mode.**
   While they pan the camera, they also move your character: A, S, D and
   the up arrow each walked it about 13 studs in 0.8 s (W only stopped
   because a wall was in the way). The build camera turns the controls off
   through the PlayerModule it looks for in `PlayerScripts`, but in this
   Studio `PlayerScripts` holds only RbxCharacterSounds (a `PlayerModule`
   sits in `StarterPlayer`, and its table has no `GetControls`), so the
   controls stay on. Your character wanders off while you build, and
   leaving build mode flies the camera back to where it was, not to where
   the character went. Idea: don't depend on the PlayerModule. Sink the
   movement keys with ContextActionService at a high priority while
   building, or hold the character still (save and zero its WalkSpeed and
   jump, then restore them).

   *Follow-up: fixed in `1bdbb68`, both ways. While building,
   the movement keys (WASD, the arrows, Space, a gamepad's left stick and
   A) are sunk with ContextActionService at high priority, and the
   Humanoid's WalkSpeed, JumpPower and JumpHeight are 0, put back as they
   were when you leave (also after a respawn while building). Re-check R1
   below.*

Notes, not bugs:

- With the chat open the rail's buttons are 44 px (the smallest tap size)
  instead of 59, because the rail starts below the chat.

## Score: 6/10

Building is the core of the game (D-016), and until now you could not see
your cinema while you built. Now one press flies the camera up over the
whole plot in under half a second, and panning, zooming and turning are
smooth, stop at the edges, and come back cleanly. E turns the view instead
of selling by mistake, and Build tells you to go home when you are away.
It's a 6 rather than a 7 because WASD also walks your character while you
pan, and the catalog and the action bar are still the placeholders. With
the character held still and the catalog slice: about 7.

## State left behind

Andres's save: the cashier at level 1 (snack worker and cleaner not hired),
$7,757 (set back to what it was), layout unchanged (the test seat was sold).
DEV place saved as version 33, not published.

## Re-checks after `1bdbb68`

| Check | How | Expect | Result |
| --- | --- | --- | --- |
| R1 | Stand on your plot, note where your character is, press B, then hold W, A, S, D, each arrow key and Space for a second each; press DONE | The view pans with WASD and the arrows; the character does not move or jump (same position within 0.1 stud); after DONE the camera flies back to behind the character, and WASD and Space walk and jump at the usual speed | **Pass** (2026-12-05, on `feature/build-ui` @ `6d9198c`, which holds `1bdbb68`). In build mode the hold action was bound and the Humanoid's WalkSpeed, JumpPower and JumpHeight read 0. Each key held for 1 s panned the view: W 79.5 studs, A 47.6, S 116.8, D 118.7, up 118.4, down 118.6, left 116.7, right 118.4 (the shorter ones stopped at the plot's edge); Space moved nothing. The character did not move at all: 0.000 studs across all nine keys, no change in height and no Humanoid state change (no jump). After DONE the camera was back behind the character (4.6 studs from the head, looking at it, the same spot as before B), the hold was unbound, WalkSpeed 16, JumpPower 50 and JumpHeight 7.2 were back, W walked 15.9 studs in 1 s and Space jumped 7.3 studs |
