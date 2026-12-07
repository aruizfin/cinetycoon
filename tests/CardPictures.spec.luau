--!strict
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local TestKit = require("./TestKit")
local BuildCatalog = require("../src/shared/BuildCatalog")
local CardPictures = require("../src/shared/Logic/CardPictures")

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("card pictures", function()
		it("give every catalog item a picture", function()
			for _, item in BuildCatalog.items do
				if CardPictures.CELLS[item.id] == nil then
					error(`{item.id} has no card picture (run tools/catalog-render)`)
				end
			end
		end)

		it("are only for catalog items", function()
			for id in CardPictures.CELLS do
				if BuildCatalog.byId[id] == nil then
					error(`{id} has a card picture but is not in the catalog`)
				end
			end
		end)

		it("sit inside a 4 x 4 page, on one of the pages", function()
			for id, cell in CardPictures.CELLS do
				local inside = cell.page >= 1
					and cell.page <= #CardPictures.PAGES
					and cell.col >= 0
					and cell.col < CardPictures.GRID
					and cell.row >= 0
					and cell.row < CardPictures.GRID
				if not inside then
					error(`{id} is outside the pages`)
				end
			end
		end)

		it("never share a cell", function()
			local taken: { [string]: string } = {}
			for id, cell in CardPictures.CELLS do
				local key = `{cell.page}:{cell.col}:{cell.row}`
				if taken[key] then
					error(`{id} and {taken[key]} share {key}`)
				end
				taken[key] = id
			end
		end)

		it("match the art's index (art/cards/atlas/index.json)", function()
			local index =
				serde.decode("json", fs.readFile("art/cards/atlas/index.json")) :: { [string]: { number } }
			local count = 0
			for id, spot in index do
				count += 1
				local cell = CardPictures.CELLS[id]
				if cell == nil then
					error(`{id} is in the art but not in CardPictures`)
				end
				expect(cell.page).toBe(spot[1])
				expect(cell.col).toBe(spot[2])
				expect(cell.row).toBe(spot[3])
			end
			local cells = 0
			for _ in CardPictures.CELLS do
				cells += 1
			end
			expect(count).toBe(cells)
		end)

		it("have a page in the art for every page id", function()
			for page = 1, #CardPictures.PAGES do
				local path = `art/cards/atlas/cinetycoon-cards-{page}.png`
				if not fs.isFile(path) then
					error(`{path} is missing`)
				end
			end
			expect(fs.isFile(`art/cards/atlas/cinetycoon-cards-{#CardPictures.PAGES + 1}.png`)).toBe(false)
		end)

		it("hold an asset id or nothing for each page", function()
			for page, id in CardPictures.PAGES do
				local ok = id == "" or string.match(id, "^rbxassetid://%d+$") ~= nil
				if not ok then
					error(`page {page} has a bad id: {id}`)
				end
			end
		end)

		it("are found by item id once their page is up, and not before", function()
			for id, cell in CardPictures.CELLS do
				local page, x, y = CardPictures.find(id)
				if CardPictures.PAGES[cell.page] == "" then
					expect(page).toBe(nil)
				else
					expect(page).toBe(CardPictures.PAGES[cell.page])
					expect(x).toBe(cell.col * CardPictures.CELL)
					expect(y).toBe(cell.row * CardPictures.CELL)
				end
			end
			expect((CardPictures.find("no_such_item"))).toBe(nil)
		end)
	end)
end
