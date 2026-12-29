--!strict

const HillTypes = require("../SystemPackage/HillTypes")

local function surface(
	red: number,
	green: number,
	blue: number,
	material: Enum.Material?
): HillTypes.Surface
	return {
		Color = Color3.fromRGB(red, green, blue),
		Material = material or Enum.Material.SmoothPlastic,
	}
end

const STORYBOOK_FOREST = {
	Id = "StorybookForest",
	Name = "Storybook Forest",
	Style = "Forest",
	BaseGround = surface(134, 160, 92, Enum.Material.Grass),
	BaseFloor = surface(236, 204, 164, Enum.Material.Sandstone),
	Grass = surface(134, 160, 92, Enum.Material.Grass),
	Road = surface(236, 204, 164, Enum.Material.Sandstone),
	CenterLine = surface(214, 176, 72),
	EdgeLine = surface(226, 220, 204),
	Hedge = surface(80, 120, 60, Enum.Material.SmoothPlastic),
	HutFloor = surface(150, 118, 86, Enum.Material.WoodPlanks),
	Door = surface(178, 168, 150, Enum.Material.Limestone),
	Summit = surface(140, 164, 96, Enum.Material.Grass),
	Goal = surface(255, 205, 84, Enum.Material.Neon),
	Bump = surface(118, 88, 64, Enum.Material.Wood),
	HutWalls = {
		Color3.fromRGB(150, 122, 94),
		Color3.fromRGB(128, 104, 82),
	},
	HutScoops = {
		Color3.fromRGB(140, 60, 48),
		Color3.fromRGB(60, 86, 96),
		Color3.fromRGB(168, 122, 62),
		Color3.fromRGB(76, 92, 62),
	},
	HutGlass = Color3.fromRGB(150, 178, 188),
	Shops = {},
	Sidewalk = surface(134, 160, 92, Enum.Material.Grass),
	Curb = surface(196, 150, 108, Enum.Material.Sandstone),
	Sauce = Color3.fromRGB(92, 66, 52),
	Brush = Color3.fromRGB(92, 136, 66),
} :: HillTypes.HillTheme

const SUNNY_PIER = {
	Id = "SunnyPier",
	Name = "Sunny Pier",
	Style = "Beach",
	BaseGround = surface(240, 214, 166, Enum.Material.Sand),
	BaseFloor = surface(234, 206, 156, Enum.Material.Sand),
	Grass = surface(176, 164, 146, Enum.Material.Concrete),
	Road = surface(214, 176, 150, Enum.Material.Pavement),
	CenterLine = surface(214, 172, 74),
	EdgeLine = surface(220, 214, 200),
	Hedge = surface(206, 190, 166, Enum.Material.Plaster),
	HutFloor = surface(156, 122, 90, Enum.Material.WoodPlanks),
	Door = surface(222, 214, 198),
	Summit = surface(184, 162, 142, Enum.Material.Pavement),
	Goal = surface(255, 205, 84, Enum.Material.Neon),
	Bump = surface(212, 164, 70),
	HutWalls = {
		Color3.fromRGB(164, 180, 178),
		Color3.fromRGB(206, 178, 154),
		Color3.fromRGB(214, 200, 168),
		Color3.fromRGB(172, 184, 166),
	},
	HutScoops = {
		Color3.fromRGB(148, 64, 54),
		Color3.fromRGB(48, 86, 108),
		Color3.fromRGB(58, 100, 90),
		Color3.fromRGB(178, 122, 60),
	},
	HutGlass = Color3.fromRGB(160, 190, 200),
	Shops = {
		{ Name = "Goofy Foot Floats", Kind = "Surf" },
		{ Name = "Pelican Pizza Pie", Kind = "Pizza" },
		{ Name = "Sandy's Sundonuts", Kind = "Bakery" },
		{ Name = "Brain Freeze Arcade", Kind = "Arcade" },
		{ Name = "Petal Pops", Kind = "Flowers" },
		{ Name = "Soft Swirl Records", Kind = "Records" },
		{ Name = "Salty Smoothies", Kind = "Smoothies" },
		{ Name = "Tide Pool Toffees", Kind = "Toys" },
	},
	Sidewalk = surface(176, 168, 156, Enum.Material.Pavement),
	Curb = surface(198, 192, 180, Enum.Material.Concrete),
	Sauce = Color3.fromRGB(122, 90, 66),
	Brush = Color3.fromRGB(104, 142, 74),
} :: HillTypes.HillTheme

