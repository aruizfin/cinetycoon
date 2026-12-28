--!strict
-- PhotoCard: the photo of this visit, big, and what it is good for (D-103,
-- "Catch it on camera"; docs/38-STAR-PHOTOS.md). [Release]
--
-- An instant photo that develops in front of you, and beside it: a lit sign
-- that says how good it is, where it hangs, a light bulb for every photo
-- there is (a new one's lights up as you look), and what the star's next
-- visit can bring. A star that signs writes its name on it letter by letter.
-- The first one has a "Hang it" button: the Star Wall is won with it (build
-- mode, BuildController).
--
-- Logic/PhotoLayout says where things go, Logic/PhotoWords what it says and
-- PhotoController when. Looks only.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logic = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Logic")
local PhotoLayout = require(Logic:WaitForChild("PhotoLayout"))
local PhotoWords = require(Logic:WaitForChild("PhotoWords"))

local Ui = script.Parent
local Kit = require(Ui:WaitForChild("Kit"))
local PhotoPicture = require(Ui:WaitForChild("PhotoPicture"))
local PhotoWorth = require(Ui:WaitForChild("PhotoWorth"))
local Theme = require(Ui:WaitForChild("Theme"))

local GUI_ORDER = 7 -- where the camera was
local DARK = 0.45 -- how clear the dark behind it is
local TILT = -4 -- degrees
local DEVELOP = TweenInfo.new(1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local UNDEVELOPED = Color3.fromRGB(62, 50, 58)
local SIGN_AFTER = 0.9 -- seconds: once the picture is there
local LETTER_SECONDS = 0.07
local WORTH_AFTER = 0.8 -- seconds: as the picture comes clear

export type Photo = PhotoPicture.Photo

export type Props = {
	species: string,
	photo: Photo,
	name: string,
	title: string,
	line: string,
	more: string?,
	worth: number?, -- the appeal it adds to the cinema
	have: number, -- photos in the album, with this one...
	all: number, -- ...of so many
	new: boolean, -- the first photo of this creature
	signs: boolean, -- it signs now, in front of you
	hang: (() -> ())?, -- its "Hang it" button; nil: the wall already stands
	seconds: number?, -- it goes by itself after this long; nil: it waits
	onClose: () -> (), -- once it is gone, whatever took it away
}

local PhotoCard = {}

local function put(object: GuiObject, box: PhotoLayout.Box)
	object.Position = UDim2.fromOffset(box.x, box.y)
	object.Size = UDim2.fromOffset(box.w, box.h)
end

-- The picture comes out of the dark, like an instant photo's.
local function develop(paper: Frame, signs: boolean)
	local picture = paper:FindFirstChild("Picture")
	if picture == nil then
		return
	end
	local veil = Instance.new("Frame")
	veil.Name = "Undeveloped"
	veil.BackgroundColor3 = UNDEVELOPED
	veil.BorderSizePixel = 0
	veil.Size = UDim2.fromScale(1, 1)
	veil.ZIndex = 4
	veil.Parent = picture
	Kit.tween(veil, "fade", DEVELOP, { BackgroundTransparency = 1 })
	local signature = picture:FindFirstChild("Signature")
	if signs and signature and signature:IsA("TextLabel") then
		local label = signature
		label.MaxVisibleGraphemes = 0
		task.delay(SIGN_AFTER, function()
			for letters = 1, utf8.len(label.Text) or 0 do
				if label.Parent == nil then
					return
				end
				label.MaxVisibleGraphemes = letters
				task.wait(LETTER_SECONDS)
			end
			label.MaxVisibleGraphemes = -1
		end)
	end
end

-- Shows the card. Call the function it returns to take it away.
function PhotoCard.show(props: Props): () -> ()
	local gui = Kit.screenGui("PhotoCard", GUI_ORDER)
	local moving = not GuiService.ReducedMotionEnabled

	-- The dark behind it takes every tap that is not for the card. On a
	-- screen of its own: it reaches under the notch and Roblox's bar.
	local darkGui = Kit.screenGui("PhotoCardDark", GUI_ORDER - 1, Enum.ScreenInsets.None)
	local dark = Instance.new("TextButton")
	dark.Name = "Dark"
	dark.AutoButtonColor = false
	dark.Text = ""
	dark.BackgroundColor3 = Theme.Colors.ink
	dark.BackgroundTransparency = 1
	dark.Size = UDim2.fromScale(1, 1)
	dark.Parent = darkGui
	Kit.tween(dark, "fade", Theme.Tweens.slide, { BackgroundTransparency = DARK })

	local root = Instance.new("Frame")
	root.Name = "Card"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Active = true
	Kit.plate(root, "frame")
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local paper = PhotoPicture.new(root, {
		species = props.species,
		photo = props.photo,
		title = props.name,
		rated = true,
		outlined = true,
		maxText = 40,
		name = "Print",
		rotation = TILT,
	})
	paper.ZIndex = 3
	develop(paper, props.signs)
	local worth = if props.worth then PhotoWorth.new(root, props.worth, WORTH_AFTER) else nil

	local sign = Kit.sign(root, "Sign", props.title, 44)
	sign.ZIndex = 2
	local function words(name: string, text: string, color: Color3, most: number): TextLabel
		local label = Kit.label(root, { name = name, color = color, minText = 9, maxText = most })
		Kit.write(label, text)
		return label
	end
	local line = words("Line", props.line, Theme.Colors.text, 26)
	local more = words("More", props.more or "", Theme.Colors.textDim, 22)
	local lights = Kit.lights(root, "Album", props.all)
	local count = words("Count", PhotoWords.plate(props.have, props.all), Theme.Colors.heading, 20)
	count.TextXAlignment = Enum.TextXAlignment.Left
	lights.set(if props.new then props.have - 1 else props.have)
	if props.new then
		task.delay(WORTH_AFTER, function()
			if root.Parent then
				lights.set(props.have)
			end
		end)
	end

	local gone = false
	local function close()
		if gone then
			return
		end
		gone = true
		Kit.tween(dark, "fade", Theme.Tweens.close, { BackgroundTransparency = 1 })
		local out = Kit.tween(scale, "scale", Theme.Tweens.close, { Scale = if moving then 0.7 else 1 })
		out.Completed:Once(function()
			Kit.forget(dark)
			gui:Destroy()
			darkGui:Destroy()
			props.onClose()
		end)
	end

	local first: TextButton?, second: TextButton?, only: TextButton? = nil, nil, nil
	local hang = props.hang
	if hang then
		local later = Kit.button(root, { name = "Later", text = "Later", style = "plain", maxText = 26 })
		later.Activated:Connect(close)
		local place = Kit.button(root, { name = "Hang", text = "Hang it", style = "gold", maxText = 26 })
		place.Activated:Connect(function()
			if not gone then
				close()
				hang()
			end
		end)
		first, second = later, place
	else
		local done = Kit.button(root, { name = "Done", text = "Done", style = "gold", maxText = 26 })
		done.Activated:Connect(close)
		only = done
	end

	local function fit()
		local size = gui.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local layout = PhotoLayout.card(size.X, size.Y)
		local card = layout.card
		root.Size = UDim2.fromOffset(card.w, card.h)
		root.Position = UDim2.fromOffset(card.x + card.w // 2, card.y + card.h // 2)
		put(paper, layout.photo)
		put(sign, layout.sign)
		put(line, layout.line)
		-- The strip and its words, side by side in the middle.
		local strip = layout.album
		local long = strip.h * Kit.lightsLength(props.all)
		local wordsWide = math.min(strip.h * 6.4, strip.w - long)
		local from = strip.x + (strip.w - long - wordsWide) / 2
		lights.frame.Position = UDim2.fromOffset(from, strip.y)
		lights.frame.Size = UDim2.fromOffset(long, strip.h)
		count.Position = UDim2.fromOffset(from + long + strip.h * 0.5, strip.y - strip.h * 0.25)
		count.Size = UDim2.fromOffset(wordsWide - strip.h * 0.5, strip.h * 1.5)
		put(more, layout.more)
		if worth then
			put(worth, layout.worth)
		end
		if first and second then
			put(first, layout.first)
			put(second, layout.second)
		elseif only then
			put(only, layout.only)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	root.Parent = gui
	local home = Players.LocalPlayer:WaitForChild("PlayerGui")
	darkGui.Parent = home
	gui.Parent = home
	fit()
	if moving then
		scale.Scale = 0.6
		Kit.tween(scale, "scale", Theme.Tweens.open, { Scale = 1 })
		Kit.lightUp(sign)
	end
	local seconds = props.seconds
	if seconds then
		task.delay(seconds, close)
	end
	return close
end

return PhotoCard
