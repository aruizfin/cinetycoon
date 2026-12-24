# PR #73: The real Pellicano's texture: white under it, fetched at join

| | |
| --- | --- |
| PR | [#73](https://github.com/aruizfin/cinetycoon/pull/73) |
| Follows | PR #70 (the real Pellicano, D-066) and an Output line seen in the PR #71 Studio test: "ContentId: rbxassetid://85688487839388 failed due to: No asset content representation found while do_not_fallback_to_baseline is set to true" (the Pellicano's texture). The question was whether players could see an untextured Pellicano, and whether the blocky fallback covers it (it covers only a mesh the server can't load) |
| Code tested | `claude/project-thread-zkdveo` @ `9e7daf6` (main `0ed747b` + this PR): `Controllers/CreatureController`, `Creatures` (init), `Logic/CreatureSpec`. Studio held main `0ed747b` + PR #71 (`b17da2d`) + PR #72 (`ae2ec32`) + those 3 scripts, byte for byte: 128 scripts, listing hash 744460447 with `PlayerData_pellicano3`. PRs #71 and #72 touch none of the 3 scripts |
| Decision | None (a fix inside D-066). No save change, no new remote, no uploads |
| Tested | 2026-12-24, 22:13 to 22:19 UTC, in Studio on Andres's laptop over MCP: fresh test store `PlayerData_pellicano3` (0 keys before). The playtest save `PlayerData_playtest3` had 0 keys before and after and was not played on. The place was never saved |
| Result | **PASS**, all 6 steps. No change from the test, no script errors |
| Score | **4/10**. A safety net players rarely see: with the real texture nothing changes on screen, and if Roblox can't deliver it, a Pellicano now walks in plain white instead of stone grey, a small difference in daylight (pictures 3 and 4); both are featureless without the texture. What it buys is a texture fetched as each player joins, so the session's first star isn't drawn untextured while it downloads (not measurable in Studio, which has the texture cached), and one Output line that says a texture failed, so a live failure can't go unnoticed. It guards PR #70's 7/10 rather than adding fun |

## Plan

- **Code and save.** Copy the 3 scripts with the checked kit
  (`real-pellicano/studio-kit-pr73/`: each script checked against main's text
  before it is written and against the PR's after, by length and checksum;
  dry-run in Lune byte for byte both ways). Point `PlayerData` at the fresh
  `PlayerData_pellicano3`. Never `PlayerData_v1`. If it passes, leave the PR
  in the build, pointed at `PlayerData_playtest3` (coordinator's ask).
- **A broken texture, in Studio only.** Point the Pellicano sheet's
  `textureId` at the mesh's id (an asset that isn't an image) for one Play,
  then put main's text back, checked byte for byte.
- **Probes.** Client: each creature's body colour, its texture and this
  client's fetch status for it (`ContentProvider:GetAssetFetchStatus`), and
  the client's log. Studio's Output for both sides.
- **Dev commands** on the test save only: `/legendary`, `/mythic`.

| # | Step | Pass when | Result |
| --- | --- | --- | --- |
| 0 | Start check (read-only) | Edit, no Play, the handed-over build; the playtest save's keys counted | PASS. Edit, no Play running. 128 scripts, listing hash 2659438595, as handed over. `PlayerData_playtest3` 0 keys, `PlayerData_pellicano3` 0 keys |
| 1 | Copy, store, listing | 3 scripts written and checked; the expected hash | PASS. 3 written, no bad pieces; `PlayerData` to `PlayerData_pellicano3`; 128 scripts, 744460447 |
| 2 | Play with the real texture: the Output at join | No `[Creatures] texture` line | PASS. Roblox's own "No asset content representation found" line for 85688487839388 came 3 times (server and client, as in PR #70's and PR #71's tests), and our check stayed silent: 6 s after the join this client's fetch status for the texture was Success |
| 3 | `/legendary` | Look `Mesh`, body white, textured | PASS. Look `Mesh`, body `FFFFFF`, texture 85688487839388, fetch Success; textured from the street (stripes, the CIAK slate, the red beret, the gold reel; picture 1). The plaza statue the same |
| 4 | `/mythic` | The Golden Pellicano still reads as gold | PASS. Look `Mesh`, Foil, body `FFFFFF`, Highlight fill `FFC93C` at 0.35, Occluded; gold with its eyes and slate readable, beside a textured Legendary (picture 2). The white underneath changes nothing while the texture shows |
| 5 | Play with a broken texture (Studio only) | Our line exactly once; the Pellicano plain white, not grey | PASS. Roblox's own lines: "Request asset was not found" and "Asset type does not match requested type", 3 times each. Ours exactly once in the session: "[Creatures] texture rbxassetid://88381187413127 did not load (Failure): stars show plain white". Fetch status Failure 3 s after the join. `/legendary` and the statue: body `FFFFFF`, fetch Failure, a plain white pelican (picture 3). A client-only A/B in main's grey `A3A2A5` (picture 4) |
| 6 | End state | Main's texture id back byte for byte; the PR left in the build on the empty playtest save | PASS. `CiakCiakPellicano` back to main's text (10695, checksum 2332328239); `PlayerData_playtest3` 0 keys, `PlayerData` pointed back at it; 128 scripts, listing hash 1319040090; Edit mode, the place never saved, the kit cleared |

## Findings

1. **Roblox's "No asset content representation found" line doesn't mean a
   missing texture** (no action). It came 3 times at the start of the Play
   while the texture's fetch ended in Success and every Pellicano was
   textured, and our check, which asks `ContentProvider` for the texture's
   own status, stayed silent. A real failure reads differently: Roblox's
   own failure lines for the id, then our one line. So the live-server
   look after the next publish still matters (the 22 December incident on
   the Developer Forum), but the line alone is not the alarm.
2. **White against grey is a small step** (no action). In daylight the
   untextured mesh in white reads as a pale pelican and in `A3A2A5` as a
   stone statue, and neither shows the slate, eyes or beret. [Release]
   idea, only if live servers ever show the line: fall back to the blocky
   stand-in on clients whose texture failed, which keeps its colours (a
   client-side swap, more code than this fix).
3. **The Output line's wording is right**: with the texture failing, the
   stars did show plain white.

Not covered: a live server after publishing, a slow connection's first load
(Studio has the texture cached, so the early fetch can't be timed here), two
players, a phone.

## Pictures

On the project's shared drive (`real-pellicano/screens/pr73/`), not in the
repo:

| # | What |
| --- | --- |
| 1 | The Legendary in the ticket line with the real texture |
| 2 | The Golden Pellicano beside a Legendary (wash 0.35) |
| 3 | The texture broken on purpose: a plain white Pellicano |
| 4 | The same, drawn in main's grey `A3A2A5` on the client, for comparison |
