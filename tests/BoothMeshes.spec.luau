--!strict
local TestKit = require("./TestKit")
local BoothMeshes = require("../src/shared/BoothMeshes")
local BuildCatalog = require("../src/shared/BuildCatalog")
local BuildGrid = require("../src/shared/Logic/BuildGrid")

local CELL = 2 -- studs

-- The pieces the code looks for by name: how each is dressed
-- (Shared/BoothModels), the machines that come later (Systems/SnackBar), the
-- drawer that slides (Client/BoothFx).
local PIECES = {
	ticket_booth = { "Body", "BulbsA", "BulbsB", "Drawer", "Face", "Props" },
	snack_bar = {
		"Body",
		"BulbsA",
		"BulbsB",
		"Face",
		"Glass",
		"Glow",
		"HotDog",
		"Nachos",
		"Props",
		"Soda",
		"Wings",
	},
	marquee_front = { "Body", "BulbsA", "BulbsB", "Face", "Glow", "Trim" },
}

-- How far a piece may reach past its item's place: the edge of a counter's
-- top and a string of bulbs, never as far as the middle of the next cell.
local REACH = 0.8

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("BoothMeshes", function()
		it("dresses both booths, all their styles and the Grand Entrance", function()
			local dressed = 0
			for _, def in BuildCatalog.items do
				local kind = BuildGrid.kindOf(BuildCatalog.byId, def.id)
				local wear = BoothMeshes.items[def.id]
				if PIECES[kind] then
					assert(wear, `{def.id} has no meshes`)
					expect(wear.sheet).toBe(kind)
					dressed += 1
				else
					expect(wear).toBeNil()
				end
			end
			local listed = 0
			for _ in BoothMeshes.items do
				listed += 1
			end
			expect(dressed).toBe(listed)
		end)

		it("has exactly the pieces the game knows by name", function()
			for sheetId, sheet in BoothMeshes.sheets do
				local names = {}
				for name in sheet.pieces do
					table.insert(names, name)
				end
				table.sort(names)
				expect(names).toEqual((PIECES :: any)[sheetId])
			end
		end)

		it("keeps every piece over its item's own place, and off the ground below it", function()
			for sheetId, sheet in BoothMeshes.sheets do
				local def = BuildCatalog.byId[sheetId]
				local halfWidth = def.width * CELL / 2 + REACH
				local halfDepth = def.depth * CELL / 2 + REACH
				for name, piece in sheet.pieces do
					local what = `{sheetId} {name}`
					local x, y, z = piece.at[1], piece.at[2], piece.at[3]
					local wide, high, deep = piece.size[1], piece.size[2], piece.size[3]
					assert(math.abs(x) + wide / 2 <= halfWidth, `{what} reaches too far to the side`)
					assert(y - high / 2 >= -0.05, `{what} goes into the floor`)
					assert(z + deep / 2 <= halfDepth, `{what} reaches too far back`)
					if sheetId ~= "marquee_front" then -- its canopy hangs over the pavement
						assert(z - deep / 2 >= -halfDepth, `{what} reaches too far forward`)
						assert(y + high / 2 <= def.height + 0.05, `{what} is higher than its item says`)
					end
				end
			end
		end)

		-- After an upload the ids go in by hand: this finds a forgotten one, or
		-- one pasted twice.
		it("has every id of an item or none, each used once", function()
			local used: { [number]: string } = {}
			for sheetId, sheet in BoothMeshes.sheets do
				local with, without = 0, 0
				for name, piece in sheet.pieces do
					if piece.mesh == 0 then
						without += 1
						continue
					end
					with += 1
					local what = `{sheetId} {name}`
					assert(used[piece.mesh] == nil, `{what} has the mesh of {used[piece.mesh]}`)
					used[piece.mesh] = what
				end
				assert(with == 0 or without == 0, `{sheetId}: {without} of its meshes have no id`)
				expect(BoothMeshes.uploaded(sheetId)).toBe(without == 0)
				for itemId, wear in BoothMeshes.items do
					if wear.sheet == sheetId then
						assert(
							(wear.picture ~= 0) == (with > 0),
							`{itemId}: its picture has no id, or its meshes`
						)
					end
				end
			end
		end)

		it("calls a sheet it doesn't know not uploaded", function()
			expect(BoothMeshes.uploaded("popcorn_palace")).toBe(false)
		end)
	end)
end
