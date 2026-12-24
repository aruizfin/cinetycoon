# PR #64: Guests wear real outfits

| | |
| --- | --- |
| PR | [#64](https://github.com/aruizfin/cinetycoon/pull/64) |
| Follows | Item 2 of the MVP gap list (2026-12-24): `Config.GuestOutfits` had empty lists, so every Common guest was a bald figure in two flat colours. Andres's card "Yes, use these 30" (2026-12-24 02:39 UTC) picked the items |
| Code to test | `claude/project-thread-5e4y4l`: main `0b0de1d` plus 5 scripts (`Config`, `Logic/Audience`, `Systems/GuestNpcs`, `Systems/SeatedFigures`, `Systems/Staff`), no new scripts |
| Decision | D-062 ([docs/28-GUEST-OUTFITS.md](../28-GUEST-OUTFITS.md)). No save change |
| Approval | Andres's card "Test, then show me first" (2026-12-24 02:39 UTC): test on a test store, show him the lineup and the score, no merge before his next yes |
| Tested | Not yet: waiting for the Studio handover |
| Result | |
| Score | |
| Expected score | 7/10: the crowd finally looks like Roblox players instead of test dummies, in every screenshot and every minute of play; held back because the items are plain free basics (no hats, nothing trendy), seated figures show colours rather than prints, and the hair's phone cost is still to be measured |

## Plan

How it will be checked:

- **Code and save.** List every script (Studio's starting point noted at the
  handover), copy in the 5 scripts and check each by length and checksum,
  then point `PlayerData` at the new test store `PlayerData_outfits1` (never
  `PlayerData_v1`).
- **A busy cinema.** `/showcase` (4 screens, 96 seats) with `/staff 10`
  after a warm-up, so guests are drawn and figures fill the rooms.
- **Hair cost.** For each of the 10 hairs: a guest wearing it, and the same
  guest bald, close up and from the tycoon camera, with
  `Stats.SceneTriangleCount` averaged over 45 to 60 frames, the camera held
  by a RenderStep binding (studio-mcp-driving notes).
- **Pictures.** A lineup of guests, a full room, and each swap from a person
  to a figure, in `/mnt/project-files/guest-outfits/screens/` (never in the
  repo). The plot's sign and Andres's avatar stay out of frame.

| # | Step | Pass when | Result |
| --- | --- | --- | --- |
| 1 | Copy the 5 scripts; point `PlayerData` at `PlayerData_outfits1` | Every script equal by length and checksum | |
| 2 | Lineup: guests coming in to `/showcase` | Every item loads (no "could not dress" warning), clothes sit right, shorts show bare shins, every hair on the head | |
| 3 | Hair cost: each of the 10 hairs | Under 2,000 triangles close up each, average under about 1,000 in view; else swap for a spare | |
| 4 | Full cinema: `/staff 10`, rooms filling | Under 200k triangles in view; frame time as in PR 57 (our scripts about 0.15 ms client, 0.10 ms server) | |
| 5 | The swap from person to figure | Same colours (torso, arms, legs, feet, hair) and face; no blink | |
| 6 | Figures close up, each hair shape | The cap sits on the head and the long-hair panel behind it; nothing floats or sinks | |
| 7 | Plain fallback: a bad shirt id in Studio only | The guest and their figure in plain colours, one warning; the id put back | |
| 8 | Hire staff | Uniform colours, a face and hair | |
| 9 | Output | No game errors | |
| 10 | Put Studio back as found | Byte-exact, its store, Edit mode | |
| 11 | Phone (the Vision's 40 guests), 2 players | Andres's | |
