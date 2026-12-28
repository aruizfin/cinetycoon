# Audience reactions

**PROPOSED (D-064), [MVP] polish, pulled forward from [Release].** The
ordinary audience reacts to its film: at each film's big moments most of the
room laughs, gasps, boos, goes "aww" or cheers, and a few guests say it over
their heads; in most films one guest nods off and wakes with a start, and
someone spills their popcorn. Andres wants the game to be funny and will
judge that in his playtest. Client only: nothing is sent, saved or decided by
it. No save change.

Code: `src/shared/FilmMoments.luau` (when), `src/shared/Logic/CrowdReactions.luau`
(who and how, pure), `src/client/Controllers/AudienceController.luau` (acts
it out). Tests: `tests/FilmMoments.spec.luau`, `tests/CrowdReactions.spec.luau`.

Early look: `/mnt/project-files/audience-reactions/audience-reactions-preview.mp4`
(the game's own FilmMoments and CrowdReactions numbers drawn in a stand-in
room in a browser, not a Studio capture).

## 1. Why

- Claude's MVP gap list (2026-12-24, item 5,
  `/mnt/project-files/playtest-2026-12-24/MVP-GAPS.md`): during a film the
  room sat still, so the films (D-033) played to statues. The "Creature
  chaos" pillar (guests have personality: reactions, quirks, mess) had
  nothing for the Commons, who are most of every audience.
- D-028 said "during the film guests sit still (cheap NPCs, good for
  phones)". The reason was cost. This keeps the cost low by running only on
  each player's device, only near them and only for a few seconds per
  moment (section 6), so the "sit still" line can go. Everything else in
  D-028 stays: guests sit through the whole film, leave together and leave
  trash.

## 2. What players see

| Act | When | The pose (a few degrees to a few dozen) | Words over a head | Lasts | Share of the room |
| --- | --- | --- | --- | --- | --- |
| Laugh | a joke on screen | rocks back, hands to the belly, bouncing | HAHA, HA HA!, LOL, HEHEHE (rare: \*SNORT\*) | 1.6 s | 70% |
| Gasp | a scare or a surprise | jumps, recoils, both hands up | OOH!, WHOA!, EEK!, !! (rare: MY HEART!) | 1.5 s | 85% |
| Boo | a villain, a kiss | leans at the screen, shakes the head, an arm thrust at it | BOO!, BOOO!, NOOO! (rare: BOOOOOO) | 1.8 s | 60% |
| Aww | something sweet | tilts the head, hands to the heart, sways | AWW, AWWW!, SO CUTE (rare: \*SNIFF\*) | 2.0 s | 65% |
| Cheer | a win, a happy end | both arms up, pumping, bouncing | YAY!, WOO!, YEAH! (rare: ENCORE!) | 1.7 s | 75% |
| Doze | during a slow stretch | chin on the chest, head tipped, slumped, breathing | Z's drifting up every 1.6 s | until woken or the film ends | 1 guest (2 in The Last Usher) |
| Wake | a big moment | a jolt out of the doze: jump, arms flung out, looks round | !?, HUH?!, WHA-? | 1.4 s | the dozers |
| Spill | one moment a film | the popcorn hand flings up, then a look down at the lap | OOPS!, MY POPCORN! | 1.7 s | 1 guest holding popcorn |
| Can't see | every moment, a beat late | half up out of the seat, head turning this way and that, palms out | CAN'T SEE!, WHERE?! | 1.8 s | 1 guest whose seat faces away from the screen |

Each guest starts up to 0.25 s after the moment, so a room ripples instead
of moving as one. At most 3 guests say a word at a moment (2 on Effects:
Low), the nearest ones you can see, at least 6 studs apart, and never the
same word twice. One time in 8 a guest says the odd word out instead. Words
are the HUD's lettering (Nunito with a dark line round it), pop in, float up
and fade. A spill throws 14 popcorn kernels (6 on Low) out of the bucket:
they bounce off the seats and the floor and fade after 2.4 s.

## 3. The moments

Each moment matches something on the picture (a unit test checks that
something happens on screen within 0.6 s of it). Times are seconds into the
40 s film: the leader 0 to 2.4, the title 2.4 to 6, scenes 6 to 16, 16 to
26, 26 to 36, THE END 36 to 40.

