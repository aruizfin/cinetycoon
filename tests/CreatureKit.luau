--!strict
-- What the specs of the creatures that are no stars share (D-094: Tarsio,
-- Opossum and Volpe; D-096: Scoiattolo). `sheet` checks a species sheet
-- against what its spec says it should be and against what every guest's body
-- has to do: stand on the floor, sit on a cushion, bend where its parts
-- meet, match its game-ready model. The rest is geometry: where a point or a part is once
-- the creature is posed, as the rig's Motor6Ds put it.
local TestKit = require("./TestKit")
local CreatureSpec = require("../src/shared/Logic/CreatureSpec")
local CreaturePose = require("../src/shared/Logic/CreaturePose")
local Pellicano = require("../src/shared/Creatures/CiakCiakPellicano")

export type Species = CreatureSpec.Species
export type Vec3 = { number }

-- What a creature should be.
export type Want = {
	id: string,
	displayName: string,
	rarity: string,
	tall: { number }, -- between these many studs, standing
	wide: number, -- at most this many
	version: string, -- its game-ready model's
	bones: { [string]: { any } }, -- bone -> { its parent, its pivot }, from the model's skeleton
	points: { [string]: string }, -- point -> the part it rides on
	props: { string }?, -- its model's rigid pieces, in the sheet's order
	faces: { string }?, -- its model's other textures
}

local ROOT = CreatureSpec.ROOT

local CreatureKit = {}

function CreatureKit.near(a: number, b: number, tolerance: number): boolean
	return math.abs(a - b) <= tolerance
end
local near = CreatureKit.near

-- A deep copy, so a test can break a sheet without touching the real one.
local function copy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value :: any do
		result[key] = copy(item)
	end
	return result :: any
end
CreatureKit.copy = copy

-- The sheet with other asset ids: all put in (stand-in numbers, its faces
-- from 201), or all 0, as for a model that waits for its upload.
function CreatureKit.withIds(species: Species, ready: boolean): Species
	local changed = copy(species)
	local mesh = changed.mesh
	assert(mesh, "no mesh")
	mesh.meshId = if ready then 101 else 0
	mesh.textureId = if ready then 102 else 0
	for index, prop in CreatureSpec.propsOf(mesh) do
		prop.meshId = if ready then 102 + index else 0
	end
	for index, face in CreatureSpec.facesOf(mesh) do
		face.textureId = if ready then 200 + index else 0
	end
	return changed
end

-- Turns v like CFrame.Angles(rx, ry, rz) (radians): Rx * Ry * Rz.
function CreatureKit.rotate(v: Vec3, rx: number, ry: number, rz: number): Vec3
	local x, y, z = v[1], v[2], v[3]
	x, y = x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz)
	x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
	y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
	return { x, y, z }
end
local rotate = CreatureKit.rotate

function CreatureKit.distance(a: Vec3, b: Vec3): number
	return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2)
end

-- Where a point of the rest pose is once `bone` and the bones above it are
-- posed: pivot + offset + turn * (point - pivot), bone by bone up to the
-- root. `bone` nil: a part on the root, which no pose moves.
function CreatureKit.posed(species: Species, pose: CreaturePose.Pose, bone: string?, point: Vec3): Vec3
	local at = point
	local current = bone or ROOT
	while current ~= ROOT do
		local joint = CreatureSpec.findJoint(species, current)
		assert(joint, current)
		local pivot, turn = joint.pivot, pose[current]
		local from =
			rotate({ at[1] - pivot[1], at[2] - pivot[2], at[3] - pivot[3] }, turn.pitch, turn.yaw, turn.roll)
		at = { pivot[1] + turn.x + from[1], pivot[2] + turn.y + from[2], pivot[3] + turn.z + from[3] }
		current = joint.parent
	end
	return at
end
local posed = CreatureKit.posed

-- A spot of a part in the rest pose, from its middle in its own axes.
local function spotOn(part: CreatureSpec.PartSpec, offset: Vec3): Vec3
	local turn = part.rotation or { 0, 0, 0 }
	local from = rotate(offset, math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3]))
	return { part.position[1] + from[1], part.position[2] + from[2], part.position[3] + from[3] }
end
CreatureKit.spotOn = spotOn

