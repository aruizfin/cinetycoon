--!strict
-- PhotoWorth: the tag on a new photo that says what it adds to the cinema,
-- a star and "+20" (D-103, "Catch it on camera"; docs/38-STAR-PHOTOS.md).
-- [Release]
--
-- A dark tag with the star of the cinema stars' chip, because it is the same
-- thing: appeal (D-082). It pops onto the photo once the picture is there.
--
-- Looks only.

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))

local TILT = -10 -- degrees: stuck on by hand

local PhotoWorth = {}

-- A tag that says `appeal` on `parent`, `after` seconds from now. Give it
-- its place and size.
function PhotoWorth.new(parent: Instance, appeal: number, after: number): Frame
	local tag = Kit.tag(parent, {
		name = "Worth",
		piece = "chip_dark",
		icon = "star",
		text = `+{appeal}`,
		rotation = TILT,
		minText = 8,
		maxText = 34,
	}).frame
	tag.ZIndex = 6
	tag.Visible = false
	task.delay(after, function()
		if tag.Parent then
			tag.Visible = true
			Kit.pop(tag)
		end
	end)
	return tag
end

return PhotoWorth
