# PR #81: Your staff earn while you're away (offline earnings)

| | |
| --- | --- |
| PR | [#81](https://github.com/aruizfin/cinetycoon/pull/81) |
| Follows | D-023 (DECIDED 2026-12-05: 20% of staff income, 4-hour cap), the first [Release] item in docs/17 section 11 and the round 2 MVP gap list. Started by the coordinator on 2026-12-25 after Andres's "keep working with the heavy stuff" |
| Code | `claude/project-thread-skazx6`: `Logic/OfflineEarnings` (new), `Systems/OfflineEarnings` (new), `WelcomeBackController` (new), `Logic/ProfileSchema` (save v17), `Logic/SnackOrders` (`cashShare`), `Logic/PassState` and `Systems/Passes` (`cashKnown`), `Config` (`OfflineEarnings`), `Remotes` (`WelcomeBack`), `DevCommands` (`/away`), both `Main` scripts |
| Decision | D-078 (PROPOSED): how it is paid. Save v17 (`lastOnline`). Vision 0.61 |
| Tested | 2026-12-25, by Claude: Lune (locally; CI on the PR), then Studio 06:12-06:26 UTC (3 Plays) on the build the coordinator handed over (main `ef1c54b` on the empty `PlayerData_playtest3`) with PR 81 `3bf2fd1` copied in, on the fresh test store `PlayerData_offline1`, and the old v16 save in `PlayerData_guard1` |
| Result | **PASS**: all 14 Studio checks. 2 findings on the card, both fixed in `902fc1b` and re-checked in the same run (R1, R2) |
| Score | **6/10** (expected 6) |

## Checks in Lune

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The rules: rate from seats, staff and prices; nothing without a Cashier, a Cleaner or seats; junk reads as 0 | PASS | `tests/OfflineEarnings.spec.luau` |
| 2 | Time away from the server's clock; 0 for no `lastOnline`, junk, or a clock that ran ahead; nothing under 5 minutes, at most 4 hours | PASS | same |
| 3 | Payout: 20% for the time counted, whole dollars, 2x Cash doubles, capped flag | PASS | same ($48 a minute, 1 h: $576; 2x: $1,152; 10 h: $2,304 capped) |
| 4 | The card's words ("3 h 12 min") and the hire hints | PASS | same |
| 5 | Config holds D-023's 20% and 4 h and D-078's 5 min | PASS | same, read from Config's text |
| 6 | The snack cash a guest brings matches what `roll` and `total` charge | PASS | `tests/SnackOrders.spec.luau`: exact for three menus, and 20,000 rolled guests within 3% |
| 7 | The 2x Cash answer: known at once for placeholders, waited for on a pass on Roblox, a failed check is no answer | PASS | `tests/PassState.spec.luau` |
| 8 | The REAL `Systems/OfflineEarnings` with fake systems and a clock: paid once the cinema is drawn, from the save's `lastOnline` to the join (the loading seconds not counted); the card's fields; once only | PASS | `tests/OfflineEarningsSystem.spec.luau` |
| 9 | Same: waits for the 2x Cash answer and doubles; pays with what is known after 25 s; caps at 4 h | PASS | same |
| 10 | Same: a player who leaves before being paid keeps the save's `lastOnline` (their next join pays from it); a new save pays nothing and then follows the clock; a rejoin under 5 minutes pays nothing | PASS | same |
| 11 | Same: staff who sell nothing get the hire toast, only once a ticket was sold; `lastOnline` is set as a paid player leaves | PASS | same |
| 12 | Same: `/away 90` pays $864 at once with the card; `/away 120 rejoin` leaves the save saying 2 h ago and the next server pays 2 h 30 s | PASS | same |
| 13 | Save v17: every older save migrates with nothing changed and no `lastOnline`; a v17 save keeps it; a newer save is refused | PASS | `tests/ProfileSchema.spec.luau` |
| 14 | Whole suite and checks | PASS | 1,563 passed, 0 failed (main `ef1c54b`: 1,524); `Compile.spec` passes; StyLua, Selene (stand-in std), luau-lsp strict on both solvers clean |

## Studio test (2026-12-25, 06:12-06:26 UTC)

Kit: `/mnt/project-files/offline-earnings/studio-kit/` (`0-offline-kit.luau`,
then the compact `2-offline-hunks.luau` + `3-offline-new.luau`: the 9 changed
scripts rebuilt from Studio's own main text, the 3 new ones in full, each
checked against PR 81's fingerprints before anything was written). The build
handed over matched main `ef1c54b` exactly (129 scripts, code listing
1296447993); with PR 81 it was 132 / 1394056067 (= main + PR 81).

| # | Result | What happened |
| --- | --- | --- |
| S1 | PASS | New save: no card, no toast, no `[OfflineEarnings]` line, no error. The guide ran; SKIP ended it |
| S2 | PASS | `/staff 1`, `/away 60`: WELCOME BACK!, "You were away 1 h. Your staff kept the cinema running!", **+$756**, the rule line, COLLECT. Output: `[DevCommands] /away 60: staff $63/min, counted 3600 s, x1, paid $756` |
| S3 | PASS | COLLECT closed it; 8 coins were made and all gone after the flight; the cash was already up |
| S4 | PASS | `/away 300`: "You were away 5 h. Your staff earned for 4 h, the most that counts." **+$3,024** |
| S5 | PASS, finding 1 | `/pass DoubleCash on`, `/away 60`: **+$1,512**, boost 2, the 2X shown. It sat 6 px from the last digit and read "+$1,5122X" (finding 1) |
| S6 | PASS | `/away 3`: no card; toast "Away under 5 min pays nothing: that's a rejoin." |
| S7 | PASS | `/luck tickets 10`, `/staff 0`, `/away 60`: staff $0/min, no card; toast "Welcome back! Hire a Cashier and a Cleaner: staff keep your cinema earning while you're away." |
| S8 | PASS | Build mode open, `/away 60`: paid at once, but the card stayed shut (still shut 3 s later); it opened as DONE closed build mode |
| S9 | PASS | Its X closed it (8 coins), then the dark area round it (8 coins) |
| S12 | PASS, finding 2 | The card at an iPhone SE's size held sideways (531 x 279, the method of earlier tests; no device emulator): everything fits and reads, but the rows came to 3 px more than the body, so a scroll bar showed (finding 2). The rule line's letters are small there (12 px) |
| S13 | PASS | EFFECTS LOW, `/away 60`, COLLECT: no coins made (count unchanged), the card closed; EFFECTS back to FULL |
| S10 | PASS | `/away 90 rejoin`: toast "Your save says you left 90 min ago. Stop and Play again to be paid." Stop: the save said v17, `lastOnline` 90 min before the command (5,417 s before the read), lock none. Fix `902fc1b` copied in while stopped. Play: exactly one card as the cinema loaded, "You were away 1 h 32 min", **+$1,163** = 5,540 s x $63 x 20% / 60 (the 90 min + 2 min 20 s until the next Play). Output: `[OfflineEarnings] <id>: away 5540 s, counted 5540 s, staff $63/min, x1: paid $1163` |
| R1 | PASS | Re-check of finding 1 on the same card: `/away 60` with 2x Cash: the 2X is now the cash pill's gold chip, clear of the amount ("+$1,512 [2X]") |
| R2 | PASS | Re-check of finding 2: the 531 x 279 card's body holds its rows exactly (191 px of 191), no scroll bar; COLLECT's coins still fly |
| S11 | PASS | Stop: v17, `lastOnline` 1 to 4 s before Stop, lock none |
| S14 | PASS | The v16 save in `PlayerData_guard1` (cash 0, no `lastOnline`): loaded with no kick, no card, no error, its guide ran. Stop: v17, `lastOnline` set |

End: Studio put back exactly as handed over: main `ef1c54b` on the EMPTY
`PlayerData_playtest3`, 129 scripts, raw listing 2176796285 (code listing
1296447993), Edit mode, unsaved, no kit backup left. Test stores keep one
save each: `PlayerData_offline1` (v17, $16,326) and `PlayerData_guard1`
(now v17). Screenshots (kept out of the repo):
`/mnt/project-files/offline-earnings/screens/`.

### Findings

1. **The 2X read as more digits.** The stamp sat 6 px right of "+$1,512", so
   the row read "+$1,5122X". Follow-up: fixed in `902fc1b` (the cash pill's
   gold chip, a sixth of the row's height away, a little above the middle);
   re-checked in R1.
2. **A scroll bar on a phone-size card.** The rows came to 30 + 56 + 24 +
   44 = 154 px (the money row's 56 px minimum, COLLECT's 44 px tap minimum)
   where the 191 px body leaves them 151 after its padding and gaps.
   Follow-up: fixed in `902fc1b` (the money row takes what the others
   leave, up to its share, never under 40 px: 53 px there); re-checked in
   R2.

### Not checked, or checked another way

- The 25 s wait for Roblox's 2x Cash answer: in Studio the passes are
  placeholders, known at once. Lune covers it (check 9).
- Coins and the cash pill's pop were checked by counting the coins made and
  destroyed, not by watching them; sounds weren't heard (Claude can't hear
  Studio).
- The card waiting for the guide: the same check as build mode (S8), not
  played separately.
- A real phone and real hours away: Andres's real-phone hour and the beta.

## Studio test plan (written before the test)

Rules: never `PlayerData_v1`; a fresh test store (`PlayerData_offline1`);
never save or publish the place; end on the empty `PlayerData_playtest3` and
the build the coordinator handed over (or this PR left in, if Andres's card
says merge). Kit and steps: `/mnt/project-files/offline-earnings/`.

Numbers for the starter cinema (12 seats, Ticket Booth level 0: $5 a
ticket, popcorn only: $3) with `/staff 1` (Cashier 10, Snack Worker 5,
Cleaner 10 a minute): the staff earn $63 a minute with nobody at the
counters (9.6 tickets, 5 orders), so 20% is $12.60 a minute.

| # | Check | Expect |
| --- | --- | --- |
| S1 | Play on the fresh store (a new save) | No card, no toast from it. Output: no `[OfflineEarnings]` line, no error |
| S2 | `/staff 1`, then `/away 60` | Card WELCOME BACK!: "You were away 1 h. Your staff kept the cinema running!", **+$756**, "Staff earn 20% of their sales while you're away, for up to 4 h. Train them to earn more!", COLLECT. Cash up $756. Output `[OfflineEarnings] ... paid $756` |
| S3 | COLLECT | Card closes, 8 coins fly to the cash pill, it pops, coins jingle |
| S4 | `/away 300` | "You were away 5 h. Your staff earned for 4 h, the most that counts." **+$3,024** |
| S5 | `/pass DoubleCash on`, `/away 60`, then `/pass DoubleCash` | **+$1,512** with a gold 2X stamp right of the money |
| S6 | `/away 3` | No card; toast "Away under 5 min pays nothing: that's a rejoin." |
| S7 | Sell one ticket by hand (or `/luck tickets 10`), `/staff 0`, `/away 60` | No card; toast "Welcome back! Hire a Cashier and a Cleaner: staff keep your cinema earning while you're away." |
| S8 | `/staff 1`, open build mode, `/away 60`, wait 5 s, close build mode | The card waits, then opens as build mode closes |
| S9 | Close the card with its X, then with the dark area (two `/away 60`) | Coins fly either way; cash already up |
| S10 | The real join: `/away 90 rejoin`, Stop, Play again | After the cinema loads (and no sooner): "You were away 1 h 3x min", about **+$1,134** plus $12.60 a minute between Stop and Play. Exactly one card |
| S11 | Stop. Peek the store's save | `version = 17`, `lastOnline` within a few seconds of Stop, lock released |
| S12 | Device emulator, a phone in landscape (iPhone 14 or similar): `/away 60` | The card fits, the money is big and readable, COLLECT is a thumb-sized button |
| S13 | SETTINGS > EFFECTS LOW, `/away 60`, COLLECT | No flying coins; the cash pill still pops; the jingle plays |
| S14 | An old save: a v16 save from `PlayerData_playtest3`'s backups or a store from an earlier test (one key) | Loads as v17 with its cinema as it was, no card on that join, `lastOnline` set after |

## Problems and rough edges (known before the test)

- The money goes into the cash before the card shows, so the cash pill
  counts up as the card opens; COLLECT's coins and pop confirm it. Paying on
  COLLECT instead would let a closed or broken client lose it.
- The time counted ends at the join; the wait for the cinema (a few
  seconds) is counted as played.
- A server that crashes keeps the `lastOnline` of its last autosave (up to a
  minute old): that minute is paid as time away next time. Harmless.
- No "your cinema earned $X" phone notification (docs/17 section 7.5): it
  needs an Open Cloud key and a scheduler outside Roblox. Andres's call.
- The Staff menu doesn't say what the staff earn while you're away yet; the
  card is the first place a player learns the rule.
- Found in the test: on a card the size of a phone held sideways the rule
  line's letters are 12 px tall. It reads, but small; Andres's real-phone
  hour will tell whether it needs more room.

## Score

**6/10** (expected 6). In Studio it paid to the dollar what the rules say
($756 for an hour, $3,024 at the 4-hour cap, $1,512 with 2x Cash, $1,163 for
a real 1 h 32 min rejoin), once, as the cinema loaded, and the card is
polished: big gold money, a 2X tag like the cash pill's, coins flying into
the cash. Held at 6 because every idle game has a welcome-back gift, so it
brings players back the next day but gets nobody to try ours, and nothing
tells a player before they leave that their staff keep earning.

What would raise it: a "while you're away: $X a minute" line on the Staff
menu, so players see it before they leave, and the "your cinema earned $X"
phone notification once Andres OKs an Open Cloud key; then day-2 return
numbers from the funnel: about 7.