| Film | Dozes at | Moments |
| --- | --- | --- |
| Popcorn Planet 3 | 13 | 11.0 gasp (the rocket roars past), 21.6 cheer + spill + wake (the ground pops, POP!), 29.8 laugh ("HI, EARTHLING!") |
| The Popcorn Heist | 13 | 11.0 gasp (the car stops, "THIS IS IT."), 22.0 cheer + wake (JACKPOT!), 32.0 laugh + spill ("STOP THAT POPCORN!") |
| Night of the Sticky Floor | 12 | 9.0 gasp (lightning), 21.0 laugh (SQUELCH!), 30.8 gasp + spill + wake (the ghost's BOO!), 34.6 laugh (the ghost giggles) |
| The Last Usher | 9 (2 guests) | 23.2 cheer ("SHOWTIME."), 30.5 gasp + spill (the showdown), 35.0 laugh (the cowboy hands over his ticket); the dozers sleep through it |
| Ciak Ciak in Space | 9 | 20.0 laugh + wake (CIAK! at a comet), 30.0 gasp + spill (it lands on the moon), 34.6 cheer (CIAK! CIAK! by its flag) |
| Love in Row F | 14 | 12.0 aww (hearts over the pier), 21.5 boo + spill (two heads lean together), 34.6 cheer (fireworks) |
| Revenge of the Nachos | nobody dozes | 12.0 gasp + spill (the nacho rises, CRUNCH!), 31.0 cheer (salsa from the sky), 34.0 boo ("TO BE CONTINUED?") |

The 7 films added by D-073 have 5 or 6 moments each (their jokes come
faster): [32-MORE-FILMS.md](32-MORE-FILMS.md) section 3.

Moments are at least 2.5 s apart and every reaction ends before THE END.
The film's sound (D-063, "Add sound and music") reads the same list for its
crowd sounds and the dip in the music under them.

## 4. Who reacts

- **The same guests on every screen.** Each client works it out from the
  show clock (the screen's ShowEpoch), the film the server picked for the
  show (ShowFilm0 / ShowFilm1, D-083), the screen's PlacedId,
  the show's number and each guest's id, through one hash
  (`CrowdReactions.chance`). Two players watching one room see the same
  guests laugh, the same words, the same spill.
- **Who watches which screen**: a seated guest (a person whose root is
  anchored, or a seated figure) watches the nearest screen in front of them
  whose picture faces them and isn't on a floor above. Creatures (the stars,
  and since D-094 the Rares and Epics) are left out: CreatureController
  poses them. So are guests on
  their way out (Vanishing) and guests hidden by the settings.
- **Guests who can't see**: a seat turned away from every screen still
  sells (Showtimes rule 3: the nearest screen on its floor), and the new
  player playtest (2026-12-24, finding 8) saw its guests watch the wall
  without a word. Now a guest sees their screen only when they face its
  picture's front within 70 degrees (not along it, edge on) and the way they
  face crosses the picture or an end of it is within 45 degrees of that
  (`CrowdReactions.sees`, flat on the floor). The others never laugh, doze
  or spill; at each of the film's moments one of them (the nearest you can
  see, another one each moment when there are several) stands half up,
  looks round and says CAN'T SEE! or WHERE?!, 0.35 s after the room. That
  word comes after a dozer's and a spiller's and before the room's, so a
  badly turned seat is easy to spot. A seat facing away from its own room
  but toward a screen in another room, through the walls, counts as seeing
  that one (rule 3 has no walls).
- **Movers**: the nearest reacting guests first, up to 24 a moment (10 on
  Low), within 130 studs of the camera.
- **Dozers**: picked when the film reaches its doze time, from the guests
  within 70 studs of the camera (anyone within 130 if nobody is that near),
  by the same hash. Walk in after the doze time and someone starts nodding
  off then, unless the wake is less than 1.5 s away. A dozer whose person
  turns into a seated figure (D-055) dozes on as the figure.
- **The spill**: the nearest guest holding popcorn you can see, never a
  dozer. The kernels fly up and forward over their lap, the same way on
  every client; the bucket stays in their hand.

## 5. How guests move

- **People** (drawn avatars): an offset on their joints each frame, on top
  of the sit animation: a lift at the root, lean and sway at the waist, the
  head at the neck, each arm at the shoulder. Written in
  `RunService.PreSimulation`, after the Animator, which is Roblox's way to
  layer procedural motion; skipped on frames the Animator is throttled. It
  finds the joints by the parts they join, so it works with Motor6Ds and
  with the avatar joint upgrade's AnimationConstraints. Clothes, hair and the
  held snack ride along on their welds. A guest who stands up (root no
  longer anchored) stops at once.
