# Menus: Upgrades and Staff (D-041)

**Status: DECIDED 2026-12-07** (Andres picked option A on a decision card).
Built on branch `claude/project-thread-1cubxq`. Amends D-020, which hired
staff in the Upgrades panel and gave the rail Build, Upgrades and Shop.

Andres, after a playtest: "the upgrade menu is all in there, maybe organize
it a better way, think how other Roblox games do it better", and menus
should feel like "Bloxburg x Restaurant Tycoon": easy and likeable, with
depth for players who want to go deep.

![Option A, as picked](img/menus-option-A.jpg)

## 1. What the top tycoons do

From their wikis, update notes and Roblox's own UI guide (images of the
fandom wikis and videos are blocked from our sandbox, so this is from text):

| Game | How its menus are split | What we take |
| --- | --- | --- |
| Restaurant Tycoon 3 | A bottom bar of menus plus a small right bar (Shop, Settings, Milestones, Teleport). **Menu** (the food), **Workers** (chefs and servers, with a filter) and **Upgrades** (with filter buttons, price order, "Requires" lines; the second and third floors are upgrades) are separate menus. [Update history](https://rt3.fandom.com/wiki/Update_History), [upgrades list](https://bloxodes.com/wiki/restaurant-tycoon-3/upgrades) | Workers get their own menu. What you sell and who works for you are different jobs |
| Retail Tycoon 2 | An **Employees** menu in the top bar: click a worker for their level and progress. Store options in tabs; stats inside Settings. [Knowledge base](https://retail-tycoon-2.fandom.com/wiki/Retail_Tycoon_2_Wiki) | A staff card shows its level and what it is doing now |
| Bloxburg | A hammer for Build; most other things live in a phone with apps (Jobs, My Plot). The build catalog has clear categories and filters; precise placing is the depth for players who want it | Few top-level buttons, each one obvious; depth sits one tap deeper |
| Roblox's UI guide | Hierarchy of information, tabs to group, keep the HUD small on phones. [UI and UX design](https://create.roblox.com/docs/production/game-design/ui-ux-design) | Big cards over long lists; the most important number biggest |

What was wrong with ours: one scrolling list of 9 rows in 3 sections
(counters, the snack menu, staff), sorted cheapest first, so a row jumped
away from under your finger after each buy, and the staff were buried at the
bottom.

## 2. The two options shown

| | A (picked) | B |
| --- | --- | --- |
| Rail | Build, **Upgrades**, **Staff**, Shop | Build, Upgrades, Shop |
| Upgrades | A tall TICKETS card beside a SNACK MENU grid | One menu with side tabs Tickets / Snacks / Seats, each with its worker |
| Staff | YOUR TEAM: 3 staff cards, each with a live line ("Booth: 7 waiting") | Inside each tab |
| Why | Like Restaurant Tycoon 3 and Retail Tycoon 2; staff are a big moment (your cinema runs itself), so they get a button | One button fewer, but a tab to find on a phone |

Both use the same card. Mockups: `menus-option-A.jpg` (above) and
`menus-option-B.jpg` in the project files.

## 3. What shipped [MVP]

**Rail.** Build, Upgrades, Staff (an usher's head, a new icon) and Shop.
Upgrades and Staff each show a red dot when something inside is affordable.
The rail and the cash pill draw over an open menu's dark backdrop, so you
see your cash while you buy and switch menus with one tap (the open menu's
button closes it). Four buttons fit an iPhone SE; in a short PC window under
an open chat they shrink until they fit, never under 44 px.

**Upgrades** (what you sell):

* **TICKETS**, "What every guest pays": the ticket booth as one tall card.
* **SNACK MENU**, "56% of your guests buy a snack": popcorn, soda, hot dog,
  nachos and wings, 3 columns.
* On a narrow screen: one grid, the ticket card first, under "TICKETS AND
  SNACKS"; the menu scrolls a little.
* On a phone held sideways the body is too short for a card under the
  header (PR 41's Studio test: 173 px, so most buttons sat below the fold).
  Both menus then show **rows**: the icon on the left; the name, the level
  (or NOT ON MENU / FOR HIRE on a dark pill) and the numbers with the note
  after them in the middle; the button on the right. Two whole rows are in
  view at once and the menu scrolls; the Staff menu shows all three (D-101),
  each with what they say at the end of the name line.

**Staff** (who works for you): **YOUR TEAM**, "Tap your staff in the cinema
to see their card · 2 of 3 hired", a card per person: their face, their name
and their job (cashier, snack worker, cleaner). Each says how it goes, read
twice a second while the menu is open: "No line. All good!", "3 in line",
and in red "12 in line! Train me!" when they can't keep up. That is the
depth: they tell you who to hire or train next. (D-101,
[36-STAFF.md](36-STAFF.md), which also has the name tags in the cinema.
Before it, a line about the place: "Booth: 7 waiting", red from 5.)

**The card**, the same in both menus:

| Part | Says |
| --- | --- |
| Icon | The upgrade's own icon |
| Name | "Popcorn" |
| Level | "LV 5" and a gold pip per level owned (10 or 5 pips) |
| Effect | What it gives now and at the next level, the next number in green: "$8 » $9 each", "$17 » $19 a ticket", "Sells 15 » 20 tickets a minute" |
| Note | "18% of guests want one" (a snack not on the menu), "Every guest pays" (tickets) |
| Ribbon | NOT ON MENU or FOR HIRE over the card's top, instead of the level |
| Button | BUY / ADD / HIRE / TRAIN with the price. Green when you can afford it; grey with a **green fill** for how much of the price you have; "..." while the server answers; dark MAX at the top level. A tap you can't afford shakes the cash pill and says how much more you need |

Rules:

* **Fixed order** (the config's `order`): cards never move when you buy.
* Same request as before (`RequestUpgrade(id)`): the server checks the price
  and the cash and decides. No server change, no save change.
* The guide's "buy an upgrade" step points at Upgrades (the cheapest things,
  popcorn and tickets, are there); its last card says "Hire help in Staff".

**Layout** (`Logic/MenuLayout`, unit tested), for the panel's body:

| Screen | Body | Upgrades | Staff |
| --- | --- | --- | --- |
| 1080p monitor | 692 x 452 px | Hero: ticket card 191 px wide, snack cards 157 x 194 px; no scrolling | 3 cards of 224 x 392 px |
| PC window 1278 x 607 (1530 x 607 too) | 692 x 346 px, grown to 394 | Hero: snack cards 157 x 168 px. The board grows 47 px to show them whole (it used to scroll 41 px, which read as buttons cut off: playtest 2026-12-09, finding 9) | 3 cards of 224 x 305 px |
| iPhone SE sideways (Studio measured 173 px; 202 with a thinner top bar) | 439 x 173-202 px | Rows: 439 x 63-76 px, 2 in view, scrolls 4 rows | Rows: 3 of 439 x 52-62 px, all in view: the header gives them its room |
| Narrow but taller body | 439 x 260 px | Flat: 3 columns of 139 x 168 px; scrolls one row | Rows: 3 of 439 x 68 px under the header, all in view |

Cards are never under 120 x 168 px (staff 236 tall), so the 44 px button,
the icon or the face, and the text always fit. Rows are never under 56 px
(staff 50), for the same 44 px button. Cards whenever one fits under the header; rows otherwise.

## 4. Next slices

| Idea | Tag | Why / when |
| --- | --- | --- |
| Upload icon page 5 (the Staff icon) | [MVP] | Done 2026-12-07 with PR #41's Studio test: `IconAtlas.PAGES[5]` holds its id, so the Staff button shows the usher instead of the 🤵 stand-in |
| Settings gear: sounds, effects, other cinemas | [MVP] | Built (docs/05-UI.md section 8): the gear at the top right opens SETTINGS with a SOUNDS volume bar, EFFECTS FULL or LOW and OTHER CINEMAS SHOW or HIDE, saved in the profile (save v11). Music joins when the game has music |
| Tap a counter's "7 waiting" bubble to open Staff | [Release], built early (slice 2) | Leads players from the problem to the fix. A tap on the bubble over the booth opens Staff at the cashier, over the snack bar at the snack worker; the card gets a gold ring that pulses 3 times (about 2 s; steady with reduced motion) and a row on a phone scrolls into view. The bubble keeps 24 px of clear tap room round it; in build mode it lets clicks through to what you build. Roblox's chat (top left on a PC) takes every click on it, so a bubble that would sit under it slides sideways just clear of it (`Logic/ScreenDodge`; PR 47's Studio test found the snack bar's bubble under the chat from where you start) |
| Button tap sound | [Release] | With the build sounds (Config.UiSounds) |
| Hold BUY to buy several levels | [Release], built early (slice 2) | Restaurant Tycoon 3 players ask for it late game. Held 0.45 s, a button buys a level, waits for the server's answer, then buys again 0.4, 0.35, 0.3 and then every 0.28 s (`Logic/HoldToBuy`; the server allows one request per 0.25 s), until you let go, can't afford the next level, reach MAX, close the menu or have spent half the cash you had when you pressed ("Holding stops at half your cash. Press again to go on."; the round 4 playtest held TRAIN for 2.6 s and the Cashier took $29,063 of $30,720, Lv 2 to 8; now it stops at Lv 6 and $11,985). A hold's first level is always bought, like a tap's. A tap stays one buy, a finger that slides more than 12 px is scrolling, a mouse that slides off the button stops buying until it is back on it (PR 47's Studio test: a hold kept buying 180 px away), and the release of a hold is not a tap. No "..." between a hold's buys: each level pops |
| PC keys: B build, U upgrades, T staff | [Release] | Speed for PC players |
| A CINEMA card with stats (money a minute, guests, best film) | [Release] | Depth for players who like numbers (Retail Tycoon 2 keeps stats in Settings) |
| Milestones / objectives bar | [Release] | Restaurant Tycoon 3's long-term goals; its own design |
| Staff portraits and names on their cards | [MVP], built (D-101, [36-STAFF.md](36-STAFF.md)) | Andres's playtest of 2026-12-27: he had a cashier and found no "menu to see her name or to upgrade her" |

Not doing: tabs inside Upgrades (option B: a tab to find on a phone), and
cheapest-first sorting (cards jumped under your finger).

## 5. Code

| File | Does |
| --- | --- |
| `src/shared/Logic/UpgradeRows.luau` | What each card says: fixed order, BUY/ADD/HIRE/TRAIN/MAX, effect parts, the fill, ribbons, red dots per menu |
| `src/shared/Logic/StaffTalk.luau` | What a worker says on their card and over their head (D-101) |
| `src/shared/Logic/MenuLayout.luau` | Where the cards go in px (hero, flat or rows), the staff cards or rows, the rail's button size |
| `src/shared/Logic/HoldToBuy.luau` | Hold to buy (slice 2): the wait before the first buy and between buys, when a hold stops, how far a finger may slide |
| `src/client/Ui/UpgradeCards.luau` | Draws one card; its gold spotlight ring |
| `src/client/Ui/UpgradesPanel.luau` | Both menus: rows, layout, requests, holds, what the staff say, toasts; `focus(id)` scrolls a card into view and lights it up |
| `src/client/Controllers/HudController.luau` | The rail's 4 buttons, red dots, fitting under the chat, over the backdrop; `openStaff(id)` |
| `src/client/Controllers/CounterBubbleController.luau` | The "7 waiting" bubbles over your counters; a tap opens Staff (slice 2); they slide clear of Roblox's chat |
| `src/shared/Logic/ScreenDodge.luau` | How far a bubble slides sideways to clear Roblox's chat (unit tested) |
| `src/client/Ui/Theme.luau` | `Theme.Cards` (the cards' colours), the Staff emoji |
| `art/icons/` | The `staff` icon, atlas page 5 |

> **DECISION (D-041):** Staff get their own rail button and menu (rail:
> Build, Upgrades, Staff, Shop); Upgrades = a tall TICKETS card + a SNACK
> MENU grid; every upgrade is a card in a fixed order with its level, the
> next level's numbers and a green fill for how close you are to affording it.
