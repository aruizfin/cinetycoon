# Staff: people you can find, know and train (D-101)

Andres's playtest, 2026-12-27, a minute after he hired a cashier: "now I
have this guy who's helping me with the ticket booth. Like he's slow as
fuck", "there's not like a menu to see her name or to upgrade her, or I
don't find her", "you can only have 1 per each", "you really need to copy
Restaurant Tycoon on how their staff works". And: "it will be cool maybe
that you need a broom to clean, or whatever tools they use".

The menu existed: the rail's STAFF button, with a TRAIN button per worker
(D-041). Nothing in the cinema led to it. A worker was a stranger with
"CASHIER Lv 1" over their head; tapping them did nothing.

| Step | What | Tag | State |
| --- | --- | --- | --- |
| 1 | People with a name, a face and a uniform; a tap on them opens their card; TRAIN when you stand close; they say what they need | [MVP] | This document, sections 2 to 5 |
| 2 | More than one of each: two people for each job, six in all, with 5 bigger levels each | [MVP] PROPOSED | Section 6: its own PR, because it changes D-022 and D-034 |
| Prices and speed | Hiring from $200, round prices, faster people | [MVP] | Built: D-100 ([37-EARLY-GAME.md](37-EARLY-GAME.md), PR #116) owns every price and rate; the numbers are agreed with it |

## 1. What good games do

| Game | How its staff work | What we take |
| --- | --- | --- |
| Restaurant Tycoon 3 ([Workers](https://rt3.ugwiki.org/wiki/Workers)) | Chefs, servers and more, up to 10 of a kind; hire from a menu; each has a level you raise with cash, at round prices; an Edit Worker screen for the name and the look | The person, not the job, is what you upgrade; round prices; several of each (step 2) |
| Restaurant Tycoon 2 ([Workers](https://restaurant-tycoon-2.fandom.com/wiki/Workers)) | Hired from the restaurant's menu, trained by level, visible at work | You see them do it |
| Retail Tycoon 2 ([Employees](https://mynameisntrealhere.github.io/KnowledgeBases/Retail%20Tycoon%202/pages/employees-aa-overview.html)) | Click a worker to see their level and what they are doing | Tap the worker, get their card |
| Planet Coaster ([Staff](https://planetcoaster.com/player-guides/staff)) | Everyone has a name, a mood and thoughts; they tell you when they can't cope | They say what is wrong, in words |

We take how they work, never their pictures, names or texts.

## 2. Step 1: who they are

* **24 people**, 8 per job, with a name, hair and skin. The names go with
  the job: Penny, Bill and Buck at the booth, Basil, Olive and Frank at the
  snack bar, Dusty, Misty and Rusty with the broom.
* **Your own team.** Which three you get comes from your Roblox user id: the
  same people every visit, other people in your friend's cinema. Nothing is
  saved for it.
* **Uniforms you can tell apart from across the street**: a red usher's
  jacket, white gloves and a cap; a yellow shirt, a white apron and a paper
  hat; a green shirt and cap, blue dungarees, yellow gloves and a **broom**,
  which the cleaner carries and sweeps with.
* **They smile**, and look worried while they can't keep up. With Roblox's
  plain mouth all 24 looked bored (first Studio pass).

## 3. Step 1: in the cinema

Over every worker is a name tag. On your own staff it does more:

| You see | When | Rule |
| --- | --- | --- |
| "Penny **Lv 1**" with the job's icon, a gold ring round it | Always, within 70 studs: from the booth to the last row of a first cinema. Lilac ring on other players' staff, within 40 | While it would lie over a film you can see, it folds to a **round pin** with the job's icon (`Logic/TagCover`), so you always see where your cleaner is. A film behind a wall doesn't count: with four screens, the names at the booths were pins nearly everywhere. It opens when you come close or they have something to say. While you watch the film in its room the pin goes too (D-098: the film gets the screen). Gone in build mode |
| The same tag **under their chin** | The top bar or the NEXT GOAL box covers its place over the head | On an iPhone 7 that box lay over the Cashier's name and TRAIN from nearly everywhere. The name goes back up half a second after its place is free. What they say is under the name then, and the gold arrow stays away. Close to their counter its own key ("Sell ticket") comes up in the same place: it moves down until the name is free (`StaffTag.keyDown`). Your own staff only |
| A **green spot with an arrow up** | You can afford their next level | |
| A **TRAIN** button in the tag, with its key: F, or Y on a gamepad | You stand within 10 studs | A ProximityPrompt we draw ourselves, so it never lies on the counter's "E Sell ticket" |
| "**7 in line! Train me!**" | They can't keep up and you can afford to train them | They ask for 6 seconds, then every 25 seconds, not all the time. They never ask for what you can't pay |
| A thin bar that fills | Once per job | It shows how fast they are, and that training made them faster |
| "**Hi, I'm Penny! Tap me!**" under a gold arrow | You just hired them, for 12 seconds or until you tap | If they aren't in view, the arrow points at the STAFF button. Not during the guide, not over a menu |

A tap or a click on the tag **or on the person**, or F close to them, opens
the Staff menu at their card. The mouse draws a gold line round them first,
and it goes when the mouse leaves: checked by us, because Roblox stops
telling while a menu or a button is under the mouse.
A click or a tap means the one clear box round their whole body, and it goes
through guests and glass, not through walls (`StaffController`,
`workerAlong`). Roblox's own clicks got lost: two in three while an arm or
the broom moved under the mouse, and 3 in 12 in a full cinema, on a guest
walking past.

**Can't keep up** is about time, not about a number: the work that waits
takes them longer than 25 seconds (75 for the cleaner, who has until the
next film ends). Seven guests are a problem for a level 1 cashier and
nothing for a level 5 one.

**Can't sell** is another matter: when the only free seats are dirty the booth
stops, the line grows, and a faster cashier would change nothing. "12 in
line! Train me!" sent you to buy the wrong thing. So a cashier who is
stopped asks for nothing over their head (the DIRTY SEATS sign is up there)
and says why on their card, and the **cleaner** asks instead: guests stand in
line for those seats, so their patience is 25 seconds then, not 75.

## 4. Step 1: the Staff menu

* Each card has their **face** (a live portrait, they breathe), their name,
  their job, the level, what they do now and at the next level, and what
  they **say**: "No line. All good!", "3 in line", "12 in line! Train me!"
  in red, "Dirty seats! I can't sell." in red, "Full house! Sold out!",
  "Hire me! I sell tickets." before you hire them.
* Hire them and they wave: "Thanks! I start right now!" Train them and they
  cheer: "Thanks! I'm faster now!"
* The faces are made a few seconds after you join, so they are there the
  first time you open the menu.
* On a phone held sideways all three show at once. The menu's title line
  gives its room to the people when they would get rows under 64 px.
* The ribbon says **FOR HIRE** instead of NOT HIRED.

## 5. Step 1: what it changes, and where

It changes two earlier choices: names and portraits were for later
(docs/19-MENUS.md section 4 had them [Post-release]), and the line in a card
said "Booth: 7 waiting" (D-041), where now the person speaks.
No price, no speed, no save change.

| Script | Does |
| --- | --- |
| `Logic/StaffTeam` | The 24 people and who works for whom |
| `StaffOutfit` | Uniforms, hats, the broom, faces |
| `Logic/StaffTag` | The tag's sizes and rules: what shows, when they speak |
| `Logic/StaffTalk` | What they say, and what "can't keep up" means |
| `Controllers/StaffController` | Draws the tags, takes the taps, says hello |
| `Ui/StaffPortrait` | The face on a card |
| `Ui/UpgradesPanel`, `Ui/UpgradeCards`, `Logic/MenuLayout` | The menu |
| `Systems/Staff` (server) | Who a worker is (attributes on their model), their clothes |
| `Systems/Shows` (server) | Tells the owner what stops the booth: `SoldOut` on the Player ("", "trash", "noSeats", "full") |
| `Controllers/ShowController` | The DIRTY SEATS and SOLD OUT sign hangs 2 studs higher, clear of the cashier's name |

Two things Roblox does that this had to work around (Studio, 2026-12-27):

* It draws a whole arm or leg of an R15 body in one colour, whatever colour
  its hand or foot has. So gloves, shoes and short sleeves are parts of the
  uniform, like the hats.
* What the server sets on a face (`FaceControls`) never reaches the clients.
  So each client puts the smile on the workers it sees.

## 6. Step 2: more than one of each (PROPOSED)

One of each was D-022's choice, and more staff was for the [Release]
(D-034). Andres asked for a system like Restaurant Tycoon's, and one of each
is the first thing he missed. The second cashier stands behind the same
booth: a second booth with its own staff stays [Release] (D-043).

| | Now | Step 2 |
| --- | --- | --- |
| People | 3 | Six: 2 cashiers, 2 snack workers, 2 cleaners |
| Levels | 10 small ones each | 5 bigger ones each |
| Hiring the second | | $2,000 to $4,000, ten times the first |
| Old saves | | Levels 6 to 10 become a second person, nothing is lost |

It needs new numbers for the late game (offline earnings, the 4th screen),
8 reworded goals and its own Studio test. It comes as its own PR.

## 7. Later

| Idea | Tag |
| --- | --- |
| Rename your staff, pick their look | [Release]. Names go through Roblox's text filter, like the cinema's |
| Players level up themselves by working (Andres, 2026-12-27) | [Release] |
| Creatures as staff | [Release] (D-007's idea) |

> **DECISION (D-101), step 1:** Every worker is a person: a name, a face, a
> uniform and a tool. A tap on them, or F close to them, opens their card,
> and they say in words when they can't keep up. Names and portraits move
> from [Post-release] to [MVP].