const SAN_FRANCISCO = {
	Id = "SanFrancisco",
	Name = "San Francisco",
	Style = "City",
	BaseGround = surface(158, 154, 148, Enum.Material.Concrete),
	BaseFloor = surface(166, 160, 150, Enum.Material.Pavement),
	Grass = surface(138, 140, 128, Enum.Material.Concrete),
	Road = surface(176, 134, 136, Enum.Material.Pavement),
	CenterLine = surface(210, 170, 76),
	EdgeLine = surface(218, 212, 200),
	Hedge = surface(154, 146, 136, Enum.Material.Limestone),
	HutFloor = surface(142, 108, 82, Enum.Material.WoodPlanks),
	Door = surface(216, 208, 192),
	Summit = surface(134, 156, 98, Enum.Material.Grass),
	Goal = surface(255, 205, 84, Enum.Material.Neon),
	Bump = surface(148, 88, 74, Enum.Material.Brick),
	HutWalls = {
		Color3.fromRGB(142, 162, 158),
		Color3.fromRGB(198, 172, 132),
		Color3.fromRGB(148, 144, 164),
		Color3.fromRGB(176, 136, 124),
	},
	HutScoops = {
		Color3.fromRGB(146, 62, 50),
		Color3.fromRGB(52, 82, 110),
		Color3.fromRGB(62, 98, 80),
		Color3.fromRGB(108, 68, 96),
	},
	HutGlass = Color3.fromRGB(164, 190, 202),
	Shops = {
		{ Name = "Rolling Cone Skate", Kind = "Skate" },
		{ Name = "Crabby Cones", Kind = "Seafood" },
		{ Name = "Foghorn Float Market", Kind = "Market" },
		{ Name = "Sourdough & Sundaes", Kind = "Sourdough" },
		{ Name = "Lucky Fold Cookies", Kind = "Fortune" },
		{ Name = "Cocoa Cable Chocolate", Kind = "Chocolate" },
		{ Name = "Rocky Road Reads", Kind = "Books" },
		{ Name = "Ding Ding Desserts", Kind = "Trolley" },
	},
	Sidewalk = surface(172, 168, 160, Enum.Material.Concrete),
	Curb = surface(196, 190, 178, Enum.Material.Concrete),
	Sauce = Color3.fromRGB(100, 72, 60),
	Brush = Color3.fromRGB(96, 134, 70),
} :: HillTypes.HillTheme

const MOUNT_KABOOM = {
	Id = "MountKaboom",
	Name = "Mount Kaboom",
	Style = "Volcano",
	BaseGround = surface(118, 100, 94, Enum.Material.Slate),
	BaseFloor = surface(164, 140, 124, Enum.Material.Ground),
	Grass = surface(114, 96, 90, Enum.Material.Slate),
	Road = surface(150, 132, 124, Enum.Material.Slate),
	CenterLine = surface(214, 176, 72),
	EdgeLine = surface(226, 214, 196),
	Hedge = surface(58, 52, 56, Enum.Material.Basalt),
	HutFloor = surface(104, 92, 88, Enum.Material.Slate),
	Door = surface(188, 164, 130, Enum.Material.Limestone),
	Summit = surface(140, 122, 114, Enum.Material.Slate),
	Goal = surface(255, 205, 84, Enum.Material.Neon),
	Bump = surface(66, 58, 60, Enum.Material.Basalt),
	HutWalls = { Color3.fromRGB(88, 80, 80) },
	HutScoops = {
		Color3.fromRGB(98, 34, 24),
		Color3.fromRGB(56, 50, 54),
		Color3.fromRGB(204, 112, 44),
		Color3.fromRGB(82, 72, 72),
	},
	HutGlass = Color3.fromRGB(150, 178, 188),
	Shops = {},
	Sidewalk = surface(176, 150, 130, Enum.Material.Ground),
	Curb = surface(76, 68, 70, Enum.Material.Basalt),
	Sauce = Color3.fromRGB(196, 78, 30),
	Brush = Color3.fromRGB(70, 62, 66), -- loose rock, up here
} :: HillTypes.HillTheme

