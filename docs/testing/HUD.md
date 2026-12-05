# HUD: cash pill, left rail, Upgrades panel, toasts, banner, counter bubbles (branch, no PR yet)

| | |
| --- | --- |
| Code tested | `feature/hud` @ `416c60d` (the staff branch with its two fixes, plus the HUD); all 52 scripts byte-for-byte match, AnnouncementController removed |
| Decision | D-020 (DECIDED): UI plan steps 1 to 3, docs/05-UI.md section 12 |
| Tested | 2026-12-05, Claude solo in Studio (a 1278 x 607 window), on Andres's save. Step 11 (device emulator) not run: Studio's emulator can't be driven from here. Step 12 (2 players) is Andres's |
| Result | **Pass** on steps 1 to 10, no errors or "Infinite yield" warnings in Output; 1 finding: on PC, Roblox's chat window covers the top of the Build button |
| Score | **6/10**: the HUD is how progress feels (cash counting up with a pop, a red dot that says you can buy something, an Upgrades panel that says what each level earns, a banner for the Legendary), and it frees the bottom of the screen; held back by emoji icons, no sounds yet, and the chat window blocking the Build button on PC |

How it was checked: client probes read the HUD's own objects (texts,
colours, sizes, positions, UIScale and tween values) every frame while I
clicked the real buttons with the mouse and pressed real keys, and logged
every toast and banner, the chat lines, and Roblox's own interface objects
under the mouse. Screenshots of each screen are in the library.

## Checks

