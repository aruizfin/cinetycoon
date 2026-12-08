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

		-- A box past its cell's edge would show a piece of the next picture.
		it("keep each picture's box inside its cell", function()
			for id, cell in CardPictures.CELLS do
				local inside = cell.x >= 0
					and cell.y >= 0
					and cell.w > 0
					and cell.h > 0
					and cell.x + cell.w <= CardPictures.CELL
					and cell.y + cell.h <= CardPictures.CELL
				if not inside then
					error(`{id}'s box {cell.x},{cell.y} {cell.w}x{cell.h} is not inside its cell`)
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
				-- The picture's box, which post.py works out from the page.
				expect(cell.x).toBe(spot[4])
				expect(cell.y).toBe(spot[5])
				expect(cell.w).toBe(spot[6])
				expect(cell.h).toBe(spot[7])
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

		-- art/cards/atlas/uploaded.json records each upload: the page's id and
		-- the SHA-256 of the file it came from. A page drawn again after its
		-- upload (new items in its free cells, a model changed) no longer
		-- matches, so its id must go back to "" until it is uploaded again:
		-- an old id would show the old picture, or nothing, in those cells.
		it("keep an id only for the very page that was uploaded", function()
			local uploaded = serde.decode("json", fs.readFile("art/cards/atlas/uploaded.json")) :: {
				[string]: { id: string, sha256: string },
			}
			for page, id in CardPictures.PAGES do
				local record = uploaded[tostring(page)]
				if id ~= "" then
					if record == nil or record.id ~= id then
						error(`page {page}'s id {id} is not in art/cards/atlas/uploaded.json`)
					end
					local file = fs.readFile(`art/cards/atlas/cinetycoon-cards-{page}.png`)
					if serde.hash("sha256", file) ~= record.sha256 then
						error(`page {page} changed since its upload: upload it again, or set its id to ""`)
					end
				end
			end
			for page in uploaded do
				local number = tonumber(page)
				if number == nil or CardPictures.PAGES[number] == nil then
					error(`art/cards/atlas/uploaded.json has page {page}, which CardPictures does not`)
				end
			end
		end)

		it("are found by item id once their page is up, and not before", function()
			for id, cell in CardPictures.CELLS do
				local page, x, y, w, h = CardPictures.find(id)
				if CardPictures.PAGES[cell.page] == "" then
					expect(page).toBe(nil)
				else
					-- The picture's box on its page, not the whole cell.
					expect(page).toBe(CardPictures.PAGES[cell.page])
					expect(x).toBe(cell.col * CardPictures.CELL + cell.x)
					expect(y).toBe(cell.row * CardPictures.CELL + cell.y)
					expect(w).toBe(cell.w)
					expect(h).toBe(cell.h)
				end
			end
			expect((CardPictures.find("no_such_item"))).toBe(nil)
		end)
	end)
end
