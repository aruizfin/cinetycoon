# Guests from the street, walk speed and scale

**DECIDED (D-042), 2026-12-07.** From Andres's playtest. Walking faster
and guests arriving from the street are his asks (the numbers and the paths
are Claude's, to tune in playtests), in code on this branch. For the scale
he picked "Avatars 5 to 6 studs tall" on the decision card (section 5): a
Studio setting, no code.

> "change the speed of the player maybe more faster"
>
> "i dont know if is because my character is tall but it feels small the
> cinema you have built"
>
> "clients are appearing from my plot they should appear like in front of
> the cinema through the street maybe i dont know how to make it more
> naturally but clearly not from where they are currently spawning which
> make not sense" (Andres, 2026-12-07)

## 1. What Andres saw, and what changes

| He saw | Why | Change | Tag |
| --- | --- | --- | --- |
| Walking feels slow | Every character walked at Roblox's default 16 studs a second: 8 s across the 128-stud plot, 12 s across a lot | Everyone walks at **24** (`Config.PLAYER_WALK_SPEED`): the plot in 5.3 s | [MVP], in code |
| Guests appear inside his cinema | The guest entrance marker stood in the middle of the start tiles, 44 studs in from the street, and guests appeared on it | Guests **fade in on the street**, walk to the cinema's door and in; leaving, they walk out and **away down the street** and fade out | [MVP], in code |
| The cinema feels small | Seats, doors and walls are sized for a 5-stud avatar like the guests; many avatars are 6 to 7 studs or more | Every avatar is scaled into **5 to 6 studs** (`Config.AVATAR_HEIGHT_MIN`/`MAX`, applied by the server on spawn); no build sizes change | [MVP], in code |

## 2. Guests from the street

```text
        plaza sidewalk      (-3,-43) appear . . . . . . . (3,-43) gone
  ------------------------------|-zebra-|-------------------------------
        ring road (28 wide)     |       |
  ------------------------------|-------|-------------------------------
  (-74,-2.5) appear -> (-30,-2.5)       (30,-2.5) -> (74,-2.5) gone
        lot sidewalk     |  entrance       exit  |
  ======================[17,0]=============[47,0]======== plot front edge
                         the cinema (start tiles)
```

Numbers are studs in the lot's own frame (x along the street, z = 0 at the
plot's front edge, the street at z < 0); `[17,0]` and `[47,0]` are build
grid cells.

| Rule | Detail |
| --- | --- |
| Two ways in | Along the sidewalk from the left (they appear 44 studs left of the door), or over the zebra crossing from the plaza (they appear on the plaza sidewalk). Each guest picks one at random |
| They fade in | Over 0.6 s, on each player's screen (`GuestFadeController`, looks only). A guest who streams in later just shows |
| Straight lines outside | Nothing the player builds stands on the street, so street walks are straight legs; at the door, grid pathfinding takes over as before (around what is built, through doorways) |
| The door | Since D-049 ([docs/22-BUILDING-PASS.md](22-BUILDING-PASS.md)): guests step on at the front-edge square with the shortest walk to the ticket line, in front of the way into the cinema the player built, and off at the one with the shortest walk from the seats; the ways in and out are aimed there. `GuestEntrance` (grid cell 17, 0) and `GuestExit` (cell 47, 0) are the fallback when nothing can be walked to, and no longer kept clear. (Before: guests always used those two squares, and the cells round each stayed clear, so the front wall of a cinema always had its two doors.) |
| No ticket before they are in | The booth can't sell to a guest until `Config.GUEST_WALK_IN_SECONDS` (6 s, about the walk) after they arrive, plus however much longer the ways aimed at the door are (D-049); the counter bubble counts only guests who are in. The cashier waits the same way |
| Leaving | Out of the exit, then right along the sidewalk or back over the crossing to the plaza, and they fade out at the end |
| Turned away on the street | A guest who has to leave while still walking in turns round and walks back the way they came. Since D-070 that is rare: a shorter line no longer sends away guests still on their way, and one who finds every place taken is at the booth by then and walks out ("Guests on their way in don't fill the line" below) |
| The 20-guest limit | At the limit of drawn guests per plot (phones), the guest who set off down the street first fades out early, so a guest who has just come shows. A guest who can't be drawn before their walk in is over stays unseen for that visit instead of stepping in at the door (see "Busy cinemas" below) |
| Legendary arrivals | The Pellicano walks in from the street like everyone; its honk stays at full volume 60 studs out (it appears 55 to 60 studs from the counters). Since D-103 a star sets off only once its owner is out of build mode, 2 minutes later at most, also to a full line (`GuestQueue.walkIn`, [creatures/STAR-GUESTS.md](creatures/STAR-GUESTS.md) section 7). It doesn't take a place in the line yet: it stops on a red carpet in the street first, 45 s at most, for its photo ([38-STAR-PHOTOS.md](38-STAR-PHOTOS.md)), then walks to the door like everyone |
| A plot with no street | A plot built by hand without the street markers works as before: guests appear at the entrance and vanish at the exit, with the fades |

### Numbers (first guesses, tune after a playtest)

| | Value | Why |
| --- | --- | --- |
| Player walk speed | 24 studs/s | 1.5 times Roblox's default: the plot in 5.3 s, a lot in 8 s. Build mode still stops your character and gives the speed back after |
| Guest walk speed | 10 studs/s (unchanged) | Guests stroll; the player hurries |
| Where they walk on the lot sidewalk | 2.5 studs out from the plot edge | The middle of the walkable part of the 10-stud sidewalk, clear of the sign pylon (x -82) and the corner lamps (x -90 and 90) |
| Sidewalk run | 44 studs | Far enough that they appear outside the plot and in view, near enough to walk it in under 5 s |
| Crossing | 3 studs left of the middle in, 3 right out | Inside the 12-stud zebra crossing; ins and outs don't walk into each other |
| Walk in | 4.75 s along the sidewalk, 6.6 s over the crossing | At 10 studs/s, counting the last step through the door |
| `GUEST_WALK_IN_SECONDS` | 6 | Between the two walks: a guest is at the booth about when the booth can sell to them |
| Fade | 0.6 s | Long enough to read as arriving, short enough not to slow the walk |
| A guest stuck leaving is removed after | 45 s (was 20) | The walk out is longer now: seat, stairs, exit, then the street |

All of this is pure maths in `Logic/IslandLayout.guestWalks`, unit tested:
every point is on a sidewalk, crossings stay on the zebra, nothing passes
through the sign or the lamps, guests appear and vanish at least 40 studs
from the doors, and the walk-in time fits `GUEST_WALK_IN_SECONDS`.

### Busy cinemas: who you see

A busy cinema holds more guests than the 20 a plot draws: a big one can
have a full line of 12, dozens in their seats and more walking. The PR 40
test showed what the first rule did then: a guest held back by the limit
was drawn as soon as a place opened, by which time they counted as inside,
so they faded in on the sidewalk right at the door. That was 66 of 84
arrivals in a busy `/showcase`. Now every guest you see walks in from the
street (`Logic/GuestDrawing`, unit tested):

| Rule | Detail |
| --- | --- |
| Drawn as they arrive | A guest is drawn at the start of a way in, as they arrive. At the limit, someone fades out to make room and the newcomer shows a moment later, still at the start of the way: first the guest who set off home first, on the street |
| Lines before rooms | With nobody on the way home, the guest who sat down first makes room once they have sat for 20 seconds (`GuestDrawing.SEAT_MIN_SECONDS`, never a star): since D-055 they stay in their seat as a seated figure ("Full rooms" below), so the room looks the same and their place goes to the lines. If nobody has sat that long, and more guests are at their seats (walking there or waiting by them) than stand in the lines, the one who has waited longest by their seat fades out (after 2 seconds there, `GuestDrawing.WAIT_MIN_SECONDS`, as the seat may be theirs at once). Nobody fades on the way to their seat. Before D-055 a sitter faded out too, and only while the seats held more guests than the lines; turning into a figure costs the room nothing, so that condition is kept only for the guests waiting by a seat. A busy cinema's lines are where it shows it is busy: without this rule the PR #44 Studio test showed 1.3 people in a full ticket line of 10, and with a top Cashier 64% of tickets flew to nobody. It evens out: the rooms give way until the lines hold as many guests as the seats. The 20 seconds came from the re-tests: with a top Cashier selling a ticket every 1.2 s, each guest faded about 2 s after sitting down and the rooms showed 2 guests; counted from setting off for the seat, the walk there and the wait by it used most of the 20 s, so guests still faded about 7 s after sitting down and the rooms showed 3.7. Counted from sitting down, and with the guests waiting in the aisle going first, a guest who sits keeps their seat. At a level-3 Cashier's pace it holds few back: guests there had sat about 24 s by the time they faded |
| Missed it: unseen | A guest still not drawn when their walk in is over stays unseen for that whole visit: they queue, buy, watch and leave like everyone else, you just don't see them. Nobody fades in at the door or inside the cinema |
| Stars always show | A guest whose tier announces (the Legendary and the Mythic) is drawn as it arrives even at the limit, up to 2 past it, and someone on the way home fades out if anyone is |
| Lines close up | The guests you see in a line stand from its front with no gaps where unseen guests are |
| Lines keep moving | When an unseen guest buys a ticket, the first person you see in the ticket line who looks the same (the same tier) walks off as the buyer (the ticket flies to them), and the unseen guest stays in the line in their place. At the snack bar, only someone waiting for the same order stands in, so nobody walks off with food their bubble didn't ask for. Every sale you see moves the line, like a real one |
| Dev commands | A guest `/guests`, `/rare`, `/epic` or `/legendary` adds is already in, so they still step in at the door when there is room |

What it costs: in a busy cinema some guests are never seen in the lines
or on the street, and a guest waiting by their seat can fade out to make
room. The snack line you see can still wait for a sale when nobody in it
ordered the same as the unseen buyer. Money and timing don't change: this
is looks only (`GuestNpcs`); a stand-in only changes which person on
screen plays which guest. In the seats, every guest shows: see "Full
rooms".

### Full rooms: every sold seat shows someone [MVP]

**PROPOSED (D-055), 2026-12-23.** From Claude's new-player playtest
(finding 2): a sold-out second screen played its film to empty seats,
because a plot draws 20 guests and the first screen's audience had them
all. A drawn guest is a full Roblox avatar (about 5,000 triangles, 186
instances, 15 animated joints: docs/15), too heavy to draw 96 of on a
phone. A guest sitting through a film doesn't move, so it doesn't need
one (`Logic/Audience`, unit tested; `Systems/SeatedFigures` builds it):

| Rule | Detail |
| --- | --- |
| A figure in every sold seat | A guest sitting on a seat with no person drawn (the limit held them back, or they made room) shows as a seated figure: 9 plain parts (head, torso, upper arms, forearms, thighs, shins, feet) in their skin and clothes colours, with a round head (a cylinder lying ear to ear, so its face stands upright on its front) and Roblox's classic smile, plus a shell of their hair over the top, back and sides of the head (D-062), sitting as a person sits: leaning back a little, forearms reaching forward, hands beside the thighs, shins slanting forward (the pose measured on 16 sitting guests in the PR 57 Studio test, every joint within 0.05 studs). The server builds it, anchored and still: no Humanoid, no joints, no animation, nothing to collide with |
| Same guest, same look | A guest's outfit, colours and size come from their id (`Audience.lookFor`), for their person and their figure alike, so a figure looks like the guest it stands for (outfits: D-062, [docs/28-GUEST-OUTFITS.md](28-GUEST-OUTFITS.md)). A figure holds the snacks its guest bought (popcorn in the right hand, a second item in the left) |
| Sitting down unseen | A guest the limit held back fades in on their seat as they sit down, with the usual guest fade (`GuestFadeController`) |
| Making room | A drawn guest who has sat 20 s makes room by turning into their figure at once: same seat, same colours, the snacks they held, no fade. Their place goes to the lines and the street. Their person stays 2 s more, and each screen hides it in the frame the figure arrives there (`GuestFadeController`): a new model can reach a screen frames after a removal does (PR 57 Studio test: up to 0.9 s, on 1 swap in 3), so removing the person at once left the seat empty that long |
| End of the film | When the film ends, its figures fade out on their seats as the trash appears; the guests drawn as people stand up and walk out as before |
| Seats that move | A figure follows its seat when the player moves it; a seat that goes takes its figure with it (fading) |
| Hidden with the guests | Figures live in the plot's Guests folder with the guest tag, so build mode's floor view hides the ones above the floor you look at, and Settings "Other cinemas: Hide" hides other players' |
| Stars stay stars | A Legendary or a Mythic is never a figure: it is drawn as it arrives (rule "Stars always show"), and on the rare day even it can't be, its seat stays empty rather than show a plain figure |
| Rares and Epics stay themselves (D-094) | A Rare or an Epic is its own figure: the same creature in the same seat, with what it bought, still posed by each client but without its Humanoid, so it leaves the count of 20 as any figure does. One the limit held back all visit still shows on its seat. It is no star: in the lines and on the street it makes room like anyone |

What it costs (PR 57 Studio test): a figure is 9 parts and a face (plus 2
to 4 parts for each snack), against an avatar's 186 instances and 15
animated joints, and it never moves, so it sends nothing over the network
after it appears. A phone draws a figure in about 230 triangles (about 450
with its snacks) against a drawn guest's 5,100. Its head is a cylinder mesh
(108 triangles): Roblox's classic head mesh (1,692) looked closer to a
guest's but would have put a full cinema over budget. A 4-screen cinema has
96 seats: with every seat taken, about 76 figures and the 20 people come to
about 170k triangles in view with the building, under the budget of 200k
for one full cinema (docs/15). In a busy showcase our scripts took 0.15 ms
a frame on the client and 0.10 ms on the server. The server builds at most
one figure per ticket sold.

Limits, to look at after a playtest:

- A figure is plainer than a person: square hands, a flat-topped head, its
  hair a shell. From the tycoon camera it reads as a guest; close up you can
  tell. Since D-062 it wears its guest's outfit as colours (the shirt's,
  the trousers' and the shoes', skin for short sleeves and shorts) and a
  shell of their hair, but not a shirt's print, and it smiles the classic
  smile where its person wears the default head's face
  ([docs/28-GUEST-OUTFITS.md](28-GUEST-OUTFITS.md) section 5).