-- A part's eight corners, turned as its sheet says, in the rest pose or
-- posed. Box corners, so a little outside a rounded part.
function CreatureKit.corners(species: Species, name: string, pose: CreaturePose.Pose?): { Vec3 }
	local part = CreatureSpec.findPart(species, name)
	assert(part, `no part {name}`)
	local bone = CreatureSpec.boneOf(species, name)
	local corners: { Vec3 } = {}
	for _, sx in { -0.5, 0.5 } do
		for _, sy in { -0.5, 0.5 } do
			for _, sz in { -0.5, 0.5 } do
				local corner = spotOn(part, { part.size[1] * sx, part.size[2] * sy, part.size[3] * sz })
				table.insert(corners, if pose then posed(species, pose, bone, corner) else corner)
			end
		end
	end
	return corners
end

-- The box around some of a sheet's parts (all that show at rest if `names`
-- is nil): its low and high corner.
function CreatureKit.boxOf(species: Species, names: { string }?, pose: CreaturePose.Pose?): (Vec3, Vec3)
	local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	local hidden = CreatureSpec.hiddenParts(species)
	for _, part in species.parts do
		if if names then table.find(names, part.name) == nil else hidden[part.name] then
			continue
		end
		for _, corner in CreatureKit.corners(species, part.name, pose) do
			for axis = 1, 3 do
				low[axis] = math.min(low[axis], corner[axis])
				high[axis] = math.max(high[axis], corner[axis])
			end
		end
	end
	return low, high
end
local boxOf = CreatureKit.boxOf

-- True if `point` is inside `part` (its box, turned), at most `margin` studs outside it.
function CreatureKit.isInside(point: Vec3, part: CreatureSpec.PartSpec, margin: number): boolean
	local x, y, z = point[1] - part.position[1], point[2] - part.position[2], point[3] - part.position[3]
	local rotation = part.rotation
	if rotation then
		-- Undo Rx * Ry * Rz: Rz' * Ry' * Rx', applied right to left.
		local rx, ry, rz = -math.rad(rotation[1]), -math.rad(rotation[2]), -math.rad(rotation[3])
		y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
		x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
		x, y = x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz)
	end
	return math.abs(x) <= part.size[1] / 2 + margin
		and math.abs(y) <= part.size[2] / 2 + margin
		and math.abs(z) <= part.size[3] / 2 + margin
end
local isInside = CreatureKit.isInside

-- Where one of the stand-in's points is, in the rest pose.
function CreatureKit.point(species: Species, name: string): Vec3
	for _, point in species.points do
		if point.name == name then
			local part = CreatureSpec.findPart(species, point.part)
			return if part
				then spotOn(part, point.offset)
				else {
					point.offset[1],
					CreatureSpec.rootCentreY(species) + point.offset[2],
					point.offset[3],
				}
		end
	end
	error(`no point {name}`)
end

-- The pose of an action `time` seconds in, on top of its base pose standing
-- still (the same moment of it for every test).
function CreatureKit.acting(species: Species, action: CreaturePose.Action, time: number): CreaturePose.Pose
	local body = CreatureSpec.body(species)
	local base = CreaturePose.base(CreaturePose.newPose(), "Idle", time, 0, body)
	return CreaturePose.overlay(CreaturePose.newPose(), base, action, time)
end

-- The lowest corner of everything seen at rest, posed.
function CreatureKit.lowest(species: Species, pose: CreaturePose.Pose): number
	local low = boxOf(species, nil, pose)
	return low[2]
end

-- The biggest snack a hand can hold (GuestNpcs builds them): half as wide as
-- a tray of nachos, as tall as a soda with its straw.
local SNACK_HALF, SNACK_TALL = 0.475, 1.525

