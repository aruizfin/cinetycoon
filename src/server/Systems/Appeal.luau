--!strict
-- Appeal: cinema stars, the reason to decorate (D-082, PROPOSED;
-- docs/33-CINEMA-STARS.md). [Release, built early]
--
-- Every item in build mode's Lights and Decor tabs adds appeal to the
-- cinema it stands in (Logic/Appeal: more for a pricier one, and only the
-- first Config.Appeal.perKind of each item count), the starter cinema's
-- gifts too. So do the photos on a Star Wall (D-103, Systems/Photos).
-- Appeal gives up to 5 stars (Config.Appeal.stars), and each
-- star makes every ticket and snack sale pay Config.Appeal.bonusPerStar
-- more: BoxOffice pays every sale through Appeal.withStars, by hand or by
-- staff (in whole dollars, the cents kept for the next sale), and
-- Systems/OfflineEarnings pays the time away with Appeal.multiplier too.
-- Seats, walls, floors, screens and counters add none: seats stay a look
-- (D-030) until Comfort seats [Release].
--
-- The server counts the stars from the player's own save (profile.layout)
-- after every change to their cinema (Build.onChanged: built, moved, sold,
-- redrawn on join). Nothing is saved: a decoration sold takes its appeal
-- with it, and no request from a client can change the stars.
--
-- Player attributes (display only: the HUD's stars chip and card, build
-- mode's card badges and meter; StarsController):
--   CinemaStars    0 to #Config.Appeal.stars
--   CinemaAppeal   the cinema's appeal now
-- Both stay unset until the cinema is first counted, so the client can tell
-- a first count (no cheer) from a star earned.
--
-- The stars also stand over the cinema's street sign (Plots.setStars), so
-- friends see how good it looks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local AppealRules = require(Logic:WaitForChild("Appeal"))
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local Config = require(Shared:WaitForChild("Config"))

local Systems = script.Parent
local PlayerData = require(Systems:WaitForChild("PlayerData"))
local Plots = require(Systems:WaitForChild("Plots"))
local Build = require(Systems:WaitForChild("Build"))
local Photos = require(Systems:WaitForChild("Photos"))

local STARS_ATTRIBUTE = "CinemaStars"
local APPEAL_ATTRIBUTE = "CinemaAppeal"

local Appeal = {}

local scores: { [Player]: AppealRules.Score } = {}
local carried: { [Player]: number } = {} -- the bonus not paid yet: under $1 (withStars)
local changedCallbacks: { (Player, number, number) -> () } = {}

local function findItem(itemId: string): BuildCatalog.ItemDef?
	return BuildCatalog.byId[itemId]
end

-- Counts `player`'s cinema again from their save and shows it on their
-- attributes. Listeners hear about a change of stars.
function Appeal.refresh(player: Player)
	local profile = PlayerData.get(player)
	if profile == nil then
		scores[player] = nil
		return
	end
	local ids: { string } = {}
	for _, entry in profile.layout do
		table.insert(ids, entry.itemId)
	end
	local score = AppealRules.score(Config.Appeal, findItem, ids, Photos.appeal(player))
	local before = scores[player]
	scores[player] = score
	player:SetAttribute(APPEAL_ATTRIBUTE, score.points)
	player:SetAttribute(STARS_ATTRIBUTE, score.stars)
	local previous = if before then before.stars else 0
	if score.stars ~= previous then
		Plots.setStars(player, AppealRules.starsText(Config.Appeal, score.stars))
		for _, callback in changedCallbacks do
			task.spawn(callback, player, score.stars, previous)
		end
	end
end

-- The cinema's whole count (nil before it is counted): read it, don't
-- change it.
function Appeal.score(player: Player): AppealRules.Score?
	return scores[player]
end

-- The cinema's stars now (0 before it is counted).
function Appeal.stars(player: Player): number
	local score = scores[player]
	return if score then score.stars else 0
end

-- The cinema's appeal now (0 before it is counted).
function Appeal.points(player: Player): number
	local score = scores[player]
	return if score then score.points else 0
end

-- What every ticket and snack sale of `player`'s is multiplied by now: 1
-- with no stars (or before the cinema is counted), 1.25 at five.
function Appeal.multiplier(player: Player): number
	return AppealRules.multiplier(Config.Appeal, Appeal.stars(player))
end

-- What a sale worth `amount` before the stars pays `player`: times their
-- stars, in whole dollars, as cash stays whole. What is left of a dollar
-- is kept for their next sale (AppealRules.wholeDollars), so the bonus is
-- paid in full over many sales; it is not saved (under $1 is lost as they
-- leave). BoxOffice pays every ticket and snack with it.
function Appeal.withStars(player: Player, amount: number): number
	local exact = amount * Appeal.multiplier(player)
	local dollars, carry = AppealRules.wholeDollars(exact, carried[player] or 0)
	carried[player] = carry
	return dollars
end

-- Runs `callback(player, stars, previous)` when a cinema's stars change.
function Appeal.onChanged(callback: (Player, number, number) -> ())
	table.insert(changedCallbacks, callback)
end

function Appeal.init() end

function Appeal.start()
	Build.onChanged(Appeal.refresh)
	Photos.onChanged(function(player)
		-- Not before the cinema is drawn: its first count waits for that.
		if scores[player] then
			Appeal.refresh(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		scores[player] = nil
		carried[player] = nil
	end)
end

return Appeal
