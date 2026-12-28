--!strict

const HillTypes = require("./HillTypes")

export type Roof = "Spike" | "Dome" | "Bucket" | "Gable" | "Fang"

export type Look = {
	Wall: Color3,
	Shade: Color3, -- the darker half of the walls
	Material: Enum.Material,
	Trim: Color3,
	TrimMaterial: Enum.Material,
	Floor: Color3, -- the arena
	Inlay: Color3,
	FloorMaterial: Enum.Material,
	Roof: Roof,
	Roofs: { Color3 },
	Icing: Color3, -- drips down the walls
	Moat: Color3,
	Swirl: Color3,
	Glow: Color3, -- behind the windows
	Banner: Color3,
}

local function color(red: number, green: number, blue: number): Color3
	return Color3.fromRGB(red, green, blue)
end

-- Gothic stone with a tint of the map, under the map's own flavor of ice cream. The
-- stone is mid gray at its darkest, so the carving still shows under a stormy sky.
local LOOKS: { [HillTypes.Style]: Look } = {
	Forest = {
		Wall = color(128, 132, 134),
		Shade = color(92, 98, 100),
		Material = Enum.Material.Limestone,
		Trim = color(166, 168, 160),
		TrimMaterial = Enum.Material.Concrete,
		Floor = color(190, 186, 170),
		Inlay = color(110, 132, 108),
		FloorMaterial = Enum.Material.Pavement,
		Roof = "Spike",
		Roofs = { color(58, 84, 78), color(82, 66, 78) },
		Icing = color(142, 212, 178),
		Moat = color(128, 204, 168),
		Swirl = color(92, 60, 48),
		Glow = color(255, 196, 96),
		Banner = color(140, 40, 58),
	},
	Beach = {
		Wall = color(152, 134, 130),
		Shade = color(112, 96, 100),
		Material = Enum.Material.Limestone,
		Trim = color(206, 184, 160),
		TrimMaterial = Enum.Material.Concrete,
		Floor = color(224, 202, 166),
		Inlay = color(196, 136, 104),
		FloorMaterial = Enum.Material.Sandstone,
		Roof = "Bucket",
		Roofs = { color(150, 62, 66), color(44, 92, 116) },
		Icing = color(255, 178, 132),
		Moat = color(255, 166, 120),
		Swirl = color(255, 226, 168),
		Glow = color(255, 214, 130),
		Banner = color(34, 96, 124),
	},
	City = {
		Wall = color(136, 126, 140),
		Shade = color(98, 88, 106),
		Material = Enum.Material.Limestone,
		Trim = color(190, 178, 184),
		TrimMaterial = Enum.Material.Concrete,
		Floor = color(196, 190, 194),
		Inlay = color(136, 104, 116),
		FloorMaterial = Enum.Material.Pavement,
		Roof = "Gable",
		Roofs = { color(112, 54, 62), color(58, 76, 98) },
		Icing = color(255, 186, 206),
		Moat = color(255, 168, 194),
		Swirl = color(104, 66, 52),
		Glow = color(255, 216, 148),
		Banner = color(160, 50, 54),
	},
	Volcano = {
		Wall = color(124, 108, 110),
		Shade = color(88, 72, 78),
		Material = Enum.Material.Limestone,
		Trim = color(172, 146, 140),
		TrimMaterial = Enum.Material.Concrete,
		Floor = color(182, 160, 154),
		Inlay = color(124, 80, 76),
		FloorMaterial = Enum.Material.Pavement,
		Roof = "Fang",
		Roofs = { color(110, 44, 42), color(70, 50, 58) },
		Icing = color(232, 150, 92),
		Moat = color(226, 120, 66),
		Swirl = color(120, 60, 40),
		Glow = color(255, 118, 40),
		Banner = color(196, 56, 34),
	},
	Town = {
		Wall = color(140, 146, 172),
		Shade = color(100, 106, 140),
		Material = Enum.Material.Limestone,
		Trim = color(206, 210, 226),
		TrimMaterial = Enum.Material.Concrete,
		Floor = color(196, 202, 224),
		Inlay = color(88, 108, 168),
		FloorMaterial = Enum.Material.Pavement,
		Roof = "Dome",
		Roofs = { color(42, 70, 136), color(60, 92, 166) },
		Icing = color(190, 194, 255),
		Moat = color(150, 158, 246),
		Swirl = color(222, 206, 255),
		Glow = color(255, 206, 130),
		Banner = color(44, 66, 140),
	},
	IceCream = {
		Wall = color(132, 118, 132),
		Shade = color(94, 82, 98),
		Material = Enum.Material.Limestone,
		Trim = color(178, 160, 172),
		TrimMaterial = Enum.Material.Concrete,
		Floor = color(232, 204, 190),
		Inlay = color(204, 146, 100),
		FloorMaterial = Enum.Material.Pavement,
		Roof = "Spike",
		Roofs = { color(92, 58, 74), color(70, 58, 78) },
		Icing = color(255, 188, 212),
		Moat = color(255, 158, 194),
		Swirl = color(255, 240, 224),
		Glow = color(255, 188, 92),
		Banner = color(120, 36, 66),
	},
}

local Module = {}

function Module.get(style: HillTypes.Style): Look
	return LOOKS[style]
end

return Module
