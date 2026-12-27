# Ciak Ciak Pellicano: the MVP Legendary

**Status: DECIDED (D-024, Andres), 2026-12-05.** Tag: [MVP]. The blocky version is
in code (`src/shared/Creatures/`); the Blender version is
[PELLICANO-BLENDER-BRIEF.md](PELLICANO-BLENDER-BRIEF.md).

![Ciak Ciak Pellicano, blocky version](img/pellicano-hero.png)

## 1. Why this one, not Il Grande Popcornasso

Both are in the Game Vision roster (section 6). The MVP ships one Legendary
(D-010, D-012), so pick the one that is cheapest to make great.

| | Ciak Ciak Pellicano | Il Grande Popcornasso |
| --- | --- | --- |
| Reads on a phone at 30 studs | Yes: a black-and-white striped box beak is a logo | Yes: tall neck |
| Fits avatar-sized seats and doors | Yes: 8 studs tall, sits like an avatar | No: a giraffe neck is 12+ studs, or it stops looking like a giraffe |
| Built-in "moment" for clips | The beak IS a clapperboard: "CIAK!" + slam on every sale, no new system | Its gag (blocks the screen for the row behind) needs a sightline system |
| Shared skeleton (one rig for all species) | Standard biped bird | Needs a long neck chain the other species don't use |
| Originality check (D-011) | No pelican or clapperboard character found in Italian brainrot lists or Steal a Brainrot | Steal a Brainrot already has a giraffe ("Girafa Celestre"); different gimmick, but closer |
| Verdict | **[MVP]** | [Release] candidate, if the neck gag becomes a feature |

## 2. Concept, name and lore

- **Ciak** is Italian for the film clapperboard and for the take number
  ("Ciak, si gira!" = "Mark, rolling!"). **Pellicano** is pelican, and it sounds
  like *pellicola*, film stock. Sing-song, pseudo-Italian, cinema-themed: our
  own take on the brainrot spirit, not a copy (D-011).
- **Personality:** a snobby film director. Serious eyebrows, a red beret, a
  gold film-reel medallion. It judges every film and pays like a producer.
- **Guestbook blurb** ([Release], D-013): *"Swallowed a director's clapperboard
  on an old Roman film set and never gave it back. Now every scene it walks
  into gets a CIAK!"*
- The slate on its beak reads **"SCENA 1 - CIAK 15"**: take 15, a wink at the
  x15 payout.

## 3. Silhouette and size

Three shapes, readable from far away: a **pear-shaped white body**, a **tall
neck and head under a red beret**, and a **long striped box beak** (black
slate below, striped clapper stick on top, orange hook at the tip).

![Turnaround: front, side, top](img/pellicano-turnaround.png)

| Measure | Value | Why |
| --- | --- | --- |
| Height | 7.95 studs (avatar: about 5) | Legendary = bigger than everyone, still fits doorways |
| Root centre | 3.2 studs up, HipHeight 2.2 | Same as the old 1.5x placeholder, so lines and seats line up |
| Width | 4 studs across the wings | Fits one seat (seats are 4 studs apart in build mode), so neighbours stay clear |
| Beak | 3.5 studs long, tip 5.35 studs in front of the root | Seated, it hangs over the head of the guest in front: a gag, not a bug |
| Seated | Body rests on the cushion: root 1.6 studs above it (GuestNpcs `SIT_HEIGHT`) | A test checks these numbers match |
| Parts | 45 Parts (44 + the root), 10 joints | One creature on screen at a time; fine on phones |

## 4. Colours

| Use | Hex | Note |
| --- | --- | --- |
| Feathers | `F5F3EC` | Warm white, not pure white, so the screen light shows shape |
| Chest and belly | `FFE7B8` | Cream plates break up the white body |
| Wings | `E6E8EC` | A cooler white |
| Flight feathers, slate, clapper | `1C1C21` | Near black |
| Clapper stripes, chalk writing | `F2F2F2` | |
| Legs, feet, beak hook | `FF8C28` | Orange, like a real pelican |
| Eye patch | `FFB347` | Bare skin round the eye; makes the eye readable on a white head |
| Beret | `C81E2D` | Director red |
| Medallion and chain | `FFC828` | Legendary gold, same as the nametag |

The **Golden Pellicano**, the Mythic (D-045), is this sheet in gold foil with
a glowing medallion; the black, chalk, eyes and beret stay. Its colours and
effects: [STAR-GUESTS.md](STAR-GUESTS.md) section 4.

## 5. Sounds

Sound IDs go in `src/shared/Creatures/CiakCiakPellicano.luau` (`sounds`). Empty
= silent. `tests/Sounds.spec.luau` checks every ID is well formed.

