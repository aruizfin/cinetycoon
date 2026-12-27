--!strict
-- PhotoTapController: the photo of a Rare or an Epic (D-103, "Catch it on
-- camera"; docs/36-STAR-PHOTOS.md). [Release]
--
-- A star poses on a red carpet; a Rare or an Epic just walks by. Until its
-- photo is on the Star Wall, a small "Photo" button floats over it in the
-- player's own cinema: walk up, tap it once, and the photo is theirs
-- (PhotoController shows it).
--
-- Only from the first star on, for that one shows what photos are for
-- (Logic/Photos rule 6), and not over a guest on a seat: a full room is no
-- wall of buttons. Nothing covers build mode or an open menu either.
--
-- Display and requests only: the server checks every tap by the same rules
-- (Systems/Photos).

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Config = require(Shared:WaitForChild("Config"))
local Creatures = require(Shared:WaitForChild("Creatures"))
local PhotoMoments = require(Logic:WaitForChild("PhotoMoments"))
local PhotoTaps = require(Logic:WaitForChild("PhotoTaps"))
local Photos = require(Logic:WaitForChild("Photos"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local PhotoController = require(Controllers:WaitForChild("PhotoController"))
local PlotReader = require(Controllers:WaitForChild("PlotReader"))

local Client = Controllers.Parent
local CameraFlash = require(Client:WaitForChild("CameraFlash"))
local Ui = Client:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Panels = require(Ui:WaitForChild("Panels"))

local ATTRIBUTE = "Photos" -- Systems/Photos: the album, on the Player
local TAG_NAME = "RarityTag" -- GuestNpcs' name tag; it goes when the guest sits
-- What floats over a guest's head: that tag, the order bubble over it
-- (SnackBubbleController) and an angry face (GuestNpcs).
local OVER_HEAD = { TAG_NAME, "SnackBubble", "Grumpy" }
local LOOK_SECONDS = 0.25 -- how often it looks round
local MOST = 2 -- buttons at once (Logic/PhotoTaps)
local PIXELS = Vector2.new(118, 48) -- a finger's worth, at any distance
local GAP_STUDS = 0.25 -- from what is under it
local ANSWER_SECONDS = 2 -- after a tap the button is gone this long; without an answer it comes back
local STUDS_IN_HAND = 2 -- it shows this much before the server's own reach ends

type Button = {
	model: Model,
	guestId: number,
	gui: BillboardGui,
	head: BasePart,
}

local player = Players.LocalPlayer

local PhotoTapController = {}

local remote: RemoteEvent? = nil
local buttons: { [Model]: Button } = {}
local asked: { [string]: number } = {} -- by species: when the player tapped one

local function isStar(species: string): boolean
	local info = Creatures.getSpecies(species)
	return info ~= nil and (info.rarity == "Legendary" or info.rarity == "Mythic")
end

local function rootOf(): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- What floats over the guest's head already: the button goes on top of it.
local function topOf(head: BasePart): number
	local top = head.Size.Y / 2
	for _, name in OVER_HEAD do
		local over = head:FindFirstChild(name)
		if over and over:IsA("BillboardGui") and over.Enabled then
			top = math.max(top, over.StudsOffset.Y + over.Size.Y.Scale / 2)
		end
	end
	return top + GAP_STUDS
end

local function takeAway(button: Button)
	buttons[button.model] = nil
	button.gui:Destroy()
end

local function tap(button: Button, species: string)
	local ask = remote
	if ask == nil then
		return
	end
	asked[species] = os.clock()
	ask:FireServer("tap", button.guestId)
	local root = rootOf()
	if root and not GuiService.ReducedMotionEnabled then
		-- From the player's own phone, at the height of their eyes.
		CameraFlash.pop(
			Workspace,
			(root.CFrame * CFrame.new(0.8, 1.6, -1)).Position,
			{ size = 0.6, range = 16 }
		)
	end
	takeAway(button)
end

local function show(model: Model, guestId: number, species: string, head: BasePart)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PhotoTap"
	gui.Active = true
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.MaxDistance = Config.Photos.tapStuds * 2 -- from the camera, which stands behind the player
	gui.Size = UDim2.fromOffset(PIXELS.X, PIXELS.Y)
	gui.SizeOffset = Vector2.new(0, 0.5) -- it stands on its bottom edge
	gui.StudsOffset = Vector3.new(0, topOf(head), 0)
	gui.Adornee = head
	local face = Kit.button(gui, {
		name = "Photo",
		text = "Photo",
		icon = "camera",
		font = "body",
		style = "gold",
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		size = UDim2.new(1, -8, 1, -6),
	})
	local button: Button = { model = model, guestId = guestId, gui = gui, head = head }
	face.Activated:Connect(function()
		if buttons[model] == button then
			tap(button, species)
		end
	end)
	buttons[model] = button
	gui.Parent = player:WaitForChild("PlayerGui") -- buttons only answer in here
	Kit.pop(face)
end

type Candidate = { model: Model, guestId: number, species: string, head: BasePart, studs: number }

-- Whoever could have their photo taken now, by guest id.
local function candidates(): { [number]: Candidate }
	local found: { [number]: Candidate } = {}
	local root = rootOf()
	if root == nil or BuildController.isOpen() or Panels.current() ~= nil or PhotoController.isOpen() then
		return found
	end
	local album = Photos.decode(player:GetAttribute(ATTRIBUTE))
	if not Photos.metStar(album, isStar) then
		return found
	end
	local now = os.clock()
	for _, model in PlotReader.guests(player.UserId) do
		local species = model:GetAttribute("Species")
		local guestId = tonumber(string.match(model.Name, "^Guest(%d+)$"))
		local head = model:FindFirstChild("Head")
		if
			type(species) == "string"
			and guestId
			and head
			and head:IsA("BasePart")
			and head:FindFirstChild(TAG_NAME)
			and PhotoMoments.of(species)
			and not isStar(species)
			and Photos.goal(album[species]) == "first"
			and now - (asked[species] or -math.huge) > ANSWER_SECONDS
		then
			local studs = (model:GetPivot().Position - root.Position).Magnitude
			if studs <= Config.Photos.tapStuds - STUDS_IN_HAND then
				local one: Candidate =
					{ model = model, guestId = guestId, species = species, head = head, studs = studs }
				found[guestId] = one
			end
		end
	end
	return found
end

local function look()
	local found = candidates()
	local guests: { PhotoTaps.Guest } = {}
	for guestId, one in found do
		local guest: PhotoTaps.Guest = {
			id = guestId,
			species = one.species,
			studs = one.studs,
			shown = buttons[one.model] ~= nil,
		}
		table.insert(guests, guest)
	end
	local wanted: { [Model]: Candidate } = {}
	for _, guest in PhotoTaps.choose(guests, MOST) do
		local one = found[guest.id]
		wanted[one.model] = one
	end
	for model, button in table.clone(buttons) do
		if wanted[model] == nil then
			takeAway(button)
		else
			button.gui.StudsOffset = Vector3.new(0, topOf(button.head), 0)
		end
	end
	for model, one in wanted do
		if buttons[model] == nil then
			show(model, one.guestId, one.species, one.head)
		end
	end
end

function PhotoTapController.init() end

function PhotoTapController.start()
	local asks = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PhotoRequest")
	assert(asks:IsA("RemoteEvent"), "PhotoRequest must be a RemoteEvent")
	remote = asks
	while true do
		look()
		task.wait(LOOK_SECONDS)
	end
end

return PhotoTapController