-- The parts of a posed stand-in that a snack standing on the point `palm`
-- would go through, by more than `depth` studs, in sheet order. The hand
-- itself is left out. Looks at a grid of spots in each part.
function CreatureKit.inSnack(
	species: Species,
	pose: CreaturePose.Pose,
	palm: string,
	depth: number
): { string }
	local hand = ""
	for _, point in species.points do
		if point.name == palm then
			hand = point.part
		end
	end
	local at = posed(species, pose, CreatureSpec.boneOf(species, hand), CreatureKit.point(species, palm))
	local hidden = CreatureSpec.hiddenParts(species)
	local names: { string } = {}
	for _, part in species.parts do
		if hidden[part.name] or part.name == hand then
			continue
		end
		local bone = CreatureSpec.boneOf(species, part.name)
		local deepest = 0
		for i = -2, 2 do
			for j = -2, 2 do
				for k = -2, 2 do
					local spot =
						spotOn(part, { part.size[1] * i / 4, part.size[2] * j / 4, part.size[3] * k / 4 })
					local x, y, z = table.unpack(posed(species, pose, bone, spot))
					local inside = math.min(
						SNACK_HALF - math.abs(x - at[1]),
						SNACK_HALF - math.abs(z - at[3]),
						y - at[2],
						at[2] + SNACK_TALL - y
					)
					deepest = math.max(deepest, inside)
				end
			end
		end
		if deepest > depth then
			table.insert(names, part.name)
		end
	end
	return names
end

-- The parts of a stand-in sitting in `pose` that go into the backrest of the
-- plain cinema seat (BuildItems: 2.6 wide, from 0.7 under the cushion's top
-- to 1.5 over it, 1.2 to 1.7 behind the guest) by more than `depth` studs.
function CreatureKit.inBackrest(species: Species, pose: CreaturePose.Pose, depth: number): { string }
	local cushion = CreatureSpec.rootCentreY(species) - species.seatHeight
	local hidden = CreatureSpec.hiddenParts(species)
	local names: { string } = {}
	for _, part in species.parts do
		if hidden[part.name] then
			continue
		end
		local bone = CreatureSpec.boneOf(species, part.name)
		local deepest = 0
		for i = -2, 2 do
			for j = -4, 4 do
				for k = -4, 4 do
					local spot =
						spotOn(part, { part.size[1] * i / 4, part.size[2] * j / 8, part.size[3] * k / 8 })
					local x, y, z = table.unpack(posed(species, pose, bone, spot))
					local inside =
						math.min(1.3 - math.abs(x), y - (cushion - 0.7), cushion + 1.5 - y, z - 1.2, 1.7 - z)
					deepest = math.max(deepest, inside)
				end
			end
		end
		if deepest > depth then
			table.insert(names, part.name)
		end
	end
	return names
end

-- The poses a guest holds a snack in: standing, walking and sitting, at a
-- few moments of each.
function CreatureKit.carrying(species: Species, snacks: number): { CreaturePose.Pose }
	local body = CreatureSpec.body(species)
	local poses: { CreaturePose.Pose } = {}
	for _, state in { "Idle", "Walk", "Sit" } :: { CreaturePose.State } do
		for _, time in { 0.15, 1.3, 3.5 } do
			table.insert(poses, CreaturePose.base(CreaturePose.newPose(), state, time, 1, body, snacks))
		end
	end
	return poses
end

-- Every curve of an action starts and ends at 0, stays between `low` and
-- `high`, and never jumps more than `jump` in a hundredth of a second.
function CreatureKit.checkCurve(
	seconds: number,
	curve: (number) -> number,
	low: number,
	high: number,
	jump: number
)
	local last = curve(0)
	local steps = math.floor(seconds * 100 + 0.5)
	for step = 0, steps + 5 do
		local value = curve(step / 100)
		if not (value >= low and value <= high) then
			error(`{value} at {step / 100} s`)
		end
		if math.abs(value - last) > jump then
			error(`jumps from {last} to {value} at {step / 100} s`)
		end
		last = value
	end
	if curve(0) ~= 0 or curve(seconds) ~= 0 or curve(-0.1) ~= 0 then
		error("not 0 outside its action")
	end
end

