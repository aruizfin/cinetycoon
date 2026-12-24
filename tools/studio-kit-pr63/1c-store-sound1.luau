-- PR 63 sound test kit: PlayerData to the fresh test store PlayerData_sound1,
-- from whatever store it is on now (its code is checked to be main's first).
-- EDIT mode, Play stopped. Never PlayerData_v1 (Andres's own save).
local sk = _G.sk
assert(sk, "run 0-helpers-edit.luau first")
return sk.empty("PlayerData_sound1") .. "\n" .. sk.store("PlayerData_sound1")
