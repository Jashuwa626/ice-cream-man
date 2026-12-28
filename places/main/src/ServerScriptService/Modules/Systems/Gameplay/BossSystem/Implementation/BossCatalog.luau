--!strict

const BossTypes = require("../SystemPackage/BossTypes")

const WAFFLE = Color3.fromRGB(214, 152, 84)

local function color(red: number, green: number, blue: number): Color3
	return Color3.fromRGB(red, green, blue)
end

-- One boss for each map, by map id.
local BOSSES: { [string]: BossTypes.Look? } = {
	StorybookForest = {
		Name = "Mint Mauler",
		Scoops = { color(74, 46, 38), color(112, 206, 168), color(150, 230, 196) },
		Sauce = color(70, 42, 34),
		Arm = color(112, 206, 168),
		Waffle = WAFFLE,
		Eye = color(255, 224, 84),
		Mouth = color(84, 24, 34),
		Sprinkles = { color(64, 40, 34), color(92, 58, 44) },
		Topper = "Cherry",
	},
	SunnyPier = {
		Name = "Captain Brainfreeze",
		Scoops = { color(255, 150, 92), color(255, 206, 128), color(255, 126, 112) },
		Sauce = color(54, 122, 156),
		Arm = color(255, 176, 104),
		Waffle = WAFFLE,
		Eye = color(108, 240, 255),
		Mouth = color(40, 46, 86),
		Sprinkles = { color(255, 244, 214), color(66, 168, 188) },
		Topper = "Anchor",
	},
	SanFrancisco = {
		Name = "Neapolitan Nightmare",
		Scoops = { color(94, 58, 46), color(250, 236, 206), color(246, 138, 164) },
		Sauce = color(84, 48, 40),
		Arm = color(246, 138, 164),
		Waffle = WAFFLE,
		Eye = color(150, 255, 130),
		Mouth = color(110, 22, 40),
		Sprinkles = { color(236, 72, 92), color(255, 205, 84), color(84, 160, 214) },
		Topper = "Trolley",
	},
	MountKaboom = {
		Name = "Hot Fudge Fury",
		Scoops = { color(60, 36, 32), color(92, 52, 40), color(128, 66, 42) },
		Sauce = color(255, 122, 36),
		Arm = color(84, 46, 38),
		Waffle = color(146, 92, 58),
		Eye = color(255, 176, 40),
		Mouth = color(255, 96, 28),
		Sprinkles = { color(255, 150, 50), color(255, 90, 36) },
		Topper = "Volcano",
	},
	StarfallSteps = {
		Name = "Blueberry Titan",
		Scoops = { color(70, 70, 158), color(106, 118, 216), color(176, 168, 246) },
		Sauce = color(244, 240, 255),
		Arm = color(106, 118, 216),
		Waffle = WAFFLE,
		Eye = color(255, 226, 120),
		Mouth = color(36, 24, 74),
		Sprinkles = { color(255, 230, 140), color(236, 236, 255) },
		Topper = "Laurel",
	},
	SundaeSummit = {
		Name = "King Sundae",
		Scoops = { color(104, 62, 50), color(255, 236, 208), color(255, 122, 166) },
		Sauce = color(74, 40, 36),
		Arm = color(255, 236, 208),
		Waffle = WAFFLE,
		Eye = color(126, 255, 222),
		Mouth = color(98, 16, 46),
		Sprinkles = {
			color(120, 230, 196),
			color(255, 214, 92),
			color(170, 140, 246),
			color(255, 96, 112),
		},
		Topper = "Crown",
	},
}

local Module = {}

--[[
	Returns the boss of a map. Maps without their own share one.
]]
function Module.get(mapId: unknown): BossTypes.Look
	local boss = if typeof(mapId) == "string" then BOSSES[mapId] else nil
	return boss or BOSSES.SundaeSummit :: BossTypes.Look
end

return Module
