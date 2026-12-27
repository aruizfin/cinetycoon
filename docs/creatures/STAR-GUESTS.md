# Star guests: the Mythic tier, rarer Legendaries and the red carpet

**DECIDED (D-045), 2026-12-07.** Andres picked "Star moments now (MVP)" on the
rare guest card. Plan with the research and the options he did not pick:
[Rare creature guest plan](https://claude.ai/artifact/Fu3XBSwTocuL4rp5Ro8iBd).
Numbers live in `src/shared/Config.luau` (`RarityTiers`, `LegendaryLuck`).

## 1. The ask

Andres's playtest (2026-12-07): more tiers above Legendary ("mythic or ultra
rare"), the Legendary rarer, and a way for players to *presumir* a star:
show it off, and see one coming. The problem underneath: at 1 in 200 plus
D-039's cap, a 96-seat cinema met a Legendary every 2 to 3 minutes, so it
stopped feeling special, and nothing sat above it to chase.

## 2. The ladder [MVP]

| Tier | Weight (per 4,000) | Chance | Pays | Who | On arrival |
| --- | --- | --- | --- | --- | --- |
| Common | 3,989 (3,699 since D-094) | 99.7% (92.5%) | x1 | A Roblox-avatar person | Nothing |
| Legendary | 10 | 1 in 400 (about 1 in 372 with the cap) | x15 | Ciak Ciak Pellicano | Red carpet, 2 searchlights, camera flashes; banner for the owner, gold toast for everyone else |
| Mythic | 1 | 1 in 4,000 | x50 | Golden Pellicano | Gold carpet, 4 gold searchlights, flashes, confetti; "MYTHIC GUEST!" banner for everyone |

At [Release], Rare and Epic come on with their creatures. This page planned
440 (11%) and 140 (3.5%), with Common at 3,409; **D-094 (DECIDED, built early)
turns them on at half that, Rare 220 (5.5%) and Epic 70 (1.75%)**, with Common
at 3,699: at the planned odds the average guest would pay x1.30, and a late
player already runs out of things to buy ([ROSTER.md](ROSTER.md), section 8).
The Legendary and the Mythic keep their weights and their show. Keep `RarityTiers` ordered from the most
common to the rarest: `Rarity.atLeast` reads a later tier as at least as good.

Luck rules (`Config.LegendaryLuck`, per session on the server, no save change):

- D-039's early first Legendary stays: a save under 100 tickets meets its
  first Legendary between its 45th and 60th ticket (30th to 60th before
  D-100: it comes about minute 8 now, once the first jobs are learned).
- D-067 (2026-12-24) adds a second early star: a save that has met one star
  gets a Legendary between its 270th and 330th ticket, or 15 minutes after
  its first star if that is sooner. A session that starts at 330 tickets or
  more gets none.
- D-100 (PROPOSED, 2026-12-27): between those two no star comes by luck. In
  the Studio playtest the second came 30 seconds after the first, which about
  4 in 10 new players would have met: two in a minute are just two more guests.
- Nobody goes more than **1,000** guests without a star (it was 400). At
  1 in 400 a 400 cap would fire about one time in three; at 1,000 it fires
  about one time in sixteen, so stars stay mostly luck.
- A Mythic counts as a star: it resets the count. The cap forces a
  Legendary, never a Mythic.

## 3. How often

12 seats bring 9.6 guests a minute (75 s shows).

| Seats | Guests / min | Legendary every | Mythic every | Legendary before D-045 |
| --- | --- | --- | --- | --- |
| 12 (starter) | 9.6 | 38 min | 7 h | 18 min |
| 48 | 38.4 | 10 min | 1 h 45 | 4.5 min |
| 96 | 76.8 | 5 min | 52 min | 2.3 min |

The average rarity bonus goes from x1.08 to x1.05: about 3% less earned in the
first two hours (`tools/economy-sim`). (D-094's Rares and Epic bring it to
x1.17.) Research for the numbers: Restaurant
Tycoon 3's VIP guest is about 1 in 250 and its Celebrity about 1 in 800 (only
with 3 stars); Steal a Brainrot's ladder runs Common, Rare, Epic, Legendary,
Mythic, Brainrot God, Secret, OG. "Mythic" is the name players already know
for the tier above Legendary.

## 4. The Golden Pellicano

The Pellicano in gold, built by `CreatureSpec.variant` from the Pellicano's
sheet (`src/shared/Creatures/GoldenPellicano.luau`): the same rig, sizes, gags
and sounds, so it costs no new model and every Pellicano fix reaches it.

| Pellicano colour | Becomes |
| --- | --- |
| Feathers `F5F3EC`, chest `FFE7B8`, wings `E6E8EC`, legs `FF8C28` | Gold foil (`FFC93C`, `FFE38A`, `F2B526`, `E39A17`) |
| Eye patch `FFB347` | Pale gold `FFD36B` |
| Medallion and chains `FFC828` | Glowing (Neon) `FFF4C2` |
| Black flight feathers, slate, chalk, eyes, red beret | Unchanged, so it still reads as the director |

