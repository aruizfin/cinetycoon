# Onboarding: the new-player guide (branch, no PR yet)

| | |
| --- | --- |
| Code tested | `feature/onboarding` @ `2d4d0ed` (the HUD branch plus the guide); all 55 scripts byte-for-byte match |
| Decision | D-029 (PROPOSED when tested; DECIDED by Andres on 2026-12-05), docs/08-ONBOARDING.md |
| Tested | 2026-12-05, Claude solo in Studio (a 1278 x 607 window), on Andres's save with `/tutorial`. Step 10 (phone emulator) not run: Studio's emulator can't be driven from here. Step 13 (a brand-new player) is Andres's |
| Result | **Pass** on steps 1 to 9, 11 and 12, with 1 bug: when Build is the last step, its card stays on screen over the build catalog while build mode is open. No errors or "Infinite yield" warnings in Output |
| Score | **6/10**: the guide gets a new player to a sale, a popcorn, an upgrade, a clean and build mode by doing each one, with a clear card, a hand and a gold line to follow, and hints that change the moment you can act; held back by the card left over the build catalog at the end, emoji pointers, no sounds, and on PC the Build button it points at is half under Roblox's chat window |

How it was checked: a client probe logged every change to the card (shown
or not, step, hint, Skip, green flash), the hand over the world (on or off
and where), the gold line, and the hands next to the rail buttons, while I
walked, pressed the real prompts and clicked the real buttons. The world
hand is a BillboardGui drawn on top of everything (AlwaysOnTop), which
Studio's screenshot tool doesn't capture, so I checked it from its
properties and its position on screen.

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. Start | Pass | `/staff 0`, `/tutorial`: a dark card with a gold edge at the bottom centre (560 x 87 px), "STEP 1 OF 5" in gold, "A guest is waiting! Press Sell ticket at your ticket booth." and a square Skip (72 px) on the right. The hand went on over the booth and the gold line ran from my feet to it; the line went off when I got within 8 studs |
| 2. Sell a ticket | Pass | The card flashed green and read "STEP 2 OF 5", "Your guest wants popcorn: hold Serve popcorn at your snack bar."; the hand and the line moved to the snack bar. From `/tutorial` to the first sale: 1.6 s, with a scripted straight walk (15 studs, 0.95 s) and an instant press, so a person will take a few seconds more |
| 3. Serve popcorn | Pass | With `/setcash 0` first: "STEP 3 OF 5", "Keep serving. When Upgrades shows a red dot, you can buy something.", no hand anywhere. `/cash 100`: 0.22 s after the cash arrived the hint read "You can afford an upgrade! Press Upgrades and buy one." and a 👈 bobbed right of the Upgrades button, pointing at it. No hand or line in the world on this step |
| 4. Buy an upgrade | Pass | Pressing Upgrades hid the card and the rail hand. I bought the Ticket Booth's level 1; closing the panel showed "STEP 4 OF 5" |
| 5. Clean a seat | Pass | With no trash: "When the film ends, guests leave trash. Keep serving until then." and no hand. When the film ended the hint changed at once to "Guests left trash. Hold Clean on a seat: nobody sits on trash." and the hand and line went to the nearest dirty seat; walking nearer another dirty seat moved the hand to it. Cleaning one showed "STEP 5 OF 5" |
| 6. Build | Fail, see finding 1 | A 👈 next to Build. Pressing Build hid both hands, but the card stayed on screen in build mode, still saying "Press Build to add some.", over the catalog. Pressing Done showed "ALL DONE!" and "You're running a cinema! Hire staff in Upgrades to make it run itself.", with a green flash and no Skip; it went after 6.1 s |
| 7. Skip | Pass | Skip took the card, the hand and the line away at once. Selling a ticket afterwards brought nothing back |
| 8. A step done early | Pass | Opening and closing build mode first hid the card and hand while it was open and changed nothing else. After steps 1 to 4 the clean went straight to "ALL DONE!" (no Build step) |
| 9. Hiring counts | Pass | Hiring the Cleaner during step 1, then selling and serving, went straight to "STEP 5 OF 5" (Build): the hire counted for both the upgrade and the clean |
| 10. Phone | Not run | Needs a person with Studio's device emulator |
| 11. No guide on a save that sold tickets | Pass | After Stop and Play: no card, no hand, `TutorialRun` not set |
| 12. Leave the save as it was | Pass | `/staff 0`, then hiring the Cashier in Upgrades put a level 1 cashier behind the booth again; it was still there after the rejoin |
| 13. A brand-new player | Not run | Andres's step |

