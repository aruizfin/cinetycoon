--!strict
local fs = require("@lune/fs")
local TestKit = require("./TestKit")
local StaffTalk = require("../src/shared/Logic/StaffTalk")
local StaffTeam = require("../src/shared/Logic/StaffTeam")

local STOPS = { "trash", "noSeats", "full" } -- Showtimes.SoldOut

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("line", function()
		it("asks for the job before they are hired", function()
			expect(StaffTalk.line("Cashier", 0, 0, false)).toEqual({
				text = "Hire me! I sell tickets.",
				mood = "calm",
			})
			expect(StaffTalk.line("SnackWorker", 1, 0, false)).toEqual({
				text = "Hire me! I serve snacks.",
				mood = "calm",
			})
			expect(StaffTalk.line("Cleaner", 2, 0, false)).toEqual({
				text = "Hire me! I clean seats.",
				mood = "calm",
			})
		end)
		it("points at the work when a lot waits and nobody does it", function()
			expect(StaffTalk.line("Cashier", 7, 0, false)).toEqual({
				text = "7 in line! Hire me!",
				mood = "busy",
			})
			expect(StaffTalk.line("Cleaner", StaffTalk.CROWD, 0, false)).toEqual({
				text = "3 dirty seats! Hire me!",
				mood = "busy",
			})
		end)
		it("is happy with nothing to do", function()
			expect(StaffTalk.line("Cashier", 0, 15, false)).toEqual({
				text = "No line. All good!",
				mood = "good",
			})
			expect(StaffTalk.line("SnackWorker", 0, 10, false)).toEqual({
				text = "No orders. All good!",
				mood = "good",
			})
			expect(StaffTalk.line("Cleaner", 0, 12, true)).toEqual({ text = "All clean!", mood = "good" })
		end)
		it("says what waits while they keep up", function()
			expect(StaffTalk.line("Cashier", 3, 15, false)).toEqual({ text = "3 in line", mood = "calm" })
			expect(StaffTalk.line("SnackWorker", 1, 10, false)).toEqual({
				text = "1 snack order",
				mood = "calm",
			})
			expect(StaffTalk.line("SnackWorker", 2, 10, false)).toEqual({
				text = "2 snack orders",
				mood = "calm",
			})
			expect(StaffTalk.line("Cleaner", 1, 12, false)).toEqual({ text = "1 dirty seat", mood = "calm" })
		end)
		it("asks for training when they can't keep up, unless they know it all", function()
			expect(StaffTalk.line("Cashier", 7, 15, false)).toEqual({
				text = "7 in line! Train me!",
				mood = "busy",
			})
			expect(StaffTalk.line("Cashier", 60, 80, true)).toEqual({ text = "60 in line!", mood = "busy" })
		end)
		it("counts whole things, never less than none", function()
			expect(StaffTalk.line("Cashier", -2, 15, false)).toEqual({
				text = "No line. All good!",
				mood = "good",
			})
			expect(StaffTalk.line("Cashier", 2.7, 15, false)).toEqual({ text = "2 in line", mood = "calm" })
		end)
		it("knows every job, and nothing else", function()
			for _, member in StaffTeam.MEMBERS do
				expect(StaffTalk.line(member.role, 3, 10, false) ~= nil).toBe(true)
				expect(StaffTalk.PATIENCE[member.role] ~= nil).toBe(true)
				expect(StaffTalk.COUNTS[member.role] ~= nil).toBe(true)
			end
			expect(StaffTalk.line("TicketBooth", 3, 10, false)).toBeNil()
		end)
		it("says the same in fewer words where there is less room", function()
			expect(StaffTalk.line("SnackWorker", 12, 10, false, true)).toEqual({
				text = "12 orders! Train me!",
				mood = "busy",
			})
			expect(StaffTalk.line("Cleaner", 24, 12, false, true)).toEqual({
				text = "24 dirty! Train me!",
				mood = "busy",
			})
			expect(StaffTalk.line("Cashier", 0, 0, false, true)).toEqual({ text = "Hire me!", mood = "calm" })
			expect(StaffTalk.line("Cleaner", 1, 12, false, true)).toEqual({
				text = "1 dirty",
				mood = "calm",
			})
			for _, member in StaffTeam.MEMBERS do
				for _, count in { 0, 1, 2, 24, 96 } do
					for _, rate in { 0, 1, 1000 } do
						local line = StaffTalk.line(member.role, count, rate, false, true)
						expect(line ~= nil and #line.text <= 21).toBe(true)
					end
				end
			end
		end)
		it("fits a card: 26 letters at most", function()
			for _, member in StaffTeam.MEMBERS do
				for _, count in { 0, 1, 2, 24, 96 } do
					for _, rate in { 0, 1, 1000 } do
						for _, maxed in { false, true } do
							local line = StaffTalk.line(member.role, count, rate, maxed)
							expect(line ~= nil and #line.text <= 26).toBe(true)
						end
					end
				end
			end
			expect(#StaffTalk.HIRED <= 26).toBe(true)
			expect(#StaffTalk.TRAINED <= 26).toBe(true)
		end)
		it("says what stops the cashier: training would help nobody", function()
			expect(StaffTalk.line("Cashier", 12, 15, false, false, "trash")).toEqual({
				text = "Dirty seats! I can't sell.",
				mood = "busy",
			})
			expect(StaffTalk.line("Cashier", 12, 15, false, false, "noSeats")).toEqual({
				text = "No seats! I can't sell.",
				mood = "busy",
			})
			expect(StaffTalk.line("Cashier", 12, 15, false, false, "full")).toEqual({
				text = "Full house! Sold out!",
				mood = "good",
			})
			for _, why in STOPS do
				for _, short in { false, true } do
					local line = StaffTalk.line("Cashier", 12, 15, false, short, why)
					expect(line ~= nil and #line.text <= (if short then 21 else 26)).toBe(true)
				end
			end
		end)
		it("with nobody in line a stop doesn't matter", function()
			expect(StaffTalk.line("Cashier", 0, 15, false, false, "trash")).toEqual({
				text = "No line. All good!",
				mood = "good",
			})
		end)
		it("doesn't ask for the job because of a line that nobody could serve", function()
			expect(StaffTalk.line("Cashier", 12, 0, false, false, "trash")).toEqual({
				text = "Hire me! I sell tickets.",
				mood = "calm",
			})
			expect(StaffTalk.line("Cleaner", 12, 0, false, false, "trash")).toEqual({
				text = "12 dirty seats! Hire me!",
				mood = "busy",
			})
		end)
	end)

	describe("reason", function()
		local function booth(why: any, line: any): string?
			local attributes: { [string]: any } = { SoldOut = why, GuestsWaiting = line }
			return StaffTalk.reason(function(name)
				return attributes[name]
			end)
		end
		it("is why the booth can't sell to the guests in line", function()
			for _, why in STOPS do
				expect(booth(why, 4)).toBe(why)
			end
		end)
		it("is nothing while it can sell, or nobody waits", function()
			expect(booth("", 4)).toBeNil()
			expect(booth("trash", 0)).toBeNil()
		end)
		it("is nothing before the server has said, or for a word it doesn't know", function()
			expect(booth(nil, nil)).toBeNil()
			expect(booth("trash", nil)).toBeNil()
			expect(booth("rain", 4)).toBeNil()
		end)
	end)

	describe("stop", function()
		it("lasts a few seconds more, so the words don't flicker", function()
			-- One seat is cleaned (at 10), sold, and the booth waits again (at 12).
			local stop = StaffTalk.stop(nil, "trash", 9)
			stop = StaffTalk.stop(stop, nil, 10)
			expect(stop ~= nil and stop.why).toBe("trash")
			stop = StaffTalk.stop(stop, "trash", 12)
			stop = StaffTalk.stop(stop, nil, 12 + StaffTalk.STOP_SECONDS - 0.1)
			expect(stop ~= nil and stop.why).toBe("trash")
			expect(StaffTalk.stop(stop, nil, 12 + StaffTalk.STOP_SECONDS)).toBeNil()
		end)
		it("changes at once to another reason", function()
			local stop = StaffTalk.stop({ why = "trash", at = 1 }, "full", 2)
			expect(stop ~= nil and stop.why).toBe("full")
		end)
		it("is nothing while nothing ever stopped it", function()
			expect(StaffTalk.stop(nil, nil, 5)).toBeNil()
		end)
	end)

	describe("mood", function()
		it("is worried when they can't keep up or can't work", function()
			expect(StaffTalk.mood("Cashier", 7, 15)).toBe("busy")
			expect(StaffTalk.mood("Cashier", 1, 15, "trash")).toBe("busy")
			expect(StaffTalk.mood("Cleaner", 16, 12)).toBe("busy")
		end)
		it("is fine otherwise", function()
			expect(StaffTalk.mood("Cashier", 0, 15)).toBe("good")
			expect(StaffTalk.mood("Cashier", 0, 15, "trash")).toBe("good")
			expect(StaffTalk.mood("Cashier", 12, 15, "full")).toBe("good")
			expect(StaffTalk.mood("Cashier", 3, 15)).toBe("calm")
		end)
	end)

	describe("behind", function()
		it("is about time: the same line is fine for a faster cashier", function()
			expect(StaffTalk.behind("Cashier", 7, 15)).toBe(true) -- 28 s of selling
			expect(StaffTalk.behind("Cashier", 7, 20)).toBe(false) -- 21 s
			expect(StaffTalk.behind("SnackWorker", 4, 10)).toBe(false) -- 24 s
			expect(StaffTalk.behind("SnackWorker", 5, 10)).toBe(true) -- 30 s
		end)
		it("gives a cleaner one whole show", function()
			-- (Config uses Roblox types, so the show's length is read from its text.)
			local show = string.match(fs.readFile("src/shared/Config.luau"), "\n\tSHOW_CYCLE_SECONDS = (%d+)")
			expect(StaffTalk.PATIENCE.Cleaner).toBe(tonumber(show))
			expect(StaffTalk.behind("Cleaner", 15, 12)).toBe(false) -- 75 s: done as the next film ends
			expect(StaffTalk.behind("Cleaner", 16, 12)).toBe(true)
		end)
		it("is never said of someone who isn't hired", function()
			expect(StaffTalk.behind("Cashier", 50, 0)).toBe(false)
			expect(StaffTalk.behind("TicketBooth", 50, 1)).toBe(false)
		end)
		it("is never said of a cashier who is stopped: faster wouldn't help", function()
			for _, why in STOPS do
				expect(StaffTalk.behind("Cashier", 50, 15, why)).toBe(false)
				expect(StaffTalk.behind("SnackWorker", 50, 10, why)).toBe(true) -- the snack bar goes on
			end
		end)
		it("comes sooner for the cleaner while guests stand in line for the dirty seats", function()
			-- A starter's room after a film, a level 1 cleaner: a minute's work.
			expect(StaffTalk.behind("Cleaner", 10, 10)).toBe(false)
			expect(StaffTalk.behind("Cleaner", 10, 10, "trash")).toBe(true)
			expect(StaffTalk.line("Cleaner", 10, 10, false, true, "trash")).toEqual({
				text = "10 dirty! Train me!",
				mood = "busy",
			})
			expect(StaffTalk.behind("Cleaner", 10, 26, "trash")).toBe(false) -- 23 s
			expect(StaffTalk.behind("Cleaner", 10, 10, "full")).toBe(false) -- every seat has its guest
		end)
	end)

	describe("hello", function()
		it("says who they are and how to open their card", function()
			expect(StaffTalk.hello("Penny", true)).toBe("Hi, I'm Penny! Tap me!")
			expect(StaffTalk.hello("Penny", false)).toBe("Hi, I'm Penny! Click me!")
		end)
		it("says tap with a finger and click with a mouse everywhere", function()
			expect(StaffTalk.hired("Penny", "Cashier", true)).toBe(
				"Penny is your new Cashier! Tap Penny to train."
			)
			expect(StaffTalk.hired("Penny", "Cashier", false)).toBe(
				"Penny is your new Cashier! Click Penny to train."
			)
			expect(StaffTalk.team(1, 3, true)).toBe(
				"Tap your staff in the cinema to see their card · 1 of 3 hired"
			)
			expect(StaffTalk.team(3, 3, false)).toBe(
				"Click your staff in the cinema to see their card · 3 of 3 hired"
			)
		end)
	end)
end
