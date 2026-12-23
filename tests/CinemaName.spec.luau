--!strict
local TestKit = require("./TestKit")
local CinemaName = require("../src/shared/Logic/CinemaName")

return function(t: TestKit.Kit)
	local describe, it, expect = t.describe, t.it, t.expect

	local function clean(raw: unknown): string?
		return (CinemaName.clean(raw))
	end

	local function problem(raw: unknown): string?
		local _, why = CinemaName.clean(raw)
		return why
	end

	describe("clean (D-058)", function()
		it("takes plain names as they are", function()
			expect(clean("Popcorn Palace")).toBe("Popcorn Palace")
			expect(clean("Andres's Cinema")).toBe("Andres's Cinema")
			expect(clean("Movies & More!")).toBe("Movies & More!")
			expect(clean("Cine-Max: Part 2")).toBe("Cine-Max: Part 2")
			expect(clean("Why Not?")).toBe("Why Not?")
			expect(clean("Big. Bold, Loud.")).toBe("Big. Bold, Loud.")
			expect(clean("Cinema 2077")).toBe("Cinema 2077")
		end)

		it("takes accented Latin letters and Spanish marks", function()
			expect(clean("Cine Peña")).toBe("Cine Peña")
			expect(clean("¡Cinéma Été!")).toBe("¡Cinéma Été!")
			expect(clean("¿Qué Película?")).toBe("¿Qué Película?")
			expect(clean("Kino Über Straße")).toBe("Kino Über Straße")
			expect(clean("Pipoca Ação")).toBe("Pipoca Ação")
			expect(clean("Łódź Kino")).toBe("Łódź Kino") -- Latin Extended-A
		end)

		it("tidies spaces: none at the ends, one between words", function()
			expect(clean("  Popcorn    Palace  ")).toBe("Popcorn Palace")
			expect(clean("Popcorn\tPalace")).toBe("Popcorn Palace")
			expect(clean("Popcorn\u{A0}Palace")).toBe("Popcorn Palace") -- no-break space
			expect(clean("\u{3000}Kino\u{2003}Max ")).toBe("Kino Max")
		end)

		it("straightens a phone's curly apostrophe and dashes", function()
			expect(clean("Andres\u{2019}s Cinema")).toBe("Andres's Cinema")
			expect(clean("\u{2018}Reel\u{2019} Deal")).toBe("'Reel' Deal")
			expect(clean("Cine\u{2014}Max")).toBe("Cine-Max")
			expect(clean("Cine\u{2013}Max")).toBe("Cine-Max")
		end)

		it("drops invisible characters, so they can't split a word for the filter", function()
			expect(clean("Pop\u{200B}corn")).toBe("Popcorn")
			expect(clean("\u{FEFF}Kino\u{200D}")).toBe("Kino")
		end)

		it("counts characters, not bytes: 3 to 24", function()
			expect(clean("Abc")).toBe("Abc")
			expect(problem("Ab")).toBe("short")
			expect(problem("A b")).toBeNil() -- the space counts
			expect(problem(string.rep("a", 24))).toBeNil()
			expect(problem(string.rep("a", 25))).toBe("long")
			expect(problem(string.rep("ñ", 24))).toBeNil() -- 48 bytes
			expect(problem(string.rep("ñ", 25))).toBe("long")
			expect(problem("  Ab  ")).toBe("short") -- tidied first
			expect(problem(string.rep(" ", 30) .. "Abc")).toBeNil()
		end)

		it("refuses empty and non-text names", function()
			expect(problem("")).toBe("empty")
			expect(problem("    ")).toBe("empty")
			expect(problem("\u{200B}")).toBe("empty")
			expect(problem(nil)).toBe("empty")
			expect(problem(42)).toBe("empty")
			expect(problem({ "Popcorn Palace" })).toBe("empty")
		end)

		it("refuses characters outside its alphabet", function()
			for _, bad in
				{
					"Cinema #1", -- # is the filter's mark
					"<b>Kino</b>", -- rich text
					"Pop@rn",
					"a/b/c",
					"Cine_Max",
					'Say "Hi"',
					"100% Fun",
					"Kino $$$",
					"Kino 🍿",
					"Кино", -- Cyrillic: not in the sign's alphabet yet
					"映画館",
					"Kino\nMax",
					"Kino\0Max",
					"x × y",
				}
			do
				expect(problem(bad)).toBe("chars")
			end
		end)

		it("refuses text that is not UTF-8, and anything over 256 bytes before reading it", function()
			expect(problem("Kino \255 Max")).toBe("chars")
			expect(problem(string.rep("a", 257))).toBe("long")
			expect(problem(string.rep(" ", 300))).toBe("long")
		end)

		it("needs a letter", function()
			expect(problem("123")).toBe("letters")
			expect(problem("!?!")).toBe("letters")
			expect(problem("1 2 3")).toBe("letters")
			expect(problem("A123")).toBeNil()
		end)

		it("takes 4 digits at most: no phone numbers or codes on a sign", function()
			expect(problem("Kino 1234")).toBeNil()
			expect(problem("Kino 12345")).toBe("digits")
			expect(problem("1 Kino 2 Kino 3 Kino 45")).toBe("digits")
			expect(problem("Call 555 0199")).toBe("digits")
		end)

		it("cleans what it already cleaned to the same name", function()
			for _, raw in { "  Popcorn   Palace ", "Andres\u{2019}s  Cinema", "¡Cine  Peña!" } do
				local once = clean(raw)
				assert(once, raw)
				expect(clean(once)).toBe(once)
			end
		end)
	end)

	describe("judge: Roblox's filter", function()
		it("takes a name the filter left as it was", function()
			expect(CinemaName.judge("Popcorn Palace", "Popcorn Palace")).toBeNil()
		end)
		it("refuses a name the filter changed at all, rather than show its # marks", function()
			expect(CinemaName.judge("Popcorn Palace", "Popcorn ######")).toBe("filtered")
			expect(CinemaName.judge("Kino", "####")).toBe("filtered")
		end)
		it("calls no answer, or an empty one, a filter that failed: try again", function()
			expect(CinemaName.judge("Kino", nil)).toBe("busy")
			expect(CinemaName.judge("Kino", "")).toBe("busy")
		end)
	end)

	describe("waiting between renames", function()
		it("lets a cinema not renamed this session be named at once", function()
			expect(CinemaName.waitLeft(nil, 100)).toBe(0)
		end)
		it("counts down whole seconds from a minute", function()
			expect(CinemaName.RENAME_SECONDS).toBe(60)
			expect(CinemaName.waitLeft(100, 100)).toBe(60)
			expect(CinemaName.waitLeft(100, 100.5)).toBe(60)
			expect(CinemaName.waitLeft(100, 145)).toBe(15)
			expect(CinemaName.waitLeft(100, 159.2)).toBe(1)
			expect(CinemaName.waitLeft(100, 160)).toBe(0)
			expect(CinemaName.waitLeft(100, 500)).toBe(0)
		end)
	end)

	describe("the card's helpers", function()
		it("names a cinema after its owner until they pick a name", function()
			expect(CinemaName.default("Andres")).toBe("Andres's Cinema")
		end)
		it("cuts typing at 24 characters, never inside a letter", function()
			expect(CinemaName.clamp("Popcorn Palace")).toBe("Popcorn Palace")
			expect(CinemaName.clamp(string.rep("a", 30))).toBe(string.rep("a", 24))
			local cut = CinemaName.clamp(string.rep("é", 30))
			expect(CinemaName.length(cut)).toBe(24)
			expect(utf8.len(cut)).toBe(24)
			expect(CinemaName.clamp("")).toBe("")
		end)
		it("has a short message for every problem, and the seconds to wait", function()
			for _, why in
				{
					"empty",
					"short",
					"long",
					"chars",
					"letters",
					"digits",
					"filtered",
					"busy",
					"wait",
					"slow",
				}
			do
				expect(CinemaName.isProblem(why)).toBe(true)
				local text = CinemaName.message(why :: CinemaName.Problem)
				assert(#text > 0 and #text <= 52, `{why}: "{text}"`)
			end
			expect(CinemaName.message("wait", 42)).toBe("You can rename it again in 42 s.")
			expect(CinemaName.message("wait", 0.2)).toBe("You can rename it again in 1 s.")
			expect(CinemaName.isProblem("nope")).toBe(false)
			expect(CinemaName.isProblem(5)).toBe(false)
			expect(CinemaName.isProblem(nil)).toBe(false)
		end)
		it("says on the card that everyone sees the name", function()
			expect(CinemaName.HINT).toBe("Everyone sees this name on your sign.")
		end)
		it("starts the card's box with the cinema's own name, never the default", function()
			expect(CinemaName.startText("Popcorn Palace", true, "Sam")).toBe("Popcorn Palace")
			-- No name of its own yet: an empty box (the placeholder asks).
			expect(CinemaName.startText("Sam's Cinema", false, "Sam")).toBe("")
			-- A long display name makes a default past 24 characters (the PR 59
			-- Studio test opened the card on it cut off, with a red error).
			expect(CinemaName.startText("Popcornlover_2014xyz's Cinema", false, "Popcornlover_2014xyz")).toBe(
				""
			)
			-- A saved name the sign doesn't show yet (the filter checks it again
			-- on joining) or no longer does: the sign shows the default.
			expect(CinemaName.startText("Sam's Cinema", true, "Sam")).toBe("")
			-- Anything the rules wouldn't take as it is.
			expect(CinemaName.startText("A name far too long for any sign", true, "Sam")).toBe("")
			expect(CinemaName.startText("  Moon Light", true, "Sam")).toBe("")
		end)
	end)
end
