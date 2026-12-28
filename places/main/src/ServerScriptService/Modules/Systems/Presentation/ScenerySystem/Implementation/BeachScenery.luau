--!strict

const AmbientLife = require("./AmbientLife")
const BuildingBuilder = require("../SystemPackage/BuildingBuilder")
const GroundCover = require("./GroundCover")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const Landforms = require("./Landforms")
const Landmarks = require("./Landmarks")
const SceneryClientService = require("../SystemPackage/SceneryClientService")
const SeaScenery = require("./SeaScenery")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const StreetLots = require("./StreetLots")
const TreeBuilder = require("../SystemPackage/TreeBuilder")
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")

type Group = SceneryClientService.Group

const WHITE = Color3.fromRGB(232, 226, 214)
const SEA = Color3.fromRGB(42, 78, 104)
const SEA_SHALLOW = Color3.fromRGB(92, 124, 130)
const GLITTER = Color3.fromRGB(255, 206, 150)
const PLANK = Color3.fromRGB(142, 116, 92)
const PLANK_DARK = Color3.fromRGB(116, 94, 76)
const CONCRETE = Color3.fromRGB(150, 144, 136)
const TILE = Color3.fromRGB(204, 116, 86)
const GLASS = Color3.fromRGB(78, 98, 112)
-- Dry coastal hills: straw and sage, with bare sandstone at the top.
const HILLS: Landforms.Look = {
	Drop = 3,
	RidgeFrom = 110,
	RidgeHeight = 190,
	SnowLine = math.huge,
	RockLine = 215,
	Low = {
		Color3.fromRGB(220, 208, 138),
		Color3.fromRGB(204, 202, 130),
		Color3.fromRGB(178, 188, 118),
	},
	Rock = { Color3.fromRGB(184, 158, 132), Color3.fromRGB(166, 142, 122) },
	Seed = 12,
	SeaZ = 130,
}

const GREENS = {
	Color3.fromRGB(100, 138, 70),
	Color3.fromRGB(120, 152, 78),
	Color3.fromRGB(92, 128, 70),
}
-- The one flower on the coast. It marks nothing, so it stays rare.
const HEADLAND: Landforms.Look = table.clone(HILLS)
HEADLAND.RockLine = 12

const BOUGAINVILLEA = Color3.fromRGB(158, 58, 92)
const TOWERS = {
	Color3.fromRGB(150, 142, 142),
	Color3.fromRGB(128, 126, 136),
	Color3.fromRGB(170, 156, 142),
	Color3.fromRGB(112, 116, 130),
}

-- Sun-bleached plaster. Color comes from awnings and doors, one per building.
const WALLS = {
	Color3.fromRGB(214, 200, 178),
	Color3.fromRGB(196, 176, 152),
	Color3.fromRGB(222, 214, 198),
	Color3.fromRGB(172, 182, 178),
	Color3.fromRGB(206, 182, 160),
	Color3.fromRGB(188, 188, 172),
}
const ACCENTS = {
	Color3.fromRGB(142, 62, 52),
	Color3.fromRGB(48, 84, 106),
	Color3.fromRGB(62, 98, 88),
	Color3.fromRGB(176, 122, 62),
	Color3.fromRGB(78, 80, 96),
}
const SIGNS = {
	"Taco Tide",
	"Goofy Foot Surf",
	"Sandy's Donuts",
	"Flip Flop Shop",
	"Gull Grill",
	"Sunscreen Bank",
	"Salty Smoothies",
	"Bucket & Spade",
	"Wave Records",
	"Pelican Pizza",
}

const LOT_WIDTH = StreetLots.LotWidth
const LOT_LENGTH = StreetLots.LotLength
-- Shops line the lower blocks and beach houses the upper ones, as they do up
-- the hill from a real pier.
const LAST_SHOP_DISTANCE = 230

const SHORE_Z = SeaScenery.ShoreZ
const PIER_START_Z = 104
const PIER_LENGTH = 330
const PIER_WIDTH = 26
const PIER_HEIGHT = 2.4
-- Past the breakers, where both rides show from the street.
const RIDE_DECK_Z = 206
const RIDE_DECK_WIDTH = 60

