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
--             |          +- LeftArm, RightArm
--             +- LeftLeg, RightLeg
--             +- Tail (optional)
--
-- Shades (D-081) is Muah Muah Stellina's heart sunglasses: they slide down
-- her nose when she peeks over them and winks.

export type Vec3 = { number } -- { x, y, z }

export type PartSpec = {
	name: string,
	size: Vec3,
	position: Vec3, -- centre, rest pose, model space
	rotation: Vec3?, -- degrees around X, Y, Z (CFrame.Angles order)
	color: string, -- hex, e.g. "F5F3EC"
	material: string?, -- a key of CreatureSpec.MATERIALS; default SmoothPlastic
	shape: string?, -- "Block" (default), "Ball", "Cylinder" or "Wedge"
	attachTo: string?, -- decoration: welded to this part. Bones leave it nil.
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
-- the blocky parts are built as before.

-- A point on the mesh (an Attachment, like PointSpec): an effect point, or
-- a hand's "Palm", for a hand that carries like a waiter: a guest's snack
-- stands on it (GuestNpcs), where it would hang in front of another hand.
export type MeshPoint = {
	name: string,
	part: string, -- the bone part or hand it rides on, so it follows that bone
	position: Vec3, -- model space, rest pose
}

-- How a variant looks on the same mesh (the Golden Pellicano: gold).
export type MeshLook = {
	textureId: number?, -- another texture with the same layout; nil keeps the base's
	material: string?, -- a key of MATERIALS; nil = SmoothPlastic
	tint: string?, -- hex: washes the whole creature in this colour (its Highlight's fill)
	tintTransparency: number?, -- 0 = a solid tint, 1 = none
}

export type MeshSpec = {
	version: string?, -- which model, e.g. "v02": in warnings and the built model's MeshVersion attribute
	meshId: number, -- asset id of the skinned mesh
	textureId: number, -- asset id of its texture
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

export type Species = {
	id: string, -- also the Model's name, e.g. "CiakCiakPellicano"
	displayName: string,
	rarity: string, -- "Rare", "Epic", "Legendary" or "Mythic"
	rootSize: Vec3,
	hipHeight: number, -- floor to the bottom of HumanoidRootPart
	seatHeight: number, -- seat cushion to the root's centre when seated (GuestNpcs SIT_HEIGHT)
	sitDrop: number, -- how far the body lowers, relative to the root, when seated
	parts: { PartSpec },
	joints: { JointSpec },
	labels: { LabelSpec },
	points: { PointSpec },
	sounds: Sounds,
	gags: Gags?, -- its arrival and served moments; nil = CreatureSpec.DEFAULT_GAGS
	mesh: MeshSpec?, -- the game-ready model, if it has one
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
	Tail = "Hips",
} :: { [string]: string })

CreatureSpec.OPTIONAL_BONES =
	table.freeze({ Mouth = true, Shades = true, Tail = true } :: { [string]: boolean })

-- Parts other code looks for by name: nametags and effects on "Head", the
-- popcorn bucket in "RightHand" (GuestNpcs, D-018).
CreatureSpec.REQUIRED_PARTS = table.freeze({ "Head", "RightHand" })

-- The game-ready model's top bone, on the floor under the model's origin.
CreatureSpec.ROOT_BONE = "Root"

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
CreatureSpec.ACTIONS = table.freeze({ "Snap", "Honk", "Kiss", "StarPose" })
-- The bursts a gag can make (CreatureController draws them).
CreatureSpec.EFFECTS = table.freeze({ "chalk", "hearts" })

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

-- Lowest and highest point of the whole creature, standing.
function CreatureSpec.height(species: Species): (number, number)
	local low, high = math.huge, -math.huge
	for _, part in species.parts do
		local bottom, top = CreatureSpec.verticalExtent(part)
		low = math.min(low, bottom)
		high = math.max(high, top)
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

-- The bone a part moves with: itself for a bone, else the end of its attachTo chain.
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
		legLength = pivot[2] - lowest,
		toeReach = pivot[3] - front, -- forward is -Z
		heelReach = back - pivot[3],
		soleHalfWidth = side,
		hipSpread = math.abs(pivot[1] - hips.pivot[1]),
		hipDepth = hips.pivot[2] - pivot[2],
		hipForward = pivot[3] - hips.pivot[3],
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

-- The texture asset ids of the game-ready models among these sheets, once
-- each, smallest first. Clients fetch them when they join (CreatureController),
-- so the first star of a session isn't drawn untextured while its texture
-- downloads. Only the model each sheet shows: a fallback's texture is fetched
-- when a fallback first walks in (rare: only when Roblox can't load the model).
function CreatureSpec.textureIds(sheets: { Species }): { number }
	local ids: { number } = {}
	for _, species in sheets do
		local mesh = species.mesh
		if mesh and table.find(ids, mesh.textureId) == nil then
			table.insert(ids, mesh.textureId)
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
	local mesh = species.mesh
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

	-- Every part must hang off the root: through bones, or attached to a part that does.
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
				if byName[spec.attachTo] == nil then
					problem(`{spec.name}: attachTo {spec.attachTo} is not a part`)
					break
				end
				current = spec.attachTo
			end
		end
	end

	for _, name in CreatureSpec.REQUIRED_PARTS do
		if byName[name] == nil then
			problem(`{name}: required part is missing`)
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
		if byName[point.part] == nil then
			problem(`point {point.name}: part {point.part} does not exist`)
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
		end
	end

	local chain = CreatureSpec.meshChain(species)
	if #chain > 0 then
		local function isAssetId(value: number): boolean
			return value > 0 and value == math.floor(value)
		end
		local last = chain[#chain]
		if last.fallback then
			problem(`mesh: more than {CreatureSpec.MAX_MESH_CHAIN} models in its fallbacks (a loop?)`)
		end
		local meshIds: { [number]: boolean } = {}
		local firstPoints: { [string]: boolean } = {}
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
			-- its arm, a shown part from a hand).
			local kept: { [string]: boolean } = {}
			for _, part in CreatureSpec.meshParts(species, mesh) do
				kept[part.name] = true
			end
			for name in kept do
				local attachTo = byName[name].attachTo
				if attachTo and not kept[attachTo] then
					problem(`{label}: {name} is kept but hangs from {attachTo}, which is not`)
				end
			end
			if not isAssetId(mesh.meshId) or not isAssetId(mesh.textureId) then
				problem(`{label}: meshId and textureId must be asset ids`)
			elseif meshIds[mesh.meshId] then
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
			-- Effects look for the same points whichever model walks in.
			if index == 1 then
				firstPoints = seen
			else
				for name in firstPoints do
					if not seen[name] then
						problem(`{label}: no point {name}, which the shown model has`)
					end
				end
			end
		end
		-- The models' points replace the sheet's: every gag needs its point there
		-- too (each fallback has every point of the shown model).
		if gags then
			for _, gag in { gags.arrival, gags.served } do
				if gag and not firstPoints[gag.point] then
					problem(`mesh: no point {gag.point} for a gag`)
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
