--!strict
-- GuestNpcs: draws each cinema's guests (Decisions D-010, D-012, D-024).
--   Common guests  -> Roblox-avatar people, each in a mix of free Roblox
--                     clothes and hair (D-062), theirs for the visit.
--   Legendary      -> Ciak Ciak Pellicano, Muah Muah Stellina (D-081) or
--                     Glu Glu Tricheco the walrus (D-090): the guest's
--                     species, picked by BoxOffice with its rarity, built
--                     by Shared/Creatures and animated on each client by
--                     CreatureController, which also lights it with its
--                     projector light (D-047). Served, it plays its gag
--                     instead of cheering: "CIAK!", Stellina's "MUAH!" or
--                     the walrus's "GLU GLU!" and brain freeze.
--   Mythic         -> the Golden Pellicano or Diamond Stellina: the same
--                     creatures in gold or diamond, with a rainbow MYTHIC
--                     tag (D-045).
--   Rare and Epic  -> creatures too (D-094): Occhio Occhio Tarsio, Bu Bu
--                     Opossum, Mah Mah Volpe and Hop Hop Scoiattolo (D-096).
--                     They are no stars: no outline and no light, only a
--                     small name tag until they sit.
--                     Each plays its arrival gag as it comes in the door,
--                     walking on, and its served gag at the counter.
--   A creature that fails to build falls back to a placeholder, a glowing
--   avatar with a rarity label (a bigger one for a Legendary or Mythic), so
--   a guest is never lost.
--
-- VISUAL ONLY. Money and rules live in BoxOffice and GuestQueue; this module
-- just reads that state and moves people to match it. If an NPC fails to load,
-- or the per-plot cap is reached, the game still works: you see fewer people.
-- Who is drawn at the cap is Logic/GuestDrawing's: every guest you see walked
-- in from the street, a guest who missed their walk in stays unseen for that
-- visit, and a star is always drawn.
--
-- Full rooms (D-055, Logic/Audience): every guest sitting on a seat shows. A
-- sitting guest with no person drawn (the cap held them back, or they made
-- room for someone coming in) is drawn as a seated figure: a still copy of
-- a guest sitting, 9 plain parts in their colours with a face, holding what
-- they bought (SeatedFigures builds it). A drawn guest who has sat a while
-- makes room that way when someone comes in: their figure takes their place
-- on the seat at once, with what they carry, so the room looks the same and
-- the cap's people go to the lines and the walks (each client swaps the
-- person for the figure in the frame the figure arrives). A guest who sits
-- down unseen fades in on their seat; figures fade out there when their
-- film ends, as their trash appears. A star (Legendary, Mythic) is never a
-- figure. A Rare or an Epic is its own figure (D-094): the same creature
-- model, still in its seat and out of the cap's count. The economy never
-- hears of figures.
--
-- Lifecycle: street -> entrance -> ticket line -> snack line -> seat ->
-- exit -> street. The entrance and exit are squares on the plot's front
-- edge, in front of the way into the cinema the player built (Build.doors,
-- D-049), and the street's ways in and out are the plot's markers aimed at
-- them (docs/04-BUILDING-A-PLOT.md, docs/20-GUEST-ARRIVALS.md): a guest fades in
-- where a way in starts (along the sidewalk, or over the zebra crossing from
-- the plaza), walks it to the entrance, and only then goes to the line, so
-- nobody pops up inside a cinema. BoxOffice sells them a ticket only after
-- Config.GUEST_WALK_IN_SECONDS (plus what aiming made the ways longer), about
-- that walk. A guest who leaves walks out
-- of the exit and along a way out, and fades out at its end (each client
-- fades, GuestFadeController). A plot without street ways falls back to
-- appearing at the entrance and vanishing at the exit. The lines
-- and seats are wherever the player built them (Build). Which seat each
-- guest has, and when they sit and go home, is Shows' (showtimes, D-028
-- PROPOSED): a guest walks up behind their seat and waits there, facing the
-- screen, while its film is on or it has trash; sits once it is clean and
-- empty; and leaves with the whole audience when the film ends. When the
-- player moves or sells a seat, its guest follows it, or gets another seat
-- or goes home (Shows decides).
-- Guests walk around what the player built (Build.route, Logic/GuestPath),
-- through doorways, and pass through it only when there is no way around:
-- they never collide with built items (the "Layout" collision group), so a
-- guest is never stuck. When the player builds in the way of a guest who is
-- walking, that guest turns and goes around it; when the player builds into
-- a line, the guests past its new end leave it (BoxOffice).
--
-- Service feel (D-018): a served guest waves (a placeholder cheers, a
-- creature plays its served gag: the Pellicano snaps "CIAK!") and carries
-- what they ordered to their seat (D-032: popcorn, soda, hot dog, nachos or
-- wings, two at most, one in each hand); a guest who gives up looks grumpy.
--
-- The snack menu (D-032): a guest in the snack line shows their order over
-- their head, and a guest who wanted a food you don't sell shows it with a
-- "?" on the way to their seat. This module only sets the model's
-- SnackOrder / SnackMissed attributes and the "SnackBubble" tag; each client
-- draws the bubble (SnackBubbleController), so icons stay in one place
-- (Ui/Theme).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Logic = Shared:WaitForChild("Logic")
local BuildCatalog = require(Shared:WaitForChild("BuildCatalog"))
local Config = require(Shared:WaitForChild("Config"))
local Creatures = require(Shared:WaitForChild("Creatures"))
local CreatureSpec = require(Logic:WaitForChild("CreatureSpec"))
local Fonts = require(Shared:WaitForChild("Fonts"))
local GuestDrawing = require(Logic:WaitForChild("GuestDrawing"))
local Audience = require(Logic:WaitForChild("Audience"))
local GuestQueue = require(Logic:WaitForChild("GuestQueue"))
local StarLook = require(Logic:WaitForChild("StarLook"))
local WalkPace = require(Logic:WaitForChild("WalkPace"))

local Systems = script.Parent
local Plots = require(Systems:WaitForChild("Plots"))
local BoxOffice = require(Systems:WaitForChild("BoxOffice"))
local Build = require(Systems:WaitForChild("Build"))
local SeatedFigures = require(Systems:WaitForChild("SeatedFigures"))
local Shows = require(Systems:WaitForChild("Shows"))
local Photos = require(Systems:WaitForChild("Photos"))

local FOLDER_NAME = "Guests" -- reserved: the code owns this folder inside each plot
local GUEST_GROUP = "Guests"
local PLAYER_GROUP = "Players"
local LAYOUT_GROUP = Build.COLLISION_GROUP
local TICKET_TAG = "TicketCounter"
local SNACK_TAG = "SnackCounter"
local SIT_HEIGHT = Audience.SIT_HEIGHT -- studs from the top of a seat cushion to a seated guest's root (a figure's too); tweak there if guests float or sink
local MOVE_TIMEOUT = 8 -- seconds per MoveTo attempt
local MOVE_ATTEMPTS = 3
-- Seconds after a walk ends before the idle pose: a stop reaches clients a
-- little before the last of the movement does (replicated movement is
-- smoothed, an animation change is not), so idle at once would slide the
-- guest into place (the staff's 1.3 to 2.4 stud glide at 16 studs a second,
-- docs/testing/PR-017-staff.md finding 2).
local IDLE_AFTER_WALK_SECONDS = 0.15
local LEAVE_TIMEOUT = 45 -- seconds: a guest still not gone after this (stuck on the way out) is removed
local GUEST_TAG = "CinemaGuest" -- each client fades these in and out (GuestFadeController)
local VANISHING = "Vanishing" -- set on a guest about to be removed: clients fade it out
local FADE_SECONDS = 0.6 -- how long that fade takes (GuestFadeController's too)
-- How long a guest's person stays after their seated figure takes their
-- place (seatAsFigure, D-055). Each client hides the person the moment it
-- has the figure (GuestFadeController), so their seat never shows empty: in
-- the PR 57 Studio test a figure reached the client up to 0.9 s after the
-- person's removal, and 1 swap in 3 left the seat empty for 3 frames or more.
local HANDOVER_SECONDS = 2
-- How far a person sticks out in front of their root, and behind it. A guest
-- that sticks out further (the Pellicano's beak) gets the difference as extra
-- room in a line, so it never pokes into the counter or the guest ahead.
local PERSON_REACH = 0.75
local BUCKET_WHITE = Color3.fromRGB(245, 242, 232)
local BUCKET_RED = Color3.fromRGB(200, 30, 40)
local HELD_NAME = "HeldSnack" -- what a served guest carries (one per item)
local CARRYING = "Carrying" -- how many of them a creature holds: each client brings its arms up for them (CreatureController)
local RARITY_TAG = "RarityTag" -- the name over a Rare or better guest's head
-- A Rare's or an Epic's name tag is sized in studs like the staff's (Staff,
-- TAG_STUDS): it shrinks with distance, up to so many pixels up close, and
-- shows from near only (round 5 playtest, finding 3: 170 x 36 px at any
-- distance, three of them lay over each other and over build mode).
local NAME_TAG_STUDS = Vector2.new(6, 1.3)
local NAME_TAG_MAX_PIXELS = Vector2.new(170, 36)
local NAME_TAG_MAX_DISTANCE = 40
local NAME_TAG_UP = 2.5 -- studs, from the head's middle to the tag's
-- A star's label is as big at any distance, so the street can read it: its
-- name down to STAR_TAG_NAME of the height, its rarity from there down to
-- STAR_TAG_RARITY. The 16 px under that are empty: the label grows up from
-- where LEGENDARY alone stood (20 px under its middle), not down over the
-- star's face, and what goes over it (the order bubble, the angry face) can
-- count on its whole height.
local STAR_TAG_PIXELS = Vector2.new(220, 72)
local STAR_TAG_NAME = 0.4
local STAR_TAG_RARITY = 7 / 9
local STAR_TAG_MAX_DISTANCE = 150
local BUBBLE_TAG = "SnackBubble" -- each client draws this guest's SnackOrder / SnackMissed
local MISSED_SECONDS = 3 -- how long "🌭?" stays over a guest who wanted what you don't sell
local GAG_TURN_STUDS = 30 -- a served star whose gag is for you (Stellina's kiss) turns to you if you are this close
local GAG_WAIT_SECONDS = 8 -- a star served on its way up gets this long to reach the counter before its gag plays anyway

-- Roblox's default R15 animations, usable in any game. The idle is the main
-- one (Roblox's Animate script plays it 9 times in 11). Its look-around
-- variant 507766666 turns the body and swings the arms like a stride: guests
-- waiting in a line looked frozen mid-step in it (playtest 2026-12-09,
-- finding 10).
local ANIMATION_IDS = {
	idle = "rbxassetid://507766388",
	walk = "rbxassetid://507777826",
	sit = "rbxassetid://2506281703",
}

-- Roblox's built-in R15 emotes. [Release]: our own animations (D-018).
type Emote = "wave" | "cheer"
local EMOTE_IDS: { [Emote]: string } = {
	wave = "rbxassetid://507770239",
	cheer = "rbxassetid://507770677",
}
local GRUMPY_SECONDS = 3
-- The angry face too: 56 px at any distance was a giant's from build mode's
-- camera (round 5 playtest).
local GRUMPY_STUDS = 2.4
local GRUMPY_MAX_PIXELS = Vector2.new(56, 56)
-- How long a star may wait for its game-ready mesh while Roblox still loads it
-- (only in a server's first seconds); after that it walks in as the stand-in.
local MESH_WAIT_SECONDS = 8
local PASSERBY_PAUSE = 1.2 -- seconds a guest who found the line full stands at the door, frowning, before turning back

local RARITY_COLORS: { [string]: Color3 } = {
	Rare = Color3.fromRGB(80, 160, 255),
	Epic = Color3.fromRGB(180, 90, 255),
	Legendary = Color3.fromRGB(255, 200, 40),
	Mythic = Color3.fromRGB(255, 80, 200), -- a pink outline round the gold creature; the tag is a rainbow
}

-- The Mythic nametag's colours, left to right (D-045).
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 40)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 230, 120)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 90, 255)),
})

