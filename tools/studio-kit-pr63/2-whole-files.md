# PR 63 sound test kit: whole files

Each file comes from GitHub (public repo) at a fixed commit. Copy it in pieces: piece k is lines a to b
of the file, each line with its newline. Send each piece as
`return _G.sk.put("<path>", k, [======[|<piece>]======], <len>, <hash>)` (the "|" right after
`[======[` is part of the call: `put` drops it), then `return _G.sk.commit("<path>", <pieces>, <len>, <hash>)`.
Try the commit first: it says "already done" when Studio already holds exactly that file.
A BAD piece changes nothing: send that piece again. No piece holds `]======]`.

## Client.Controllers.AudienceController (PR 62)
- URL: https://raw.githubusercontent.com/aruizfin/cinetycoon/9b47ee033dbc2b4f66c622fdeefabd5cc9d3ba63/src/client/Controllers/AudienceController.luau
- Whole: 42569 bytes, hash 1440106864, 1303 lines, 5 piece(s): commit("Client.Controllers.AudienceController", 5, 42569, 1440106864)
  - piece 1: lines 1-252: 9990, 330639802
  - piece 2: lines 253-559: 9965, 1362054530
  - piece 3: lines 560-875: 9993, 263419329
  - piece 4: lines 876-1204: 9984, 783698657
  - piece 5: lines 1205-1303: 2637, 1419009738

## Shared.Logic.CrowdReactions (PR 62)
- URL: https://raw.githubusercontent.com/aruizfin/cinetycoon/9b47ee033dbc2b4f66c622fdeefabd5cc9d3ba63/src/shared/Logic/CrowdReactions.luau
- Whole: 18240 bytes, hash 1597616507, 505 lines, 2 piece(s): commit("Shared.Logic.CrowdReactions", 2, 18240, 1597616507)
  - piece 1: lines 1-250: 9926, 945393428
  - piece 2: lines 251-505: 8314, 1415021415

## Shared.FilmMoments (PR 63 (same bytes as PR 62))
- URL: https://raw.githubusercontent.com/aruizfin/cinetycoon/52e0e566f8535fad6306b2eb6c4cea02e7d3514b/src/shared/FilmMoments.luau
- Whole: 5588 bytes, hash 4236280260, 152 lines, 1 piece(s): commit("Shared.FilmMoments", 1, 5588, 4236280260)
  - piece 1: lines 1-152: 5588, 4236280260

## Shared.Audio (PR 63)
- URL: https://raw.githubusercontent.com/aruizfin/cinetycoon/52e0e566f8535fad6306b2eb6c4cea02e7d3514b/src/shared/Audio.luau
- Whole: 8042 bytes, hash 1264062843, 174 lines, 1 piece(s): commit("Shared.Audio", 1, 8042, 1264062843)
  - piece 1: lines 1-174: 8042, 1264062843

## Shared.Logic.FilmAudio (PR 63)
- URL: https://raw.githubusercontent.com/aruizfin/cinetycoon/52e0e566f8535fad6306b2eb6c4cea02e7d3514b/src/shared/Logic/FilmAudio.luau
- Whole: 4961 bytes, hash 2050414621, 124 lines, 1 piece(s): commit("Shared.Logic.FilmAudio", 1, 4961, 2050414621)
  - piece 1: lines 1-124: 4961, 2050414621

## Client.Controllers.MusicController (PR 63)
- URL: https://raw.githubusercontent.com/aruizfin/cinetycoon/52e0e566f8535fad6306b2eb6c4cea02e7d3514b/src/client/Controllers/MusicController.luau
- Whole: 19558 bytes, hash 1963584685, 604 lines, 2 piece(s): commit("Client.Controllers.MusicController", 2, 19558, 1963584685)
  - piece 1: lines 1-269: 9955, 690211844
  - piece 2: lines 270-604: 9603, 3327698737

## Client.SoundBank (PR 63 (replaces the old one))
- URL: https://raw.githubusercontent.com/aruizfin/cinetycoon/52e0e566f8535fad6306b2eb6c4cea02e7d3514b/src/client/SoundBank.luau
- Whole: 8957 bytes, hash 4081478871, 273 lines, 1 piece(s): commit("Client.SoundBank", 1, 8957, 4081478871)
  - piece 1: lines 1-273: 8957, 4081478871
