# PR #61: The first gamepasses, 2x Cash, Star Paint and the Shop

| | |
| --- | --- |
| PR | [#61](https://github.com/aruizfin/cinetycoon/pull/61) |
| Decision | D-059 PROPOSED ([docs/26-GAMEPASSES.md](../26-GAMEPASSES.md)): 2x Cash (249 Robux) and Star Paint (149 Robux), Andres's pick on the decision card. Save v16 (Star Paint's finish ids; v14 is the starter cinema, D-056, and v15 cinema names, D-058) |
| Code to test | `claude/project-thread-q37oih` on main `e00ffe1`. 4 new scripts: `Systems/Passes`, `Logic/PassState`, `Logic/ShopCards`, `Ui/ShopPanel`. 13 changed: `Config`, `Main.server`, `Systems/BoxOffice`, `Systems/DevCommands`, `Systems/Build`, `BuildCatalog`, `Logic/BuildPaint`, `Logic/PayoutText`, `Logic/ProfileSchema`, `Controllers/ServiceFxController`, `Controllers/HudController`, `Controllers/BuildController`, `Ui/PaintPalette` |
| Tested | Not yet. Needs Andres's card for the Studio test, a new test store (`PlayerData_passes1`, never his own save) and the coordinator's handover |
| Expected score | 6/10: the Shop is clean and never pushy, 2x Cash is the pass tycoon players look for and Star Paint gives every player something to show off, but passes add no fun for a free player, and none of it earns or is tried for real until the passes exist on Roblox (from the plan, before the test) |

No purchase window is opened in this test: the pass ids are 0 (SOON), and
passes are switched on with `/pass` (Studio only). A July 2026 report of a
Studio test purchase charging real Robux is why the one purchase check
waits for Andres, after he creates the passes (docs/26 section 5).

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | New save on `PlayerData_passes1`. The rail's Shop button is no longer grey and locked; tap it: SHOP opens with 2X CASH and STAR PAINT side by side, both buttons grey SOON. Tap SOON: a toast says it's coming soon. X closes it. Read every label's TextBounds (name, pitch, button, small print) and LOOK at a screenshot | |
| 2 | Phone size: resize `Panels.Shop` to 531 x 279 on the client. One row per pass, the button on the right, every button at least 44 px, no label under 10 px, nothing clipped | |
| 3 | `/pass` lists DoubleCash and StarPaint, both off. `/pass DoubleCash on`: the gold 2X chip pops onto the cash pill (whole, not cut by the screen's top edge), the 2x Cash card turns gold OWNED with a gold outline | |
| 4 | Sell a ticket and serve a snack by hand: the float says "+$N 2X" and cash goes up by twice the price. Hire the Cashier: its sales are doubled too. A star guest's float reads "+$N (xM) 2X" (`/mythic` or wait) | |
| 5 | `/pass DoubleCash off`: chip gone, card back to SOON, sales single again. `/pass DoubleCash`: back to Roblox's answer (off) | |
| 6 | Build mode, Paint tab: the materials row ends with Foil, Neon, Glass, Hologram, dark with a lock. Tap Foil: the status line says "Foil comes with Star Paint, coming soon to the Shop." and nothing is picked. Send `RequestPaint` with finish "neon" on the remote: refused, "That paint comes with Star Paint, in the Shop." Place an item with finish "foil": it comes in its own finish | |
| 7 | `/pass StarPaint on`: the four chips unlock at once (sparkle, plain). Paint a wall Popcorn Gold + Foil, a seat row Neon, a wall Glass, a pillar Hologram, and (Floor 2 bought) a floor upstairs Neon. LOOK at each in daylight from the play camera and the build camera: keep or swap each finish | |
| 8 | Stop, Play again (passes off: `/pass` isn't saved): the painted items keep their finishes, the chips are locked again, the test store's save is version 16 | |
| 9 | Phone in hand, 2 players (another player sees the painted cinema and the "+$ 2X" floats) | Andres's |

## Findings

None yet.
