--!strict
-- PhotoStrip: a card of paper at the bottom of the screen with a creature's
-- picture on it (D-103, "Catch it on camera"; docs/38-STAR-PHOTOS.md).
-- [Release]
--
--   * A star waits on its carpet: "Glu Glu poses for you!", a Take photo
--     button, an X, and a line that runs out while it waits.
--   * A Rare or an Epic was photographed: its new photo for a few seconds.
--
-- It slides in from under the screen and out again. One at a time: showing
-- another takes the first away. Logic/PhotoLayout says where things go;
-- PhotoController says when.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local PhotoLayout = require(Logic:WaitForChild("PhotoLayout"))

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local PhotoPicture = require(Ui:WaitForChild("PhotoPicture"))
local PhotoWorth = require(Ui:WaitForChild("PhotoWorth"))
local Theme = require(Ui:WaitForChild("Theme"))

local GUI_ORDER = 4 -- with the HUD: under toasts, over the world
local CROSS = 0.62 -- the X that shows, per pixel of the X a finger can hit
local WORTH_AFTER = 0.5 -- seconds: once it has slid in
local SLIDE_IN = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SLIDE_OUT = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

export type Props = {
	species: string,
	photo: PhotoPicture.Photo?, -- nil: the creature just standing there
	title: string,
	line: string,
	worth: string?, -- what the photo adds to the cinema: "⭐ +10"
	seconds: number, -- how long the card may stay: the line at its bottom
	button: string?, -- what its button says; nil: no button
	icon: string?,
	onTap: (() -> ())?,
	onClose: (() -> ())?, -- nil: no X
}

local PhotoStrip = {}

type Shown = {
	root: Frame,
	left: Frame, -- of the line that runs out
	resized: RBXScriptConnection,
}

local screen: ScreenGui? = nil
local shown: Shown? = nil

local function getScreen(): ScreenGui
	local existing = screen
	if existing then
		return existing
	end
	local gui = Kit.screenGui("PhotoStrip", GUI_ORDER)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = gui
	return gui
end

local function put(object: GuiObject, box: PhotoLayout.Box)
	object.Position = UDim2.fromOffset(box.x, box.y)
	object.Size = UDim2.fromOffset(box.w, box.h)
end

-- Under the screen's bottom edge, X and all.
local function below(box: PhotoLayout.Box, height: number): UDim2
	return UDim2.fromOffset(box.x, height + PhotoLayout.TAP)
end

local function takeAway(which: Shown)
	if shown == which then
		shown = nil
	end
	which.resized:Disconnect()
	Kit.forget(which.left)
	local root = which.root
	if root.Parent == nil then
		return
	end
	local height = getScreen().AbsoluteSize.Y
	local home = root.Position
	local out = Kit.tween(root, "position", SLIDE_OUT, {
		Position = UDim2.new(home.X.Scale, home.X.Offset, 0, height + PhotoLayout.TAP),
	})
	out.Completed:Once(function()
		Kit.forget(root)
		root:Destroy()
	end)
end

-- Shows the card. Call the function it returns to take it away.
function PhotoStrip.show(props: Props): () -> ()
	local gui = getScreen()
	local old = shown
	if old then
		takeAway(old)
	end

	local root = Instance.new("Frame")
	root.Name = "Card"
	root.Active = true -- a tap beside its button is not a tap on the world
	Kit.surface(root, Theme.Colors.creamTop, Theme.Colors.creamBottom, UDim.new(0.16, 0))

	local picture = PhotoPicture.new(root, {
		species = props.species,
		photo = props.photo or { stars = 1 },
		bare = true,
		name = "Portrait",
	})
	picture.ClipsDescendants = true
	Kit.corner(picture, UDim.new(0.12, 0))
	local worth = if props.worth then PhotoWorth.new(root, props.worth, WORTH_AFTER) else nil
	local title = Kit.label(root, {
		name = "Title",
		text = props.title,
		color = Theme.Colors.ink,
		align = Enum.TextXAlignment.Left,
		minText = 9,
		maxText = 26,
	})
	local line = Kit.label(root, {
		name = "Line",
		text = props.line,
		color = Theme.Cards.dim,
		align = Enum.TextXAlignment.Left,
		minText = 8,
		maxText = 19,
	})
	title.TextYAlignment = Enum.TextYAlignment.Bottom
	line.TextYAlignment = Enum.TextYAlignment.Top

	local time = Instance.new("Frame")
	time.Name = "Time"
	time.BackgroundColor3 = Theme.Colors.ink
	time.BackgroundTransparency = 0.82
	time.BorderSizePixel = 0
	Kit.corner(time, UDim.new(0.5, 0))
	local left = Instance.new("Frame")
	left.Name = "Left"
	left.BackgroundColor3 = Theme.Colors.gold
	left.BorderSizePixel = 0
	left.Size = UDim2.fromScale(1, 1)
	Kit.corner(left, UDim.new(0.5, 0))
	left.Parent = time
	time.Parent = root

	local gone = false
	local card: Shown
	local function hide()
		if not gone then
			gone = true
			takeAway(card)
		end
	end

	local button: TextButton? = nil
	if props.button then
		local made = Kit.button(root, {
			name = "Go",
			text = props.button,
			icon = props.icon,
			style = "gold",
			maxText = 26,
		})
		made.Activated:Connect(function()
			if not gone and props.onTap then
				props.onTap()
			end
		end)
		button = made
	end

	local cross: TextButton? = nil
	if props.onClose then
		-- As big as a finger, with a small X in the middle of it.
		local hit = Instance.new("TextButton")
		hit.Name = "Close"
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.ZIndex = 5
		local face = Kit.button(hit, {
			name = "Face",
			icon = "close",
			style = "stop",
			size = UDim2.fromScale(CROSS, CROSS),
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
		})
		local function close()
			if not gone and props.onClose then
				hide()
				props.onClose()
			end
		end
		hit.Activated:Connect(close)
		face.Activated:Connect(close)
		hit.Parent = root
		cross = hit
	end

	local function fit(): PhotoLayout.Box?
		local size = gui.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return nil
		end
		local layout = PhotoLayout.invite(size.X, size.Y, button ~= nil)
		root.Size = UDim2.fromOffset(layout.card.w, layout.card.h)
		put(picture, layout.picture)
		put(title, layout.title)
		put(line, layout.line)
		put(time, layout.time)
		if worth then
			put(worth, layout.worth)
		end
		if button then
			put(button, layout.go)
		end
		if cross then
			put(cross, layout.close)
		end
		return layout.card
	end
	local home = fit()
	card = {
		root = root,
		left = left,
		resized = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			local box = fit()
			if box then
				Kit.forget(root)
				root.Position = UDim2.fromOffset(box.x, box.y)
			end
		end),
	}
	shown = card
	if home then
		if GuiService.ReducedMotionEnabled then
			root.Position = UDim2.fromOffset(home.x, home.y)
		else
			root.Position = below(home, gui.AbsoluteSize.Y)
			Kit.tween(root, "position", SLIDE_IN, { Position = UDim2.fromOffset(home.x, home.y) })
		end
	end
	root.Parent = gui
	Kit.tween(left, "size", TweenInfo.new(math.max(props.seconds, 0.1), Enum.EasingStyle.Linear), {
		Size = UDim2.fromScale(0, 1),
	})
	return hide
end

return PhotoStrip
