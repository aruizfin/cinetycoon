# Onboarding: the first minutes

**Status: DECIDED (D-029), 2026-12-05 (Andres).** Built on the branch
`feature/onboarding` (on top of the HUD branch) and tested in Studio, 6/10
(docs/FEATURE_SCORES.md).
Part of step 9 of the plan in [02-STUDIO-PROCESS.md](02-STUDIO-PROCESS.md):
"onboarding (first sale in 30 s)". Fills in half of the Game Vision row
"Onboarding: name your cinema, first sale within 30 s"; naming your cinema
waits for the next save change (section 4).

**Amended by D-100 (DECIDED, 2026-12-27):** Andres played it and could not
follow it: "you want me to show me how to build while there's also, I have to
clean and I have to do a lot of things". So each job is now done a few times
before the next one comes, cleaning comes before the first upgrade (the order
in which the cinema itself brings them), and the HUD's buttons appear when
their step does. The tables below are the new guide;
[37-EARLY-GAME.md](37-EARLY-GAME.md) has the whole first half hour.

## 1. What a new player sees [MVP]

A small card at the bottom centre of the screen says what to do next, one
step at a time: **Step 1 of 5 · 2/3** on a red tag (how many of the three are
done), a one-line hint, and a **Skip** button. A hand bobs over the thing to
use (over the top of it: above a booth's roof, since the hand is drawn on top
of everything), and a gold line on the floor runs from your feet to it, so you
can find it when it is behind the camera. Each step ends when you have done
it often enough: the card flashes green and shows the next one.