- **Seated figures** (D-055): the parts move, not joints. The upper body
  turns at the hips, the head at the neck (with any part named "Hair..."),
  each arm at its shoulder with the snack in that hand; the thighs, shins and
  feet stay put. All moving figures go in one `Workspace:BulkMoveTo` a
  frame, and each goes back exactly where it was when its act ends. If the
  server moves a figure meanwhile (its seat moved), it is left alone.
- A doze that a big moment interrupts turns into the wake in place, from the
  doze pose it was in, so there is no frame back at rest in between.
- If the frame step ever errors, every guest is let go, a warning is
  printed and reactions stop for the session: never a frozen pose.

## 6. Budget (phones)

| Cost | Limit |
| --- | --- |
| Screens followed | within 160 studs of the camera, not hidden by Other cinemas: Hide |
| Clock | 10 reads a second of each near screen's attributes; the room is counted once a second while its film is on |
| Per moment | one look through that plot's Guests folder; up to 24 guests moving for about 2 s (10 on Low) |
| Between moments | nothing runs a frame, except the 1 or 2 dozers |
| Words | 3 BillboardGuis a moment (2 on Low), drawn only within 80 studs |
| Kernels | 14 small balls for 2.4 s (6 on Low), this client's only |
| Server, network | nothing |

MicroProfiler label: `Audience`. Measured in Studio: see the test log.

## 7. Settings

- **Effects: Low**: 10 movers instead of 24, 2 words instead of 3, 6 kernels
  instead of 14.
- **Other cinemas: Hide**: a hidden cinema's screens aren't followed.

## 8. Hooks for the film's sound

Agreed with the "Add sound and music" thread (D-063). All local to each
client, set by AudienceController:

| Hook | What it says |
| --- | --- |
| Attribute `Audience` on each screen model (tag `CinemaScreen`) | how many guests watch it on this client, refreshed about once a second while its film is on; 0 while its doors are open, when it is beyond 160 studs, or hidden |
| Tag `Dozing` on a guest's model | the guest is asleep; removed when they wake or the film ends; moves to their seated figure if their person turns into one mid-nap |
| Tag `Spilling` on a guest's model | added at the spill, removed 1.6 s later |

## 9. Studio test plan

On a fresh test store (never PlayerData_v1). Log: docs/testing/, score row
in docs/FEATURE_SCORES.md.

1. A screen with a full room (a starter cinema with guests, then `/showcase`
   for a big room with seated figures). Watch one whole film of each kind
   you can catch: reactions start on the moment and match the picture.
2. People react through their joints and sit exactly as before afterwards
   (joint transforms back to the Animator's); figures react with their legs
   still and their parts back where they were, to 0.001 studs.
3. Words: at most 3, apart, different, readable at 20 to 60 studs.
4. A dozer: Z's, the `Dozing` tag, the wake at the right moment; a doze that
   runs to the film's end eases out.
5. The spill: kernels out of the bucket, bouncing, gone after about 2.8 s;
   the `Spilling` tag for 1.6 s.
6. A dozer caught by the person-to-figure swap keeps dozing as the figure.
7. Effects: Low and Other cinemas: Hide do what section 7 says.
7b. Seats turned sideways and backwards: their guests say CAN'T SEE! at the
   moments and never react with the room; a row facing the screen never does.
8. Cost: the `Audience` label in the MicroProfiler during a moment in a full
   room; `Audience` attribute counts against the room.
9. Andres: a phone, and two players seeing the same guests react.

## 10. Later

| Idea | Tag | Note |
| --- | --- | --- |
| A crowd sound per reaction and a sting at each moment | [MVP] | The sound thread (D-063), from this list and the hooks above |
| Our own reaction animations from the Animation Editor instead of code poses | [Release] | With D-018's own animations |
| Stars react too: the Pellicano honks at the ghost, claps CIAK! at a cheer | [Release] | CreatureController poses them |
| A guest throws popcorn at the screen at a boo; a guest who snores | [Release] | More gags once the playtest says which ones land |
| Reactions that follow the cinema's rating (a bored room in a dirty cinema) | [Release] | Needs the star rating |
