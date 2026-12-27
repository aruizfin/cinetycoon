--!strict
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local IconAtlas = require("../src/shared/Logic/IconAtlas")

-- Config uses Roblox types (Color3), so read the upgrade ids from its text.
local function upgradeIds(): { string }
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, "\nlocal Upgrades: [^\n]*= (%b{})")
	assert(block, "Config's Upgrades table not found")
	local ids: { string } = {}
	for id in string.gmatch(block, '\n\t\tid = "(%w+)",') do
		table.insert(ids, id)
	end
	return ids
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("cells", function()
		it("are inside a 4 x 4 page, on one of the pages", function()
			for name, cell in IconAtlas.CELLS do
				local inside = cell.page >= 1
					and cell.page <= #IconAtlas.PAGES
					and cell.col >= 0
					and cell.col < IconAtlas.GRID
					and cell.row >= 0
					and cell.row < IconAtlas.GRID
				if not inside then
					error(`{name} is outside the atlas`)
				end
			end
		end)

		it("never share a spot", function()
			local taken: { [string]: string } = {}
			for name, cell in IconAtlas.CELLS do
				local key = `{cell.page}:{cell.col}:{cell.row}`
				if taken[key] then
					error(`{name} and {taken[key]} share {key}`)
				end
				taken[key] = name
			end
		end)

		it("match the art's index (art/icons/atlas/index.json)", function()
			local index =
				serde.decode("json", fs.readFile("art/icons/atlas/index.json")) :: { [string]: { number } }
			local count = 0
			for name, spot in index do
				count += 1
				local cell = IconAtlas.CELLS[name]
				if cell == nil then
					error(`{name} is in the art but not in IconAtlas`)
				end
				expect(cell.page).toBe(spot[1])
				expect(cell.col).toBe(spot[2])
				expect(cell.row).toBe(spot[3])
			end
			for name in IconAtlas.CELLS do
				if index[name] == nil then
					error(`{name} is in IconAtlas but not in the art`)
				end
			end
			expect(count).toBe(89)
		end)
	end)

	describe("find", function()
		it("gives the cell's top left corner in px", function()
			local _, x, y = IconAtlas.find("giant_popcorn") -- page 4, column 2, row 1
			expect(x).toBe(512)
			expect(y).toBe(256)
		end)

		it("gives the page's image id, or nil for a name with no icon", function()
			local page = IconAtlas.find("giant_popcorn")
			expect(page).toBe(IconAtlas.PAGES[4])
			expect(IconAtlas.find("no_such_icon")).toBeNil()
		end)

		it("gives the flat icon a rendered one replaced while its page is not up", function()
			for name, cell in IconAtlas.CELLS do
				local page, x, y = IconAtlas.find(name)
				if IconAtlas.PAGES[cell.page] ~= "" then
					expect(page).toBe(IconAtlas.PAGES[cell.page])
					expect(x).toBe(cell.col * IconAtlas.CELL)
					expect(y).toBe(cell.row * IconAtlas.CELL)
				end
			end
			if IconAtlas.PAGES[8] == "" then
				local page, x, y = IconAtlas.find("turnRight") -- was page 1, column 3, row 3
				expect(page).toBe(IconAtlas.PAGES[1])
				expect(x).toBe(768)
				expect(y).toBe(768)
			end
		end)

		it("has an emoji for every icon with no picture yet (Theme.Emoji)", function()
			-- Without one the key would show the icon's name: "copy Copy".
			local source = fs.readFile("src/client/Ui/Theme.luau")
			local block = string.match(source, "\nTheme%.Emoji = table%.freeze(%b())")
			assert(block, "Theme.Emoji not found")
			local emoji: { [string]: boolean } = {}
			for name in string.gmatch(block, '\n\t([%w_]+) = "') do
				emoji[name] = true
			end
			for name in IconAtlas.CELLS do
				local page = IconAtlas.find(name)
				if (page == nil or page == "") and not emoji[name] then
					error(`{name} has no picture and no emoji`)
				end
			end
		end)

		it("still knows the names older code uses", function()
			local page, x, y = IconAtlas.find("hammer")
			local new, newX, newY = IconAtlas.find("build")
			expect(page).toBe(new)
			expect(x).toBe(newX)
			expect(y).toBe(newY)
		end)

		it("uses image ids or nothing yet", function()
			for index, id in IconAtlas.PAGES do
				local ok = id == "" or string.match(id, "^rbxassetid://%d+$") ~= nil
				if not ok then
					error(`page {index} has a bad id: {id}`)
				end
			end
		end)
	end)

	describe("what the UI shows", function()
		it("has its own icon for every catalog item", function()
			for _, def in BuildCatalog.items do
				local name = IconAtlas.forItem(def.id)
				if name == IconAtlas.FALLBACK then
					error(`{def.id} has no icon`)
				end
				expect(IconAtlas.CELLS[name] ~= nil).toBe(true)
			end
		end)

		it("falls back to the box for an item it doesn't know", function()
			expect(IconAtlas.forItem("time_machine")).toBe("box")
			expect(IconAtlas.CELLS[IconAtlas.FALLBACK] ~= nil).toBe(true)
		end)

		it("has an icon for every build mode tab, Paint included", function()
			local tabs = table.clone(BuildCatalog.categories)
			table.insert(tabs, "Paint")
			for _, category in tabs do
				local name = IconAtlas.TABS[category]
				if name == nil or IconAtlas.CELLS[name] == nil then
					error(`tab {category} has no icon`)
				end
			end
		end)

		it("has an icon for every snack on the menu", function()
			for id, name in IconAtlas.SNACKS do
				if IconAtlas.CELLS[name] == nil then
					error(`snack {id} has no icon`)
				end
			end
		end)

		it("has an icon for every upgrade in Config", function()
			local ids = upgradeIds()
			-- 5 today; the snack menu (PR #23) adds Soda, HotDog, Nachos, Wings.
			expect(#ids >= 5).toBe(true)
			for _, id in ids do
				local name = IconAtlas.UPGRADES[id]
				if name == nil or IconAtlas.CELLS[name] == nil then
					error(`upgrade {id} has no icon`)
				end
			end
		end)

		it("has an icon for every rail button, Staff included (D-041)", function()
			for _, name in { "build", "upgrades", "staff", "shop" } do
				if IconAtlas.CELLS[name] == nil then
					error(`rail icon {name} is missing`)
				end
			end
		end)
	end)
end
