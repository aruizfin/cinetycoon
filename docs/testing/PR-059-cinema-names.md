# PR #59: Name your cinema

| | |
| --- | --- |
| PR | [#59](https://github.com/aruizfin/cinetycoon/pull/59) |
| Follows | The Game Vision's onboarding row ("Onboarding: name your cinema"), which D-029 left for the next save change. Andres (2026-12-23): "implement everything" |
| Code to test | `claude/project-thread-hf2mig` @ `fb8f2f3` (main `3df2644`, PR 57, merged in), then the fix `f272629`. Studio held main `e00ffe1`, so the copy also brought in PR 57's scripts: 19 scripts, 14 changed and 5 new (`Logic/CinemaName`, `Systems/CinemaNames`, `Ui/NameCard`, and PR 57's `Logic/Audience` and `Systems/SeatedFigures`). Main `ad355db` (PR 58, the starter cinema) was merged in after the test, at `22b0e78` |
| Decision | D-058, PROPOSED (docs/27-CINEMA-NAMES.md). Save v15 (`cinemaName`) |
| Tested | 2026-12-23, about 23:14 to 23:32 UTC, by Claude, solo, 3 Plays, on the test stores `PlayerData_names1` (a brand-new save) and `PlayerData_namesold1` (a copy of a v13 test save). Andres's save was never loaded |
| Result | Pass, after 1 fix (re-checked). Steps 1 to 10 of the plan pass; the server also turned away every malformed request sent by hand. The star toast other players see, a real phone's keyboard and 2 players are Andres's |
| Score | **5/10**: Naming works end to end on a new and an old save: the first goal opens a card drawn as your sign, a saved name goes up on both faces of the sign at once with "Welcome to ..." and +$50, a name Roblox's filter refuses is turned away, and the name survives a rejoin. Still a 10-second moment that happens once: it makes the cinema feel like yours but won't bring a player back, and the star toast other players see and a phone keyboard aren't tried yet |
| Expected score | 5/10: A name on the sign makes the cinema yours and everyone in the server sees it, but it's a 10-second moment that happens once: it helps keep a player, it won't bring one |

Pictures (kept out of the repo: the plot sign's default text holds the
player's display name): `/mnt/project-files/cinema-names/screens/`,
`names-01` to `names-07`, and all seven on one sheet, `names-sheet-pr59.jpg`.
None shows a display name.

## How it ran

- **Code.** Studio held main `e00ffe1` byte-exact (107 scripts). The kit
  copied 19 scripts, each written from its checked base and checked by
  length and checksum: 112 scripts, equal to `fb8f2f3`. Then
  `PlayerData`'s store line pointed at `PlayerData_names1` (never
  committed). The fix was copied in between Plays 1 and 2 (2 scripts),
  equal to `f272629`.
- **A probe on the client** after each Play read the player's attributes,
  both faces of the sign, the chip, the card and the Settings row, and
  logged each answer from the server. It printed the default name as
  `<default>` and never logged anything typed. Buttons (the chip, SAVE
  NAME, X, RENAME) were pressed with real clicks; dev commands were typed
  in chat with the card closed.
- **Play 1:** a brand-new save, steps 1 to 6. **Play 2:** the same store
  again (step 7), with the fix; phone size (step 9) and `/resetdata`
  (step 10). **Play 3:** an old save (step 8), and requests a cheat could
  send.

