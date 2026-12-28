# 14. UI style: Prop Cupboard (D-104)

**Status:** PROPOSED, built in the PR that rewrites this file, from Andres's
playtest of 2026-12-27: "I think the HUD is really still a little bit AI
made. You have to work with Blender and use your 3D power to make the game
look better." It replaces the look of Marquee Night (D-035, 2026-12-06; Git
has the old version of this file). What each button does and where it sits
stays as it was, except the cash, which is now in the middle of the screen,
over the goal.

![The new look on a phone: the HUD before and after, Upgrades, Staff, Shop, Welcome back, a new film, painting](img/ui-style-prop-cupboard.jpg)

## Why

What made the old HUD look AI made:

1. Everything had the same purple gradient, and purple is nowhere in our red,
   cream, navy and gold cinema.
2. Everything was the same rounded box with a shine on it: Build, UNDO,
   CANCEL, tabs, prices. Nothing told you what matters.
3. The icons were flat clip art, small inside big boxes.
4. Every word was in fat capitals with a thick outline.
5. Nothing had real light, shadow or material.

Restaurant Tycoon 3 and Bloxburg's new build menu, the two Andres points at,
do the opposite: the picture is the button, with no box round it, words are
in normal case, and a strong colour means one thing.

## The idea

**Everything on the screen is a small real thing from a cinema.** Each one is
modelled in Blender, lit by the same lamp and seen by the same camera, so
they look like they came out of one prop cupboard. What a thing is made of
says what it means:

| You see | It means | Piece (`Shared/Logic/Skin`) |
| --- | --- | --- |
| A paper **ticket** with a red printed edge | Money: your cash, a reward, what your staff made while you were away | `ticket` |
| A dark enamel **plate** in a brass rim | How things stand: the stars, the goal, "7 waiting" | `plaque` |
| A red **tag** stuck on a little crooked | Something to notice: "2x", "New film", "Step 1 of 5" | `chip_stop` |
| Cream **card stock** | Something to read or choose: a menu's rows, notices, the guide | `card` |
| The same in **gold** | Picked, on, or yours | `card_gold`, `key_gold` |
| A white **speech bubble** with a tail | Somebody says it: a guest's order, a worker | `bubble`, `tail` |
| A red lacquered **frame** under a lit letter **board** | A menu, or big news | `frame`, `sign` |
| A strip of **light bulbs** | How many out of a few: a level, the films you own, the photos you took | `bulb_on`, `bulb_off` |
| A thick **key** | Press it: it sinks under your finger | `key_...` |
| A **toy** with no box round it | A menu of its own: Build, Upgrades, Staff, Shop, the gear | the icons |

### Keys

| Style (`Kit.styleButton`) | Colour | For |
| --- | --- | --- |
| `go` | Green | What spends or earns money: Buy, Hire, Train, Collect, Place, Sell ticket, Serve. **Nothing else is green**, not even the main key when it is free |
| `plain` | Cream | Everything else |
| `gold` | Gold | The main key when it costs nothing (Done, Move, Apply, Save name, Hang it), the picked tab, a switch that is on, something you own |
| `stop` | Red | Close, Sell |
| `disabled` | Grey | Can't use it now; a tap still says why. While you save up for it, it turns green from the left (`Kit.fillButton`) |
| `dark` | Dark, gold words | Nothing left to do ("Max"), a price tag over land |

### Words

| Font (`Theme.Fonts`) | For |
| --- | --- |
| `title`: Nunito, its heaviest | Buttons, names, numbers, headings |
| `body`: Nunito, a little lighter | Hints, notes, details |
| `sign`: Oswald, bold | The letters on a sign: a menu's title, "SNACKS" over a counter, "NEXT SHOW" on a screen, a shop's name in town, CINE on the plaza's tower |

* **Write words as people write them**: "Buy land", "Next goal 11/57", "2x".
  Capitals are only for the letters of a real sign.