| Step | Result | Evidence |
| --- | --- | --- |
| 1. The new HUD | Pass | Cash in a dark pill with a gold coin, in Roblox's top bar row, centred in the free part of the bar beside Roblox's buttons: "6,929". On the left: Build (hammer), Upgrades (star), Shop (cart, half transparent), each with a caption. No bottom buttons, no "Guests in line" text. Output clean |
| 2. Cash | Pass | `/cash 500`: the number counted up starting 0.07 s later, the pill popped to 1.1x and flashed green; the Upgrades red dot showed. Counting to $124,500 took 0.38 s and switched to the short form on the way: "98,280", then "114.1K", ending "124.5K" |
| 3. Upgrades panel | Pass | Opened with a bounce (scale 0.85 to 1.015, then 1), the screen behind darkened, Upgrades got a gold outline. COUNTERS: Popcorn Machine "Lv 0, $3 a popcorn, next $4, BUY $40", then Ticket Booth "Lv 0, $5 a ticket, next $7, BUY $50" (cheaper first). STAFF: Cleaner "Lv 1, Cleans 10 seats a minute, next 16, TRAIN $580", Cashier "Sells 6 tickets a minute, next 11, TRAIN $1,088", Snack Worker "Serves 5 popcorn a minute, next 9, TRAIN $1,450". Unhired staff read "Not hired, Cleans 10 seats a minute, HIRE $400". Affordable buttons green with the price. The rows scroll: about 2.5 show at a time in this window |
| 4. Buy and hire | Pass | BUY $40 on Popcorn Machine: the button read "..." for 0.07 s, then "BUY $60" with a pop (1.15x); the row went to Lv 1, "$4 a popcorn, next $5"; the cash counted down $40 with no pop; the rows re-sorted (Ticket Booth first now). HIRE on the Cashier: a green "Cashier hired!" |
| 5. Can't afford | Pass | Prices I couldn't afford turned red on grey buttons. `/setcash 100` still left the two counters affordable ($50 and $60), so the dot stayed; at $20 every price was red and the dot went away. Pressing BUY $50 with $20: the pill shook 3 px each way and flashed red, and a red note said "You need $30 more for that." |
| 6. Closing | Pass | Pressing the dark area closed the panel (it faded out, the outline went off); pressing the X did the same; pressing an empty part of the panel did not close it |
| 7. Build | Pass, see finding 1 | Build opened build mode: the catalog at the bottom, Build read "Done" with a gold outline, and the hint "Pick something to build, or click something you built." sat right above the catalog. Done closed it, and B too. With the panel open, B closed it and opened build mode; in build mode, Upgrades closed build mode and opened the panel |
| 8. Toasts | Pass | At a FOR SALE sign with no cash: a red "You need $1,125 to buy this land." (the next tile's price), and holding E again turned it into "...  x2". Buying it: a green "Land bought! Your cinema can grow here." At the sold-out booth: an amber "SOLD OUT: every seat has a ticket holder. Clean seats to sell more." that stayed 5.0 s. With 3 notes showing, a 4th pushed the oldest out 0.15 s later instead of at its own time. Notes sit just under the top bar and never cover the cash pill |
| 9. Legendary | Pass | `/legendary`: the banner slid down with a bounce (overshoot, then rest), gold band, "⭐ LEGENDARY GUEST! ⭐" and "Ciak Ciak Pellicano is in your line! It pays x15.", a white shine swept across, and it faded after 4 s. The same line appeared in the chat in gold (#FFC828). `/legendary 2`: two gold chat lines, and the banner showed twice in a row, 8.6 s in all, the second waiting for the first |
| 10. Counter bubbles | Pass | `/staff 0`, `/guests 5`: a dark bubble with a gold rim "17 waiting" over the booth (above the SOLD OUT sign) and "2 orders" over the snack bar; both hide beyond 60 studs (MaxDistance 60). The booth's bubble went away for good once the cashier was hired (12 still waiting), the snack bar's at 0 orders; after `/staff 1` both stayed hidden |
| 11. Device emulator | Not run | Studio's device emulator can't be driven from here (StudioDeviceEmulatorService isn't reachable). Needs a person: iPhone SE, iPhone 14 Pro Max, iPad and 1080p |
| 12. 2 players | Not run | Andres's step |

No errors in Output from the game (one line from my own probe script). The
server ran at 16.7 ms a frame on average over the 16.5-minute session.

## Findings

1. **Roblox's chat window covers the top of the Build button on PC.** In
   this window the chat (top left, 475 x 137 px) covers the top 35 px of
   the Build button's 59, including its middle and the hammer. Clicks there
   go to the chat and nothing happens; only a strip at the bottom of the
   button works. Upgrades and Shop sit lower and work. On a phone the chat
   starts closed, so this is mostly a PC problem, but PC players usually
   have the chat open. Idea: start the rail below the chat window (or lower
   on the screen), or move the chat with TextChatService's
   ChatWindowConfiguration.
   *Follow-up: fixed in `8e7d7f7`: while the chat is open, the rail starts
   8 px below the chat window (as far as the room above the thumbstick
   allows); closed, it is centred as before. Re-check R1 below.*

Notes, not bugs:

- The land price in the note was $1,125, not the $500 in the test steps:
  Andres already owns two extra tiles, so the next one costs more. The
  wording is right.
- Build mode now has two "Done" controls: the rail's Done and build mode's
  own "DONE (Q)". Build mode's controls are still the placeholder (a known
  limit).
- The 3D staff name tags and the bubbles show faintly through the banner,
  which is very slightly see-through.

## Score: 6/10

The HUD is how players feel progress: the cash counts up with a pop and a
green flash, a red dot says "you can buy something", and the Upgrades panel
says what each level earns ("$4 a popcorn, next $5", "Sells 6 tickets a
minute, next 11"), cheapest first, so the next purchase is obvious. Every
"no" gets a short note, and the Legendary banner with its shine and gold
chat line makes the rare guest an event. It is tidy and leaves the bottom
of the screen to build mode. It's a 6 rather than a 7 because it's still
emoji icons and silent (no chime, buzz or fanfare), on PC the chat window
blocks the Build button, and phones aren't checked yet. With icon art, the
three sounds, the rail moved clear of the chat, and a phone check: about 7.

## State left behind

Andres's save: the cashier at level 1 (snack worker and cleaner not
hired), Popcorn Machine level 1 (bought in step 4), a third extra land tile
(4,1, bought in step 8), and $7,733 (set back with `/setcash` to what it
was before step 5). DEV place saved as version 30, not published.

## Re-checks after `8e7d7f7`

| Check | How | Expect | Result |
| --- | --- | --- | --- |
| R1 | PC window like the test's (1278 x 607), chat open; then close the chat (its button in Roblox's top bar) | Chat open: Build's top edge sits below the chat window and a click on the hammer opens build mode. Chat closed: within a second the rail moves back to the middle | **Pass** (2026-12-05, on `feature/build-ui` @ `e22a8f3`). Chat open (chat window 8 to 148 px down): the rail started 157 px down and Build's top edge sat at 225 px, with nothing of the chat under its middle; a click on the hammer opened build mode. Closing the chat with its top-bar button moved the rail back to the middle 0.11 s later (Build's top at 113 px); opening it again moved the rail back down. The buttons are 44 px (the smallest tap size) while the chat is open, as the rail then has less height |
