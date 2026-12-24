--!strict
-- FunnelController: tells the server each time build mode opens, for the
-- new-player funnel's "Guide 5: opened build mode" step (D-069, docs/17
-- section 8.1). Build mode opens on this client only, so the server can't
-- see it. The server needs only the first one of a session and decides what
-- to log (Systems/Funnel); this changes nothing in the game.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))

local FunnelController = {}

function FunnelController.init() end

function FunnelController.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BuildOpened")
	assert(remote:IsA("RemoteEvent"), "BuildOpened must be a RemoteEvent")
	BuildController.onChanged(function(open: boolean)
		if open then
			remote:FireServer()
		end
	end)
end

return FunnelController
