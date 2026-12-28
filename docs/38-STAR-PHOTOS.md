# Catch it on camera: photos of the stars (D-103)

**Status: DECIDED** (Andres's pick out of four ideas, 2026-12-27), **[Release]**.
Built and played in Studio, 7/10 (section 10). Every number is in
`Config.Photos` and Andres's to change. The save is v23 since.

## 1. The gap

Andres's notes from the beta (2026-12-27):

> "Here comes another creature that is rare. That's funny to see. That's cool.
> But I can only see him and he pays me more. I don't grab nothing from him."

> "Find a way to that a legendary creature is more impressive. Like, oh,
> there's a legendary. Oh, you can catch it"

A star walked in on a red carpet, a banner said so for four seconds, and it
paid 15 times the price. The player did nothing and nothing stayed. The first
note is about a **Rare**, so an answer for Legendaries alone misses half of it.

What the good ones do:

| Game | What its rare visitor does | What we took |
| --- | --- | --- |
| [Restaurant Tycoon 3](https://bloxodes.com/wiki/restaurant-tycoon-3/customers) | A VIP tips more, a critic rates you, a celebrity brings customers | Its gap: nothing stays in your restaurant |
| [Neko Atsume](https://nekoatsume.fandom.com/wiki/Game_Menu) | Rare cats visit, you photograph them, some leave a memento | A photo you keep |
| [New Pokémon Snap](https://www.nintendolife.com/guides/new-pokemon-snap-star-ratings-how-to-take-4-star-photos) | A photo gets 1 to 4 stars for the moment you catch | One perfect moment for each star |
| [Animal Crossing](https://www.nintendolife.com/guides/animal-crossing-new-horizons-photos-how-to-befriend-villagers-and-get-their-framed-photos) | A good friend gives you a framed photo | A photo that hangs at home |

Fans catch a star with a camera, and a cinema is where stars meet their fans:
so this is the "you can catch it" that stays a cinema game. Catching creatures
with a net and keeping them for money a second was looked at and turned down
(6/10): it turns the cinema into a pen.

## 2. What the player sees

1. **A star comes.** The banner says who. On the street in front of the cinema
   a wall with the cinema's name jumps up, a red carpet rolls out of it, ropes,
   lights and a dozen fans with phones and signs ("GLU GLU!"). The star walks
   onto its mark and starts its moves.
2. **"Glu Glu poses for you!"**, a card at the bottom with a **Take photo**
   button and a line that runs out. In build mode or a menu it is a small
   notice at the top, "📷 Take Glu Glu's photo!", and a tap on that does the
   same. The card's X sends the star on without a photo. On a phone the X is
   on the card's left corner and the card stays under the RUN button, so a
   thumb that runs never touches it.
3. **The camera.** The screen goes black for a blink and the player stands
   behind it, wherever they were. On the left a picture says what to wait for
   ("Wait for this"). Three photos; the button, or a tap anywhere.
4. **"Perfect!"**, or "Too early!", "Too late!", "Cute! But wait for it." A
   perfect photo ends the visit: there is nothing better.
5. **The photo develops on a card.** The first one has a **Hang it** button:
   the Star Wall is won with it, free, and goes straight into the hand in
   build mode. From then on every photo hangs there by itself.
6. **The star walks in** through the door like every guest, buys its ticket
   and pays its multiplier, photo or no photo.
7. **Next visits:** try for a better photo; with a perfect one, the next photo
   makes the star **sign** it. The frame turns **silver at 3 visits and gold at
   10**, also for a player who doesn't take the camera out.
8. **Rares and Epics** have no carpet. A small **Photo** button floats over
   them until their photo is on the wall: walk up, tap once, done.

## 3. The rules

| Rule | Number | Why |
| --- | --- | --- |
| Photos a visit | 3 | Room to miss; a perfect one ends it |
| The star waits for its owner | 45 s | Long enough to finish a wall. Agreed with D-100: the first star's ticket pays for the Cashier |
| ...once its photo is signed | 20 s | Nothing left to win |
| The camera is out | 25 s at most | About 20 s of a visit is play; the staff and the lines go on |
| 3 stars | in the moment, or 0.06 s beside it | Section 4 |
| 2 stars | any other bit of a move | |
| 1 star | the star just standing there | |
| One photo a creature | the best; an equal one takes its place | The wall shows the newest of the best |
| Appeal (D-082) | +10 for each star of a photo | Only while the Star Wall stands: 30 for a star's perfect photo, 10 for a Rare or an Epic, 190 for all nine |
| Cash | none | A star pays at the counter already |
| A Mythic's frame | gold from the start | One guest in 4,000 |
| "Photo" button on a Rare or Epic | within 45 studs, 2 at once, one a species | A full lobby is no wall of buttons |
| First day | nothing about photos before the first Legendary | Guest 3 of a new save is always a Rare (D-100): those minutes are about selling |

A star that nobody comes to waits its time and goes in. Leaving the camera or
closing the card sends it in at once and keeps the photos taken so far.

## 4. The three moments

Each star has one, and they get harder in the order a new cinema meets them
(section 7 of [STAR-GUESTS.md](creatures/STAR-GUESTS.md)). Glu Glu and Stellina
make another move in between, so a player has to look.

| Star | The moment | Perfect for | What gives it away |
| --- | --- | --- | --- |
| Glu Glu Tricheco | The brain freeze: an ice cap on his head | 1.0 s | A slow slurp of 1.2 s |
| Muah Muah Stellina | The wink over her shades | 0.65 s | She turns and puts a hand to her head |
| Ciak Ciak Pellicano | The clap of his beak | 0.34 s | He claps up to three times on a beat: learn it on the first |

Diamond Stellina and the Golden Pellicano have the moment of their Legendary.
The star stands still for 1 to 2 seconds between two moves, and the moment is
never more than one other move away. The times are in `Logic/PhotoMoments`; a
test holds them to the real poses (`Logic/CreaturePose`), so a new animation
can't move the moment away from its picture.

## 5. Fair, safe and light

- **The server decides.** The client says when the finger came down; the
  server scores the photo by its own clock and believes at most one second of
  network delay. Four requests (`open`, `snap`, `close`, `tap`), each checked:
  whose star, how many photos left, how near the Rare. A cheater wins a
  picture on their own wall, no cash.
- **Nothing is uploaded.** A photo is the game's own model in the caught pose,
  drawn in a ViewportFrame that never moves, so it is drawn once. The nine
  models load on the server once and are copied from `ReplicatedStorage`.
- **Only near walls have photos:** within 85 studs of the camera, gone at 105.
- **The wall has no back.** Every frame, lamp and sign goes right through it, so
  it looks the same from both sides. The photos are one set: they hang on the
  side the camera is on, and change over a tenth of a second after it goes
  round.
- **The carpet** is 74 small parts with two lights, there only while a star is.
  Its dozen fans are blocks with no joints, built on each screen by itself.
- **Settings.** Effects: Low: half the fans, who stand still. Other cinemas:
  Hide: no carpet but your own. Reduced Motion: everything is simply there, no
  flash lights up. Camera flashes stay under three a second.
- **Everybody sees it:** the carpet in the street and the photos on the wall
  (the player's `Photos` attribute), so a visitor sees who came to your cinema.

**A trap found in Studio:** a ViewportFrame draws nothing in a SurfaceGui under
a part in the world. The SurfaceGui has to stand in PlayerGui and point at the
part (`Adornee`). So `StarWallController` hides the photos by hand when build
mode hides the floor, and takes them away with the wall.

## 6. How it fits the decisions

| Decision | What happens to it |
| --- | --- |
| D-013, the Creature Guestbook (PROPOSED) | **Replaced.** The collection of every creature is the Star Wall, a thing in the cinema, not a page in a menu |
| D-045, a star walks straight in on a carpet at the door | One stop more, on its own carpet in the street. The door's carpet still rolls out as it walks in, without its searchlights: it had them outside. The Star Wall was on D-045's list of later ideas |
| D-082, cinema stars | Photos add appeal, so a star visit helps the third cinema star along, the one that brings the Pellicano |
| D-093, awards are won with goals | The Star Wall is the first award won with something else: a photo |
| D-100, the early game | The first star waits 45 s at most and its ticket still pays for the Cashier; it stays out of the ticket line while it poses |
| D-103's first half | A star still waits outside while its owner builds. Once it stands on the carpet, build mode doesn't stop it: the notice brings the owner over |

**The save:** a new map `photos`, by species: stars, visits, the move and the
second in the picture, signed. Older saves start with an empty one: nobody
counted visits before, so everybody meets the nine again.

## 7. The photo spot

It stands on the road in front of the cinema, left of the zebra crossing, and
looks at the door, so the owner sees the star from the lobby
(`IslandLayout.photoSet`). No car drives on the ring road, and guests keep to
the sidewalk and the crossing: nobody walks through the picture. The photo's
camera stands on the sidewalk's edge.

**If the sidewalk changes** (the building change makes it deeper, with
decorations on it and guests walking farther out), the whole set moves out
with it: everything follows from where the kerb is. The camera has to stand
beyond the guests' way, or they walk between the lens and the star; a test
says so.

## 8. Code

| Where | What |
| --- | --- |
| `src/shared/Config.luau` | `Config.Photos`: every number of section 3 |
| `src/shared/Logic/PhotoMoments.luau` | The moment of each creature |
| `src/shared/Logic/PhotoStop.luau` | A stop on the carpet: the clock, the moves, the photos, the score |
| `src/shared/Logic/Photos.luau` | The album: what a photo does to it, frames, signature, appeal, the attribute's text |
| `src/shared/Logic/PhotoWords.luau`, `PhotoLayout.luau`, `PhotoViews.luau`, `PhotoTaps.luau` | What the screens say, where it goes on every screen, how a creature is framed, who carries a "Photo" button |
| `src/shared/Logic/StarWallLayout.luau`, `CarpetShow.luau` | Where each photo hangs; how the carpet pops up and what its fans do |
| `src/shared/RedCarpet.luau` | The set: wall, carpet, ropes, lights, camera |
| `src/server/Systems/Photos.luau` | The stops, the requests, the album in the save |
| `src/server/Systems/BoxOffice.luau`, `GuestNpcs.luau`, `Logic/GuestQueue.luau` | A star stops before the line, walks to its mark and on to the door |
| `src/server/Systems/Appeal.luau`, `Goals.luau`, `Build.luau` | The photos' appeal; the Star Wall as an award won with a photo |
| `src/client/Controllers/PhotoController.luau` | The invitation, the camera and the card (`Ui/PhotoStrip`, `PhotoScreen`, `PhotoCard`) |
| `src/client/Controllers/StarWallController.luau` | The photos on the walls (`Ui/PhotoPicture`, `CreatureStill`) |
| `src/client/Controllers/RedCarpetController.luau`, `PhotoTapController.luau` | The carpet and its crowd (`CarpetFans`, `CameraFlash`); the button over Rares and Epics |

Remotes: `PhotoRequest` (client to server), `PhotoNews` (to the owner),
`PhotoFlash` (to everybody). Player attribute: `Photos`.

## 9. Testing in Studio

On a test store only.

| Command | What |
| --- | --- |
| `/photo` | A star comes and stops on your carpet; `/photo stellina` names it, `/photo diamond` too |
| `/photo all` | A perfect photo of every creature |
| `/photo visits 3` | Three more visits of each, for the frames |
| `/photo none` | An empty album |

`/legendary` stars walk straight to the line, as before. The Rare's button
needs a first star: `/photo`, then `/rare`. Two things a test meets: Studio's
own screenshots leave out labels that are always on top, the "Photo" button
too; and right after `/resetdata` hire somebody (`/staff 3`) before you call a
star, or it stands behind the empty booth.

Test log: [testing/PR-119-star-photos.md](testing/PR-119-star-photos.md).

## 10. Score

**7/10** after two rounds in Studio (2026-12-27).

| Question | Score | Why |
| --- | --- | --- |
| Does it impress? | 8 | A crowd, a wall with your name and a star in front of your own cinema |
| Do you catch it? | 7 | One tap at the right time, with a clear picture of what to wait for. One game a star |
| Do you keep something? | 8 | Your photo, in the pose you caught, on a wall everybody sees |
| Does the 5th visit still matter? | 5 to 6 | A better photo, a signature, silver at 3, gold at 10; **from the 4th to the 9th visit nothing new** |
| Rares and Epics | 6 to 7 | A photo each, once |

**What would raise it** (the next step, [Release]):

| Idea | Why |
| --- | --- |
| A second photo for each star, of its other move | Gives visits 4 to 9 something to win, and a second game a star |
| A photo spot you place yourself, and single frames for any wall | Promised with the idea; a reason to build around it |
| Guests stop in front of the Star Wall | Shows the wall does something |
| The first photo goes up in a flash, with the shutter's click, as you place the wall. A new photo on a standing wall flashes already | The best moment to keep something ends in a thud now |

> **DECISION (D-103, second half, DECIDED 2026-12-27) [Release]:** a star stops
> on a red carpet in front of your cinema and you have three photos to catch
> its best moment. The photo hangs on your Star Wall, gets signed, and its
> frame turns silver at 3 visits and gold at 10; Rares and Epics are one tap.
> Photos add appeal, never cash. It replaces D-013's guestbook.
