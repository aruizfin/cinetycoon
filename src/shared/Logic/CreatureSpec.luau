--!strict
-- Pure description of a creature rig (Decisions D-010 to D-012).
-- No Roblox APIs and no requires, so it runs in Studio and in Lune tests.
--
-- A species sheet (src/shared/Creatures/<Species>.luau) lists Parts in the
-- REST POSE, in model space: studs, the floor at y = 0, the creature facing
-- -Z (Roblox "forward"), its right side at +X. Creatures/init.luau turns the
-- sheet into a Model: one invisible HumanoidRootPart, the parts, a Motor6D per
-- joint (the "bones") and a Weld for every decoration part.
--
-- Every species uses the SAME skeleton (docs/03-ART-PIPELINE.md, "one shared
-- skeleton"), so one set of poses and, later, one set of Blender animations
-- works for all of them:
--
--   HumanoidRootPart
--   +- Hips --+- Spine --+- Neck -- Head -+- Mouth (optional)
--             |          |                +- Shades (optional)
--             |          |                +- Glasses (optional)
--             |          +- LeftArm, RightArm
--             +- LeftLeg, RightLeg
--             +- Tail (optional)
--
-- Shades (D-081) is Muah Muah Stellina's heart sunglasses: they slide down
-- her nose when she peeks over them and winks. Glasses (D-094) is Occhio
-- Occhio Tarsio's 3D glasses: they jump off its face.

export type Vec3 = { number } -- { x, y, z }

export type PartSpec = {
	name: string,
	size: Vec3,
	position: Vec3, -- centre, rest pose, model space
	rotation: Vec3?, -- degrees around X, Y, Z (CFrame.Angles order)
	color: string, -- hex, e.g. "F5F3EC"
	material: string?, -- a key of CreatureSpec.MATERIALS; default SmoothPlastic
	shape: string?, -- "Block" (default), "Ball", "Cylinder" or "Wedge"
	-- Decoration: welded to this part, or to "HumanoidRootPart" (the root,
	-- which the poses never move: the walrus's slushies stand still while it
	-- waddles). Bones leave it nil.
	attachTo: string?,
	-- A prop shown only during a gag (D-090): hidden at rest, until a cue
	-- shows it with the parts welded to it (the walrus's ice cap). Or a hand
	-- that is only the spot where a guest's snack goes, never seen (the
	-- walrus's, between its slushies: its paddles are full).
	hidden: boolean?,
}

export type JointSpec = {
	bone: string, -- the part that moves (Motor6D.Part1); also the pose key
	parent: string, -- the part it hangs from (Motor6D.Part0)
	pivot: Vec3, -- the hinge point, rest pose, model space
}

export type LabelSpec = {
	part: string,
	face: string, -- "Left", "Right", "Front", "Back", "Top" or "Bottom"
	title: string,
	subtitle: string,
	color: string,
}

export type PointSpec = {
	name: string, -- becomes an Attachment; effects come out of it
	part: string,
	offset: Vec3, -- from the part's centre, in the part's space
}

export type Sounds = {
	-- Sound asset IDs ("rbxassetid://123"). Empty string = no sound yet.
	arrival: string, -- the spawn fanfare, with the arrival gag
	snap: string, -- the served gag's sound (the Pellicano's "CIAK!")
}

-- A prop let go (D-094: the fox's notepad): it falls from the part it rides
-- on to a place on the floor, and lies there while the body moves on, until
-- a cue's `pick` or the end of the action puts it back.
export type Drop = {
	prop: string, -- its name, as in `show` and `hide`
	position: Vec3, -- where its middle lands, model space
	-- How it has turned by then from its rest pose: degrees around X, Y, Z of
	-- the model (CFrame.Angles order).
	rotation: Vec3,
	seconds: number, -- how long it falls
}

-- A dropped prop goes back to the part it rides on.
export type Pick = { prop: string, seconds: number }

-- A step on a gag's timeline (D-090), `at` seconds after its action starts:
-- props shown or hidden (parts by name, each with the parts welded to it:
-- the game-ready model's props, or the stand-in's parts of the same names),
-- a burst at a point, a sound. A name can also be one of the model's faces
-- (MeshFace, D-094): shown, the body wears its texture. When the action
-- ends, every prop goes back to how it was (the walrus's slushies are full
-- again).
export type Cue = {
	at: number,
	show: { string }?,
	hide: { string }?,
	drop: Drop?, -- a prop falls on the floor (D-094)
	pick: Pick?, -- and goes back to its place
	effect: string?, -- a burst (CreatureSpec.EFFECTS)
	point: string?, -- where the burst comes from; nil = the gag's point
	color: string?, -- hex, for the burst; nil = its own colours
	sound: string?, -- "rbxassetid://..." ("" or nil = none)
	play: number?, -- seconds of the sound to play before it fades out (nil: all of it)
}

-- A creature's comic moment (D-081): a one-shot pose from
-- Logic/CreaturePose, the word that pops up and a little burst. The client
-- plays it (CreatureController); its sound is in Sounds.
export type Gag = {
	action: string, -- a CreaturePose action (CreatureSpec.ACTIONS): "Snap", "Kiss", ...
	text: string, -- the comic word, e.g. "CIAK!"; "" for none
	color: string?, -- hex; nil = the star's own colour (the projector's warm white, a Mythic's gold)
	point: string, -- the effect point it comes from: "BeakTip", "AboveHead" or "ChestFx"
	effect: string?, -- a burst there (CreatureSpec.EFFECTS): "chalk", "hearts"; nil for none
	atYou: boolean?, -- true: served, it turns to its cinema's owner for it, if they are close
	cues: { Cue }?, -- more steps on its timeline: props, bursts, sounds (D-090)
}

export type Gags = {
	arrival: Gag, -- as it walks in (every client, when the model appears)
	served: Gag, -- when its order is served (Creatures.playServed)
}

-- THE GAME-READY MODEL (D-046, D-066). A sheet can name its Blender model: one
-- skinned mesh and its texture, uploaded to Roblox, on the shared skeleton:
-- a bone per joint, with the joint's name and pivot, under a "Root" bone on
-- the floor. Creatures/init.luau then shows the mesh instead of the blocky
-- parts. It keeps the bone parts and the hands (MESH_KEEP), invisible, moving
-- with the bones, so everything that follows a part still follows the body:
-- the nametag on "Head", snacks in the hands, the effect points. Parts the
-- sheet lists in `shown` stay visible: what the mesh leaves out (Stellina's
-- signed photo). If Roblox can't load the mesh, its `fallback` model shows
-- instead (D-088: the Pellicano's v02 falls back to v01), and if none loads,
-- the blocky parts are built as before. A model can also have rigid props,
-- meshes of their own on the same texture (D-090: the walrus's slushies and
-- ice cap), and its asset ids can wait for its upload (all 0 until then: the
-- next model, or the blocky parts, show).

-- A point on the mesh (an Attachment, like PointSpec): an effect point, or
-- a hand's "Palm" (a second one's is "LeftPalm": names are unique), for a
-- hand that carries like a waiter: a guest's snack stands on it (GuestNpcs),
-- where it would hang in front of another hand.
export type MeshPoint = {
	name: string,
	part: string, -- the bone part or hand it rides on, so it follows that bone ("HumanoidRootPart": never moves)
	position: Vec3, -- model space, rest pose
}

-- A rigid piece of the game-ready model with its own mesh, on the model's
-- texture (D-090): the walrus's two slushies, full and crumpled, and the ice
-- cap of its BRAIN FREEZE. Welded where it sits in the rest pose to a kept
-- part, so it moves with that bone (the cap with the head), or to the root,
-- so it never moves. A hidden one shows only when a gag's cue shows it.
export type MeshProp = {
	name: string, -- the name cues show and hide it by (the stand-in's parts have the same names)
	meshId: number, -- asset id of its mesh (no bones); 0 until uploaded
	size: Vec3, -- its box, studs
	center: Vec3, -- its box's centre in model space, rest pose
	part: string, -- a kept part (a bone part or a hand) or "HumanoidRootPart"
	hidden: boolean?, -- true = hidden at rest
}

-- Another texture for the whole body, for a moment (D-094): the opossum's
-- play-dead face, X eyes and all. On the same mesh and texture layout. A
-- gag's cue shows it by name, like a prop, and the body wears its own
-- texture again once it is hidden. The stand-in's part of that name (hidden
-- at rest) does the same job with blocks.
export type MeshFace = { name: string, textureId: number }

-- How a variant looks on the same mesh (the Golden Pellicano: gold).
export type MeshLook = {
	textureId: number?, -- another texture with the same layout; nil keeps the base's
	material: string?, -- a key of MATERIALS; nil = SmoothPlastic
	tint: string?, -- hex: washes the whole creature in this colour (its Highlight's fill)
	tintTransparency: number?, -- 0 = a solid tint, 1 = none
}

export type MeshSpec = {
	version: string?, -- which model, e.g. "v02": in warnings and the built model's MeshVersion attribute
	-- Asset ids of the skinned mesh and its texture. A model not uploaded
	-- yet has every id 0 (these, its props' and its faces'): it is passed
	-- over (D-090).
	meshId: number,
	textureId: number,
	size: Vec3, -- the mesh's box, studs (Studio's 3D Importer reads it)
	center: Vec3, -- the box's centre in model space: feet on y = 0, facing -Z
	-- Degrees round Y that every bone's frame is turned in the mesh. An FBX
	-- from Blender comes in with its Root bone turned 180 and the bones under
	-- it not turned, so each bone's own axes point back and to the left.
	boneTurn: number,
	seatHeight: number, -- like Species.seatHeight, for this body's belly
	points: { MeshPoint }, -- the points on this body (instead of Species.points)
	-- The sheet's parts that stay, visible, with the mesh, labels and all: what
	-- it leaves out (Stellina's signed photo). Each hangs from a bone part, a
	-- hand or another shown part, so it moves with the body.
	shown: { string }?,
	material: string?, -- MeshLook's fields, for the base look
	tint: string?,
	tintTransparency: number?,
	props: { MeshProp }?, -- its rigid pieces (D-090); they load with the body, or neither shows
	faces: { MeshFace }?, -- its body's other textures (D-094)
	-- Another model of the same creature (same bones and texture layout),
	-- shown if Roblox can't load this one; nil = the blocky stand-in.
	fallback: MeshSpec?,
}

-- A bone of the mesh, as Creatures/init.luau makes it.
export type MeshBone = {
	name: string,
	parent: string?, -- nil for the Root, which hangs from the MeshPart
	position: Vec3, -- its pivot, model space
}

-- A turn of one bone about an axis in the model's axes, `degrees` round it.
export type Turn = { bone: string, axis: Vec3, degrees: number }

-- What a creature does in its own way, where the shared poses don't fit its
-- body (D-094). Every field is optional: nil = as every other creature.
export type Habits = {
	-- Its arms hold something against its body (the opossum hugs its popcorn
	-- box): breathing and walking don't swing them.
	armsStill: boolean?,
	-- How far its Mouth and Head turn, in degrees, at the widest of a munch
	-- in its seat. nil = a beak's, whose top half lifts (+). A Mouth bone
	-- that is a lower jaw drops (-).
	munch: { mouth: number, head: number }?,
	-- What else turns while it sits: a tail that would go through the
	-- backrest swings out to the side.
	sit: { Turn }?,
	-- The snack it always holds as part of its body, by its menu id (the
	-- opossum's popcorn box). Bought, it isn't drawn a second time.
	holds: string?,
	-- How an arm that hangs down comes up to carry a snack: the arm with its
	-- first snack, then the one with its second. The snack stays upright.
	carry: { Turn }?,
}

export type Species = {
	id: string, -- also the Model's name, e.g. "CiakCiakPellicano"
	displayName: string,
	rarity: string, -- "Rare", "Epic", "Legendary" or "Mythic"
	rootSize: Vec3,
	hipHeight: number, -- floor to the bottom of HumanoidRootPart
	seatHeight: number, -- seat cushion to the root's centre when seated (GuestNpcs SIT_HEIGHT)
	-- How far the body lowers, relative to the root, when seated. 0 = it sits
	-- on its rump as it stands (the walrus): its legs stay put too.
	sitDrop: number,
	parts: { PartSpec },
	joints: { JointSpec },
	labels: { LabelSpec },
	points: { PointSpec },
	sounds: Sounds,
	gags: Gags?, -- its arrival and served moments; nil = CreatureSpec.DEFAULT_GAGS
	mesh: MeshSpec?, -- the game-ready model, if it has one
	habits: Habits?, -- what it does in its own way (D-094)
}

local CreatureSpec = {}

CreatureSpec.ROOT = "HumanoidRootPart"

-- Bone -> the bone it must hang from. Required bones first.
CreatureSpec.SKELETON = table.freeze({
	Hips = "HumanoidRootPart",
	Spine = "Hips",
	Neck = "Spine",
	Head = "Neck",
	LeftArm = "Spine",
	RightArm = "Spine",
	LeftLeg = "Hips",
	RightLeg = "Hips",
	Mouth = "Head",
	Shades = "Head",
	Glasses = "Head",
	Tail = "Hips",
} :: { [string]: string })

CreatureSpec.OPTIONAL_BONES = table.freeze({
	Mouth = true,
	Shades = true,
	Glasses = true,
	Tail = true,
} :: { [string]: boolean })

-- Parts other code looks for by name: nametags and effects on "Head", the
-- popcorn bucket in "RightHand" (GuestNpcs, D-018).
CreatureSpec.REQUIRED_PARTS = table.freeze({ "Head", "RightHand" })

-- The game-ready model's top bone, on the floor under the model's origin.
CreatureSpec.ROOT_BONE = "Root"
-- The game-ready model's skinned body, a MeshPart of the creature's Model.
CreatureSpec.MESH_BODY = "Body"

-- Parts that are not bones but stay (invisible) when the mesh shows: GuestNpcs
-- puts a guest's snacks in them. Every bone part stays too.
CreatureSpec.MESH_KEEP = table.freeze({ "LeftHand", "RightHand" })
-- The most models a sheet's mesh and its fallbacks may hold (a loop of
-- fallbacks would never end).
CreatureSpec.MAX_MESH_CHAIN = 3

CreatureSpec.MATERIALS =
	table.freeze({ "SmoothPlastic", "Plastic", "Metal", "Fabric", "Neon", "Wood", "Glass", "Foil" })
CreatureSpec.SHAPES = table.freeze({ "Block", "Ball", "Cylinder", "Wedge" })
CreatureSpec.FACES = table.freeze({ "Left", "Right", "Front", "Back", "Top", "Bottom" })

-- The one-shot actions a gag can play: the same list as CreaturePose.ACTIONS
-- (this module has no requires; tests/CreaturePose.spec.luau checks they match).
CreatureSpec.ACTIONS = table.freeze({
	"Snap",
	"Honk",
	"Kiss",
	"StarPose",
	"Brrr",
	"BrainFreeze",
	"Blink",
	"Occhio",
	"Tiptoe",
	"PlayDead",
	"Review",
	"Mah",
	"Posters",
	"Hop",
})
-- The bursts a gag or a cue can make (CreatureController draws them): chalk
-- dust, hearts, and the walrus's (D-090) snowflakes, a little white puff and
-- a slurp up a straw. D-094: the tarsier's red and cyan 3D pop on two
-- springs, the opossum's flying popcorn and the little ghost that floats out
-- of it, the fox's gold stars.
CreatureSpec.EFFECTS =
	table.freeze({ "chalk", "hearts", "snow", "puff", "slurp", "pop3d", "popcorn", "ghost", "stars" })

-- What a sheet without `gags` plays: the pose alone, no word, no burst.
CreatureSpec.DEFAULT_GAGS = table.freeze({
	arrival = table.freeze({ action = "Honk", text = "", point = "AboveHead" }),
	served = table.freeze({ action = "Snap", text = "", point = "BeakTip" }),
}) :: Gags

local function contains(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function isVec3(value: Vec3): boolean
	return #value == 3
		and type(value[1]) == "number"
		and type(value[2]) == "number"
		and type(value[3]) == "number"
end

local function isHex(value: string): boolean
	return string.match(value, "^%x%x%x%x%x%x$") ~= nil
end

-- Root centre height above the floor when standing.
function CreatureSpec.rootCentreY(species: Species): number
	return species.hipHeight + species.rootSize[2] / 2
end

-- Lowest and highest point of a part (its box, rotated like CFrame.Angles).
function CreatureSpec.verticalExtent(part: PartSpec): (number, number)
	local rotation = part.rotation or { 0, 0, 0 }
	local rx, ry, rz = math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3])
	local sx, cx = math.sin(rx), math.cos(rx)
	local sy, cy = math.sin(ry), math.cos(ry)
	local sz, cz = math.sin(rz), math.cos(rz)
	-- Second row of Rx * Ry * Rz: how much each local axis points up.
	local up1 = sx * sy * cz + cx * sz
	local up2 = -sx * sy * sz + cx * cz
	local up3 = -sx * cy
	local half = (math.abs(up1) * part.size[1] + math.abs(up2) * part.size[2] + math.abs(up3) * part.size[3])
		/ 2
	return part.position[2] - half, part.position[2] + half
end

-- The parts hidden at rest (D-090): each `hidden` part and every part
-- welded to one, by name. A cue shows them during a gag.
function CreatureSpec.hiddenParts(species: Species): { [string]: boolean }
	local byName: { [string]: PartSpec } = {}
	for _, part in species.parts do
		byName[part.name] = part
	end
	local hidden: { [string]: boolean } = {}
	for _, part in species.parts do
		local current: PartSpec? = part
		for _ = 1, #species.parts + 1 do
			if current == nil then
				break
			end
			if current.hidden then
				hidden[part.name] = true
				break
			end
			local attachTo = current.attachTo
			current = if attachTo then byName[attachTo] else nil
		end
	end
	return hidden
end

-- Lowest and highest point of the whole creature, standing, as it is seen
-- at rest (parts hidden until a gag left out).
function CreatureSpec.height(species: Species): (number, number)
	local hidden = CreatureSpec.hiddenParts(species)
	local low, high = math.huge, -math.huge
	for _, part in species.parts do
		if not hidden[part.name] then
			local bottom, top = CreatureSpec.verticalExtent(part)
			low = math.min(low, bottom)
			high = math.max(high, top)
		end
	end
	return low, high
end

function CreatureSpec.findPart(species: Species, name: string): PartSpec?
	for _, part in species.parts do
		if part.name == name then
			return part
		end
	end
	return nil
end

function CreatureSpec.findJoint(species: Species, bone: string): JointSpec?
	for _, joint in species.joints do
		if joint.bone == bone then
			return joint
		end
	end
	return nil
end

-- The bone a part moves with: itself for a bone, else the end of its attachTo
-- chain. Nil for a part on the root, which no bone moves (D-090).
function CreatureSpec.boneOf(species: Species, partName: string): string?
	local current = partName
	for _ = 1, #species.parts + 1 do
		local part = CreatureSpec.findPart(species, current)
		if part == nil then
			return nil
		end
		local attachTo = part.attachTo
		if attachTo == nil then
			return current
		end
		current = attachTo
	end
	return nil -- a loop; validate() reports it
end

-- The measurements CreaturePose needs (its Body type), read off the sheet:
-- the right leg and the parts that move with it (feet are not rotated).
-- Call only on a sheet that passes validate().
function CreatureSpec.body(species: Species)
	local hips = CreatureSpec.findJoint(species, "Hips")
	local leg = CreatureSpec.findJoint(species, "RightLeg")
	assert(hips and leg, "body() needs the Hips and RightLeg joints")
	local pivot = leg.pivot

	local lowest = math.huge
	for _, part in species.parts do
		if CreatureSpec.boneOf(species, part.name) == "RightLeg" then
			lowest = math.min(lowest, (CreatureSpec.verticalExtent(part)))
		end
	end
	-- Parts on the root stand still while the body moves (D-090: the
	-- walrus's slushies, a straw in each), so it moves less around them.
	local carries = false
	for _, part in species.parts do
		carries = carries or part.attachTo == CreatureSpec.ROOT
	end
	-- The sole: every leg part that reaches the floor.
	local front, back, side = math.huge, -math.huge, 0
	for _, part in species.parts do
		if CreatureSpec.boneOf(species, part.name) == "RightLeg" then
			local bottom = CreatureSpec.verticalExtent(part)
			if bottom <= lowest + 0.05 then
				front = math.min(front, part.position[3] - part.size[3] / 2)
				back = math.max(back, part.position[3] + part.size[3] / 2)
				side = math.max(side, math.abs(part.position[1] - pivot[1]) + part.size[1] / 2)
			end
		end
	end
	return {
		sitDrop = species.sitDrop,
		carries = carries,
		legLength = pivot[2] - lowest,
		toeReach = pivot[3] - front, -- forward is -Z
		heelReach = back - pivot[3],
		soleHalfWidth = side,
		hipSpread = math.abs(pivot[1] - hips.pivot[1]),
		hipDepth = hips.pivot[2] - pivot[2],
		hipForward = pivot[3] - hips.pivot[3],
		habits = species.habits,
	}
end

-- The parts a creature shown as its mesh keeps, in sheet order: every bone
-- part (the joints move them, and the mesh's bones move the same way) and
-- MESH_KEEP's parts. Code finds them by name; they are never seen.
function CreatureSpec.meshParts(species: Species, mesh: MeshSpec?): { PartSpec }
	local model = mesh or species.mesh
	local kept: { PartSpec } = {}
	for _, part in species.parts do
		if
			CreatureSpec.findJoint(species, part.name)
			or table.find(CreatureSpec.MESH_KEEP, part.name)
			or CreatureSpec.showsPart(model, part.name)
		then
			table.insert(kept, part)
		end
	end
	return kept
end

-- True for a part that stays visible with this mesh (MeshSpec.shown).
function CreatureSpec.showsPart(mesh: MeshSpec?, name: string): boolean
	local shown = if mesh then mesh.shown else nil
	return shown ~= nil and table.find(shown, name) ~= nil
end

-- Its body's colour (its Head part's, hex): what its mesh is drawn in until
-- its texture arrives. Call only on a sheet that passes validate().
function CreatureSpec.bodyColor(species: Species): string
	local head = CreatureSpec.findPart(species, "Head")
	return if head then head.color else "FFFFFF"
end

-- The mesh's bones, parents before children: the Root on the floor, then a
-- bone for each joint at its pivot. A joint hung from the root part hangs
-- from the Root bone. Call only on a sheet that passes validate().
function CreatureSpec.meshBones(species: Species): { MeshBone }
	local bones: { MeshBone } = { { name = CreatureSpec.ROOT_BONE, parent = nil, position = { 0, 0, 0 } } }
	local placed: { [string]: string } = { [CreatureSpec.ROOT] = CreatureSpec.ROOT_BONE }
	local left = #species.joints
	for _ = 1, #species.joints do
		for _, joint in species.joints do
			local parent = placed[joint.parent]
			if placed[joint.bone] == nil and parent ~= nil then
				table.insert(
					bones,
					{ name = joint.bone, parent = parent, position = table.clone(joint.pivot) }
				)
				placed[joint.bone] = joint.bone
				left -= 1
			end
		end
		if left == 0 then
			break
		end
	end
	return bones
end

-- The models a sheet can show, in the order the server tries them: its mesh,
-- then each fallback (D-088). Empty without a mesh. Stops at MAX_MESH_CHAIN.
function CreatureSpec.meshChain(species: Species): { MeshSpec }
	local chain: { MeshSpec } = {}
	local mesh = species.mesh
	while mesh and #chain < CreatureSpec.MAX_MESH_CHAIN do
		table.insert(chain, mesh)
		mesh = mesh.fallback
	end
	return chain
end

-- True once a game-ready model's asset ids are in (D-090): its mesh, its
-- texture, each prop's mesh and each face's texture. A model not uploaded
-- yet has them all 0, and the game passes it over until they are: the next
-- model of the chain shows, or the blocky stand-in.
function CreatureSpec.meshReady(mesh: MeshSpec): boolean
	if mesh.meshId <= 0 or mesh.textureId <= 0 then
		return false
	end
	for _, prop in CreatureSpec.propsOf(mesh) do
		if prop.meshId <= 0 then
			return false
		end
	end
	for _, face in CreatureSpec.facesOf(mesh) do
		if face.textureId <= 0 then
			return false
		end
	end
	return true
end

-- The model players see: the first of the chain with its asset ids in. Nil =
-- the blocky stand-in.
function CreatureSpec.shownMesh(species: Species): MeshSpec?
	for _, mesh in CreatureSpec.meshChain(species) do
		if CreatureSpec.meshReady(mesh) then
			return mesh
		end
	end
	return nil
end

-- The texture asset ids of the game-ready models among these sheets, their
-- faces' too (D-094), once each, smallest first. Clients fetch them when they
-- join (CreatureController), so the first star of a session isn't drawn
-- untextured while its texture downloads, and the opossum's first play-dead
-- face is there in time. Only the model each sheet shows: a fallback's texture
-- is fetched when a fallback first walks in (rare: only when Roblox can't
-- load the model).
function CreatureSpec.textureIds(sheets: { Species }): { number }
	local ids: { number } = {}
	local function add(id: number)
		if table.find(ids, id) == nil then
			table.insert(ids, id)
		end
	end
	for _, species in sheets do
		local mesh = CreatureSpec.shownMesh(species)
		if mesh then
			add(mesh.textureId)
			for _, face in CreatureSpec.facesOf(mesh) do
				add(face.textureId)
			end
		end
	end
	table.sort(ids)
	return ids
end

-- The top of a model's box above the feet.
function CreatureSpec.meshTop(mesh: MeshSpec): number
	return mesh.center[2] + mesh.size[2] / 2
end

-- The top of the creature standing, as it is drawn: the mesh's box when it
-- has a mesh, else its highest part.
function CreatureSpec.top(species: Species): number
	local mesh = CreatureSpec.shownMesh(species)
	if mesh then
		return CreatureSpec.meshTop(mesh)
	end
	local _, high = CreatureSpec.height(species)
	return high
end

-- A species' gags: its own, or DEFAULT_GAGS.
function CreatureSpec.gagsOf(species: Species): Gags
	return species.gags or CreatureSpec.DEFAULT_GAGS
end

-- A gag's cues, in sheet order (none if it has none).
function CreatureSpec.cuesOf(gag: Gag): { Cue }
	local cues: { Cue } = gag.cues or {}
	return cues
end

-- A game-ready model's props (none if it has none).
function CreatureSpec.propsOf(mesh: MeshSpec): { MeshProp }
	local props: { MeshProp } = mesh.props or {}
	return props
end

-- A game-ready model's other textures (none if it has none).
function CreatureSpec.facesOf(mesh: MeshSpec): { MeshFace }
	local faces: { MeshFace } = mesh.faces or {}
	return faces
end

-- The attribute of the model's body that holds a face's texture (D-094).
function CreatureSpec.faceAttribute(name: string): string
	return `Face_{name}`
end

-- The stand-in parts a cue shows or hides by `name` (D-090): that part and
-- every part welded to it, in sheet order; empty if there is no such part.
function CreatureSpec.propParts(species: Species, name: string): { string }
	local names: { string } = {}
	if CreatureSpec.findPart(species, name) == nil then
		return names
	end
	for _, part in species.parts do
		local current: string? = part.name
		for _ = 1, #species.parts + 1 do
			if current == nil or current == name then
				break
			end
			local spec = CreatureSpec.findPart(species, current)
			current = if spec then spec.attachTo else nil
		end
		if current == name then
			table.insert(names, part.name)
		end
	end
	return names
end

-- The parts hidden `time` seconds into a gag (D-090): those hidden at rest,
-- then each cue up to then hides or shows its props. Before the gag (a
-- negative time) it is how the creature looks at rest.
function CreatureSpec.hiddenAt(species: Species, gag: Gag, time: number): { [string]: boolean }
	local hidden = CreatureSpec.hiddenParts(species)
	for _, cue in CreatureSpec.cuesOf(gag) do
		if cue.at > time then
			break -- they come in time order (validate)
		end
		local hide: { string } = cue.hide or {}
		local show: { string } = cue.show or {}
		for _, name in hide do
			for _, part in CreatureSpec.propParts(species, name) do
				hidden[part] = true
			end
		end
		for _, name in show do
			for _, part in CreatureSpec.propParts(species, name) do
				hidden[part] = nil
			end
		end
	end
	return hidden
end

-- The props on the floor `time` seconds into a gag (D-094), by name: let go
-- by a cue's `drop` and not picked up again yet.
function CreatureSpec.droppedAt(gag: Gag, time: number): { [string]: Drop }
	local dropped: { [string]: Drop } = {}
	for _, cue in CreatureSpec.cuesOf(gag) do
		if cue.at > time then
			break -- they come in time order (validate)
		end
		local pick, drop = cue.pick, cue.drop
		if pick then
			dropped[pick.prop] = nil
		end
		if drop then
			dropped[drop.prop] = drop
		end
	end
	return dropped
end

-- What a guest carries of an order (D-032), one in each hand: its first two
-- snacks, without the one that is part of its body (Habits.holds, D-094: a
-- second popcorn box would cover the opossum's own).
function CreatureSpec.carried(habits: Habits?, items: { string }): { string }
	local holds = if habits then habits.holds else nil
	local carried: { string } = {}
	for _, id in items do
		if id ~= holds and #carried < 2 then
			table.insert(carried, id)
		end
	end
	return carried
end

-- Every part a gag's cues show or hide, once each: its props and the
-- stand-in parts welded to them.
function CreatureSpec.cueParts(species: Species, gag: Gag): { string }
	local names: { string } = {}
	for _, cue in CreatureSpec.cuesOf(gag) do
		local hide: { string } = cue.hide or {}
		local show: { string } = cue.show or {}
		for _, list in { hide, show } do
			for _, name in list do
				for _, part in CreatureSpec.propParts(species, name) do
					if table.find(names, part) == nil then
						table.insert(names, part)
					end
				end
			end
		end
	end
	return names
end

-- Every sound a species plays: its arrival and served sounds and its gags'
-- cues' sounds, once each, "" left out (Creatures.soundIds keeps them loaded).
function CreatureSpec.soundIds(species: Species): { string }
	local ids: { string } = {}
	local function add(soundId: string?)
		if soundId and soundId ~= "" and table.find(ids, soundId) == nil then
			table.insert(ids, soundId)
		end
	end
	add(species.sounds.arrival)
	add(species.sounds.snap)
	local gags = CreatureSpec.gagsOf(species)
	for _, gag in { gags.arrival, gags.served } do
		for _, cue in CreatureSpec.cuesOf(gag) do
			add(cue.sound)
		end
	end
	return ids
end

-- Every problem with a species sheet, as readable sentences. Empty = valid.
function CreatureSpec.validate(species: Species): { string }
	local problems: { string } = {}
	local function problem(text: string)
		table.insert(problems, text)
	end

	if not isVec3(species.rootSize) then
		problem("rootSize must be { x, y, z }")
	end
	if species.hipHeight <= 0 then
		problem("hipHeight must be above 0")
	end

	local byName: { [string]: PartSpec } = {}
	for _, part in species.parts do
		if part.name == CreatureSpec.ROOT then
			problem(`{part.name}: the root is made by the code, do not list it`)
		elseif byName[part.name] then
			problem(`{part.name}: two parts have this name`)
		end
		byName[part.name] = part
		if not isVec3(part.size) or not isVec3(part.position) then
			problem(`{part.name}: size and position need 3 numbers`)
		elseif part.size[1] <= 0 or part.size[2] <= 0 or part.size[3] <= 0 then
			problem(`{part.name}: size must be above 0`)
		end
		if part.rotation and not isVec3(part.rotation) then
			problem(`{part.name}: rotation needs 3 numbers`)
		end
		if not isHex(part.color) then
			problem(`{part.name}: color "{part.color}" is not a 6-digit hex colour`)
		end
		if part.material and not contains(CreatureSpec.MATERIALS, part.material) then
			problem(`{part.name}: unknown material "{part.material}"`)
		end
		if part.shape and not contains(CreatureSpec.SHAPES, part.shape) then
			problem(`{part.name}: unknown shape "{part.shape}"`)
		end
	end

	local jointOf: { [string]: JointSpec } = {}
	for _, joint in species.joints do
		local wanted = CreatureSpec.SKELETON[joint.bone]
		if wanted == nil then
			problem(`{joint.bone}: not a bone of the shared skeleton`)
		elseif joint.parent ~= wanted then
			problem(`{joint.bone}: must hang from {wanted}, not {joint.parent}`)
		end
		if jointOf[joint.bone] then
			problem(`{joint.bone}: has two joints`)
		end
		jointOf[joint.bone] = joint
		local part = byName[joint.bone]
		if part == nil then
			problem(`{joint.bone}: joint has no part with that name`)
		elseif part.attachTo ~= nil then
			problem(`{joint.bone}: a bone moves on its joint, so it cannot also be attached`)
		end
		if joint.parent ~= CreatureSpec.ROOT and byName[joint.parent] == nil then
			problem(`{joint.bone}: parent {joint.parent} is not a part`)
		end
		if not isVec3(joint.pivot) then
			problem(`{joint.bone}: pivot needs 3 numbers`)
		end
	end
	for bone in CreatureSpec.SKELETON do
		if jointOf[bone] == nil and not CreatureSpec.OPTIONAL_BONES[bone] then
			problem(`{bone}: required bone is missing`)
		end
	end

	-- Every part must hang off the root: through bones, or attached to a part
	-- that does, or to the root itself.
	for _, part in species.parts do
		local current: string = part.name
		local steps = 0
		while current ~= CreatureSpec.ROOT do
			steps += 1
			if steps > #species.parts + 1 then
				problem(`{part.name}: attachments go round in a loop`)
				break
			end
			local joint = jointOf[current]
			if joint then
				current = joint.parent
			else
				local spec = byName[current]
				if spec == nil or spec.attachTo == nil then
					problem(`{part.name}: not connected to the root (no joint and no attachTo)`)
					break
				end
				if spec.attachTo ~= CreatureSpec.ROOT and byName[spec.attachTo] == nil then
					problem(`{spec.name}: attachTo {spec.attachTo} is not a part`)
					break
				end
				current = spec.attachTo
			end
		end
	end

	-- A hidden part is a prop's or a hand's: never a bone.
	for _, part in species.parts do
		if part.hidden and jointOf[part.name] then
			problem(`{part.name}: a bone cannot be hidden`)
		end
	end

	for _, name in CreatureSpec.REQUIRED_PARTS do
		if byName[name] == nil then
			problem(`{name}: required part is missing`)
		end
	end
	-- What it does in its own way (D-094).
	local habits = species.habits
	if habits then
		type Turns = { name: string, list: { Turn } }
		local sit: { Turn } = habits.sit or {}
		local carry: { Turn } = habits.carry or {}
		for _, turns in { { name = "sit", list = sit }, { name = "carry", list = carry } } :: { Turns } do
			local turned: { [string]: boolean } = {}
			for _, turn in turns.list do
				local where = `habits.{turns.name} {turn.bone}`
				if jointOf[turn.bone] == nil then
					problem(`{where}: not a bone of this creature`)
				elseif turned[turn.bone] then
					problem(`{where}: turned twice`)
				end
				turned[turn.bone] = true
				local axis = turn.axis
				if not isVec3(axis) or (axis[1] == 0 and axis[2] == 0 and axis[3] == 0) then
					problem(`{where}: axis needs 3 numbers, not all 0`)
				end
			end
		end
		if habits.munch and jointOf.Mouth == nil then
			problem("habits.munch: it has no Mouth bone")
		end
	end
	for _, label in species.labels do
		if byName[label.part] == nil then
			problem(`label "{label.title}": part {label.part} does not exist`)
		end
		if not contains(CreatureSpec.FACES, label.face) then
			problem(`label "{label.title}": unknown face "{label.face}"`)
		end
		if not isHex(label.color) then
			problem(`label "{label.title}": color is not a 6-digit hex colour`)
		end
	end
	for _, point in species.points do
		if point.part ~= CreatureSpec.ROOT and byName[point.part] == nil then
			problem(`point {point.name}: part {point.part} does not exist`)
		end
	end

	-- What a cue may show, hide or drop: a stand-in part that is no bone and
	-- no part other code holds on to (D-090).
	local function checkProp(where: string, name: string)
		if byName[name] == nil then
			problem(`{where}: {name} is not a part of the sheet`)
		elseif
			jointOf[name]
			or table.find(CreatureSpec.REQUIRED_PARTS, name)
			or table.find(CreatureSpec.MESH_KEEP, name)
		then
			problem(
				`{where}: {name} is a bone or a part other code holds on to, so cues cannot show, hide or drop it`
			)
		end
	end

	local gags = species.gags
	if gags then
		local pointNames: { [string]: boolean } = {}
		for _, point in species.points do
			pointNames[point.name] = true
		end
		type Entry = { which: string, gag: Gag? }
		local entries: { Entry } =
			{ { which = "arrival", gag = gags.arrival }, { which = "served", gag = gags.served } }
		for _, entry in entries do
			local which, gag = entry.which, entry.gag
			if gag == nil then
				problem(`gags: no {which} gag`)
				continue
			end
			if not contains(CreatureSpec.ACTIONS, gag.action) then
				problem(`gags.{which}: unknown action "{gag.action}"`)
			end
			if not pointNames[gag.point] then
				problem(`gags.{which}: point {gag.point} is not one of the sheet's points`)
			end
			local color = gag.color
			if color and not isHex(color) then
				problem(`gags.{which}: color "{color}" is not a 6-digit hex colour`)
			end
			local effect = gag.effect
			if effect and not contains(CreatureSpec.EFFECTS, effect) then
				problem(`gags.{which}: unknown effect "{effect}"`)
			end
			local last = 0
			local onFloor: { [string]: boolean } = {} -- props dropped and not picked up yet
			for index, cue in CreatureSpec.cuesOf(gag) do
				local where = `gags.{which}.cues[{index}]`
				if cue.at < last then
					problem(`{where}: at must be 0 or more, and cues must be in time order`)
				end
				last = math.max(last, cue.at)
				local shown: { string } = cue.show or {}
				local hiddenNames: { string } = cue.hide or {}
				for _, name in shown do
					checkProp(where, name)
				end
				for _, name in hiddenNames do
					checkProp(where, name)
				end
				local drop = cue.drop
				if drop then
					checkProp(where, drop.prop)
					if not isVec3(drop.position) or not isVec3(drop.rotation) then
						problem(`{where}: a drop's position and rotation need 3 numbers`)
					end
					if not (drop.seconds > 0) then
						problem(`{where}: a drop's seconds must be above 0`)
					end
					onFloor[drop.prop] = true
				end
				local pick = cue.pick
				if pick then
					if not onFloor[pick.prop] then
						problem(`{where}: {pick.prop} is picked up, but no cue before it dropped it`)
					end
					if not (pick.seconds > 0) then
						problem(`{where}: a pick's seconds must be above 0`)
					end
					onFloor[pick.prop] = nil
				end
				local cueEffect = cue.effect
				if cueEffect and not contains(CreatureSpec.EFFECTS, cueEffect) then
					problem(`{where}: unknown effect "{cueEffect}"`)
				end
				local cuePoint = cue.point
				if cuePoint and not pointNames[cuePoint] then
					problem(`{where}: point {cuePoint} is not one of the sheet's points`)
				end
				local cueColor = cue.color
				if cueColor and not isHex(cueColor) then
					problem(`{where}: color "{cueColor}" is not a 6-digit hex colour`)
				end
				local sound = cue.sound
				if sound and sound ~= "" and string.match(sound, "^rbxassetid://%d+$") == nil then
					problem(`{where}: sound "{sound}" is not "rbxassetid://" and a number`)
				end
				local play = cue.play
				if play and (sound == nil or not (play > 0)) then
					problem(`{where}: play is the seconds of its sound to play: above 0, with a sound`)
				end
			end
		end
	end

	local chain = CreatureSpec.meshChain(species)
	if #chain > 0 then
		local last = chain[#chain]
		if last.fallback then
			problem(`mesh: more than {CreatureSpec.MAX_MESH_CHAIN} models in its fallbacks (a loop?)`)
		end
		local hiddenParts = CreatureSpec.hiddenParts(species)
		local meshIds: { [number]: boolean } = {}
		local firstPoints: { [string]: boolean } = {}
		local firstProps: { [string]: boolean } = {}
		for index, mesh in chain do
			-- "mesh" for the model shown, "mesh fallback v01" for the ones behind it.
			local label = if index == 1 then "mesh" else `mesh fallback {mesh.version or index - 1}`
			local shown: { string } = mesh.shown or {}
			local listed: { [string]: boolean } = {}
			for _, name in shown do
				if listed[name] then
					problem(`{label} shown {name}: listed twice`)
				end
				listed[name] = true
				if byName[name] == nil then
					problem(`{label} shown {name}: not a part`)
				elseif jointOf[name] or table.find(CreatureSpec.MESH_KEEP, name) then
					problem(`{label} shown {name}: the mesh draws it, so it stays invisible`)
				end
			end
			-- The kept parts must hang off the root by themselves (a hand from
			-- its arm or right on the root, a shown part from a hand).
			local kept: { [string]: boolean } = { [CreatureSpec.ROOT] = true }
			for _, part in CreatureSpec.meshParts(species, mesh) do
				kept[part.name] = true
			end
			for _, part in CreatureSpec.meshParts(species, mesh) do
				local attachTo = part.attachTo
				if attachTo and not kept[attachTo] then
					problem(`{label}: {part.name} is kept but hangs from {attachTo}, which is not`)
				end
			end
			-- Its asset ids: every one, or none yet (all 0: not uploaded, so it
			-- is passed over until they are put in).
			local ids = { mesh.meshId, mesh.textureId }
			for _, prop in CreatureSpec.propsOf(mesh) do
				table.insert(ids, prop.meshId)
			end
			for _, face in CreatureSpec.facesOf(mesh) do
				table.insert(ids, face.textureId)
			end
			local set, unset = 0, 0
			for _, id in ids do
				if id > 0 and id == math.floor(id) then
					set += 1
				elseif id == 0 then
					unset += 1
				end
			end
			if set ~= #ids and unset ~= #ids then
				problem(
					`{label}: meshId, textureId and the props' meshIds must be asset ids (or all 0 until it is uploaded), and a face's textureId too`
				)
			elseif set > 0 and meshIds[mesh.meshId] then
				problem(`{label}: falls back to a mesh already tried`)
			end
			meshIds[mesh.meshId] = true
			if not isVec3(mesh.size) or not isVec3(mesh.center) then
				problem(`{label}: size and center need 3 numbers`)
			elseif mesh.size[1] <= 0 or mesh.size[2] <= 0 or mesh.size[3] <= 0 then
				problem(`{label}: size must be above 0`)
			end
			if mesh.seatHeight <= 0 then
				problem(`{label}: seatHeight must be above 0`)
			end
			if mesh.material and not contains(CreatureSpec.MATERIALS, mesh.material) then
				problem(`{label}: unknown material "{mesh.material}"`)
			end
			if mesh.tint and not isHex(mesh.tint) then
				problem(`{label}: tint "{mesh.tint}" is not a 6-digit hex colour`)
			end
			local tintTransparency = mesh.tintTransparency
			if tintTransparency and (tintTransparency < 0 or tintTransparency > 1) then
				problem(`{label}: tintTransparency must be 0 to 1`)
			end
			local seen: { [string]: boolean } = {}
			for _, point in mesh.points do
				if seen[point.name] then
					problem(`{label} point {point.name}: two points have this name`)
				end
				seen[point.name] = true
				if not kept[point.part] then
					problem(`{label} point {point.name}: {point.part} is not a bone part or a kept part`)
				end
				if not isVec3(point.position) then
					problem(`{label} point {point.name}: position needs 3 numbers`)
				end
			end
			-- Its props (D-090): each its own mesh on a kept part or the root, by
			-- a name no other part of the model has, hidden at rest exactly when
			-- the stand-in's part of that name is.
			local props: { [string]: boolean } = {}
			for _, prop in CreatureSpec.propsOf(mesh) do
				local where = `{label} prop {prop.name}`
				if props[prop.name] then
					problem(`{where}: two props have this name`)
				elseif kept[prop.name] or prop.name == CreatureSpec.MESH_BODY then
					problem(`{where}: another part of the model has this name`)
				end
				props[prop.name] = true
				if not isVec3(prop.size) or not isVec3(prop.center) then
					problem(`{where}: size and center need 3 numbers`)
				elseif prop.size[1] <= 0 or prop.size[2] <= 0 or prop.size[3] <= 0 then
					problem(`{where}: size must be above 0`)
				end
				if not kept[prop.part] then
					problem(`{where}: {prop.part} is not a bone part, a kept part or the root`)
				end
				if byName[prop.name] and (prop.hidden == true) ~= (hiddenParts[prop.name] == true) then
					problem(
						`{where}: hidden at rest on one model and not on the other (the stand-in's {prop.name})`
					)
				end
			end
			-- Its faces (D-094): each a name of its own, hidden at rest (the body
			-- wears its own texture then), like the stand-in's part of that name.
			for _, face in CreatureSpec.facesOf(mesh) do
				local where = `{label} face {face.name}`
				if props[face.name] or kept[face.name] or face.name == CreatureSpec.MESH_BODY then
					problem(`{where}: another part, prop or face of the model has this name`)
				end
				props[face.name] = true
				if byName[face.name] and not hiddenParts[face.name] then
					problem(`{where}: the stand-in's {face.name} must be hidden at rest`)
				end
			end
			-- Effects look for the same points, and cues for the same props and
			-- faces, whichever model walks in.
			if index == 1 then
				firstPoints = seen
				firstProps = props
			else
				for name in firstPoints do
					if not seen[name] then
						problem(`{label}: no point {name}, which the shown model has`)
					end
				end
				for name in firstProps do
					if not props[name] then
						problem(`{label}: no prop {name}, which the shown model has`)
					end
				end
			end
		end
		-- The models' points and props replace the sheet's: every gag and cue
		-- needs its point there too, and every prop a cue shows or hides (each
		-- fallback has every point and prop of the shown model).
		if gags then
			for _, gag in { gags.arrival, gags.served } do
				if gag == nil then
					continue
				end
				if not firstPoints[gag.point] then
					problem(`mesh: no point {gag.point} for a gag`)
				end
				for _, cue in CreatureSpec.cuesOf(gag) do
					local cuePoint = cue.point
					if cuePoint and not firstPoints[cuePoint] then
						problem(`mesh: no point {cuePoint} for a cue`)
					end
					local shown: { string } = cue.show or {}
					local hiddenNames: { string } = cue.hide or {}
					for _, list in { shown, hiddenNames } do
						for _, name in list do
							if not firstProps[name] then
								problem(`mesh: no prop {name} for a cue`)
							end
						end
					end
					-- Only a rigid piece can fall: a face is painted on.
					local drop = cue.drop
					if drop then
						local found = false
						for _, prop in CreatureSpec.propsOf(chain[1]) do
							found = found or prop.name == drop.prop
						end
						if not found then
							problem(`mesh: no prop {drop.prop} for a cue to drop`)
						end
					end
				end
			end
		end
	end
	return problems
end

-- A recoloured copy of a species (D-045: the Mythic Golden Pellicano is the
-- Pellicano in gold). `recolor` maps a colour of the base sheet (hex) to its
-- new colour, and optionally a new material; parts and labels in any other
-- colour keep theirs. `mesh` restyles the base's game-ready model (D-066)
-- and its fallbacks: the same meshes and bones, with its own texture,
-- material or tint; a variant without it shows its recoloured stand-in.
-- Same parts, joints, points, sizes, sounds and gags, so every rule the
-- base passes still holds. Nothing in `base` changes.
export type Recolor = { color: string, material: string? }
export type Variant = {
	id: string,
	displayName: string,
	rarity: string,
	recolor: { [string]: Recolor }, -- base colour, upper case, e.g. "F5F3EC"
	mesh: MeshLook?,
}

-- A copy of a model and its fallbacks in a variant's look: the Golden
-- Pellicano is gold whichever model walks in. A look's texture must fit every
-- model of the chain (the Pellicano's v01 and v02 share one layout).
local function restyle(mesh: MeshSpec, look: MeshLook, depth: number): MeshSpec
	local copy = table.clone(mesh)
	copy.textureId = look.textureId or mesh.textureId
	copy.material = look.material or mesh.material
	copy.tint = look.tint or mesh.tint
	copy.tintTransparency = look.tintTransparency or mesh.tintTransparency
	local fallback = mesh.fallback
	copy.fallback = if fallback and depth > 1 then restyle(fallback, look, depth - 1) else nil
	return copy
end

function CreatureSpec.variant(base: Species, variant: Variant): Species
	local parts: { PartSpec } = {}
	for _, part in base.parts do
		local copy = table.clone(part)
		local swap = variant.recolor[string.upper(part.color)]
		if swap then
			copy.color = swap.color
			copy.material = swap.material or part.material
		end
		table.insert(parts, copy)
	end
	local labels: { LabelSpec } = {}
	for _, label in base.labels do
		local copy = table.clone(label)
		local swap = variant.recolor[string.upper(label.color)]
		if swap then
			copy.color = swap.color
		end
		table.insert(labels, copy)
	end
	local species = table.clone(base)
	species.id = variant.id
	species.displayName = variant.displayName
	species.rarity = variant.rarity
	species.parts = parts
	species.labels = labels
	-- The base's game-ready model only with a look of the variant's own: with
	-- none, the mesh would show the base's colours under the variant's name,
	-- so the variant is its recoloured blocky stand-in instead (D-081).
	local look = variant.mesh
	local baseMesh = base.mesh
	if baseMesh and look then
		species.mesh = restyle(baseMesh, look, CreatureSpec.MAX_MESH_CHAIN)
	else
		species.mesh = nil
	end
	return species
end

return CreatureSpec
