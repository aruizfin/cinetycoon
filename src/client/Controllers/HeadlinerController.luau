--!strict
-- HeadlinerController: the star guest a cinema has to earn, on this client
-- (D-103; Logic/Headliner). [MVP]
--
-- The plaque of Ciak Ciak Pellicano's statue on the plaza shows this
-- player's own cinema: YOUR CINEMA and one place for each star he wants, the
-- ones earned lit. Then ON THE WAY TO YOU!, and once he visits, A FAN OF
-- YOUR CINEMA (Logic/HeadlinerWords). The server builds the plaque
-- (IslandGreybox); only this client's copy of it changes.
--
-- The banner of each star earned and the CINEMA STARS card talk about him
-- too (StarsController), and so do the goal that asks for his stars
-- (GoalController) and the notice in build mode while he waits outside
-- (StarWaitController). Display only: the server decides if and when he
-- comes (Systems/Headliner: the Headliner attribute).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Creatures = require(Shared:WaitForChild("Creatures"))
local HeadlinerWords = require(Shared:WaitForChild("Logic"):WaitForChild("HeadlinerWords"))

local ATTRIBUTE = "Headliner"
local STARS_ATTRIBUTE = "CinemaStars"
local PLAQUE_TAG = "HeadlinerPlaque" -- IslandGreybox's
local CHECK_SECONDS = 0.5
local UNLIT = 0.72 -- a star not earned yet (StarsController's)
local WORDS_BESIDE = UDim2.fromScale(0.5, 0.72) -- the strip's words with the stars beside them (as IslandGreybox makes them)
local WORDS_ALONE = UDim2.fromScale(0.88, 0.72) -- and with none

local player = Players.LocalPlayer

local HeadlinerController = {}

-- Who he is, what he wants and how he stands with this player's cinema.
function HeadlinerController.star(): HeadlinerWords.Star
	local rules = Config.Headliner
	local species = Creatures.getSpecies(rules.species)
	return {
		name = if species then species.displayName else "A star guest",
		stars = rules.stars,
		status = HeadlinerWords.statusOf(player:GetAttribute(ATTRIBUTE)),
	}
end

-- The plaque's strip, as this player reads it. It streams in and out with
-- the plaza, and comes back as the server made it.
local function dress(plaque: Instance, star: HeadlinerWords.Star, earned: number)
	local gui = plaque:FindFirstChild("Text")
	local strip = gui and gui:FindFirstChild("Strip")
	local words = strip and strip:FindFirstChild("Words")
	if strip == nil or words == nil or not words:IsA("TextLabel") then
		return
	end
	local away = star.status == "away"
	local text = HeadlinerWords.plaque(star.status)
	if words.Text ~= text then
		words.Text = text
	end
	words.Size = if away then WORDS_BESIDE else WORDS_ALONE
	for index = 1, star.stars do
		local label = strip:FindFirstChild(`Star{index}`)
		if label and label:IsA("TextLabel") then
			label.Visible = away
			label.TextTransparency = if index <= earned then 0 else UNLIT
		end
	end
end

local function update()
	local star = HeadlinerController.star()
	local stars = player:GetAttribute(STARS_ATTRIBUTE)
	for _, plaque in CollectionService:GetTagged(PLAQUE_TAG) do
		dress(plaque, star, if type(stars) == "number" then stars else 0)
	end
end

function HeadlinerController.init() end

function HeadlinerController.start()
	while true do
		update()
		task.wait(CHECK_SECONDS)
	end
end

return HeadlinerController
