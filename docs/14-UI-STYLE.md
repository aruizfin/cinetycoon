# 14. UI style: Marquee Night (D-035)

**Status:** DECIDED by Andres on 2026-12-06 (decision card "Pick the new look
for the game's menus, fonts and icons", option A). Built into `Ui/Theme`,
`Ui/Kit` and every screen in the PR that adds this file.

## Why

Andres's playtest feedback (2026-12-06): the menus, fonts and icons looked
"Claudish": flat dark panels, one plain font and emoji icons, like a web
dashboard. Popular Roblox tycoons and simulators look different: chunky
cartoon fonts with a dark outline, buttons that look like candy you can
press, coloured gradients, gold and sparkle for rewards, and their own icon
art. Players judge a game by its first screenshot and its first 10 seconds,
so the look is part of the core loop, not polish for later.

Three directions were mocked up over real screenshots of the game (A Marquee
Night, B Popcorn Party, C Blockbuster Blue). Andres picked A.

![Marquee Night mockup: HUD, Upgrades panel, build mode](img/ui-style-marquee-night.jpg)

## The look

A cinema at night: dark purple boards, a red velvet title plate with gold
marquee bulbs, candy buttons, white letters with a plum outline.

| Token (`Theme`) | Value | Used for |
| --- | --- | --- |
| `Colors.ink` | `#1E0B33` dark plum | Every outline; text on light faces |
| `Colors.panelTop` / `panelBottom` | `#4E2A96` to `#2A1459` | Panels, the catalog drawer, toasts' base |
| `Colors.rowTop` / `rowBottom` | `#6340B5` to `#47258C` | Rows inside a panel |
| `Colors.cardTop` / `cardBottom` | white to `#E2D5FF` | Catalog cards, icon tiles |
| `Colors.velvetTop` / `velvetBottom` | `#FF6378` to `#C91F3E` | The panel's title plate |
| `Colors.pillTop` / `pillBottom` | `#4A2690` to `#24104A` | Cash pill, counter bubbles, card ribbons (gold ring) |
| `Colors.creamTop` / `creamBottom` | `#FFF8E8` to `#FFE7B8` | The new-player guide's card |
| `Colors.heading` | `#FFD23F` | Section headers, "LV 2", MAX |
| `Colors.bulb` / `bulbRing` | `#FFF6C2`, ring `#FFB01F` | Marquee bulbs |
| `Buttons.go` | `#9BF77A` to `#2FBF4A`, lip `#1B7F30` | BUY, PLACE, HIRE, prices |
| `Buttons.gold` | `#FFEB7A` to `#FFB01F`, lip `#B86F00` | DONE, the picked tab, the open rail button, a toggle that is on (LINE ON) |
| `Buttons.stop` | `#FF8A8A` to `#E5334B`, lip `#93152F` | X, SELL, a price you can't afford |
| `Buttons.plain` | `#A88BFF` to `#6A47E6`, lip `#3D2594` | Everything else, CANCEL and BACK included |
| `Buttons.disabled` | `#B2ABC2` to `#77708A`, lip `#4C4659` | Can't use it now (still says why when tapped), UNDO with nothing to take back |
| `Buttons.dark` | `#4E2A96` to `#2E1660`, gold text | MAX, land price tags |
| `LIP` | 14% of a button's height | The darker 3D edge under a candy button |
| `OUTLINE` / `BOARD_OUTLINE` | 2.5 px / 4 px | Outlines round buttons and cards / panels and plates |
| `BULB_SECONDS` | 0.5 s | The bulbs' chase step |

### Fonts

| Font | `Theme` | For | Rule |
| --- | --- | --- | --- |
| Luckiest Guy | `TITLE_FONT` | Titles, buttons, tabs, captions, the cash, "STEP 1 OF 5" | Always CAPITALS: its small letters look odd. `Kit.button` capitalises plain text for you |
| Fredoka One | `FONT` | Hints, names, details, toasts, prices | Prices always in Fredoka: Luckiest Guy's `$` reads badly. In a Luckiest Guy button use rich text: `BUY\n<font face="FredokaOne">$40</font>` |

White text gets a plum outline about a tenth of its height (`Kit.outline`,
or `stroke = true` on `Kit.label`). Plum text on light faces has none.

## Components (`Ui/Kit`)

| Component | What it is | Where |
| --- | --- | --- |
| `Kit.button` | Candy button: one TextButton whose white background is coloured by a `UIGradient` (face, then a darker lip in the bottom 14%), a plum `UIStroke`, a soft gloss bar, an optional icon and an outlined label. Set `Text`, `RichText`, `TextColor3` as usual (the label mirrors them); change colours only with `Kit.styleButton(button, "go")` or `Kit.colorButton(button, color)` | Everywhere |
| `Kit.iconButton` | A square candy button with an icon and a caption under it; active = gold, badge = red "!", disabled = grey, locked = padlock | Left rail |
| `Kit.panel` | A purple board with a thin light line inside its edge, a velvet title plate with two rows of bulbs over its top edge, and a red X on its top right corner. The root is a `CanvasGroup` (fades as one) a little bigger than the board, so the plate and the X are not clipped | Upgrades (Shop and Settings later) |
| `Kit.surface` | The gradient face, round corners and plum outline on any Frame | Rows, cards, pills, toasts, tutorial card |
| `Kit.icon` | An icon from the atlas (below) | Everywhere |
| `Kit.bulbs` | A row of marquee bulbs that chase (every other one lit, swapping every 0.5 s) while their panel shows. One loop runs them all; with Reduced Motion they stay lit | Panel plate, catalog drawer, Legendary banner |
| `Kit.highlight` | A gold outline on a picked card or chip | Catalog cards, paint chips |

Screens restyled in this pass: the cash pill (gold-ringed pill, coin icon,
amount in Luckiest Guy), the left rail, the Upgrades panel (rows with an icon
tile, "LV 2" in gold, BUY with the price on a green button, grey when you
can't afford it, MAX on a dark button), toasts (gradient by kind with an icon:
check, close, pin, sparkle, star), sticky warnings (gold outline: tap me), the
Legendary banner (bulbs, gold ring, stars), the new-player guide (cream card,
purple STEP tab, gold arrow over the world and next to the rail), counter
bubbles (ticket and popcorn icons), the snack order bubbles (a pill with the
food icons), build mode's top bar (UNDO with its icon, grey when there is
nothing to take back, turn icons, gold DONE with a check), the catalog drawer (bulbs on its edge, icon tabs that
show only their icon on a phone, light cards with a green price pill and a
dark ribbon), the action bar (LINE ON and AREA ON in gold), the drag total
over a line or area ("Wall x6: $90", with the plum outline), the paint chips
and the land price tags.

