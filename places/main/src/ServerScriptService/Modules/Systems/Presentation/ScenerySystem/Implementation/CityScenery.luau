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
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")
const TreeBuilder = require("../SystemPackage/TreeBuilder")

type Group = SceneryClientService.Group

const CREAM = Color3.fromRGB(222, 214, 198)
const IRON = Color3.fromRGB(62, 78, 82)
const LAMP = Color3.fromRGB(255, 232, 170)
const QUAY = Color3.fromRGB(142, 138, 132)
const PLANK = Color3.fromRGB(118, 98, 80)
const FLAT_ROOF = Color3.fromRGB(134, 132, 128)
const SEAL = Color3.fromRGB(122, 104, 98)
const BRIDGE = Color3.fromRGB(164, 68, 50)
const GLASS = Color3.fromRGB(78, 98, 112)
-- Weathered paint. Doors and roofs carry the color, not whole walls.
const WALLS = {
	Color3.fromRGB(150, 164, 160),
	Color3.fromRGB(206, 188, 156),
	Color3.fromRGB(176, 142, 130),
	Color3.fromRGB(148, 150, 166),
	Color3.fromRGB(214, 206, 190),
	Color3.fromRGB(132, 148, 164),
	Color3.fromRGB(160, 168, 144),
}
const ROOFS = {
	Color3.fromRGB(84, 70, 72),
	Color3.fromRGB(62, 80, 98),
	Color3.fromRGB(122, 70, 58),
	Color3.fromRGB(70, 90, 80),
	Color3.fromRGB(78, 76, 88),
}
const TOWERS = {
	Color3.fromRGB(178, 176, 172),
	Color3.fromRGB(140, 150, 162),
	Color3.fromRGB(168, 152, 138),
	Color3.fromRGB(122, 134, 150),
	Color3.fromRGB(192, 186, 176),
}
const HILLS: Landforms.Look = {
	Drop = 13,
	RidgeFrom = 130,
	RidgeHeight = 210,
	SnowLine = math.huge,
	RockLine = 230,
	Low = {
		Color3.fromRGB(136, 154, 106),
		Color3.fromRGB(154, 164, 112),
		Color3.fromRGB(120, 142, 102),
	},
	Rock = { Color3.fromRGB(158, 154, 150), Color3.fromRGB(144, 142, 142) },
	Seed = 41,
	SeaZ = 110,
}
const LANTERNS = { Color3.fromRGB(164, 58, 48), Color3.fromRGB(222, 206, 176) }
const SIGNS = {
	"Hilltop Hats",
	"Sock Drawer",
	"Bay Bagels",
	"The Tea Kettle",
	"Kite Corner",
	"Noodle Nook",
	"Fern & Feather",
	"Uphill Shoes",
	"Mister Muffin",
	"Clock Doctor",
}

const LAST_SHOP_DISTANCE = 250
-- Past the back row of houses, at the sides of the hill and at the top.
const STREET_CLEARANCE = 88
const YARD_TREE_SPACING = 11
const SUMMIT_CLEARANCE = 36
const BASE_CLEARANCE = 26
const BLOCK_SPACING = 31
const FAR_BLOCKS_REACH = 270
const FAR_BLOCK_SPACING = 54
-- Blocks climb the hills this far, then leave the tops green.
const HIGHEST_BLOCK = 70
const QUAY_FROM = 84
-- Lanterns hang over the top of the driver's camera, even where the wire sags.
const WIRE_HEIGHT = 42
const TREE_KINDS: { TreeBuilder.Kind } = { "Oak", "Birch", "Cypress" }

local Module = {}

local random = Random.new(41)