* Dark words (`Theme.Colors.ink`) on paper, white on a dark plate, both with
  no outline. White words get an outline only straight over the 3D world
  (`stroke = true`), and a thin one on a coloured key.
* What has to be read over the 3D world stands on a small dark plate: what
  build mode says over its catalog, the price over what is in your hand
  (`Kit.note`). Plain red is hard to read on dark: what is wrong, or what you
  can't pay, is in a lighter one there (`Theme.Colors.wrong`).
* **No word stands alone.** Roblox breaks a long line at any word: "Hire a
  Cashier in the Staff / menu." Our lines end where a sentence does, if that
  takes no more of them; else they are about as long as each other. A label
  whose words may take two lines gets them from `Kit.write(label, words)`,
  never from its `Text`.
* Money has a `$` everywhere except on the cash ticket, where the picture
  says it.
* The three fonts live in `Shared/Fonts`, so signs the server builds use the
  same ones.

## How things move

Things move like what they are. A screen that slides and fades everything the
same way looks like a web page, however good its pictures are.

| What | How it moves | With |
| --- | --- | --- |
| A menu, a notice, a banner | It is there at once and lands with a small bounce. It goes twice as fast as it came, and the star banner goes back up. Nothing fades in slowly | `Kit.panel`, `Theme.Tweens.open`, `close` |
| A sign | Its light comes on just after it lands: dark, on, one dip, on | `Kit.lightUp` |
| A mark that says "done" or "yours": a goal's check, a star you won | It is stamped: it comes down big and hits, and what it lands on gives and lights up | `Kit.stamp` |
| A level | Its new bulb lights up with a pop | `Kit.lights` |
| Money you win | Coins jump out of the prize, turn over in the air and land on your cash, which counts up as they land, never before | `HudController.payIn` |
| A key | It comes up a little to meet the mouse and sinks for as long as you hold it | `Kit.button` |
| A key in the world ("Sell ticket", "Clean") | It lands when you come near. While you hold it, it is down and gold runs along it, then it pops. Pressed while it is grey, it shakes | `Ui/PromptKey`: `Kit.land`, `Kit.holdKey`, `Kit.fillButton`, `Kit.leave` |
| A dark plate with news | It is lit from behind: green for done, gold for new | `Kit.flash` |

* **From the middle.** Roblox grows an object from its `AnchorPoint`, so a
  thing held by its corner slides sideways as it pops. `Kit.box` places a
  thing by its middle.
* **One after the other.** A new star lands on its plate first, then the
  banner comes: it would hide it.
* **No flicker.** A key keeps its colour while the server answers. Say "..."
  only when that takes longer than about a third of a second.
* **Fast.** Everything is over in less than half a second, except the coins.
  With Reduced Motion nothing of this happens: things change at once.

## Components (`Ui/Kit`)