The screen starts with your cash and the settings gear and nothing else. The
UPGRADES and BUILD buttons come in with their step; STAFF, SHOP and the stars
chip come later ([37-EARLY-GAME.md](37-EARLY-GAME.md), "Buttons come in one at
a time").

| Step | The card says (once you can do it) | While you can't yet | Ends when |
| --- | --- | --- | --- |
| 1. Sell 3 tickets | A guest is waiting! Press Sell ticket at your ticket booth. | Walk to your ticket booth. Your first guest is on the way! (After the first: Well done! Stay at your booth: the next guest is on the way.) | You sold 3 tickets |
| 2. Serve 2 snacks | Your guest wants popcorn: hold Serve popcorn at your snack bar. | Keep selling tickets. Soon a guest will want popcorn too. | You served 2 orders |
| 3. Clean 3 seats | Guests left trash! Hold Clean on a seat: nobody sits on trash. | When the film ends, guests leave trash. Keep selling until then. | You cleaned 3 seats |
| 4. Buy an upgrade | You can afford an upgrade! Press Upgrades and buy one. | Keep selling! Your first upgrade costs $30. | You buy any upgrade or hire anyone |
| 5. Build | You can afford a new seat! Press Build and add one. | Keep selling! Your next buy is a new seat, for $50. | You leave build mode again |

**The hand never points at nothing.** While a step has to wait (no order yet,
not enough cash), the hand leads to the work there is: a guest at the booth
first, then an order, then a seat with trash (`Tutorial.target`).

**The first guests help.** The first one sets off 3 seconds after you join;
the first three only want a ticket; then every guest orders popcorn until two
orders are served, so step 2 never waits on luck (`Config.Crowd`,
`Logic/Crowd`).

Then: **All done!** "You're running a cinema! Your next goal is up top,
under your cash." for 6 seconds, shown once build mode is closed again,
and the NEXT GOAL chip pops in under the cash at the same moment: the
chain of goals that carries on from here (D-054,
[24-GOALS.md](24-GOALS.md)). (Until D-054 it said "Hire help in Staff to
make it run itself.") While build mode or a panel is open the card stays
hidden, the last step's card too, and opening one while "All done!" is up
ends it early. Build mode opens on the Seating tab, so step 5 lands where
seats are (it opened on Counters until D-054).

Timing with the starter cinema, measured with a bot that plays like a
newcomer ([37-EARLY-GAME.md](37-EARLY-GAME.md)): first ticket at 0:13, first
popcorn at 0:53, first seat cleaned at 1:17 (the first film ends at 1:15),
first upgrade at 1:28, first new seat at 2:38. A guest comes every 12
seconds or so. Until D-100 it was one every 6, the first upgrade came before
the first seat with trash, and the guide was over at 1:40 with all three jobs
waiting at once.

## 2. The rules (D-029, DECIDED)

| # | Rule | Why |
| --- | --- | --- |
| 1 | The guide starts for a save that has never sold a ticket (`stats.ticketsSold == 0`). The server sets the Player attribute `TutorialRun`; every new number starts it again from step 1 (the `/tutorial` dev command). | No save change: the stack's saves stay v3, and older code kicks newer saves. A player who sold a ticket already knows the first step. |
| 2 | One step at a time, in order, each done a few times (3 tickets, 2 snacks, 3 seats: `Tutorial.NEEDED`, D-100). A step counts only when the server confirms it happened (the sale and clean effects name who did it; upgrade levels go up). Doing a later step early counts, and hiring the staff for a job during the guide counts as that job. | The guide never says "done" for something that did not happen, and never asks for something you already did. |
| 3 | Hints name the prompt players see ("Sell ticket", "Clean"), never a key. | The same words work on a phone (tap), a PC (E or click) and a gamepad. |
| 4 | It never blocks: no locked camera, no locked buttons, Skip at any time. It steps back while build mode or a panel is open, and the card takes no taps except Skip (a thumb on it still moves the character). One exception to "it never moves the camera": as the cleaning step starts (step 3 since D-100; the upgrade step before), the camera turns once toward your screen (0.8 s, only when it looks more than 45 degrees away, not in first person; you can still turn it while it happens), because it began where step 2 left the camera, a wall filling half the view (Claude's playtest of 2026-12-24, finding 6; `Tutorial.LOOK_AT_SCREEN`, empty it to turn this off). | New players learn by doing; a guide that locks the game turns the first minute into homework. |
| 5 | It only points. Nothing in it changes money, guests or rules. | The server stays the only judge (Game Vision section 7); the guide is cosmetic. |

## 3. How it is built

| Part | Where | What it does |
| --- | --- | --- |
| Steps and hints | `src/shared/Logic/Tutorial.luau` (pure, 21 unit tests) | The 5 steps, how often each is done, both hints for each (70 characters at most, to fit a phone), what the hand points at meanwhile, which step is next, Skip |
| Start | `src/server/Systems/Onboarding.luau` | Sets `TutorialRun` on load when the save has sold no ticket; `Onboarding.restart(player)` for `/tutorial` |
| The guide | `src/client/Controllers/TutorialController.luau` | The card, the hand and the floor line, listening to `ServiceFx`, `CleanFx`, `Upgrade_<id>` attributes and build mode |
| HUD pointer | `HudController.guide(step, ready)`, `HudController.point(name)`, `HudController.canAffordUpgrade()` | Brings a step's button in (`Logic/HudReveal`, D-100); a hand bobbing next to a rail button; whether the Upgrades red dot is on |

The card is a ScreenGui at DisplayOrder 4: over the HUD and panels (1 to 3),
under toasts and the Legendary banner (5 and 6). It sits at the bottom centre,
which only the build catalog uses, and the guide (card and hands) hides
while build mode or a panel is open, to the very end.

## 4. Not in this branch

| What | Tag | Why not now |
| --- | --- | --- |
| Name your cinema | [MVP] | Built by D-058 ([27-CINEMA-NAMES.md](27-CINEMA-NAMES.md), save v15): not at first join, so nothing blocks the first sale; the first NEXT GOAL after the guide ("Name your cinema", +$50) opens a naming card, Roblox's text filter runs on the server, and SETTINGS > CINEMA NAME renames it. |
| Remembering the guide across a rejoin | [MVP] | Also needs the save. Today a player who leaves after step 1 does not get the guide again (they sold a ticket). |
| A sound for each step done | [MVP] | Picked by ear with the toast chime and the Legendary fanfare. |
| Funnel analytics: where new players stop | [MVP], playtest phase | Roblox's onboarding funnel (`AnalyticsService:LogOnboardingFunnelStepEvent`, server only, published games only) would show how many new players reach each step. The server can see steps 1 to 4 itself; step 5 needs build mode to tell it. Worth adding before the closed playtest (step 10 of the plan). |
| Voice-over, a guide character, a cutscene | [Post-release] | Text and pointers are what the genre uses; a character costs art time the MVP doesn't have. |

## 5. Testing

Studio steps: `/mnt/project-files/onboarding/STUDIO-TEST-onboarding.md`
(the log goes to `docs/testing/` when the PR opens). On a save that already
sold tickets, `/tutorial` starts the guide again.

Expected score: **6/10**. The first minute is where most new players quit,
and the guide gets them to a sale, an upgrade, a clean and build mode by
doing each one. Held back by emoji pointers and text instead of a character
or sound, and by not remembering progress across a rejoin.

## 6. Decision

```text
DECISION (D-029, DECIDED 2026-12-05): New players get a 5-step guide (sell a ticket,
serve popcorn, buy an upgrade, clean a seat, open build mode) that points at
each thing, ends each step only when the server confirms it, never blocks and
can be skipped. Starts for saves with no ticket sold; no save change.
```

```text
DECISION (D-100, DECIDED 2026-12-27), the guide's part: each job is learned by
doing it a few times before the next one comes: 3 tickets, 2 snacks, 3 seats,
then the first upgrade, then build mode. The Upgrades and Build buttons come in
with their step. While a step waits, the hand points at the work there is.
```
