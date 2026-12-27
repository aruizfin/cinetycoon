--!strict
-- StarWaitController: star guests wait outside until this player can see
-- them (D-103; Logic/StarWait). [MVP]
--
--   * It tells the server whether the player can see the street: out of
--     build mode, with the guide done. In the playtest of 2026-12-27 a star
--     walked in while its owner was placing walls.
--   * While a star waits, a bell rings once in build mode and a gold notice
--     says so: "LEGENDARY guest outside! Press DONE to let them in."
--     The headliner's, on his first visit, says his name instead
--     (Logic/HeadlinerWords), without the bell: the fanfare of the cinema
--     star that brings him plays then.
--
-- Display only: the server decides who comes and when (Systems/StarWait,
-- the StarOutside attribute; Systems/Headliner, the Headliner attribute).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Audio = require(Shared:WaitForChild("Audio"))
local Logic = Shared:WaitForChild("Logic")
local HeadlinerWords = require(Logic:WaitForChild("HeadlinerWords"))
local StarWait = require(Logic:WaitForChild("StarWait"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local HeadlinerController = require(Controllers:WaitForChild("HeadlinerController"))
local ToastController = require(Controllers:WaitForChild("ToastController"))
local TutorialController = require(Controllers:WaitForChild("TutorialController"))
local SoundBank = require(Controllers.Parent:WaitForChild("SoundBank"))

local ATTRIBUTE = "StarOutside"
local CHECK_SECONDS = 0.5
local TELL_AGAIN_SECONDS = 5 -- while a star waits: the same answer again, in case one got lost

local player = Players.LocalPlayer

local StarWaitController = {}

local told: boolean? = nil -- what the server heard last
local toldAt = 0
local noticed: string? = nil -- the last notice shown, until nobody waits

local function update(remote: RemoteEvent)
	local building, guided = BuildController.isOpen(), TutorialController.isRunning()
	local free = not building and not guided
	local outside = player:GetAttribute(ATTRIBUTE)
	local headliner = HeadlinerWords.waits(HeadlinerController.star())
	local notice = headliner or (if type(outside) == "string" then StarWait.notice(outside) else nil)

	local now = os.clock()
	if free ~= told or (notice ~= nil and now - toldAt >= TELL_AGAIN_SECONDS) then
		told, toldAt = free, now
		remote:FireServer(free)
	end

	if notice == nil then
		noticed = nil
	elseif notice ~= noticed and building and not guided then
		noticed = notice
		if headliner == nil then
			SoundBank.playCue(Audio.star.door)
		end
		ToastController.showQuiet(notice, "rarity")
	end
end

function StarWaitController.init() end

function StarWaitController.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("StreetInView")
	assert(remote:IsA("RemoteEvent"), "StreetInView must be a RemoteEvent")
	while true do
		update(remote)
		task.wait(CHECK_SECONDS)
	end
end

return StarWaitController
