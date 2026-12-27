--!strict
-- PhotoController: the photo camera (D-103, "Catch it on camera";
-- docs/38-STAR-PHOTOS.md). [Release]
--
-- A star stops on the red carpet in front of this player's cinema and makes
-- its moves (Systems/Photos). Then:
--
--   * A card at the bottom says so, with a "Take photo" button (Ui/PhotoStrip).
--     In build mode or a menu, where that place is taken, a notice at the top
--     says it instead; a tap on it does the same.
--   * The button takes the player to the camera, wherever they are: the
--     screen goes black for a moment, everything else on it is put away and
--     the avatar stands still. The game goes on around them.
--   * Three photos (Ui/PhotoScreen). Each is judged by what this screen showed
--     when the finger came down (Logic/PhotoStop.score), so "Perfect!" comes
--     with the flash. The server judges it again by the same rule; what it
--     says counts.
--   * The photo on a card (Ui/PhotoCard), then back to where they were.
--
-- The photo of a Rare or an Epic (PhotoTapController) shows on the small
-- card for a few seconds. A frame that turned silver or gold is a notice.
--
-- Display and requests only: the server keeps the clock, the score and the
-- photos.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("Config"))
local Creatures = require(Shared:WaitForChild("Creatures"))
local PhotoLayout = require(Logic:WaitForChild("PhotoLayout"))
local PhotoMoments = require(Logic:WaitForChild("PhotoMoments"))
local PhotoStop = require(Logic:WaitForChild("PhotoStop"))
local PhotoWords = require(Logic:WaitForChild("PhotoWords"))
local Photos = require(Logic:WaitForChild("Photos"))
local RedCarpet = require(Shared:WaitForChild("RedCarpet"))
local StarWallLayout = require(Logic:WaitForChild("StarWallLayout"))

local Controllers = script.Parent
local BuildController = require(Controllers:WaitForChild("BuildController"))
local CreatureController = require(Controllers:WaitForChild("CreatureController"))
local PlotReader = require(Controllers:WaitForChild("PlotReader"))
local ToastController = require(Controllers:WaitForChild("ToastController"))

local Client = Controllers.Parent
local HoldStill = require(Client:WaitForChild("HoldStill"))
local PlayerSettings = require(Client:WaitForChild("PlayerSettings"))
local SoundBank = require(Client:WaitForChild("SoundBank"))
local Ui = Client:WaitForChild("Ui")
local Kit = require(Ui:WaitForChild("Kit"))
local Panels = require(Ui:WaitForChild("Panels"))
local PhotoCard = require(Ui:WaitForChild("PhotoCard"))
local PhotoScreen = require(Ui:WaitForChild("PhotoScreen"))
local PhotoStrip = require(Ui:WaitForChild("PhotoStrip"))

local PANEL = "Photo" -- what Panels says is open while the camera or its card is
local NOTICE = "photo" -- the notice that stays (ToastController.stick)
local STAR_WALL = "star_wall"
local ATTRIBUTE = "Photos" -- Systems/Photos: the album, on the Player
local RENDER_NAME = "PhotoCamera"
local SNAP_ACTION = "PhotoSnap"
local CLOSE_ACTION = "PhotoClose"

local FADE_OUT, FADE_IN = 0.18, 0.28 -- seconds: to black, and back
local OPEN_SECONDS = 2.5 -- the server has this long to take the camera out
local BUILD_SECONDS = 1 -- build mode has this long to give the camera back
local STREAM_SECONDS = 1.5 -- from far away: the star may have to load first
local SNAP_GAP = 0.75 -- seconds from one photo to the next: under two flashes a second
local ANSWER_SECONDS = 1.5 -- after an X, the server has this long to say what is kept
local OVERTIME_SECONDS = 4 -- past its end by this long, the camera goes by itself
local CARD_SECONDS = 7 -- the card stays this long; the first photo's waits
local TAP_SECONDS = 4.5 -- the small photo of a Rare or an Epic
local KICK_SECONDS = 0.35 -- the lens jumps a little closer at a photo...
local KICK = 0.05 -- ...by this much
local TALL = 7.6 -- studs: a star whose height isn't known yet
-- Once the card is up the star walks off, right past the camera: it rises
-- out of the way in the meantime, by this many studs up and back.
local RISE_SECONDS = 1.5
local RISE_UP, RISE_BACK = 7, 3
local HIDE_AGAIN_SECONDS = 0.5 -- how often it looks for new avatars to hide

