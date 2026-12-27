--!strict
-- Server entry point (ServerScriptService > Server > Main).
-- The ONLY server Script; everything else is a ModuleScript in Systems/.
--
-- Two phases: init() every system (create things, no cross-calls), then
-- start() every system (connect events, begin loops). The order below matters:
-- a system may only use systems listed above it.

local Systems = script.Parent:WaitForChild("Systems")

type System = {
	init: () -> (),
	start: () -> (),
}

local ordered: { { name: string, system: System } } = {
	{ name = "Remotes", system = require(Systems:WaitForChild("Remotes")) :: System },
	{ name = "PlayerData", system = require(Systems:WaitForChild("PlayerData")) :: System },
	{ name = "Cash", system = require(Systems:WaitForChild("Cash")) :: System },
	{ name = "Upgrades", system = require(Systems:WaitForChild("Upgrades")) :: System },
	{ name = "Settings", system = require(Systems:WaitForChild("Settings")) :: System },
	{ name = "Passes", system = require(Systems:WaitForChild("Passes")) :: System },
	{ name = "Greybox", system = require(Systems:WaitForChild("Greybox")) :: System },
	{ name = "Plots", system = require(Systems:WaitForChild("Plots")) :: System },
	{ name = "CinemaNames", system = require(Systems:WaitForChild("CinemaNames")) :: System },
	{ name = "Land", system = require(Systems:WaitForChild("Land")) :: System },
	{ name = "Build", system = require(Systems:WaitForChild("Build")) :: System },
	{ name = "Films", system = require(Systems:WaitForChild("Films")) :: System },
	{ name = "Photos", system = require(Systems:WaitForChild("Photos")) :: System },
	{ name = "Appeal", system = require(Systems:WaitForChild("Appeal")) :: System },
	{ name = "StarWait", system = require(Systems:WaitForChild("StarWait")) :: System },
	{ name = "Headliner", system = require(Systems:WaitForChild("Headliner")) :: System },
	{ name = "Shows", system = require(Systems:WaitForChild("Shows")) :: System },
	{ name = "BoxOffice", system = require(Systems:WaitForChild("BoxOffice")) :: System },
	{ name = "SnackBar", system = require(Systems:WaitForChild("SnackBar")) :: System },
	{ name = "GuestNpcs", system = require(Systems:WaitForChild("GuestNpcs")) :: System },
	{ name = "Cleaning", system = require(Systems:WaitForChild("Cleaning")) :: System },
	{ name = "Staff", system = require(Systems:WaitForChild("Staff")) :: System },
	{ name = "Goals", system = require(Systems:WaitForChild("Goals")) :: System },
	{ name = "OfflineEarnings", system = require(Systems:WaitForChild("OfflineEarnings")) :: System },
	{ name = "Funnel", system = require(Systems:WaitForChild("Funnel")) :: System },
	{ name = "Onboarding", system = require(Systems:WaitForChild("Onboarding")) :: System },
	{ name = "DevCommands", system = require(Systems:WaitForChild("DevCommands")) :: System },
}

for _, entry in ordered do
	entry.system.init()
end

for _, entry in ordered do
	task.spawn(function()
		xpcall(entry.system.start, function(err)
			warn(`[Server] {entry.name}.start failed: {err}\n{debug.traceback()}`)
		end)
	end)
end

print("[CinemaTycoon] server started")
