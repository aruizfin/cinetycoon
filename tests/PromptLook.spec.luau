--!strict
-- What the key on a prompt says and its colour (Shared/Logic/PromptLook,
-- D-104).
local TestKit = require("./TestKit")
local IconAtlas = require("../src/shared/Logic/IconAtlas")
local PromptLook = require("../src/shared/Logic/PromptLook")

local function state(change: { [string]: any }): PromptLook.State
	local new: any = { action = "Do it", object = "", guests = 0, soldOut = false, food = nil, cash = 0 }
	for key, value in change do
		new[key] = value
	end
	return new
end

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("the ticket booth", function()
		it("is green while a guest can buy a ticket", function()
			local look = PromptLook.of("TicketCounter", state({ action = "Sell ticket", guests = 1 }))
			expect(look.words).toBe("Sell ticket")
			expect(look.icon).toBe("ticket")
			expect(look.style).toBe("go")
		end)
		it("is grey with nobody in line", function()
			expect(PromptLook.of("TicketCounter", state({ guests = 0 })).style).toBe("disabled")
		end)
		it("is grey when it is sold out, however long the line, and says what the server says", function()
			local look = PromptLook.of(
				"TicketCounter",
				state({ action = "Clean seats first", guests = 9, soldOut = true })
			)
			expect(look.style).toBe("disabled")
			expect(look.words).toBe("Clean seats first")
		end)
	end)

	describe("the snack bar", function()
		it("is green with a picture of what it would serve", function()
			local look =
				PromptLook.of("SnackCounter", state({ action = "Serve hot dog + soda", food = "hotdog" }))
			expect(look.words).toBe("Serve hot dog + soda")
			expect(look.icon).toBe("hotdog")
			expect(look.style).toBe("go")
		end)
		it("is grey with a bucket of popcorn while nobody has ordered", function()
			local look = PromptLook.of("SnackCounter", state({ action = "Serve snacks", guests = 4 }))
			expect(look.icon).toBe("popcorn")
			expect(look.style).toBe("disabled")
		end)
	end)

	describe("a land sign", function()
		it("says its price, and is green when you have it", function()
			local look =
				PromptLook.of("LandForSale", state({ action = "Buy land", object = "$1,250", cash = 1250 }))
			expect(look.words).toBe("Buy land $1,250")
			expect(look.style).toBe("go")
			expect(look.saved).toBe(0)
		end)
		it("is grey, and green as far as your cash goes, when you don't", function()
			local look = PromptLook.of("LandForSale", state({ object = "$1,250", cash = 500 }))
			expect(look.style).toBe("disabled")
			expect(look.saved).toBe(0.4)
		end)
		it("is a plain buy when it says no price", function()
			local look = PromptLook.of("LandForSale", state({ object = "", cash = 0 }))
			expect(look.style).toBe("go")
			expect(look.saved).toBe(0)
		end)
	end)

	describe("anything else", function()
		it("is a cream key: a dirty seat earns nothing", function()
			local look = PromptLook.of("Trash", state({ action = "Clean" }))
			expect(look.icon).toBe("broom")
			expect(look.style).toBe("plain")
		end)
		it("needs no picture", function()
			local look = PromptLook.of("SomethingNew", state({ action = "Open" }))
			expect(look.words).toBe("Open")
			expect(look.icon).toBeNil()
			expect(look.style).toBe("plain")
		end)
	end)

	describe("price", function()
		it("reads the number", function()
			expect(PromptLook.price("$750")).toBe(750)
			expect(PromptLook.price("$1,234,500")).toBe(1234500)
			expect(PromptLook.price("Snack Bar")).toBeNil()
		end)
	end)

	it("shows only pictures the game has", function()
		for _, tag in { "TicketCounter", "SnackCounter", "LandForSale", "Trash" } do
			local icon = PromptLook.of(tag, state({})).icon
			expect(icon ~= nil and IconAtlas.CELLS[icon] ~= nil).toBe(true)
		end
	end)
end
