# PR #56: Playtest polish (dirty seats, quieter notices, staff tags, Upgrades fit, idle in line)

| | |
| --- | --- |
| PR | [#56](https://github.com/aruizfin/cinetycoon/pull/56) |
| Decision | None (findings 5, 7, 8, 9 and 10 of Claude's playtest of 2026-12-09). No save change |
| Code tested | `claude/project-thread-lu5u5m` @ `a7a7ef3` on main `b7454c0` (`f436585` plus the idle the step 0 check called for), then the fix the test found: `5e914d8`. Before the test Studio held main `b7454c0` exactly (107 of 107 scripts, listing hash 1786484245). The PR's 12 scripts were copied in and checked by length and checksum: `ShowController`, `StaffAnimationController`, `ToastController`, `TutorialController`, `Ui/Kit`, `Ui/UpgradesPanel`, `Systems/BoxOffice`, `Systems/GuestNpcs`, `Systems/Remotes`, `Systems/Staff`, `Logic/MenuLayout`, `Logic/TurnedAway`. After the copy: 107 scripts, every one equal to `a7a7ef3` but `PlayerData` (the test store's name; listing hash 2986525126); after the fix the same check against `5e914d8` (1736875369) |
| Tested | 2026-12-23, about 08:24 to 08:51 UTC, on Andres's card "Test, then show me first". A new test store, `PlayerData_polish1`. His own save was never loaded. 3 Plays (one on main first, step 0). Window 1530 x 596. A real phone and 2 players are Andres's |
| Result | **Pass after one small fix.** The guide keeps the "line is full" notice quiet and it comes back once the guide is done; dirty seats read DIRTY SEATS in orange with "Clean them to sell more", the booth's prompt says "Clean seats first", and its notice says how to clean; a clean full house still reads SOLD OUT in red; staff tags shrink with distance and are gone past 40 studs; the Upgrades board shows every button whole at Andres's window size; guests waiting in a line stand in a calm idle. Found and fixed: a new toast over an open menu showed a place lower for 0.15 s, 41 px over the menu's title plate. Step 0 found the real cause of the frozen guests: their idle animation, not a stuck walk |
| Score | **6/10**: Five things a new player tripped over in the first 20 minutes are gone: dirty seats no longer look like a full house (orange DIRTY SEATS, "Clean seats first", a notice that says to clean or hire a Cleaner), the guide is no longer interrupted by "hire a Cashier", toasts no longer pile up over a menu, staff tags no longer cover the screens' signs, the Upgrades board no longer cuts off its buttons on a short window, and guests in line stand calmly instead of looking frozen mid-step. Held back because it adds nothing new to do, a toast still touches the grown Upgrades board's title plate on a short window, and phone and 2 players aren't tried |
| Expected score | 6/10: it takes away five things a new player trips over in the first 20 minutes (a misleading notice, one too early, piled-up toasts, cut-off buttons, frozen guests), but it adds nothing new to do (from the PR, before the test) |
| Why not 7 | Removing irritations makes the first minutes smoother, but players notice a missing problem far less than a new thing to do. The optional "clean every seat in reach" sweep (finding 5) is left out until Andres picks it |

How it was checked:

- **Code and saves.** The whole script listing was checked before and
  after every copy (above). Every step ran on the new test store
  `PlayerData_polish1`; `STORE_NAME` went back to `PlayerData_v1` after
  the test and was checked byte for byte.
- **Driving it.** Real clicks on SKIP, the HUD rail, HIRE and BUY and the
  menus' X; dev commands typed in chat (`/cash`, `/staff 0`); the booth's
  and a seat's prompts pressed from the client (`InputHoldBegin` with the
  camera on them, as a player would).
