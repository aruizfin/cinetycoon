--!strict
-- PhotoWorth: the sticker on a new photo that says what it adds to the
-- cinema, "⭐ +20" (D-103, "Catch it on camera"; docs/36-STAR-PHOTOS.md).
-- [Release]
--
-- The same words in the same plum as the ribbon on a decoration's card in
-- build mode (CatalogDrawer, D-082), because it is the same thing: appeal.
-- It pops onto the photo once the picture is there.
--
-- Looks only.

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local Theme = require(Ui:WaitForChild("Theme"))

local TILT = -10 -- degrees: stuck on by hand

local PhotoWorth = {}

-- A sticker with `text` on `parent`, `after` seconds from now. Give it its
-- place and size.
function PhotoWorth.new(parent: Instance, text: string, after: number): Frame
	local sticker = Instance.new("Frame")
	sticker.Name = "Worth"
	sticker.Rotation = TILT
	sticker.ZIndex = 6
	sticker.Visible = false
	Kit.surface(sticker, Theme.Colors.pillTop, Theme.Colors.pillBottom, UDim.new(0.3, 0), 1.5)
	local words = Kit.label(sticker, {
		name = "Text",
		text = text,
		size = UDim2.fromScale(0.86, 0.92),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		color = Theme.Colors.heading,
		minText = 8,
		maxText = 34,
	})
	words.ZIndex = 7
	sticker.Parent = parent
	task.delay(after, function()
		if sticker.Parent then
			sticker.Visible = true
			Kit.pop(sticker)
		end
	end)
	return sticker
end

return PhotoWorth
