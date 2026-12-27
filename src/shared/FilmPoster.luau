--!strict
-- FilmPoster: a film's poster on a part: its title in the film's own
-- lettering and colours, and its line under it (Shared/FilmReels; D-102,
-- docs/40-BOOTHS-AND-FIRST-CINEMA.md). [MVP]
--
-- The walls with a poster (BuildItems) and the two cases of the Grand
-- Entrance (BoothModels) are made with it. A wall's poster shows one film,
-- by the number of its placed item, so a row of them shows a row of films;
-- the client changes the Grand Entrance's as the cinema's films change
-- (Controllers/BoothController).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FilmReels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FilmReels"))

local FilmPoster = {}

type Film = FilmReels.Film

local PAPER = "Paper" -- the frame that carries the poster
local FILM = "Film" -- on it: the title of the film it shows, "" for none
local NUMBERED = "Numbered" -- on it: shows the film of its placed item's number
local STUDIO = "PELLICANO PICTURES PRESENTS" -- the films' made-up studio, as on their title cards (Ui/FilmPlayer)

local WHITE = Color3.new(1, 1, 1)
local BUTTER = Color3.fromRGB(255, 222, 124)
local TOP, BOTTOM = Color3.fromRGB(196, 32, 52), Color3.fromRGB(56, 28, 70) -- the paper without a film

-- A film's colours and lettering come as text: read them safely.
local function colorOf(hex: string?, fallback: Color3): Color3
	local ok, color = pcall(Color3.fromHex, hex or "")
	return if ok then color else fallback
end

local function fontOf(name: string): Enum.Font
	local ok, font = pcall(function(): any
		return (Enum.Font :: any)[name]
	end)
	return if ok and typeof(font) == "EnumItem" then font :: Enum.Font else Enum.Font.LuckiestGuy
end

local function line(paper: Frame, name: string, color: Color3, width: number, y: number, height: number)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(width, height)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = color
	label.Text = ""
	label.Parent = paper
end

local function setLine(paper: Frame, name: string, text: string): TextLabel?
	local label = paper:FindFirstChild(name)
	if label == nil or not label:IsA("TextLabel") then
		return nil
	end
	if label.Text ~= text then
		label.Text = text
	end
	return label
end

-- Puts an empty poster in `gui`, its words `width` of the paper wide.
-- `numbered`: a wall's, that takes the film of its number (FilmPoster.number).
function FilmPoster.add(gui: SurfaceGui, width: number, numbered: boolean?): Frame
	local paper = Instance.new("Frame")
	paper.Name = PAPER
	paper.Size = UDim2.fromScale(1, 1)
	paper.BackgroundColor3 = WHITE
	paper.BorderSizePixel = 0
	paper:SetAttribute(NUMBERED, numbered)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(TOP, BOTTOM)
	gradient.Parent = paper
	line(paper, "When", BUTTER, width, 0.05, 0.1)
	line(paper, "Title", WHITE, width, 0.2, 0.5)
	line(paper, "Tagline", WHITE, width, 0.76, 0.17)
	paper.Parent = gui
	return paper
end

-- Puts `film` on a poster, or no film. `heading`: the small line on top.
function FilmPoster.show(paper: Frame, heading: string, film: Film?)
	setLine(paper, "When", heading)
	local title = if film then film.title else ""
	if paper:GetAttribute(FILM) == title then
		return -- it is on already
	end
	paper:SetAttribute(FILM, title)
	setLine(paper, "Tagline", if film then film.tagline else "")
	local name = setLine(paper, "Title", if film then string.upper(film.title) else "A NEW FILM")
	local gradient = paper:FindFirstChildOfClass("UIGradient")
	if name == nil or gradient == nil then
		return
	end
	if film then
		local top = colorOf(film.paper[1], TOP)
		gradient.Color = ColorSequence.new(top, colorOf(film.paper[#film.paper], top))
		name.TextColor3 = colorOf(film.ink, WHITE)
		name.Font = fontOf(film.font)
	else
		gradient.Color = ColorSequence.new(TOP, BOTTOM)
		name.TextColor3 = WHITE
		name.Font = Enum.Font.LuckiestGuy
	end
end

-- Film number `number` on a poster, round and round the list.
function FilmPoster.hang(paper: Frame, number: number, heading: string?)
	local films = FilmReels.films
	FilmPoster.show(paper, heading or STUDIO, films[(number - 1) % #films + 1])
end

-- The numbered posters in a placed item's model show the film of its number.
function FilmPoster.number(model: Instance, number: number)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Frame") and descendant:GetAttribute(NUMBERED) then
			FilmPoster.hang(descendant, number)
		end
	end
end

return FilmPoster