- At the end of a big film, the figures fade while the people walk out.
  [Release]: the figures nearest the exit could stand up as people when
  places free up.
- A Rare or an Epic in a seat costs more than a figure (2,200 to 2,900
  triangles against 450): a full 96-seat cinema has about 5 Rares and
  2 Epics, some 17,000 triangles in all (D-094).

### A full line: guests walk away [MVP]

The ticket line holds up to 12 guests, fewer in a cramped lobby (D-027).
While it is full, no guest joins it: that was already the rule, but the
guests who would have come just never existed, so a player had no way to
see they were losing them. Now they still come, at the same pace, and walk
away, and the player sees it (`GuestQueue` counts them as `turnedAway`;
`Logic/TurnedAway` picks the notice; both unit tested):

| Rule | Detail |
| --- | --- |
| Counted, not served | A guest who comes while the line is full is counted and gone: no rarity is rolled for them, they join nothing and pay nothing. Money, arrivals and the Legendary luck don't change |
| A slow seller | A Cashier a little slower than the guests keeps the line full only a few seconds after each sale. Those short spells add up: one guest walks away for each arrival interval the line spends full, as with a line nobody sells from (found in the PR #44 Studio test) |
| Seen on the street | One of them at a time walks up a way in to the sidewalk by the door, frowns (😠), stands a moment and walks back the way they came. Only while the plot has 3 drawn places to spare, so they never cost a guest who comes in a place, and nobody fades out for them |
| The owner is told | An amber notice, once 3 have walked away since the last one, at most every 2 minutes, saying what would keep them (below). Only the owner sees it, and not while the new-player guide runs: its card already says what to do (playtest 2026-12-09, finding 7). The same advice shows twice at most (the second at least 4 minutes after the first), then waits until the owner changes what it is about: hires or trains the Cashier or the Cleaner, changes the room in front of the booth, or names the cinema. After such a change no notice shows for a minute (playtest 2026-12-24, finding 2: it came about every 2 minutes all game, about 20 times), counted from the change itself, even if nobody has walked away yet (the server looks every half second). While build mode is open the notice waits, and the newest one shows when you press DONE if it is under 2 minutes old: nobody sells while you build, and you can't hire from there (round 3 playtest, 2026-12-25, finding 4: all 5 notices came in build mode, the first 36 s after naming) |
| Only with something to do | A full house with a full-length line, or a top-level Cashier or Cleaner who can't keep up, is a busy cinema, not a mistake: no notice, only the walkers |

| Why the line is full | The notice |
| --- | --- |
| No seats to sell | "Your line is full, so guests walk away. Build seats in front of a screen." |
| No room for a line at all | "Guests walk away: there's no room for a line in front of your ticket booth." |
| Every seat taken, some dirty, no Cleaner | "Dirty seats stop sales, so guests walk away. Clean seats, or hire a Cleaner." (each seat cleaned sits its guest down and sells another ticket, whatever room the line has) |
| Every seat taken, some dirty, Cleaner below level 10 | "Dirty seats stop sales, so guests walk away. Clean seats, or train your Cleaner." |
| Every seat taken and clean, lobby cramped | "Your line is full, so guests walk away. Leave more room in front of the booth." (a longer line holds more of the next film's audience) |
| Seats free, every place at the booth taken, no Cashier | "Your line is full, so guests walk away. Sell tickets, or hire a Cashier." |
| Seats free, every place at the booth taken, Cashier below level 10 | "Your line is full, so guests walk away. Train your Cashier to sell faster." |

| Seats free, every place at the booth taken, a Cashier, but more than half of the seats were dirty over the last whole show | The Cleaner's advice of the same level, as when every seat is taken ("Dirty seats stop sales, so guests walk away. Clean seats, or train your Cleaner."), never "train your Cashier": those seats are the hold-up (round 4 playtest, run 3: the Cashier's advice beside the booth's DIRTY SEATS sign) |
| Before any line is full, with a Cleaner below level 10: the dirty seats would take them longer than a 75 s show to clean, or more than half of the seats were dirty over the last whole show and still are | "56 of your 72 seats are dirty! Train your Cleaner to keep up." Nobody has to walk away first. It counts as the "train your Cleaner" advice above: the two together show twice at most until something changes, 2 minutes from any other notice, never in the minute after a hire or a training. The second reason came with PR #103: from level 6 a Cleaner's pace on paper needs less than a show for any number of seats a cinema has dirty at once, but the walks between rooms slow them down |

The last row came from the round 4 playtest (run 2, 2026-12-25): with the
Cashier just trained to level 8, a level 3 Cleaner left 56 of 72 seats dirty,
and the notice came only once every seat had a ticket and the line was full
too. A Cleaner who keeps up never has that many: with N screens a film ends
every 1/N of a show and leaves 24 seats at most. Played through `Showtimes`
with modeled staff, that cinema's notice comes 94 s after the training instead
of 200 s, and none comes in cinemas whose Cleaner keeps up (1 to 4 full
screens).

Why: a full line is how a cinema shows it has outgrown its booth, and the
showtimes simulation (docs/07) already loses guests there in big cinemas,
because of how fast the counters work. Until now nothing showed it. The
notice names the button that fixes it (Sell ticket, Clean, HIRE, TRAIN), which
ties the street to the core loop: more guests come than you serve, so you
hire and train.

### Guests on their way in don't fill the line (D-070) [MVP]

The Studio test of PR 67 (D-068) found a 4-screen cinema (96 seats, so 76.8
guests a minute) taking in only about 51 a minute with level 10 staff
standing idle and about 2 guests at the booth. The line's 12 places were
counted with the guests still walking in from the street, and a drawn guest
can't buy until they could have walked to the booth (about 12 s on the
showcase), so the line read as full with most of it outside. At level 8 the
notice even said "Train your Cashier".

| Rule | Detail |
| --- | --- |
| The line is the booth | Only guests who have walked in take the line's places (`GuestQueue`; the counter bubble counts the same guests) |
| Guests on their way | A new guest sets off while the guests at the booth and on the way are fewer than the line's places plus the tickets the booth sells during one walk in: the places it frees while they walk. The pace is counted over the last two walks in (over one, it jumps with the bunches guests come in, and a small line let in 13 of 19 guests a minute); a walk in is as long as the guests' lately took, measured at each sale (it includes the walk GuestNpcs draws) |
| Nothing sold | A booth that sells nothing, or can't (SOLD OUT), lets guests on their way have only the line's places, as before D-070 |
| A street limit | At most `GUEST_STREET_MAX` (32) on their way at once: 4 full screens bring one every 0.78 s and a long way in takes up to about 25 s. Only a number in the economy: drawing stays capped at 20 a plot, so the frame rate doesn't change |
| Walked in to a full line | When selling stops while guests are on their way (SOLD OUT, or the player stops selling by hand), the ones who find every place taken walk out grumpy, like guests the player built out of the line, and count toward the notice. A star (Legendary, Mythic) never does: it had its banner and red carpet, so it joins the line even when full |
| No holding up | The booth sells to the first guest who is in, even if one ahead of them is still on the street |
| A shorter line | Building into the line sends away the guests at the booth past its new end; guests on their way keep coming and find it when they get there |
| The notice | "Train your Cashier" (or hire one) only while every place at the booth is taken: guests outside are no sign of a slow booth |

The real `GuestQueue` code, today's against D-070's, with a modeled Cashier
(numbers per minute; docs/ECONOMY.md section 5 has the whole table): 4 full
screens with a level 10 Cashier and a 12 s walk sell 76.8 tickets instead of
55.4; with 3 places in a cramped lobby 76.0 instead of 13.8; a level 5
Cashier sells its 30 either way. The first hour's income moves by 1% or less
(`lune run tools/showtimes-sim -- 60 walkin`), and tools/economy-sim never
modelled the line (it serves every guest the staff and hands can), so its
numbers don't change.

### A new cinema draws a small crowd (D-100) [MVP]

**DECIDED (D-100), 2026-12-27.** From Andres's playtest: "it's a lot of
people. I think that's good that there's a lot of movement in the game, but
you're starting, you shouldn't have this many people." The starter's 12 seats
brought 9.6 guests a minute from the first second, more than one person can
sell to, serve and clean up after. Now the crowd grows with the tickets the
save has sold (`Logic/Crowd`, numbers in `Balance.crowd`, unit tested; the
measures are in [37-EARLY-GAME.md](37-EARLY-GAME.md)):

| Rule | Detail |
| --- | --- |
| The seats fill up slowly | Half of the seats bring a guest at the first ticket, all of them from 250 tickets sold on: 4.8 guests a minute with 12 seats at first, one about every 12 seconds. Everything else about D-021 stays: more seats bring more guests from the first day |
| The first guest comes at once | 3 seconds after the cinema is drawn, whatever the pace: nobody starts by waiting |
| A short line that grows | 3 places at first, one more for every 10 tickets sold, up to the lobby's own room (12 by 90 tickets). Coming back from build mode you find 3 or 4 guests, not 12 |
| Nobody is turned away from a new cinema | While its line is shorter than its lobby could hold, nobody walks up and leaves, no notice asks for a Cashier the player can't have yet, and a guest already on the way in stays |
| Tickets first, snacks after | The first 3 guests only want a ticket. The next 2 order for sure, so the guide's snack step never waits on luck; from then on D-032's odds |
| They wait longer for a snack | 90 seconds at the first ticket, 30 from 250 tickets on, evenly in between (`Balance.crowd.patience`). The goals send a new player into build mode for a minute at a time while nobody else can serve: played in Studio, 11 guests left the snack bar with an angry face in two of those minutes |
| The third guest is a small creature | Always a Rare, the tarsier or the opossum (`Balance.crowd.hello`). It takes the place of a person, so the line is no longer, and it only wants a ticket like the two before it. Only the third guest of a new save: somebody who closed the game before it sold gets it next time |
| Then creatures one kind at a time | More Rares can come from 15 tickets, the first Legendary between 45 and 60 (D-039, it was 30 to 60), Epics from 80, a Mythic from 300. No second star by luck before its planned time (D-067) |

It counts tickets, not minutes: a player who takes their time gets a crowd
that waits for them. A save that sold more before D-100 keeps its full crowd,
so nothing changes for it.

## 3. The map and plot contract

The greybox (`Systems/Greybox`) puts two marker folders in each plot's
`Markers`, beside the entrance and the exit
([docs/04-BUILDING-A-PLOT.md](04-BUILDING-A-PLOT.md) section 2):

| Folder | Holds | Read by |
| --- | --- | --- |
| `StreetIn` | One folder per way in (`Way1`, `Way2`), each with marker parts named `1`, `2`, ... in walking order. The last one is on the sidewalk in front of `GuestEntrance` | `Plots.markerWays`, then GuestNpcs |
| `StreetOut` | The same for the ways out: the first part is on the sidewalk in front of `GuestExit` | |

That is 10 invisible marker parts a plot, 60 on the island: nothing to
draw. Builders who make plots by hand can copy the greybox's folders or move
the parts: any number of ways, any number of points, as long as nothing
solid stands on them.

The map changes nothing else: the sign pylon and the corner lamps now come
from `IslandLayout.signSpot` and `IslandLayout.cornerLamps`, so the street
paths and the props are tested together.

## 4. Saves

No save change. A saved item on the cells the entrance and exit now keep
clear is left out when the save loads (as for any saved item the rules no
longer allow), and the Output says
`[Build] N saved item(s) no longer fit and were left out`. Andres's save had
nothing there at its last backup (19 items, walls 13 cells back from the
street); check it again before the merge. The `/showcase` cinema's street
front was rebuilt round the two doors (161 things instead of 162).

## 5. Scale: the cinema next to your avatar

| Thing | Studs | Next to a 5-stud avatar (the guests) | Next to a 7-stud avatar |
| --- | --- | --- | --- |
| Wall | 10 high | Twice their height: a tall lobby | 1.4 times: a low room |
| Doorway | 6-stud opening | Comfortable | Tight |
| Seat | 4 x 4, cushion 1.5 high | Fits | Knees over the seat |
| Floor to floor | 16 | 3.2 times their height | 2.3 times |
| Guests | 5 to 5.5 tall (R15, height scale 0.92 to 1.05) | Same size | A third taller than everyone |

Roblox's own figures: classic avatars are about 5 studs tall, humanoid ones
6 to 6.5. A height range in studs can be set two ways: Studio's Avatar
Settings (Body > Scale > Custom Scale, a place setting) or an `AvatarRules`
tree with `AvatarBodyRules` (ScaleMode CustomScale, CustomWorldHeight)
applied by a script with `Humanoid:ApplyAvatarRulesAsync`. Both scale the
whole avatar, so it keeps its proportions, and measure feet to the top of
the head without hats or hair.

| Option | Cost | Result |
| --- | --- | --- |
| **A. Fit avatars to 5 to 6 studs** (recommended, **picked**) | A few lines on the server (first planned as a Studio setting, see below) | Every avatar keeps its look and proportions, scaled into the size the cinema and the guests are built for. Nothing in the catalog or saves changes |
| B. Make the cinema bigger | Days: every item, the grid, floors, the basement pit, the build camera, guest paths, and a save migration for every layout | Fewer seats fit on each land tile, so the economy needs a new pass too |
| C. Leave sizes as they are | Nothing | Tall avatars keep towering over the guests and the rooms |

Andres picked A (2026-12-07). The plan was Studio's Avatar Settings, but
code can't read or check that setting, and the PR 40 test found it was not
at 5 to 6 (his avatar still stood 6.4 studs in Play). So the server applies
the range itself: `Plots` gives every R15 character an `AvatarRules` tree
with `AvatarBodyRules` (CustomScale, `NumberRange.new(5, 6)` from
`Config.AVATAR_HEIGHT_MIN`/`MAX`) as it spawns. Measured in Studio: his
avatar 6.62 studs at its own scales, exactly 6.00 with the rule; a plain
avatar 5.46, left as it is; the rule held after the appearance loaded and
on every respawn, and the walk speed stayed 24. Nothing to set in Studio,
and it works in every copy of the place. The rule stands in for the place's
Avatar Settings for that character, so the parts it leaves out (animations,
collisions, accessories, clothing) are Roblox's defaults: if one of those is
ever customised in Avatar Settings, add it to the same tree. If 6 still
looks tall in a playtest, lower `AVATAR_HEIGHT_MAX` to 5.5.

## 6. Testing

Studio steps (the PR lists the files to copy):

1. Walk around: 24 studs a second, also after opening and closing build mode.
2. Watch the street: guests fade in on the sidewalk and on the plaza
   sidewalk, walk in through the door at the front left, queue, buy, sit,
   and leave through the front right, along the sidewalk or over the
   crossing, fading out at the end.
3. The booth: no sale is possible while the only guest is still on the
   street; the bubble counts them once they are in.
4. Shorten the ticket line while guests walk in: the ones it turns away
   walk back the way they came.
5. A busy cinema (`/showcase`, `/guests 20`): at the 20-guest limit, people
   leaving down the street fade out early and new arrivals show. Arrivals
   only ever appear at the start of a way in, never at the door; a guest
   who missed their walk in stays unseen; the lines you see have no gaps,
   and the front person you see walks off at every ticket sale, with the
   ticket flying to them.
6. A Legendary (dev command): it walks in from the street, honks, sits.
7. Building: the cells at both doors stay clear; a wall built in front of
   the door gets the "guests can't reach" warning.
8. Andres's avatar: its height next to a guest and a wall, before and after
   the 5 to 6 stud rule.
9. A full line (no Cashier, nobody selling): once it holds 12, one guest at
   a time walks up to the door, frowns and walks back; after about 3 of
   them the notice says "Sell tickets, or hire a Cashier", and not again
   for 2 minutes. With a Cashier hired it says to train them; with seats
   all taken and a full-length line, no notice.
10. Full rooms (D-055): a cinema with 2 screens and a top Cashier, sold
    out. During each film every sold seat shows someone, people or
    figures; a guest who sat 20 s becomes a figure without a blink and
    keeps their snacks; the figures fade out at the film's end as the
    trash appears; moving a seat row moves its figures; figures hide with
    the guests (floors, "Other cinemas: Hide"). `tools/perf-probe.luau`
    reports the triangles with every seat taken.

DECISION: Players walk at 24 studs/s. Guests fade in on the street (sidewalk or zebra crossing), walk in through a door on the plot's front edge, can't buy for 6 s while they do, and leave down the street (D-042, docs/20).
DECISION: Every avatar is scaled into 5 to 6 studs, applied by the server as each character spawns (AvatarRules, Config.AVATAR_HEIGHT_MIN/MAX), so the cinema keeps its sizes (Andres's card, 2026-12-07).
DECISION (PROPOSED, D-055): Every sold seat shows someone during its film: a sitting guest with no person drawn shows as a seated figure (9 plain parts in their colours, sitting as a person sits, holding their snacks), and at the 20-guest limit a guest who has sat 20 s makes room by turning into theirs.
