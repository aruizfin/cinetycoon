# Feature scores

One scoreboard for the whole game. Rule from Andres (2026-12-05, D-026): every
feature is tested in Studio, gets a written test log in
[docs/testing/](testing/README.md), and gets an **honest score from 1 to 10 for
how much it helps make the game good and popular**, with a one-line reason.

Claude scores each feature after its Studio test; Andres can overrule any
score. Low scores are useful: they show where the next hour of work pays off
most.

## Scoreboard

| PR | Feature | Score | Why | What would raise it | Log |
| --- | --- | --- | --- | --- | --- |
| [#1](https://github.com/aruizfin/cinetycoon/pull/1) | Player plots, guest rarity, avatar guests | **6/10** | The base everything else needs, plus the first shareable moment (the server-wide Legendary banner), but not fun on its own yet | The Legendary as a real creature instead of a gold-painted person | [PR-001](testing/PR-001-plots-and-guests.md) |
| [#3](https://github.com/aruizfin/cinetycoon/pull/3) | Service animations and effects on every sale | **6/10** | Every sale now feels like a reward, but there are no sounds yet and the emotes are generic | 3 sound IDs in `Config.ServiceSounds` (cash register, popcorn pop, fanfare): the cheapest point in the game | [PR-003](testing/PR-003-service-feel.md) |
| [#4](https://github.com/aruizfin/cinetycoon/pull/4) | Land you can expand | **5/10** | The start of the "build your own cinema" hook, but bought land has no use until build mode | Build mode: about 8/10 once players can fill their land | [PR-004](testing/PR-004-land.md) |
| [#7](https://github.com/aruizfin/cinetycoon/pull/7) | Save on shutdown fix | **4/10** | Invisible to players, but it prevents lost progress and lock-outs that would hurt ratings | Nothing: a must-have, scored low for fun on purpose | [PR-007](testing/PR-007-save-on-shutdown.md) |
| [#9](https://github.com/aruizfin/cinetycoon/pull/9) | Ciak Ciak Pellicano, the blocky Legendary stand-in | **5/10** | A funny, readable Legendary with a real arrival moment, but players can't meet it yet (not wired into the guest line) and it has no sounds | Wire it into the guest line and add the "CIAK!" clap sound: about 7 to 8, the most shareable thing in the game so far | [PR-009](testing/PR-009-pellicano.md) |
| [#11](https://github.com/aruizfin/cinetycoon/pull/11) | Build mode: players build their own cinema | **7/10** | The "build your own cinema" hook finally exists and building is what raises income, but the controls are rough placeholders and guests still walk through what you build | The real build mode UI, item art and guest pathfinding (PR #14): about 8 or 9 | [PR-011](testing/PR-011-build-mode.md) |
| [#12](https://github.com/aruizfin/cinetycoon/pull/12) | Ciak Ciak Pellicano is every Legendary guest | **6/10** | The Legendary moment now happens in your own cinema with the real creature, but it's silent until the sound PR | The "CIAK!" clap and honk sounds (PR #13): about 7 or 8 | [PR-012](testing/PR-012-pellicano-guests.md) |
| [#13](https://github.com/aruizfin/cinetycoon/pull/13) | Sale sounds, and the Pellicano honks and claps | **6/10** | Every sale now sounds like money and the Pellicano honks and claps, but the rare sounds start about 0.3 s late (the clap lands after the slam) and nobody has listened to them yet | Keep one preloaded Sound per ID so every sound plays on time, make the arrival honk audible from the counters, and a listen by Andres: about 7 | [PR-013](testing/PR-013-service-sounds.md) |
| [#14](https://github.com/aruizfin/cinetycoon/pull/14) | Guests walk around what players build, and through doorways | **6/10** | Guests now walk around what you build and through doorways, and walled-in seats get a clear warning, so a built cinema behaves like a real one; but every guest's arm passes through the doorway post, and it adds no new fun by itself | Have the build UI point at unreachable seats: about 7. Since round 2 guests walk into doorways cleanly; on the way out from nearby seats, and in 1-cell gaps, arms still catch the walls (known limits) | [PR-014](testing/PR-014-guest-paths.md) |
| [#16](https://github.com/aruizfin/cinetycoon/pull/16) | Showtimes and cleaning | **7/10** | The cinema now has a rhythm (doors open, film, everyone out together, trash, clean, SOLD OUT) that keeps your hands busy between sales; held back because cleaning will grow into a chore without a cleaner (the late-cleaning fix passed its re-check) | A cleaner to hire (`feature/staff`), tested in Studio: about 8 | [Showtimes](testing/PR-016-showtimes.md) |
| [#17](https://github.com/aruizfin/cinetycoon/pull/17) | Staff: hire and train a cashier, a snack worker and a cleaner | **7/10** | Watching your cinema run itself is the tycoon payoff, and it runs exactly to the planned numbers with workers you can see; held back by placeholder people who only point, and a cleaner who crosses the room in build order instead of cleaning the nearest seat. The cleaner lifts showtimes and cleaning to 8/10 | A nearest-seat route for the cleaner, a real hand-over and wipe animation, and a small "hired!" moment: about 8. Re-checked on `feature/hud` @ `416c60d`: the nearest-seat route and the end-of-walk fix pass, and the HUD adds "Cashier hired!"; the hand-over and wipe animation is what's left | [Staff](testing/PR-017-staff.md) |
| [#18](https://github.com/aruizfin/cinetycoon/pull/18) | HUD: cash pill, left rail, Upgrades panel, toasts, Legendary banner, counter bubbles | **6/10** | The HUD is how progress feels (cash counting up with a pop, a red dot that says you can buy something, an Upgrades panel that says what each level earns, a banner for the Legendary), and it frees the bottom of the screen; held back by emoji icons, no sounds yet, and Roblox's chat window covering the Build button on PC | Icon art, the chime, buzz and fanfare, the rail moved clear of the chat, and a phone check: about 7 | [HUD](testing/PR-018-hud.md) |
| [#19](https://github.com/aruizfin/cinetycoon/pull/19) | Onboarding: the 5-step new-player guide | **6/10** | The guide gets a new player to a sale, a popcorn, an upgrade, a clean and build mode by doing each one, with a clear card, a hand and a gold line to follow, and hints that change the moment you can act; held back by the card left over the build catalog at the end, emoji pointers, no sounds, and on PC the Build button it points at is half under Roblox's chat window | Hide the card in build mode at the end, the rail clear of the chat, a sound per step, and remembering progress: about 7 | [Onboarding](testing/PR-019-onboarding.md) |
| [#20](https://github.com/aruizfin/cinetycoon/pull/20) | Build mode UI slice 1: the build camera | **6/10** | Building is the core of the game, and you can now see your whole cinema from above and move around it smoothly, with no prompts going off by mistake; held back by your character walking off while you pan with WASD, and the catalog and action bar still being placeholders | Hold the character still in build mode and land the catalog slice: about 7. Re-checked on `6d9198c`: the character now holds still while you pan (R1 passes) | [Build camera](testing/PR-020-build-ui-camera.md) |
| [#20](https://github.com/aruizfin/cinetycoon/pull/20) | Build mode UI slice 2: the catalog drawer and cards | **6/10** | The catalog now reads like a real game's build menu (big tabs, cards with a picture, name and price) and shows what stops you before you try (a red price, "1/1", "📍 10 tiles"), with one clear line when you tap; held back by emoji pictures, the placeholder action bar, and a phone layout nobody has checked yet | Item pictures and the new action bar: about 7. Re-checked on `02fba95`: notes sit under the top bar, ribbons no longer hide the emoji, the hint stays while placing, and the new action bar passed the placing test; item pictures and the phone check are what's left | [Catalog](testing/PR-020-build-ui-catalog.md) |
| [#20](https://github.com/aruizfin/cinetycoon/pull/20) | Build mode UI slices 3, 4a, 4b: placing and the action bar, land from above, warnings that stay | **6/10** (placing 7, land 5, warnings 6) | Placing now behaves like a real builder (the ghost starts in view, PLACE lights only when legal, red says why, selling asks first so a double tap can't sell) and a walled-in cinema says what's cut off until it's fixed; held back by land price tags that can't be clicked and crowd the top of the screen, and no pop or sound when things land | Make the tags clickable (`billboard.Active = true`) and keep far ones from piling up, then a pop and a sound: about 7. Re-checked on `02fba95`, `da3f769` and `78eb3ca`: the tags open their question (also with a ghost out), far tags no longer overlap or sit under the HUD, the catalog or the action bar, a gold pop marks what you place, move or turn, and the ghost goes back to where you aimed on the way to ROTATE (also across the bar's gaps); land now about 6 to 7, overall close to 7, with sounds still to come | [Placing](testing/PR-020-build-ui-placing.md) |
| [#21](https://github.com/aruizfin/cinetycoon/pull/21) | Build catalog (33 items) and paint | **7/10** | Building is the core of the game, and it is now a real builder: 8 seat kinds that guests really sit in, 10 wall pieces, big floors and free paint with a preview, so a cinema can look like its owner's; held back by greybox models, emoji card pictures, no paint sound and a phone layout nobody has checked yet | Card pictures (one Studio shot per item), a paint sound and a phone check: about 8 | [Build catalog](testing/PR-021-build-catalog.md) |
| [#22](https://github.com/aruizfin/cinetycoon/pull/22) | Performance check: why the game felt laggy (no game change) | **2/10** | Players notice nothing, because no game code changed; it shows the game already holds 60 fps with a full cinema, that the lag was Studio drawing 15 fps in the background, and it sets the budget that keeps the island map and bigger cinemas smooth | A phone test and a 6-player test against the budget, then a cheaper guest so a 4-screen cinema can look full without slowing phones (that work gets its own score) | [Performance](testing/PR-022-performance-check.md) |
| [#25](https://github.com/aruizfin/cinetycoon/pull/25) | City island map: 6 cinemas on big lots around a plaza, a town, a beach and the sea (D-034) | **6/10** | The first thing players see is now a place, a city island with a plaza, streets of shops and a beach instead of a grey baseplate, built for bigger cinemas and cheap to draw (776 parts), and every plot works turned; held back by greybox art (boxes in flat colours), big empty lots around small cinemas, and a town with nobody in it | The team's art pass over the greybox (real shop fronts, street furniture, lighting with a clearer Atmosphere) and something alive in town: about 7. Bigger cinemas filling their lots at Release: about 8 | [City island](testing/PR-025-city-island-map.md) |

Plans have nothing to play, so they get no score:
[#2](https://github.com/aruizfin/cinetycoon/pull/2) (build your own cinema,
land, service feel), [#5](https://github.com/aruizfin/cinetycoon/pull/5) (UI),
[#6](https://github.com/aruizfin/cinetycoon/pull/6) (economy) and
[#15](https://github.com/aruizfin/cinetycoon/pull/15) (showtimes and cleaning).
The features they describe are scored when they are built.

## What the score means

The score judges the feature **as it is when tested**, against the design
pillars in [GAME_VISION.md](../GAME_VISION.md): Busy hands, Your cinema,
Creature chaos. A feature that only becomes fun later says so in its log.

| Score | Meaning |
| --- | --- |
| 1 to 3 | Players would not notice it, or it barely changes the fun |
| 4 to 6 | Needed or nice, but not a reason to play, stay or share |
| 7 to 8 | A real reason players enjoy the game, stay longer or come back |
| 9 to 10 | A hook that makes the game stand out or gets clipped and shared |

## Rules

- One row per tested PR. When a later PR changes a feature (build mode makes
  land useful, for example), add a new row for that PR and keep the old one,
  so the trend stays visible.
- The "Why" and the score are copied word for word into the PR description.