local function pick<T>(list: { T }, index: number): T
	return list[index % #list + 1]
end

local function planBuilding(index: number, front: CFrame, width: number, isShop: boolean)
	return {
		Front = front,
		Width = width,
		Floors = 2 + (index * 5) % 3,
		Kind = if isShop then "Shop" else "House",
		Wall = pick(WALLS, index * 3),
		Trim = CREAM,
		Accent = pick(ROOFS, index * 2),
		Sign = if isShop then pick(SIGNS, index) else nil,
		Roof = if index % 4 == 1 then "Flat" else "Gable",
		HasBay = index % 3 ~= 1,
		WallMaterial = if index % 3 == 0 then Enum.Material.Brick else Enum.Material.WoodPlanks,
	} :: BuildingBuilder.BuildingPlan
end

local function addStreetAsync(group: Group)
	local index = 0
	for _, side in { -1, 1 } do
		for _, lot in StreetLots.getFree(side) do
			index += 1
			if not SceneryClientService:IsOpen(group) then
				return
			end
			local plan = planBuilding(
				index,
				StreetLots.getFront(side, StreetLots.FrontAcross, lot.Distance, lot.Width),
				lot.Width,
				lot.Distance < LAST_SHOP_DISTANCE
			)
			plan.DoorSide = side
			BuildingBuilder.build(plan, group.Folder)
			task.wait()
		end
		for distance = 16, HillLayout.RampLength, StreetLots.LotLength do
			index += 1
			if not SceneryClientService:IsOpen(group) then
				return
			end
			local behind = planBuilding(
				index,
				StreetLots.getFront(side, StreetLots.BackAcross, distance, StreetLots.LotWidth),
				StreetLots.LotWidth,
				false
			)
			behind.IsBackdrop = true
			behind.Floors = 4 + index % 3
			BuildingBuilder.build(behind, group.Folder)
			task.wait()
		end
	end
end

local function addSummitHousesAsync(group: Group)
	local crest = HillLayout.CrestPosition - Vector3.yAxis * 0.4
	local half = HillLayout.SummitWidth / 2 + 6
	local back = crest - Vector3.zAxis * (HillLayout.SummitDepth + 8)
	local width = StreetLots.LotWidth
	for index = -2, 2 do
		local spot = back + Vector3.xAxis * index * StreetLots.LotLength
		BuildingBuilder.build(
			planBuilding(index + 62, CFrame.lookAlong(spot, Vector3.zAxis), width, false),
			group.Folder
		)
	end
	for _, side in { -1, 1 } do
		for index = 0, 2 do
			local spot = crest + Vector3.new(side * half, 0, -20 - index * StreetLots.LotLength)
			BuildingBuilder.build(
				planBuilding(
					index + side * 4 + 80,
					CFrame.lookAlong(spot, Vector3.xAxis * -side),
					width,
					false
				),
				group.Folder
			)
			task.wait()
		end
	end
end

-- A house seen only over other roofs: a box, a pointed roof, and two rows of
-- windows.
local function addBlockHouse(
	group: Group,
	spot: Vector3,
	width: number,
	height: number,
	index: number
)
	local turn = if index % 2 == 0 then 0 else math.pi / 2
	local base = CFrame.new(spot) * CFrame.Angles(0, turn, 0)
	local function add(part: Part)
		part.CastShadow = false
		part.Parent = group.Folder
	end
	local depth = width * 0.86
	add(
		Shapes.block(
			"BlockHouse",
			Vector3.new(width, height + 20, depth),
			base * CFrame.new(0, height / 2 - 10, 0),
			pick(WALLS, index * 3),
			{ Material = Enum.Material.Plaster }
		)
	)
	for row = 1, 2 do
		add(
			Shapes.block(
				"BlockWindows",
				Vector3.new(width + 0.5, height * 0.15, depth + 0.5),
				base * CFrame.new(0, height * (row * 0.36 + 0.02), 0),
				GLASS
			)
		)
	end
	if index % 4 == 0 then
		add(
			Shapes.block(
				"BlockRoof",
				Vector3.new(width + 2, 2, depth + 2),
				base * CFrame.new(0, height + 1, 0),
				FLAT_ROOF
			)
		)
		return
	end
	for _, side in { -1, 1 } do
		local wedge = Instance.new("WedgePart")
		wedge.Name = "BlockRoof"
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.CanQuery = false
		wedge.CanTouch = false
		wedge.CastShadow = false
		wedge.Material = Enum.Material.Slate
		wedge.Color = pick(ROOFS, index)
		wedge.Size = Vector3.new(depth + 2, width * 0.34, width / 2 + 1)
		wedge.CFrame = base
			* CFrame.new(side * (width / 4 + 0.5), height + width * 0.17, 0)
			* CFrame.Angles(0, -side * math.pi / 2, 0)
		wedge.Parent = group.Folder
	end
end

-- Roof after roof over all the ground no street reaches, then bigger blocks out
-- to the hills.
local function addRooftopsAsync(group: Group)
	local spots = GroundCover.getSpots({
		Spacing = BLOCK_SPACING,
		CanPlant = function(_x: number, z: number, clearance: number): boolean
			if z > QUAY_FROM - 12 then
				return false
			elseif z >= 0 then
				return clearance >= BASE_CLEARANCE
			end
			local isAtTop = z < HillLayout.CrestPosition.Z
			return clearance >= (if isAtTop then SUMMIT_CLEARANCE else STREET_CLEARANCE)
		end,
	}, random)
	for index, spot in spots do
		if not SceneryClientService:IsOpen(group) then
			return
		end
		addBlockHouse(group, spot, BLOCK_SPACING * 0.84, random:NextNumber(24, 50), index)
		if index % 20 == 0 then
			task.wait()
		end
	end

	local index = 0
	local reachX = GroundCover.HalfWidth + FAR_BLOCKS_REACH
	for z = GroundCover.FarZ - FAR_BLOCKS_REACH, QUAY_FROM - 30, FAR_BLOCK_SPACING do
		for x = -reachX, reachX, FAR_BLOCK_SPACING do
			local isOutside = math.abs(x) > GroundCover.HalfWidth + 20 or z < GroundCover.FarZ - 20
			if not isOutside then
				continue
			end
			index += 1
			local height = random:NextNumber(34, 74)
			local foot = GroundCover.getGroundHeight(z) - 12
			local land = Landforms.findGround(group, x, z)
			if land and land > foot + HIGHEST_BLOCK then
				continue
			end
			addBlockHouse(
				group,
				Vector3.new(x, math.max(foot, (land or foot) - 6), z),
				FAR_BLOCK_SPACING * 0.92,
				height,
				index * 3 + 1
			)
			if index % 20 == 0 then
				task.wait()
				if not SceneryClientService:IsOpen(group) then
					return
				end
			end
		end
	end
end

local function addStreetLamp(group: Group, spot: CFrame)
	local function add(part: Part)
		part.Parent = group.Folder
	end
	add(Shapes.column("LampFoot", 1.5, 1.6, spot * CFrame.new(0, 0.8, 0), IRON))
	add(Shapes.column("LampPost", 0.6, 12, spot * CFrame.new(0, 6, 0), IRON))
	for _, side in { -1, 1 } do
		add(
			Shapes.block(
				"LampArm",
				Vector3.new(2.6, 0.4, 0.4),
				spot * CFrame.new(side, 11.4, 0),
				IRON
			)
		)
		add(
			Shapes.block(
				"LampGlass",
				Vector3.new(1.1, 1.5, 1.1),
				spot * CFrame.new(side * 2.1, 12.1, 0),
				LAMP,
				{ Material = Enum.Material.Neon }
			)
		)
	end
	add(Shapes.block("LampTop", Vector3.new(0.7, 1, 0.7), spot * CFrame.new(0, 12.4, 0), IRON))
end

-- Lamps along both curbs, wires over the tracks, and paper lanterns on each wire.
local function addStreetFurniture(group: Group)
	local curb = HillLayout.getRoadWidth() / 2 + 1.7
	for _, cubby in HillLayout.getCubbies() do
		for _, offset in { -15, 15 } do
			local lamp = HillLayout.toWorld(
				-cubby.Side * curb,
				HillLayout.CurbHeight,
				cubby.Distance + offset
			)
			addStreetLamp(group, CFrame.new(lamp) * CFrame.Angles(0, math.pi / 2, 0))
		end
		local reach = HillLayout.getRampWidth() / 2 + 2
		local distance = cubby.Distance + 16
		local lanterns = 8
		for lantern = 0, lanterns do
			local share = lantern / lanterns * 2 - 1
			local spot =
				HillLayout.toWorld(share * reach, WIRE_HEIGHT - (1 - share * share) * 4, distance)
			if lantern < lanterns then
				local nextShare = (lantern + 1) / lanterns * 2 - 1
				local after = HillLayout.toWorld(
					nextShare * reach,
					WIRE_HEIGHT - (1 - nextShare * nextShare) * 4,
					distance
				)
				Shapes.block(
					"Wire",
					Vector3.new(0.16, 0.16, (after - spot).Magnitude + 0.1),
					CFrame.lookAt((spot + after) / 2, after),
					IRON
				).Parent =
					group.Folder
			end
			if lantern > 0 and lantern < lanterns then
				local paper = Shapes.puff(
					"Lantern",
					Vector3.new(1.8, 2.1, 1.8),
					CFrame.new(spot - Vector3.yAxis * 1.2),
					pick(LANTERNS, lantern)
				)
				paper.CastShadow = false
				paper.Parent = group.Folder
			end
		end
	end
end

local function plantStreetTreesAsync(group: Group)
	local spots: { Vector3 } = {}
	for _, cubby in HillLayout.getCubbies() do
		local across = -cubby.Side * (HillLayout.getRoadWidth() / 2 + 2)
		table.insert(
			spots,
			HillLayout.toWorld(across, HillLayout.CurbHeight - 0.4, cubby.Distance - 6)
		)
	end
	local corners = {
		Vector3.new(-62, -0.4, 16),
		Vector3.new(62, -0.4, 16),
		Vector3.new(-64, -0.4, 58),
		Vector3.new(64, -0.4, 58),
	}
	for _, corner in corners do
		table.insert(spots, corner)
	end
	-- Backyard trees fill the ground the trails leave free behind the houses.
	for _, side in { -1, 1 } do
		for distance = 12, HillLayout.RampLength, YARD_TREE_SPACING do
			local across = side * random:NextNumber(64, 82)
			if not HillLayout.isNearTrail(across, distance, 4) then
				table.insert(spots, HillLayout.toWorld(across, -0.6, distance))
			end
		end
	end
	SceneryClientService:PlantTreesAsync(group, {
		{ Spots = spots, IsDetailed = true, Scale = 0.62, Kinds = TREE_KINDS },
	})
end

local function addSeal(group: Group, spot: CFrame, scale: number)
	local function add(offset: CFrame, size: Vector3, color: Color3)
		Shapes.puff("Seal", size * scale, spot * (offset.Rotation + offset.Position * scale), color).Parent =
			group.Folder
	end
	add(CFrame.new(0, 1.1, 0) * CFrame.Angles(0.3, 0, 0), Vector3.new(2.4, 2.2, 5.4), SEAL)
	add(CFrame.new(0, 2.7, -1.9), Vector3.new(1.8, 1.7, 1.9), SEAL)
	add(CFrame.new(0, 2.4, -2.7), Vector3.new(1, 0.7, 0.8), SEAL:Lerp(CREAM, 0.5))
	add(CFrame.new(0, 2.6, -3.1), Vector3.one * 0.32, IRON)
	add(CFrame.new(0, 0.6, 3), Vector3.new(2.6, 0.5, 1.4), SEAL)
	for _, side in { -1, 1 } do
		add(CFrame.new(side * 0.45, 3, -2.7), Vector3.one * 0.3, IRON)
		add(
			CFrame.new(side * 1.5, 0.6, -0.8) * CFrame.Angles(0, 0, side * -0.3),
			Vector3.new(1.7, 0.4, 0.9),
			SEAL
		)
	end
end

-- The waterfront behind the start: a quay, two piers of sheds, and docks full of
-- napping seals.
local function addWharf(group: Group)
	local function addBlock(name: string, position: Vector3, size: Vector3, color: Color3)
		Shapes.block(name, size, CFrame.new(position), color, {
			Material = if color == PLANK then Enum.Material.WoodPlanks else Enum.Material.Concrete,
		}).Parent =
			group.Folder
	end
	addBlock("Quay", Vector3.new(0, -1.1, 113), Vector3.new(2200, 1.5, 62), QUAY)
	-- The wheel turns on a deck between the quay and the right-hand pier.
	addBlock("Pier", Vector3.new(166, 0.98, 171), Vector3.new(104, 2, 62), PLANK)
	for _, side in { -1, 1 } do
		local x = side * 92
		addBlock("Pier", Vector3.new(x, 1, 205), Vector3.new(44, 2, 170), PLANK)
		for post = 0, 8 do
			for _, edge in { -1, 1 } do
				Shapes.column(
					"Piling",
					2.4,
					9,
					CFrame.new(x + edge * 22, 1, 128 + post * 19),
					PLANK:Lerp(IRON, 0.4)
				).Parent =
					group.Folder
			end
		end
		for shed = 0, 2 do
			local front = CFrame.lookAlong(
				Vector3.new(x - side * 11, 1.9, 146 + shed * 44),
				Vector3.xAxis * -side
			)
			local plan = planBuilding(shed + (if side == 1 then 3 else 7), front, 34, true)
			plan.Floors = 1
			plan.HasBay = false
			plan.Roof = "Gable"
			BuildingBuilder.build(plan, group.Folder)
		end
		for dock = 0, 3 do
			local spot = Vector3.new(side * (30 + dock % 2 * 20), 0.5, 160 + dock * 17)
			addBlock("Dock", spot, Vector3.new(14, 1, 11), PLANK)
			for seal = 0, 1 do
				addSeal(
					group,
					CFrame.new(spot + Vector3.new(seal * 6 - 3, 0.5, 0))
						* CFrame.Angles(0, random:NextNumber(0, 6), 0),
					random:NextNumber(0.9, 1.25)
				)
			end
		end
	end
	-- A wharf sign between the piers, to read from the hill and the water.
	local sign = CFrame.lookAlong(Vector3.new(0, 0, 126), -Vector3.zAxis)
	for _, side in { -1, 1 } do
		Shapes.column("SignPost", 1.6, 26, sign * CFrame.new(side * 11, 13, 0), IRON).Parent =
			group.Folder
	end
	for _, turn in { 0, math.pi } do
		Trim.sign(
			group.Folder,
			sign * CFrame.Angles(0, turn, 0),
			Vector2.new(0, 22),
			Vector2.new(26, 7),
			"SLEEPY SEAL WHARF",
			BRIDGE,
			CREAM
		)
	end
end

local function addHorizon(group: Group)
	local ground = GroundCover.getGroundHeight
	-- Headlands for both ends of the bridge to land on.
	for _, side in { -1, 1 } do
		Landforms.addHill(
			group,
			Vector3.new(side * 740, -8, 760),
			Vector3.new(520, 150, 420),
			HILLS,
			random
		)
	end
	Landmarks.addBridge(group, Vector3.new(-600, 52, 720), Vector3.new(600, 52, 720), 165, BRIDGE)
	-- At the end of a wharf pier, not alone on the water.
	Landmarks.addLighthouse(group, Vector3.new(-92, -4, 316), 60, BRIDGE)
	Landmarks.addDowntown(group, Vector3.new(0, 96, -790), 520, 300, TOWERS, random)
	Landmarks.addDowntown(
		group,
		Vector3.new(-430, ground(-250) - 12, -190),
		230,
		230,
		TOWERS,
		random
	)
	Landmarks.addDowntown(group, Vector3.new(440, ground(-60) - 12, -40), 200, 190, TOWERS, random)
	local mastFoot = Landforms.findFooting(group, 420, -470, 44) or ground(-470)
	Landmarks.addRadioTower(group, Vector3.new(420, mastFoot, -470), 270, BRIDGE)
	-- One slim round tower on a green hill of its own.
	Landforms.addHill(
		group,
		Vector3.new(-330, ground(-500) - 14, -520),
		Vector3.new(270, 100, 270),
		HILLS,
		random
	)
	Landmarks.addTower(
		group,
		Vector3.new(-330, ground(-500) + 78, -520),
		Vector3.new(30, 92, 30),
		"Round",
		CREAM
	)
	Landmarks.addFerrisWheel(group, CFrame.lookAlong(Vector3.new(170, 2, 176), -Vector3.zAxis), 40)
end

--[[
	Fills a group with a city on hills: painted houses up the street, rooftops as
	far as the high-rises, and a bridge over the bay behind the start.
]]
function Module.buildAsync(group: Group)
	Landforms.addRangeAsync(group, HILLS)
	addHorizon(group)
	SeaScenery.add(group, {
		Deep = Color3.fromRGB(48, 82, 100),
		Shallow = Color3.fromRGB(88, 120, 128),
		Foam = CREAM,
	})
	AmbientLife.fillBeach(group)
	addWharf(group)
	task.wait()
	addStreetFurniture(group)
	addStreetAsync(group)
	if not SceneryClientService:IsOpen(group) then
		return
	end
	addSummitHousesAsync(group)
	addRooftopsAsync(group)
	plantStreetTreesAsync(group)
	Landforms.plantRangeAsync(group, HILLS, 42)
end

return Module