const STARFALL_STEPS = {
	Id = "StarfallSteps",
	Name = "Starfall Steps",
	Style = "Town",
	BaseGround = surface(206, 184, 150, Enum.Material.Sand),
	BaseFloor = surface(196, 184, 166, Enum.Material.Pavement),
	Grass = surface(158, 142, 122, Enum.Material.Ground),
	Road = surface(214, 202, 184, Enum.Material.Limestone),
	-- The winding road is cobbled, with a whitewashed border.
	CenterLine = surface(112, 106, 112, Enum.Material.Cobblestone),
	EdgeLine = surface(232, 226, 214, Enum.Material.Plaster),
	Hedge = surface(234, 230, 220, Enum.Material.Plaster),
	HutFloor = surface(176, 160, 140, Enum.Material.Pavement),
	Door = surface(232, 224, 208, Enum.Material.Limestone),
	Summit = surface(200, 188, 170, Enum.Material.Pavement),
	Goal = surface(255, 205, 84, Enum.Material.Neon),
	Bump = surface(112, 106, 112, Enum.Material.Cobblestone),
	HutWalls = { Color3.fromRGB(238, 234, 226) },
	HutScoops = {
		Color3.fromRGB(38, 92, 164),
		Color3.fromRGB(202, 122, 84),
		Color3.fromRGB(64, 186, 190),
		Color3.fromRGB(28, 62, 116),
	},
	HutGlass = Color3.fromRGB(255, 206, 130),
	Shops = {},
	Sidewalk = surface(208, 198, 182, Enum.Material.Limestone),
	Curb = surface(222, 214, 200, Enum.Material.Limestone),
	Sauce = Color3.fromRGB(120, 84, 66),
	Brush = Color3.fromRGB(196, 66, 128), -- bougainvillea
} :: HillTypes.HillTheme

-- Bright ice cream over dark chocolate.
const SUNDAE_SUMMIT = {
	Id = "SundaeSummit",
	Name = "Sundae Summit",
	Style = "IceCream",
	BaseGround = surface(142, 186, 146, Enum.Material.Grass),
	BaseFloor = surface(232, 208, 178),
	Grass = surface(142, 186, 146, Enum.Material.Grass),
	Road = surface(232, 208, 178),
	CenterLine = surface(240, 132, 168),
	EdgeLine = surface(255, 246, 232),
	Hedge = surface(84, 50, 44, Enum.Material.SmoothPlastic),
	HutFloor = surface(116, 72, 58, Enum.Material.WoodPlanks),
	Door = surface(255, 244, 226),
	Summit = surface(214, 178, 196, Enum.Material.Pavement),
	Goal = surface(255, 205, 84, Enum.Material.Neon),
	Bump = surface(92, 54, 44),
	HutWalls = { Color3.fromRGB(84, 50, 44) },
	HutScoops = {
		Color3.fromRGB(240, 132, 168),
		Color3.fromRGB(142, 220, 196),
		Color3.fromRGB(255, 236, 208),
		Color3.fromRGB(182, 156, 232),
	},
	HutGlass = Color3.fromRGB(255, 214, 214),
	Shops = {},
	Sidewalk = surface(214, 154, 92, Enum.Material.WoodPlanks),
	Curb = surface(240, 132, 168),
	Sauce = Color3.fromRGB(92, 54, 44),
	Brush = Color3.fromRGB(236, 150, 184), -- candy floss
} :: HillTypes.HillTheme

local Module = {}

Module.Maps =
	{ STORYBOOK_FOREST, SUNNY_PIER, STARFALL_STEPS, SAN_FRANCISCO, MOUNT_KABOOM, SUNDAE_SUMMIT }

return Module