- **Probes** (in the Studio kit, `/mnt/project-files/playtest-polish/studio-kit/`):
  `probe-client.luau` logged every `Announce` with its topic and whether a
  toast showed, the most toasts and px over a plate with a menu open, and
  how far each guest still moved after its walk stopped on the client;
  `guests-now.luau` read which animations each guest plays; a second toast
  probe told solid toasts from fading ones. Server checks read
  `Logic/TurnedAway.advice` with the live config.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 0 | Before copying, one Play on main: guests standing in the ticket line | Recorded: they played only their idle (weight 1, its time moving), not a stuck walk, yet looked mid-stride ([before](#screenshots)). Their idle was Roblox's look-around variant `507766666`: it turns the body and swings the hands about 0.8 studs in front of and behind the body in turn, with one foot forward. Roblox's main R15 idle `507766388` keeps the arms down. Side by side on two test dummies: the look-around idle reads as a stride, the main idle as standing. So `a7a7ef3` switched guests and staff to the main idle (the walk and idle switching in `f436585` stays) |
| 1 | The guide starts on the new save; stay away from the booth until the line is full and 3 guests walk away | Pass: "Your line is full, so guests walk away. Sell tickets, or hire a Cashier." arrived with topic `turnedAway` during step 1 of 5 and no toast showed. After SKIP the next ones (125 s and 250 s later) showed |
| 2 | Let a film end with the seats sold; don't clean | Pass: the booth's sign read DIRTY SEATS in orange with "Clean them to sell more"; its prompt "Clean seats first"; pressing it toasted "Dirty seats! Guests won't sit on trash. Hold Clean on a seat to sell more."; cleaning one seat sold a ticket 6 s later (Cashier Lv 2) and the sign stayed DIRTY SEATS while 11 seats were dirty. Later, with a Cleaner, a clean full house read SOLD OUT in red with "Full house: build more seats" |
| 3 | Guests walk away while seats are dirty: no Cleaner, Cleaner 1, Cleaner 10 | Pass: live, with no Cleaner, "Dirty seats stop sales, so guests walk away. Clean seats, or hire a Cleaner." `TurnedAway.advice` with the live config: Cleaner 1 "... Clean seats, or train your Cleaner.", Cleaner 10 no notice. Cleaner 1 and 10 were not waited for live (notices are 120 s apart) |
| 4 | Open Staff; HIRE quickly | **Finding 1**, fixed in `5e914d8`. Re-check: Cashier, Cleaner and Snack Worker hired in 2.4 s with Staff open: never more than one toast, fading ones counted, and it stayed 7 px clear of the STAFF plate. With Upgrades open see note 1 |
| 5 | Staff tags at 10, 25 and 45 studs | Pass: 130 x 26 px at 10 studs (the cap), 67 x 13 at 25, 43 x 8 at 39, hidden at 45 (Cashier and Snack Bar tags; was 150 x 30 px at any distance up to 60). The screenshot from in front of the booth shows CASHIER Lv 2 small under the booth's sign. The original case (CLEANER over "N SEATS TO CLEAN" from far away) was not shot again: the Cleaner had cleaned up before I looked |
| 6 | Upgrades at the 1530 x 596 window | Pass: the board grew to 498 px (y 34 to 532 of 538), body 720 x 410, nothing scrolls, 6 of 6 buttons whole ([screenshot](#screenshots)) |
| 7 | Phone size | Pass by the layout code the client runs (`MenuLayout` in Studio): at a phone's body (489 x 173 and 489 x 195) the layout is rows and asks for no growth. Not tried on a phone or the emulator |
| 8 | Guests in the lines, walking in, sitting, leaving; staff | Pass: standing guests 10 of 10, then 4 of 4, played the main idle only and no walk; walkers walked; seated guests sat; no look-around idle left; Cashier, Cleaner and Snack Worker played the main idle (the Snack Worker also its point at a sale). 160 walk stops on the client: the guest moved 0.02 studs on average after its walk stopped; one moved 2.9 studs, most likely a guest put onto its seat as it sat (`sit` moves the model there) |
| 9 | Restore | Pass: `PlayerData_v1`, Studio = main `b7454c0` byte-exact (107, listing hash 1786484245), Edit mode, Play stopped, nothing left in ServerStorage |

## Findings

1. **A new toast over an open menu showed a place lower for a moment.**
   With Staff open, hiring the Cashier then the Snack Worker 1.2 s apart:
   two toasts at once over the menu, and one 41 px over the STAFF plate.
   The old toast was taken out with a 0.15 s fade but kept its place at
   the top of the stack meanwhile, so the new one sat a place lower, then
   jumped up. The same could happen when a toast's time ran out just as a
   new one came.
   Follow-up: fixed in `5e914d8`: toasts still fading out leave at once
   when a new toast shows, so it takes the top place now. Re-checked
   (step 4): three hires in 2.4 s, never more than one toast, 7 px clear of
   the plate.

## Notes

1. **On a short window a toast touches the grown Upgrades board.** At
   1530 x 596 the board grows upward to show every button, so its plate
   starts at y 35 (under the top bar), where a toast reaches y 51: one
   toast covers the top 16 px of the plate's frame (its title starts at
   y 54 and stays clear) and the top 11 px of the X (48 of its 59 px still
   take a click), for the toast's few seconds. Not changed: there is no
   room for both on a screen this short; on screens about 650 px tall and
   up the board doesn't grow and nothing overlaps. If it bothers Andres,
   toasts could wait while a menu is open [MVP polish].
2. Pressing HIRE for about a second hires and then trains once (BUY repeats
   while held, PR #47). Expected, but worth knowing when testing.
3. The guide was skipped, not played through, after step 1 (a skipped
   guide ends the same way for the notices).

## Screenshots

In `/mnt/project-files/playtest-polish/screens/` (not in the repo: they come
from Andres's Studio):

- `before-10-line-main.jpg`, `before-10-line-close-main.jpg`: the line on
  main, arms swung, mid-stride.
- `10-profile-lookaround-idle-vs-no-animation.jpg`,
  `10-profile-main-idle-vs-no-animation.jpg`: a test dummy in each idle
  next to one with no animation.
- `after-10-line-pr56.jpg`, `after-10-line-close-pr56.jpg`: the line on
  PR 56, arms down.
- `after-5-8-dirty-seats-sign-and-small-tags.jpg`: DIRTY SEATS over the
  booth, CASHIER Lv 2 and SNACK BAR Lv 1 tags small.
- `after-5-sold-out-full-house-red.jpg`: a clean full house, red SOLD OUT.
- `after-7-one-toast-over-staff.jpg`: one toast, clear of the STAFF plate.
- `after-9-upgrades-1530x596.jpg`: every Upgrades button whole (a toast
  over the plate's top edge: note 1).
