--!strict
-- Greybox: if the place has no counters yet, spawn two placeholder blocks so a
-- fresh Baseplate is playable the moment the code is synced.
-- Once the builder places real, tagged counters, this does nothing.
-- [MVP] Delete this system when the real cinema plot exists.

local CollectionService = game:GetService("CollectionService")

local Greybox = {}

local function makeCounter(name: string, tag: string, position: Vector3, color: Color3)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = Vector3.new(8, 4, 3)
	part.Position = position
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part:AddTag(tag)
	part.Parent = workspace
end

function Greybox.init() end

function Greybox.start()
	local hasTicket = #CollectionService:GetTagged("TicketCounter") > 0
	local hasSnack = #CollectionService:GetTagged("SnackCounter") > 0
	if not hasTicket then
		makeCounter(
			"Ticket Booth (greybox)",
			"TicketCounter",
			Vector3.new(-10, 2, -20),
			Color3.fromRGB(200, 60, 60)
		)
	end
	if not hasSnack then
		makeCounter(
			"Snack Bar (greybox)",
			"SnackCounter",
			Vector3.new(10, 2, -20),
			Color3.fromRGB(240, 200, 60)
		)
	end
end

return Greybox