Not in this pass: text the server puts in the world (FOR SALE signs, plot
signs, staff and guest labels, counter signs) and the "+$" pop-ups, which
other open PRs are changing; they keep Fredoka One for now. [Release]: a
world-sign pass in the same style, button sounds, and Shop and Settings
panels when they are built.

## Icons

64 original icons (no emoji, no other game's art), drawn in code in one
style and packed into 4 atlas pictures: see [art/icons](../art/icons/README.md).
`Shared/Logic/IconAtlas` maps names to cells, catalog items, tabs, upgrades
and the snack menu to icons, and holds the 4 uploaded image ids. Until a
page is uploaded (`""`), `Kit.icon` shows the icon's emoji stand-in from
`Theme.Emoji`, so nothing breaks.

Uploading: the 4 pages go to the game's group as **Image** assets through
Studio's MCP (`open_cloud_invoke`, `POST /assets/v1/assets`). Studio only
uploads from a folder approved in Assistant Settings > MCP Permissions
(Andres's `cinematycoondev\ui-icons`).

## Rules for new UI code

1. Build UI with `Kit` and colours from `Theme`; never hard-code a colour or a
   font in a screen.
2. Buttons are `Kit.button` with a style. Don't set a Kit button's
   `BackgroundColor3`, `BackgroundTransparency` or `TextTransparency`: use
   `Kit.styleButton(button, "disabled")` for "can't use it now".
3. Titles, buttons and captions in Luckiest Guy and CAPITALS; prices and
   sentences in Fredoka One.
4. White text gets an outline (`stroke = true`); plum text doesn't.
5. Icons come from the atlas (`Kit.icon`). A new icon is drawn in
   `art/icons/tools`, never pasted from another game or an emoji.
6. Keep effects cheap: `UIGradient` and `UIStroke` instead of images, at most
   one `CanvasGroup` per panel or toast, bulbs only through `Kit.bulbs`.

## Performance

Every effect is a `UIGradient`, `UIStroke` or `UICorner` (no extra images
besides the 4 icon pages). A candy button is 1 button + 3 small children. The
bulbs change colour twice a second, only while their panel or drawer shows.
Panels and toasts keep the one `CanvasGroup` each they already had.

## Decision

> **D-035 (DECIDED 2026-12-06, Andres):** UI style "Marquee Night": dark
> purple gradient boards, red velvet title plates with gold marquee bulbs,
> candy 3D buttons (gradient face, darker lip, plum `#1E0B33` outline),
> white text with a plum outline. Fonts: Luckiest Guy in capitals for titles,
> buttons, tabs and the cash; Fredoka One for text, names and prices. Icons
> are our own set (62 icons) in 4 atlas pictures, with emoji stand-ins until
> they are uploaded. Rejected: B Popcorn Party (cream), C Blockbuster Blue
> (simulator blue).
