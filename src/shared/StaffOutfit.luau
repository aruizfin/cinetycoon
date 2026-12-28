--!strict
-- StaffOutfit: how your staff look (D-101, docs/36-STAFF.md). A person from
-- Logic/StaffTeam (their skin and hair) in the uniform of their job, made of
-- plain parts, so you know who does what from across the lobby:
--   Cashier      -> an usher: red jacket, gold shoulders and buttons, a bow
--                   tie, white gloves, a round red cap
--   Snack worker -> yellow shirt with short sleeves, a white apron, a paper
--                   hat
--   Cleaner      -> green shirt and cap, blue dungarees, yellow gloves and a
--                   broom in the right hand
--
-- Roblox draws a whole arm or leg of such a body in one colour, whatever
-- colour its hand or foot has (PR 114's Studio test), so the gloves, the
-- shoes and the short sleeves are parts too.
--
-- The server dresses the workers in the cinema (Systems/Staff) and each
-- client the portraits on the Staff menu's cards (Ui/StaffPortrait), with
-- the same code: the face on the card is the one behind the counter.
--
-- Nothing to upload: the hairs are the guests' (Config.GuestOutfits), the
-- rest is parts. Cosmetic only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local StaffTeam = require(Shared:WaitForChild("Logic"):WaitForChild("StaffTeam"))

local StaffOutfit = {}

local FOLDER = "Uniform" -- the uniform's parts, inside the worker's model
local BROOM = "Broom" -- the broom's pieces are named "Broom..."

local HAT_ON_BALD = Vector3.new(0, -0.12, 0) -- a hat sits this much lower without hair under it
-- Studs a hat moves forward, over a fringe that would poke through its
-- front, by hair (Config.GuestOutfits.hair).
local HAT_ON: { [number]: Vector3 } = {
	[376548738] = Vector3.new(0, 0.04, -0.2), -- the Brown Charmer's tuft
	[376526888] = Vector3.new(0, 0.02, -0.16), -- the Straight Blonde fringe
}

local RED = Color3.fromRGB(200, 40, 50)
local DARK_RED = Color3.fromRGB(150, 24, 36)
local GOLD = Color3.fromRGB(255, 194, 31)
local NIGHT = Color3.fromRGB(30, 30, 40)
local PLUM = Color3.fromRGB(30, 11, 51)
local WHITE = Color3.fromRGB(248, 246, 240)
local YELLOW = Color3.fromRGB(245, 190, 40)
local GREEN = Color3.fromRGB(60, 160, 90)
local DARK_GREEN = Color3.fromRGB(36, 112, 62)
local DENIM = Color3.fromRGB(52, 84, 140)
local GLOVE = Color3.fromRGB(255, 214, 64)
local WOOD = Color3.fromRGB(196, 144, 86)
local STRAW = Color3.fromRGB(232, 190, 96)

-- One part of a uniform: where it sits on a limb (studs from the limb's
-- middle; the front is -Z), its shape and colour.
type Piece = {
	name: string,
	limb: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	shape: ("Block" | "Ball" | "Cylinder" | "Wedge")?, -- nil = Block; a cylinder's length is its X
}

export type Uniform = {
	shirt: Color3,
	bareArms: boolean, -- their skin shows under short sleeves; else long sleeves
	pants: Color3,
	pieces: { Piece },
}

-- What their face does. "happy": at work. "glad": you just hired or trained
-- them. "sad": they can't keep up.
export type Mood = "happy" | "glad" | "sad"

local FACES: { [Mood]: { smile: number, frown: number, open: number } } = {
	happy = { smile = 1, frown = 0, open = 0 },
	glad = { smile = 1, frown = 0, open = 0.75 },
	sad = { smile = 0, frown = 1, open = 0 },
}

-- A cylinder standing up: its length (X) turned to the limb's Y.
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function piece(
	name: string,
	limb: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	shape: ("Block" | "Ball" | "Cylinder" | "Wedge")?
): Piece
	return { name = name, limb = limb, size = size, at = at, color = color, shape = shape }
end

-- The same on both arms or legs: `limb` without its side ("Hand").
local function pair(name: string, limb: string, size: Vector3, y: number, color: Color3): { Piece }
	return {
		piece(name, `Left{limb}`, size, CFrame.new(0, y, 0), color),
		piece(name, `Right{limb}`, size, CFrame.new(0, y, 0), color),
	}
end
local GLOVE_SIZE = Vector3.new(1.05, 0.36, 1.09) -- round a hand
local SHOE_SIZE = Vector3.new(1.06, 0.36, 1.06) -- round a foot
local SLEEVE_SIZE = Vector3.new(1.06, 0.86, 1.06) -- round the top of an upper arm

local function extend(pieces: { Piece }, more: { Piece })
	table.move(more, 1, #more, #pieces + 1, pieces)
end

-- Half of a bow tie: two wedges back to back make a triangle whose tip is at
-- the knot. `side`: -1 to the left, 1 to the right.
local function bow(side: number): { Piece }
	local pieces: { Piece } = {}
	for _, up in { -1, 1 } do
		table.insert(
			pieces,
			piece(
				"BowTie",
				"UpperTorso",
				Vector3.new(0.12, 0.17, 0.36),
				CFrame.new(side * 0.25, 0.64 + up * 0.085, -0.56)
					* CFrame.Angles(0, math.rad(-90 * side), 0)
					* CFrame.Angles(0, 0, if up > 0 then 0 else math.pi),
				PLUM,
				"Wedge"
			)
		)
	end
	return pieces
end

local CAP_AT = CFrame.new(0, 0.92, 0.03) * CFrame.Angles(0, 0, math.rad(-7)) -- worn a little to one side
local CASHIER: { Piece } = {
	piece("Cap", "Head", Vector3.new(0.44, 1.2, 1.2), CAP_AT * UPRIGHT, RED, "Cylinder"),
	piece(
		"CapBand",
		"Head",
		Vector3.new(0.13, 1.27, 1.27),
		CAP_AT * CFrame.new(0, -0.16, 0) * UPRIGHT,
		GOLD,
		"Cylinder"
	),
	piece(
		"CapTop",
		"Head",
		Vector3.new(0.05, 1.08, 1.08),
		CAP_AT * CFrame.new(0, 0.23, 0) * UPRIGHT,
		DARK_RED,
		"Cylinder"
	),
	piece(
		"CapBadge",
		"Head",
		Vector3.new(0.24, 0.24, 0.24),
		CAP_AT * CFrame.new(0, 0.06, -0.58),
		GOLD,
		"Ball"
	),
	piece("Knot", "UpperTorso", Vector3.new(0.17, 0.2, 0.17), CFrame.new(0, 0.64, -0.57), GOLD),
	piece("Button", "UpperTorso", Vector3.new(0.17, 0.17, 0.17), CFrame.new(0, 0.2, -0.5), GOLD, "Ball"),
	piece("Button", "UpperTorso", Vector3.new(0.17, 0.17, 0.17), CFrame.new(0, -0.2, -0.5), GOLD, "Ball"),
	piece("Button", "UpperTorso", Vector3.new(0.17, 0.17, 0.17), CFrame.new(0, -0.6, -0.5), GOLD, "Ball"),
}
extend(CASHIER, pair("Shoulder", "UpperArm", Vector3.new(1.06, 0.14, 1.06), 0.55, GOLD))
extend(CASHIER, pair("Glove", "Hand", GLOVE_SIZE, 0, WHITE))
extend(CASHIER, bow(-1))
extend(CASHIER, bow(1))

local SNACK_WORKER: { Piece } = {
	-- A paper hat: long, narrow and white, with a red band.
	piece("Hat", "Head", Vector3.new(0.86, 0.5, 1.34), CFrame.new(0, 0.99, 0), WHITE),
	piece("HatBand", "Head", Vector3.new(0.92, 0.18, 1.4), CFrame.new(0, 0.8, 0), RED),
	piece(
		"HatBadge",
		"Head",
		Vector3.new(0.08, 0.3, 0.3),
		CFrame.new(0, 1.03, -0.66) * CFrame.Angles(0, math.rad(90), 0),
		YELLOW,
		"Cylinder"
	),
	-- The apron: a bib, a red tie round the waist and a skirt, which hangs
	-- out in front of the knees.
	piece("Bib", "UpperTorso", Vector3.new(1.3, 1.15, 0.1), CFrame.new(0, -0.1, -0.53), WHITE),
	piece("Tie", "UpperTorso", Vector3.new(2.08, 0.2, 1.08), CFrame.new(0, -0.7, 0), RED),
	piece(
		"Skirt",
		"LowerTorso",
		Vector3.new(1.9, 1.05, 0.1),
		CFrame.new(0, 0, -0.56) * CFrame.Angles(math.rad(18), 0, 0) * CFrame.new(0, -0.52, 0),
		WHITE
	),
}
extend(SNACK_WORKER, pair("Sleeve", "UpperArm", SLEEVE_SIZE, 0.22, YELLOW))
-- Two red stripes down the bib, like a popcorn bucket's.
for _, x in { -0.42, 0.42 } do
	table.insert(
		SNACK_WORKER,
		piece("Stripe", "UpperTorso", Vector3.new(0.2, 1.15, 0.06), CFrame.new(x, -0.1, -0.57), RED)
	)
end

-- The broom, held like a sword: up along the hand's front (-Z), so it stands
-- up when the arm reaches forward (StaffAnimationController's hold).
local GRIP = CFrame.new(0, -0.15, 0)
local CLEANER: { Piece } = {
	piece("Cap", "Head", Vector3.new(0.46, 1.3, 1.3), CFrame.new(0, 0.82, 0.04) * UPRIGHT, GREEN, "Cylinder"),
	piece(
		"CapTop",
		"Head",
		Vector3.new(0.1, 1.02, 1.02),
		CFrame.new(0, 1.09, 0.04) * UPRIGHT,
		GREEN,
		"Cylinder"
	),
	piece(
		"Visor",
		"Head",
		Vector3.new(1.06, 0.1, 0.62),
		CFrame.new(0, 0.63, -0.76) * CFrame.Angles(math.rad(8), 0, 0),
		DARK_GREEN
	),
	piece("CapBadge", "Head", Vector3.new(0.5, 0.26, 0.08), CFrame.new(0, 0.86, -0.6), WHITE),
	-- Dungarees: a bib and two straps over the shoulders.
	piece("Bib", "UpperTorso", Vector3.new(1.2, 0.95, 0.1), CFrame.new(0, -0.32, -0.53), DENIM),
	piece("Strap", "UpperTorso", Vector3.new(0.24, 1.66, 1.12), CFrame.new(-0.5, 0.02, 0), DENIM),
	piece("Strap", "UpperTorso", Vector3.new(0.24, 1.66, 1.12), CFrame.new(0.5, 0.02, 0), DENIM),
	piece("Button", "UpperTorso", Vector3.new(0.18, 0.18, 0.18), CFrame.new(-0.5, 0.12, -0.56), GOLD, "Ball"),
	piece("Button", "UpperTorso", Vector3.new(0.18, 0.18, 0.18), CFrame.new(0.5, 0.12, -0.56), GOLD, "Ball"),
	piece(
		BROOM .. "Handle",
		"RightHand",
		Vector3.new(4.3, 0.16, 0.16),
		GRIP * CFrame.new(0, 0, 0.75) * CFrame.Angles(0, math.rad(90), 0),
		WOOD,
		"Cylinder"
	),
	piece(
		BROOM .. "Head",
		"RightHand",
		Vector3.new(1.2, 0.36, 0.26),
		GRIP * CFrame.new(0, 0, 2.75),
		DARK_GREEN
	),
	piece(
		BROOM .. "Bristles",
		"RightHand",
		Vector3.new(1.12, 0.32, 0.5),
		GRIP * CFrame.new(0, 0, 3.12),
		STRAW
	),
}

extend(CLEANER, pair("Glove", "Hand", GLOVE_SIZE, 0, GLOVE))
extend(CLEANER, pair("Shoe", "Foot", SHOE_SIZE, 0, NIGHT))

StaffOutfit.UNIFORMS = {
	Cashier = { shirt = RED, bareArms = false, pants = NIGHT, pieces = CASHIER },
	SnackWorker = { shirt = YELLOW, bareArms = true, pants = NIGHT, pieces = SNACK_WORKER },
	Cleaner = { shirt = GREEN, bareArms = false, pants = DENIM, pieces = CLEANER },
} :: { [StaffTeam.Role]: Uniform }

-- What Roblox needs to build `person`: the default R15 body in the uniform's
-- colours, with their hair. With `plain`, no hair: what they wear if Roblox
-- can't load it.
function StaffOutfit.describe(
	role: StaffTeam.Role,
	person: StaffTeam.Person,
	plain: boolean?
): HumanoidDescription
	local uniform = StaffOutfit.UNIFORMS[role]
	local skin = Config.GuestOutfits.skinTones[person.skin] or Color3.fromRGB(234, 192, 134)
	local arms = if uniform.bareArms then skin else uniform.shirt
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = skin
	description.LeftArmColor = arms
	description.RightArmColor = arms
	description.TorsoColor = uniform.shirt
	description.LeftLegColor = uniform.pants
	description.RightLegColor = uniform.pants
	if person.hair > 0 and not plain then
		description.HairAccessory = tostring(person.hair)
	end
	return description
end

-- Puts the uniform's parts on a model made from `describe`, welded to its
-- limbs. Call it before the model goes into the Workspace. `broom` = false
-- leaves the broom out (a portrait).
function StaffOutfit.dress(model: Model, role: StaffTeam.Role, person: StaffTeam.Person, broom: boolean?)
	local uniform = StaffOutfit.UNIFORMS[role]
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	local bald = model:FindFirstChildOfClass("Accessory") == nil -- also when their hair didn't load
	local onHead = CFrame.new(if bald then HAT_ON_BALD else HAT_ON[person.hair] or Vector3.zero)
	for _, spec in uniform.pieces do
		local limb = model:FindFirstChild(spec.limb)
		local isBroom = string.sub(spec.name, 1, #BROOM) == BROOM
		if limb == nil or not limb:IsA("BasePart") or (isBroom and broom == false) then
			continue
		end
		local part: BasePart
		if spec.shape == "Wedge" then
			part = Instance.new("WedgePart")
		else
			local made = Instance.new("Part")
			made.Shape = if spec.shape == "Ball"
				then Enum.PartType.Ball
				elseif spec.shape == "Cylinder" then Enum.PartType.Cylinder
				else Enum.PartType.Block
			part = made
		end
		part.Name = spec.name
		part.Size = spec.size
		part.Color = spec.color
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false -- a click goes through to the worker under it
		part.Massless = true
		part.CastShadow = isBroom -- the body already casts one
		local at = if spec.limb == "Head" then onHead * spec.at else spec.at
		part.CFrame = limb.CFrame * at -- outside the Workspace a weld moves nothing
		local weld = Instance.new("Weld")
		weld.Part0 = limb
		weld.Part1 = part
		weld.C0 = at
		weld.Parent = part
		part.Parent = folder
	end
	folder.Parent = model
end

-- Their face, on this client: Roblox's default head is a dynamic one, whose
-- mouth moves (FaceControls). Each client does it for the workers it sees,
-- because what the server sets on a face never reaches the clients. Roblox's
-- emotes move the mouth too (the point at each sale, the cheer), and leave
-- it flat when they end: so set it again after one. Nothing happens when
-- they have no such face (or it hasn't arrived yet).
function StaffOutfit.face(model: Model, mood: Mood)
	local head = model:FindFirstChild("Head")
	local controls = if head then head:FindFirstChildOfClass("FaceControls") else nil
	if controls == nil then
		return
	end
	local face = FACES[mood]
	controls.LeftLipCornerPuller = face.smile
	controls.RightLipCornerPuller = face.smile
	controls.LeftLipCornerDown = face.frown
	controls.RightLipCornerDown = face.frown
	controls.JawDrop = face.open
end

return StaffOutfit
