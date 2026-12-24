# PR #61: The first gamepasses, 2x Cash, Star Paint and the Shop

| | |
| --- | --- |
| PR | [#61](https://github.com/aruizfin/cinetycoon/pull/61) |
| Decision | D-059 PROPOSED ([docs/26-GAMEPASSES.md](../26-GAMEPASSES.md)): 2x Cash (249 Robux) and Star Paint (149 Robux), Andres's pick on the decision card. Save v16 (Star Paint's finish ids; v14 is the starter cinema, D-056, and v15 cinema names, D-058) |
| Code to test | The build Andres will playtest: main `ad355db` (PRs 57 and 58) + PR 59 at `f272629` + this PR at `eb07e76`, merged as scratch commit `9f76cf7` (save v16; 1,247 Lune tests pass). In Studio: 116 scripts, listing hash 3597161686 with `PlayerData_v1`, copied with the segmented kit (`/mnt/project-files/gamepasses/studio-kit/to-combined-9f76cf7-from-e00ffe1/`). This PR's own scripts: 4 new (`Systems/Passes`, `Logic/PassState`, `Logic/ShopCards`, `Ui/ShopPanel`) and 13 changed (`Config`, `Main.server`, `Systems/BoxOffice`, `Systems/DevCommands`, `Systems/Build`, `BuildCatalog`, `Logic/BuildPaint`, `Logic/PayoutText`, `Logic/ProfileSchema`, `Controllers/ServiceFxController`, `Controllers/HudController`, `Controllers/BuildController`, `Ui/PaintPalette`) |
| Tested | 2026-12-23 23:38 to 23:59 UTC, on Andres's card "Test in Studio, then show me" (22:53 UTC), after the coordinator handed Studio over (23:32 UTC). New test store `PlayerData_passes1` (empty before the first Play), 2 Plays, then one fresh join on the throwaway store `PlayerData_playtest0`. Andres's save `PlayerData_v1` was never loaded, read or written. No purchase window was opened. Re-checks R1 and R2: 2026-12-24 01:27 to 01:43 UTC, after the coordinator handed Studio back (01:24 UTC; it held the playtest build untouched, store `PlayerData_playtest2` still empty), on combined build 2 (`1401c85`: + the Glass and Hologram fix d59b24a) and then 3 (`4035f41`: + 128c0a6, game code equal to this PR's head), on the first test's store `PlayerData_passes1`, 2 Plays |
| Score | **6/10** (5 at the first test; 6 after re-checks R1 and R2 on 2026-12-24 showed Glass and the reworked Hologram in daylight) |
| Expected score | 6/10: the Shop is clean and never pushy, 2x Cash is the pass tycoon players look for and Star Paint gives every player something to show off, but passes add no fun for a free player, and none of it earns or is tried for real until the passes exist on Roblox (from the plan, before the test) |

No purchase window is opened in this test: the pass ids are 0 (SOON), and
passes are switched on with `/pass` (Studio only). A July 2026 report of a
Studio test purchase charging real Robux is why the one purchase check
waits for Andres, after he creates the passes (docs/26 section 5).

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | New save on `PlayerData_passes1`. The rail's Shop button is no longer grey and locked; tap it: SHOP opens with 2X CASH and STAR PAINT side by side, both buttons grey SOON. Tap SOON: a toast says it's coming soon. X closes it. Read every label's TextBounds (name, pitch, button, small print) and LOOK at a screenshot | PASS. Fresh save: the furnished starter cinema, guide step 1 of 5, cash 0, the Shop button on the rail (not grey). SHOP opens with 2X CASH and STAR PAINT side by side, both grey SOON; the guide hides while it's open. Tapping SOON: toast "2x Cash is coming soon to the Shop!". X closes it. TextBounds at 1530 x 596: names 30 px, pitches 2 lines of about 18 px, picture marks 56 px, button labels 30 px, small print 18 px. Pictures `combined-02-shop-soon.jpg`, `combined-03-soon-toast.jpg` |
| 2 | Phone size: resize `Panels.Shop` to 531 x 279 on the client. One row per pass, the button on the right, every button at least 44 px, no label under 10 px, nothing clipped | PASS. At 531 x 279 the cards turn into rows, the button on the right: buttons 123 x 51, names 20 px, pitches 13 px lines in a 26 px box, marks 21 px, small print 16 px, nothing clipped. Picture `combined-04-phone-rows.jpg` |
| 3 | `/pass` lists DoubleCash and StarPaint, both off. `/pass DoubleCash on`: the gold 2X chip pops onto the cash pill (whole, not cut by the screen's top edge), the 2x Cash card turns gold OWNED with a gold outline | PASS. `/pass`: "Passes: DoubleCash (off), StarPaint (off). Type /pass <name> on or off." `/pass DoubleCash on`: "DoubleCash: on.", `Pass_DoubleCash` true, the gold 2X chip on the cash pill (42 x 28, its top 5 px under the screen's top edge, whole), the card gold OWNED with a gold outline. Picture `combined-05-owned-2x-chip.jpg` |
| 4 | Sell a ticket and serve a snack by hand: the float says "+$N 2X" and cash goes up by twice the price. Hire the Cashier: its sales are doubled too. A star guest's float reads "+$N (xM) 2X" (`/mythic` or wait) | PASS. By hand: tickets "+$10 2X" (+$10 each), snacks "+$6 2X". `/staff 1`: the Cashier's sales come with boost 2. `/mythic`: the star's sale is $500 (x50, boost 2) and its float reads "+$500 (x50) 2X" (floats read on the client: Studio's screenshots leave out always-on-top billboards) |
| 5 | `/pass DoubleCash off`: chip gone, card back to SOON, sales single again. `/pass DoubleCash`: back to Roblox's answer (off) | PASS. `/pass DoubleCash off`: chip gone, card back to SOON, sales "+$5" and "+$3" with boost 1. `/pass DoubleCash`: "DoubleCash: back to what Roblox says.", attribute false (the pass ids are 0, so Roblox says no) |
| 6 | Build mode, Paint tab: the materials row ends with Foil, Neon, Glass, Hologram, dark with a lock. Tap Foil: the status line says "Foil comes with Star Paint, coming soon to the Shop." and nothing is picked. Send `RequestPaint` with finish "neon" on the remote: refused, "That paint comes with Star Paint, in the Shop." Place an item with finish "foil": it comes in its own finish | PASS. The materials row ends with Foil, Neon, Glass, Hologram: dark, lock icon (Glass and Hologram scroll in from the right). Tapping Foil: "Foil comes with Star Paint, coming soon to the Shop." and nothing picked. `RequestPaint` with finish "neon" from the client: refused with `NeedsPass` (the status line shows the reason only for build mode's own requests). `RequestPlace` of a plant with finish "foil": placed, cash -$20, in its own finish (`finish=nil`). Pictures `combined-06-paint-locked.jpg`, `combined-07-foil-locked-tap.jpg` |
| 7 | `/pass StarPaint on`: the four chips unlock at once (sparkle, plain). Paint a wall Popcorn Gold + Foil, a seat row Neon, a wall Glass, a pillar Hologram, and (Floor 2 bought) a floor upstairs Neon. LOOK at each in daylight from the play camera and the build camera: keep or swap each finish | PASS, with findings 1 and 2. `/pass StarPaint on`: "StarPaint: on.", the four chips turn plain with a sparkle at once; Foil picked shows gold. Painted (all `ok=true`): a back wall Popcorn Gold + Foil, a seat row Neon (its 8 cushions), a poster wall Glass, a marquee post Hologram, a lobby floor tile Sky Blue + Neon. Looked at in daylight from the build camera and from inside the room: Foil keep (crinkled gold reads as metal), Neon keep (seats glow; a light floor tile glows almost white), Glass swap (finding 1), Hologram keep with a fix (finding 2). Floor 2 wasn't bought on the fresh save, so the upstairs floor wasn't painted (the same `NeedsPass` check covers floors). Pictures `combined-08-starpaint-on.jpg` to `combined-12-holo-sky.jpg` |
| 8 | Stop, Play again (passes off: `/pass` isn't saved): the painted items keep their finishes, the chips are locked again, the test store's save is version 16 | PASS. Stop, Play: the five painted pieces kept their finishes and materials, `Pass_StarPaint` and `Pass_DoubleCash` false, the four chips dark with a lock again. The save read in Edit: version 16, cash $1,102, 58 items, finishes foil x1, glass x1, hologram x1, neon x2, lock released. Moves keep a piece's finish without the pass (the server checks the palette only for new paint and new pieces) |
| 9 | Phone in hand, 2 players (another player sees the painted cinema and the "+$ 2X" floats) | Andres's |

Also checked: a fresh join on the combined build (store `PlayerData_playtest0`, empty before) gives the 57-piece starter cinema, $0, guide step 1 of 5, both passes off, the cinema not yet named, the Shop on the rail.

## Findings

1. **Glass looks like plain paint.** On a solid piece (Transparency 0) Roblox
   draws the Glass material almost like SmoothPlastic: the poster wall painted
   Wine + Glass was hard to tell from its unpainted neighbours. A paid finish
   that shows nothing is a refund waiting to happen. Fix to pick: swap Glass
   for a material that shows on solid pieces (Ice or Glacier, which keep a
   frosted sheen, are the candidates to LOOK at), or make glass pieces
   partly see-through (costs: build mode's tint highlights only draw on fully
   solid parts, and see-through parts cost more to draw).
   Follow-up: fixed in d59b24a (not in Studio yet: Studio is Andres's for his
   playtest): a placed item's parts painted Glass are 50% see-through, as the
   catalog's own glass doors are, with Reflectance 0.2; build mode's
   previews stay solid so their tint still shows; a laid floor only takes
   the gloss. Mock-up and colours: `/mnt/project-files/gamepasses/screens/starpaint-fix-glass-hologram.jpg`.
   Re-check R1 below.
2. **Hologram vanishes on dark colours.** ForceField on a marquee post in its
   own wine colour left only the bulbs floating in the air (picture
   `combined-11-foil-neon-holo-dark.jpg`); painted Sky Blue + Hologram it read
   as a see-through glowing post (`combined-12-holo-sky.jpg`). Fix: lift a
   dark colour toward white when the finish is Hologram (or say "Hologram
   shines brightest on light colours" in the status line).
   Follow-up: fixed in d59b24a (not in Studio yet): Hologram draws its colour
   at full brightness in its own hue, mixed with white until it is at least
   60% light (`BuildPaint.lift`; Wine becomes pink, Black a pale lilac, Sky
   Blue stays as it was). Re-check R2 below.
   Re-check R2 (2026-12-24): the lift worked (Wine 255,122,155, Black
   223,223,255, Royal Blue 118,152,255), so a dark post no longer vanished
   more than a light one, but ForceField itself stayed a faint ghost in
   daylight in every colour: over the red carpet only the bulbs showed
   (`recheck-r2-forcefield-lifted.jpg`). A client-only look test (the server
   never saw it) drew the same posts as Neon at 50% see-through with the same
   lifted colours: they glowed pink and light blue, from inside the room and
   from the street, next to a ForceField post that still all but vanished
   (`recheck-r2-test-neon-client-only.jpg`, `recheck-r2-test-ab-street-client-only.jpg`).
   Fixed in 128c0a6: Hologram is material Neon, `seeThrough` 0.5, `light`
   0.6; Neon stays solid and keeps its colour. Loaded in Studio as combined
   build 3 and seen in the game: `recheck-r2-neon-hologram.jpg`,
   `recheck-r2-neon-hologram-street.jpg`.
3. Note: Neon on a light colour (Sky Blue floor tile) glows almost white.
   That is what Neon does; keep it, but a player may expect the colour to
   stay visible.
4. Note: from some close camera angles the "N waiting" pill (a billboard over
   the ticket booth in the world) sits behind the cash pill and the 2X chip.
   It is a world billboard, not part of the chip; no change.
5. Note (re-check R1): Glass shines on walls, where the room shows through
   (`recheck-r1-glass-wall-outside.jpg`). On seat cushions it reads more as
   dark tinted cushions than as glass, because the dark seat frame shows
   through (`recheck-r1-glass-seats.jpg`). Fine for a cosmetic; no change.

Re-checks after Andres's playtest (Studio is his until the coordinator hands
it back):

| # | Re-check | Result |
| --- | --- | --- |
| R1 | `/pass StarPaint on`. Paint a wall Wine + Glass, a seat row Glass, a floor upstairs Glass: the wall and the cushions are see-through (you see the room behind them), glossy, posters and frames solid; the floor is glossy, not see-through. MOVE the glass wall: its ghost is solid and tinted green or red. Paint it Original: solid again. LOOK in daylight from the play and build cameras: keep 0.5, or tune `seeThrough` and `shine` | PASS, keep 0.5 and 0.2. The first test's Wine + Glass poster wall loaded see-through (Glass, Transparency 0.5, Reflectance 0.2), its poster and frame solid; a second wall piece painted Wine + Glass the same (`ok=true`). From outside the room you see the seats, carpet and far wall through both pieces, next to a plain piece that stays opaque (`recheck-r1-glass-wall-outside.jpg`). A seat row painted Glass: its 8 cushions see-through and glossy (finding 5). Selected in build mode, the glass wall shows its gold selection box (a SelectionBox, which draws on see-through parts); MOVE: the ghost is solid (Transparency 0, Reflectance 0.2) with its tint Highlight on, red over a spot it can't go (`recheck-r1-move-ghost.jpg`); CANCEL left the wall where it was. Painted Original: back to its own art (SmoothPlastic, cream), Transparency 0, Reflectance 0. Floor upstairs: on `/showcase` (Floor 2 balcony), all of level 1's laid floor painted Glass (`ok=true`): its 5 paint layers are Glass, Transparency 0, Reflectance 0.2, glossy and never see-through (`recheck-r1-floor-upstairs.jpg`); `/showcase off` put the test cinema back. After Stop and Play the paint was all still there, with the pass off |
| R2 | Paint marquee posts Hologram in Original (Wine), Black and Royal Blue: each post glows (pink, pale lilac, light blue) instead of leaving its bulbs in the air; Sky Blue looks as before. Paint one back to Neon: its colour is the plain colour again. LOOK: keep 0.6, or tune `light` | FAIL on ForceField, then PASS on see-through Neon (128c0a6). Painted (all `ok=true`): Original (Wine), Black and Royal Blue posts, next to the first test's Sky Blue one. The colours came out lifted as planned, but ForceField stayed a faint ghost in daylight in every colour (finding 2's follow-up). With Hologram as Neon at 50% see-through (combined build 3, after a Stop and Play that kept every finish): Wine glows pink, Sky Blue light cyan, Royal Blue light blue, Black a white-lilac, all clearly visible from inside the room and from the street. A Wine hologram post painted Neon: Neon, solid, plain Wine (105,25,45), not lifted. Keep 0.6 |

Not tried: a real purchase (no pass exists yet; the one purchase check waits
for Andres after he creates the passes, on a phone, docs/26 section 5), phone
in hand and 2 players (step 9, Andres). (Painting a floor upstairs was done in
re-check R1, on the `/showcase` balcony.)

## Studio after the test

Left for Andres's playtest, as the coordinator asked: the same combined build
(116 scripts), Edit mode, no Play, unsaved, pointed at the EMPTY store
`PlayerData_playtest2` (listing hash 162009860). `PlayerData_playtest1` was not
used: it still holds the 2026-12-09 playtest's save. Passes are off unless
switched with `/pass` in chat (Studio only, not saved): `/pass` lists them,
`/pass DoubleCash on|off`, `/pass StarPaint on|off`, `/pass DoubleCash` goes
back to what Roblox says. Kit back to main `ad355db` with `PlayerData_v1`:
`/mnt/project-files/gamepasses/studio-kit/README.md`, section "Combined
playtest build".

After re-checks R1 and R2 (2026-12-24 ~01:43 UTC), as the coordinator asked:
combined build 3 (`4035f41`: main `ad355db` + PR 59 + this PR at 128c0a6,
whose game code is the same as this PR's head on main `96ab512`), 116
scripts, Edit mode, no Play, unsaved, pointed at `PlayerData_playtest2`,
checked EMPTY again (0 saves; listing hash 1340105220). `PlayerData_passes1`
holds the test save (lock released). Kits to the main `96ab512` with
`PlayerData_v1`: the README's section "Re-checks done: combined build 3".

