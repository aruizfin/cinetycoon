--!strict
-- Onboarding: starts the guided first minutes on a new player's client
-- (D-029, PROPOSED; docs/08-ONBOARDING.md). A player is new while their save
-- has never sold a ticket, so this needs no save change.
--
-- The guide runs on the client (TutorialController) and changes nothing on
-- the server: it only points at things. The server's part is one Player
-- attribute, "TutorialRun": above 0 means "run the guide", and every new
-- number starts it again from step 1 (the /tutorial dev command).

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))

local Onboarding = {}

local ATTRIBUTE = "TutorialRun"

-- Starts the guide on `player`'s client (again, if it ran before).
function Onboarding.restart(player: Player)
	local run = player:GetAttribute(ATTRIBUTE)
	player:SetAttribute(ATTRIBUTE, (if type(run) == "number" then run else 0) + 1)
end

function Onboarding.init() end

function Onboarding.start()
	PlayerData.onLoaded(function(player, profile)
		if profile.stats.ticketsSold == 0 then
			Onboarding.restart(player)
		end
	end)
end

return Onboarding
