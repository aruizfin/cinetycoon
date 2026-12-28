# PR #114: Staff have names and faces, and a tap on one opens their training card

| | |
| --- | --- |
| PR | [#114](https://github.com/aruizfin/cinetycoon/pull/114) |
| Follows | Andres's beta playtest, 2026-12-27: "there's not like a menu to see her name or to upgrade her, or I don't find her" |
| Tag | [MVP] |
| Decision | D-101, step 1 (PROPOSED until he merges it). It changes D-041 |
| Save | No change |
| Code tested | Commit `916f845` (its scripts = `c7b8150`): main `d91a688` + this PR's 18 scripts (6 new), 169 scripts, listing `1592148297`. S14: `311c203` on main `90aba79`, 204 scripts, listing `2217669202` |
| Tested | Offline 2026-12-27: unit tests, the whole game (server and client) outside Studio, and its own menus and name tags drawn on six screen sizes. Studio 2026-12-27, 09:35 to 11:10 UTC and the final version again 15:17 to 15:29 UTC, on Andres's laptop: a PC window of 1530 x 596 and a simulated iPhone 7 (666 x 374), on test stores only. The counters' key (S14) on both of them on 2026-12-28, 01:39 to 01:50 UTC |
| Result | Offline **PASS**: 9 of 9, and once more together with PR #116. Studio **PASS**: 14 of 14, after 16 fixes found there and one found after them (the counter's key lay over the name; S14). Not tried on a real phone |
| Score | **7/10**: you can see who works for you and how fast they are, and one tap on them trains them, on a phone too: a player who has just hired a Cashier finds Mark and his TRAIN button without looking for a menu; held back by one person for each job. At its test they were slow and dear too; PR #116's prices and speeds came in with main since |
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
| 2 | What they say: the job before you hire them, the line when they keep up, "Train me!" when the wait is over 25 s (75 s of dirty seats), never "Train me!" at level 10, short enough for a phone | PASS | `tests/StaffTalk.spec.luau`, 27 tests |
| 3 | The name's sizes, near and far; when the green arrow shows; they ask for 6 s and then are quiet for 19 | PASS | `tests/StaffTag.spec.luau`, 31 tests |
| 4 | Each new part in the running game: the hello, its arrow, a tap, a click, TRAIN close to them and gone when you leave, the key, a long line, level 10, build mode, the work bar | PASS | 20 of 20 on a phone, 20 of 20 on a PC, no errors. It found two faults, both fixed: the key stayed on the name after you walked away, and "3 in line" showed in red while they were about to stop talking |
| 5 | The real menus and name tags on 667 x 375, 735 x 390, 932 x 430, 1024 x 768, 1280 x 720 and 1530 x 607 | PASS | Drawn from the game's own code. Everybody fits without scrolling. It found four faults, all fixed: letters of 8 px on the name tags, the job's badge over an eye, numbers on two lines, and rows of 52 px on a big phone |
| 6 | A new player follows all 51 goals, on a phone and with a mouse | PASS | No errors and no warnings; every goal paid once |
| 7 | Buttons pressed at random, 41 game minutes in three cinemas, and 20 more on the final code (a phone and a PC) | PASS | No errors |
| 8 | Nothing left in memory: 25 minutes in a full cinema | PASS | Open connections and waiting threads level off, as on main |
| 9 | Everything else | PASS | 2,390 tests; StyLua, Selene and both type checks clean |

## Together with PR #116 (2026-12-27, 22:10 to 22:30 UTC)

PR #116 (round prices, faster staff, a calm first half hour) merged first. Main
with it is in this branch now. The code of the two never touched the same lines;
one test needed both changes ("FOR HIRE" with the new numbers).

| Check, outside Studio | Result |
| --- | --- |
| Unit tests | All pass: 2,761 (with PRs #112, #118 and #119 in main too) |
| StyLua, Selene, both type checks | Clean |
| Each new part of the staff (check 4 above) | 20 of 20 on a phone, 20 of 20 on a PC |
| A new player follows all 57 goals, on a phone and with a mouse, and comes back 12 times | No errors and no warnings; every goal paid once |
| Buttons pressed at random, 10 game minutes in a cinema with four screens and one with three | 571 presses, no errors |

Studio saw all of these together on 2026-12-28 (S14), and before that with PR
#117's new look and step 2 on top (19:43 to 20:28 UTC on 2026-12-27): 14 of 14
steps passed on a PC and on the simulated iPhone 7.

## Found after the Studio turns (2026-12-27, 22:30 to 23:00 UTC)

When the NEXT GOAL box sends a name under the chin, it hangs right in front of
the counter. Roblox puts the counter's own key ("E Sell ticket") there too, in
front of everything. S3 below was played before names could hang under the
chin, and nobody looked at both together after that.

The fix: the key moves down until the name, and what they say under it, is
free. It moves once and then holds still, so it doesn't run away from a thumb.

Measured in the real code outside Studio: the player at the booth and at the
snack bar, in 270 spots each, all round the counter and looking down 12 to 30
degrees. How often the key covered more than an eighth of the name:

| Screen | Before | Now |
| --- | --- | --- |
| iPhone 7 (667 x 375) and iPhone 14 (844 x 390) | 270 of 270 | 0 |
| Andres's laptop, Studio's window (1530 x 596) | 227 of 270 | 0 |
| PC, 1280 x 720 | 36 of 270 | 0 |
| iPad (1024 x 768) | 21 of 270 | 0 |
| Andres's laptop, the whole screen (1536 x 864) | 0 | 0 |

Looked at in Studio on 2026-12-28, with Roblox's own key: 0 of 72 looks on the
laptop and 0 of 72 on the iPhone 7 (S14 below).

## Studio steps

On test stores (`PlayerData_staff101a` to `staff101h`; `staff101b` is a copy
of a finished cinema with four screens). Never on `PlayerData_v1` nor on
`PlayerData_playtest3`, Andres's own cinema. The place was never saved, and
Studio was handed back on main `d91a688`. S14 ran on a new copy of `staff101b`
(`PlayerData_staff114a`), and Studio was handed back on main `90aba79`.

| # | Step | Result |
| --- | --- | --- |
| S1 | The build is main + this PR | PASS by its fingerprints, at each of the ten versions |
| S2 | New player, PC: hire a Cashier in the STAFF menu, close it | PASS. "Mark" cheers in his portrait, waves at the counter and says "Hi, I'm Mark! Click me!" under a gold arrow, in view from where you stand |
| S3 | Walk up to them | PASS. TRAIN with F on it showed in 10 of 10 looks beside the counter, and "E Sell ticket" works beside it |
| S4 | F; clicks on the body, the name and the pin | PASS. All open their card, with a gold ring round it. On the body 11 of 12 clicks in a new cinema; in a full one 9 of 12, the others on a guest walking past (fixed, see below) |
| S5 | Look at all three from close by | PASS. Hats, gloves, apron and broom sit right. Over 45 seconds they smiled in 142 (Cashier), 160 (Snack Worker) and 180 (Cleaner) of 180 looks; the rest is Roblox's own pointing |
| S6 | Train one | PASS. $1,088 paid, "Lv 2" over their head at once, "Thanks! I'm faster now!", a cheer |
| S7 | More work than they can do | PASS. "12 in line! Train me!", "6 orders! Train me!", "6 dirty! Train me!", each for 6 seconds, then again after 25, with a worried face. When dirty seats stop the booth the Cashier says "Dirty seats!" and the Cleaner asks |
| S8 | A film on, the Cleaner in front of the picture | PASS. From the lobby their name is a round broom over the film (84 of 89 looks), and a click on it opens their card. Beside them the whole name is back. In the dark room nothing covers the film |
| S9 | iPhone 7, a brand-new player: hire, hello, card, train, all by tap | PASS. All three rows fit without scrolling, letters are 11 to 15 px. The hello reads "Hi, I'm Mark! Tap me!", and the tap on it, on the body and on TRAIN beside him each open his card |
| S10 | Build mode, and out again | PASS. The names go, a click means the booth and not the Cashier, and both come back |
| S11 | Another player's worker | PASS. A lilac ring, no TRAIN, no arrow, nothing opens |
| S12 | A full cinema: four screens, everybody at level 10 | PASS. 60 frames a second, none slower than 50 ms, no errors in the Output. The Staff menu opened and closed 40 times leaves nothing in memory |
| S13 | The final version once more: the full cinema on a PC, then a brand-new player on a PC and on the iPhone 7 | PASS. In the full cinema 20 of 20 clicks opened the Staff menu, 3 of them with a guest standing right in front of the Cashier, and the gold outline stays while one walks by. Both new players hired Mark, found him by his hello, opened his card with a click or a tap, and trained him; F at the counter works; no errors in the Output |
| S14 | The counter's own key and the name together, with PRs #116, #112, #118 and #119 in the game (2026-12-28) | PASS. An old finished cinema opens with the new code. On the PC the key covers the name, TRAIN or what they say in 0 of 72 looks round both counters; E sells a ticket and serves a snack, F opens that person's card, and while the Cashier spoke the key held still. On the iPhone 7 the name hangs under the chin in all 72 looks and is covered in 0; a tap on the key sells, a tap on the name and one on TRAIN open the card; when the Cashier spoke, the key moved down once. No errors in the Output, on the player's side or the server's |

## What Studio found, and what we did

Each of these is fixed and looked at again in Studio.

| Found | Fix |
| --- | --- |
| Two in three clicks on a body got lost: an arm or the broom moved under the mouse | One clear box round the whole body takes the click |
| Faces were bored: a face set by the server never reaches a player, and Roblox's wave leaves the mouth flat | Each player's own game sets the face, again and again |
| A cap and a paper hat cut into the hair; gloves and shoes had no colour of their own (Roblox paints a whole arm in one colour) | Hats fitted to the hair; gloves, cuffs and shoes are parts |
| From the lobby the Cleaner's name never showed, because the film is always behind them | It folds to a round pin with their icon |
| When dirty seats stop the booth, the Cashier said "Train me!", which would change nothing | They say "Dirty seats!", and the Cleaner asks |
| Everybody asked for training at once | One at a time, every 25 seconds |
| A gold outline stayed on a worker behind an open menu | We check the mouse ourselves |
| iPhone 7: the NEXT GOAL box covers a third of the view, right over the Cashier's name, hello and TRAIN | The name hangs under their chin while the box is in the way: readable from 16 of 18 spots |
| Full cinema: the names at the booths were pins nearly everywhere, over films that a wall hides | Only a film you can see folds a name: 34 of 36 looks show the whole name, it was 19 |
| Full cinema: 3 of 12 clicks on the Cashier landed on a guest walking past | Clicks go through guests, not through walls: 20 of 20 opened the menu when we tried again (S13) |

## Problems and rough edges

- **When the Cleaner stands right in front of the Cashier**, a click beside
  the Cleaner's head can light up the Cleaner's card: the clear box that takes
  the clicks is a little wider than the body (1 of the 20 clicks in S13). The
  menu shows all three anyway. Step 2 fixes it, where two people stand side by
  side.
- **They were slow and dear at this test.** This PR changes no number. PR #116
  did (D-100): a new Cashier costs $300 instead of $750 and sells 15 tickets a
  minute instead of 10.
- **One person for each job.** Several is step 2.
- **TRAIN sits in the name, not in Roblox's own prompt** as the first
  picture of the plan showed: the counter's "E Sell ticket" would have lain
  on top of it.
- From the spawn, the Cleaner's pin can cover two or three letters of the
  film's title card.
- From some angles the goal box lies over the Cashier's hello on a PC too. It
  then shows at their chest, without the gold arrow.
- On a phone the last word of a hello can touch the edge of the screen, and
  from farther than 25 studs, looking down, the goal box still covers a name.
- Guests keep Roblox's stern face next to our smiling staff. Idea [Release]:
  let them smile too.
- Each player gets their own three, so one player's Cashier is Penny and
  another one's is Buck. Nobody can choose yet: idea [Release].
- One pair of eyes: do people see that the green arrow means "you can train
  them"? For Andres's playtest.
