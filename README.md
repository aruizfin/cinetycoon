# Cinema Tycoon (working name)

A Roblox cinema tycoon in the style of Restaurant Tycoon, made by a team of 2 (Andres and a friend), both generalists.
Sell tickets, serve popcorn, keep the auditoriums clean, hire staff, and grow
from one screen into a multiplex.

**New here? Read in this order:**

1. [GAME_VISION.md](GAME_VISION.md): what we are making, and what we are NOT making.
2. [docs/01-GETTING-STARTED.md](docs/01-GETTING-STARTED.md): set up Studio, Team Create, Git and Blender.
3. [docs/02-STUDIO-PROCESS.md](docs/02-STUDIO-PROCESS.md): how we work each week, test, and track bugs.
4. [docs/03-ART-PIPELINE.md](docs/03-ART-PIPELINE.md): Blender to Roblox, creatures, graphics.
5. [docs/04-BUILDING-A-PLOT.md](docs/04-BUILDING-A-PLOT.md): what the map must contain so the code finds it.
6. [docs/05-UI.md](docs/05-UI.md): the UI plan (HUD, build mode, shop, settings), mobile-first.
7. [docs/06-BUILD-ITEMS.md](docs/06-BUILD-ITEMS.md): the art contract for everything players place in build mode.
8. [docs/07-SHOWTIMES.md](docs/07-SHOWTIMES.md): the showtimes and cleaning plan (DECIDED, D-028).
9. [docs/14-UI-STYLE.md](docs/14-UI-STYLE.md): the UI look ("Prop Cupboard", D-104) and the rules for new UI code.

Records we keep up to date:

