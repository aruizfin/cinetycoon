# PR #47: Menus round 2: a counter's bubble opens Staff at who fixes it, hold BUY to buy more

| | |
| --- | --- |
| PR | [#47](https://github.com/aruizfin/cinetycoon/pull/47) |
| Code tested | `claude/project-thread-1cubxq` @ `3ed413c`, which is main `73a454d` (PR 42, catalog wave 1) plus the PR. Before the test Studio held main `a03c46e` exactly (89 of 89 scripts, checked by length and checksum). 18 scripts were patched in: the 13 that #42 changed on the way to `73a454d` (one new, `Logic/CardPictures`) and the PR's 5 (one new, `Logic/HoldToBuy`). All 91 were then checked against `3ed413c`. For the test only, `PlayerData` saved to a new store, `PlayerData_menustest2`, so the first Play made a brand-new save |
| Follow-up | `d1a9974` fixes both findings: a bubble slides sideways clear of Roblox's chat (finding 1), and a mouse hold stops buying off its button (finding 2). Re-checked 2026-12-08, about 01:16 to 01:30 UTC, at `97fd4c9` (main `0918057` plus the PR): R1 and R2 pass (below) |
| Decision | D-041 (DECIDED 2026-12-07, option A). Round 2 is docs/19-MENUS.md section 4, [Release] built early; no new decision |
| Tested | 2026-12-07, about 21:40 to 22:08 UTC. Claude played solo in Studio on a test save, approved by Andres's card "Yes, on a fresh test save" (his own save was never loaded). Reduced Motion, a finger's slide, a real phone and 2 players are Andres's |
| Result | **Pass, with 2 findings, both fixed in `d1a9974` and re-checked (R1 and R2 pass)**. All 8 planned steps did what they should: the ticket booth's bubble opened Staff with the gold ring, build mode let the click through, the right row scrolled into view at phone size, and holds bought level after level at a safe pace with no lost or extra buys. Then the snack bar's bubble failed 4 times out of 5 from where you start: Roblox's chat took the clicks (finding 1). Output showed no errors |
| Score | **7/10**: Tapping a busy counter's bubble opens Staff at the worker who fixes it with a gold ring, also at phone size and now clear of Roblox's chat on a PC (3 of 3 taps in the re-check), and holding BUY or TRAIN buys level after level at a safe pace that stops when the mouse slides off and never adds a buy on release, so the menus are quickest exactly when the cinema gets busy; not 8 until a tap sound is in and Andres has tried the rows and the hold on his phone |
| Score before the re-check | 6/10: the snack bar's bubble sat under Roblox's chat from where you start, so its tap went to the chat, and a mouse hold kept buying off the button (both fixed in `d1a9974`) |
| Expected score | 7/10 (from the PR, before the test) |

How it was checked:

- **Code and save.** I listed every script (89, all equal to main
  `a03c46e`) and patched in the 18 scripts in 5 batches. Each patch checks
  the file before and after it changes it. A read of the test store before
  Play showed no save there, so the test started from the starter cinema
  with no staff (a bubble shows only while nobody works its counter).
- **Helpers on the client**: each bubble's place on screen, shown and
  tappable or not; the gold ring sampled every 0.05 s (how long it shows,
  how many times it brightens); every `Upgrade_*` level change with its
  time; every click with its time and whether a GUI took it; every toast.
  **On the server**: every `RequestUpgrade` with its time. In Studio the
  client and the server share one clock, so the times compare.
- **Clicks** with Studio's mouse input at the bubbles' and buttons'
  on-screen centres; holds as a mouse button kept down. **Dev commands**
  (`/setcash N`) in the chat box.
- **Phone size.** The Staff panel resized on the client to 531 x 279 px
  (an iPhone SE held sideways under a 58 px top bar), as in PR 41's test.

## Steps

| # | Step | Result |
| --- | --- | --- |
| S1 | **Bubble opens Staff**: click the ticket booth's "3 waiting" bubble (top right, at (1082, 13)) | **Pass.** Staff opened, with the gold ring on the Cashier card: it brightened 3 times and showed about 1.75 s (sampled; 2.1 s by design) and then went. The card said "Booth: 6 waiting" in red |
| S2 | **With Upgrades open**: click the same bubble | **Pass.** The click closed Upgrades (it lands on the dark area round the menu) and did not open Staff: one thing per click |
| S3 | **Build mode**: the bubbles, and a click on one | **Pass.** In build mode both bubbles showed as not tappable (`Active` off, the tap button hidden). A click on the booth's bubble was not taken by any GUI, so it reached build mode, and no menu opened |
| S4 | **Phone size**: Staff at 531 x 279 px, scrolled to the bottom (the Cashier row cut off), closed, then a click on the booth's bubble | **Pass.** Staff opened at that size with the Cashier row scrolled back into view (from 70 to 34 px: the row whole, 7 px under the top of the list) and the ring on it, 3 pulses. Size put back after |
| S5 | **Hold BUY**: `/setcash 5000`, Popcorn's BUY held 3.3 s | **Pass.** The first buy went 0.48 s after the press, then 7 more: 8 levels (LV 0 to 8) and $1,971, exactly their price. The server got 8 requests, 0.47, 0.42, 0.37, then 0.33 s apart (its limit is 0.25 s), and none after the release |
| S6 | **Hold with cash for one level**: `/setcash 1125` (the next level costs $1,025), held 2.8 s | **Pass.** One buy (LV 9, $100 left), then nothing while held; on release no "You need $X more" toast and no other toast. A quick click right after did show "You need $1,438 more for that.", so the toast watcher worked |
| S7 | **Quick click**: `/setcash 5000`, a 0.33 s click on the ticket booth's BUY | **Pass.** Exactly one buy (LV 1), one request, sent on the release |
| S8 | **HIRE, then hold TRAIN**: `/setcash 30000`, HIRE the cashier, hold TRAIN 3.3 s | **Pass.** "Cashier hired!", and the booth's bubble hid for good. The hold trained 6 levels (LV 2 to 7) with requests 0.47 to 0.33 s apart, then stopped when the next level ($10,107) cost more than the cash; no toast on release |
| + | **The snack bar's bubble** (top left from where you start, at (448, 70)), once orders came in | **Finding 1** (below): 4 of 5 clicks did nothing. With Roblox's chat hidden for one click, the same click opened Staff with the ring on the Snack Worker card, 3 pulses |
| + | **PC hold, mouse slid off**: hold the ticket booth's BUY, move the mouse about 180 px away, keep holding 2.5 s | **Finding 2** (below): it kept buying, 9 levels (LV 1 to MAX, $8,986) |
| - | **Reduced Motion, a finger's slide, a real phone, 2 players** | Not run: Andres's phone and a second player. Extra test windows can't be driven remotely |

Afterwards I put back main's 4 changed scripts, removed `Logic/HoldToBuy`
and pointed `PlayerData` back at "PlayerData_v1". Listing every script
showed all 90 equal to main `73a454d`, byte for byte, with no stray scripts,
and Studio was left in Edit mode. The test save stays in
`PlayerData_menustest2`; nothing reads that store.

## Findings

1. **On a PC, Roblox's chat took the clicks meant for the snack bar's
   bubble.** Roblox draws its chat over the game at the top left: in this
   1530 x 607 px window the messages took 475 x 137 px at (8, 12) and the
   box you type in 459 x 47 px under them. From where you start, the snack
   bar is to your left, so its "orders" bubble (146 x 60 px with its tap
   room) sat right under the chat. Of 5 clicks on it, 4 were taken by
   something other than the bubble (the click counted as used by a GUI, but
   the bubble's button never saw it), including one where the bubble had
   just seen the pointer come over it. The one that worked came after the
   pointer had rested there for about a minute, likely while the chat had
   faded. With the chat's window and input box turned off on the client
   for one click, the same click opened Staff at once. The ticket booth's
   bubble, top right, was never under the chat. So on a PC the headline
   tap failed for one of the two counters from the start view.
   Follow-up: fixed in `d1a9974`. Every frame, after the camera moves, a
   bubble that would overlap the chat slides sideways just clear of it
   (6 px of room), gliding there, and slides back over its counter when
   the chat is no longer in the way. `Logic/ScreenDodge` works out the
   shift from the chat's on-screen rects, which Roblox gives every game
   (`TextChatService`'s `ChatWindowConfiguration` and
   `ChatInputBarConfiguration`, `AbsolutePosition` and `AbsoluteSize`):
   the short way when both fit on screen, else to the right. 9 unit tests,
   one of them trying bubbles all over the chat's corner and checking none
   ends up under it. Re-checked: R1 passes (3 of 3 clicks).
2. **On a PC, a hold kept buying with the mouse off the button.** A finger
   that slides more than 12 px ends a hold (it is scrolling the menu), but
   the mouse had no such rule: with the pointer about 180 px away the hold
   bought 9 levels until the release. Sliding off is how a PC player says
   "stop" on a button. Follow-up: fixed in `d1a9974`. A mouse hold buys
   only while the pointer is on its button (`HoldToBuy.inside`, 2 tests);
   off it the hold pauses, back on it goes on, like a scroll arrow. The
   release of a hold that bought is still not a tap. Re-checked: R2
   passes (2 runs).

## Notes

1. **A snack bar's bubble needs orders**, and orders need ticket sales: in
   this test the cinema sold out with every seat dirty, and no orders came
   for over 3 minutes until the cleaner was hired. Not a bug, but a long
   wait for a test; hire the cleaner first next time.
2. **The ring shows about 1.75 s by the sampler, 2.1 s by design**
   (3 pulses of 0.35 s out and back). The sampler ran in a background
   Studio window, where waits run long, so it undercounts.
3. **The phone-size scroll jumps, it doesn't glide.** It happens while the
   menu fades in, so it reads as the menu opening at the right row.
4. **The new player guide's gold hand** over the snack bar (step 2) is a
   display-only billboard and was not what took the clicks: the chat was
   (finding 1).

## Re-checks

Played 2026-12-08, about 01:16 to 01:30 UTC, by Claude in Studio on the
same test store, `PlayerData_menustest2` (cashier at level 7 and the
cleaner hired, so only the snack bar's bubble shows and snack orders keep
coming; Andres's own save was never loaded). Studio held main `0918057`
exactly (91 of 91 scripts by length and checksum); the PR's 6 files were
patched in (2 new), and the listing then matched `97fd4c9` script for
script. Same helpers as the first test, plus the chat's rects, each
bubble's slide, a per-frame glide log, a scripted camera turn and a
per-frame log of the mouse and its button.

| # | Check | Result |
| --- | --- | --- |
| R1 | **`d1a9974`, finding 1**: from where you start, with the chat open, wait for snack orders and click the snack bar's bubble 3 times (closing Staff in between); also turn the camera so the bubble crosses the chat's edge and watch it glide | **Pass.** The chat's messages took 475 x 137 px at (8, 11) and its input box 459 x 47 px at (16, 149). The snack bar's "5 orders" bubble (146 x 60 px with its tap room) drew at (488, 40), slid 114 px right (5.05 studs) from where it would sit under the chat, and overlapped nothing. 3 clicks at its centre (562, 70): **3 of 3 opened Staff** with the gold ring on the Snack Worker card (3 pulses, about 1.7 s by the sampler). Turning the camera 25 degrees over 2 s, each way, logged every frame (76 frames each): the slide glided from 118 to 340 px and back from 335 to 115 px, never more than 9.7 px in one frame, and the bubble was under the chat in 0 frames |
| R2 | **`d1a9974`, finding 2**: hold a BUY, slide the mouse about 150 px off it for 2 s (no buys), slide back on (buys go on), release on the button (no extra buy) | **Pass, twice.** `/setcash 200000`. Soda (level 0 of 5): the press, then buys at 0.48, 0.95, 1.36 and 1.73 s; the pointer left the button at 1.87 s and stayed 150 px above it for 2.53 s with **no buy**; back on at 4.40 s, a buy 0.08 s later took it to MAX; released at 5.93 s, nothing after. Hot Dog (level 0 of 5): 3 buys, 2.53 s off with none, back on: 2 buys to MAX, nothing after the release. The server's requests were 0.33 to 0.47 s apart (its limit is 0.25 s), and no "You need $X more" toast showed |

Afterwards I put back main's 4 changed scripts, removed `Logic/HoldToBuy`
and `Logic/ScreenDodge` and pointed `PlayerData` back at "PlayerData_v1".
The listing showed all 91 scripts equal to main `0918057`, byte for byte,
with nothing in ServerStorage, and Studio was left in Edit mode.
