# Cinema lighting

**Status: DECIDED (D-085), 2026-12-25** (Andres's card "Yes, choose and build
it", 08:55 UTC: "I'd go with the evening look: a warm sunset outside, a bright
lobby, screen rooms that dim during films, and build mode always bright. If
the pictures show another mood is clearly better, I'd take that one and tell
you why. I'd keep today's look as a setting in the code, so going back is one
small change."). Built in PR #91 and passed its Studio test, 7/10
([test log](testing/PR-091-cinema-lighting.md)).

![The same seats and the same film, before and after](img/lighting/before-after.jpg)

Andres, 2026-12-25 08:11 UTC: "I feel like cinema is mostly more dark. But I
don't know. What do you think?" The game had one look all day: a sunny
afternoon (PR 29). Cinema games on Roblox sell themselves at sunset or night,
with lit signs and dark screen rooms lit by the film (their thumbnails), but
they play in daylight, because players build and read prices all the time.

## 1. The moods we compared [MVP]

Real Studio pictures of the same starter cinema, four moods by four views:

![Four moods: today, evening, dusk, night](img/lighting/lighting-moods.jpg)

| Mood | Outside | Zoomed out (how you play) | Verdict |
| --- | --- | --- | --- |
| Today (sunny afternoon) | Bright, flat | Easy to read | Not "cinema"; rooms bright during films |
| **Evening (chosen)** | Warm low sun, long shadows, pink haze | Still easy to read | Cinema mood without hiding the game |
| Dusk | Purple sky, glow | The ground goes dark | Too dark to build in; phones suffer most |
| Night | Deep blue, the cinema is the bright spot | Hardest to read | Best thumbnail, worst to play |

The pictures don't make dusk or night clearly better: they look great in a
still and get hard to read from the zoomed-out camera, where players spend
their time. So the card's default stands: evening.

![Evening: playing, build mode, lowest graphics](img/lighting/evening-buildmode-lowgraphics.jpg)

## 2. What the player sees [MVP]

1. **Evening outside.** A warm sun about 11 degrees up, long shadows, a pink
   haze and warm clouds. The clock is 6.75 at latitude 41.73: the clock only
   places the sun, nobody sees it. It does not change during play.
2. **The lights go down for the film.** While a screen's film plays and you
   are in that screen's room, the room goes dark over 1.5 s: a dark ceiling
   appears over it, the light around you goes down, and the picture lights
   the seats in a soft blue-white. When the film ends, you walk out, you open
   build mode or you zoom out over the walls, the lights come up in 0.8 s.
   Seats, guests and the room stay easy to see.
3. **Build mode is always bright.** Opening build mode keeps the same sun
   but lifts the light and takes the orange out (0.5 s), so paint colours
   read as they did in the afternoon.
4. **Only you see it.** Lights down is drawn on your own screen: your
   friend in the lobby isn't in the dark, and a cinema whose film runs at
   another time stays lit.

## 3. How it works

| Part | Where | What |
| --- | --- | --- |
| The looks | `Logic/CinemaLight` (pure, unit tested) | `LOOKS.classic` (the afternoon, value for value) and `LOOKS.evening`; `ACTIVE` picks one |
| The island's light | `Systems/IslandGreybox` (server) | Sets Lighting, Atmosphere, Bloom, SunRays, the `IslandColor` colour correction and the clouds from `CinemaLight.active()` |
| Lights down and work light | `Controllers/CinemaLightController` (client; `tests/CinemaLightController.spec` runs it frame by frame in two starter cinemas) | Finds the room the player is in, mixes the light, shows the ceiling and the film's light |

**Going back to today's look** is one line: `CinemaLight.ACTIVE = "classic"`.
The island gets the afternoon again, and the client controller does nothing
(classic has no lights down and no work light).

**A room** is worked out from what the plot holds, as the server's showtimes
do: each seat (a Seating item, facing the picture) goes to the nearest
screen in front of it, on the screen's floor or on a balcony above it, up to
90 studs ahead and 16 studs past the picture's sides. The room's box is the
picture's width and its seats, out to the walls around them: a side wall up
to 16 studs past the seats, a wall behind the last row up to 24 (each once
its pieces cover half of that side, so doors are fine and a short piece by
the aisle isn't a wall). Where there is no wall, the box is padded: 12 studs
at the sides, 6 past the last row. So the aisles are in the room, and the
lobby, both lines and the corridor behind a wall are not: the unit tests check
every square of the starter and the showcase cinema. A screen with no seats
has no room. The ceiling sits 0.7 studs over the room's highest wall or
screen top, at least 14.5 studs over its top floor (as in the starter: a
balcony has no walls of its own, and your camera hangs above you there too)
and under the next floor's slab.

**Why a ceiling.** Rooms have no roofs. Tested in Studio: dimming the light
alone leaves the room lit by the sky, and an invisible roof casts no shadow
(parts hidden with LocalTransparencyModifier cast none, and a black
ForceField one gives a weak shadow). Only a solid ceiling seen from under it
makes the room dark. So the ceiling (and a skirt down each side to 8 studs
over the floor, so a low sun can't slip in over a wall) exists only while
your camera is under it: zoom out over the walls and it vanishes at once,
while the light comes back up.

**You count, not your camera.** The camera hangs about 13 studs behind your
character. Measured in the starter room (Studio, 2026-12-25): standing in the
middle rows, it is already past the last row. So the lights follow where you
stand, and the ceiling reaches 18 studs past the room on every side, over the
camera too. Its edges and its height have 2 studs of slack before the
lights go down and 0.3 before they come up, so a camera moving along an edge
doesn't blink.

**Values** (tuned in Studio, 2026-12-25):

| | Classic | Evening | Build mode (work light) | Lights down |
| --- | --- | --- | --- | --- |
| Sun (Brightness) | 2.2 | 2.3 | 2.6 | x0.52 |
| Sun colour (ColorShift_Top) | 255, 236, 214 | 255, 168, 108 | 255, 236, 214 | same |
| Sky light (OutdoorAmbient) | 146, 140, 160 | 146, 122, 150 | 156, 152, 164 | 72% to black |
| Ambient | 78, 74, 92 | 84, 70, 98 | 92, 88, 102 | 60% to black |
| Exposure | 0 | 0 | +0.15 | -0.96 |
| Sky box light (EnvironmentDiffuse / Specular) | 1 / 1 | 1 / 1 | 1 / 1 | x0.16 / x0.4 |
| Tint, saturation, contrast | 255, 251, 244; 0.12; 0.06 | 255, 234, 216; 0.16; 0.1 | as classic | same |
| Haze, glare (Atmosphere) | 1.2, 0.1 | 2, 0.45 | 1.3, 0.2 | same |
| Bloom (intensity / size / threshold) | 0.7 / 24 / 1.5 | 0.7 / 24 / 1.8 | as evening | same |
| Projector beam | full | full | full | x0.3 |

The film's light: a SurfaceLight on the picture, brightness 1.4 when the
lights are all the way down, angle 85, colour 210, 200, 255. It reaches 1.36
times as far as the room is deep: 34 studs in the starter, 60 (the most a
Roblox light reaches) in a room 44 studs deep or more. The ceiling: colour 26,
20, 36, 0.8 studs thick.

**Budget.** At most one SurfaceLight and five parts, on your screen only.
The rooms of the plot you are on are worked out every 2 s, the room you are
in every 0.2 s; Lighting is written only while the light changes.
MicroProfiler label "CinemaLight".

## 4. Known limits and next steps

- **The sun is on one side for every plot.** The plots face the plaza from
  all round it, so a low sun lights half of the cinemas' fronts and backlights
  the rest, whatever time we pick. Plot 1 (the first one filled) is front-lit.
  [Release]: if backlit fronts read badly in playtests, warm lights on the
  front of each lot.
- **A real phone is not checked.** The lowest graphics setting in Studio
  stays readable (no shadows or glow, the room still goes dark). Check on a
  phone in the phone hour.
- **Lights down needs the camera under the ceiling.** A player who looks
  from high above, or zoomed far out, sees the room lit: from there a ceiling
  would be a lid. At the normal zoom, in the starter room and on a balcony,
  the ceiling goes once the camera looks down by 40 degrees, and comes back
  at 30.
- **Very deep rooms.** The film's light ends 60 studs from the picture, so
  past about 30 cells a room's back is black during a film. The showcase's
  deepest room (59 studs, with a balcony) is still readable.
- **The moment itself** [Release]: a soft chime as the lights go down and a
  "Shhh!" from a guest or two (the audience reactions of D-064) would make it
  a small event every show.
- **Roofs** [Release]: a real roof item would make rooms dark for everyone
  and from outside, and would need a see-through view in build mode.
- **Dusk and night** [Post-release]: a day-night cycle with lit windows and
  street lamps is a bigger job (the town's windows and lamps need light, and
  every star and paint look would need a second tuning).
- **Thumbnails** (D-075): 1 to 3 were shot in the afternoon. Roblox wants
  thumbnails that show the game as it is: reshoot them in the evening before
  they go up. The key art shows the evening since PR #95.
- **A hand-built map** brings its own Lighting; build mode's work light and
  lights down still work on top of it, tuned for the evening.

## 5. What was retuned for it

Looked at in Studio on a test save ([log](testing/PR-091-cinema-lighting.md)),
in the evening, in a room with the lights down and under build mode's light:

| What | Change | Why |
| --- | --- | --- |
| Bloom | 0.85 / 28 / 1.35 as first built, now 0.7 / 24 / 1.8 | In the low sun the cream walls glowed; now only lamps, neon and stars do |
| The projector's beam | A third of its light while the lights are down (`CinemaLight.BEAM`), fading with them | It was made for daylight rooms: from close by in the dark it washed out the film and the wall behind it, at half its light too |
| The film's light | Reaches further in deeper rooms, 34 to 60 studs (it was 34 in all) | On the showcase's balcony, and at the back of its deepest room, seats and guests were black |
| The ceiling over a balcony | 14.5 studs over it, as in the starter (it was 10) | With the camera at its usual angle it was over the ceiling, so the lights stayed up |
| The Legendary's projector light (D-047) | None | Its spot at 8, 5 and 3.5 looked almost the same on its white head with the lights up, and in the dark room 8 reads best |
| The Mythic's gold, the rarity head lights | None | They read as the brightest guests in the dark room, which is the point |
| Star Paint finishes (D-059) | None | Neon, gold foil, glass and hologram read in all three lights |

A Legendary and a Mythic in neighbouring seats glow into each other with the
lights up. That is rare enough to leave.