It also gets a rainbow MYTHIC tag with a pink outline, gold sparkles and a
warm glow the whole visit, a bigger arrival (70 sparks, bigger "CIAK CIAK!"),
and 80 coins instead of 24 when served. Since D-066 it is the game-ready
model ([PELLICANO-GAMEREADY.md](PELLICANO-GAMEREADY.md)): the same mesh and
texture in Foil, washed in gold by its Highlight (fill `FFC93C`, 0.35
transparent, only where it is seen), so the slate, eyes and beret still read.
The colours above are the blocky stand-in's, which walks in only if the model
can't load. A gold texture with the same layout is the better gold
[Release]; it is one more upload, so it waits for Andres's yes.

## 5. The red carpet (star arrival)

When the server rolls a star, `BoxOffice.announceArrivals` sends the banner
and toasts, then fires `StarArrival` to every client with the cinema's
`GuestEntrance` marker, looking out to the street. Each client draws it
(`StarArrivalController`); nothing in it touches money or rules.

| | Legendary | Mythic |
| --- | --- | --- |
| Carpet | Red with gold edges (they don't glow) | Gold with glowing cream edges |
| Size | 11 studs, from the door over the sidewalk to the kerb, 6 wide; rolls out in 0.8 s | Same |
| Stays | 14 s, then rolls up | 20 s |
| Searchlights | 2, 380 studs tall, swinging 24 degrees each way: warm white and sky blue ("projector light") | 4, gold |
| Camera flashes | One every 0.35 to 0.7 s | One every 0.34 to 0.5 s |
| Confetti | None | 90 pieces |

- Gold light and gold sparkles belong to the Mythic alone, so the tiers
  never look alike: the Legendary's searchlights are projector light, like
  the aura the glow-up art gives it, and its carpet's gold edges don't glow.
- It lies on whatever is in front of the door: the island's sidewalk stands
  0.25 studs above a cinema's floor, so each client lifts the carpet onto it
  (a ray down that ignores the plots, characters and effects, at most 2
  studs). Guests walking along the sidewalk cross it near the door, and
  the star walks onto it and in.
- The carpet, flashes and confetti show only within 300 studs; the
  searchlights show from anywhere, so a player across the island sees where a
  star is going. At most 4 carpets at once (the oldest goes first).
- Flashes stay under three a second; flashes and confetti are off when the
  player turned on Reduced Motion.
- Street arrivals: once guests walk in from the street (D-042 moves
  `GuestEntrance` to the plot's front edge), the carpet covers the sidewalk
  in front of the door, where every way in ends, and the star's walk in is
  its entrance. Before that (the entrance inside the start tiles), it lies
  on the cinema floor in front of the entrance.
- Testing: `/legendary` and `/mythic` (Studio and team only) call one.

## 6. Studio test

1. `/legendary`: the banner says "Ciak Ciak Pellicano is arriving! It pays
   x15."; a red carpet rolls from the door to the kerb, lying on the
   sidewalk, with two searchlights and flashes, and rolls up after 14 s. No
   errors in Output.
2. `/mythic`: a gold Pellicano with a rainbow MYTHIC tag, sparkles and glow;
   "MYTHIC GUEST!" banner; gold carpet, four searchlights, confetti. Serve it:
   x50 and a big coin burst.
3. Two players: the Mythic banner shows on both screens; a Legendary gives the
   other player the gold toast; both see the searchlights.
4. Reduced Motion on: no flashes or confetti; the carpet and searchlights stay.
5. `/legendary 4` on `/showcase`: frame time stays in the performance budget.

## 7. Later ideas (not decided)

| Idea | Tag | Rough cost |
| --- | --- | --- |
| Wave 1 creatures (D-038): 4 Rares, 2 Epics, a second Legendary | [Release] | 20 to 30 h |
| Guestbook (D-013) with a Star Wall and stars on the sidewalk for each star served | [Release] | 10 to 15 h |
| Stars attracted by your films and decor; a Mythic only comes to a well-rated cinema | [Release] | 6 to 10 h |
| Premiere Nights: a short server event with better star odds for everyone | [Release] | 8 to 12 h |
| Star Buzz bar that fills as you serve, hinting a star is near | [Release] | 4 to 6 h |
| A Secret tier (1 in 40,000), gold and diamond versions of each creature | [Post-release] | |
| Luck for Robux | Not at launch (Vision section 8) | |

> **DECISION (D-045, DECIDED 2026-12-07):** Mythic tier above Legendary (the
> Golden Pellicano, x50, 1 in 4,000); Legendary 1 in 400; no-star cap 1,000;
> a red carpet with flashes and searchlights when any star walks in.
