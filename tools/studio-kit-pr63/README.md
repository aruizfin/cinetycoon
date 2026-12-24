# Studio kit for PR 63's test (temporary)

The scripts that copy PR 63 (sound and music) and PR 62 (audience
reactions) over the playtest build in Andres's Studio for one test, and put
it back afterwards. Pinned by this commit for the laptop session to
download; the next commit removes this folder, so it never reaches main.
Generated from the scratch merge of main 0b0de1d + PR 62 806b9c8 + PR 63
52e0e56 and dry-run offline (Lune + @lune/roblox) from both possible start
states and back. The probe it uses, `tools/sound-check.luau`, stays.