-- What stays on the screen while the camera is out.
local OURS: { [string]: boolean } = {
	PhotoCamera = true,
	PhotoFlash = true,
	PhotoFade = true,
	PhotoCard = true,
	PhotoCardDark = true,
	TouchGui = true, -- Roblox's own (HoldStill puts it away)
}

type Visit = {
	guestId: number,
	species: string,
	name: string,
	moment: PhotoMoments.Moment,
	goal: PhotoWords.Goal,
	ends: number, -- os.clock() when the star goes on
	mark: CFrame,
	eye: Vector3,
}

type Session = {
	visit: Visit,
	opened: boolean, -- the server took the camera out
	ready: boolean, -- the screen is clear: a press is a photo
	over: boolean, -- the star's stop ended
	leaving: boolean,
	starts: number,
	ends: number,
	left: number,
	shots: { PhotoStop.Shot },
	answered: number, -- how many of them the server has judged
	nextShot: number,
	screen: PhotoScreen.Screen?,
	rise: { at: number, from: CFrame }?, -- since the card is up
	giveBack: (() -> ())?, -- everything as it was before
}

-- The invitation on the screen: `how` it shows ("card" or "notice"), and how
-- to take it away.
type Invited = { guestId: number, how: string, take: () -> () }

local player = Players.LocalPlayer

local PhotoController = {}

local remote: RemoteEvent? = nil
local visit: Visit? = nil
local session: Session? = nil
local invited: Invited? = nil
local tapped: (() -> ())? = nil -- takes the small photo of a Rare or an Epic away
local carding = false -- the photo's card is up
local lastKick = -math.huge

local function request(action: string, ...: any)
	if remote then
		remote:FireServer(action, ...)
	end
end

local function moving(): boolean
	return not GuiService.ReducedMotionEnabled
end

-- THE BLACK BETWEEN HERE AND THERE ---------------------------------------------

local black: Frame? = nil

-- Fades the whole screen to black (`clear` 0) or back (1). Waits for it.
local function fade(clear: number, seconds: number)
	local frame = black
	if frame == nil then
		local gui = Kit.screenGui("PhotoFade", 9, Enum.ScreenInsets.None)
		local made = Instance.new("Frame")
		made.Name = "Black"
		made.BackgroundColor3 = Color3.new(0, 0, 0)
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.Size = UDim2.fromScale(1, 1)
		made.Active = true -- no tap goes through it
		made.Visible = false
		made.Parent = gui
		gui.Parent = player:WaitForChild("PlayerGui")
		black, frame = made, made
	end
	local sheet = frame :: Frame
	sheet.Visible = true
	Kit.tween(sheet, "fade", TweenInfo.new(seconds), { BackgroundTransparency = clear })
	task.wait(seconds)
	if clear >= 1 and sheet.BackgroundTransparency >= 0.99 then
		sheet.Visible = false
	end
end

-- THE STAR ---------------------------------------------------------------------

local function starOf(guestId: number): Model?
	return PlotReader.guest(player.UserId, guestId)
end

local function tallOf(model: Model?): number
	local tall = if model then model:GetAttribute("Height") else nil
	return if type(tall) == "number" then tall else TALL
end

-- WHAT IS IN THE WAY -----------------------------------------------------------