type Phase = "Line" | "Snack" | "Seat" | "Leaving"

type Npc = {
	guestId: number,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	phase: Phase,
	target: Vector3?,
	route: { Vector3 }, -- the walk to `target`: corners, then the target itself
	leg: number, -- index in `route` of the point being walked to now
	routeStamp: number, -- the plot's `stamp` when `route` was planned
	onArrive: (() -> ())?, -- what happens at `target`
	walking: boolean, -- on the way to `target`
	seatId: string?, -- the seat (Shows' ticket) this guest is walking to, waiting by or sitting on
	seat: CFrame?, -- where that seat was when they set off for it
	arriving: boolean, -- still walking in from the street: nothing sends them anywhere until the entrance
	street: { Vector3 }, -- the street walk under way: where they appeared (or the exit) first
	streetLeg: number, -- index in `street` of the point being walked to now
	outbound: number?, -- os.clock() when they set off down the street to go home; nil before
	waitSince: number?, -- os.clock() when they got to their seat and stood by it; nil while walking
	sitSince: number?, -- os.clock() when they last sat down
	star: boolean, -- their tier announces (Legendary, Mythic): never faded to make room
	onStage: boolean, -- a served star in its moment at the snack counter: the line waits behind it (starMoment)
	look: Audience.Look?, -- an avatar's colours and size, for the figure that may take their seat (nil: a creature, its own figure)
	vanishing: boolean, -- fading out: removed in FADE_SECONDS
	passerby: boolean, -- came to a full line and walks away again: in no line, sent nowhere (onTurnedAway)
	onCarpet: Photos.Places?, -- a star on its mark on the red carpet, until its stop is over (standOnMark)
	token: number, -- bumped on every new order, so stale walks stop
	animator: Animator,
	idleTrack: AnimationTrack?,
	walkTrack: AnimationTrack?,
	sitTrack: AnimationTrack?,
	emoteTracks: { [Emote]: AnimationTrack },
}

-- A seated figure on a seat (D-055; a Rare's or an Epic's is its own
-- creature model, D-094): whose it is, and where the seat was when the figure
-- was put there (a seat that moves takes its figure along).
type Figure = {
	guestId: number,
	model: Model,
	seat: CFrame,
}

type PlotNpcs = {
	owner: Player,
	plot: Model,
	folder: Folder,
	npcs: { [number]: Npc }, -- by guest id
	spawning: { [number]: boolean },
	walkedOut: { [number]: boolean }, -- left the line while still being spawned
	lastPasserby: number, -- the id of the last guest drawn walking away from a full line (they count down from -1)
	stamp: number, -- counts the player's build changes, so routes planned since are not checked again
	seated: { [string]: Figure }, -- the seated figures (D-055), by seat id
	bought: { [number]: { string } }, -- what each ticket holder bought at the snack bar, for their figure to hold
	stars: { [number]: boolean }, -- ticket holders whose tier announces: never a figure (their look is their own)
	creatures: { [number]: string }, -- the species of the ticket holders who are creatures but no stars (D-094): their figure is one too
	plain: { [number]: boolean }, -- guests whose outfit didn't load (in plain colours): their figure too
}

local GuestNpcs = {}

local byOwner: { [Player]: PlotNpcs } = {}
local random = Random.new()

-- Forward declaration: several helpers below ask for a refresh.
local refresh: (owner: Player) -> ()
-- Forward declarations: the seated figures (D-055) hold snacks built further down.
local syncSeated: (entry: PlotNpcs) -> ()
local seatAsFigure: (entry: PlotNpcs, npc: Npc) -> ()

-- A guest's outfit and size, the same every time for the same id
-- (Logic/Audience): their person wears it, and the seated figure that may
-- take their seat wears its colours (D-055, D-062).
local function lookFor(guestId: number): Audience.Look
	local outfits = Config.GuestOutfits
	return Audience.lookFor(guestId, {
		skins = #outfits.skinTones,
		shirts = #outfits.shirts,
		pants = #outfits.pants,
		colors = #outfits.clothingColors,
		hair = #outfits.hair,
		hairShare = outfits.hairShare,
	})
end

-- What `look` wears: its shirt, trousers and hair (D-062), with the default
-- head's face. Skin shows wherever the clothes leave the body bare (short
-- sleeves, shorts). With `plain`, or when a list is empty, plain coloured
-- "clothes" instead and no hair: what a guest wears if Roblox can't load
-- the outfit's items.
local function makeDescription(look: Audience.Look, plain: boolean): HumanoidDescription
	local outfits = Config.GuestOutfits
	local skin = outfits.skinTones[look.skin] or Color3.fromRGB(234, 192, 134)
	local shirt = if plain then nil else outfits.shirts[look.shirt]
	local pants = if plain then nil else outfits.pants[look.pants]
	local hair = if plain then nil else outfits.hair[look.hair]
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = skin
	description.LeftArmColor = skin
	description.RightArmColor = skin
	-- Coloured torso and legs read as clothes when they wear no shirt or pants.
	description.TorsoColor = if shirt
		then skin
		else outfits.clothingColors[look.shirt] or Color3.fromRGB(13, 105, 172)
	local legs = if pants then skin else outfits.clothingColors[look.pants] or Color3.fromRGB(27, 42, 53)
	description.LeftLegColor = legs
	description.RightLegColor = legs
	description.Shirt = if shirt then shirt.id else 0
	description.Pants = if pants then pants.id else 0
	if hair then
		description.HairAccessory = tostring(hair.id) -- their one accessory (the Vision's section 6)
	end
	description.HeightScale = look.height
	description.WidthScale = look.width
	return description
end

-- A star (Legendary or Mythic): its tier announces it to the whole server.
local function isStar(rarity: string): boolean
	for _, tier in Config.RarityTiers do
		if tier.id == rarity then
			return tier.announce
		end
	end
	return false
end

-- A thing over a guest's head, `studs` in size, so it shrinks with distance
-- like a sign. Up close it would grow past `pixels`: what is in it stops
-- there, in the middle. Gives the frame to put things in.
local function overHead(
	name: string,
	studs: Vector2,
	pixels: Vector2,
	up: number,
	far: number
): (BillboardGui, Frame)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = name
	billboard.Size = UDim2.fromScale(studs.X, studs.Y) -- studs (a BillboardGui's scale)
	billboard.StudsOffset = Vector3.new(0, up, 0)
	billboard.MaxDistance = far
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = pixels
	limit.Parent = frame
	frame.Parent = billboard
	return billboard, frame
end

-- A line of a name tag: `from` to `to` of its height. The font keeps air over
-- and under its letters, so the line's box is a little taller than that.
local function tagLine(tag: GuiBase2d, text: string, color: Color3, from: number, to: number): TextLabel
	local label = Instance.new("TextLabel")
	local air = 0.06 * (to - from)
	label.Position = UDim2.fromScale(0, from - air)
	label.Size = UDim2.fromScale(1, to - from + 2 * air)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.TextScaled = true
	label.FontFace = Fonts.title
	label.Parent = tag
	return label
end

-- A creature guest's species; nil for a person.
local function speciesOf(model: Model): Creatures.Species?
	local speciesId = model:GetAttribute("Species")
	return if type(speciesId) == "string" then Creatures.getSpecies(speciesId) else nil
end

-- A Rare's or an Epic's name tag (D-094): its name, and under it its rarity
-- in its colour. Small, smaller from afar and not through walls: it is a
-- face in the crowd, no star. It goes when the creature sits (sit), so a
-- full room isn't a wall of names.
local function addNameTag(model: Model, rarity: string, color: Color3)
	local head = model:FindFirstChild("Head")
	local species = speciesOf(model)
	if head == nil or not head:IsA("BasePart") or species == nil then
		return
	end
	-- The order bubble sits over it (SnackBubbleController).
	local tag, frame =
		overHead(RARITY_TAG, NAME_TAG_STUDS, NAME_TAG_MAX_PIXELS, NAME_TAG_UP, NAME_TAG_MAX_DISTANCE)
	tag.LightInfluence = 0
	tagLine(frame, species.displayName, Color3.new(1, 1, 1), 0, 0.6)
	tagLine(frame, string.upper(rarity), color, 0.6, 1)
	tag.Parent = head
end

-- A star's label: its name over LEGENDARY or MYTHIC, in front of everything.
-- A placeholder avatar has no name to show, just its rarity.
local function addStarLabel(model: Model, head: BasePart, rarity: string, color: Color3)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = RARITY_TAG -- the order bubble sits over it (SnackBubbleController)
	billboard.Size = UDim2.fromOffset(STAR_TAG_PIXELS.X, STAR_TAG_PIXELS.Y)
	billboard.StudsOffset = Vector3.new(0, NAME_TAG_UP, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = STAR_TAG_MAX_DISTANCE
	local species = speciesOf(model)
	if species then
		tagLine(billboard, species.displayName, Color3.new(1, 1, 1), 0, STAR_TAG_NAME)
	end
	local tier = tagLine(billboard, string.upper(rarity), color, STAR_TAG_NAME, STAR_TAG_RARITY)
	if rarity == "Mythic" then
		tier.TextColor3 = Color3.new(1, 1, 1) -- the gradient colours white text
		local gradient = Instance.new("UIGradient")
		gradient.Color = RAINBOW
		gradient.Parent = tier
	end
	billboard.Parent = head
end

local function removeNameTag(model: Model)
	local head = model:FindFirstChild("Head")
	local tag = if head then head:FindFirstChild(RARITY_TAG) else nil
	if tag then
		tag:Destroy()
	end
end

local function decorate(model: Model, rarity: string)
	local color: Color3? = RARITY_COLORS[rarity]
	if color == nil then
		return -- Common: no decoration
	end
	local creature = Creatures.isCreature(model)
	if creature and not isStar(rarity) then
		addNameTag(model, rarity, color)
		return
	end
	-- A creature is built at its own size; only the avatar placeholder grows.
	if isStar(rarity) and not creature then
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local hipHeight = if humanoid then humanoid.HipHeight else 0
		local scaled = pcall(function()
			model:ScaleTo(Config.LEGENDARY_SCALE)
		end)
		-- Make sure the legs reach the floor whether or not ScaleTo scaled HipHeight.
		local wanted = hipHeight * Config.LEGENDARY_SCALE
		if scaled and humanoid and math.abs(humanoid.HipHeight - wanted) > 0.05 then
			humanoid.HipHeight = wanted
		end
	end
	local highlight = Instance.new("Highlight")
	highlight.FillColor = color
	-- A creature keeps its own colours (just the outline); a placeholder
	-- avatar is tinted so it reads as special.
	highlight.FillTransparency = if creature then 1 else 0.6
	-- A creature whose look washes it in a colour gets that fill instead: the
	-- Golden Pellicano's gold over the game-ready model (D-066). Only where it
	-- is seen, so no gold bird shows through walls.
	local tint = model:GetAttribute("TintColor")
	local tintTransparency = model:GetAttribute("TintTransparency")
	if creature and typeof(tint) == "Color3" and type(tintTransparency) == "number" then
		highlight.FillColor = tint
		highlight.FillTransparency = tintTransparency
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	end
	highlight.OutlineColor = color
	highlight.Parent = model

	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		addStarLabel(model, head, rarity, color)

		-- Each client lights a Legendary creature with its projector light
		-- (CreatureController, D-047). Everyone else gets a light in their
		-- rarity colour here, but a placeholder Legendary's is the
		-- projector's warm white: gold light is the Mythic's alone.
		local projector = StarLook.projectorFor(rarity)
		if projector == nil or not creature then
			local light = Instance.new("PointLight")
			light.Color = if projector then Color3.fromHex(projector.spot.color) else color
			light.Brightness = 2 * StarLook.glowOf(model:GetAttribute("Species"))
			light.Range = 12
			light.Parent = head
		end
	end
end

-- Builds a guest model, or returns nil if Roblox could not load it. An
-- avatar comes with its look (a creature: nil), and true when it wears plain
-- colours because its outfit didn't load.
local function createModel(
	guestId: number,
	rarity: string,
	speciesId: string?
): (Model?, Audience.Look?, boolean)
	-- The species BoxOffice picked (D-081); one at random for a guest that
	-- came without one. Nil for Common.
	local species = speciesId or Creatures.speciesFor(rarity)
	if species then
		-- Its game-ready model if loaded (Creatures.preload at start), else the
		-- blocky stand-in; nil (and a warning) if its sheet is broken.
		local creature = Creatures.build(species, MESH_WAIT_SECONDS)
		if creature then
			creature.Name = `Guest{guestId}`
			decorate(creature, rarity)
			return creature, nil, false
		end
	end
	local look = lookFor(guestId)
	local function build(plain: boolean): (boolean, any)
		return pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(
				makeDescription(look, plain),
				Enum.HumanoidRigType.R15
			)
		end)
	end
	local plain = false
	local ok, result = build(false)
	if not ok then
		-- An item of the outfit failed to load (Roblox down, an item taken
		-- off sale): the guest comes in plain clothes rather than not at all.
		warn(`[GuestNpcs] could not dress guest {guestId}: {result}`)
		plain = true
		ok, result = build(true)
	end
	if not ok then
		warn(`[GuestNpcs] could not create guest {guestId}: {result}`)
		return nil, nil, false
	end
	local model = result :: Model
	model.Name = `Guest{guestId}`
	-- The player Animate script does nothing on a server NPC; we animate below.
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	decorate(model, rarity)
	return model, look, plain
end

local function loadTrack(
	animator: Animator,
	id: string,
	priority: Enum.AnimationPriority,
	looped: boolean
): AnimationTrack?
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		warn(`[GuestNpcs] could not load animation {id}: {track}`)
		return nil
	end
	track.Priority = priority
	track.Looped = looped
	return track
end

local function setPlaying(track: AnimationTrack?, playing: boolean, speed: number?)
	if track == nil then
		return
	end
	if playing and not track.IsPlaying then
		track:Play(0.2, 1, speed or 1)
	elseif not playing and track.IsPlaying then
		track:Stop(0.2)
	end
end

local function play(npc: Npc, which: "idle" | "walk" | "sit")
	-- Roblox's walk, played as fast as the guest walks (Logic/WalkPace): at
	-- 1x it covers about 14 studs a second on a guest, and guests walk
	-- GUEST_WALK_SPEED (10), so their steps ran ahead of the ground. Guests
	-- keep the walk, a calm one (about 0.7x); staff run
	-- (StaffAnimationController).
	local humanoid = npc.humanoid
	local pace = WalkPace.playback("walk", humanoid.WalkSpeed, WalkPace.heightScale(humanoid.HipHeight))
	setPlaying(npc.idleTrack, which == "idle")
	setPlaying(npc.walkTrack, which == "walk", pace)
	setPlaying(npc.sitTrack, which == "sit")
end

-- Walk and idle follow the walks this module starts (walkTo, walkStreet),
-- not Humanoid.Running. Back to idle a moment after the walk with `token`
-- ends (IDLE_AFTER_WALK_SECONDS), unless something newer (another walk, a
-- seat) has taken over by then.
local function idleAfterWalk(npc: Npc, token: number)
	task.delay(IDLE_AFTER_WALK_SECONDS, function()
		if npc.token == token and not npc.walking and not npc.root.Anchored and npc.model.Parent then
			play(npc, "idle")
		end
	end)
end

-- Root height above the floor for a standing guest of any size.
local function standingOffset(npc: Npc): number
	return npc.humanoid.HipHeight + npc.root.Size.Y / 2
end

local function floorY(entry: PlotNpcs): number?
	local doors = Build.doors(entry.owner)
	return if doors then doors.entrance.Y else nil
end

-- Waits for MoveToFinished, but never longer than `timeout` seconds.
local function waitForMove(humanoid: Humanoid, timeout: number): boolean
	local thread = coroutine.running()
	local finished = false
	local reached = false
	local connection: RBXScriptConnection? = nil
	local function finish(result: boolean)
		if finished then
			return
		end
		finished = true
		reached = result
		if connection then
			connection:Disconnect()
		end
		task.spawn(thread)
	end
	connection = humanoid.MoveToFinished:Connect(finish)
	task.delay(timeout, finish, false)
	coroutine.yield()
	return reached
end

local function walkTo(entry: PlotNpcs, npc: Npc, position: Vector3, onArrive: (() -> ())?)
	local arrive: () -> () = onArrive or function() end
	npc.token += 1
	local myToken = npc.token
	npc.target = position
	npc.onArrive = onArrive
	npc.walking = true
	npc.waitSince = nil -- on the move: not waiting by a seat
	if npc.root.Anchored then
		npc.root.Anchored = false
		pcall(function()
			npc.root:SetNetworkOwner(nil)
		end)
	end
	play(npc, "walk")
	-- Around what the player built: its corners first, then the spot itself.
	local route = Build.route(entry.owner, npc.root.Position, position)
	npc.route = route
	npc.leg = 1
	npc.routeStamp = entry.stamp
	local function finish()
		npc.walking = false
		arrive()
		idleAfterWalk(npc, myToken)
	end
	task.spawn(function()
		for index = 1, #route - 1 do
			if npc.token ~= myToken or not npc.model.Parent then
				return
			end
			npc.leg = index
			npc.humanoid:MoveTo(route[index])
			waitForMove(npc.humanoid, MOVE_TIMEOUT) -- one try each: a bumped guest just heads for the next one
		end
		npc.leg = #route
		for _ = 1, MOVE_ATTEMPTS do
			if npc.token ~= myToken or not npc.model.Parent then
				return
			end
			npc.humanoid:MoveTo(position)
			local reached = waitForMove(npc.humanoid, MOVE_TIMEOUT)
			if npc.token ~= myToken or not npc.model.Parent then
				return
			end
			local flat = (npc.root.Position - position) * Vector3.new(1, 0, 1)
			if reached or flat.Magnitude < 2 then
				finish()
				return
			end
		end
		-- Blocked: snap into place so the line stays tidy.
		if npc.token == myToken and npc.model.Parent then
			npc.model:PivotTo(CFrame.new(position + Vector3.new(0, standingOffset(npc), 0)))
			finish()
		end
	end)
end

-- Walks `street[from]` to its end in straight lines (the street is open:
-- nothing the player builds is out there), then runs `done`. A newer walk or
-- order stops it, like walkTo.
local function walkStreet(npc: Npc, street: { Vector3 }, from: number, done: () -> ())
	npc.token += 1
	local myToken = npc.token
	npc.street = street
	npc.streetLeg = from
	npc.target = nil
	npc.route = {} -- reroute leaves a street walk alone
	npc.walking = true
	if npc.root.Anchored then
		npc.root.Anchored = false
		pcall(function()
			npc.root:SetNetworkOwner(nil)
		end)
	end
	play(npc, "walk")
	task.spawn(function()
		for index = from, #street do
			if npc.token ~= myToken or not npc.model.Parent then
				return
			end
			npc.streetLeg = index
			npc.humanoid:MoveTo(street[index])
			waitForMove(npc.humanoid, MOVE_TIMEOUT) -- one try each: a bumped guest just heads for the next one
		end
		if npc.token == myToken and npc.model.Parent then
			npc.walking = false
			done()
			idleAfterWalk(npc, myToken)
		end
	end)
end

-- The player built something: a guest on the way somewhere whose walk now
-- runs into it plans a new one from where they are. Walks planned since the
-- change already go around it.
local function reroute(entry: PlotNpcs)
	for _, npc in entry.npcs do
		local target = npc.target
		local count = #npc.route
		if not npc.walking or target == nil or npc.root.Anchored or count == 0 then
			continue
		end
		if npc.routeStamp == entry.stamp then
			continue
		end
		local ahead = table.move(npc.route, math.clamp(npc.leg, 1, count), count, 1, {})
		if Build.routeIsClear(entry.owner, npc.root.Position, ahead) then
			npc.routeStamp = entry.stamp
		else
			walkTo(entry, npc, target, npc.onArrive)
		end
	end
end

local function freeSeat(npc: Npc)
	npc.seatId = nil
	npc.seat = nil
end

-- Forgets a guest's person, so their place under the cap is free now. Their
-- model goes now too, or `keepFor` seconds later: a person whose seated
-- figure took their place stays a moment, and each client hides them the
-- moment it has the figure (seatAsFigure).
local function dropNpc(entry: PlotNpcs, npc: Npc, keepFor: number?)
	if entry.npcs[npc.guestId] ~= npc then
		return
	end
	npc.token += 1
	entry.npcs[npc.guestId] = nil
	freeSeat(npc)
	local model = npc.model
	if keepFor then
		task.delay(keepFor, function()
			model:Destroy()
		end)
	else
		model:Destroy()
	end
	-- A slot opened up under the cap: draw anyone still waiting unseen.
	task.defer(refresh, entry.owner)
end

local function destroyNpc(entry: PlotNpcs, npc: Npc)
	dropNpc(entry, npc, nil)
end

-- Every client fades the guest out (GuestFadeController), then they are
-- removed: at the end of a way out, or of a walk back.
local function vanish(entry: PlotNpcs, npc: Npc)
	if entry.npcs[npc.guestId] ~= npc or npc.vanishing then
		return
	end
	npc.vanishing = true
	npc.model:SetAttribute(VANISHING, true)
	task.delay(FADE_SECONDS, destroyNpc, entry, npc)
end

-- At the cap, someone makes room so a guest who has just come is drawn
-- (Logic/GuestDrawing whoFades): the guest who set off down the street
-- first fades out, as who is in the cinema matters more than who is walking
-- away from it; with nobody on the way home, the one who sat down first
-- (once they have sat a while) stays on their seat as a seated figure
-- (D-055; a creature as itself), so the room looks the same; else, while
-- more are at their seats than stand in the lines, the one who has waited
-- longest by their seat fades out. So a busy cinema's lines look as full as
-- they are and its rooms stay full. Nobody makes room on the way to their
-- seat. One at a time: its removal redraws.
local function makeRoom(entry: PlotNpcs)
	local now = os.clock()
	local drawn: { GuestDrawing.Drawn } = {}
	for _, npc in entry.npcs do
		if npc.vanishing then
			return -- a place is already on its way
		end
		local role: GuestDrawing.Role = "other"
		local since = 0
		if npc.outbound then
			role, since = "out", npc.outbound
		elseif npc.arriving or npc.passerby then
			role = "other" -- still on the street
		elseif npc.phase == "Seat" then
			if npc.root.Anchored then
				role, since = "sit", npc.sitSince or now
			elseif not npc.walking and npc.waitSince ~= nil then
				role, since = "wait", npc.waitSince
			else
				role = "seat" -- on the way to their seat
			end
		elseif npc.phase == "Line" or npc.phase == "Snack" then
			role = "line"
		end
		table.insert(drawn, { id = npc.guestId, role = role, since = since, star = npc.star })
	end
	local id, how = GuestDrawing.whoFades(drawn, now)
	local chosen = if id then entry.npcs[id] else nil
	if chosen == nil then
		return
	end
	if how == "figure" then
		seatAsFigure(entry, chosen)
	else
		vanish(entry, chosen)
	end
end

local function leave(entry: PlotNpcs, npc: Npc)
	if npc.phase == "Seat" and npc.root.Anchored then
		-- Their film ended: what they ate stays on the seat as trash (Cleaning).
		for _, child in npc.model:GetChildren() do
			if child.Name == HELD_NAME then
				child:Destroy()
			end
		end
		npc.model:SetAttribute(CARRYING, nil)
	end
	npc.phase = "Leaving"
	freeSeat(npc)
	task.delay(LEAVE_TIMEOUT, destroyNpc, entry, npc)
	if npc.arriving then
		-- Still walking in (the line no longer has room for them): back
		-- the way they came, and gone where they appeared.
		npc.arriving = false
		local back: { Vector3 } = {}
		for index = npc.streetLeg - 1, 1, -1 do
			table.insert(back, npc.street[index])
		end
		if #back == 0 then
			vanish(entry, npc)
			return
		end
		npc.outbound = os.clock()
		walkStreet(npc, back, 1, function()
			vanish(entry, npc)
		end)
		return
	end
	-- Out by the cinema's way out (Build.doors, D-049), then down one of
	-- the street's ways from there, as they were when the guest set off.
	local doors = Build.doors(entry.owner)
	if doors == nil then
		vanish(entry, npc)
		return
	end
	play(npc, "walk")
	walkTo(entry, npc, doors.exit, function()
		-- Out of the door, and away down the street (a plot without a
		-- street: gone at the exit).
		local ways = doors.waysOut
		if #ways == 0 then
			vanish(entry, npc)
			return
		end
		npc.outbound = os.clock()
		walkStreet(npc, ways[random:NextInteger(1, #ways)], 1, function()
			vanish(entry, npc)
		end)
	end)
end

-- Where a guest's root is when they sit on `seat`. A creature says how high
-- it sits (built at its own size); an avatar sits at SIT_HEIGHT, grown with
-- the placeholder Legendary. `model` nil: a person of scale 1, and a figure.
local function seatedRoot(seat: CFrame, model: Model?): CFrame
	local height = SIT_HEIGHT
	if model then
		local creatureHeight = model:GetAttribute("SitHeight")
		height = if type(creatureHeight) == "number" then creatureHeight else SIT_HEIGHT * model:GetScale()
	end
	return seat * CFrame.new(0, height, 0)
end

local function sit(npc: Npc, seat: CFrame)
	npc.token += 1
	npc.walking = false
	npc.root.Anchored = true -- CreatureController reads this as "seated"
	npc.sitSince = os.clock() -- for makeRoom: a guest keeps their seat a while after sitting down
	npc.model:PivotTo(seatedRoot(seat, npc.model))
	if not npc.star and Creatures.isCreature(npc.model) then
		removeNameTag(npc.model)
	end
	play(npc, "sit")
end

-- Spot `at` in a line (1 = at the counter). `at` can fall between two spots,
-- behind a guest who needs more room than a person; past the last spot the
-- line continues in the same direction.
local function linePosition(spots: { Vector3 }, at: number): Vector3?
	local count = #spots
	if count == 0 then
		return nil
	end
	if count == 1 or at <= 1 then
		return spots[1]
	end
	if at >= count then
		local last = spots[count]
		return last + (last - spots[count - 1]) * (at - count)
	end
	local index = math.floor(at)
	return spots[index]:Lerp(spots[index + 1], at - index)
end

-- The way a guest at spot `at` faces: toward the guest ahead of them (at the
-- counter, along its lane), so a line stays a line where it folds and a
-- guest who walked up from the side turns to the counter. Nil = any way.
local function lineFacing(spots: { Vector3 }, at: number): Vector3?
	local direction: Vector3
	if at > 1.05 then
		local here, ahead = linePosition(spots, at), linePosition(spots, at - 1)
		if here == nil or ahead == nil then
			return nil
		end
		direction = ahead - here
	elseif #spots >= 2 then
		direction = spots[1] - spots[2]
	else
		return nil
	end
	direction *= Vector3.new(1, 0, 1)
	return if direction.Magnitude > 0.1 then direction.Unit else nil
end

-- How much more line a guest needs than a person, in studs: in front of
-- them and behind them (a creature's FrontReach and BackReach attributes).
-- 0, 0 for a person, or a guest not drawn yet.
local function extraRoom(entry: PlotNpcs, guestId: number): (number, number)
	local npc = entry.npcs[guestId]
	if npc == nil then
		return 0, 0
	end
	local front = npc.model:GetAttribute("FrontReach")
	local back = npc.model:GetAttribute("BackReach")
	return if type(front) == "number" then math.max(0, front - PERSON_REACH) else 0,
		if type(back) == "number" then math.max(0, back - PERSON_REACH) else 0
end

local function npcCount(entry: PlotNpcs): number
	local count = 0
	for _ in entry.npcs do
		count += 1
	end
	for _ in entry.spawning do
		count += 1
	end
	return count
end

local function setCollisionGroup(model: Model, group: string)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = group
		end
	end
end

local function showGrumpy(npc: Npc)
	local head = npc.model:FindFirstChild("Head")
	if head == nil or not head:IsA("BasePart") then
		return
	end
	local size = Vector2.new(GRUMPY_STUDS, GRUMPY_STUDS)
	-- Over a creature's name, not on it.
	local up = if head:FindFirstChild(RARITY_TAG)
		then NAME_TAG_UP + (NAME_TAG_STUDS.Y + GRUMPY_STUDS) / 2
		else 2.2
	local billboard, frame = overHead("Grumpy", size, GRUMPY_MAX_PIXELS, up, 120)
	if npc.star then
		-- A star's label is sized in pixels: the face stands on its top edge
		-- at any distance, like the order bubble (SnackBubbleController).
		local clear = STAR_TAG_PIXELS.Y
		billboard.StudsOffset = Vector3.new(0, NAME_TAG_UP + GRUMPY_STUDS / 2, 0)
		billboard.Size = UDim2.new(GRUMPY_STUDS, 0, GRUMPY_STUDS, clear)
		frame.AnchorPoint = Vector2.new(0.5, 1)
		frame.Position = UDim2.new(0.5, 0, 1, -clear)
		frame.Size = UDim2.new(1, 0, 1, -clear)
	end
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Text = "😠"
	label.Parent = frame
	billboard.Parent = head
	task.delay(GRUMPY_SECONDS, function()
		billboard:Destroy()
	end)
end

-- How many guests walking away from a full line are drawn on this plot,
-- or loading (their ids are below 0).
local function passersby(entry: PlotNpcs): number
	local count = 0
	for _, npc in entry.npcs do
		if npc.passerby then
			count += 1
		end
	end
	for id in entry.spawning do
		if id < 0 then
			count += 1
		end
	end
	return count
end

-- Nobody buys a ticket on the sidewalk (D-049): the booth can't sell to a
-- guest drawn walking in before they could have walked `street` to the door
-- and on to the booth (in a straight line there: never longer than the
-- walk). BoxOffice's own walk-in time is a guess made for every guest.
local function holdWhileWalking(entry: PlotNpcs, guest: GuestQueue.Guest, street: { Vector3 })
	local queue = BoxOffice.getQueue(entry.owner)
	if queue == nil then
		return
	end
	local function flat(a: Vector3, b: Vector3): number
		return Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude
	end
	local studs = 0
	for index = 2, #street do
		studs += flat(street[index - 1], street[index])
	end
	local booth = Build.lineSpots(entry.owner, TICKET_TAG)[1]
	if booth then
		studs += flat(street[#street], booth)
	end
	GuestQueue.holdFor(queue, guest, studs / Config.GUEST_WALK_SPEED)
end

-- A star is on its mark: it looks at the camera, and stays there until its
-- stop is over (Systems/Photos; refresh sends it on).
local function standOnMark(entry: PlotNpcs, npc: Npc, places: Photos.Places)
	npc.onCarpet = places
	npc.model:PivotTo(places.mark + Vector3.new(0, standingOffset(npc), 0))
	Photos.onMark(entry.owner, npc.guestId, npc.model)
	refresh(entry.owner) -- it may be over already: a slow model, a long way
end

-- Its stop is over: down the carpet and in at the door, then to the line.
local function leaveCarpet(entry: PlotNpcs, npc: Npc, places: Photos.Places)
	local now = Photos.places(entry.owner, npc.guestId) or places -- the door may have moved
	npc.onCarpet = nil
	npc.arriving = true
	walkStreet(npc, now.goes, 1, function()
		npc.arriving = false
		refresh(entry.owner)
	end)
end

-- Draws `guest` if the rules let them be drawn now (Logic/GuestDrawing): as
-- they arrive, at the start of a way in from the street. At the plot's limit
-- the guest who set off home first fades out to make room; a guest still not
-- drawn once their walk in is over stays unseen for this visit. A `passerby`
-- came to a full line: in no line, they walk up a way in to the door, frown
-- and go back (only while the plot has room to spare: rule 7).
local function spawnNpc(entry: PlotNpcs, guest: GuestQueue.Guest, passerby: boolean?)
	if entry.spawning[guest.id] then
		return
	end
	local fromDoor = guest.readyAt == nil and not passerby and not guest.aside -- a dev command added them already in: no walk in
	if passerby then
		local cap = Config.MAX_GUEST_NPCS_PER_PLOT
		local doors = Build.doors(entry.owner)
		if not GuestDrawing.drawPasserby(npcCount(entry), passersby(entry), cap) or doors == nil then
			return
		end
		if #doors.waysIn == 0 then
			return
		end
	else
		local queue = BoxOffice.getQueue(entry.owner)
		local verdict = GuestDrawing.decide({
			arrival = if fromDoor then "door" else "street",
			walkedIn = queue == nil or GuestQueue.isReady(queue, guest),
			star = isStar(guest.rarity),
		}, npcCount(entry), Config.MAX_GUEST_NPCS_PER_PLOT)
		if verdict.makeRoom then
			makeRoom(entry)
		end
		if not verdict.draw then
			return
		end
	end
	if Build.doors(entry.owner) == nil then
		return -- not a plot guests come to
	end
	entry.spawning[guest.id] = true

	task.spawn(function()
		local model, look, plain = createModel(guest.id, guest.rarity, guest.species)
		entry.spawning[guest.id] = nil
		if model == nil then
			return
		end
		if entry.walkedOut[guest.id] then
			entry.walkedOut[guest.id] = nil
			model:Destroy() -- left the line while it loaded: never seen
			return
		end
		if byOwner[entry.owner] ~= entry then
			model:Destroy() -- the owner left while it loaded
			return
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local root = model:FindFirstChild("HumanoidRootPart")
		if humanoid == nil or root == nil or not root:IsA("BasePart") then
			model:Destroy()
			return
		end
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.WalkSpeed = Config.GUEST_WALK_SPEED
		for _, state in
			{
				Enum.HumanoidStateType.FallingDown,
				Enum.HumanoidStateType.Ragdoll,
				Enum.HumanoidStateType.Climbing,
				Enum.HumanoidStateType.Swimming,
			}
		do
			humanoid:SetStateEnabled(state, false)
		end
		setCollisionGroup(model, GUEST_GROUP)

		-- They appear where one of the street's ways in starts, facing along
		-- it, and walk it to the entrance (docs/20-GUEST-ARRIVALS.md): the
		-- square in front of the cinema's way in, as it is now (Build.doors,
		-- D-049), even if the plot's limit held them back a moment: nobody
		-- steps in at the door. A guest a dev command added already in steps
		-- in from the sidewalk in front of the door. A plot with no street:
		-- they appear at the entrance. A passer-by walks the way in only as
		-- far as the sidewalk by the door, where it ends.
		local doors = Build.doors(entry.owner)
		if doors == nil then
			model:Destroy()
			return
		end
		local entrance = doors.entrance
		local street: { Vector3 } = {}
		local ways = doors.waysIn
		-- A star comes to its mark on the red carpet first (Systems/Photos).
		local stage = if guest.aside then Photos.places(entry.owner, guest.id) else nil
		if stage then
			street = table.clone(stage.comes)
		elseif #ways > 0 then
			local way = ways[random:NextInteger(1, #ways)]
			street = if fromDoor then { way[#way] } else table.clone(way)
			if not passerby then
				table.insert(street, entrance)
			end
		end
		if passerby and #street < 2 then
			model:Destroy() -- a way in too short to walk up and back
			return
		end
		if not passerby and not fromDoor and not stage and #street >= 2 then
			holdWhileWalking(entry, guest, street)
		end
		local start = street[1] or entrance
		local up = Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
		local ahead = street[2]
		model.PrimaryPart = root -- so PivotTo moves the guest by its root
		model:PivotTo(
			if ahead
				then CFrame.lookAt(start + up, Vector3.new(ahead.X, start.Y, ahead.Z) + up)
				else CFrame.new(start + up)
		)
		-- Clients fade a fresh guest in (GuestFadeController); a creature's
		-- arrival show reads the same time (CreatureController).
		model:SetAttribute("SpawnedAt", Workspace:GetServerTimeNow())
		CollectionService:AddTag(model, GUEST_TAG)
		model.Parent = entry.folder
		pcall(function()
			root:SetNetworkOwner(nil) -- the server moves guests, not a nearby player
		end)

		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator == nil then
			local newAnimator = Instance.new("Animator")
			newAnimator.Parent = humanoid
			animator = newAnimator
		end
		local rig = animator :: Animator
		-- Avatar animations only: CreatureController poses a creature on each
		-- client, so it loads none (its joints are not an avatar's anyway).
		local avatar = not Creatures.isCreature(model)
		local npc: Npc = {
			guestId = guest.id,
			model = model,
			humanoid = humanoid,
			root = root,
			phase = "Line",
			target = nil,
			route = {},
			leg = 1,
			routeStamp = 0,
			onArrive = nil,
			walking = false,
			seatId = nil,
			seat = nil,
			arriving = false,
			street = street,
			streetLeg = 1,
			outbound = nil,
			waitSince = nil,
			sitSince = nil,
			star = isStar(guest.rarity),
			onStage = false,
			look = look,
			vanishing = false,
			passerby = passerby == true,
			onCarpet = nil,
			token = 0,
			animator = rig,
			idleTrack = if avatar
				then loadTrack(rig, ANIMATION_IDS.idle, Enum.AnimationPriority.Idle, true)
				else nil,
			walkTrack = if avatar
				then loadTrack(rig, ANIMATION_IDS.walk, Enum.AnimationPriority.Movement, true)
				else nil,
			sitTrack = if avatar
				then loadTrack(rig, ANIMATION_IDS.sit, Enum.AnimationPriority.Action, true)
				else nil,
			emoteTracks = {},
		}
		play(npc, "idle") -- walks switch to walk and back (walkTo, walkStreet)
		entry.npcs[guest.id] = npc
		if plain then
			entry.plain[guest.id] = true
		end
		if passerby then
			-- Up to the door, where the line is full: a frown, a moment, and
			-- back the way they came (leave turns a guest still arriving round).
			npc.arriving = true
			walkStreet(npc, street, 2, function()
				showGrumpy(npc)
				task.delay(PASSERBY_PAUSE, function()
					if entry.npcs[guest.id] == npc and npc.phase ~= "Leaving" then
						leave(entry, npc)
					end
				end)
			end)
			return -- in no line: nothing to refresh
		end
		if #street > 1 then
			npc.arriving = true
			walkStreet(npc, street, 2, function()
				npc.arriving = false
				if stage then
					standOnMark(entry, npc, stage)
					return
				end
				if not avatar and not npc.star then
					-- A Rare or an Epic does its thing as it comes in the
					-- door, and walks on (D-094). A star's arrival started
					-- on the street, on every client (CreatureController).
					Creatures.playArrival(model)
				end
				refresh(entry.owner) -- in the door: now to the line, or wherever they are due by now
			end)
		end
		refresh(entry.owner)
	end)
end

-- Sends a guest who is in a line (or just arrived) to the right spot.
-- Turns a standing guest to face `direction` (flat), where they stand.
local function face(npc: Npc, direction: Vector3?)
	if direction == nil or npc.root.Anchored or not npc.model.Parent then
		return
	end
	local position = npc.root.Position
	npc.model:PivotTo(CFrame.lookAt(position, position + direction))
end

local function place(
	entry: PlotNpcs,
	guest: GuestQueue.Guest,
	phase: Phase,
	position: Vector3?,
	facing: Vector3?
)
	local npc = entry.npcs[guest.id]
	if npc == nil or position == nil or npc.arriving then
		return -- not drawn, or still walking in from the street: sent on from the entrance
	end
	if npc.phase == phase and npc.target ~= nil and (npc.target - position).Magnitude < 0.5 then
		return -- already going there
	end
	npc.phase = phase
	walkTo(entry, npc, position, function()
		face(npc, facing)
	end)
end

local function sameSpot(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 0.05 and a.LookVector:Dot(b.LookVector) > 0.999
end

-- Sends a guest with a ticket to their seat (docs/07-SHOWTIMES.md rule 5):
-- up behind it, where they wait facing the screen while its film is on or
-- it has trash, and onto it once Shows says they sit (it is clean and
-- empty). A guest whose seat moved stands up and walks to where it is now.
local function goToSeat(entry: PlotNpcs, npc: Npc, seatId: string, status: string)
	if npc.arriving then
		return -- still walking in from the street: sent on from the entrance
	end
	local seat = Build.seatCFrame(entry.owner, seatId)
	local y = floorY(entry)
	if seat == nil or y == nil then
		return -- the seat was just sold: Shows gives them another one in a moment
	end
	local current = npc.seat
	local same = npc.seatId == seatId and current ~= nil and sameSpot(current, seat)
	if same and npc.root.Anchored then
		return -- sitting on it (only a guest Shows sat sits)
	end
	npc.phase = "Seat"
	local approach = seat.Position - seat.LookVector * Build.SEAT_APPROACH_STUDS
	-- On the seat's floor (docs/16-FLOORS.md): the entrance's height, a floor up per level.
	local up = Build.levelAt(entry.owner, seat.Position) * Build.LEVEL_HEIGHT
	local spot = Vector3.new(approach.X, y + up, approach.Z)
	local target = npc.target
	if same and target ~= nil and (target - spot).Magnitude < 0.5 then
		if not npc.walking and status == "Seated" then
			sit(npc, seat) -- waited by it, and it is theirs now
		end
		return -- on the way, or waiting by it
	end
	npc.seatId = seatId
	npc.seat = seat
	play(npc, "walk") -- a guest whose seat moved stands up first
	walkTo(entry, npc, spot, function()
		if npc.phase ~= "Seat" or npc.seatId ~= seatId or npc.seat ~= seat then
			return
		end
		-- Here before Shows counted them there: they sit now if the seat is
		-- free (the refresh that starts may already sit them).
		npc.waitSince = os.clock() -- for makeRoom: by their seat (WAIT_MIN_SECONDS keeps one about to sit)
		Shows.arrived(entry.owner, npc.guestId)
		if npc.root.Anchored then
			return
		end
		local _, now = Shows.ticket(entry.owner, npc.guestId)
		if now == "Seated" then
			sit(npc, seat)
		else
			face(npc, seat.LookVector) -- waits behind it, facing the screen
		end
	end)
end

-- What the snack bubble over a guest shows (D-032): their order while they
-- wait in the snack line ("HotDog,Soda"), or the food they wanted and you
-- don't sell, for MISSED_SECONDS after their ticket. Nil clears it.
local function setSnackBubble(npc: Npc, attribute: "SnackOrder" | "SnackMissed", value: string?)
	local model = npc.model
	if model:GetAttribute(attribute) ~= value then
		model:SetAttribute(attribute, value)
	end
	local show = model:GetAttribute("SnackOrder") ~= nil or model:GetAttribute("SnackMissed") ~= nil
	if show ~= CollectionService:HasTag(model, BUBBLE_TAG) then
		if show then
			CollectionService:AddTag(model, BUBBLE_TAG)
		else
			CollectionService:RemoveTag(model, BUBBLE_TAG)
		end
	end
end

-- Makes the NPCs match the economy state for one owner.
refresh = function(owner: Player)
	local entry = byOwner[owner]
	local state = BoxOffice.getQueue(owner)
	if entry == nil or state == nil then
		return
	end
	local ticketLine = Build.lineSpots(owner, TICKET_TAG)
	local snackLine = Build.lineSpots(owner, SNACK_TAG)
	local present: { [number]: boolean } = {}

	-- A guest in a line with no person yet is drawn if the rules let them be
	-- (spawnNpc). The drawn ones stand closed up from the line's front, so an
	-- unseen guest leaves no gap, each moved back by the extra room the
	-- guests ahead of them (and their own beak) need (Logic/GuestDrawing).
	-- `ahead`: guests who keep their places at its front though they left it.
	local spacing = BuildCatalog.settings.lineSpacing
	local function placeLine(
		guests: { GuestQueue.Guest },
		spots: { Vector3 },
		phase: Phase,
		ahead: { number }
	)
		local line: { GuestDrawing.InLine } = {}
		for index, guestId in ahead do
			local front, back = extraRoom(entry, guestId)
			line[index] = { standing = true, front = front, back = back }
		end
		for index, guest in guests do
			present[guest.id] = true
			local npc = entry.npcs[guest.id]
			if npc == nil then
				spawnNpc(entry, guest)
			end
			local front, back = extraRoom(entry, guest.id)
			line[#ahead + index] = { standing = npc ~= nil and not npc.arriving, front = front, back = back }
		end
		local at = GuestDrawing.linePlaces(line, spacing)
		for index, guest in guests do
			local spot = at[#ahead + index]
			if spot ~= nil then
				place(entry, guest, phase, linePosition(spots, spot), lineFacing(spots, spot))
			end
		end
	end
	-- A star on the red carpet is in no line yet (Systems/Photos); one whose
	-- stop is over sets off for it.
	local waiting: { GuestQueue.Guest } = {}
	for _, guest in state.waiting do
		local npc = entry.npcs[guest.id]
		if guest.aside then
			present[guest.id] = true
			if npc == nil then
				spawnNpc(entry, guest)
			end
			continue
		end
		local places = if npc then npc.onCarpet else nil
		if npc and places then
			leaveCarpet(entry, npc, places)
		end
		table.insert(waiting, guest)
	end
	-- A served star has its moment at the snack counter (starMoment): the
	-- line waits behind it. (One served while still walking in isn't there.)
	local onStage: { number } = {}
	for guestId, npc in entry.npcs do
		if npc.onStage and not npc.arriving then
			table.insert(onStage, guestId)
		end
	end
	placeLine(waiting, ticketLine, "Line", {})
	placeLine(state.snackOrders, snackLine, "Snack", onStage)
	-- Orders over the heads of the snack line, and nowhere else.
	local ordering: { [number]: string } = {}
	for _, guest in state.snackOrders do
		local order = guest.order
		if order and #order > 0 then
			ordering[guest.id] = table.concat(order, ",")
		end
	end
	for guestId, npc in entry.npcs do
		setSnackBubble(npc, "SnackOrder", ordering[guestId])
	end
	-- Anyone who left both lines got their snack (or gave up): film time,
	-- at the seat on their ticket. No ticket (any more): their film ended,
	-- or their seat went with none left for them, so they go home.
	for guestId, npc in entry.npcs do
		if present[guestId] or npc.onStage or npc.phase == "Leaving" or npc.passerby then
			continue -- in a line, on stage, on the way out, or never in (a full line's passer-by)
		end
		local seatId, status = Shows.ticket(owner, guestId)
		if seatId == nil or status == nil then
			leave(entry, npc)
		else
			goToSeat(entry, npc, seatId, status)
		end
	end
	-- Everyone sitting shows: a seated figure for each with no person (D-055).
	syncSeated(entry)
end

-- SERVICE FEEL (D-018) -------------------------------------------------------

local function emoteTrack(npc: Npc, which: Emote): AnimationTrack?
	local existing: AnimationTrack? = npc.emoteTracks[which]
	if existing then
		return existing
	end
	local loaded = loadTrack(npc.animator, EMOTE_IDS[which], Enum.AnimationPriority.Action2, false)
	if loaded then
		npc.emoteTracks[which] = loaded
	end
	return loaded
end

local function playEmote(npc: Npc, which: Emote)
	local track = emoteTrack(npc, which)
	if track then
		track:Play(0.1)
	end
end

local function setCosmeticFlags(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CollisionGroup = GUEST_GROUP
end

-- What served guests carry (D-032), built from parts like the rest of the
-- greybox, each `scale` times its size. The first part is what the hand
-- holds; the rest are welded to it.
type SnackBuilder = (scale: number) -> BasePart

local function cosmetic(name: string, size: Vector3, color: Color3, scale: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size * scale
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	setCosmeticFlags(part)
	return part
end

-- Puts `part` at `offset` (studs, before scaling) from `base` and welds it there.
local function weldOn(base: BasePart, part: BasePart, offset: CFrame, scale: number)
	part.CFrame = base.CFrame * (offset - offset.Position + offset.Position * scale)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = base
	weld.Part1 = part
	weld.Parent = part
	part.Parent = base
end

local SNACK_BUILDERS: { [string]: SnackBuilder } = {
	-- White with red bands, so it shows against the red seats; popcorn on top.
	Popcorn = function(scale)
		local bucket = cosmetic(HELD_NAME, Vector3.new(0.8, 1, 0.8), BUCKET_WHITE, scale)
		for _, y in { 0.3, -0.3 } do
			weldOn(
				bucket,
				cosmetic("Band", Vector3.new(0.84, 0.18, 0.84), BUCKET_RED, scale),
				CFrame.new(0, y, 0),
				scale
			)
		end
		local popcorn =
			cosmetic("Popcorn", Vector3.new(0.85, 0.85, 0.85), Color3.fromRGB(255, 236, 170), scale)
		popcorn.Shape = Enum.PartType.Ball
		weldOn(bucket, popcorn, CFrame.new(0, 0.5, 0), scale)
		return bucket
	end,
	-- A red cup with a white lid and a straw.
	Soda = function(scale)
		local cup = cosmetic(HELD_NAME, Vector3.new(1, 0.62, 0.62), Color3.fromRGB(215, 45, 55), scale)
		cup.Shape = Enum.PartType.Cylinder -- along its X axis: stood up below
		local lid = cosmetic("Lid", Vector3.new(0.1, 0.68, 0.68), BUCKET_WHITE, scale)
		lid.Shape = Enum.PartType.Cylinder
		weldOn(cup, lid, CFrame.new(0.52, 0, 0), scale)
		weldOn(
			cup,
			cosmetic("Straw", Vector3.new(0.55, 0.08, 0.08), BUCKET_WHITE, scale),
			CFrame.new(0.75, 0.1, 0),
			scale
		)
		return cup
	end,
	-- A bun, the sausage and a line of mustard.
	HotDog = function(scale)
		local bun = cosmetic(HELD_NAME, Vector3.new(0.45, 0.32, 1.15), Color3.fromRGB(222, 170, 98), scale)
		local sausage = cosmetic("Sausage", Vector3.new(1.35, 0.26, 0.26), Color3.fromRGB(170, 60, 40), scale)
		sausage.Shape = Enum.PartType.Cylinder
		weldOn(bun, sausage, CFrame.new(0, 0.2, 0) * CFrame.Angles(0, math.rad(90), 0), scale)
		weldOn(
			bun,
			cosmetic("Mustard", Vector3.new(0.07, 0.05, 1), Color3.fromRGB(250, 205, 30), scale),
			CFrame.new(0, 0.34, 0),
			scale
		)
		return bun
	end,
	-- A tray of chips under orange cheese.
	Nachos = function(scale)
		local tray = cosmetic(HELD_NAME, Vector3.new(0.95, 0.14, 0.75), Color3.fromRGB(40, 40, 46), scale)
		local chips = cosmetic("Chips", Vector3.new(0.85, 0.36, 0.65), Color3.fromRGB(245, 200, 70), scale)
		chips.Shape = Enum.PartType.Ball
		weldOn(tray, chips, CFrame.new(0, 0.16, 0), scale)
		local cheese = cosmetic("Cheese", Vector3.new(0.4, 0.22, 0.4), Color3.fromRGB(255, 140, 20), scale)
		cheese.Shape = Enum.PartType.Ball
		weldOn(tray, cheese, CFrame.new(0, 0.32, 0), scale)
		return tray
	end,
	-- A red-and-white box with two drumsticks.
	Wings = function(scale)
		local box = cosmetic(HELD_NAME, Vector3.new(0.85, 0.55, 0.65), Color3.fromRGB(200, 35, 40), scale)
		weldOn(
			box,
			cosmetic("Stripe", Vector3.new(0.87, 0.16, 0.67), BUCKET_WHITE, scale),
			CFrame.new(0, 0.05, 0),
			scale
		)
		for _, x in { -0.18, 0.18 } do
			local meat = cosmetic("Wing", Vector3.new(0.34, 0.34, 0.34), Color3.fromRGB(150, 80, 30), scale)
			meat.Shape = Enum.PartType.Ball
			weldOn(box, meat, CFrame.new(x, 0.35, 0), scale)
			weldOn(
				box,
				cosmetic("Bone", Vector3.new(0.08, 0.3, 0.08), BUCKET_WHITE, scale),
				CFrame.new(x, 0.58, 0),
				scale
			)
		end
		return box
	end,
}

-- How each snack sits in the hand (before scaling): a cup stands up.
local HOLD_TURNS: { [string]: CFrame } = {
	Soda = CFrame.Angles(0, 0, math.rad(90)),
}

-- Puts a snack at `at` before it goes into the Workspace, every piece in its
-- place round the first one: outside it a weld carries nothing, so the bands
-- and the popcorn would stay behind and leave a bare white box in the hand.
local function moveSnack(snack: BasePart, at: CFrame)
	local fromBase = snack.CFrame:Inverse()
	for _, piece in snack:GetDescendants() do
		if piece:IsA("BasePart") then
			piece.CFrame = at * (fromBase * piece.CFrame)
		end
	end
	snack.CFrame = at
end

-- Puts an order in the hands of a guest standing or sitting with its `root`
-- there, until they leave: the first item in the right hand, the second in
-- the left (the Pellicano: its wing tips). A hand with a "Palm" point (the
-- left one's "LeftPalm": Stellina's right glove, the tarsier's hands) carries
-- it standing on top, like a waiter; any other holds it in front.
--   A creature can have a snack as part of its body (its sheet's
-- `habits.holds`: the opossum's popcorn box): bought, it isn't drawn again,
-- and its hands are free for the next. And its arms can come up for what they
-- carry (`habits.carry`): each client raises them, by how many it holds, so
-- a snack goes in leaning the other way here, and stands up straight there.
local function holdSnacks(model: Model, root: BasePart, items: { string })
	if model:FindFirstChild(HELD_NAME) then
		return
	end
	local species = speciesOf(model)
	local habits = if species then species.habits else nil
	local scale = model:GetScale()
	local carried = CreatureSpec.carried(habits, items) -- two hands
	for index, id in carried do
		local build = SNACK_BUILDERS[id] or SNACK_BUILDERS.Popcorn
		local hand = model:FindFirstChild(if index == 1 then "RightHand" else "LeftHand")
		local holder = if hand and hand:IsA("BasePart") then hand else root
		-- A model without that hand holds it in front of its middle.
		local side = if holder == root then (index - 1.5) * 0.9 * scale else 0
		local snack = build(scale)
		local turn = HOLD_TURNS[id] or CFrame.identity
		local palm = holder:FindFirstChild("Palm") or holder:FindFirstChild("LeftPalm")
		local at = CFrame.new(side, -0.3 * scale, -0.45 * scale)
		if palm and palm:IsA("Attachment") then
			at = palm.CFrame
			local lifts = if habits then habits.carry else nil
			local lift = if lifts then lifts[index] else nil
			if lift then
				local axis = Vector3.new(lift.axis[1], lift.axis[2], lift.axis[3])
				local raised = CFrame.fromAxisAngle(axis.Unit, math.rad(lift.degrees))
				local body = holder.CFrame:ToObjectSpace(root.CFrame).Rotation -- its axes, seen from the hand
				at = CFrame.new(palm.Position) * body * raised:Inverse()
			end
			-- Half its height over the palm (a cup, turned to stand, is as tall as its X).
			local tall = if HOLD_TURNS[id] then snack.Size.X else snack.Size.Y
			at *= CFrame.new(0, tall / 2, 0)
		end
		moveSnack(snack, holder.CFrame * at * turn)
		snack:SetAttribute("SnackItem", id)
		local handWeld = Instance.new("WeldConstraint")
		handWeld.Part0 = holder
		handWeld.Part1 = snack
		handWeld.Parent = snack
		snack.Parent = model
	end
	if species then
		model:SetAttribute(CARRYING, #carried)
	end
end

local function attachSnacks(npc: Npc, items: { string })
	holdSnacks(npc.model, npc.root, items)
end

-- SEATED FIGURES (D-055) -----------------------------------------------------

-- Makes a snack someone held stay where it is, still: anchored, its welds
-- (to the hand, and between its pieces) gone.
local function holdStill(snack: BasePart)
	snack.Anchored = true
	local welds: { WeldConstraint } = {}
	for _, thing in snack:GetDescendants() do
		if thing:IsA("BasePart") then
			thing.Anchored = true
		elseif thing:IsA("WeldConstraint") then
			table.insert(welds, thing)
		end
	end
	for _, weld in welds do
		weld:Destroy()
	end
end

-- Puts `items` (two at most) in a figure's hands (Audience.snackSpots): the
-- same snacks a person carries, built still. A snack is built round its
-- first piece; each piece keeps its place from there.
local function holdInFigure(figure: Model, root: CFrame, look: Audience.Look, items: { string })
	local spots = Audience.snackSpots(look)
	for index = 1, math.min(#items, #spots) do
		local id = items[index]
		local build = SNACK_BUILDERS[id] or SNACK_BUILDERS.Popcorn
		local snack = build(1)
		local spot = spots[index]
		local at = root
			* CFrame.new(spot.x, spot.y, spot.z)
			* CFrame.Angles(spot.pitch, 0, 0) -- turned with the hand, as a person holds it
			* (HOLD_TURNS[id] or CFrame.identity)
		moveSnack(snack, at)
		holdStill(snack)
		snack:SetAttribute("SnackItem", id)
		snack.Parent = figure
	end
end

-- Puts a figure on a seat and in the plot's Guests folder, tagged so each
-- client fades it (GuestFadeController) and leaves it out with the other
-- guests (Settings, Other cinemas: Hide; build mode's floors). `fadeIn`: it
-- fades in (a guest sitting down unseen), else it is just there (it takes
-- the place of the person sitting there).
local function placeFigure(
	entry: PlotNpcs,
	seatId: string,
	seat: CFrame,
	guestId: number,
	figure: Model,
	fadeIn: boolean
)
	if fadeIn then
		figure:SetAttribute("SpawnedAt", Workspace:GetServerTimeNow())
	end
	CollectionService:AddTag(figure, GUEST_TAG)
	figure.Parent = entry.folder
	entry.seated[seatId] = { guestId = guestId, model = figure, seat = seat }
end

-- Takes the figure off a seat: fading out (their film ended, or their seat
-- went), or at once (someone else's figure, or their person, takes it).
local function removeFigure(entry: PlotNpcs, seatId: string, fade: boolean)
	local figure = entry.seated[seatId]
	if figure == nil then
		return
	end
	entry.seated[seatId] = nil
	local model = figure.model
	if fade then
		model:SetAttribute(VANISHING, true)
		task.delay(FADE_SECONDS, function()
			model:Destroy()
		end)
	else
		model:Destroy()
	end
end

-- A seated figure for `guestId`, wearing `look`, with its root at `root`:
-- their outfit's colours, or plain colours if their person came in plain
-- (their outfit didn't load).
local function buildFigure(entry: PlotNpcs, guestId: number, look: Audience.Look, root: CFrame): Model
	return SeatedFigures.build(
		look,
		Audience.figureName(guestId),
		root,
		GUEST_GROUP,
		entry.plain[guestId] == true
	)
end

-- A creature that sits still for the rest of its visit (D-094): it needs no
-- Humanoid, which costs the server and every phone a little each frame. Its
-- pose is on each client (CreatureController reads its anchored root).
local function settle(model: Model, guestId: number)
	model.Name = Audience.figureName(guestId)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:Destroy()
	end
end

-- A seated figure for a guest who is a Rare or an Epic (D-094): the creature
-- itself, sitting on `seat` with what it bought. Nil if it can't be built.
local function buildSeatedCreature(species: string, guestId: number, seat: CFrame, items: { string }?): Model?
	local model = Creatures.build(species)
	local root = if model then model.PrimaryPart else nil
	if model == nil or root == nil then
		return nil
	end
	root.Anchored = true
	setCollisionGroup(model, GUEST_GROUP)
	model:PivotTo(seatedRoot(seat, model))
	if items then
		holdSnacks(model, root, items)
	end
	settle(model, guestId)
	return model
end

-- A drawn guest who has sat a while makes room (GuestDrawing whoFades,
-- "figure"): their figure takes their place on the seat at once, in their
-- colours, holding the very snacks they held, and a guest coming in can be
-- drawn now. Their person stays a moment (HANDOVER_SECONDS) and each client
-- hides it the moment the figure is there, so the room looks the same. A
-- Rare or an Epic just stays: the creature you see is its figure from now
-- on (D-094).
seatAsFigure = function(entry: PlotNpcs, npc: Npc)
	local seatId = npc.seatId
	local seat = if seatId then Build.seatCFrame(entry.owner, seatId) else nil
	if seatId == nil or seat == nil or npc.phase ~= "Seat" or not npc.root.Anchored then
		vanish(entry, npc) -- not sitting after all
		return
	end
	local model, look = npc.model, npc.look
	if Creatures.isCreature(model) then
		removeFigure(entry, seatId, false)
		settle(model, npc.guestId)
		entry.seated[seatId] = { guestId = npc.guestId, model = model, seat = seat }
		npc.token += 1
		entry.npcs[npc.guestId] = nil
		freeSeat(npc)
		task.defer(refresh, entry.owner) -- a place opened up under the cap
		return
	elseif look == nil then
		vanish(entry, npc) -- no look to copy
		return
	end
	removeFigure(entry, seatId, false)
	local root = seatedRoot(seat)
	local figure = buildFigure(entry, npc.guestId, look, root)
	-- A still copy of each snack, where it is: the person keeps theirs until
	-- each client hides them (moved, it would leave their hand while the
	-- figure is on its way).
	for _, child in npc.model:GetChildren() do
		if child.Name == HELD_NAME and child:IsA("BasePart") then
			local copy = child:Clone()
			holdStill(copy) -- before it is parented: its weld to their hand goes
			copy.Parent = figure
		end
	end
	placeFigure(entry, seatId, seat, npc.guestId, figure, false)
	-- Their person stays HANDOVER_SECONDS: each client hides it as the figure
	-- arrives there (GuestFadeController), never before.
	dropNpc(entry, npc, HANDOVER_SECONDS)
end

-- Makes the figures match who is sitting (Logic/Audience plan): a figure for
-- each guest sitting with no person drawn, fading in; none where nobody sits
-- now, fading out; a seat that moved takes its figure along. A star never
-- gets one. Then forgets what guests no longer holding a ticket bought,
-- and who came in plain once they are gone.
syncSeated = function(entry: PlotNpcs)
	local owner = entry.owner
	local shown: { [string]: number } = {}
	for seatId, figure in entry.seated do
		shown[seatId] = figure.guestId
	end
	local plan = Audience.plan(Shows.sitting(owner), function(guest: number): boolean
		return entry.npcs[guest] ~= nil or entry.spawning[guest] == true or entry.stars[guest] == true
	end, shown)
	for _, seatId in plan.hide do
		removeFigure(entry, seatId, true)
	end
	for _, show in plan.show do
		local seat = Build.seatCFrame(owner, show.seat)
		if seat then
			local items = entry.bought[show.guest]
			local species = entry.creatures[show.guest]
			local creature = if species then buildSeatedCreature(species, show.guest, seat, items) else nil
			if creature then
				placeFigure(entry, show.seat, seat, show.guest, creature, true)
				continue
			end
			local look = lookFor(show.guest)
			local root = seatedRoot(seat)
			local figure = buildFigure(entry, show.guest, look, root)
			if items then
				holdInFigure(figure, root, look, items)
			end
			placeFigure(entry, show.seat, seat, show.guest, figure, true)
		end
	end
	for seatId, figure in entry.seated do
		local seat = Build.seatCFrame(owner, seatId)
		if seat and not sameSpot(seat, figure.seat) then
			figure.model:PivotTo(seatedRoot(seat, figure.model))
			figure.seat = seat
		end
	end
	for guestId in entry.bought do
		if Shows.ticket(owner, guestId) == nil then
			entry.bought[guestId] = nil
		end
	end
	for guestId in entry.stars do
		if Shows.ticket(owner, guestId) == nil then
			entry.stars[guestId] = nil
		end
	end
	for guestId in entry.creatures do
		if Shows.ticket(owner, guestId) == nil then
			entry.creatures[guestId] = nil
		end
	end
	for guestId in entry.plain do
		if Shows.ticket(owner, guestId) == nil and entry.npcs[guestId] == nil then
			entry.plain[guestId] = nil
		end
	end
end

-- How a guest shows at a counter: their tier and which creature they are,
-- and in the snack line their order too, so a stand-in never walks off with
-- food their bubble didn't ask for.
local function lookOf(guest: GuestQueue.Guest, kind: "ticket" | "snack"): string
	local look = `{guest.rarity}|{guest.species or ""}`
	return if kind == "snack" then `{look}|{table.concat(guest.order or {}, ",")}` else look
end

-- A sale to a guest you can't see (the plot's limit) goes to the first person
-- you can see standing in that line who looks the same (Logic/GuestDrawing
-- standIn): they walk off as the buyer, and the unseen guest stays in the line
-- as them. Looks only: who bought what, and where they sit, stay the economy's.
-- Returns that person, or nil.
local function handOver(entry: PlotNpcs, sale: BoxOffice.Sale): Npc?
	local state = BoxOffice.getQueue(entry.owner)
	if state == nil then
		return nil
	end
	local line: { GuestQueue.Guest } = if sale.kind == "snack" then state.snackOrders else state.waiting
	local stands: { GuestDrawing.Stand } = {}
	for _, guest in line do
		local npc = entry.npcs[guest.id]
		table.insert(stands, {
			id = guest.id,
			standing = npc ~= nil and not npc.arriving and not npc.vanishing and npc.phase ~= "Leaving",
			look = lookOf(guest, sale.kind),
		})
	end
	local id = GuestDrawing.standIn(stands, lookOf(sale.guest, sale.kind))
	local npc = if id then entry.npcs[id] else nil
	if id == nil or npc == nil then
		return nil
	end
	entry.npcs[id] = nil
	entry.npcs[sale.guest.id] = npc
	npc.guestId = sale.guest.id
	npc.model.Name = `Guest{sale.guest.id}` -- the sale's ticket or snacks fly to this name (ServiceFxController)
	return npc
end

-- A served star's moment, about a second at the snack counter (D-087): its
-- gag on every client ("CIAK!", "MUAH!"), its hands empty for it, turned to
-- the owner if it is meant for them and they are close. Then it takes its
-- snacks and goes to its seat; refresh keeps the line behind it until then.
-- A quick snack worker serves it while it still walks up from the ticket
-- booth: it gets to the counter first, so it never plays on the move, or
-- with its back to you.
local function starMoment(owner: Player, npc: Npc, items: { string })
	npc.onStage = true
	task.spawn(function()
		local latest = os.clock() + GAG_WAIT_SECONDS
		while npc.walking and npc.model.Parent and os.clock() < latest do
			task.wait()
		end
		if npc.model.Parent then
			local seconds, atYou = Creatures.playServed(npc.model)
			local character = owner.Character
			local you = character and character:FindFirstChild("HumanoidRootPart")
			if atYou and you and you:IsA("BasePart") then
				local way = you.Position - npc.root.Position
				local flat = way * Vector3.new(1, 0, 1)
				if way.Magnitude < GAG_TURN_STUDS and flat.Magnitude > 1 then
					face(npc, flat)
				end
			end
			task.wait(seconds)
		end
		npc.onStage = false
		if npc.model.Parent then
			attachSnacks(npc, items)
		end
		refresh(owner)
	end)
end

local function onSale(owner: Player, sale: BoxOffice.Sale)
	local entry = byOwner[owner]
	if entry == nil then
		return
	end
	local npc: Npc? = entry.npcs[sale.guest.id]
	if npc == nil and not entry.spawning[sale.guest.id] then
		npc = handOver(entry, sale) -- so the line you see moves with every sale
	end
	if sale.kind == "ticket" then
		local species = sale.guest.species
		if isStar(sale.guest.rarity) then
			-- A star is drawn as it arrives; if even it could not be (more stars
			-- than places), its seat stays empty rather than show a plain figure.
			entry.stars[sale.guest.id] = true
		elseif species then
			entry.creatures[sale.guest.id] = species -- a Rare or an Epic is its own figure (D-094)
		end
	end
	if sale.kind ~= "snack" then
		return -- after a ticket the guest just walks to the snack line
	end
	local items = if #sale.items > 0 then sale.items else { "Popcorn" }
	entry.bought[sale.guest.id] = table.clone(items) -- their seated figure holds it too (D-055)
	if npc == nil then
		return -- not drawn (the plot's limit) and nobody to stand in, or still loading
	end
	if Creatures.isCreature(npc.model) then
		starMoment(owner, npc, items)
	else
		attachSnacks(npc, items)
		playEmote(npc, if sale.multiplier > 1 then "cheer" else "wave")
	end
end

-- A guest who wanted a food you don't sell walks to their seat with it
-- over their head (D-032), for a few seconds.
local function onSkipped(owner: Player, guest: GuestQueue.Guest, missed: string?)
	local entry = byOwner[owner]
	local npc = entry and entry.npcs[guest.id]
	if npc == nil or missed == nil then
		return -- not drawn, or just not hungry
	end
	setSnackBubble(npc, "SnackMissed", missed)
	task.delay(MISSED_SECONDS, function()
		if npc.model.Parent and npc.model:GetAttribute("SnackMissed") == missed then
			setSnackBubble(npc, "SnackMissed", nil)
		end
	end)
end

local function onGaveUp(owner: Player, guests: { GuestQueue.Guest })
	local entry = byOwner[owner]
	if entry == nil then
		return
	end
	for _, guest in guests do
		local npc = entry.npcs[guest.id]
		if npc then
			showGrumpy(npc)
		end
	end
end

-- The player built into the ticket line, or these guests walked in to a
-- line with every place taken (D-070): they walk out grumpy without a ticket.
local function onWalkedOut(owner: Player, guests: { GuestQueue.Guest })
	local entry = byOwner[owner]
	if entry == nil then
		return
	end
	for _, guest in guests do
		local npc = entry.npcs[guest.id]
		if npc then
			showGrumpy(npc)
			leave(entry, npc)
		elseif entry.spawning[guest.id] then
			entry.walkedOut[guest.id] = true
		end
	end
end

-- Guests came to a full ticket line and walk away (BoxOffice.onTurnedAway).
-- One is drawn walking up to the door and back when the plot has room to
-- spare (spawnNpc); they are in no line and pay nothing.
local function onTurnedAway(owner: Player, _count: number)
	local entry = byOwner[owner]
	if entry == nil then
		return
	end
	entry.lastPasserby -= 1
	spawnNpc(entry, { id = entry.lastPasserby, rarity = "Common" }, true)
end

local function clear(owner: Player)
	local entry = byOwner[owner]
	if entry == nil then
		return
	end
	byOwner[owner] = nil
	for _, npc in entry.npcs do
		npc.token += 1
	end
	entry.folder:Destroy()
end

local function removeLeftovers(plot: Instance)
	-- A plot copied out of a Play session still holds the guests drawn then.
	local leftover = plot:FindFirstChild(FOLDER_NAME)
	if leftover then
		leftover:Destroy()
	end
end

local function onAssigned(owner: Player, plot: Model)
	clear(owner)
	removeLeftovers(plot)
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = plot
	byOwner[owner] = {
		owner = owner,
		plot = plot,
		folder = folder,
		npcs = {},
		spawning = {},
		walkedOut = {},
		lastPasserby = 0,
		stamp = 0,
		seated = {},
		bought = {},
		stars = {},
		creatures = {},
		plain = {},
	}
	refresh(owner)
end

local function registerCollisionGroups()
	for _, name in { GUEST_GROUP, PLAYER_GROUP, LAYOUT_GROUP } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	-- Guests walk through each other and through players, so nobody gets stuck.
	PhysicsService:CollisionGroupSetCollidable(GUEST_GROUP, GUEST_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(GUEST_GROUP, PLAYER_GROUP, false)
	-- They walk around what players build (Build.route), but never bump into
	-- it, so a guest is never stuck behind something built in the way.
	PhysicsService:CollisionGroupSetCollidable(GUEST_GROUP, LAYOUT_GROUP, false)
end

local function watchCharacterGroups(player: Player)
	local function onCharacter(character: Model)
		setCollisionGroup(character, PLAYER_GROUP)
		character.DescendantAdded:Connect(function(descendant)
			if descendant:IsA("BasePart") then
				descendant.CollisionGroup = PLAYER_GROUP
			end
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

-- Whether `guestId` has a person drawn on `owner`'s plot now. The cap on
-- drawn guests (or a slow load) can leave a guest undrawn: Staff sends the
-- cleaner first to seats where a guest can be seen waiting.
function GuestNpcs.isDrawn(owner: Player, guestId: number): boolean
	local entry = byOwner[owner]
	return entry ~= nil and entry.npcs[guestId] ~= nil
end

function GuestNpcs.init()
	registerCollisionGroups()
end

function GuestNpcs.start()
	Creatures.preload() -- the game-ready creature meshes, before the first star
	for _, plot in CollectionService:GetTagged("Plot") do
		removeLeftovers(plot)
	end
	Players.PlayerAdded:Connect(watchCharacterGroups)
	for _, player in Players:GetPlayers() do
		watchCharacterGroups(player)
	end
	Plots.onAssigned(onAssigned)
	Plots.onReleased(function(owner)
		clear(owner)
	end)
	BoxOffice.onChanged(refresh)
	Shows.onChanged(refresh) -- guests sit, films end, seats move
	BoxOffice.onSale(onSale)
	BoxOffice.onGaveUp(onGaveUp)
	BoxOffice.onWalkedOut(onWalkedOut)
	BoxOffice.onSkipped(onSkipped)
	BoxOffice.onTurnedAway(onTurnedAway)
	Build.onChanged(function(owner)
		local entry = byOwner[owner]
		if entry then
			entry.stamp += 1
			refresh(owner) -- lines follow their counters, guests their seats (Shows has heard first)
			reroute(entry) -- everyone else on the way somewhere goes around it
		end
	end)
end

return GuestNpcs