| File | What goes in it | Who updates it |
| --- | --- | --- |
| [GAME_VISION.md](GAME_VISION.md) | The design source of truth | Designer, after a decision |
| [DECISION_LOG.md](DECISION_LOG.md) | Every settled decision, with date and reason | Whoever made the decision |
| [CHANGELOG.md](CHANGELOG.md) | What changed in each build players see | Whoever merges the change |
| [docs/FEATURE_SCORES.md](docs/FEATURE_SCORES.md) | One honest 1 to 10 score per feature, with the reason | Whoever tests the feature |
| [docs/testing/](docs/testing/README.md) | A test log for every feature PR | Whoever tests the feature |
| GitHub Issues | Bugs and ideas | Anyone |
| [Google Drive folder](https://drive.google.com/drive/folders/1TUfICKCJCiGsHO9CDvnmysoaFq2WDmuq) | Blender files, images, playtest videos, weekly place backups (not code, not docs) | Anyone; shared by Andres |

## What is in the code right now

A working first loop on an empty Baseplate: a greybox city island appears
(6 cinema plots around a plaza, town streets, a beach and the sea; D-034) and
each player gets their own plot, with a starter cinema. Guests (Roblox-avatar
people) walk into the ticket line, you press **E** to sell tickets and serve
popcorn, they sit and watch the film, then leave. Each guest has a rarity
rolled by the server; a Legendary pays x15 and is announced to the whole
server. You buy land with cash and **build your own cinema** in build mode
(press **B** or the Build button on the left): seats bring guests, screens make room for
more seats, and the lobby you leave free sets how long the line can be.
Upgrades are bought with cash, and progress (layout included) saves safely.

```text
src/
├── shared/                 -> ReplicatedStorage > Shared   (server + client can read)
│   ├── Config.luau            all tunable numbers (prices, timers, upgrades)
│   ├── BuildCatalog.luau      everything you can build: prices, sizes, limits, the starter cinema
│   ├── Creatures/             creature guests: species sheets + the blocky model builder
│   │   ├── init.luau             build(), speciesFor(), playAction(), Studio preview()
│   │   ├── CiakCiakPellicano.luau  the MVP Legendary (docs/creatures/)
│   │   └── ...                     a sheet each: 2 more Legendaries, 2 Mythics, 2 Rares, 2 Epics
│   └── Logic/                 PURE rules, no Roblox APIs, unit tested
│       ├── Economy.luau          prices, upgrade costs, safe money math
│       ├── GuestQueue.luau       guest line and snack orders
│       ├── Rarity.luau           weighted rarity roll (Common to Legendary)
│       ├── PayoutText.luau       the "+$75 (x15)" text after a sale
│       ├── Format.luau           cash as the HUD shows it ("12,450", "124.5K")
│       ├── UpgradeRows.luau      what the Upgrades panel shows, in what order
│       ├── IconAtlas.luau        UI icon names: atlas cells, uploaded image ids, icon per item
│       ├── Skin.luau             the pieces the UI is dressed in: where each is on its picture, what never stretches
│       ├── Tutorial.luau         the new-player guide's steps and hints
│       ├── Slots.luau            first free plot or seat
│       ├── LandGrid.luau         land tiles: what you own, what you can buy, prices
│       ├── BuildGrid.luau        build mode rules: what fits where, lines, seats, limits
│       ├── BuildView.luau        build mode's maths: camera, grabbing and dragging the ghost, the land grid
│       ├── CatalogCards.luau     what each build catalog card says: price, badge, why not
│       ├── GuestPath.luau        how guests find their way around what players build
│       ├── IslandLayout.luau     where everything on the island map goes: lots, roads, town (D-034)
│       ├── Showtimes.luau        shows, seats, tickets and trash for each screen (D-028)
│       ├── StaffWork.luau        how fast hired staff work (D-022)
│       ├── WalkPace.luau         walk or run, and how fast the legs move for a walker's speed
│       ├── CreatureSpec.luau     the shared creature skeleton + species sheet rules
│       ├── CreaturePose.luau     creature idle, waddle, sit, "CIAK!" snap poses
│       ├── PhotoStop.luau        a star's stop for its photo: the clock, the moves, the score
│       ├── Photos.luau           the photos you have: frames, signature, appeal
│       ├── ProfileSchema.luau    save format + migrations
│       ├── SessionLock.luau      who owns a save right now
│       └── RateLimiter.luau      anti-spam cooldowns
├── server/                 -> ServerScriptService > Server
│   ├── Main.server.luau       boots every system in order
│   └── Systems/
│       ├── PlayerData.luau       the ONLY code that touches DataStores
│       ├── Cash.luau             the ONLY way money changes
│       ├── Remotes.luau          every RemoteEvent, in one list
│       ├── Upgrades.luau         buy upgrades and hire or train staff (secure remote example)
│       ├── Greybox.luau          the greybox island for an empty place: 6 plots on their lots
│       ├── IslandGreybox.luau    the island's scenery: grass, plaza, roads, town, beach, sea
│       ├── Plots.luau            gives each player a cinema plot
│       ├── Land.luau             land tiles and FOR SALE signs on each plot
│       ├── Build.luau            build mode: place, move, sell; saves and draws the cinema
│       ├── BuildItems.luau       the 3D model of each build item (art, or a grey stand-in)
│       ├── BoxOffice.luau        ticket and snack counters, payouts by rarity
│       ├── Shows.luau            runs each screen's shows: who sits where, SOLD OUT
│       ├── Cleaning.luau         trash on seats and hold-E cleaning
│       ├── Staff.luau            hired staff: cashier, snack worker, cleaner
│       ├── GuestNpcs.luau        draws guests as avatars walking the lines
│       ├── Onboarding.luau       starts the new-player guide (TutorialRun attribute)
│       ├── Photos.luau           a star's stop on the red carpet and the photos you take of it (D-103)
│       └── DevCommands.luau      /cash /setcash /guests /rare /epic /legendary /photo /skip /staff /tutorial /resetdata
└── client/                 -> ReplicatedStorage > Client
    ├── Main.client.luau       boots client controllers (RunContext = Client)
    ├── SoundBank.luau         every sale and creature sound, loaded once
    ├── Ui/                    UI building blocks (docs/05-UI.md section 10)
    │   ├── Theme.luau            the Prop Cupboard look: colours, which piece means what, fonts, timings
    │   ├── Kit.luau              keys, toys, tags, bars, panels, signs, icons, bulbs; press, pop, shake
    │   ├── Panels.luau           one panel open at a time
    │   ├── UpgradesPanel.luau    the Upgrades panel: counters and staff
    │   ├── CatalogDrawer.luau    build mode's catalog: tabs and a row of cards
    │   └── ActionBar.luau        build mode's buttons: PLACE, MOVE, ROTATE, SELL, CANCEL
    └── Controllers/
        ├── HudController.luau           the cash ticket, the left rail (Build, Upgrades, Staff, Shop)
        ├── ToastController.luau         toasts, sticky warnings, the Legendary banner and chat line
        ├── CounterBubbleController.luau "3 waiting" over your counters
        ├── PlotPromptController.luau    hides counter and land prompts on other plots
        ├── ServiceFxController.luau     sale effects: ticket, popcorn, "+$", gold burst
        ├── ShowController.luau          screen countdowns, NOW SHOWING, the SOLD OUT sign
        ├── BuildController.luau         build mode: catalog, ghost, action bar, requests to the server
        ├── BuildCamera.luau             the build camera: fly in, pan, zoom, turn; character and prompts off
        ├── BuildLand.luau               build mode's land: the grid, price tags on land for sale
        ├── BuildFx.luau                 build mode's pop when an item lands or land is bought
        ├── CreatureController.luau      animates creature guests, arrival and "CIAK!" effects
        ├── PhotoController.luau         a star's photo: the invitation, the camera, the card (D-103)
        ├── StarWallController.luau      the photos on every Star Wall
        ├── RedCarpetController.luau     the red carpet in the street and its crowd
        ├── StaffAnimationController.luau  staff stride and idle: when they move on screen, at the pace of their speed
        └── TutorialController.luau      the new-player guide: hint card, hand and floor line
tests/                      unit tests, run with `lune run tests/run` (PlayerData.spec runs the real
                            save code against a fake DataStore: loads, leaves, server hops, shutdown)
art/hud/                    the UI's icons and pieces in 3D: the Blender tools and the pieces' picture
art/icons/                  the UI's icon pictures, and the older flat icons with the tools that draw them
```

## The rules of this codebase

1. Every script starts with `--!strict`.
2. **The server decides everything.** The client shows things and sends
   requests. Money, prices, progress and saves are never trusted from a client.
3. One Script per side (`Main`); everything else is a ModuleScript.
4. Rules and math go in `shared/Logic` as pure functions with tests.
5. Only `PlayerData` touches DataStores. Change the save format only with a
   migration and a test (see `ProfileSchema.luau`).
6. Every change goes through a Pull Request with green CI.

## Checks (run before you push; CI runs them too)

```bash
rokit install              # once: installs the pinned tools from rokit.toml
stylua src tests           # format
selene src                 # lint
lune run tests/run         # unit tests
```

## Dev commands (Studio, or allowlisted UserIds in live servers)

| Chat command | Effect |
| --- | --- |
| `/cash 500` | Add 500 cash |
| `/guests 10` | Add 10 guests to your line |
| `/rare`, `/epic` | Add a Rare or an Epic guest to your line (`/rare 2 opossum`: how many, and any part of its name) |
| `/legendary` | Add a Legendary guest to your line (`/legendary 3` for three) |
| `/photo` | A star stops on your red carpet for its photo (`/photo stellina`, `/photo diamond`); `/photo all`, `/photo visits 3`, `/photo none` change your photos |
| `/resetdata` | Reset your save to a new player |