-- Puts away every other screen, the avatars, the star's own label and the
-- camera on its tripod (the player looks through it). Gives what to do every
-- frame, and what brings all of it back.
local function clearView(guestId: number): (() -> (), () -> ())
	local gui = player:WaitForChild("PlayerGui")
	local screens: { ScreenGui } = {}
	local labels: { BillboardGui } = {}
	local parts: { BasePart }, decals: { Decal } = {}, {} -- the avatars'
	local lookedAt = -math.huge

	local function putAway(screen: Instance)
		if screen:IsA("ScreenGui") and screen.Enabled and not OURS[screen.Name] then
			screen.Enabled = false
			table.insert(screens, screen)
		end
	end
	for _, screen in gui:GetChildren() do
		putAway(screen)
	end
	local added = gui.ChildAdded:Connect(putAway)

	local tripod: { BasePart } = {}
	for _, carpet in CollectionService:GetTagged(RedCarpet.TAG) do
		if carpet:GetAttribute(RedCarpet.OWNER) == player.UserId then
			for _, item in carpet:GetChildren() do
				if item:IsA("BasePart") and string.sub(item.Name, 1, 6) == "Tripod" then
					table.insert(tripod, item)
				end
			end
		end
	end

	local function show(clear: number)
		for _, part in tripod do
			part.LocalTransparencyModifier = clear
		end
		for _, part in parts do
			part.LocalTransparencyModifier = clear
		end
		for _, decal in decals do
			decal.LocalTransparencyModifier = clear
		end
	end

	-- Every frame: Roblox's own camera script shows the avatar again.
	local function step()
		local now = os.clock()
		if now - lookedAt >= HIDE_AGAIN_SECONDS then
			lookedAt = now
			table.clear(parts)
			table.clear(decals)
			for _, other in Players:GetPlayers() do
				local character = other.Character
				for _, item in if character then character:GetDescendants() else {} do
					if item:IsA("BasePart") then
						table.insert(parts, item)
					elseif item:IsA("Decal") then
						table.insert(decals, item)
					end
				end
			end
			local star = starOf(guestId)
			if star then
				for _, item in star:GetDescendants() do
					if item:IsA("BillboardGui") and item.Enabled then
						item.Enabled = false
						table.insert(labels, item)
					end
				end
			end
		end
		show(1)
	end

	return step,
		function()
			added:Disconnect()
			for _, screen in screens do
				screen.Enabled = true
			end
			for _, label in labels do
				label.Enabled = true
			end
			show(0)
		end
end

-- A photographer's lens: what is behind the star's wall goes soft.
local function softBehind(parent: Instance, far: number): Instance?
	if PlayerSettings.lowEffects() then
		return nil
	end
	local blur = Instance.new("DepthOfFieldEffect")
	blur.Name = "PhotoLens"
	blur.FocusDistance = far
	blur.InFocusRadius = 12
	blur.NearIntensity = 0
	blur.FarIntensity = 0.55
	blur.Parent = parent
	return blur
end

-- TAKING THE CAMERA ------------------------------------------------------------

local snap: () -> ()
local close: () -> ()

local function kick(now: number): number
	local since = (now - lastKick) / KICK_SECONDS
	return if since < 1 then KICK * (1 - since) ^ 2 else 0
end

-- The card is up: the camera rises, or the star fills the screen behind it
-- on its way to the cinema.
local function rise(current: Session, camera: Camera)
	if not moving() then
		return
	end
	local now = os.clock()
	local start = current.rise or { at = now, from = camera.CFrame }
	current.rise = start
	local mark, eye = current.visit.mark.Position, current.visit.eye
	local away = (eye - mark) * Vector3.new(1, 0, 1)
	local over = eye + Vector3.yAxis * RISE_UP + away.Unit * RISE_BACK
	local done = math.clamp((now - start.at) / RISE_SECONDS, 0, 1)
	local share = 0.5 - math.cos(done * math.pi) / 2 -- slow at both ends
	camera.CFrame = start.from:Lerp(CFrame.lookAt(over, mark), share)
end

