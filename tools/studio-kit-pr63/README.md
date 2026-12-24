# Studio kit: PR 63 sound and music test (D-063)

Andres's card (2026-12-24 02:24 UTC): "Yes, test it in Studio" = copy PR 63
and PR 62 over the playtest build and test on a fresh test save. The
coordinator handed Studio over at 04:02 UTC: keep the test build if it
passes, on the empty store PlayerData_playtest3.

| State | Scripts, listing hash, store |
| --- | --- |
| Start (left by PR 62's test, 04:02 UTC): main 0b0de1d + PR 62 9b47ee0 | 119, 599921488, PlayerData_playtest3 (0 keys); code fingerprint 119, 692429933 (`sk.listing(true)`) |
| Test build: + PR 63 52e0e56 | 122, 287365407, PlayerData_sound1 (fresh; sound2 spare: 3498007125); code 122, 971586615 |
| END, test passed (kept for Andres's playtest) | 122, 904189556, PlayerData_playtest3 (checked EMPTY) |
| END, test failed (put back) | 119, 599921488, PlayerData_playtest3 |
| Older starts the kit still takes: the playtest build alone (code 116, 480289750; PR 62's 3 files then come from pieces) | fail end 116, 1925042361 |

Files (pinned at the commit that adds this folder on branch claude/project-thread-qebhah, under
tools/studio-kit-pr63/, and here):

- `0-helpers-edit.luau`: `_G.sk` in the Edit VM: hash, find, patch, put,
  commit, listing, restore. A backup of every changed script goes to
  ServerStorage.SoundKitBackup; every new script carries the attribute
  SoundKitNew. `restore()` deletes the new ones and copies the backups back.
- `1a-patches-client.luau`, `1b-patches-ui-server-shared.luau`: 14 scripts by
  exact text edits (each checks the before and after length+hash).
- `1c-store-sound1.luau`: checks PlayerData_sound1 is empty, then points
  PlayerData at it from whatever store it is on (`sk.store` checks the rest
  of PlayerData is main's). `sk.empty(name)` lists a store's keys without
  showing one; `sk.finish()` keeps the code as it is (unmarks new scripts,
  drops the backups).
- `1d-main-if-pr62-present.luau`: when PR 62 is in (it is now): adds
  MusicController to Client.Main next to PR 62's AudienceController.
- `2-whole-files.md`: 7 whole files from GitHub, in pieces (`sk.put`,
  `sk.commit`): PR 62's 3 at 9b47ee0 (already in Studio: commit says
  "already done"), PR 63's 4 at 52e0e56.
- `tools/sound-check.luau` (in the repo, kept): the client probe for the
  test (`_G.soundCheck`).

Offline dry run (Lune + @lune/roblox, a model of Studio's scripts) from
the start above: 122 / 287365407 on sound1; the pass end gives 122 /
904189556 on playtest3 with no backups or marks left; the fail end puts
every script back byte for byte (119 / 599921488). The combined code (main
+ PR 62 9b47ee0 + PR 63) passes StyLua, Selene, luau-lsp on both solvers
and 1,326 Lune tests.

Steps: as sent to the laptop session (see the thread), copied in
`steps.md`.
