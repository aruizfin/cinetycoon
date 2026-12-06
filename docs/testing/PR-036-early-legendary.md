# PR #36: Early first Legendary for new players + a bad-luck cap (D-039)

| | |
| --- | --- |
| PR | [#36](https://github.com/aruizfin/cinetycoon/pull/36) |
| Code tested | `claude/early-legendary-1796582996` @ `7fe25e0` (main `b3ce43a` plus the PR's 2 commits). Studio held main `b3ce43a` exactly before the test (79 of 79 scripts, length and checksum); the PR's 3 scripts (`Logic/Rarity`, `Config`, `Systems/BoxOffice`) were patched in and checked against `7fe25e0`. For the test only, `PlayerData` saved to a store nobody had used (`PlayerData_legendtest1`) |
| Decision | D-039 (DECIDED 2026-12-06 by Andres's card "Early Legendary for new players"); the rule is in [GAME_VISION.md](../../GAME_VISION.md) section 6 |
| Tested | 2026-12-06, about 21:08 to 21:25 UTC. Claude played solo in Studio on a brand-new test save (Andres approved the test on a fresh test save; his real save was never loaded). The 2-player step is Andres's |
| Result | **Pass**, no fix needed. A brand-new save met the Pellicano at its 54th ticket (the rule forced it once the save had sold 53, inside the 30 to 60 window), 5½ minutes after Play, and no second one was forced; with a cap of 15, two batches of 16 guests brought exactly the 2 forced Legendaries; an "old" save got none. No errors in Output |
| Score | **6/10**: every new player now meets the Pellicano within their first few minutes (in the test at ticket 53, 5½ minutes in), the game's best moment, where before 6 in 10 new players saw none in their first 10 minutes; held back because it is invisible when it works, does nothing once a player has met one, and there is only one creature to meet |

How it was checked:

- I listed every script in Studio (79, all equal to main `b3ce43a`, length
  and checksum), patched in the PR's 3 scripts with patches that check each
  file before and after, and pointed `PlayerData` at the test store
  `PlayerData_legendtest1`. Reading that store before the first Play
  confirmed it was empty, so the first Play made a brand-new save (cash 0,
  0 tickets sold, the starter cinema, the guide on).
- The command bar can't change the numbers in a running game (it gets its
  own copy of `Config`), so steps 2 and 3 changed the one `LegendaryLuck`
  line in Studio's `Config` between plays, each change checked by length
  and checksum.
- On the client I counted every ticket sale (the `ServiceFx` remote, kind
  "ticket", with the guest's rarity) and every Legendary arrival (the
  `Announce` remote, kind "legendary", which shows the big banner), with
  the number of tickets sold before it. On a new save, tickets sold this
  session are the save's lifetime count. After step 1 the test save said
  76 tickets sold, the same as the count.
- Dev commands were typed in the chat box: `/staff 3` (the cashier, snack
  worker and cleaner at level 3, so tickets sell by themselves) and
  `/guests 16`.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | **New player, real numbers** (first Legendary at a random ticket from 30 to 60; nobody waits past 400 guests). Play the fresh save, `/staff 3`, watch | **Pass.** Tickets sold at about 10 a minute (the 12-seat starter cinema). At 5 min 28 s, with 53 tickets sold, the banner "LEGENDARY GUEST! Ciak Ciak Pellicano is in your line! It pays x15." showed and the Pellicano bought ticket 54 (x15). Then 22 more tickets, all Common: no second one forced. Output: only the two start-up lines, no errors |
| 2 | **Bad-luck cap**: `cap = 15`, early rule off (`newSaveTickets = 0`). `/guests 16`, 3 s later `/guests 16` | **Pass.** Two banners, 4 s apart, one per batch, exactly where the cap forces them (by chance alone, 2 Legendaries in 32 guests happen about 1 time in 90). No errors |
| 3 | **Old saves untouched**: `newSaveTickets = 20, firstFrom = 1, firstBy = 1` (a save under 20 tickets would get one at its very first guest). The test save had 83 tickets | **Pass.** 98 s of play, 16 tickets and about as many guests, no Legendary. No errors |
| 4 | **2 players** (each cinema has its own streak) | Not run: needs Andres (extra test windows can't be driven remotely) |

Afterwards I put `Config` back to the PR's numbers, then main's 3 scripts,
then `PlayerData` on "PlayerData_v1", and listed every script again: all 79
matched main `b3ce43a` byte for byte, the same as before the test. The test
save stays in `PlayerData_legendtest1` (version 5, 102 tickets, no lock);
nothing reads that store.

## Notes

1. **A returning new player can meet one at their first guest.** The rule
   is per session (no save change), so a save that left after its 30th
   ticket but before its 100th, without meeting a Legendary, gets one at
   the first guest of its next session. That is a "welcome back" for
   players in roughly their first 10 minutes, and it is by design; after
   100 tickets the rule stops for good.
2. **Real new players sell by hand at first.** In the test the cashier sold
   from the 10th second. A new player sells at the booth until they hire a
   cashier ($750); the "minutes 3 to 6" holds when they keep up with the
   line (about 10 guests a minute with 12 seats).
3. **The banner and the guide don't clash.** The Legendary banner came while
   the guide showed its step 5 card: the banner sits at the top, the card
   at the bottom, both readable.
4. **After the test**, main moved (#34 floors, #33 launch research) and was
   merged into this PR at `ea7cbe5`. Neither touched this PR's 3 scripts
   (floors changed `ProfileSchema` to save v6 and keeps `stats.ticketsSold`
   as it was), and all 712 tests pass, so the test above still holds; it
   was not re-run on top of floors in Studio.

Screens: the banner crop is in the project files
(`creatures-roster/early-legendary/screens/step1-banner.jpg`), not in the
repo (the wide shots show the player's avatar and plot).