-- Points the camera at the star so that it stands in the viewfinder.
local function aim(current: Session, tall: number)
	local camera = Workspace.CurrentCamera
	local screen = current.screen
	if camera == nil then
		return
	elseif screen == nil then
		rise(current, camera)
		return
	end
	local now = os.clock()
	local eye = current.visit.eye
	local middle = current.visit.mark.Position + Vector3.yAxis * tall / 2
	local box, height = screen.view()
	local lens = PhotoLayout.lens(tall, (middle - eye).Magnitude, box, height)
	local sway = if moving()
		then CFrame.Angles(math.sin(now * 0.9) * 0.0022, math.sin(now * 0.7 + 1) * 0.0028, 0)
		else CFrame.identity
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(eye, middle) * CFrame.Angles(lens.pitch, 0, 0) * sway
	camera.FieldOfView = lens.fov * (1 - kick(now))
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
end

-- The screen is black: put everything away and set the camera up.
local function take(current: Session)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local was = { kind = camera.CameraType, cframe = camera.CFrame, fov = camera.FieldOfView }
	if was.kind == Enum.CameraType.Scriptable then
		was.kind = Enum.CameraType.Custom -- build mode still had it: it is done with it
	end
	local visiting = current.visit
	local moment = visiting.moment
	HoldStill.on()
	local hideAvatars, bringBack = clearView(visiting.guestId)
	current.screen = PhotoScreen.new({
		species = visiting.species,
		name = visiting.name,
		tip = moment.wait,
		action = moment.action,
		best = moment.best,
		shots = Config.Photos.shots,
		onSnap = function()
			snap()
		end,
		onClose = function()
			close()
		end,
	})
	local blur = softBehind(camera, (visiting.mark.Position - visiting.eye).Magnitude)
	local function onKey(action: string, state: Enum.UserInputState): Enum.ContextActionResult
		if UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass -- typing in the chat
		end
		if state == Enum.UserInputState.Begin then
			if action == SNAP_ACTION then
				snap()
			else
				close()
			end
		end
		return Enum.ContextActionResult.Sink
	end
	-- Over HoldStill, which sinks the same keys.
	local over = Enum.ContextActionPriority.High.Value + 1
	ContextActionService:BindActionAtPriority(
		SNAP_ACTION,
		onKey,
		false,
		over,
		Enum.KeyCode.Space,
		Enum.KeyCode.ButtonA,
		Enum.KeyCode.ButtonR2
	)
	ContextActionService:BindActionAtPriority(CLOSE_ACTION, onKey, false, over, Enum.KeyCode.ButtonB)

	-- After build mode's own (Camera + 1), should it still be flying back.
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 2, function()
		hideAvatars()
		aim(current, tallOf(starOf(visiting.guestId)))
		local screen = current.screen
		if screen then
			local whole = math.max(current.ends - current.starts, 0.1)
			screen.setTime((current.ends - os.clock()) / whole)
		end
	end)
	current.giveBack = function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
		ContextActionService:UnbindAction(SNAP_ACTION)
		ContextActionService:UnbindAction(CLOSE_ACTION)
		local screen = current.screen
		current.screen = nil
		if screen then
			screen.destroy()
		end
		if blur then
			blur:Destroy()
		end
		bringBack()
		local now = Workspace.CurrentCamera
		if now then
			now.CFrame = was.cframe
			now.FieldOfView = was.fov
			now.CameraType = was.kind
		end
		HoldStill.off()
	end
end

-- Back to where the player was. Waits for the black.
local function leave(current: Session)
	if current.leaving then
		return
	end
	current.leaving = true
	current.ready = false
	fade(0, FADE_OUT)
	local giveBack = current.giveBack
	current.giveBack = nil
	if giveBack then
		giveBack()
	end
	if session == current then
		session = nil
		Panels.release(PANEL)
	end
	fade(1, FADE_IN)
end

-- THE INVITATION ---------------------------------------------------------------

local enter: () -> ()

