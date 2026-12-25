# Creature concept renders

Pictures of creature guests made straight from their species sheets, so a
concept can be looked at (and argued about) before anyone opens Studio or
Blender. Output: `docs/creatures/img/roster/<SpeciesId>.jpg` (a sheet per
creature: hero view, front, side, walk, seated and its gags) and `LINEUP.jpg`
(every creature to scale next to a 5-stud avatar).

- `concepts/*.luau`: concept species sheets, in exactly the format of
  `src/shared/Creatures/CiakCiakPellicano.luau`. Not in the game. To ship one,
  move its file into `src/shared/Creatures/` and list it in `init.luau`.
- `export.luau` (Lune): runs the checks every game creature must pass
  (`CreatureSpec.validate`, stands on the floor, tier height, at most 5.2
  studs wide, at most 80 parts, sits on the cushion, every hinge where its
  two parts meet, popcorn in `RightHand`: on its arm, or on the root when its
  hands are full), poses each sheet with
  `Logic/CreaturePose` and writes JSON. It exits with an error if a check fails.
- `poses.luau`: render-only poses for gags that have no code yet. When a
  concept becomes a game creature, its gag becomes a real CreaturePose action
  with these numbers as the peak.
- `render.js` (Node): builds every part and joint the way `Creatures/init.luau`
  does in Roblox (Motor6D and Weld maths) and renders with three.js.

## Run it

Needs Lune (as for the tests), Node 18+ and, once: `npm install` and
`npx playwright install chromium` in this folder. From the repo root:

```
lune run tools/creature-render/export -- build/creatures.json
node tools/creature-render/render.js build/creatures.json docs/creatures/img/roster
```

`build/` is ignored by Git. Nothing here is checked by CI (`tools/` is not in
the StyLua, Selene or luau-lsp runs) and nothing here ships in the game.
