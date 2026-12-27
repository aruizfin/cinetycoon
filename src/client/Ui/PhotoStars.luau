--!strict
-- PhotoStars: the stars a photo got, one to three, side by side (D-103,
-- "Catch it on camera"; docs/38-STAR-PHOTOS.md). [Release]
--
-- Under a photo on the wall (Ui/PhotoPicture), over the camera's picture and
-- on the card afterwards (PhotoController). The ones it didn't get are
-- there too, dark: there is more to win. The same stars as on the cinema
-- stars' chip (StarsController).

local Kit = require(script.Parent:WaitForChild("Kit"))

local PhotoStars = {}

local COUNT = 3
local GAP = 0.12 -- between two, per pixel of their height
local LIT, UNLIT = "star", "star_off" -- a star it got, and one it didn't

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
		local star = Kit.icon(
			row,
			if index <= count then LIT else UNLIT,
			{ name = `Star{index}`, anchor = Vector2.new(0.5, 0.5) }
		)
		-- Square, by the row's height, whatever its width is.
		star.SizeConstraint = Enum.SizeConstraint.RelativeYY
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

-- One of the row's stars is won: it lights up and is stamped on.
function PhotoStars.win(star: GuiObject)
	Kit.setIcon(star, LIT)
	Kit.stamp(star)
end

return PhotoStars