-- How it should show now: "" when it should not.
local function howNow(): string
	local star = visit
	if star == nil or session or carding or tapped or star.ends - os.clock() <= 0.3 then
		return ""
	elseif BuildController.isOpen() or Panels.current() ~= nil then
		return "notice"
	end
	return "card"
end

-- Shows it, moves it or takes it away, as things stand now.
local function invite()
	local star = visit
	local how = howNow()
	local shown = invited
	if shown and (star == nil or shown.guestId ~= star.guestId or shown.how ~= how) then
		invited = nil
		shown.take()
		shown = nil
	end
	if star == nil or how == "" or shown then
		return
	end
	local title = PhotoWords.invite(star.name)
	if how == "notice" then
		ToastController.stick(NOTICE, `{title} Tap to take a photo.`, "rarity", enter)
		invited = {
			guestId = star.guestId,
			how = how :: string,
			take = function()
				ToastController.unstick(NOTICE)
			end,
		}
		return
	end
	invited = {
		guestId = star.guestId,
		how = how :: string,
		take = PhotoStrip.show({
			species = star.species,
			title = title,
			line = PhotoWords.inviteLine(star.goal),
			seconds = star.ends - os.clock(),
			button = "Take photo",
			icon = "camera",
			onTap = enter,
			onClose = function()
				request("close") -- the star goes on to the ticket line
				visit = nil
				invited = nil
			end,
		}),
	}
end

-- "Take photo": to the camera.
function enter()
	local star = visit
	if star == nil or session or carding then
		return
	end
	local made: Session = {
		visit = star,
		opened = false,
		ready = false,
		over = false,
		leaving = false,
		starts = 0,
		ends = math.huge,
		left = Config.Photos.shots,
		shots = {},
		answered = 0,
		nextShot = 0,
		screen = nil,
		giveBack = nil,
	}
	session = made
	invite() -- it goes
	Panels.occupy(PANEL)
	request("open")
	fade(0, FADE_OUT)
	if BuildController.isOpen() then
		BuildController.toggle()
	end
	-- Under the black: the server's yes, the camera from build mode, and the
	-- star, which may still be loading for a player from far away.
	local began = os.clock()
	while true do
		local waited = os.clock() - began
		local camera = Workspace.CurrentCamera
		local free = camera ~= nil and camera.CameraType ~= Enum.CameraType.Scriptable
		local there = starOf(star.guestId) ~= nil
		if made.over or waited > OPEN_SECONDS then
			break
		elseif made.opened and (free or waited > BUILD_SECONDS) and (there or waited > STREAM_SECONDS) then
			break
		end
		task.wait()
	end
	if not made.opened or made.over then
		-- It left in that very moment.
		leave(made)
		ToastController.show(PhotoWords.missed(star.name), "info")
		return
	end
	take(made)
	fade(1, FADE_IN)
	made.ready = true
	-- Should the server's word that it is over get lost.
	while session == made and not made.leaving do
		if os.clock() > made.ends + OVERTIME_SECONDS and not carding then
			leave(made)
			break
		end
		task.wait(0.5)
	end
end

-- PHOTOS -----------------------------------------------------------------------

