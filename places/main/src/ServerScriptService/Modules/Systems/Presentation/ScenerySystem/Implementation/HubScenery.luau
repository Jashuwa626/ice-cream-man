--!strict

const BuildingBuilder = require("../SystemPackage/BuildingBuilder")
const HubLayout =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubLayout")
const SceneryClientService = require("../SystemPackage/SceneryClientService")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const TreeBuilder = require("../SystemPackage/TreeBuilder")
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")

const LIMESTONE = Color3.fromRGB(214, 206, 190)
const IRON = Color3.fromRGB(56, 60, 64)
const LAMP = Color3.fromRGB(255, 226, 172)

type Shop = { Sign: string, Wall: Color3, Accent: Color3, Material: Enum.Material }

-- An old town square: brick, stone, and plaster, with one painted color on each
-- shop's awning and door.
const SHOPS: { Shop } = {
	{
		Sign = "Scoop Town",
		Wall = Color3.fromRGB(150, 94, 78),
		Accent = Color3.fromRGB(132, 50, 52),
		Material = Enum.Material.Brick,
	},
	{
		Sign = "Wiggle Wash",
		Wall = Color3.fromRGB(196, 186, 168),
		Accent = Color3.fromRGB(46, 76, 100),
		Material = Enum.Material.Plaster,
	},
	{
		Sign = "Sprinkle Bank",
		Wall = Color3.fromRGB(168, 162, 152),
		Accent = Color3.fromRGB(150, 108, 54),
		Material = Enum.Material.Limestone,
	},
	{
		Sign = "Boing Shoes",
		Wall = Color3.fromRGB(126, 84, 72),
		Accent = Color3.fromRGB(54, 86, 68),
		Material = Enum.Material.Brick,
	},
	{
		Sign = "Honk Horns",
		Wall = Color3.fromRGB(182, 172, 156),
		Accent = Color3.fromRGB(74, 68, 88),
		Material = Enum.Material.Plaster,
	},
	{
		Sign = "Fudge Garage",
		Wall = Color3.fromRGB(142, 112, 90),
		Accent = Color3.fromRGB(88, 58, 44),
		Material = Enum.Material.Brick,
	},
}

const BUILDING_COUNT = 16
const BUILDING_WIDTH = 26
const FRONT_RADIUS = 96
const LAMP_COUNT = 8
const TREE_KINDS: { TreeBuilder.Kind } = { "Pine", "Fir", "Fir", "Oak" }

type Group = SceneryClientService.Group

local Module = {}

local random = Random.new(5)

local function facingCenter(radius: number, angle: number): CFrame
	local outward = Vector3.new(math.cos(angle), 0, math.sin(angle))
	return CFrame.lookAlong(HubLayout.Center + outward * radius, -outward)
end

-- A walled archway fills each gap, so the square has no loose edges.
local function addArchway(parent: Instance, front: CFrame, shop: Shop)
	local wallHeight = 13
	for _, side in { -1, 1 } do
		Shapes.block(
			"ArchwayWall",
			Vector3.new(5, wallHeight, 2),
			front * CFrame.new(side * 6.5, wallHeight / 2, 1),
			shop.Wall,
			{ Material = shop.Material }
		).Parent =
			parent
	end
	Trim.arch(parent, front, {
		Width = 8,
		SpringHeight = 6,
		WallTop = wallHeight,
		Depth = 2,
		WallColor = shop.Wall,
		TrimColor = LIMESTONE,
	})
	Trim.cornice(parent, front, 16, wallHeight, LIMESTONE)
end

local function addLamp(parent: Instance, position: Vector3)
	local base = CFrame.new(position)
	local iron: Shapes.ShapeOptions = { Material = Enum.Material.Metal }
	local function add(name: string, size: Vector3, height: number)
		Shapes.block(name, size, base * CFrame.new(0, height, 0), IRON, iron).Parent = parent
	end
	add("LampFoot", Vector3.new(1.8, 1.2, 1.8), 0.6)
	add("LampPost", Vector3.new(0.6, 11, 0.6), 6)
	add("LampCollar", Vector3.new(1.6, 0.3, 1.6), 11.4)
	add("LampRoof", Vector3.new(2.2, 0.4, 2.2), 14)
	local glass = Shapes.block(
		"LampGlass",
		Vector3.new(1.4, 2.2, 1.4),
		base * CFrame.new(0, 12.7, 0),
		LAMP,
		{ Material = Enum.Material.Neon }
	)
	local light = Instance.new("PointLight")
	light.Color = LAMP
	light.Range = 22
	light.Brightness = 0.7
	light.Parent = glass
	glass.Parent = parent
end

--[[
	Fills a group with the town square around the ring.
]]
function Module.buildAsync(group: Group)
	for index = 0, BUILDING_COUNT - 1 do
		local angle = index / BUILDING_COUNT * math.pi * 2 + math.pi / 2
		local shop = SHOPS[index % #SHOPS + 1]
		BuildingBuilder.build({
			Front = facingCenter(FRONT_RADIUS, angle),
			Width = BUILDING_WIDTH,
			Floors = 2 + index % 2,
			Kind = "Shop",
			Wall = shop.Wall,
			WallMaterial = shop.Material,
			Trim = LIMESTONE,
			Accent = shop.Accent,
			Sign = shop.Sign,
			Roof = if index % 3 == 0 then "Gable" else "Flat",
		}, group.Folder)
		addArchway(
			group.Folder,
			facingCenter(FRONT_RADIUS + 2.5, angle + math.pi / BUILDING_COUNT),
			shop
		)
		task.wait()
	end
	for index = 0, LAMP_COUNT - 1 do
		local angle = (index + 0.5) / LAMP_COUNT * math.pi * 2
		addLamp(group.Folder, facingCenter(72, angle).Position)
	end

	local rows: { SceneryClientService.TreeRow } = {}
	for row = 0, 3 do
		local spots: { Vector3 } = {}
		local radius = 134 + row * 16
		local count = math.floor(radius * math.pi * 2 / (13 + row * 2))
		for index = 1, count do
			local spot = facingCenter(
				radius + random:NextNumber(-3, 3),
				index / count * math.pi * 2
			).Position
			table.insert(spots, spot)
		end
		table.insert(rows, {
			Spots = spots,
			IsDetailed = false,
			Scale = 1.1 + row * 0.12,
			Kinds = TREE_KINDS,
		})
	end
	SceneryClientService:PlantTreesAsync(group, rows)
end

return Module
