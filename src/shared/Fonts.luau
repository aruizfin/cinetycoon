--!strict
-- Fonts: the game's lettering (D-104, docs/14-UI-STYLE.md), in one place for
-- the HUD (Ui/Theme.Fonts is this) and for words out in the world: the
-- signs of a cinema and of the town, the boards on the land, the names over
-- heads. A film keeps its own lettering (FilmReels).
--
-- Words are written as people write them ("Buy land"). Capitals only for
-- the letters of a real sign ("SNACKS", "SOLD OUT", the sign over a menu),
-- as on a real cinema.

local NUNITO = "rbxasset://fonts/families/Nunito.json"

return table.freeze({
	-- Buttons, names, numbers, headings: Nunito at its heaviest.
	title = Font.new(NUNITO, Enum.FontWeight.Heavy),
	-- What people read (hints, notes, details): Nunito, a little lighter.
	body = Font.new(NUNITO, Enum.FontWeight.ExtraBold),
	-- The letters on a sign: Oswald, narrow like the ones on a marquee.
	sign = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
})
