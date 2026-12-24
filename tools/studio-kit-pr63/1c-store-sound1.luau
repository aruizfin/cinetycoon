-- PR 63 sound test kit: PlayerData to the fresh test store PlayerData_sound1. EDIT mode, Play stopped.
-- Never PlayerData_v1 (Andres's own save). restore puts PlayerData_playtest2 back.
local sk = _G.sk
assert(sk, "run 0-helpers-edit.luau first")
return sk.patch("Server.Systems.PlayerData", 10101, 1524984652, {
	{ "local STORE_NAME = \"PlayerData_playtest2\"", "local STORE_NAME = \"PlayerData_sound1\"" },
}, 10098, 307313866) .. "\n" .. sk.listing()
