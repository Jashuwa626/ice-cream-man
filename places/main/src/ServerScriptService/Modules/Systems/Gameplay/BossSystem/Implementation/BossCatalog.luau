--!strict

const BossTypes = require("../SystemPackage/BossTypes")

const WAFFLE = Color3.fromRGB(214, 152, 84)

local function color(red: number, green: number, blue: number): Color3
	return Color3.fromRGB(red, green, blue)
end

-- One boss for each map, by map id.
local BOSSES: { [string]: BossTypes.Look? } = {
	SundaeSummit = {
		Name = "Queen Neapolitia",
		Rig = {
			Meshes = "SundaeSummit",
			Stance = "Regal",
			Shoulder = Vector3.new(11.4, 37.4, 0.2),
			Upper = 17,
			Fore = 16,
			Neck = Vector3.new(0, 47, 0),
			Jaw = Vector3.new(0, 54, 1),
			Hair = Vector3.new(0, 62, 6),
			Hip = 6.4,
			Lap = 0.7,
			Leg = 46,
			LegWidth = 12,
			Body = {
				Vector2.new(6, 40),
				Vector2.new(18, 22),
				Vector2.new(34, 28),
				Vector2.new(60, 22),
			},
		},
		Scoops = { color(94, 50, 42), color(255, 240, 212), color(244, 128, 162) },
		Sauce = color(88, 46, 40),
		Waffle = WAFFLE,
		Eye = color(255, 214, 120),
		Sprinkles = { color(236, 72, 92), color(255, 205, 84), color(84, 160, 214) },
		Moves = {
			{ Kind = "Stripes", Cast = "Snap" },
			{ Kind = "Beam", Cast = "Glare", Missile = "Eyes" },
			{ Kind = "Cones", Cast = "Conduct", Missile = "Spoon" },
			{ Kind = "Stripes", Cast = "Snap" },
		},
	},
	SunnyPier = {
		Name = "Captain Sherbetti",
		Rig = {
			Meshes = "SunnyPier",
			Stance = "Showman",
			Shoulder = Vector3.new(17, 46, 0.6),
			Upper = 20,
			Fore = 19,
			Neck = Vector3.new(0, 56, 0),
			Jaw = Vector3.new(0, 63, 1),
			Hair = Vector3.new(0, 70, 4),
			Cape = Vector3.new(0, 46, 8),
			Hip = 7.6,
			Leg = 45,
			LegWidth = 14,
			Body = {
				Vector2.new(6, 30),
				Vector2.new(24, 26),
				Vector2.new(42, 34),
				Vector2.new(68, 22),
			},
		},
		Scoops = { color(255, 160, 58), color(255, 206, 84), color(206, 40, 74) },
		Sauce = color(74, 38, 36),
		Waffle = WAFFLE,
		Eye = color(255, 226, 140),
		Sprinkles = { color(255, 244, 214), color(206, 40, 74) },
		Moves = {
			{ Kind = "Cones", Cast = "Throw", Missile = "Gumball" },
			{ Kind = "Spray", Cast = "Volley", Missile = "Scoop" },
			{ Kind = "Beam", Cast = "Slash", Missile = "Sky" },
			{ Kind = "Cones", Cast = "Throw", Missile = "Gumball" },
		},
	},
	SanFrancisco = {
		Name = "Minti Grumpino",
		Rig = {
			Meshes = "SanFrancisco",
			Stance = "Grump",
			Shoulder = Vector3.new(19.5, 34, 0.4),
			Upper = 16,
			Fore = 15.5,
			Neck = Vector3.new(0, 43, -2.4),
			Jaw = Vector3.new(0, 50, -2),
			Hip = 9.5,
			Leg = 28,
			LegWidth = 18,
			Body = {
				Vector2.new(6, 46),
				Vector2.new(24, 46),
				Vector2.new(54, 24),
			},
		},
		Scoops = { color(86, 52, 46), color(142, 220, 184), color(198, 244, 222) },
		Sauce = color(66, 36, 30),
		Waffle = WAFFLE,
		Eye = color(255, 224, 140),
		Sprinkles = { color(64, 40, 34), color(92, 58, 44) },
		Moves = {
			{ Kind = "Spray", Cast = "Shake", Missile = "Icicle" },
			{ Kind = "Slam", Cast = "Stomp" },
			{ Kind = "Cones", Cast = "Throw", Missile = "Chip" },
			{ Kind = "Spray", Cast = "Shake", Missile = "Icicle" },
		},
	},
	StorybookForest = {
		Name = "Lavendra Crème",
		Rig = {
			Meshes = "StorybookForest",
			Stance = "Enchantress",
			Shoulder = Vector3.new(11, 37.4, 0.2),
			Upper = 17.5,
			Fore = 16.5,
			Neck = Vector3.new(0, 47, 0),
			Jaw = Vector3.new(0, 54, 1),
			Hair = Vector3.new(0, 64, 6),
			Hip = 6.2,
			Leg = 48,
			LegWidth = 11,
			Body = {
				Vector2.new(6, 34),
				Vector2.new(18, 22),
				Vector2.new(34, 26),
				Vector2.new(60, 22),
			},
		},
		Scoops = { color(96, 58, 142), color(188, 156, 228), color(250, 244, 252) },
		Sauce = color(96, 58, 142),
		Waffle = WAFFLE,
		Eye = color(250, 190, 74),
		Sprinkles = { color(250, 190, 74), color(220, 190, 250) },
		Moves = {
			{ Kind = "Spray", Cast = "Bloom", Missile = "Nectar" },
			{ Kind = "Beam", Cast = "Command", Missile = "Cloud" },
			{ Kind = "Slam", Cast = "Strike" },
			{ Kind = "Spray", Cast = "Bloom", Missile = "Nectar" },
		},
	},
	MountKaboom = {
		Name = "Volcano Fudge",
		Rig = {
			Meshes = "MountKaboom",
			Stance = "Flexer",
			Shoulder = Vector3.new(24, 41, 0),
			Upper = 18,
			Fore = 17,
			Neck = Vector3.new(0, 53, -1),
			Jaw = Vector3.new(0, 60, 0),
			Hip = 11,
			Lap = 0.1,
			Leg = 32,
			LegWidth = 20,
			Body = {
				Vector2.new(6, 46),
				Vector2.new(24, 48),
				Vector2.new(40, 46),
				Vector2.new(64, 24),
			},
		},
		Scoops = { color(86, 40, 30), color(255, 238, 208), color(200, 34, 44) },
		Sauce = color(66, 30, 24),
		Waffle = WAFFLE,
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
		Name = "Starberry Zeusio",
		Rig = {
			Meshes = "StarfallSteps",
			Stance = "Stargazer",
			Shoulder = Vector3.new(14.4, 45, 0.4),
			Upper = 20.5,
			Fore = 19.5,
			Neck = Vector3.new(0, 55, 0),
			Jaw = Vector3.new(0, 62, 1),
			Hair = Vector3.new(0, 70, 5),
			Cape = Vector3.new(0, 44, 7),
			Hip = 6.8,
			Leg = 50,
			LegWidth = 12,
			Body = {
				Vector2.new(6, 30),
				Vector2.new(22, 22),
				Vector2.new(42, 32),
				Vector2.new(68, 22),
			},
		},
		Scoops = { color(44, 44, 98), color(182, 170, 236), color(255, 252, 246) },
		Sauce = color(44, 44, 98),
		Waffle = WAFFLE,
		Eye = color(255, 226, 120),
		Sprinkles = {
			color(240, 84, 128),
			color(255, 196, 64),
			color(92, 176, 232),
			color(150, 110, 220),
		},
		Moves = {
			{ Kind = "Spray", Cast = "Clap", Missile = "Sprinkle" },
			{ Kind = "Cones", Cast = "Throw", Missile = "Blueberry" },
			{ Kind = "Beam", Cast = "Halo", Missile = "Sky" },
			{ Kind = "Slam", Cast = "Tantrum" },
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