-- Past the back row of houses, up the hill and at the top.
const STREET_CLEARANCE = 86
const SUMMIT_CLEARANCE = 32
const DUNE_CLEARANCE = 30
const GROVE_KINDS: { TreeBuilder.Kind } = { "Palm" }
const HILLSIDE_KINDS: { TreeBuilder.Kind } =
	{ "Palm", "Palm", "Oak", "Oak", "Cypress", "Cypress", "Cypress" }

const OBSERVATORY: Landforms.Clearing = { Spot = Vector3.new(330, 0, -230), Reach = 62 }

local Module = {}

local random = Random.new(12)

local function pick<T>(list: { T }, index: number): T
	return list[index % #list + 1]
end

local function planLot(index: number, front: CFrame, isShop: boolean): BuildingBuilder.BuildingPlan
	return {
		Front = front,
		Width = LOT_WIDTH,
		Floors = 2 + (index * 5) % 2,
		Kind = if isShop then "Shop" else "House",
		Wall = pick(WALLS, index * 7),
		Trim = WHITE,
		Accent = pick(ACCENTS, index * 3),
		Sign = if isShop then pick(SIGNS, index) else nil,
		Roof = if index % 5 < 2 then "Flat" else "Tile",
	}
end

local function addStreetAsync(group: Group)
	local index = 0
	for _, side in { -1, 1 } do
		for _, lot in StreetLots.getFree(side) do
			index += 1
			if not SceneryClientService:IsOpen(group) then
				return
			end
			local isShop = lot.Distance < LAST_SHOP_DISTANCE
			local front = StreetLots.getFront(side, StreetLots.FrontAcross, lot.Distance, lot.Width)
			local plan = planLot(index, front, isShop)
			plan.DoorSide = side
			plan.Width = lot.Width
			BuildingBuilder.build(plan, group.Folder)
			task.wait()
		end
		-- A taller row behind hides where the ground ends.
		for distance = 20, HillLayout.RampLength, LOT_LENGTH do
			index += 1
			if not SceneryClientService:IsOpen(group) then
				return
			end
			local front = StreetLots.getFront(side, StreetLots.BackAcross, distance, LOT_WIDTH)
			local behind = planLot(index, front, false)
			behind.IsBackdrop = true
			behind.Floors = 4
			BuildingBuilder.build(behind, group.Folder)
			task.wait()
		end
	end
end

local function addSummitHousesAsync(group: Group)
	local crest = HillLayout.CrestPosition - Vector3.yAxis * 0.4
	local half = HillLayout.SummitWidth / 2 + 6
	local back = crest - Vector3.zAxis * (HillLayout.SummitDepth + 8)
	for index = -2, 2 do
		BuildingBuilder.build(
			planLot(
				index + 40,
				CFrame.lookAlong(back + Vector3.xAxis * index * LOT_LENGTH, Vector3.zAxis),
				false
			),
			group.Folder
		)
	end
	for _, side in { -1, 1 } do
		for index = 0, 2 do
			local spot = crest + Vector3.new(side * half, 0, -20 - index * LOT_LENGTH)
			BuildingBuilder.build(
				planLot(index + side + 50, CFrame.lookAlong(spot, Vector3.xAxis * -side), false),
				group.Folder
			)
			task.wait()
		end
	end
end

local function addPalm(group: Group, position: Vector3, scale: number)
	SceneryClientService:AddTree(
		group,
		TreeBuilder.build({
			Kind = "Palm",
			Position = position,
			Scale = scale,
			IsDetailed = true,
		}, random, group.Folder)
	)
end

local function addPalms(group: Group)
	-- Street palms at the curb, across from each shop's door so none blocks one.
	for _, cubby in HillLayout.getCubbies() do
		local across = -cubby.Side * (HillLayout.getRoadWidth() / 2 + 1.8)
		local spot = HillLayout.toWorld(across, HillLayout.CurbHeight, cubby.Distance)
		addPalm(group, spot, random:NextNumber(0.9, 1.1))
		Shapes.block(
			"Planter",
			Vector3.new(2.8, 1.4, 2.8),
			CFrame.new(spot + Vector3.yAxis * 0.4),
			CONCRETE,
			{ Material = Enum.Material.Concrete }
		).Parent =
			group.Folder
	end
	for _, side in { -1, 1 } do
		for index = 0, 4 do
			addPalm(
				group,
				Vector3.new(side * (64 + index % 2 * 12), -0.4, 10 + index * 24),
				random:NextNumber(1.1, 1.5)
			)
		end
	end
end

-- The sun's golden path on the water, widest near the horizon.
local function addGlitter(group: Group)
	for index = 1, 70 do
		local out = random:NextNumber()
		local z = SHORE_Z + 40 + out * out * 1300
		local spread = 24 + out * 150
		-- The sun sits a little left of the pier.
		local x = -(z - SHORE_Z) * 0.42 + random:NextNumber(-spread, spread)
		local glint = Shapes.puff(
			"Glint",
			Vector3.new(random:NextNumber(6, 16) * (1 + out * 2), 0.5, 1.6 + out * 4),
			CFrame.new(x, -0.05, z),
			GLITTER,
			{ Material = Enum.Material.Neon, Transparency = 0.25 + index % 3 * 0.2 }
		)
		glint.CastShadow = false
		glint.Parent = group.Folder
	end
end

local function addPierGate(group: Group)
	local front = CFrame.lookAlong(Vector3.new(0, 0, PIER_START_Z + 4), -Vector3.zAxis)
	Trim.arch(group.Folder, front, {
		Width = 16,
		SpringHeight = 8,
		WallTop = 20,
		Depth = 3,
		WallColor = pick(WALLS, 0),
		TrimColor = WHITE,
	})
	for _, side in { -1, 1 } do
		local tower = front * CFrame.new(side * 11.4, 0, 1.5)
		Shapes.block(
			"GateTower",
			Vector3.new(6, 24, 6),
			tower * CFrame.new(0, 12, 0),
			pick(WALLS, 0)
		).Parent =
			group.Folder
		Trim.cornice(group.Folder, tower * CFrame.new(0, 0, -3), 6, 23, WHITE)
		Shapes.cone("GateRoof", 9.4, 5, tower * CFrame.new(0, 28, 0), TILE).Parent = group.Folder
	end
	Trim.sign(
		group.Folder,
		front,
		Vector2.new(0, 22),
		Vector2.new(15, 3.6),
		"SUNNY PIER",
		pick(ACCENTS, 1),
		WHITE
	)
	-- The boards across the arch say closed without any small print.
	for index = 0, 2 do
		Trim.strip(
			group.Folder,
			front,
			Vector2.new(0, 2 + index * 2.4),
			Vector3.new(16, 1.2, 0.8),
			if index % 2 == 0 then pick(ACCENTS, 0) else WHITE
		)
	end
end

local function addRoundhouse(group: Group, center: Vector3)
	local radius = 15
	local sides = 8
	local width = radius * 2 * math.tan(math.pi / sides)
	for side = 1, sides do
		local angle = side / sides * math.pi * 2
		local outward = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local front = CFrame.lookAlong(center + outward * radius, outward)
		Shapes.block(
			"RoundhouseWall",
			Vector3.new(width + 0.2, 13, 1.4),
			front * CFrame.new(0, 6.5, 0.7),
			WALLS[5]
		).Parent =
			group.Folder
		Trim.window(group.Folder, front, Vector2.new(0, 5.8), {
			Width = 5,
			Height = 5.4,
			IsArched = false,
			FrameColor = WHITE,
			GlassColor = GLASS,
		})
		Trim.cornice(group.Folder, front, width, 12, WHITE)
	end
	Shapes.cone("RoundhouseRoof", 40, 10, CFrame.new(center + Vector3.yAxis * 19.6), TILE).Parent =
		group.Folder
end

local function addPier(group: Group)
	local function addDeck(z: number, length: number, width: number, color: Color3)
		Shapes.block(
			"Deck",
			Vector3.new(width, 1.2, length),
			CFrame.new(0, PIER_HEIGHT - 0.6, z),
			color,
			{ Material = Enum.Material.WoodPlanks }
		).Parent =
			group.Folder
	end
	local planks = 33
	local plankLength = PIER_LENGTH / planks
	for plank = 1, planks do
		addDeck(
			PIER_START_Z + 6 + plankLength * (plank - 0.5),
			plankLength,
			PIER_WIDTH,
			if plank % 2 == 0 then PLANK else PLANK_DARK
		)
	end
	for z = PIER_START_Z + 10, PIER_START_Z + PIER_LENGTH, 16 do
		for _, side in { -1, 1 } do
			local x = side * (PIER_WIDTH / 2 - 0.8)
			Shapes.column("Piling", 2, 12, CFrame.new(x, PIER_HEIGHT - 6, z), CONCRETE).Parent =
				group.Folder
			Shapes.block(
				"RailPost",
				Vector3.new(0.6, 4.4, 0.6),
				CFrame.new(x, PIER_HEIGHT + 2.2, z),
				WHITE
			).Parent =
				group.Folder
		end
	end
	for _, side in { -1, 1 } do
		for _, height in { 1.6, 3.4 } do
			Shapes.block(
				"Rail",
				Vector3.new(0.4, 0.4, PIER_LENGTH),
				CFrame.new(
					side * (PIER_WIDTH / 2 - 0.8),
					PIER_HEIGHT + height,
					PIER_START_Z + 6 + PIER_LENGTH / 2
				),
				WHITE
			).Parent =
				group.Folder
		end
	end
	local finish = Vector3.new(0, PIER_HEIGHT, PIER_START_Z + PIER_LENGTH + 18)
	Shapes.column("PierEnd", 50, 1.2, CFrame.new(finish - Vector3.yAxis * 0.6), PLANK).Parent =
		group.Folder
	addRoundhouse(group, finish)
end

local function addParasol(group: Group, position: Vector3, color: Color3)
	local base = CFrame.new(position) * CFrame.Angles(0.12, random:NextNumber(0, 6), 0.08)
	Shapes.column("Pole", 0.5, 9, base * CFrame.new(0, 4.5, 0), WHITE).Parent = group.Folder
	Shapes.cone("Parasol", 10, 2.4, base * CFrame.new(0, 9.4, 0), color).Parent = group.Folder
	Shapes.block(
		"Towel",
		Vector3.new(4, 0.2, 8),
		base.Rotation + position + Vector3.new(4, 0.1, 0),
		pick(ACCENTS, random:NextInteger(0, 4))
	).Parent =
		group.Folder
end

local function addLifeguardTower(group: Group, position: Vector3)
	local base = CFrame.lookAlong(position, Vector3.zAxis)
	for _, corner in
		{ Vector2.new(-3, -3), Vector2.new(3, -3), Vector2.new(-3, 3), Vector2.new(3, 3) }
	do
		Shapes.block(
			"Leg",
			Vector3.new(0.7, 8, 0.7),
			base * CFrame.new(corner.X, 4, corner.Y),
			WHITE
		).Parent =
			group.Folder
	end
	Shapes.block("TowerDeck", Vector3.new(12, 0.7, 11), base * CFrame.new(0, 8, 0), PLANK).Parent =
		group.Folder
	local front = base * CFrame.new(0, 8.3, -3.6)
	Shapes.block("TowerHouse", Vector3.new(8, 7, 7), front * CFrame.new(0, 3.5, 3.5), WALLS[2]).Parent =
		group.Folder
	Trim.window(group.Folder, front, Vector2.new(0, 4), {
		Width = 5,
		Height = 2.6,
		IsArched = false,
		FrameColor = WHITE,
		GlassColor = GLASS,
	})
	Shapes.block(
		"TowerRoof",
		Vector3.new(11, 0.8, 10.5),
		front * CFrame.new(0, 7.4, 3.2) * CFrame.Angles(math.rad(6), 0, 0),
		pick(ACCENTS, 0)
	).Parent =
		group.Folder
	Shapes.block(
		"TowerRamp",
		Vector3.new(3.6, 0.5, 14),
		base * CFrame.new(6.5, 4.2, -9) * CFrame.Angles(math.rad(-35), 0, 0),
		PLANK_DARK
	).Parent =
		group.Folder
end

local function addBeach(group: Group)
	for _, side in { -1, 1 } do
		for index = 0, 4 do
			addParasol(
				group,
				Vector3.new(
					side * (30 + index % 3 * 28 + random:NextNumber(-4, 4)),
					-0.4,
					114 + index // 3 * 14 + random:NextNumber(-2, 2)
				),
				pick(ACCENTS, index)
			)
		end
	end
	addLifeguardTower(group, Vector3.new(-86, -0.4, 96))
	addLifeguardTower(group, Vector3.new(88, -0.4, 92))
end

-- A strip of plants against the seawall, broken where doors and trails open.
local function addGreenery(group: Group)
	local wall = HillLayout.getRampWidth() / 2 - 1.6
	for _, side in { -1, 1 } do
		local palms = 0
		for distance = 6, HillLayout.RampLength - 6, 4 do
			local isOpen = true
			for _, cubby in HillLayout.getCubbies() do
				local isAtShop = math.abs(distance - cubby.Distance)
					< HillLayout.CubbyHalfLength + 2
				local isAtMouth = false
				for _, mouth in HillLayout.getTrailMouths(cubby) do
					isAtMouth = isAtMouth or math.abs(distance - mouth) < 6
				end
				if cubby.Side == side and (isAtShop or isAtMouth) then
					isOpen = false
				end
			end
			if not isOpen then
				continue
			end
			palms += 1
			local spot = HillLayout.toWorld(side * wall, HillLayout.CurbHeight, distance)
			local home = CFrame.new(spot + Vector3.yAxis * 0.7)
			Shapes.block(
				"Shrub",
				Vector3.new(3, random:NextNumber(2.4, 3.6), 4.6),
				home * CFrame.Angles(0, random:NextNumber(-0.4, 0.4), 0),
				pick(GREENS, palms),
				{ Material = Enum.Material.SmoothPlastic }
			).Parent =
				group.Folder
			if palms % 6 == 0 then
				Shapes.block(
					"Blossom",
					Vector3.new(2.2, 1.6, 2.6),
					home * CFrame.new(-side * 0.6, 1.1, 0.6) * CFrame.Angles(0.2, 0.5, 0.1),
					BOUGAINVILLEA,
					{ Material = Enum.Material.SmoothPlastic }
				).Parent =
					group.Folder
			end
			if palms % 5 == 3 then
				addPalm(group, spot, random:NextNumber(0.85, 1.25))
			end
		end
		-- Tall palms between the two rows of houses wave over the roofs.
		for distance = 14, HillLayout.RampLength, 27 do
			local across = side * (StreetLots.BackAcross - 8 + random:NextNumber(-3, 3))
			if not HillLayout.isNearTrail(across, distance, 3) then
				addPalm(
					group,
					HillLayout.toWorld(across, -0.6, distance),
					random:NextNumber(1.7, 2.3)
				)
			end
		end
	end
end

-- A wide wooden deck built onto one side of the pier, on pilings of its own.
local function addRideDeck(group: Group, side: number, length: number)
	local width = RIDE_DECK_WIDTH
	local x = side * (PIER_WIDTH / 2 + length / 2)
	Shapes.block(
		"RideDeck",
		Vector3.new(length, 1.2, width),
		CFrame.new(x, PIER_HEIGHT - 0.62, RIDE_DECK_Z),
		PLANK,
		{ Material = Enum.Material.WoodPlanks }
	).Parent =
		group.Folder
	for _, edge in { -1, 1 } do
		local z = RIDE_DECK_Z + edge * (width / 2 - 0.8)
		for post = 0, 8 do
			local postX = x + (post / 8 - 0.5) * (length - 2)
			Shapes.column("Piling", 2, 12, CFrame.new(postX, PIER_HEIGHT - 6.6, z), CONCRETE).Parent =
				group.Folder
			Shapes.block(
				"RailPost",
				Vector3.new(0.6, 4.4, 0.6),
				CFrame.new(postX, PIER_HEIGHT + 2.2, z),
				WHITE
			).Parent =
				group.Folder
		end
		for _, height in { 1.6, 3.4 } do
			Shapes.block(
				"Rail",
				Vector3.new(length, 0.4, 0.4),
				CFrame.new(x, PIER_HEIGHT + height, z),
				WHITE
			).Parent =
				group.Folder
		end
	end
end

-- The rides stand on the pier, and everything else stands on the land. Only
-- boats are out on the water.
local function addLandmarks(group: Group)
	addRideDeck(group, 1, 104)
	Landmarks.addFerrisWheel(
		group,
		CFrame.lookAlong(Vector3.new(PIER_WIDTH / 2 + 54, PIER_HEIGHT, RIDE_DECK_Z), -Vector3.zAxis),
		40
	)
	addRideDeck(group, -1, 140)
	Landmarks.addCoaster(
		group,
		Vector3.new(-PIER_WIDTH / 2 - 70, PIER_HEIGHT, RIDE_DECK_Z),
		Vector3.new(124, 42, RIDE_DECK_WIDTH - 12),
		ACCENTS[1]
	)
	-- The lighthouse stands on a headland at the end of the beach.
	Landforms.addHill(
		group,
		Vector3.new(250, -10, 140),
		Vector3.new(190, 44, 170),
		HEADLAND,
		random
	)
	Landmarks.addLighthouse(group, Vector3.new(250, 24, 140), 66, ACCENTS[1])
	Landmarks.addDowntown(group, Vector3.new(0, 92, -760), 560, 290, TOWERS, random)
	Landmarks.addDowntown(group, Vector3.new(-430, 10, -70), 190, 210, TOWERS, random)
	local ground = Landforms.findGround(group, OBSERVATORY.Spot.X, OBSERVATORY.Spot.Z) or 0
	Landmarks.addObservatory(
		group,
		CFrame.lookAlong(OBSERVATORY.Spot + Vector3.yAxis * (ground + 5), Vector3.new(-1, 0, 0.3)),
		1.1
	)
end

-- Green hillside behind the town, and palm groves beside the beach.
local function plantTownAsync(group: Group)
	local hillside = GroundCover.getSpots({
		Spacing = 22,
		CanPlant = function(_x: number, z: number, clearance: number): boolean
			local isAtTop = z < HillLayout.CrestPosition.Z
			return z < 0 and clearance >= (if isAtTop then SUMMIT_CLEARANCE else STREET_CLEARANCE)
		end,
	}, random)
	local groves = GroundCover.getSpots({
		Spacing = 17,
		CanPlant = function(_x: number, z: number, clearance: number): boolean
			return z >= 0 and z < 98 and clearance >= DUNE_CLEARANCE
		end,
	}, random)
	local grass = GroundCover.getSpots({
		Spacing = 12,
		CanPlant = function(_x: number, z: number, clearance: number): boolean
			return z >= 0 and z < 90 and clearance >= DUNE_CLEARANCE
		end,
	}, random)
	GroundCover.addBushes(group, grass, GREENS, random)
	SceneryClientService:PlantTreesAsync(group, {
		{ Spots = groves, IsDetailed = false, Kinds = GROVE_KINDS },
		{
			Spots = hillside,
			IsDetailed = false,
			Scale = 1.35,
			Kinds = HILLSIDE_KINDS,
		},
	})
end

--[[
	Fills a group with a beach town: sea and pier behind the start, shops up the
	hill, and beach houses at the top.
]]
function Module.buildAsync(group: Group)
	Landforms.addRangeAsync(group, HILLS)
	addLandmarks(group)
	SeaScenery.add(group, { Deep = SEA, Shallow = SEA_SHALLOW, Foam = WHITE })
	addGlitter(group)
	AmbientLife.fillBeach(group)
	addPierGate(group)
	addPier(group)
	addBeach(group)
	task.wait()
	addPalms(group)
	addGreenery(group)
	addStreetAsync(group)
	plantTownAsync(group)
	Landforms.plantRangeAsync(group, HILLS, 40, { OBSERVATORY })
	if SceneryClientService:IsOpen(group) then
		addSummitHousesAsync(group)
	end
end

return Module