function snap()
	local current = session
	local now = os.clock()
	if current == nil or not current.ready or current.leaving or current.over then
		return
	end
	local screen = current.screen
	if screen == nil or current.left <= 0 or now < current.nextShot then
		return
	end
	local model = starOf(current.visit.guestId)
	local action: string?, serial: number, seconds: number = nil, 0, 0
	if model then
		action, serial, seconds = CreatureController.actionOf(model)
	end
	local moment = current.visit.moment
	local shot = PhotoStop.score(moment, action, seconds, Config.Photos.graceSeconds)
	request("snap", if action then serial else nil, seconds)
	table.insert(current.shots, shot)
	current.left = if shot.stars >= 3 then 0 else current.left - 1
	current.nextShot = now + SNAP_GAP
	lastKick = if moving() then now else -math.huge
	SoundBank.playCue(Audio.star.shutter)
	if shot.stars >= 3 then
		SoundBank.playCue(Audio.star.cheer)
	end
	screen.taken(#current.shots, shot, current.left)
end

-- The X: what was taken so far is kept, and the star goes on.
function close()
	local current = session
	if current == nil or not current.ready or current.leaving or current.over then
		return
	end
	current.ready = false
	visit = nil
	request("close")
	if #current.shots == 0 then
		leave(current)
		return
	end
	task.delay(ANSWER_SECONDS, function()
		if session == current and not carding then
			leave(current)
		end
	end)
end

-- THE PHOTO AFTERWARDS -----------------------------------------------------------

local function hang()
	BuildController.openOnAward(STAR_WALL)
end

local function shotOf(value: unknown): PhotoStop.Shot?
	if type(value) ~= "table" then
		return nil
	end
	local data = value :: { [string]: any }
	if type(data.stars) ~= "number" or type(data.verdict) ~= "string" then
		return nil
	end
	return {
		stars = data.stars,
		verdict = data.verdict :: PhotoStop.Verdict,
		action = if type(data.action) == "string" then data.action else nil,
		at = if type(data.at) == "number" then data.at else 0,
	}
end

local function onKept(data: { [string]: any })
	local species, rarity, stars, album = data.species, data.rarity, data.stars, data.photo
	local info = if type(species) == "string" then Creatures.getSpecies(species) else nil
	if info == nil or type(rarity) ~= "string" or type(stars) ~= "number" or type(album) ~= "table" then
		return
	end
	local outcome: PhotoWords.Outcome = data.outcome
	local stands = data.hangs == true -- a Star Wall stands in the cinema
	-- What the photo adds to it.
	local worth: number? = if type(data.appeal) == "number" and data.appeal > 0 then data.appeal else nil
	-- This visit's photo, which may not be the one that stays on the wall. The
	-- star signs the one on the wall, so that one is on the card then.
	local shown: { [string]: any } = if outcome == "signed" then album else data
	local photo: PhotoCard.Photo = {
		stars = if type(shown.stars) == "number" then shown.stars else stars,
		action = if type(shown.action) == "string" then shown.action else nil,
		at = if type(shown.at) == "number" then shown.at else 0,
		signed = album.signed == true and (outcome == "signed" or stars >= 3),
	}
	local star = rarity == "Legendary" or rarity == "Mythic"
	if not star then
		-- A tap on a Rare or an Epic: small, and gone in a moment.
		SoundBank.playCue(Audio.star.shutter)
		local old = tapped
		if old then
			old()
		end
		local takeAway: () -> ()
		local function done()
			if tapped == takeAway then
				tapped = nil
				takeAway()
				invite()
			end
		end
		tapped = function() end -- the star's invitation makes room first
		invite()
		takeAway = PhotoStrip.show({
			species = info.id,
			photo = photo,
			title = PhotoWords.signature(info.displayName),
			line = PhotoWords.outcome(outcome, stands),
			worth = worth,
			seconds = TAP_SECONDS,
			button = if stands then nil else "Hang it",
			icon = if stands then nil else "photo",
			style = "go", -- it places the wall, like the card's
			onTap = function()
				done()
				hang()
			end,
			onClose = nil,
		})
		tapped = takeAway
		task.delay(TAP_SECONDS, done)
		return
	end

	carding = true
	invite()
	local current = session
	if current then
		local screen = current.screen
		current.screen = nil
		if screen then
			screen.destroy() -- the card is over the carpet, where the star walks off
		end
	else
		Panels.occupy(PANEL)
	end
	SoundBank.playCue(if outcome == "worse" then Audio.ui.tap else Audio.ui.success)
	local hangs = false
	local all = Photos.count(Photos.decode(player:GetAttribute(ATTRIBUTE))) -- with this one
	PhotoCard.show({
		species = info.id,
		photo = photo,
		name = info.displayName,
		title = PhotoWords.title(outcome, stars, all <= 1),
		line = PhotoWords.outcome(outcome, stands),
		more = PhotoWords.nextTime(album, rarity, Config.Photos),
		worth = worth,
		have = all,
		all = #StarWallLayout.SPOTS,
		new = outcome == "new",
		signs = outcome == "signed",
		hang = if stands
			then nil
			else function()
				hangs = true
			end,
		seconds = if stands then CARD_SECONDS else nil,
		onClose = function()
			if current and session == current then
				leave(current)
			else
				Panels.release(PANEL)
			end
			carding = false
			invite()
			if hangs then
				hang()
			end
		end,
	})
end

-- NEWS FROM THE SERVER -----------------------------------------------------------

local function onStop(data: { [string]: any })
	local species = data.species
	local info = if type(species) == "string" then Creatures.getSpecies(species) else nil
	local moment = if info then PhotoMoments.of(info.id) else nil
	if
		info == nil
		or moment == nil
		or type(data.guestId) ~= "number"
		or type(data.seconds) ~= "number"
		or typeof(data.mark) ~= "CFrame"
		or typeof(data.camera) ~= "Vector3"
	then
		return
	end
	local star: Visit = {
		guestId = data.guestId,
		species = info.id,
		name = info.displayName,
		moment = moment,
		goal = data.goal :: PhotoWords.Goal,
		ends = os.clock() + data.seconds,
		mark = data.mark,
		eye = data.camera,
	}
	visit = star
	invite()
end

local function onNews(value: unknown)
	if type(value) ~= "table" then
		return
	end
	local data = value :: { [string]: any }
	local kind = data.kind
	local current = session
	if kind == "stop" then
		onStop(data)
	elseif kind == "open" then
		if current and type(data.seconds) == "number" then
			current.opened = true
			current.starts = os.clock()
			current.ends = current.starts + data.seconds
		end
	elseif kind == "taken" then
		-- The server's judgement of the oldest photo it had not judged yet.
		local shot = shotOf(data)
		if current and shot then
			current.answered += 1
			local index = current.answered
			local mine = current.shots[index]
			if mine and (mine.stars ~= shot.stars or mine.verdict ~= shot.verdict) then
				current.shots[index] = shot
				current.left = if type(data.left) == "number" then data.left else current.left
				local screen = current.screen
				if screen then
					screen.correct(index, shot, current.left)
				end
			end
		end
	elseif kind == "over" then
		visit = nil
		if current then
			current.over = true
			if data.kept ~= true and current.opened then
				leave(current)
			end
		end
		invite()
	elseif kind == "kept" then
		onKept(data)
	elseif kind == "frame" then
		local info = if type(data.species) == "string" then Creatures.getSpecies(data.species) else nil
		if info and type(data.visits) == "number" then
			local frame: PhotoWords.Frame = data.frame
			ToastController.show(PhotoWords.framed(info.displayName, frame, data.visits), "success")
		end
	end
end

-- Whether the camera or its card has the screen.
function PhotoController.isOpen(): boolean
	return session ~= nil or carding
end

function PhotoController.init() end

function PhotoController.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local asks, news = remotes:WaitForChild("PhotoRequest"), remotes:WaitForChild("PhotoNews")
	assert(asks:IsA("RemoteEvent"), "PhotoRequest must be a RemoteEvent")
	assert(news:IsA("RemoteEvent"), "PhotoNews must be a RemoteEvent")
	remote = asks
	news.OnClientEvent:Connect(onNews)
	BuildController.onChanged(function()
		invite()
	end)
	Panels.onChanged(function()
		invite()
	end)
	-- The star goes when its time is up, also when nobody says so.
	while true do
		task.wait(0.5)
		local star = visit
		if star and os.clock() > star.ends + OVERTIME_SECONDS and session == nil then
			visit = nil
		end
		invite()
	end
end

return PhotoController
