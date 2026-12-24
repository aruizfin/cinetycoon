# PR #69: A second early star for new players around minute 20 (D-067)

| | |
| --- | --- |
| PR | [#69](https://github.com/aruizfin/cinetycoon/pull/69) |
| Code tested | To fill in at the Studio test |
| Decision | D-067 (DECIDED 2026-12-24: Andres's "Approve everything" and his card "Test and merge all six"); the rule is in [GAME_VISION.md](../../GAME_VISION.md) section 6 |
| Tested | Not yet: waits for the coordinator's Studio handover. Fresh test store only; Andres's save is never loaded, the place is not saved or published |
| Result | Not yet |
| Score | Expected **6/10**: every new player gets a second star moment around minute 20, which fills the dull middle the playtest found; held back because the rule is invisible when it works and the second star is the same Pellicano again |

How it will be checked:

- List every script in Studio against the state the coordinator hands over,
  patch in this PR's 4 scripts (`Logic/Rarity`, `Config`,
  `Systems/BoxOffice`, `Systems/DevCommands`) with patches that check each
  file before and after, and point `PlayerData` at a store nobody has used,
  so the first Play makes a brand-new save.
- On the client, log every star arrival (the `Announce` remote, kinds
  "legendary" and "mythic") and every ticket sale with its rarity (the
  `ServiceFx` remote), with the time. On a new save, tickets sold this
  session are the save's lifetime count.
- `/luck` prints the rules' state to the Output: the tickets the session
  began at, the second star's ticket and the minutes left.

## Steps

| # | Step | Result |
| --- | --- | --- |
| 1 | **New save, real numbers.** Play the fresh save, `/staff 3`, watch the first star come (ticket 30 to 60); `/luck` | |
| 2 | **The ticket.** `/luck tickets <its ticket - 5>`, let the Cashier sell: a Legendary banner when the save reaches its ticket; 20 more guests bring no third | |
| 3 | **The minutes.** `/resetdata`, `/luck new`, the first star again, then `/luck minutes 15`: the next guest is a Legendary | |
| 4 | **Older saves untouched.** `/luck tickets 500`, `/luck new`, `/luck minutes 30`, `/guests 20`: no star forced; `/luck` says "an older save" | |
| 5 | **Coming back.** Leave the test save at 150 tickets, Stop and Play: `/luck` counts the first star as met and shows 15 minutes; `/luck minutes 15` then a guest: a Legendary | |
| 6 | **No errors** in the Output | |
| 7 | **2 players** (each cinema has its own streak) | Not run: needs Andres |
