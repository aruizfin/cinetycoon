-- PR 63 sound test kit: patches, part B (7 scripts). EDIT mode, after 0-helpers-edit.luau.
-- Each line of the answer says "written", "already done" or what is wrong (then nothing changed for that script).
local sk = _G.sk
assert(sk, "run 0-helpers-edit.luau first")
local out = {}
table.insert(out, sk.patch("Client.PlayerSettings", 7309, 4250224256, {
	{ "\treturn SettingsRules.volume(PlayerSettings.get(\"sounds\"))\n", "\treturn SettingsRules.volume(PlayerSettings.get(\"sounds\"))\nend\n\n-- How loud the music plays (D-063): 0 to 1, 1 being the game's own mix. At\n-- 0 MusicController plays no music at all.\nfunction PlayerSettings.musicVolume(): number\n\treturn SettingsRules.volume(PlayerSettings.get(\"music\"))\n" },
}, 7538, 2338588860))
table.insert(out, sk.patch("Client.Ui.Kit", 32881, 671546078, {
	{ "local IconAtlas =\n\trequire(ReplicatedStorage:WaitForChild(\"Shared\"):WaitForChild(\"Logic\"):WaitForChild(\"IconAtlas\"))\n\n", "local Audio = require(ReplicatedStorage:WaitForChild(\"Shared\"):WaitForChild(\"Audio\"))\nlocal IconAtlas =\n\trequire(ReplicatedStorage:WaitForChild(\"Shared\"):WaitForChild(\"Logic\"):WaitForChild(\"IconAtlas\"))\n\nlocal SoundBank = require(script.Parent.Parent:WaitForChild(\"SoundBank\"))\n" },
	{ "-- squashes when pressed (Press, 0.1 s).\n", "-- squashes when pressed (Press, 0.1 s) and clicks quietly (Audio.ui.tap).\n" },
	{ "\t\tKit.press(button)\n", "\t\tKit.press(button)\n\t\tSoundBank.playClick(Audio.ui.tap) -- a quiet click (D-063)\n" },
}, 33136, 2956380741))
table.insert(out, sk.patch("Client.Ui.SettingsPanel", 11306, 4235389026, {
	{ "--                  Letting go plays a sale's \"ka-ching\" at the new volume.\n", "--                  Letting go plays a sale's \"ka-ching\" at the new volume.\n--   MUSIC          the same bar for the lobby's and the films' music\n--                  (D-063); the music playing is the sample. 0% = no music.\n" },
	{ "\tsounds = { title = \"SOUNDS\", hint = \"How loud the game is\" },\n", "\tsounds = { title = \"SOUNDS\", hint = \"How loud the game is\" },\n\tmusic = { title = \"MUSIC\", hint = \"Lobby and film music\" },\n" },
	{ "\t-- A sale's \"ka-ching\" at the new volume (SoundBank plays it in the\n\t-- settings' SoundGroup), from the camera so it is heard at full level.\n\tlocal function sample()\n\t\tlocal camera = Workspace.CurrentCamera\n\t\tif camera then\n", "\t-- SOUNDS: a sale's \"ka-ching\" at the new volume (SoundBank plays it in\n\t-- the settings' SoundGroup), from the camera so it is heard at full\n\t-- level. MUSIC needs none: the music itself changes.\n\tlocal function sample()\n\t\tlocal camera = Workspace.CurrentCamera\n\t\tif camera and key == \"sounds\" then\n" },
}, 11590, 2859921535))
table.insert(out, sk.patch("Client.Ui.UpgradesPanel", 24106, 691788220, {
	{ "local Shared = ReplicatedStorage:WaitForChild(\"Shared\")\n", "local Shared = ReplicatedStorage:WaitForChild(\"Shared\")\nlocal Audio = require(Shared:WaitForChild(\"Audio\"))\n" },
	{ "local UpgradeCards = require(Ui:WaitForChild(\"UpgradeCards\"))\n", "local UpgradeCards = require(Ui:WaitForChild(\"UpgradeCards\"))\nlocal SoundBank = require(Ui.Parent:WaitForChild(\"SoundBank\"))\n" },
	{ "local WAIT_SECONDS = 3\n", "local WAIT_SECONDS = 3\nlocal BUY_PITCH = 0.04 -- a buy's pitch moves up to this much either way: holding BUY doesn't drone\n" },
	{ "\t\t\tlocal snack = SNACKS[id]\n", "\t\t\tlocal snack = SNACKS[id]\n\t\t\t-- Its sound (D-063): a counter bell for someone hired, a\n\t\t\t-- register for any other level. Before the toast, which then\n\t\t\t-- keeps quiet (one action, one sound).\n\t\t\tif def.category == \"Staff\" and level == 1 then\n\t\t\t\tSoundBank.playCue(Audio.ui.hire)\n\t\t\telse\n\t\t\t\tSoundBank.playCue(Audio.ui.buy, nil, { speed = 1 + (2 * math.random() - 1) * BUY_PITCH })\n\t\t\tend\n" },
}, 24686, 1707844918))
table.insert(out, sk.patch("Server.Systems.Land", 15023, 1340559455, {
	{ "local function notify(player: Player, text: string, kind: string)\n\tRemotes.get(\"Announce\"):FireClient(player, text, kind)\n", "-- Topic \"land\" gives it the land fanfare on their screen (D-063).\nlocal function notify(player: Player, text: string, kind: string, topic: string?)\n\tRemotes.get(\"Announce\"):FireClient(player, text, kind, topic)\n" },
	{ "\tnotify(player, \"Land bought! Your cinema can grow here.\", \"success\")\n", "\tnotify(player, \"Land bought! Your cinema can grow here.\", \"success\", \"land\")\n" },
	{ "\t\t\"success\"\n", "\t\t\"success\",\n\t\t\"land\"\n" },
}, 15131, 2342520251))
table.insert(out, sk.patch("Server.Systems.Remotes", 5520, 3681810202, {
	{ "\t\"Announce\", -- server -> clients (everyone, or one player): (text: string, kind: string?, topic: string?), kind = \"info\" (default), \"success\", \"warning\", \"error\", \"rarity\" (gold toast), \"legendary\" (the banner) or \"mythic\" (the banner, titled MYTHIC GUEST!); topic names a kind of notice the client may keep quiet (ToastController.mute: \"turnedAway\" during the guide); docs/05-UI.md section 9. The server never listens to it.\n", "\t\"Announce\", -- server -> clients (everyone, or one player): (text: string, kind: string?, topic: string?), kind = \"info\" (default), \"success\", \"warning\", \"error\", \"rarity\" (gold toast), \"legendary\" (the banner) or \"mythic\" (the banner, titled MYTHIC GUEST!); topic names a kind of notice the client may keep quiet (ToastController.mute: \"turnedAway\" during the guide) or one with its own sound (\"land\": land bought, a floor unlocked, a basement dug; D-063); docs/05-UI.md section 9. The server never listens to it.\n" },
}, 5609, 974461449))
table.insert(out, sk.patch("Shared.Logic.SettingsRules", 3893, 3816437079, {
	{ "--                 is mixed), in steps of 10%. Default 10.\n", "--                 is mixed), in steps of 10%. Default 10.\n--   music         how loud the music is (the lobby's tracks and each film's\n--                 sting and score, D-063), the same 0 to 10. Default 10. At\n--                 0 no music plays at all (players who stream or play their\n--                 own music).\n" },
	{ "-- Music joins the list once the game has music. A new setting needs no save\n-- version: `clean` keeps the known ones and the rest come from their\n-- defaults.\n", "-- A new setting needs no save version: `clean` keeps the known ones and\n-- the rest come from their defaults (music came that way, without one).\n" },
	{ "SettingsRules.ORDER = table.freeze({ \"sounds\", \"effects\", \"otherCinemas\" })\n\nlocal RULES: { [string]: Rule } = {\n\tsounds = { kind = \"volume\", default = 10 },\n", "SettingsRules.ORDER = table.freeze({ \"sounds\", \"music\", \"effects\", \"otherCinemas\" })\n\nlocal RULES: { [string]: Rule } = {\n\tsounds = { kind = \"volume\", default = 10 },\n\tmusic = { kind = \"volume\", default = 10 },\n" },
}, 4194, 2019216028))
return table.concat(out, "\n")
