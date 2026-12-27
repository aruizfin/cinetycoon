--!strict
-- PhotoScreen: what is on the screen while the photo camera is out (D-103,
-- "Catch it on camera"; docs/36-STAR-PHOTOS.md). [Release]
--
--   * On top: who poses, what to wait for ("Snap when Glu Glu's brain
--     freezes!") and a line that runs out.
--   * In the middle: the star, between the corners of a viewfinder.
--   * On the left: a photo of the moment to wait for, and the three photos
--     of this visit as they are taken.
--   * On the right: a big round button. A tap anywhere on the picture takes
--     a photo too, so the eyes stay on the star.
--   * After a photo: a white flash, its stars one by one, and what it
--     caught ("Too early!").
--
-- A photo is taken as the finger comes DOWN: a tenth of a second counts.
-- Logic/PhotoLayout says where things go; PhotoController has the camera,
-- the clock and the score. Looks only.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local PhotoLayout = require(Logic:WaitForChild("PhotoLayout"))
local PhotoWords = require(Logic:WaitForChild("PhotoWords"))

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local PhotoPicture = require(Ui:WaitForChild("PhotoPicture"))
local PhotoStars = require(Ui:WaitForChild("PhotoStars"))
local Theme = require(Ui:WaitForChild("Theme"))

local GUI_ORDER = 7 -- over everything the game has
local CORNER = 0.13 -- a viewfinder corner's arm, per pixel of the viewfinder's height
local STAR_GAP = 0.09 -- seconds between the stars of a photo popping up
local VERDICT_SECONDS = 1.15 -- then its words and stars go
local OVER = 80 -- px: the dark top edge starts this much higher, under Roblox's bar
local TILTS = { -4, 3, -2 } -- degrees: the photos lie as they fall
local FLASH = TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local LAND = TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

export type Shot = {
	stars: number,
	verdict: PhotoWords.Verdict,
	action: string?,
	at: number,
}

export type Props = {
	species: string,
	name: string, -- "Glu Glu Tricheco"
	tip: string,
	action: string, -- the move to catch, at its best
	best: number,
	shots: number,
	onSnap: () -> (),
	onClose: () -> (),
}

export type Screen = {
	-- The viewfinder, in px of the whole screen, and that screen's height:
	-- what the lens is set by.
	view: () -> (PhotoLayout.Box, number),
	setTime: (share: number) -> (), -- of the time the camera is out, 1 to 0
	-- Photo `index` was taken: the flash, its stars and words, its print.
	taken: (index: number, shot: Shot, left: number) -> (),
	-- The server saw another photo than this screen did: its print changes.
	correct: (index: number, shot: Shot, left: number) -> (),
	destroy: () -> (),
}

local PhotoScreen = {}

local function put(object: GuiObject, box: PhotoLayout.Box)
	object.Position = UDim2.fromOffset(box.x, box.y)
	object.Size = UDim2.fromOffset(box.w, box.h)
end

local function bar(parent: Instance, name: string, color: Color3, clear: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = clear
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

-- The four corners of the viewfinder, each two white bars.
local function corners(parent: Instance): (box: PhotoLayout.Box) -> ()
	local bars: { { frame: Frame, x: number, y: number, flat: boolean } } = {}
	for _, x in { 0, 1 } do
		for _, y in { 0, 1 } do
			for _, flat in { true, false } do
				table.insert(bars, {
					frame = bar(parent, "Corner", Theme.Colors.text, 0.12),
					x = x,
					y = y,
					flat = flat,
				})
			end
		end
	end
	return function(box: PhotoLayout.Box)
		local arm = math.floor(box.h * CORNER)
		local thick = math.clamp(math.floor(box.h * 0.011), 3, 7)
		for _, piece in bars do
			local w = if piece.flat then arm else thick
			local h = if piece.flat then thick else arm - thick
			-- The upright bar starts where the flat one ends: they never
			-- overlap, which would show through.
			local inset = if piece.flat then 0 else thick
			local left = if piece.x == 0 then box.x else box.x + box.w - w
			local top = if piece.y == 0 then box.y + inset else box.y + box.h - h - inset
			piece.frame.Position = UDim2.fromOffset(left, top)
			piece.frame.Size = UDim2.fromOffset(w, h)
		end
	end
end

function PhotoScreen.new(props: Props): Screen
	local gui = Kit.screenGui("PhotoCamera", GUI_ORDER)

	-- The picture itself: a tap anywhere on it is a photo.
	local picture = Instance.new("TextButton")
	picture.Name = "Picture"
	picture.BackgroundTransparency = 1
	picture.AutoButtonColor = false
	picture.Text = ""
	picture.Size = UDim2.fromScale(1, 1)
	picture.ZIndex = 1
	picture.MouseButton1Down:Connect(function()
		props.onSnap()
	end)
	picture.Parent = gui

	-- The top edge is darker: the words stand out on any sky and any wall.
	local shade = bar(gui, "Shade", Theme.Colors.ink, 0)
	local fall = Instance.new("UIGradient")
	fall.Rotation = 90
	fall.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(0.75, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	fall.Parent = shade

	local placeCorners = corners(gui)
	local title = Kit.label(gui, { name = "Title", text = props.name, maxText = 54, stroke = true })
	local tip = Kit.label(gui, {
		name = "Tip",
		text = props.tip,
		color = Theme.Colors.heading,
		maxText = 34,
		stroke = true,
	})
	local time = bar(gui, "Time", Theme.Colors.ink, 0.45)
	Kit.corner(time, UDim.new(0.5, 0))
	local timeLeft = bar(time, "Left", Theme.Colors.gold, 0)
	timeLeft.Size = UDim2.fromScale(1, 1)
	Kit.corner(timeLeft, UDim.new(0.5, 0))

	local close = Kit.button(gui, { name = "Close", icon = "close", style = "stop" })
	close.ZIndex = 5
	close.Activated:Connect(function()
		props.onClose()
	end)

	local target = PhotoPicture.new(gui, {
		species = props.species,
		photo = { stars = 3, action = props.action, at = props.best },
		title = "Wait for this",
		outlined = true,
		name = "Target",
		rotation = -3,
	})
	target.ZIndex = 3

	local left = Instance.new("Frame")
	left.Name = "PhotosLeft"
	left.BackgroundTransparency = 1
	left.Parent = gui
	local leftIcon = Kit.icon(left, "camera", { name = "Icon", size = UDim2.fromScale(1, 1) })
	leftIcon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	local leftLabel = Kit.label(left, {
		name = "Count",
		text = PhotoWords.left(props.shots),
		align = Enum.TextXAlignment.Left,
		minText = 9,
		maxText = 24,
		stroke = true,
	})

	-- The places of the photos to come.
	local slots: { Frame } = {}
	local prints: { [number]: Frame } = {}
	for index = 1, props.shots do
		local slot = bar(gui, `Slot{index}`, Theme.Colors.ink, 0.62)
		Kit.corner(slot, UDim.new(0.08, 0))
		local rim = Kit.stroke(slot, Theme.Colors.text, 2)
		rim.Transparency = 0.35
		slot.ZIndex = 2
		table.insert(slots, slot)
	end

	-- The button under the thumb.
	local snap = Kit.button(gui, { name = "Snap", style = "gold" })
	local round = snap:FindFirstChildOfClass("UICorner")
	if round then
		round.CornerRadius = UDim.new(0.5, 0)
	end
	snap.ZIndex = 4
	local snapIcon = Kit.icon(snap, "camera", {
		name = "Camera",
		size = UDim2.fromScale(0.52, 0.52),
		position = UDim2.fromScale(0.5, 0.37),
		anchor = Vector2.new(0.5, 0.5),
	})
	snapIcon.ZIndex = 3
	local snapLabel = Kit.label(snap, {
		name = "Word",
		text = "Snap!",
		size = UDim2.fromScale(0.78, 0.25),
		position = UDim2.fromScale(0.5, 0.71),
		anchor = Vector2.new(0.5, 0.5),
		color = snap.TextColor3,
		maxText = 36,
		stroke = true,
	})
	snapLabel.ZIndex = 3
	snap.MouseButton1Down:Connect(function()
		props.onSnap()
	end)

	-- What the last photo caught, over the picture.
	local stars: Frame? = nil
	local verdict = Kit.label(gui, { name = "Verdict", maxText = 72, stroke = true })
	verdict.ZIndex = 4
	verdict.Visible = false

	-- White over everything, for a moment. On a screen of its own: it covers
	-- the notch and Roblox's bar too.
	local flashGui = Kit.screenGui("PhotoFlash", GUI_ORDER + 1, Enum.ScreenInsets.None)
	local flash = bar(flashGui, "Flash", Color3.new(1, 1, 1), 1)
	flash.Size = UDim2.fromScale(1, 1)

	local places = PhotoLayout.camera(1280, 662)
	local height = 662
	local function fit()
		local size = gui.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		height = size.Y
		places = PhotoLayout.camera(size.X, size.Y)
		placeCorners(places.frame)
		-- Out to the screen's very edges, past the notch.
		shade.Position = UDim2.fromOffset(-places.shade.w, -OVER)
		shade.Size = UDim2.fromOffset(places.shade.w * 3, places.shade.h + OVER)
		put(title, places.title)
		put(tip, places.tip)
		put(time, places.time)
		put(close, places.close)
		-- Turned a little, about its own middle.
		put(target, places.target)
		put(left, places.left)
		local high = places.left.h
		leftLabel.Position = UDim2.fromOffset(high + 4, 0)
		leftLabel.Size = UDim2.new(1, -(high + 4), 1, 0)
		for index, slot in slots do
			put(slot, places.slots[index])
			local print = prints[index]
			if print then
				put(print, places.slots[index])
			end
		end
		put(snap, places.snap)
		put(verdict, places.verdict)
		if stars then
			put(stars, places.stars)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	flashGui.Parent = gui.Parent
	fit()

	-- How many are left; after a perfect one there is nothing better to come.
	local function count(shot: Shot, photosLeft: number)
		leftLabel.Text = if shot.stars >= 3
			then PhotoWords.verdict("perfect")
			else PhotoWords.left(photosLeft)
		Kit.styleButton(snap, if photosLeft > 0 then "gold" else "disabled")
		snapLabel.TextColor3 = snap.TextColor3
	end

	-- The photo itself, in its place on the left.
	local function develop(index: number, shot: Shot, lands: boolean)
		local old = prints[index]
		if old then
			old:Destroy()
		end
		local slot = places.slots[index]
		local print = PhotoPicture.new(gui, {
			species = props.species,
			photo = { stars = shot.stars, action = shot.action, at = shot.at },
			rated = true,
			outlined = true,
			name = `Print{index}`,
			rotation = TILTS[(index - 1) % #TILTS + 1],
		})
		print.ZIndex = 3
		prints[index] = print
		put(print, slot)
		if lands and not GuiService.ReducedMotionEnabled then
			local scale = Instance.new("UIScale")
			scale.Scale = 1.7
			scale.Parent = print
			Kit.tween(scale, "scale", LAND, { Scale = 1 })
		end
	end

	local token = 0
	local function hideVerdict()
		verdict.Visible = false
		local row = stars
		stars = nil
		if row then
			row:Destroy()
		end
	end

	local function showVerdict(shot: Shot, stays: boolean)
		hideVerdict()
		token += 1
		local mine = token
		verdict.Text = PhotoWords.verdict(shot.verdict)
		verdict.TextColor3 = if shot.verdict == "perfect" then Theme.Colors.gold else Theme.Colors.text
		verdict.Visible = true
		Kit.pop(verdict, 1.18)
		local row, each = PhotoStars.new(gui, 0, { name = "Stars", size = UDim2.new() })
		row.ZIndex = 4
		put(row, places.stars)
		stars = row
		for index = 1, shot.stars do
			task.delay((index - 1) * STAR_GAP, function()
				local star = each[index]
				if stars == row and star and star:IsA("TextLabel") then
					star.TextTransparency = 0
					Kit.pop(star, 1.45)
				end
			end)
		end
		if not stays then
			task.delay(VERDICT_SECONDS, function()
				if token == mine and gui.Parent then
					hideVerdict()
				end
			end)
		end
	end

	return {
		view = function()
			-- The flash's screen starts at the very corner, under Roblox's bar.
			local whole = flashGui.AbsoluteSize.Y
			local down = gui.AbsolutePosition.Y - flashGui.AbsolutePosition.Y
			local frame = table.clone(places.frame)
			frame.x += gui.AbsolutePosition.X - flashGui.AbsolutePosition.X
			frame.y += down
			return frame, if whole > 0 then whole else height + down
		end,
		setTime = function(share: number)
			timeLeft.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
		end,
		taken = function(index: number, shot: Shot, photosLeft: number)
			flash.BackgroundTransparency = if GuiService.ReducedMotionEnabled then 0.7 else 0.05
			Kit.tween(flash, "fade", FLASH, { BackgroundTransparency = 1 })
			Kit.press(snap)
			develop(index, shot, true)
			showVerdict(shot, photosLeft <= 0)
			count(shot, photosLeft)
		end,
		correct = function(index: number, shot: Shot, photosLeft: number)
			develop(index, shot, false)
			if verdict.Visible then
				showVerdict(shot, photosLeft <= 0)
			end
			count(shot, photosLeft)
		end,
		destroy = function()
			for _, object in { flash :: Instance, verdict, snap } do
				Kit.forget(object)
			end
			gui:Destroy()
			flashGui:Destroy()
		end,
	}
end

return PhotoScreen
