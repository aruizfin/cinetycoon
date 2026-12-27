# 40. The booths and the first cinema (D-102)

**Status: PROPOSED.** Andres asked for it after playing the beta
(2026-12-27); the details are Claude's. In code and modelled. The models
still need an upload to Roblox (Andres's yes), the roof still needs the
building change (section 6), and the whole needs its Studio test.

## 1. Why [MVP]

Andres's notes from the beta, in his words: "your first cinema doesn't even
have a roof, and it's just like open like this", "the ticket and snack booth,
they need a lot more of redesigning", and for the starting cinema: "the cash
register, and then it's like click it, and oh, here's your ticket, and that
little TV. And then in a popcorn, it like in the back, it is the popcorn, and
the fountain soda."

The two booths are where a player spends the first ten minutes, and the first
cinema is the first picture anybody sees of the game. Both were boxes.

## 2. What the best do, and what we take

| Where | What they do | What we take |
| --- | --- | --- |
| Restaurant Tycoon 3 | A new player [picks a kind of restaurant](https://www.sportskeeda.com/roblox-news/restaurant-tycoon-3-a-beginner-s-guide) and gets it ready-made (GAME_VISION section 4) | A finished first cinema. Picking one of a few stays [Release] |
| Its maker, Ultraw | ["Ensure the core actions players take are satisfying and consistently reward their efforts"](https://devforum.roblox.com/t/creator-spotlight-how-ultraw%E2%80%99s-love-for-food-became-a-trending-tycoon/3840933) | The ticket sale is the action a player repeats most: it gets a drawer, a price, a TV and a printed ticket |
| Real snack counters | [Popcorn machines stand "where people can see and smell the product"](https://www.gmpopcorn.com/concession-insights/build-your-concession-business/large-venues/5-Concession-Stand-Layout-Ideas-to-Increase-Efficiency) | The popcorn machine is the tallest and brightest thing on the snack bar, seen from where you start |
| Old movie theaters | [An upright sign, neon and bulbs, and the film's title in letters over the door](https://www.atlasobscura.com/articles/historic-movie-theater-marquees) | The Grand Entrance: an upright CINEMA sign, running bulbs, your cinema's name and the film that is on |

Everything is our own design. No brand, no real cinema's name, no film that
exists.

## 3. What is new

| Thing | What a player sees |
| --- | --- |
| **Ticket Booth** | A red velvet counter with a marble top and round corners, a lit TICKETS sign ringed with bulbs, a cash register, a ticket machine and a little TV |
| **The sale** | Tap: the register's drawer slides out, its flag shows the price, the TV says HERE'S YOUR TICKET!, a ticket comes up out of the machine and flies to the guest. Now and then your character says "Here's your ticket!" too |
| **Snack Bar** | A counter to serve at, and behind it a popcorn machine with corn that jumps, a soda fountain, and a SNACKS sign over a striped awning. The soda fountain is there from the start, with a COMING SOON card on its taps until soda is on the menu. Hot dogs, nachos and wings put their own machine on the counter once you add them, as before |
| **Grand Entrance** (new item, `marquee_front`) | A cinema front, 32 studs wide: your cinema's name in lights, the film that is on under it, an upright CINEMA sign, two giant popcorn buckets on fluted towers, and a poster in each tower: the film that is on and another one you show. Guests walk in under it. The first cinema comes with one; anybody else buys it for $1,000 (Walls tab, Doors), a price agreed with the early-game change (D-100) |
| **The seven other booths** (D-043) | Retro Kiosk, Glass Booth, Marquee Booth, Neon Booth, Candy Stand, Diner Counter and Neon Snacks wear the same new models in their own colours. Same prices, same swap in place |
| **Poster walls** | Each Poster Wall shows one of our own 14 films in its own lettering, with its tagline, instead of the word PREMIERE. Which film follows from the item's number, so everybody sees the same one and it stays |
| **The first cinema** | Both booths face you where you start, the film screen straight ahead between them. The Grand Entrance with glass on both sides, a sand-coloured lobby with posters, wall lamps and an exit to each side, a wine-red wall between lobby and seats, and no gap behind the screen any more. 72 pieces |

Paint still works: the painted part of a booth is its velvet, that of the
Grand Entrance its towers and beam.

## 4. How it works

**Models.** Made with code in Blender: `tools/booth-models` (`build.py` makes
the FBX, the pictures and a sheet of where each piece goes). One FBX holds
the 23 pieces of all three items; the styles are extra pictures, not extra
models.

| | Pieces | Triangles |
| --- | --- | --- |
| Ticket Booth (and its 4 styles) | 6 | 5,893 |
| Snack Bar (and its 3 styles) | 11 | 11,333, with every snack on the menu |
| Grand Entrance | 6 | 6,404 |

That is 23,600 triangles for a cinema, an eighth of what one cinema may cost
on a phone (200,000, docs/15-PERFORMANCE.md).

It costs more to draw than before, and we chose that: the old booths were 6
and 7 parts each. The whole first cinema, counted in code:

| | Old | New |
| --- | --- | --- |
| Pieces from the catalog | 57 | 72 |
| Parts | 284 | 326 |
| Meshes | 0 | 23 |
| Lights | 4 | 6 |
| Signs and posters (SurfaceGuis) | 16 | 31 |

The Studio test measures the frame rate against the old one (section 8).

**Loading.** `Shared/BoothMeshes` lists every piece's mesh id, place and
size. `Systems/ItemArt` loads them as the server starts and leaves the
finished models in ReplicatedStorage > BuildItems, where build mode already
looks for art (docs/06-BUILD-ITEMS.md). Until the ids are in, or when Roblox
can't load one, `Shared/BoothModels` draws the same booths from parts: the
game never waits for a model and never shows an empty spot.

**The show.** `client/BoothFx` plays the sale, `Controllers/BoothController`
runs the bulbs, the corn and the words on the Grand Entrance. Looks only: the
server sells the ticket, as always (D-018). Effects: Low keeps the bulbs lit
and the corn still; Other cinemas: Hide leaves out other people's popcorn.

**Names on the front.** The cinema's name comes from the owner's
`CinemaName`, which Roblox's text filter passed (D-058). The film comes from
the first screen, and between two films the board says NEXT SHOW.

## 5. Old saves

The Snack Bar is a cell deeper than before (4 x 3 cells, 8 x 6 studs): the
machines at the back need the room. Nothing a player built may disappear for
it:

- The front stays where it was, so the line and the way to it don't move. The
  new row goes to the back.
- When something stands right behind the snack bar, or it stands at the edge
  of the plot, the snack bar moves to the nearest place that fits, and the
  owner is told once.
- Counters load after everything else and the smallest first, so nothing else
  is moved or dropped, and the ticket booth never makes room for the snack bar.
- In a cinema with no free place at all it stays where it stood, its back in
  what is behind it. Moving it once in build mode puts that right.

Tested on the old first cinema, on five things standing right behind the
snack bar, on the edges of the plot, and on 60 cinemas filled at random
(`tests/DeeperSnackBar.spec.luau`).

Saved cinemas keep their layout. Only a new save starts in the new first
cinema (D-056's rule); a save from before can buy the Grand Entrance.

## 6. What waits

| What | On what |
| --- | --- |
| The roof over the first cinema: one dark flat roof, 64 x 64 studs, 14 studs up | The roof piece of the building change (D-099). It hides while you build, so you always see in from above |
| Ceiling lamps over the lobby | The roof they hang from |
| The red carpet from the door to the seats, and one floor instead of 16 tiles | Floors of any size, in the same change |
| The new models in the game (until then: the same booths from parts) | Andres's yes to the upload: 1 FBX and 12 pictures |

The Blender pictures of 2026-12-27 already show the roof, the ceiling lamps and
the red carpet. The game doesn't have them until that second step is in.

**Merge after the building change.** Without its roof this doesn't answer the
first thing Andres said.

## 7. What it doesn't do

| Idea | Tag |
| --- | --- |
| A choice of first cinemas, as in Restaurant Tycoon 3 | [Release] |
| New models for the seats, screens and decor, which look plain next to the booths now | [Release], the best sellers first |
| Pouring soda, scooping popcorn: a different movement for each snack | [Release] (docs/11) |
| Golden Booth and Golden Bar (D-043's list) | [Release]: one more picture each |

## 8. Studio test plan

On fresh test stores, never `PlayerData_v1` and never Andres's own playtest
store:

1. New save: from the spawn, before moving, you see both booths, the screen
   and the roof. Screenshot. Compare with the Blender pictures.
2. Every model loads: no `[ItemArt]` warning, no part-built booth. The
   colours match the pictures by day and with the lights down.
3. Sell 5 tickets by hand: drawer, price, TV, printed ticket, each time, also
   when you tap fast. Then hire a Cashier: the same without your character's
   words.
4. The worker stands behind the register, not in it, at both booths and all
   styles.
5. Guests queue in front of both booths, walk past them to the seats, and
   leave through the Grand Entrance. Nobody walks through a wall.
6. The board says your cinema's name; rename the cinema: it follows. The film
   on it is the film on the screen; between films it says NEXT SHOW.
7. ADD Soda: the COMING SOON card goes. ADD Hot Dog, Nachos, Wings: each
   machine appears on the counter.
8. Swap through all seven styles, paint the booths, move them, UNDO.
9. An old save with something right behind its snack bar: it moves, the owner
   is told, and every other item is where it was.
10. Phone (simulator): the signs can be read from the spawn; the frame rate
    is what it was.

## 9. Score

**8 out of 10 from the pictures** (Claude, 2026-12-27), before Studio: the
booths and the front 8.5 each, the first cinema 8 with its roof and red
carpet. Without the roof it would be a 6. What holds it back: the lobby's
side walls are plain, and the seats and other decor look simple next to the
booths. The score that counts comes from the Studio test (D-026).

DECISION: D-102 (PROPOSED): the Ticket Booth, the Snack Bar and their styles
get Blender models with a cash register, a TV, a popcorn machine and a soda
fountain; a new item, the Grand Entrance; and new saves start in a small
roofed cinema built round them. The Snack Bar grows to 4 x 3 cells; old
cinemas lose nothing.