| Component | What it is |
| --- | --- |
| `Kit.plate(object, "card")` | Makes any Frame out of a piece. Call it again to change the piece |
| `Kit.surface(object, top, bottom)` | The same, from a pair of Theme colours (`Theme.pieceOf`), for older code |
| `Kit.button` | A key: `text`, `icon`, `style`, or `color` for a dab of paint. Set `Text` as usual; change its look only with `Kit.styleButton`, `Kit.colorButton`, `Kit.fillButton` (from the left, green or another style). `stacked`: its icon over its word, for a big square key (the camera's "Snap!") |
| `Kit.iconButton`, `Kit.toy` | A toy with its caption: glows while its menu is open, a red "!" badge, in the dark when you can't use it |
| `Kit.tag` | A ticket or a red tag with a word or an amount on it, and an icon over its left end |
| `Kit.note` | A line or two on a dark plate just big enough for them, for words over the 3D world. Gives the label to write on. A `low` one lies right under buttons: where it has no room it isn't there, rather than half under them |
| `Kit.bar` | A measure: a brass slot and its fill (`fill_gold` for a count, `fill_go` for cash toward a price) |
| `Kit.lights` | A strip of bulbs: `set(3)` lights three, and a bulb that is new pops |
| `Kit.tail(bubble, "bottom")` | The tail of a speech bubble, at its bottom, top or left |
| `Kit.panel` | A menu: frame, sign, the icon on the sign's left end (`Theme.PanelIcons`), a red X. `hug` ends the frame where its contents do, `fit` lets it grow, `width()` is the room inside. A click on it stays on it |
| `Kit.scroller(list)` | A list that scrolls, down or across. It isn't cut off at its ends: while there is more of it that way, it slides into a shadow (the more is hidden, the darker), and what comes next still shows a little. Its scroll bar is a slim brass rod instead of Roblox's flat grey strip, or none (`ScrollBarThickness` 0). Every `Kit.panel` does it by itself; call it for every other `ScrollingFrame` (a test checks) |
| `Kit.sign`, `Kit.bulbs` | The lit board for a title, and bulbs that chase along an edge |
| `Kit.paper(card, top, bottom)` | Tints a card: notices by kind (`Theme.Toasts`) |
| `Kit.pop`, `Kit.stamp`, `Kit.press`, `Kit.holdKey`, `Kit.land`, `Kit.leave`, `Kit.flash`, `Kit.shake`, `Kit.lightUp` | How things move (above) |
| `Kit.box(object, x, y, width, height)` | Places a thing in pixels, held by its middle |
| `Kit.highlight(object, true)` | Marks what is picked: a card turns gold, anything else gets a gold ring |
| `Kit.label`, `Kit.icon` | Text that fits its box, and an icon from the atlas |
| `Kit.write(label, words)` | Writes words that may take two lines or more, and breaks them again when the label changes size. Rich text keeps its colours. `TextFit.lines` does the same for words of a size you set yourself |
| `Kit.oneSize()` | Words that do the same job, written in one size: the biggest that fits all of them. Hand it every key or label of the list |

## Rules for new UI code

1. Build with `Kit`, and take colours and fonts from `Theme`. No screen has
   its own colour, font or picture.
2. Pick the piece by what the thing **means** (the first table), not by what
   looks nice there.
3. A Frame made of a piece has no `UIListLayout` and no `UIPadding` of its
   own: they would move the piece. Put them on a clear Frame inside it.
4. Green is for money. One green key on a card. A main key that costs nothing
   is gold; on build mode's keys `Ui/ActionBar` sees to it, by their ids.
5. Normal case, short words. If a word doesn't fit, use a shorter word. Words
   that do the same job in a list (the prices on its keys, the line under each
   name) go through `Kit.oneSize()`. Roblox fits each to its own box, and
   "Buy $40" half again as big as "Add $25,000" next to it looks automatic.
6. Give a label a box about 1.3 times as tall as its letters: Nunito keeps
   air over and under them. No capital is under 7 px tall on a phone (a
   `TextSize` of about 14). On a key the words stay smaller than the key
   (`Kit.button` sees to it): letters from edge to edge look like nobody
   looked. Leave a line 5% of its room free anyway: Roblox rounds a text's
   size up to a whole pixel of the screen, so on a laptop at 125% a word of
   20 px is as wide as one of 20.8 (measured in Studio, 2026-12-27).
7. Every button is at least 44 px (`Theme.MIN_TAP`), also one that looks
   thinner: a notice you can tap has room for a finger under it. A tool's key
   has a picture of what it does beside its word (`Ui/ActionBar`, by its id):
   on a phone you find it by the picture. The keyboard's key for it is a small
   dark tag on its corner ("R"), not a word in it ("Rotate (R)").
8. Things may lie over an edge, never over words: a red tag sits on a
   card's corner or top edge, clear of the lines round it. A notice that
   can't stay clear of the letters on a menu's sign hides all of them for its
   few seconds (`TextFit.cover`), never half. One that stays moves up to the
   cash's edge instead. What leans over a sign's top needs room inside the
   CanvasGroup, or its tip is cut off.
9. A new icon or piece is modelled in [art/hud](../art/hud/README.md), never
   an emoji and never taken from another game.
10. A `ProximityPrompt` on something in your cinema is never Roblox's black
    plate: its holder's tag goes in `PlotPromptController`, and what its key
    says and its colour in `Logic/PromptLook`.

## How a piece gets on the screen

All the pieces are on one picture (`art/hud/skin/skin.png`). `Kit.plate`
puts one on an object as a child ImageLabel called "Skin", behind what is in
it, and stretches it with Roblox's 9-slice: the ends keep their shape and only
a plain strip in the middle grows. `Logic/Skin` holds the numbers (unit tested
against the art's own list) and says how big the ends are for a given size.

Until the pictures are uploaded (`Skin.PAGE`, `IconAtlas.PAGES` 6 to 9 are
`""`), or when one fails to load, everything is drawn in plain colours of the
same shape (`Theme.Plates`) with the older flat icons, so nothing breaks. If
the pieces' picture doesn't load, the game asks for it again after 5, 15 and
45 seconds. A child called "Plain" is there only for the plain look.

## Performance

The new look is lighter than the old one, because the light, the edge and the
shadow are in the picture instead of a `UIStroke`, a `UIGradient` and a
`UICorner` each. Things on the screen of a phone, counted outside Studio:

| Screen | Objects, before and now | Outlines (`UIStroke`), before and now |
| --- | --- | --- |
| The HUD alone | 134 and 108 | 24 and 15 |
| Upgrades open | 402 and 372 | 86 and 62 |
| Shop open | 253 and 156 | 56 and 21 |
| Settings open | 326 and 237 | 73 and 34 |

All the pieces are on one picture and the icons on four, 1024 x 1024 each, so
there is little to load. With Reduced Motion the bulbs stay lit and nothing
bounces.

## What it changes from earlier decisions

| Decision | What changes | What stays |
| --- | --- | --- |
| D-035 Marquee Night | The whole look: purple boards, candy buttons, Luckiest Guy and Fredoka One, capitals, flat icons | Our own icons, everything built from Theme and Kit, red signs and marquee bulbs |
| D-020 UI plan | The left rail's buttons have no box. The counter prompts are our own keys, not Roblox's black plates | Where everything is, sizes, one menu at a time, how a prompt works |
| D-041 menus as cards | A level is a strip of bulbs, ribbons are red tags, buttons say "Buy", not "BUY" | The cards, their order and what they say |
| D-054, D-098 the goal | A dark plate with its reward's ticket stuck on | The goals, when it folds |
| D-049 sprint | A red running shoe on the phone's RUN button instead of the word | Where it is, tapped on and off, gold while on |
| D-031, D-044, D-049, D-053, D-065 build mode ([before and after](img/build-mode-prop-cupboard.jpg)) | A picture on every tool's key, hints and prices on a dark plate, "Place", not "PLACE" | The tools, where they are and what they do |
| D-048 settings, D-058 name, D-059 Shop, D-078 Welcome back, D-082 stars, D-083 new film, D-093 award | Their look | What they do |

## Later

| Idea | Tag |
| --- | --- |
| Card pictures of what you build, rendered with the same lamp | [Release], with the new build menu |
| The goal folds to its icon while you stand at a counter, as it does during a film (D-098): on a small phone it covers the workers behind it. Changes what D-054 does, so it is Andres's choice | [Release] |
| Sounds made for the keys (a push, a click back up) | [Release] |

## Decision

> **D-104 (PROPOSED 2026-12-27):** UI style "Prop Cupboard" replaces
> "Marquee Night" (D-035): everything on the screen is a small real thing from
> a cinema, modelled and lit in Blender. Money is a paper ticket, menus are
> red frames under a lit sign, buttons are keys that sink, levels are light
> bulbs. Nunito in normal case, Oswald capitals only on signs, green only for
> money.
