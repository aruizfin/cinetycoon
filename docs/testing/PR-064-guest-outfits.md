# PR #64: Guests wear real outfits

| | |
| --- | --- |
| PR | [#64](https://github.com/aruizfin/cinetycoon/pull/64) |
| Follows | Item 2 of the MVP gap list (2026-12-24): `Config.GuestOutfits` had empty lists, so every Common guest was a bald figure in two flat colours. Andres's card "Yes, use these 30" (2026-12-24 02:39 UTC) picked the items |
| Code tested | `claude/project-thread-5e4y4l`: first `a597385`, then the fixes in `681e894`; 5 scripts (`Config`, `Logic/Audience`, `Systems/GuestNpcs`, `Systems/SeatedFigures`, `Systems/Staff`), no new scripts. On top of main `0b0de1d` + PR 62 `9b47ee0` (the build Studio held at the handover) |
| Decision | D-062 ([docs/28-GUEST-OUTFITS.md](../28-GUEST-OUTFITS.md)). No save change |
| Approval | Andres's card "Test, then show me first" (2026-12-24 02:39 UTC): test on a test store, show him the lineup and the score, no merge before his next yes |
| Tested | 2026-12-24 04:31 to 05:25 UTC, by Claude, solo, two Plays, on the new test store `PlayerData_outfits1` (never `PlayerData_v1`) |
| Result | **Pass after fixes.** The first Play found 5 problems (faces don't show, one hair's texture is gone from Roblox, two hairs over the triangle limit, figures painted too dark, the figure's hair cap read as a hat); all fixed in `681e894` and re-checked in the second Play |
| Score | **7/10**: the crowd now looks like Roblox players in every screenshot, and a guest who turns into a seated figure keeps their colours and hair; held back because the items are plain free basics, every guest wears the same default face, and figures are blocks that carry colours rather than prints |

## Checks

| # | Step | Pass when | Result |
| --- | --- | --- | --- |
| 1 | Copy the 5 scripts; point `PlayerData` at `PlayerData_outfits1` | Every script equal by length and checksum | **Pass.** At the handover Studio held 119 scripts, listing hash 599921488 (main + PR 62 on the empty `PlayerData_playtest3`), as the coordinator said. After the copy and the store switch: 119 scripts, 3733980025, as computed from git. Both stores had 0 keys. The fixes (`681e894`) went in the same way: 119 scripts, 3494945480 |
| 2 | Lineup: every look dressed | Every item loads, clothes sit right, shorts show bare shins, every hair on the head | **Pass after fixes.** First Play: 11 looks (each of the 10 hairs, 1 bald; shirts, trousers, faces and skin tones cycling so all 30 items show) all dressed, but the 4 classic faces never showed (below) and Brown Hair came out black. Second Play: 12 looks (10 hairs, bald, and one in plain colours) all dressed, 1 accessory each where they have hair, shorts with bare shins, every hair on the head (pictures 14 to 19) |
| 3 | Hair cost: each hair, guest with and without it | Under 2,000 triangles close up each, average under about 1,000 in view | **Pass after swaps.** Measured with `Stats.SceneTriangleCount`, 45 frames per state, camera 6 studs away under the head looking up at the sky (so hiding the hair can't uncover anything behind it). Colorful Braids 2,462 and Orange Beanie 2,222 were over: swapped for the spares Cool Side Shave 600 and Lavender Updo 1,073. The final 10: 590 to 1,978, average 1,092 (about 980 a guest, with 1 in 10 bald). At 45 studs the counts were the same: Roblox doesn't lower these meshes' detail at tycoon distance |
| 4 | Full cinema: `/showcase`, `/staff 10` | Under 200k triangles in view | **Over, but not from this PR.** With the first hair set, a wide view of the 4-screen showcase (20 people, 30 figures) drew 340k to 371k triangles, of which guests' hair 29.5k and figures' hair 8.8k; the "one cinema" view 295k to 307k, of which hair 24.7k. The scene without any guest is about 185k, so the showcase is near the 200k one-cinema budget before anyone walks in. With the final set: 324k in a wide view (20 people, 14 figures), guests' hair 14.7k (16 hairs, about 920 each), figures' hair 1.3k. Hair is about 5% of a busy view. Turning off hair shadows saved only 2.9k of 22k, so it wasn't pursued |
| 5 | The swap from person to figure | Same colours (torso, arms, legs, feet, hair) | **Pass after fixes.** First Play: the catalog colours made every figure about a third too dark next to its person (front and back, the same in every channel: the figure parts are lit like the clothes, so the catalog colour is not what the clothes look like in the game). Each item's figure colour was re-matched from screenshots of guests wearing it, front and back. Second Play: the lineup's 12 people and figures match (pictures 14 to 19), and in the real rooms 5 of 5 swaps watched kept the hair, with the figure's torso in the matched shirt colour. There is no blink: the person stays until each client hides it as the figure arrives (PR 57) |
| 6 | Figures close up, each hair shape | The hair sits on the head; nothing floats or sinks | **Pass after a redesign.** The planned flat cap on top read as a hat (or a hot dog) from every side. It is now a shell: the head's own round shape (a cylinder lying ear to ear), 1.28 by 1.3 by 1.3 against the head's 1.2, set 0.12 up and 0.12 back, so it covers the top, back and sides and the face shows from the eyebrows down. Long hair adds a panel down the back of the head to the shoulders. About 110 triangles, 12 more for the panel (pictures 9, 10, 15, 17, 19) |
| 7 | Plain fallback | The guest and their figure come in plain colours | **Pass for the look; the trigger can't be forced from Studio.** Roblox doesn't refuse a bad item: a hair's id given as a shirt, and an id that is no asset at all, both dressed anyway (with a log line). So the fallback only runs when the whole build throws (Roblox's avatar service down), which a bad id in Config can't fake, so that step of the plan was dropped. Look 12 of the lineup was built the plain way: the person and their figure match (green top, purple legs, skin arms, no hair; picture 19) |
| 8 | Hire staff (`/staff 10`) | Uniform colours and hair | **Pass.** Cashier, Snack worker and Cleaner each wear a hair from the list over their uniform colours (picture 21). Staff no longer get a face (below) |
| 9 | Output | No game errors | **Pass after the swap.** First Play: Brown Hair logged "rbxassetid://81504106 ... Request asset was not found" once per guest wearing it. Second Play: no game errors; the only lines were from the deliberate bad-id check in step 7 |
| 10 | Reactions (PR 62) move hair and clothes | Figures' hair moves with their heads | **Pass.** At a gasp in "Revenge of the Nachos" (room 4), 7 of 10 figures' heads moved (up to 0.88 studs); sampled every frame for 5 s, no hair shell or long-hair panel drifted from its head by more than 0.0001 studs or 0.06 degrees. People's hair is welded to their heads and their clothes are pictures on their body, so both move with them. Cheer picture: 20 |
| 11 | Leave Studio | The build with PR 64 on the empty `PlayerData_playtest3`, Edit mode | **Done.** 119 scripts, listing hash 687757748 (main `0b0de1d` + PR 62 `9b47ee0` + PR 64 `681e894`), store `PlayerData_playtest3` (0 keys before), Edit mode, unsaved; kit pieces cleared |
| 12 | Phone (the Vision's 40 guests), 2 players | | Andres's |

Pictures: `/mnt/project-files/guest-outfits/screens/` (never in the repo).
01 to 08 are the first Play (the lineup with the old colours and the flat cap,
the classic face that wouldn't sit on the new head), 09 and 10 the flat cap
against the shell, 11 and 12 the colours re-matched, 13 the spare hairs,
14 to 19 the final lineup front and back, 20 a room cheering, 21 the staff.

## What the test changed (681e894)

| Found | Change |
| --- | --- |
| Roblox's default R15 head is now a dynamic head: its face is part of the head's own texture, and a classic face (`HumanoidDescription.Face`) doesn't show on it. A classic face decal stuck on it came out misplaced | The 4 faces are out of the list (26 items, not 30). Guests keep the default head's face; figures keep Roblox's classic smile; staff get hair only |
| Brown Hair (62234425): its texture is gone from Roblox; it showed black and logged an error per wearer | Swapped for the spare Brown Charmer Hair (1,980 triangles, loads clean) |
| Colorful Braids 2,462 and Orange Beanie 2,222 triangles | Swapped for the spares Cool Side Shave (600) and Lavender Updo (1,073) |
| Figures about a third too dark next to their person | Every shirt, trouser, shoe and hair colour re-matched in the game's light; Beautiful You Jeans are long trousers on a figure (the denim reaches below the knee) |
| The flat hair cap read as a hat | The hair shell (step 6) |

All 4 spares were checked in Roblox's catalog: made by Roblox, free, on
sale, asset type 41. Local checks on `681e894`: StyLua, luau-lsp (both
solvers), Selene, 1,267 Lune tests pass.

## Problems and rough edges

- **Faces.** Every person wears the default head's neutral face, and a
  figure smiles the classic smile, so the face changes at the swap. From the
  tycoon camera faces are a few pixels and figures are mostly seen from
  behind, so it's minor. [Release]: faces through dynamic heads (heads with
  their own expression) if the phone test leaves room.
- **Free basics.** No hats, glasses or trendy pieces: the crowd looks like
  new Roblox accounts. [Release]: a second accessory on some guests if the
  phone test shows room.
- **Figures carry colours, not prints.** A pizza on a shirt or a plaid
  pattern becomes one colour on a figure. From the usual camera it reads fine.
- **The showcase is over the triangle budget before guests arrive** (about
  185k of the 200k one-cinema budget empty, 324k to 371k in a wide view).
  Hair adds about 5%. A performance pass on the building side is worth a
  look before launch (docs/15); not this PR's.
- **The plain fallback can't be tested end to end** without Roblox's avatar
  service failing; its look was checked.
- **Stand-ins (PR 44) and figures.** When a seen guest walks off as an unseen
  one, its figure keeps the look of the person who sat (`npc.look`), so the
  swap matches. If that figure is ever rebuilt later from the guest's id, it
  would switch to that guest's own outfit. Rare (a seat moved or hidden and
  shown again); noted, not changed.

## Score

**7/10.** The crowd finally looks like Roblox players instead of test
dummies, in every screenshot and every minute of play, and a guest who turns
into a seated figure keeps their colours and hair. Held back because the
items are plain free basics, every guest wears the same default face, and
figures are blocks that carry colours rather than prints. What would raise
it: faces with some variety on people and figures alike, a hat on a few
guests, and Andres's 40-guest phone test coming back smooth.