-- The checks every sheet gets, in a describe of their own.
function CreatureKit.sheet(t: TestKit.Kit, species: Species, want: Want)
	local describe, it, expect = t.describe, t.it, t.expect
	local mesh = species.mesh
	assert(mesh, `{want.id} has no mesh`)

	describe(`{want.displayName}'s sheet`, function()
		it("passes every rule, with its asset ids in or (all 0) before an upload", function()
			for _, sheet in
				{ species, CreatureKit.withIds(species, false), CreatureKit.withIds(species, true) }
			do
				local problems = CreatureSpec.validate(sheet)
				if #problems > 0 then
					error(table.concat(problems, "\n"))
				end
			end
		end)

		it(`is of the {want.rarity} tier, with its own id and name`, function()
			expect(species.id).toBe(want.id)
			expect(species.displayName).toBe(want.displayName)
			expect(species.rarity).toBe(want.rarity)
		end)

		it("stands on the floor, smaller than a star, and fits a seat and a doorway", function()
			local low, high = CreatureSpec.height(species)
			expect(near(low, 0, 0.01)).toBe(true)
			expect(high - low >= want.tall[1] and high - low <= want.tall[2]).toBe(true)
			local left, right = boxOf(species)
			expect(right[1] - left[1] <= want.wide).toBe(true)
		end)

		it("keeps the part count phone-friendly", function()
			expect(#species.parts <= 80).toBe(true)
		end)

		it("sits on the cushion, stand-in and model alike", function()
			local hips = CreatureSpec.findPart(species, "Hips")
			assert(hips, "no Hips")
			local bottom = hips.position[2] - hips.size[2] / 2 - species.sitDrop
			local cushion = CreatureSpec.rootCentreY(species) - species.seatHeight
			expect(near(bottom, cushion, 0.05)).toBe(true)
			expect(near(mesh.seatHeight, species.seatHeight, 0.05)).toBe(true)
		end)

		it("puts every hinge where its two parts meet", function()
			for _, joint in species.joints do
				local child = CreatureSpec.findPart(species, joint.bone)
				assert(child, joint.bone)
				local touchesParent = joint.parent == ROOT
				if not touchesParent then
					local parent = CreatureSpec.findPart(species, joint.parent)
					assert(parent, joint.parent)
					touchesParent = isInside(joint.pivot, parent, 0.35)
				end
				if not (isInside(joint.pivot, child, 0.35) and touchesParent) then
					error(`{joint.bone} hinge is not where it meets {joint.parent}`)
				end
			end
		end)

		it(`keeps exactly the bones of its game-ready model {want.version}`, function()
			-- The mesh's skin is bound to these pivots.
			local count = 0
			for bone, wanted in want.bones do
				local joint = CreatureSpec.findJoint(species, bone)
				assert(joint, `no {bone} joint`)
				expect(joint.parent).toBe(wanted[1])
				expect(joint.pivot).toEqual(wanted[2])
				count += 1
			end
			expect(#species.joints).toBe(count)
			expect(#CreatureSpec.meshBones(species)).toBe(count + 1) -- the Root on top
		end)

		it("has the effect points its gags and its snacks use, on the right parts", function()
			local count = 0
			for _, point in species.points do
				expect(point.part).toBe(want.points[point.name])
				count += 1
			end
			for name in want.points do
				expect(type(CreatureKit.point(species, name))).toBe("table")
				count -= 1
			end
			expect(count).toBe(0)
		end)

		it("puts the stand-in's points where the model has them", function()
			-- A little off at most: in front of a boxy part the model hasn't got.
			expect(#mesh.points).toBe(#species.points)
			for _, point in mesh.points do
				local at = CreatureKit.point(species, point.name)
				if CreatureKit.distance(at, point.position) > 0.15 then
					error(`{point.name}: {table.concat(at, ", ")} on the stand-in`)
				end
			end
		end)
	end)

	describe(`{want.displayName}'s poses`, function()
		local body = CreatureSpec.body(species)
		local gags = CreatureSpec.gagsOf(species)

		it("keeps everything on or above the floor, standing, walking, sitting and in its gags", function()
			-- Box corners, which stick out a little where the model is round.
			for _, state in { "Idle", "Walk", "Sit" } :: { CreaturePose.State } do
				for step = 0, 24 do -- a whole waddle and a bit
					local pose =
						CreaturePose.base(CreaturePose.newPose(), state, step / 30, 1, body, step % 3)
					if CreatureKit.lowest(species, pose) < -0.01 then
						error(`{state}: {CreatureKit.lowest(species, pose)} at {step / 30} s`)
					end
				end
			end
			for _, gag in { gags.arrival, gags.served } do
				local action = gag.action :: CreaturePose.Action
				for step = 0, math.floor(CreaturePose.actionSeconds(action) * 30) do
					local pose = CreatureKit.acting(species, action, step / 30)
					if CreatureKit.lowest(species, pose) < -0.15 then
						error(`{action}: {CreatureKit.lowest(species, pose)} at {step / 30} s`)
					end
				end
			end
		end)

		it("starts and ends each gag in the pose it was in, and never changes that pose", function()
			for _, gag in { gags.arrival, gags.served } do
				local action = gag.action :: CreaturePose.Action
				local seconds = CreaturePose.actionSeconds(action)
				for _, time in { 0, seconds * 0.3, seconds * 0.6, seconds } do
					local base = CreaturePose.base(CreaturePose.newPose(), "Walk", 0.7, 1, body)
					local before = copy(base)
					local pose = CreaturePose.overlay(CreaturePose.newPose(), base, action, time)
					expect(base).toEqual(before)
					for name, joint in pose do
						for field, value in joint :: any do
							if value ~= value or math.abs(value) > 20 then
								error(`{action}: {name}.{field} is {value} at {time} s`)
							end
							if time == 0 or time == seconds then
								expect(near(value, (before[name] :: any)[field], 1e-6)).toBe(true)
							end
						end
					end
				end
			end
		end)

		it("moves only bones it has: the rig skips the others", function()
			for _, gag in { gags.arrival, gags.served } do
				local still = CreatureKit.acting(species, gag.action :: CreaturePose.Action, -1)
				local hit = CreaturePose.hitTime(gag.action)
				local pose = CreatureKit.acting(species, gag.action :: CreaturePose.Action, hit)
				for name, joint in pose do
					if CreatureSpec.findJoint(species, name) == nil then
						for field, value in joint :: any do
							expect(value).toBe((still[name] :: any)[field])
						end
					end
				end
			end
		end)
	end)

	describe(`{want.displayName}'s game-ready model`, function()
		it("stands on the floor, about as big as its stand-in, with every bone in its box", function()
			expect(mesh.version).toBe(want.version)
			expect(near(mesh.center[2] - mesh.size[2] / 2, 0, 0.02)).toBe(true)
			local low, high = boxOf(species)
			for axis = 1, 3 do
				local wantLow = mesh.center[axis] - mesh.size[axis] / 2
				local wantHigh = mesh.center[axis] + mesh.size[axis] / 2
				if math.abs(low[axis] - wantLow) > 0.45 or math.abs(high[axis] - wantHigh) > 0.45 then
					error(`axis {axis}: stand-in {low[axis]} to {high[axis]}, model {wantLow} to {wantHigh}`)
				end
			end
			for _, bone in CreatureSpec.meshBones(species) do
				for axis = 1, 3 do
					expect(math.abs(bone.position[axis] - mesh.center[axis]) <= mesh.size[axis] / 2 + 0.02).toBe(
						true
					)
				end
			end
		end)

		it("turns its bones like the Pellicano's import, from the same exporter", function()
			local other = (Pellicano :: Species).mesh
			assert(other, "the Pellicano has no mesh")
			expect(mesh.boneTurn).toBe(other.boneTurn)
		end)

		it("shows its stand-in until every id is in, then itself", function()
			local waiting, ready = CreatureKit.withIds(species, false), CreatureKit.withIds(species, true)
			expect(CreatureSpec.shownMesh(waiting)).toBeNil()
			expect(CreatureSpec.shownMesh(ready)).toBe(ready.mesh)
			expect(#CreatureSpec.textureIds({ waiting })).toBe(0) -- nothing to fetch
			local textures = { 102 }
			for index in want.faces or {} do
				table.insert(textures, 200 + index)
			end
			expect(CreatureSpec.textureIds({ ready })).toEqual(textures)
		end)

		it("is refused half uploaded", function()
			local half = CreatureKit.withIds(species, true)
			local halfMesh = half.mesh
			assert(halfMesh)
			halfMesh.textureId = 0
			local problems = table.concat(CreatureSpec.validate(half), "\n")
			expect(string.find(problems, "must be asset ids (or all 0", 1, true) ~= nil).toBe(true)
		end)

		it("has the props and faces its gags show", function()
			local props: { string } = {}
			for _, prop in CreatureSpec.propsOf(mesh) do
				table.insert(props, prop.name)
			end
			expect(props).toEqual(want.props or {})
			local faces: { string } = {}
			for _, face in CreatureSpec.facesOf(mesh) do
				table.insert(faces, face.name)
			end
			expect(faces).toEqual(want.faces or {})
		end)
	end)
end

return CreatureKit
