# PR #41: Menus like the big tycoons: Staff gets its own button, Upgrades and Staff become cards (D-041)

| | |
| --- | --- |
| PR | [#41](https://github.com/aruizfin/cinetycoon/pull/41) |
| Code tested | `claude/project-thread-1cubxq` @ `f076e79`, which is main `19de6d3` plus the PR. Before the test Studio held main `44cd438` exactly (81 of 81 scripts, checked by length and checksum). 22 scripts were patched in: the 13 that #40 changed on the way to `19de6d3` (one new, `GuestFadeController`) and the PR's 9 (two new, `Logic/MenuLayout` and `Ui/UpgradeCards`). All 84 were then checked against `f076e79`. For the test only, `PlayerData` saved to a new store, `PlayerData_menustest` |
| Follow-up | `133c008` puts the uploaded Staff icon's id in `IconAtlas.PAGES[5]` (step 9). `2c6594d` fixes finding 1: on a phone held sideways both menus show rows instead of cards. Both re-checked in Studio on the PR head `dfc8282`: R1 and R2 **pass** (below) |
| Decision | D-041, DECIDED 2026-12-07 by Andres's card "A: Staff gets its own button". Design: [docs/19-MENUS.md](../19-MENUS.md) |
| Tested | 2026-12-07, about 10:01 to 10:12 UTC; re-checks R1 and R2 11:51 to 12:01 UTC. Claude played solo in Studio on a test save, approved by Andres's card "Yes, test PR 41 in my Studio" (his own save was never loaded). The 2-player check and a real phone are Andres's |
| Result | **Pass on PC and at phone size.** The 1 finding on phone-size screens is fixed in `2c6594d` and re-checked (R2). Every press did what it says: buying, adding a snack, hiring, the "..." wait, the "You need $X more" toast, the red dots, the menu swap and build mode, and a row's BUY at phone size. Output showed no errors |
| Score | **7/10**: The Upgrades and Staff menus now read like a top tycoon's: one tap from the rail (Staff with its own usher icon), a card per upgrade with gold level pips, the next value in green and a big button that fills as you save up, NOT ON MENU and NOT HIRED ribbons, a red dot per menu, and staff cards that say where help is needed ("Booth: 12 waiting" in red); on a phone held sideways both menus turn into rows with every button in reach; held back from 8 because it makes the existing loop clearer rather than adding a new reason to play, and the real-phone and 2-player checks are still to come (was 6/10 before the re-checks) |
| Expected score | 7/10 (from the PR, before the test) |

How it was checked:

- **Code and save.** I listed every script (81, all equal to main
  `44cd438`) and patched in the 22 scripts. Each patch checks the file
  before and after it changes it. I pointed `PlayerData` at the test store,
  so the first Play made a brand-new save with the starter cinema.
- **Menu inspector** (`inspect-menus.luau`, on the client) after each step:
  every card's ribbon, name, level and pips, numbers, note, live line,
  button text, style and fill; the rail's buttons, their size, place and
  red dots; any overlap; the body's visible height against its content.
- **Clicks** on the rail and the cards with Studio's mouse input, at the
  buttons' on-screen centres. **Dev commands** (`/setcash N`) in the chat
  box.
- **Phone size.** Studio's device emulator can't be driven remotely, so the
  two panels were resized on the client to what an iPhone SE held sideways
  gives them (531 x 279 px under a 58 px top bar) and the layout code ran
  on that size.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | **Rail**: Build, Upgrades, Staff, Shop; the chat open in a 607 px tall window | **Pass.** The chat window (475 x 137 px at the top left) was open. All 4 buttons sat below it: 53 px each, at y 169, 245, 321 and 397, so none was under 44 px. Shop is greyed out. The Staff button showed its emoji stand-in (🤵), as expected before the upload (step 9) |
| 2 | **Upgrades on PC**: TICKETS beside a 3-column SNACK MENU; ribbons; `/setcash 75` | **Pass, with a note.** The hero layout: the ticket card 191 px wide, snack cards 157 x 168 px in 3 columns, nothing overlapping or cut off. Soda, Hot Dog, Nachos and Wings wore NOT ON MENU. At $75 the grey ADD buttons' green fills read 0.50, 0.15, 0.03 and 0.00 of their prices, and Upgrades had its red dot. In this 607 px tall window the content is 387 px in a 347 px view, so the bottom row's buttons need a 40 px scroll (note 1) |
| 3 | **Buying**: `/setcash 2000`; BUY popcorn; ADD soda | **Pass.** Popcorn's button showed "..." for about 70 ms, then LV went up, a pip lit and the next value moved on. ADD soda: the toast "Soda added to the menu!", its ribbon went and it showed LV 1. No card moved. Cash went from $2,000 to $1,810 |
| 4 | **Can't afford** | **Pass.** A press on a card you can't afford showed "You need $400 more for that." and shook the cash pill (±3 px). Nothing was bought |
| 5 | **Staff**: Staff from the rail with Upgrades open; NOT HIRED; live lines; HIRE the cashier | **Pass.** One tap swapped the menus. 3 cards wore NOT HIRED. The cashier's line said "Booth: 12 waiting" in red, the same number as the `GuestsWaiting` attribute and the counter's bubble. HIRE cashier: the toast "Cashier hired!", LV 1, "Sells 6 » 11 tickets a minute", TRAIN $1,088, and the header "1 of 3 hired" |
| 6 | **Red dots** | **Pass.** At $55 only Upgrades had a dot (the cheapest upgrade is $50, the cheapest hire $400). At $400 Staff got its dot too (the cleaner's $400 HIRE). A Staff-only dot can't happen this early in play, since an upgrade is always cheaper; the unit tests cover it |
| 7 | **Phone**: an iPhone SE held sideways | **Finding 1, fixed and re-checked (R2: pass).** At that size the layout went flat as designed ("TICKETS AND SNACKS", the ticket card first, 3 columns of 139 x 168 px). But the body shows only about 173 px under the menu's title, so with the 38 px header most buy buttons started below the fold, and a 210 px staff card was taller than the whole view. The real-phone check stays Andres's |
| 8 | **Build mode** | **Pass.** Build, pressed with Upgrades open, closed the menu and hid the rail. DONE brought the rail back, with no menu open |
| 9 | **Icon**: page 5 uploaded, its id in `IconAtlas.PAGES[5]` | **Pass** (seen on the button in R1). After the test, page 5 went up to the group as the Image `cinetycoon-icons-5` (id `111898596834134`), and moderation approved it at once. Studio read the uploaded picture back: 1024 x 1024, and 12 sample pixels equal to the repo's page 5. It loads the same way as page 1. The id went in with `133c008` (re-check R1) |
| 10 | **2 players** | Not run: needs Andres. Extra test windows can't be driven remotely |

Afterwards I removed `MenuLayout` and `UpgradeCards`, put back main's 7
other changed scripts and pointed `PlayerData` back at "PlayerData_v1".
Listing every script again showed all 82 equal to main `19de6d3`, byte for
byte: the coordinator asked for current main, so Studio now also has #40's
code. No stray scripts were left. The test save stays in
`PlayerData_menustest`, and nothing reads that store.

## Findings

1. **On a phone held sideways, most buy buttons started below the fold.**
   The menu's body is about 173 px tall there (202 with a thinner top bar).
   Under the 38 px header a 168 px card doesn't fit, so its button is cut
   off until you scroll, and a 210 px staff card never fits at all.
   Follow-up: fixed in `2c6594d`. When no card fits under the header,
   `MenuLayout` returns rows instead: the body's full width, 56 to 76 px
   tall, two whole rows in view at once. `UpgradeCards` draws a row with
   the same parts: the icon on the left; the name, the level pips (or NOT
   ON MENU / NOT HIRED on a dark pill) and the numbers with the note after
   them in the middle; the button on the right. A staff row's live line
   sits at the end of its name line. PCs, tablets and taller bodies keep
   the cards. Unit tests check two whole rows in view at 439 x 173 and
   439 x 202. A preview drawn from the same maths showed every line
   fitting. Re-check R2 plays it.
   Re-checked in Studio on `dfc8282` (R2): **pass**.

## Notes

1. **A short PC window scrolls a little.** In Studio's 607 px tall window
   the Upgrades content is 387 px in a 347 px view, so the bottom row's
   buttons need a 40 px scroll. A 1080p window fits without scrolling
   (692 x 452 px body). Not changed: rows would make a PC menu worse.
2. **A closed menu doesn't redraw.** While a menu is shut its cards keep
   their last look (the inspector saw an old grey button there); opening
   it redraws every card at once, as designed.
3. **Preloading a bare image id fails in Edit mode** for page 1 too (an
   id known to work), while preloading an `ImageLabel` succeeds for both
   pages. A Studio quirk, not a game issue.

## Re-checks (2026-12-07, 11:51 to 12:01 UTC)

Before: Studio held main `19de6d3` exactly (82 of 82 scripts, checked by
length and checksum). I patched in the PR head `dfc8282`: the 4 files
listed in the PR body (`Logic/IconAtlas`, `Logic/MenuLayout`,
`Ui/UpgradeCards`, `Ui/UpgradesPanel`) and the PR's other 5 changed
scripts, since Studio held main. All 84 then matched `dfc8282`. `PlayerData`
saved to the test store `PlayerData_menustest` again.

| # | Check | Result |
| --- | --- | --- |
| R1 | **`133c008`**: the Staff button shows the usher picture, not 🤵 | **Pass.** The Staff rail button's icon is the uploaded page 5 (`rbxassetid://111898596834134`, the top-left 256 x 256 px cell), loaded and drawn at 36 x 36 px; the emoji stand-in is hidden. On screen: the usher's head with its red cap and bow tie, between UPGRADES and SHOP, with its red dot |
| R2 | **`2c6594d`**: both panels at 531 x 279 px (an iPhone SE held sideways), then back to full size | **Pass.** Upgrades: rows of 439 x 63 px under "TICKETS AND SNACKS", the ticket first. Two whole rows in view (the third peeks in, so you can tell it scrolls). Every button (122 x 49 px) is whole inside its row. Scrolled down, Hot Dog, Nachos and Wings wear NOT ON MENU on a dark pill, with the price and who wants it under it ("$14 each · 18% of guests want one") and the green fill on their ADD buttons. Staff: 3 rows under "YOUR TEAM". "Booth: 8 waiting" (red) and "Snack bar: 3 orders" sit at the end of the name lines, over nothing. NOT HIRED pills, TRAIN $1,088. A tap on the ticket row's BUY $50 at that size bought it: LV 0 to LV 1, one pip lit, "$7 » $9 a ticket", BUY $80. Back at full size both menus showed their cards again (the hero layout, and 3 staff cards of 224 x 306 px) |

New note from the re-check:

4. **The smallest text on a row is small.** At phone size the level line
   (LV 0 and the pips) is 12 px tall, and the staff live line's words sit
   on a 17 px pill, so they come out about as small. Both read fine in a
   screenshot at that size, but a real phone in the hand decides. It's in
   Andres's phone check.

Afterwards I put back main's 7 changed scripts, removed `MenuLayout` and
`UpgradeCards` and pointed `PlayerData` back at "PlayerData_v1". Listing
every script showed all 82 equal to main `19de6d3`, byte for byte, with no
stray scripts. Studio was left in Edit mode.