| Moment | What it sounds like | Creator Store search | Field | Picked (2026-12-05) | Tag |
| --- | --- | --- | --- | --- | --- |
| Arrival | 1 to 2 s brass fanfare ending in a proud goose honk | "fanfare short", "goose honk" | `arrival` | `9113438365` "Bike Horn Squeeze 2 (SFX)", a few toy-horn honks, 1.5 s | [MVP] |
| Served | One sharp wooden clap, like a real clapperboard | "clapperboard", "wood clap", "slate clap" | `snap` | `9120916820` "Wood Impacts 13 (SFX)", one wood-on-wood clunk, 0.9 s | [MVP] |
| Seated munching | Soft crunch | "popcorn crunch" | not wired yet | | [Release] |
| Walking | Wet flappy footsteps | "duck footsteps" | not wired yet | | [Release] |

Both picks are from the Pro Sound Effects library in the Creator Store (a
Roblox audio partner: free to use in any Roblox game), chosen by name and
length, not by ear. The library has no goose and no film slate, so these are
the closest: honks that read as "CIAK CIAK!" and a dry wooden clunk. Swap them
after the Studio test if they sound wrong; a custom recorded clap is a
[Release] upgrade.

Use Roblox-uploaded or clearly free-to-use sounds, under 2 seconds, no music
clips. The existing `Config.ServiceSounds.legendary` (coin burst, D-018) plays
at the same sale; the clap lands 0.36 s later, so the two layer instead of
clashing.

## 6. Arrival (spawn) effects [MVP]

Already in the game: the server-wide gold announcement and the gold glow and
LEGENDARY nametag. New in `CreatureController`, for players within 150 studs:

1. A gold **spotlight beam** drops from the sky onto it (3.4 s).
2. 40 **gold sparkles** burst from its chest.
3. **"CIAK CIAK!"** pops up above the nametag.
4. **Honk pose** (1.4 s): head up, beak open and fluttering, wings spread wide.
5. The arrival sound.

The red carpet that rolls out from the entrance came with D-045: a carpet,
camera flashes and searchlights for every star
([STAR-GUESTS.md](STAR-GUESTS.md) section 5). [Release] idea: a small camera
nudge for the cinema's owner.

## 7. Served effects: "CIAK!" [MVP]

When the snack sale lands (the D-018 flow), instead of the avatar cheer emote:

| Time | What happens |
| --- | --- |
| 0 to 0.18 s | The clapper stick (upper beak) swings open 43 degrees, the head tosses back |
| 0.18 to 0.30 s | Holds open: the anticipation |
| 0.36 s | **Slam.** Clap sound, chalk-dust puff from the beak tip, "CIAK!" pops at the beak, wings flare, tiny hop |
| 0.36 to 0.6 s | Small rebound, then back to normal |

The popcorn bucket goes into its right wingtip (the part named `RightHand`), so
the existing popcorn code works unchanged.

![Poses: walk, arrival, served, seated](img/pellicano-poses.png)

## 8. Behaviour

| Where | Behaviour | Tag |
| --- | --- | --- |
| In line | Slowly looks left and right (lingers at each side), breathes, tail wags | [MVP] |
| Walking | Waddle: body rolls side to side, short leg swings, head bobs, wings held out for balance; the body lifts just enough that the feet never go through the floor | [MVP] |
| Seated | Drops onto the cushion, legs forward over the edge, leans back, looks up at the screen; munches popcorn every 7 s | [MVP] |
| Demands | Same patience as everyone in the MVP (no extra system) | [MVP] |
| Favourites | Genre: Action. Snack: Nachos. Shorter patience | [Release] |
| Quirk: "Scoop" | After the film it scoops up the trash in its row (helps cleaning) and startles the neighbours | [Release], needs the cleaning system |
| Guestbook entry | Blurb above, gold frame | [Release] (D-013) |

## 9. Originality check (D-011)

