# Game Vision: Cinema Tycoon (working name)

**Version 0.1 DRAFT, 2026-12-05.** This file is the design source of truth.
Anything marked **PROPOSED** is a recommendation waiting for the team's yes.
When the team confirms, change it to **DECIDED**, log it in
[DECISION_LOG.md](DECISION_LOG.md), and bump this file's version.

Research behind this draft: [Cinema Tycoon: Lessons from Restaurant Tycoon](https://claude.ai/artifact/EQ671sUACTDCt2CCkXsHK2).

## 1. Pitch

**PROPOSED:** Run a cinema for monsters. Cute, weird creatures queue for
tickets, demand snacks, react loudly to the film, and leave a mess. You start
behind the counter doing everything yourself, then hire staff and build your
dream multiplex.

Restaurant Tycoon taught us that the loop matters more than the theme. The
creatures are the twist that makes our game look different in a thumbnail and
gives us endless "new guest type" updates without new systems.

## 2. Design pillars

| Pillar | Means | Test for any new idea |
| --- | --- | --- |
| **Busy hands** | You are doing something useful within 10 seconds of joining | Does it add a satisfying action, or a menu? |
| **Your cinema** | Building and decorating is the long-term hook and the thing players show off | Does it give players something to build or show? |
| **Creature chaos** | Guests have personality: reactions, quirks, mess | Does it make guests feel alive, cheaply? |

If an idea does not serve a pillar, it waits.

## 3. Core loop (the 60 seconds that must be fun)

```text
Creatures queue -> sell ticket -> they order snacks -> serve popcorn/drinks
      ^                                                        |
      |                                                        v
 upgrade / build / hire  <-  cash  <-  film plays, rating  <-  they sit
                                         |
                                         v
                                 trash -> clean auditorium
```

Showtimes give natural rush hours: creatures arrive in waves before each
screening, and sit still during the film (cheap NPCs, good for phones).

## 4. MVP scope (what "first playable" means)

| Feature | Tag | Status |
| --- | --- | --- |
| Box office: sell tickets by hand | [MVP] | In code (greybox) |
| Snack bar: popcorn by hand | [MVP] | In code (greybox) |
| Upgrades bought with cash | [MVP] | In code |
| Safe saving (session lock, migrations, autosave) | [MVP] | In code |
| Creature guest NPCs (1 to 2 species, shared rig) | [MVP] | PROPOSED, see section 6 |
| 1 auditorium with a showtime timer, 1 more unlockable | [MVP] | Not started |
| Cleaning trash between showings | [MVP] | Not started |
| Grid building: seats and decor, saved | [MVP] | Not started |
| 3 staff types: cashier, snack worker, cleaner | [MVP] | Not started |
| Onboarding: name your cinema, first sale within 30 s | [MVP] | Not started |
| 2 to 3 convenience gamepasses (2x Cash, Auto Collect) | [MVP] | Not started |
| Mobile-first UI, tested on a phone weekly | [MVP] | Rule from day one |
| Star rating and cinema level unlocks | [Release] | |
| More creature species with preferences | [Release] | |
| Visiting other cinemas, likes, featured board | [Release] | |
| Offline earnings | [Release] | |
| Weekly update rhythm and short-form video | [Release] | |
| Premiere nights, celebrity creatures | [Post-release] | |
| Skill trees, film licensing, premium formats | [Post-release] | |
| Co-op ownership, roleplay as staff | [Post-release] | |
| Franchises | [Post-release] | |

**Scope rule:** nothing tagged [Release] or [Post-release] is built until every
[MVP] row is done and a playtest says the loop is fun.

## 5. Non-goals (we are NOT doing these)

- Real movie titles, posters, characters or trailers. Fictional films only.
- Paid access or a paid beta. We launch free.
- Pay-to-win: no paid luck, no subscription staff at launch.
- Realistic humans. Our guests are stylized creatures.
- A custom physics or vehicle system, combat, or PvP.

## 6. Creatures

**PROPOSED (waiting for Andres):** creatures are the **guests**.

| Where creatures could go | Fit with the core loop | Cost | Recommendation |
| --- | --- | --- | --- |
| **Guests** (each species = a customer type) | Direct: they are who you serve. Species = variety without new systems | 1 shared rig, 1 to 2 species for MVP | **[MVP]** |
| Staff (creature workers you hire) | Good, but staff need more animations (carry, sweep, serve) | High | [Release], reuse the guest rig |
| Mascot / player avatar costume | Cosmetic only | Low | [Post-release] or a gamepass |
| Collectible creatures (gacha) | Pulls focus from the cinema; pay-to-win risk | High | Not planned |

How species add depth later, with no new loop: each species has a favourite
genre, a favourite snack, a patience level and a quirk (slime species leaves
extra mess, shy species needs quiet seats, big species takes two seats).
That is [Release] content.

**Art rule that keeps this affordable:** every species uses **one shared
skeleton** (same bone names and proportions within a range), so one set of
animations (walk, idle, sit, eat, cheer, angry) works for all of them. A new
species is a new mesh and texture, not new animation work.

## 7. Art direction ("cool graphics" that run on phones)

**PROPOSED:** stylized, colourful low-poly with soft lighting. Think "toy
cinema at night": neon signs, warm lobby lights, dark auditoriums lit by the
screen.

Cool graphics on Roblox come from art direction and lighting, not polygon
count. Our budget and recipe are in [docs/03-ART-PIPELINE.md](docs/03-ART-PIPELINE.md).

## 8. Monetization (launch)

**PROPOSED:** 2 to 3 convenience gamepasses (2x Cash, Auto Collect, maybe a
VIP Lounge decor pack). The full game is playable free.

## 9. Open questions for the team

| Question | Recommendation |
| --- | --- |
| Final game name | Something searchable with "Tycoon", e.g. "Monster Cinema Tycoon" |
| Who does what (scripting, building/Blender, UI) | Fill in docs/02-STUDIO-PROCESS.md roles table |
| Creatures as guests? | Yes, see section 6 |
| Plot model | Shared server, about 6 plots, so visiting is built in |
| Hours per week per person, MVP target date | About 10 weeks part-time for the MVP above |