## Findings

1. **The last step's card stays over the build catalog.** When Build is
   the last step left, opening build mode finishes the guide, but the card
   keeps showing "STEP 5 OF 5, Press Build to add some." with its Skip
   button on top of the catalog (the card's screen is drawn above build
   mode's) until you press Done. It covers part of the catalog and tells
   you to press the button you just pressed. When Build is not the last
   step the card hides in build mode as it should (step 8). Seen twice
   (steps 6 and 9); screenshot `onboarding-card-over-catalog.jpg`. Idea:
   hide the card while build mode or a panel is open even after the last
   step, then show ALL DONE.

   *Follow-up: fixed in `cf72d60`: an open menu hides the card at the end
   too, ALL DONE shows once build mode closes, and opening a menu while ALL
   DONE is up ends it early. Re-checks R1 and R2 below.*
2. **On PC the guide's last step points at a button that is half under
   Roblox's chat window.** The HUD test found that the chat covers the top
   of the Build button; the 👈 points there and the hint says "Press
   Build". Fixing the rail position (HUD finding 1) fixes this too.

   *Follow-up: the rail starts below the open chat since `8e7d7f7` (HUD
   branch, merged into this one in `1db6a44`). Re-checked as HUD R1 in the
   build camera test.*

Notes, not bugs:

- The 👇 hand sits 2.5 studs over the booth's counter, which is just under
  the booth's roof (6.3 against a roof at 7.0 to 7.4 studs). It is drawn on
  top of everything, so it shows through the roof, but it sits over the
  TICKETS sign rather than clearly above the booth.
  *Follow-up: since `cf72d60` the hand floats 2.5 studs over the top of the
  item it points at (above the booth's roof). Re-check R3 below.*
- From some camera angles the booth's "N waiting" bubble lands right behind
  the cash pill at the top of the screen.

## Score: 6/10

The first minute is where most new players quit, and this guide gets them
to a sale, a popcorn, an upgrade, a clean and build mode by doing each one.
The card is short and clear, the hand and the gold line make the next
thing easy to find, the hints change within a quarter of a second of you
being able to act, Skip works, and steps done early or done by staff count.
It's a 6 rather than a 7 because the end of it is untidy (the last card
over the build catalog, the Build button half under the chat on PC), the
pointers are emoji with no sound when a step is done, and it doesn't
remember progress after a rejoin. With those fixed and a sound per step:
about 7.

## State left behind

Andres's save: the cashier at level 1 (snack worker and cleaner not hired),
Ticket Booth level 1 and Popcorn Machine level 2 (bought during the test),
and $7,757 (set back to the starting amount, plus a few sales). DEV place
saved as version 31, not published.

## Re-checks after `cf72d60`

| Check | How | Expect | Result |
| --- | --- | --- | --- |
| R1 | `/tutorial`, do steps 1 to 4 (or hire the Cleaner as in step 9) so Build is the last step, then press Build | The card goes the moment build mode opens (nothing over the catalog). Press Done: ALL DONE shows with a green flash, no Skip, and goes after 6 s | **Pass** (2026-12-05, on `feature/build-ui` @ `5026564`, which holds `cf72d60`). Hiring the Cleaner in step 1, then a sale and a popcorn, left Build as the last step. The card went in the same frame build mode opened, and a screenshot of build mode shows nothing over the catalog. DONE: ALL DONE with a green flash and no Skip, gone 6.5 s later. Seen twice (R1 and again in R2) |
| R2 | Get ALL DONE on screen again, then press Upgrades within 6 s | The card goes at once and does not come back when the panel closes | **Pass** (same build). Upgrades pressed 2.2 s after ALL DONE appeared: the card went in the same frame the panel opened, and nothing came back after the panel closed (watched 6 s more) |
| R3 | `/tutorial`, step 1, look at the ticket booth from the side and from above | The 👇 bobs over the booth's roof (about 2.5 studs above it), not under it or over the TICKETS sign | **Pass** (same build). The hand's anchor sits at 9.90 studs, exactly 2.50 above the booth's top (its roof, 7.40), and bobs 0.8 studs up from there; a side view and a view from above show it clear of the roof and the sign (taken with the hand's always-on-top switched off for the capture only, as Studio's capture tool skips such billboards). The gold line still ends at the booth's foot (0.3 studs over the floor). The snack bar's hand sits the same way (9.9) |
