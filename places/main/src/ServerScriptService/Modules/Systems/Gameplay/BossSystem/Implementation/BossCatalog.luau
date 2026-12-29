--!strict

const BossTypes = require("../SystemPackage/BossTypes")

const WAFFLE = Color3.fromRGB(214, 152, 84)

local function color(red: number, green: number, blue: number): Color3
	return Color3.fromRGB(red, green, blue)
end

-- One boss for each map, by map id.
local BOSSES: { [string]: BossTypes.Look? } = {
	StorybookForest = {
		Name = "Minty Grumpini",
		Rig = {
			Meshes = "StorybookForest",
			Stance = "Grump",
			Shoulder = Vector3.new(23, 34, 1),
			Upper = 17,
			Fore = 18,
			Neck = Vector3.new(0, 42, -6),
			Jaw = Vector3.new(0, 46, -7),
			Hip = 12,
			Leg = 27,
			LegWidth = 19,
			Body = { Vector2.new(4, 44), Vector2.new(26, 46), Vector2.new(48, 24) },
		},
		Scoops = { color(74, 46, 38), color(112, 206, 168), color(150, 230, 196) },
		Sauce = color(70, 42, 34),
		Boot = color(64, 40, 34),
		Waffle = WAFFLE,
		Eye = color(255, 224, 84),
		Sprinkles = { color(64, 40, 34), color(92, 58, 44) },
		Moves = {
			{ Kind = "Spray", Cast = "Shake", Missile = "Icicle" },
			{ Kind = "Slam", Cast = "Stomp" },
			{ Kind = "Cones", Cast = "Throw", Missile = "Chip" },
			{ Kind = "Spray", Cast = "Shake", Missile = "Icicle" },
		},
	},
	SunnyPier = {
		Name = "Captain Sherbetti",
		Rig = {
			Meshes = "SunnyPier",
			Stance = "Showman",
			Shoulder = Vector3.new(17.5, 49, 1),
			Upper = 21,
			Fore = 20,
			Neck = Vector3.new(0, 57, -1),
			Jaw = Vector3.new(0, 63.5, -2.5),
			Hip = 9,
			Leg = 40,
			LegWidth = 15,
			Body = {
				Vector2.new(6, 32),
				Vector2.new(24, 26),
				Vector2.new(43, 34),
				Vector2.new(69, 24),
			},
		},
		Scoops = { color(255, 150, 92), color(255, 206, 128), color(255, 126, 112) },
		Sauce = color(54, 122, 156),
		Boot = color(44, 52, 78),
		Waffle = WAFFLE,
		Eye = color(108, 240, 255),
		Sprinkles = { color(255, 244, 214), color(66, 168, 188) },
		Moves = {
			{ Kind = "Cones", Cast = "Throw", Missile = "Gumball" },
			{ Kind = "Spray", Cast = "Throw", Missile = "Scoop" },
			{ Kind = "Beam", Cast = "Point", Missile = "Sky" },
			{ Kind = "Cones", Cast = "Throw", Missile = "Gumball" },
		},
	},
	SanFrancisco = {
		Name = "Count Neapolini",
		Rig = {
			Meshes = "SanFrancisco",
			Stance = "Schemer",
			Shoulder = Vector3.new(14.5, 56, 0.5),
			Upper = 24,
			Fore = 23,
			Neck = Vector3.new(0, 63, 0),
			Jaw = Vector3.new(0, 70, -1.6),
			Hip = 7,
			Leg = 50,
			LegWidth = 12,
			Body = {
				Vector2.new(5, 26),
				Vector2.new(22, 22),
				Vector2.new(40, 26),
				Vector2.new(54, 28),
				Vector2.new(74, 20),
			},
		},
		Scoops = { color(94, 58, 46), color(250, 236, 206), color(246, 138, 164) },
		Sauce = color(84, 48, 40),
		Boot = color(46, 34, 40),
		Waffle = WAFFLE,
		Eye = color(150, 255, 130),
		Sprinkles = { color(236, 72, 92), color(255, 205, 84), color(84, 160, 214) },
		Moves = {
			{ Kind = "Stripes", Cast = "Snap" },
			{ Kind = "Beam", Cast = "Glare", Missile = "Eyes" },
			{ Kind = "Cones", Cast = "Snap", Missile = "Spoon" },
			{ Kind = "Stripes", Cast = "Snap" },
		},
	},
	MountKaboom = {
		Name = "Caramelo Gainz",
		Rig = {
			Meshes = "MountKaboom",
			Stance = "Flexer",
			Shoulder = Vector3.new(23.5, 48, 0),
			Upper = 19,
			Fore = 18,
			Neck = Vector3.new(0, 55, -1.5),
			Jaw = Vector3.new(0, 60, -2.8),
			Hip = 10,
			Leg = 36,
			LegWidth = 17,
			Body = {
				Vector2.new(6, 28),
				Vector2.new(24, 30),
				Vector2.new(42, 42),
				Vector2.new(66, 24),
			},
		},
		Scoops = { color(60, 36, 32), color(92, 52, 40), color(128, 66, 42) },
		Sauce = color(255, 122, 36),
		Boot = color(232, 96, 40),
		Waffle = color(146, 92, 58),
		Eye = color(255, 176, 40),
		Sprinkles = { color(255, 150, 50), color(255, 90, 36) },
		Moves = {
			{ Kind = "Cones", Cast = "Throw", Missile = "Weight" },
			{ Kind = "Slam", Cast = "Pound" },
			{ Kind = "Spray", Cast = "Shake", Missile = "Fudge" },
			{ Kind = "Slam", Cast = "Pound" },
		},
	},
	StarfallSteps = {
		Name = "Blueberrini Boohoo",
		Rig = {
			Meshes = "StarfallSteps",
			Stance = "Moper",
			Shoulder = Vector3.new(12.5, 49, -3),
			Upper = 25,
			Fore = 24,
			Neck = Vector3.new(0, 57, -9),
			Jaw = Vector3.new(0, 61.5, -13.5),
			Hip = 8,
			Leg = 44,
			LegWidth = 13,
			Body = {
				Vector2.new(6, 30),
				Vector2.new(25, 24),
				Vector2.new(44, 26),
				Vector2.new(65, 24),
			},
		},
		Scoops = { color(70, 70, 158), color(106, 118, 216), color(176, 168, 246) },
		Sauce = color(244, 240, 255),
		Boot = color(58, 54, 116),
		Waffle = WAFFLE,
		Eye = color(255, 226, 120),
		Sprinkles = { color(255, 230, 140), color(236, 236, 255) },
		Moves = {
			{ Kind = "Spray", Cast = "Weep", Missile = "Tear" },
			{ Kind = "Beam", Cast = "Weep", Missile = "Cloud" },
			{ Kind = "Slam", Cast = "Pound" },
			{ Kind = "Spray", Cast = "Weep", Missile = "Tear" },
		},
	},
	SundaeSummit = {
		Name = "King Sundaelini",
		Rig = {
			Meshes = "SundaeSummit",
			Stance = "Tyrant",
			Shoulder = Vector3.new(18, 53, 0),
			Upper = 21,
			Fore = 20,
			Neck = Vector3.new(0, 61, -0.5),
			Jaw = Vector3.new(0, 68, -2.2),
			Hip = 9,
			Leg = 42,
			LegWidth = 16,
			Body = {
				Vector2.new(6, 30),
				Vector2.new(25, 26),
				Vector2.new(45, 36),
				Vector2.new(73, 26),
			},
		},
		Scoops = { color(104, 62, 50), color(255, 236, 208), color(255, 122, 166) },
		Sauce = color(74, 40, 36),
		Boot = color(150, 34, 66),
		Waffle = WAFFLE,
		Eye = color(126, 255, 222),
		Sprinkles = {
			color(120, 230, 196),
			color(255, 214, 92),
			color(170, 140, 246),
			color(255, 96, 112),
		},
		Moves = {
			{ Kind = "Spray", Cast = "Shake", Missile = "Sprinkle" },
			{ Kind = "Cones", Cast = "Throw", Missile = "Cherry" },
			{ Kind = "Beam", Cast = "Point", Missile = "Sky" },
			{ Kind = "Slam", Cast = "Stomp" },
		},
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