| # | Step | Pass when | Result |
| --- | --- | --- | --- |
| 1 | New save: the guide, then the chip | The chip hides during the guide, then shows "NEXT GOAL 1/25 · Name your cinema · +$50 · Tap to pick a name"; both sign faces show the default | Pass: the player starts unnamed with goal "name" first; both faces show the default; after the guide (skipped with its button) the chip reads exactly that (picture 1) |
| 2 | Tap the chip: the card | Opens; every label readable (no 8 px text); looks right | Pass after the fix. The first open showed finding 1 (the default name cut off and red). At PC size the name in the box is 49 to 101 px tall, the hint and the count 20 px, SAVE NAME's label 30 px, the title 31 px (picture 2) |
| 3 | The typing rules | The line under the box says what's wrong as you type | Pass: "ab" too short (SAVE NAME grey); "12345" asks for a letter; "Cine 12345" 4 numbers at most; "#1 Cinema" lists the characters; 30 letters stop at 24; "Café Ñandú", spaces and a curly ’ are fine; X clears the box and puts the cursor in it |
| 4 | Save "Popcorn Palace" | CHECKING..., the card closes, "Welcome to Popcorn Palace!", both faces change, +$50, goal 2 | Pass with a real click on SAVE NAME: all of it, cash 0 to 50, the chip "NEW GOAL! 2/25" (picture 3) |
| 5 | SETTINGS > CINEMA NAME | The name in gold; RENAME opens the card; the same name is refused politely; a new name within a minute says the seconds left | Pass: "Popcorn Palace" in gold, a 320 x 48 RENAME (picture 4); "That's its name now. Type a new one!"; a new name at 59.6 s said "wait 1 s". Renamed to "Moonlight Movies" after the minute; renaming straight after said "You can rename it again in 56 s." |
| 6 | `/namefilter` (a filter that refuses everything) | "Roblox's filter blocked that name. Try another!", the sign keeps its name | Pass (picture 5); `/namefilter` again turned it off |
| 7 | Rejoin on the same store | The saved name comes back; goal 2; nothing paid twice | Pass: the sign already said "Moonlight Movies" when the probe started (the name passed the join filter), named, goal 2, cash 50 |
| 8 | An old save (a copy of a v13 save) | Loads; the chip shows "NEXT GOAL 1/25" once; after naming it goes back to the save's own goal; the save turns v15 | Pass: `PlayerData_polish1`'s v13 save copied to `PlayerData_namesold1` ($3,311, 9 items, 0 goals done, lock cleared). The chip said "NEXT GOAL 1/25 · Name your cinema"; the card opened empty; "Retro Reel Cinema" saved, +$50, then the chip went to its goal 2 (12/16 seats). Read back after Stop: version 15, the name, goals done "name", no lock |
| 9 | Phone size (the card resized to 531 x 279) | The sign, the line and the button readable | Pass: body 469 x 191, the sign 441 x 82, the name 49 px, X 44 x 44, the hint and the count 20 px, SAVE NAME 220 x 44 (label 30 px), the title 25 px (picture 7) |
| 10 | `/resetdata` on the test store | The name gone, the default on the sign, goal 1 | Pass: default sign, unnamed, goal 1, cash 0. The chip opened an empty card; naming it again paid +$50 once and moved to goal 2. Read back after Stop: version 15, "Popcorn Palace", goals done "name" |
| 11 | Output | No errors | Pass: every Play's output held only the island and server start lines |
| 12 | Put main `e00ffe1` back | Byte-exact, `PlayerData_v1`, Edit mode | Pass: 107 scripts, the listing equal to main `e00ffe1`, `PlayerData_v1`, nothing in ServerStorage, Edit mode, the place not saved |
| 13 | A real phone's keyboard; 2 players (the other player's star toast names your cinema; the sign read from the plaza) | Andres's | |

## Finding 1: the card opened on a cut-off default name, in red

On a new save the box started with the sign's text, the default
"<display name>'s Cinema". A display name can be 20 characters long and can
hold characters a cinema name can't (an underscore), so the default can be
29 characters and break the rules. In the test it did: the box cut it at 24
("...'s Cinem") and the line under it was red with the characters message,
before the player had typed anything. A player who taps Save on that gets
refused; a player who doesn't read it thinks the game broke their name.

Follow-up: fixed in `f272629`. The box starts with the cinema's own name
while its sign shows it, else empty, with the grey placeholder "Your
cinema's name", 0/24 and a grey SAVE NAME (`CinemaName.startText`, 6 new
unit tests: an own name; not named; a long default; named but showing the
default; a name too long; one with extra spaces). Re-checked in Plays 2
and 3: RENAME opens with "Moonlight Movies"; the chip after `/resetdata`
and on the old save opens the empty card (picture 6).

## Requests a cheat could send (Play 3, fired by hand from the client)

| Request | Answer |
| --- | --- |
| A text where the request number should be | None (dropped) |
| A number where the name should be | None (dropped) |
| A 300-letter name (over 256 bytes) | "long" |
| `<b>Bold</b>` (rich text) | "chars" |
| A second request within 2 s | "slow" |
| A new name less than a minute after the last | "wait", 35 s |

## Problems and rough edges

- At PC size the card has about 80 px of empty board under SAVE NAME.
- After the filter refuses a name, SAVE NAME stays green: pressing it again
  sends the same name back to the filter (harmless: one request every 2 s).
- The count includes doubled spaces the server tidies away.
- A notice can show over the card ("Your line is full...", picture 5):
  PR 56 lets one toast show over a menu.
- On a save that hasn't sold a ticket, the guide comes back on rejoin
  (D-029's rule, not this PR), so the naming goal waits behind it again.
- Not tried: a saved name that the filter refuses on join. Studio doesn't
  filter, and `/namefilter` starts off on every Play, so the join check
  can't be made to refuse; the code path is reviewed and unit tested,
  not played.
- Not played with PR 58's starter cinema, which merged after the test. The
  naming card and the sign's text don't touch the layout; the combined
  build will show both.

## Score

**5/10**: Naming works end to end on a new and an old save: the first goal
opens a card drawn as your sign, a saved name goes up on both faces of the
sign at once with "Welcome to ..." and +$50, a name Roblox's filter refuses
is turned away, and the name survives a rejoin. Still a 10-second moment
that happens once: it makes the cinema feel like yours but won't bring a
player back, and the star toast other players see and a phone keyboard
aren't tried yet.

What would raise it: make the name keep paying off: sign styles to buy
(colours, a neon font), the name over the entrance or on a lobby screen,
and a list of the server's cinemas by name to visit ([Release]): about 6.
