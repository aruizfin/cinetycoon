--!strict
-- Client entry point (ReplicatedStorage > Client > Main).
-- A Script with RunContext = Client, kept in ReplicatedStorage so it runs once
-- per player. (Do NOT move it into StarterPlayerScripts: Client-RunContext
-- scripts there can run twice.)
--
-- The client only DISPLAYS state and SENDS requests. It never decides money,
-- prices or progress; the server does.

local Controllers = script.Parent:WaitForChild("Controllers")

type Controller = {
	init: () -> (),
	start: () -> (),
}

local ordered: { { name: string, controller: Controller } } = {
	{ name = "HudController", controller = require(Controllers:WaitForChild("HudController")) :: Controller },
	{
		name = "SettingsController",
		controller = require(Controllers:WaitForChild("SettingsController")) :: Controller,
	},
	{
		name = "PlotPromptController",
		controller = require(Controllers:WaitForChild("PlotPromptController")) :: Controller,
	},
	{
		name = "ToastController",
		controller = require(Controllers:WaitForChild("ToastController")) :: Controller,
	},
	{
		name = "CounterBubbleController",
		controller = require(Controllers:WaitForChild("CounterBubbleController")) :: Controller,
	},
	{
		name = "SnackBubbleController",
		controller = require(Controllers:WaitForChild("SnackBubbleController")) :: Controller,
	},
	{
		name = "ServiceFxController",
		controller = require(Controllers:WaitForChild("ServiceFxController")) :: Controller,
	},
	{
		name = "ShowController",
		controller = require(Controllers:WaitForChild("ShowController")) :: Controller,
	},
	{
		name = "ProjectorController",
		controller = require(Controllers:WaitForChild("ProjectorController")) :: Controller,
	},
	{
		name = "CinemaLightController",
		controller = require(Controllers:WaitForChild("CinemaLightController")) :: Controller,
	},
	{
		name = "AudienceController",
		controller = require(Controllers:WaitForChild("AudienceController")) :: Controller,
	},
	{
		name = "BuildController",
		controller = require(Controllers:WaitForChild("BuildController")) :: Controller,
	},
	{
		name = "CreatureController",
		controller = require(Controllers:WaitForChild("CreatureController")) :: Controller,
	},
	{
		name = "StarArrivalController",
		controller = require(Controllers:WaitForChild("StarArrivalController")) :: Controller,
	},
	{
		name = "RedCarpetController",
		controller = require(Controllers:WaitForChild("RedCarpetController")) :: Controller,
	},
	{
		name = "StaffAnimationController",
		controller = require(Controllers:WaitForChild("StaffAnimationController")) :: Controller,
	},
	{
		name = "StaffController",
		controller = require(Controllers:WaitForChild("StaffController")) :: Controller,
	},
	{
		name = "GuestFadeController",
		controller = require(Controllers:WaitForChild("GuestFadeController")) :: Controller,
	},
	{
		name = "TutorialController",
		controller = require(Controllers:WaitForChild("TutorialController")) :: Controller,
	},
	{
		name = "GoalController",
		controller = require(Controllers:WaitForChild("GoalController")) :: Controller,
	},
	{
		name = "NewFilmController",
		controller = require(Controllers:WaitForChild("NewFilmController")) :: Controller,
	},
	{
		name = "AwardController",
		controller = require(Controllers:WaitForChild("AwardController")) :: Controller,
	},
	{
		name = "HeadlinerController",
		controller = require(Controllers:WaitForChild("HeadlinerController")) :: Controller,
	},
	{
		name = "PhotoController",
		controller = require(Controllers:WaitForChild("PhotoController")) :: Controller,
	},
	{
		name = "PhotoTapController",
		controller = require(Controllers:WaitForChild("PhotoTapController")) :: Controller,
	},
	{
		name = "StarWallController",
		controller = require(Controllers:WaitForChild("StarWallController")) :: Controller,
	},
	{
		name = "StarWaitController",
		controller = require(Controllers:WaitForChild("StarWaitController")) :: Controller,
	},
	{
		name = "StarsController",
		controller = require(Controllers:WaitForChild("StarsController")) :: Controller,
	},
	{
		name = "WelcomeBackController",
		controller = require(Controllers:WaitForChild("WelcomeBackController")) :: Controller,
	},
	{
		name = "SprintController",
		controller = require(Controllers:WaitForChild("SprintController")) :: Controller,
	},
	{
		name = "MusicController",
		controller = require(Controllers:WaitForChild("MusicController")) :: Controller,
	},
	{
		name = "FunnelController",
		controller = require(Controllers:WaitForChild("FunnelController")) :: Controller,
	},
}

for _, entry in ordered do
	entry.controller.init()
end

for _, entry in ordered do
	task.spawn(function()
		xpcall(entry.controller.start, function(err)
			warn(`[Client] {entry.name}.start failed: {err}\n{debug.traceback()}`)
		end)
	end)
end
