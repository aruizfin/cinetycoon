--!strict
-- AnnouncementController: shows server-wide announcements, such as
-- "A LEGENDARY guest just joined the line at Andres's cinema!", as a gold chat
-- message and a short banner at the top of the screen.
--
-- The text only ever comes from the server (the "Announce" remote is
-- server -> client). The client never sends announcements.
-- [MVP] placeholder banner; the artist can restyle it, keep the data flow.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local BANNER_SECONDS = 4
local GOLD_HEX = "#FFC828"

local player = Players.LocalPlayer

local AnnouncementController = {}

local banner: TextLabel? = nil
local bannerVersion = 0 -- bumped per announcement, so only the newest one fades out

local function escapeRichText(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function showInChat(text: string)
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = channels and channels:FindFirstChild("RBXGeneral")
	if general and general:IsA("TextChannel") then
		general:DisplaySystemMessage(`<font color="{GOLD_HEX}">{escapeRichText(text)}</font>`)
	end
end

local function buildBanner(): TextLabel
	local gui = Instance.new("ScreenGui")
	gui.Name = "Announcements"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10

	local label = Instance.new("TextLabel")
	label.Name = "Banner"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.12)
	label.Size = UDim2.fromScale(0.8, 0.07)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 200, 40)
	label.TextStrokeTransparency = 0
	label.TextTransparency = 1
	label.TextStrokeColor3 = Color3.fromRGB(60, 30, 0)
	label.Text = ""
	label.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")
	return label
end

local function showBanner(text: string)
	local label = banner
	if label == nil then
		return
	end
	label.Text = text
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0
	bannerVersion += 1
	local myVersion = bannerVersion
	task.delay(BANNER_SECONDS, function()
		if bannerVersion ~= myVersion then
			return -- a newer announcement is showing
		end
		TweenService:Create(label, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 })
			:Play()
	end)
end

function AnnouncementController.init() end

function AnnouncementController.start()
	banner = buildBanner()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Announce")
	assert(remote:IsA("RemoteEvent"), "Announce must be a RemoteEvent")
	remote.OnClientEvent:Connect(function(text: unknown)
		if type(text) ~= "string" then
			return
		end
		showInChat(text)
		showBanner(text)
	end)
end

return AnnouncementController
