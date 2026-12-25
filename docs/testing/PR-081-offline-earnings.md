# PR #81: Your staff earn while you're away (offline earnings)

| | |
| --- | --- |
| PR | [#81](https://github.com/aruizfin/cinetycoon/pull/81) |
| Follows | D-023 (DECIDED 2026-12-05: 20% of staff income, 4-hour cap), the first [Release] item in docs/17 section 11 and the round 2 MVP gap list. Started by the coordinator on 2026-12-25 after Andres's "keep working with the heavy stuff" |
| Code | `claude/project-thread-skazx6`: `Logic/OfflineEarnings` (new), `Systems/OfflineEarnings` (new), `WelcomeBackController` (new), `Logic/ProfileSchema` (save v17), `Logic/SnackOrders` (`cashShare`), `Logic/PassState` and `Systems/Passes` (`cashKnown`), `Config` (`OfflineEarnings`), `Remotes` (`WelcomeBack`), `DevCommands` (`/away`), both `Main` scripts |
| Decision | D-078 (PROPOSED): how it is paid. Save v17 (`lastOnline`). Vision 0.61 |
| Tested | 2026-12-25, by Claude, in Lune (locally; CI on the PR). **Studio: not run yet**: it waits for the coordinator's hand-over (a playtest has Studio first) |
| Result | Lune: PASS. Studio: to do |
| Score | Expected **6/10** (docs/ECONOMY.md section 9); the real one after the Studio test |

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

## Studio test plan (about 20 minutes)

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

## Score

Expected **6/10** (docs/ECONOMY.md section 9): a welcome-back gift brings
players back the next day, but every idle game has one, so it gets nobody to
try ours. Day-2 return is what Roblox's 28-day window rewards (docs/17), so
it matters more for the launch than for the first impression. Real score
after the Studio test.
