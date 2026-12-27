# PR #114: Staff have names and faces, and a tap on one opens their training card

| | |
| --- | --- |
| PR | [#114](https://github.com/aruizfin/cinetycoon/pull/114) |
| Follows | Andres's beta playtest, 2026-12-27: "there's not like a menu to see her name or to upgrade her, or I don't find her" |
| Tag | [MVP] |
| Decision | D-101, step 1 (PROPOSED until he merges it). It changes D-041 |
| Save | No change |
| Code tested | Main `d91a688` + this PR's 15 scripts, 169 scripts, listing `1147600183` |
| Tested | Offline 2026-12-27: unit tests, the whole game (server and client) outside Studio, and its own menus and name tags drawn on six screen sizes. Studio: waits for its turn |
| Result | Offline **PASS**: 9 of 9. Studio: not yet |
| Score | Comes with the Studio test |
| Expected score (before the test) | 7/10: you can see who works for you, how fast they are and how to train them without looking for a menu; but there is still one person for each job, and they are as slow and as dear as before until "Slow down the early game" merges |

## What was wrong

He hired a Cashier, watched her work slowly, and looked for a way to train
her. The STAFF menu had it. Nothing told him so:

- the worker had no name, only "CASHIER Lv 1" in small letters;
- a click or a tap on her did nothing;
- after hiring, nothing pointed at the STAFF button;
- the menu showed three icons, so it did not look like a menu about her.

## What changed

| | Before | Now |
| --- | --- | --- |
| Who they are | A random guest in one plain colour, another one at every visit | One of 24 people with a name, a skin and a hair of their own. Yours are always the same three |
| What they wear | A coloured shirt | An usher's jacket and cap; an apron and a paper hat; dungarees, gloves and a broom |
| Over their head | "CASHIER Lv 1" | "Penny Lv 1"; a green arrow when you can afford to train them; "7 in line! Train me!" now and then when they can't keep up; a bar that fills once per job |
| You walk up to them | Nothing | A TRAIN button grows out of the name (F on a keyboard, Y on a gamepad) |
| You tap or click them | Nothing | The STAFF menu opens at their card |
| You have just hired them | "Cashier hired!" | "Hi, I'm Penny! Tap me!" under a gold arrow. Out of sight, the arrow points at STAFF |
| The STAFF menu | An icon, "Booth: 7 waiting" | Their portrait, moving; their name and job; what they say |
| The STAFF menu on a phone | One card and a half, then scroll | All three |

`docs/36-STAFF.md` has the whole design and where each part lives.

## Checked offline

| # | Check | Result | Evidence |
| --- | --- | --- | --- |
| 1 | The same three people at every visit, other ones for other players, no two alike in one team, every hair on the approved list | PASS | `tests/StaffTeam.spec.luau`, 10 tests |
| 2 | What they say: the job before you hire them, the line when they keep up, "Train me!" when the wait is over 25 s (75 s of dirty seats), never "Train me!" at level 10, short enough for a phone | PASS | `tests/StaffTalk.spec.luau`, 14 tests |
| 3 | The name's sizes, near and far; when the green arrow shows; they ask for 6 s and then are quiet for 19 | PASS | `tests/StaffTag.spec.luau`, 20 tests |
| 4 | Each new part in the running game: the hello, its arrow, a tap, a click, TRAIN close to them and gone when you leave, the key, a long line, level 10, build mode, the work bar | PASS | 17 of 17 on a phone, 17 of 17 on a PC, no errors. It found two faults, both fixed: the key stayed on the name after you walked away, and "3 in line" showed in red while they were about to stop talking |
| 5 | The real menus and name tags on 667 x 375, 735 x 390, 932 x 430, 1024 x 768, 1280 x 720 and 1530 x 607 | PASS | Drawn from the game's own code. Everybody fits without scrolling. It found four faults, all fixed: letters of 8 px on the name tags, the job's badge over an eye, numbers on two lines, and rows of 52 px on a big phone |
| 6 | A new player follows all 51 goals, on a phone and with a mouse | PASS | No errors and no warnings; every goal paid once |
| 7 | Buttons pressed at random, 41 game minutes in three cinemas | PASS | No errors |
| 8 | Nothing left in memory: 25 minutes in a full cinema | PASS | Open connections and waiting threads level off, as on main |
| 9 | Everything else | PASS | 2,359 tests; StyLua, Selene and both type checks clean |

## Studio steps

About 25 minutes, on test stores. Never on `PlayerData_v1` nor on
`PlayerData_playtest3` (Andres's own cinema). Never save the place.

| # | Step | Expected | Result |
| --- | --- | --- | --- |
| S1 | Copy and listing | The build is main + this PR, by its fingerprints | |
| S2 | New player, PC: hire a Cashier in the STAFF menu, close it | "Bill is your new Cashier! Click Bill to train.", the hire bell, a cheer in the portrait; then the hello under the gold arrow | |
| S3 | Walk up to them | TRAIN with F on it; the counter's "E Sell ticket" still shows and works beside it | |
| S4 | Press F; then a click on their body from 30 studs away | Both open their card, with a gold ring round it. A gold outline under the mouse | |
| S5 | Look at all three from close by | Hats sit on the hair, no part floats or sinks in; the Cleaner holds the broom up, walks with it and sweeps at a seat | |
| S6 | Train one twice | The level goes up over their head at once; "Thanks! I'm faster now!"; the bar fills faster | |
| S7 | A full line at level 1 | "7 in line! Train me!" in red for 6 s, then quiet | |
| S8 | A film on, the Cleaner in front of the picture | Their name is off the picture, and back beside it | |
| S9 | iPhone 7 (667 x 375): the names, a tap on a name, a tap on a body, the STAFF menu | Readable; both taps open the card; all three rows in view | |
| S10 | Build mode, and out again | The names go, and come back | |
| S11 | Another player's worker | A lilac ring, no TRAIN, no arrow, nothing opens | |
| S12 | Output and speed in a full cinema | No warnings or errors; the same frames a second as main | |

## Problems and rough edges

- **They are still slow and still dear.** This PR changes no number. The
  prices and speeds agreed with D-100 are in `docs/36-STAFF.md`.
- **One person for each job.** Several is step 2.
- **TRAIN sits in the name, not in Roblox's own prompt** as the first
  picture of the plan showed: the counter's "E Sell ticket" would have lain
  on top of it.
- Each player gets their own three, so one player's Cashier is Penny and
  another one's is Buck. Nobody can choose yet: idea [Release].
- One pair of eyes: do people see that the green arrow means "you can train
  them"? For Andres's playtest.
