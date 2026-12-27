--!strict
-- PhotoStars: the stars a photo got, one to three, side by side (D-103,
-- "Catch it on camera"; docs/38-STAR-PHOTOS.md). [Release]
--
-- Under a photo on the wall (Ui/PhotoPicture), over the camera's picture and
-- on the card afterwards (PhotoController). The ones it didn't get are
-- there too, faint: there is more to win.
--
-- The stars are emoji (Theme.Emoji.star), as on the cinema stars' chip: the
-- icon set has no plain star, and emoji draw in any font.

local Kit = require(script.Parent:WaitForChild("Kit"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local PhotoStars = {}

local COUNT = 3
local GAP = 0.12 -- between two, per pixel of their height
local FAINT = 0.76 -- a star it didn't get

export type Props = {
	size: UDim2, -- the stars are as tall as this, and sit in its middle
	position: UDim2?,
	anchor: Vector2?,
	name: string?,
}

-- The row, and its stars from the left.
function PhotoStars.new(parent: Instance, count: number, props: Props): (Frame, { GuiObject })
	local row = Instance.new("Frame")
	row.Name = props.name or "Stars"
	row.BackgroundTransparency = 1
	row.Size = props.size
	row.Position = props.position or UDim2.new()
	row.AnchorPoint = props.anchor or Vector2.zero
	local stars: { GuiObject } = {}
	for index = 1, COUNT do
		local star = Kit.label(row, {
			name = `Star{index}`,
			text = Theme.Emoji.star,
			anchor = Vector2.new(0.5, 0.5),
			minText = 1,
			maxText = 200,
		})
		-- Square, by the row's height, whatever its width is.
		star.SizeConstraint = Enum.SizeConstraint.RelativeYY
		star.TextTransparency = if index <= count then 0 else FAINT
		table.insert(stars, star)
	end
	local function spread()
		local size = row.AbsoluteSize
		local step = size.Y * (1 + GAP)
		for index, star in stars do
			star.Position = UDim2.new(0.5, (index - (COUNT + 1) / 2) * step, 0.5, 0)
		end
	end
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(spread)
	spread()
	row.Parent = parent
	return row, stars
end

return PhotoStars
