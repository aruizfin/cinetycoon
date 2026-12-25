# PR #84: The first gamepasses, ready to sell

| | |
| --- | --- |
| PR | [#84](https://github.com/aruizfin/cinetycoon/pull/84) |
| Follows | D-059 and PR #61 (the Shop, 2x Cash and Star Paint, merged 2026-12-24, 6/10). Andres's 2026-12-25 "offer the first game passes", then his card "Create both now, not on sale" (2026-12-25 08:07 UTC) |
| Code | `claude/project-thread-q37oih`: `Config` (`Passes`: the real ids, 2x Cash's pitch), `Systems/Passes` (six checks in the 45 s after a purchase window closes), `Ui/ShopPanel` (the card waits with "..." after a purchase), `tests/Passes.spec`; pass icons v2 in `art/passes/` (Blender, with their tools); docs/26 section 6 (the Roblox texts and how to put the passes on sale) |
| Decision | D-059 DECIDED (Vision 0.70): these two passes at 249 and 149 Robux, created on Roblox off sale. No save change |
| Roblox | Created 2026-12-25 08:34 UTC through Open Cloud from Studio, on Andres's card: 2x Cash = pass 2132961525 (icon 114354821087889), Star Paint = pass 2133069019 (icon 92034584061034). Both off sale, no price, icons approved by moderation |
| Tested | 2026-12-25, by Claude: Lune (locally; CI on the PR), then Studio 08:36-08:47 UTC (1 Play) on the build the coordinator handed over (main `cfde1b3`'s code, the same as main `974c531`, on the empty `PlayerData_playtest3`) with PR 84 `7d77051` copied in, on the fresh test store `PlayerData_passes2` |
| Result | **PASS**: all 10 Studio checks. 1 finding, about Roblox and not the game (Andres's account already counts as owning both passes) |
| Score | **6/10** (expected 6) |

## Checks in Lune

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The game's own passes, with the real ids, pass the server's start-up check (whole numbers, not shared), sell 2x Cash doubling every sale, use icons the atlas has, keep a whole Robux price and short card words | PASS | `tests/PassState.spec.luau` ("the game's passes (Config.Passes)") |
| 2 | A purchase on a live server counts when Roblox confirms it, also when Roblox's answer lags the purchase; a faked purchase event gives nothing, even after 50 s of checks | PASS | `tests/Passes.spec.luau` |
| 3 | New: when Roblox still remembers a "doesn't own it" from just before the purchase (it keeps that answer about 10 s), the pass counts within about 12 s. This case fails with the old checks at 2, 10 and 30 s and passes with the new 2, 6, 12, 20, 30 and 45 s | PASS | same ("count within about 12 s when Roblox still remembers a no from just before") |
| 4 | Studio purchases count at once; a window closed without buying gives nothing; a placeholder id 0 is never granted | PASS | same |
| 5 | Whole suite and checks | PASS | 1,572 passed, 0 failed (main `974c531`: 1,571); StyLua, luau-lsp strict clean; CI green on `7d77051` (Selene with the real Roblox std) |

## Studio test (2026-12-25, 08:36-08:47 UTC)

Kit: `/mnt/project-files/gamepasses/studio-kit-84/` (`0-pass-kit.luau`, then
the compact `2-pass-hunks.luau`: the 3 changed scripts rebuilt from
Studio's own main text, each checked against PR 84's fingerprints before
anything was written; `dry-run.luau` passed first). The build handed over
matched main `974c531` exactly (132 scripts, code listing 3162309960); with
PR 84 it was 132 / 2339707607 (= main + PR 84 `7d77051`).

Tools: dev commands from the client (`/pass`, `/staff`, `/away`), the Shop
and Paint tab clicked on screen, the paint request sent through the same
remote the Paint tab uses, and Roblox's answers read on the client
(`GetProductInfoAsync`) and the server (the `Pass_` attributes).

| # | Result | What happened |
| --- | --- | --- |
| S1 | PASS, finding 1 | Play on the fresh store (a new save): Roblox answered "owns it" for both passes, so `Pass_DoubleCash` and `Pass_StarPaint` turned true without a purchase. Shop: both cards OWNED; the gold 2X chip on the cash pill |
| S2 | PASS | `/pass DoubleCash off`, `/pass StarPaint off` (a free player): both cards OFF SALE. Roblox's answer on the client: `IsForSale` false, no price, the icons 114354821087889 and 92034584061034 (the v2 icons) |
| S3 | PASS | Tapping OFF SALE: toast "2x Cash is off sale right now.", no purchase window |
| S4 | PASS | 2x Cash's new pitch, "Every ticket and snack pays double, offline too.", fits the card on two lines, like Star Paint's |
| S5 | PASS | `/pass DoubleCash on`, `/staff 1`: the staff made 6 sales in 25 s, each floating "+$10 2X" (tickets) or "+$6 2X" (popcorn) |
| S6 | PASS | `/away 60`: WELCOME BACK! "You were away 1 h. Your staff kept the cinema running!", **+$1,512** with the 2X chip (2 x $756, the hour's pay without the pass), COLLECT |
| S7 | PASS | Paint tab with Star Paint off: Foil and Neon dark with a lock. `/pass StarPaint on`: both bright with the sparkle |
| S8 | PASS | With Star Paint: gold Foil on a window wall was accepted, and the wall turned gold Foil. With Star Paint off: pink Neon on the same wall was refused with `NeedsPass`, and the wall stayed gold Foil |
| S9 | PASS | `/pass StarPaint`, `/pass DoubleCash` (back to Roblox's answer): both true again, the cards OWNED |
| S10 | PASS | Output after the Play: no errors or warnings from the game, only its info lines (Greybox, Funnel, OfflineEarnings, DevCommands) |

End: Studio put back exactly as handed over: main `cfde1b3`'s code (code
listing 3162309960) on the EMPTY `PlayerData_playtest3`, 132 scripts, raw
listing 4045502924, Edit mode, unsaved, no kit backup left.
`PlayerData_round4a` (the playtest thread's) was not touched. The test
store `PlayerData_passes2` keeps one save (v17, $1,922). Screenshots (kept
out of the repo): `/mnt/project-files/gamepasses/screens/` (`pr84-*.jpg`).

### Findings

1. **Andres's account already counts as owning both passes.** Roblox
   answered "owns it" for both without a purchase. The passes were made with
   his account for his group's game, and Roblox seems to give them to it. So
   his own Shop says OWNED, and the first real purchase has to be made by
   another account (a tester's, or a second account of his). Not a bug in
   the game: the Shop showed exactly what Roblox said. Follow-up: docs/26
   section 6 says so in the steps to sales.

### Not checked, or checked another way

- A real purchase: Studio never opens a real purchase window here (a July
  2026 report had a Studio purchase charge real Robux), and the passes are
  off sale. The server's six checks after a purchase are covered in Lune
  (checks 2 and 3); the card's "..." wait and its toasts run only after a
  real purchase, so the first live purchase is their real check.
- The BUY button with Roblox's price: off sale, Roblox gives no price. It
  shows once the passes go on sale.
- The categories (Boosts, Cosmetics): the Open Cloud API has none; Andres
  can set them on the Creator Hub (docs/26 section 6).
- A phone: the Shop at phone size was checked in PR #61; the card's words
  are the same length as before.

## Score

**6/10** (expected 6). The passes now exist on Roblox with icons in the
game's style and honest texts, and in Studio the real ids behaved right end
to end: OFF SALE that never opens a purchase window, OWNED for an account
that has them, 2x Cash doubling staff sales and the offline gift ($1,512 for
an hour), and Star Paint locking and unlocking, with the server refusing a
locked finish. Held at 6 because nothing is on sale yet, no real purchase
has been made, so the wait after a purchase is tested only in Lune, and
passes add no fun for a free player.

What would raise it: both passes on sale once this update is published,
then one real purchase on a phone by an account that doesn't own them,
showing "..." and then "is yours!": about 7.
