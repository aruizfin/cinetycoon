--!strict
-- Config.GuestOutfits (D-062, docs/28-GUEST-OUTFITS.md): the free Roblox items
-- Common guests wear. Roblox itself can't be asked from a test, so this checks
-- the lists' shape: 20 to 30 items (the Vision's section 6), each once, each
-- with the colours a seated figure (D-055) is painted in, and keeps out what
-- the PR 64 Studio test found doesn't work in the game.
local fs = require("@lune/fs")
local TestKit = require("./TestKit")

type Item = {
	id: number,
	name: string?,
	color: { number }?,
	shoes: { number }?,
	back: { number }?,
	long: string?, -- "true" / "false" as written
	shorts: string?,
}

-- Config uses Roblox types (Color3), so read the lists from its text.
local function outfitsBlock(): string
	local source = fs.readFile("src/shared/Config.luau")
	local block = string.match(source, "local GuestOutfits: GuestOutfits = (%b{})")
	assert(block, "GuestOutfits not found in Config.luau")
	return block
end

local function rgb(entry: string, key: string): { number }?
	local r, g, b = string.match(entry, `{key} = rgb%((%d+), (%d+), (%d+)%)`)
	if r == nil then
		return nil
	end
	return { tonumber(r) :: number, tonumber(g) :: number, tonumber(b) :: number }
end

local function list(name: string): { Item }
	local block = string.match(outfitsBlock(), "\n\t" .. name .. " = (%b{})")
	assert(block, `GuestOutfits.{name} not found`)
	local items: { Item } = {}
	for entry in string.gmatch(string.sub(block, 2, -2), "%b{}") do
		table.insert(items, {
			id = tonumber(string.match(entry, "id = (%d+)")) :: number,
			name = string.match(entry, 'name = "(.-)"'),
			color = rgb(entry, "color"),
			shoes = rgb(entry, "shoes"),
			back = rgb(entry, "back"),
			long = string.match(entry, "long = (%a+)"),
			shorts = string.match(entry, "shorts = (%a+)"),
		})
	end
	return items
end

local function isColor(color: { number }?): boolean
	if color == nil or #color ~= 3 then
		return false
	end
	for _, channel in color do
		if channel < 0 or channel > 255 or channel % 1 ~= 0 then
			return false
		end
	end
	return true
end

local function isFlag(value: string?): boolean
	return value == "true" or value == "false"
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("Config.GuestOutfits: what Common guests wear", function()
		it("holds 20 to 30 items in all, a few of each kind", function()
			local total = 0
			for _, kind in { "shirts", "pants", "hair" } do
				local items = list(kind)
				expect(#items >= 4).toBe(true)
				total += #items
			end
			expect(total >= 20 and total <= 30).toBe(true)
		end)
		it("lists each item once, by its asset id and its Marketplace name", function()
			local seen: { [number]: boolean } = {}
			for _, kind in { "shirts", "pants", "hair" } do
				for _, item in list(kind) do
					expect(item.id > 0 and item.id % 1 == 0).toBe(true)
					expect(seen[item.id]).toBeNil()
					seen[item.id] = true
					expect(item.name ~= nil and #(item.name :: string) > 0).toBe(true)
				end
			end
		end)
		it("gives every shirt its main colour and its sleeves", function()
			for _, item in list("shirts") do
				expect(isColor(item.color)).toBe(true)
				expect(isFlag(item.long)).toBe(true)
			end
		end)
		it("gives every pair of pants its colour, its shoes and whether they are shorts", function()
			for _, item in list("pants") do
				expect(isColor(item.color)).toBe(true)
				expect(isColor(item.shoes)).toBe(true)
				expect(isFlag(item.shorts)).toBe(true)
			end
		end)
		it("gives every hairstyle its colour and length", function()
			for _, item in list("hair") do
				expect(isColor(item.color)).toBe(true)
				expect(isFlag(item.long)).toBe(true)
				expect(item.back == nil or isColor(item.back)).toBe(true)
			end
		end)
		it("lists no classic faces: they don't show on Roblox's default (dynamic) head", function()
			expect(string.find(outfitsBlock(), "faces%s*=")).toBeNil()
		end)
		it(
			"keeps out the hair the Studio test swapped: a missing texture, or over 2,000 triangles",
			function()
				local out = {
					[62234425] = "Brown Hair: its texture is gone from Roblox",
					[3814476174] = "Colorful Braids: 2,460 triangles",
					[1103003368] = "Orange Beanie with Black Hair: 2,220 triangles",
				}
				for _, item in list("hair") do
					expect(out[item.id]).toBeNil()
				end
			end
		)
		it("leaves most guests with hair", function()
			local share = tonumber(string.match(outfitsBlock(), "hairShare = ([%d%.]+)"))
			expect(share ~= nil and (share :: number) > 0.5 and (share :: number) <= 1).toBe(true)
		end)
		it("wears no logos (D-011: no brands on the crowd)", function()
			for _, kind in { "shirts", "pants", "hair" } do
				for _, item in list(kind) do
					local name = string.lower(item.name or "")
					expect(string.find(name, "roblox", 1, true)).toBeNil()
				end
			end
		end)
	end)
end