Searched on 2026-12-05: "Ciak Ciak Pellicano" (no game or meme uses it), the
Italian brainrot character lists (no pelican, clapperboard, cinema or popcorn
character), and Steal a Brainrot's full list (no pelican or clapperboard; its
birds are a toucan and a flamingo, and it has a giraffe). Sources:
[Italian brainrot (Wikiwand)](https://www.wikiwand.com/en/articles/Italian_brainrot),
[All brainrots in Steal a Brainrot (Beebom)](https://beebom.com/all-brainrots-in-steal-a-brainrot/).
Search Roblox and TikTok again before launch: names spread fast.

## 10. How the blocky version works (code)

| File | What it does |
| --- | --- |
| `src/shared/Creatures/CiakCiakPellicano.luau` | The species sheet: every part, colour, joint and sound. Edit numbers here |
| `src/shared/Creatures/init.luau` | `Creatures.build(id)` turns a sheet into a Model: invisible HumanoidRootPart, Parts, a Motor6D per bone, a Weld per decoration, a Humanoid. Plus the hook points below |
| `src/shared/Logic/CreatureSpec.luau` | The shared skeleton and the rules every sheet must pass |
| `src/shared/Logic/CreaturePose.luau` | Idle, waddle, sit, Snap and Honk poses as plain maths (tested) |
| `src/client/Controllers/CreatureController.luau` | Animates every creature on each client and plays its sounds and effects |
| `tests/CreatureSpec.spec.luau`, `tests/CreaturePose.spec.luau` | Feet on the floor (standing, through a whole waddle, and while sitting down and standing up, also while its root is still lower than standing height), hinges in place, seat height matches GuestNpcs, poses sane |

Animation is procedural (code moves the joints every frame on each client), so
there are no Animation IDs to publish. Nothing here touches money: the server
still rolls rarity and pays in BoxOffice. In a game, type `/legendary` to
send one into your cinema.

### In the guest line (GuestNpcs)

A Legendary guest is the Pellicano or, since D-081 (PROPOSED), Muah Muah
Stellina: BoxOffice picks the species when it rolls the guest
(`Logic/SpeciesPick`; since D-103 the Pellicano only visits a cinema with 3
cinema stars, [STAR-GUESTS.md](STAR-GUESTS.md) section 7) and the
guest carries it. `src/server/Systems/GuestNpcs.luau` uses the hook points
like this:

| Where in GuestNpcs | What it does with a creature |
| --- | --- |
| `createModel` | The guest's `species` (D-081), else `Creatures.speciesFor(rarity)` picks one (nil for Common, and for Rare and Epic until they have creatures), `Creatures.build` builds it. If the build fails, the guest falls back to the big golden avatar, so no guest is ever lost |
| `decorate` | No `ScaleTo` (the pelican is built at Legendary size). Gold outline only, no gold tint, so its own colours show. LEGENDARY nametag and gold light as before |
| `spawnNpc` | Loads no avatar animations: `CreatureController` poses it on every client |
| `sit` | Sits at the model's `SitHeight` attribute (1.6 studs above the cushion), anchored; `CreatureController` reads the anchored root as "seated" |
| `onSale` | `Creatures.playServed(model)`: its sheet's served gag ("CIAK!"; Stellina's kiss, D-081) instead of the cheer emote. It stays at the counter until the gag ends (D-087), then the popcorn bucket (white with red bands, so it shows against the red seats) goes in its `RightHand` (right wingtip; on top of it, on a mesh with a `Palm` point there) |
| `refresh` (the lines) | Stands back by its beak: `Creatures.build` sets the model attributes `FrontReach` and `BackReach` (studs it sticks out in front of and behind its root), and the line gives it that much more room than a person, so the beak never pokes into the counter or the guest ahead. The guests behind it move back too. Every guest who reaches their line spot turns to face the guest ahead (`lineFacing`), so the Pellicano no longer stands sideways at the snack bar |

To add a species later: add its sheet to `SPECIES` and its rarity to
`BY_RARITY` in `src/shared/Creatures/init.luau`. GuestNpcs needs no change.

### See it in Studio on its own (the preview)

1. Press **Play**.
2. In the **Test** tab, switch the view to **Server** (Current: Server).
3. Paste in the command bar and press Enter:
   `require(game.ReplicatedStorage.Shared.Creatures).preview()`
4. Switch back to **Client** to watch. In 25 seconds the pelican arrives on
   the floor 14 studs in front of you (spotlight, sparkles, honk), waddles, snaps "CIAK!" twice, sits
   on a test seat, snaps again, then leaves and cleans up.
   `preview("GoldenPellicano")` does the same with the Mythic.

### Studio test checklist

- [ ] No red errors in Output during the preview
- [ ] It stands on the floor: feet touch, not floating or sinking
- [ ] It waddles while walking and looks around while standing
- [ ] Arrival: gold beam, gold sparkles, "CIAK CIAK!", wings spread
- [ ] Snap: beak opens, slams, white puff, "CIAK!" at the beak
- [ ] Seated: body on the cushion, legs forward, beak munches now and then
- [ ] The slate reads "CIAK!" on both sides
- [ ] Phone emulator: still smooth with the pelican on screen

> **DECISION (D-024, DECIDED 2026-12-05):** The MVP Legendary is Ciak Ciak Pellicano
> (pelican with a clapperboard beak, x15). It ships as a blocky Part-built
> model with code-driven animation; the Blender model replaces it when ready.
> Il Grande Popcornasso becomes a [Release] candidate.
