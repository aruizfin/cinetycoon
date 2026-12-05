# Decision Log

One entry per settled decision. Never delete an entry: if we change our mind,
add a new entry that says which one it replaces. This is how we avoid
re-arguing the same thing in three weeks.

**Status:** PROPOSED (waiting for the team) / DECIDED / REPLACED by D-xxx

| ID | Date | Decision | Why | Status |
| --- | --- | --- | --- | --- |
| D-001 | 2026-12-05 | MVP = box office + 1 snack bar + 1 to 2 auditoriums + cleaning, 3 staff types, grid building, safe saves, 2 to 3 convenience passes. Everything else waits. | A small team that copies Restaurant Tycoon 3's feature list never ships. | PROPOSED |
| D-002 | 2026-12-05 | Fictional films only; mobile-first UI; launch free (no paid access). | Real film IP gets games taken down; most players are on phones; paid access needs an existing fan base. | PROPOSED |
| D-003 | 2026-12-05 | Workflow: group-owned experience, Team Create, Studio Script Sync + Git/GitHub for code. Rojo is NOT used for syncing (its project file exists only for CI type checks). | Builders need live Team Create; Rojo makes files the source of truth, which fights Team Create. Script Sync gives code history without that conflict. | PROPOSED |
| D-004 | 2026-12-05 | Code architecture: one `Main` Script per side, everything else ModuleScripts booted in a fixed order (init, then start); rules and math as pure modules in `shared/Logic` with unit tests run in CI by Lune. | Predictable load order, no `_G`, and the riskiest code (money, saves) is tested automatically. | PROPOSED |
| D-005 | 2026-12-05 | Saves: our own `PlayerData` module (UpdateAsync, session lock, autosave, BindToClose, versioned schema with migrations). Kick on load failure, never play on a blank profile. Revisit before [Release]: two-server rejoin test, or switch to ProfileStore. | Small, readable, and its lock rules are unit tested; ProfileStore stays the fallback if testing shows problems. | PROPOSED |
| D-006 | 2026-12-05 | Client entry is a Script with RunContext = Client in ReplicatedStorage, not a LocalScript in StarterPlayerScripts. | That is what Script Sync's `.client.luau` creates, and Client-RunContext scripts in Starter folders can run twice. | PROPOSED |
| D-007 | 2026-12-05 | Creatures are the guests ("cinema for monsters"). MVP: 1 to 2 species on one shared rig. Creature staff [Release]. | Makes the game stand out, and new species become cheap content updates. | REPLACED by D-010 |
| D-008 | 2026-12-05 | Art pipeline: Blender, export FBX, Roblox 3D Importer. One shared creature skeleton; max 1024 px textures; creature meshes under 5,000 triangles. | Animations are reused across species; phones stay smooth. | PROPOSED |
| D-009 | 2026-12-05 | Team is 2 generalists, not 3 specialists: whoever is working does any task. Ownership is per task (the Issue's assignee), not per role. Only one person holds the "code seat" (Script Sync on) at a time. | Matches how Andres and his friend actually work, and avoids two Script Sync sessions overwriting each other. | DECIDED 2026-12-05 (Andres) |
| D-010 | 2026-12-05 | Core = Restaurant Tycoon structure in a cinema. Every guest is a creature with a rarity tier (Common, Rare, Epic, Legendary) rolled by the server; higher tiers pay more (x1, x2, x5, x15). MVP: Common + 1 Legendary; Rare and Epic at [Release]. Replaces D-007. | Andres's twist; a lottery moment every showtime with no new loop, and Legendaries are shareable clips. | DECIDED 2026-12-05 (Andres); Common look amended by D-012 |
| D-011 | 2026-12-05 | Original creatures only: no Italian brainrot characters, no creatures from Steal a Brainrot, Steal an Egg or other games. Same absurd spirit, our own cinema-themed designs and names. | Trademark and copyright complaints get Roblox games taken down. | DECIDED 2026-12-05 (Andres) |
| D-012 | 2026-12-05 | Common guests are Roblox-avatar people (R15, random outfits from a curated Marketplace list), not creatures. Only Rare, Epic and Legendary guests are creatures. MVP creature work = 1 Legendary. Amends D-010. | Saves 10+ Blender hours, and Legendaries stand out more against a normal crowd. | DECIDED 2026-12-05 (Andres) |
| D-013 | 2026-12-05 | Creature Guestbook (collect every species you have served, reward per tier) moves from [Post-release] to [Release]. | Gives Rare to Legendary guests a goal beyond cash; completing a collection is the core reward loop in creature games like Steal an Egg. Cheap: a list of species in the save plus one UI page. | PROPOSED |
| D-014 | 2026-12-05 | Every feature arrives as a Pull Request with Studio test steps. Andres switches to the branch in GitHub Desktop, tests it in Studio, and merges it if it works. Nothing goes to `main` without that test. | Andres's job is prompting, reviewing and testing; a PR per feature gives one clear thing to test and an easy undo. | DECIDED 2026-12-05 (Andres) |
| D-015 | 2026-12-05 | Shared servers with 6 cinema plots, one per player; server size (Max Players) = 6. | Restaurant Tycoon's structure (Restaurant Tycoon 3 also has 6 plots): you see other cinemas, so visiting is built in, and 6 keeps NPC counts phone-friendly. | PROPOSED |
| D-016 | 2026-12-05 | Not a button tycoon: each player builds their own cinema layout (counters, seats, screens, walls, decor) on their own plot, and buys more land with in-game cash to expand it, like Restaurant Tycoon 3 and Retail Tycoon 2. Build mode and land expansion are core [MVP]. | Building is the long-term hook and the thing players show off; it is what makes Restaurant Tycoon 3 and Retail Tycoon 2 last. | DECIDED 2026-12-05 (Andres) |
| D-017 | 2026-12-05 | MVP build scope: one floor, 2-stud grid, 90 degree rotation, about 20 items; 4 x 4 land tiles of 32 x 32 studs, start on 2 x 2 with a starter cinema; exactly 1 ticket booth and 1 snack bar (movable, not sellable); server validates every placement. Floors, paint, inventory and copy tool are [Release]. | Ships the core of building fast and keeps the money loop unbreakable; each cut item is content we can add later without redoing the system. | PROPOSED |
| D-018 | 2026-12-05 | Every sale gets feedback [MVP]: hand-over animation, ticket or popcorn bucket goes to the guest (who carries the popcorn to their seat), floating "+$", sound; Legendary gets a gold burst and fanfare. Popcorn is a short hold (about 0.5 s). MVP uses Roblox's built-in emotes; our own animations are [Release]. The server confirms the sale, then clients play the effects. | Andres asked for it: the core action has to feel good from the first minute ("Busy hands"). | DECIDED 2026-12-05 (Andres; details by Claude, tuned in playtests) |

## How to add an entry

1. Next free ID.
2. One sentence for the decision, one for the why.
3. If it changes the design, update GAME_VISION.md in the same Pull Request.
