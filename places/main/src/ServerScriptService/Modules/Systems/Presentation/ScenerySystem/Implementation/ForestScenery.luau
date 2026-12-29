--!strict

const AmbientLife = require("./AmbientLife")
const GroundCover = require("./GroundCover")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const Landforms = require("./Landforms")
const Landmarks = require("./Landmarks")
const SceneryClientService = require("../SystemPackage/SceneryClientService")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const Sweets = require("./Sweets")
const TreeBuilder = require("../SystemPackage/TreeBuilder")
const isOverHut = require("./isOverHut")

type Group = SceneryClientService.Group
type Kind = TreeBuilder.Kind

-- Mostly evergreens. The odd birch is the only warm color in the wood, so the
-- road, the players, and the truck are what stands out.
const NEAR_KINDS: { Kind } = { "Pine", "Pine", "Pine", "Fir", "Blossom", "Blossom", "Oak", "Birch" }
const FAR_KINDS: { Kind } = { "Pine", "Pine", "Fir", "Fir", "Fir" }
const BRUSH_COLORS = { TreeBuilder.Leaves[1], TreeBuilder.Leaves[2], Color3.fromRGB(132, 150, 74) }
const HEDGE_COLORS = { TreeBuilder.Leaves[1], TreeBuilder.Leaves[2], TreeBuilder.Leaves[1] }
const STONES = {
	Color3.fromRGB(128, 126, 122),
	Color3.fromRGB(110, 110, 110),
	Color3.fromRGB(142, 136, 126),
}

const MOUNTAINS: Landforms.Look = {
	Drop = 3,
	RidgeFrom = 60,
	RidgeHeight = 330,
	SnowLine = 240,
	RockLine = 175,
	Low = {
		Color3.fromRGB(116, 146, 86),
		Color3.fromRGB(128, 154, 92),
		Color3.fromRGB(104, 136, 82),
	},
	Rock = {
		Color3.fromRGB(158, 160, 166),
		Color3.fromRGB(142, 145, 154),
		Color3.fromRGB(172, 170, 168),
	},
	Seed = 21,
	SeaZ = math.huge,
}

-- Studs from the playable ground.
const HIDDEN_TRUNKS_FROM = 56

type RowPlan = { Across: number, Spacing: number }

const ROW_PLANS: { RowPlan } = {
	{ Across = 45, Spacing = 11 },
	{ Across = 56, Spacing = 12 },
}

const CASTLE: Landforms.Clearing = { Spot = Vector3.new(-330, 0, -430), Reach = 100 }

local Module = {}

local random = Random.new(21)

local function jitter(amount: number): number
	return random:NextNumber(-amount, amount)
end

-- Keeps havens and the trails behind them clear.
local function isBlocked(x: number, z: number, clearance: number): boolean
	local distance = -z / math.cos(HillLayout.SlopeAngle)
	return isOverHut(x, distance, clearance)
		or HillLayout.isNearTrail(x, distance, math.min(clearance, 5))
end

local function planRoadRow(plan: RowPlan): SceneryClientService.TreeRow
	local spots: { Vector3 } = {}
	for _, side in { -1, 1 } do
		for distance = 8, HillLayout.RampLength, plan.Spacing do
			local across = side * (plan.Across + jitter(2.5))
			local along = distance + jitter(3)
			if
				not isOverHut(across, along, 7)
				and not HillLayout.isNearTrail(across, along, 4)
				and not Sweets.isNearScoop(across, along)
			then
				table.insert(spots, HillLayout.toWorld(across, -0.6, along))
			end
		end
	end
	return { Spots = spots, IsDetailed = true, Kinds = NEAR_KINDS }
end

-- Trees around the flat base and summit: beside them, and across the far end.
local function planFlatRow(
	halfWidth: number,
	near: number,
	far: number,
	height: number,
	depth: number
): SceneryClientService.TreeRow
	local spots: { Vector3 } = {}
	local outward = math.sign(far - near)
	local across = halfWidth + 10 + depth * 13
	for _, side in { -1, 1 } do
		for z = near + outward * 8, far + outward * (10 + depth * 13), outward * 13 do
			table.insert(spots, Vector3.new(side * (across + jitter(2.5)), height, z + jitter(3)))
		end
	end
	for x = -across + 13, across - 13, 13 do
		table.insert(
			spots,
			Vector3.new(x + jitter(3), height, far + outward * (10 + depth * 13) + jitter(2.5))
		)
	end
	return { Spots = spots, IsDetailed = depth == 0, Kinds = NEAR_KINDS }
end

-- Dead trees watch over the castle's banks.
local function planCastleRow(): SceneryClientService.TreeRow
	local crest = HillLayout.CrestPosition
	local spots: { Vector3 } = {}
	for _, side in { -1, 1 } do
		for back = 4, HillLayout.SummitDepth, 24 do
			table.insert(
				spots,
				crest
					+ Vector3.new(
						side * (HillLayout.CastleHalfWidth + 1 + jitter(1.5)),
						-0.6,
						-back
					)
			)
		end
	end
	return { Spots = spots, IsDetailed = true, Kinds = { "Bare" }, Scale = 1.3 }
end

-- Everything behind the first rows, out to the edge of the ground.
local function planFill(
	from: number,
	to: number,
	spacing: number,
	scale: number
): SceneryClientService.TreeRow
	local spots = GroundCover.getSpots({
		Spacing = spacing,
		CanPlant = function(x: number, z: number, clearance: number): boolean
			return clearance >= from and clearance < to and not isBlocked(x, z, 9)
		end,
	}, random)
	return {
		Spots = spots,
		IsDetailed = false,
		IsFar = from >= HIDDEN_TRUNKS_FROM,
		Scale = scale,
		Kinds = FAR_KINDS,
	}
end

local function addUndergrowth(group: Group)
	local brush = GroundCover.getSpots({
		Spacing = 10,
		CanPlant = function(x: number, z: number, clearance: number): boolean
			return clearance >= 7 and clearance < 40 and not isBlocked(x, z, 4)
		end,
	}, random)
	GroundCover.addBushes(group, brush, BRUSH_COLORS, random)
	-- Boulders break up the brush, half sunk so they look like they belong.
	local boulders = GroundCover.getSpots({
		Spacing = 27,
		CanPlant = function(x: number, z: number, clearance: number): boolean
			return clearance >= 7 and clearance < 44 and not isBlocked(x, z, 5)
		end,
	}, random)
	for index, spot in boulders do
		local size = random:NextNumber(3.5, 7.5)
		Shapes.block(
			"Boulder",
			Vector3.new(size * 1.25, size, size),
			CFrame.new(spot + Vector3.yAxis * size * 0.28)
				* CFrame.Angles(jitter(0.5), random:NextNumber(0, 6), jitter(0.5)),
			STONES[index % #STONES + 1],
			{ Material = Enum.Material.Slate }
		).Parent =
			group.Folder
	end
end

local function addLandmarks(group: Group)
	local facing = Vector3.new(1, 0, 0.6).Unit
	-- Level with the land at its gate, so the doorway meets the grass.
	local gate = CASTLE.Spot + facing * 36
	local ground = Landforms.findGround(group, gate.X, gate.Z) or 0
	Landmarks.addCastle(group, CFrame.lookAlong(CASTLE.Spot + Vector3.yAxis * ground, facing), 1.35)
	Landmarks.addViaduct(group, Vector3.new(-420, 80, 400), Vector3.new(420, 80, 400), 120)
end

--[[
	Fills a group with the mountain forest around the hill.
]]
function Module.buildAsync(group: Group)
	AmbientLife.fillForest(group)
	local rows: { SceneryClientService.TreeRow } = {}
	for _, plan in ROW_PLANS do
		table.insert(rows, planRoadRow(plan))
	end
	local crest = HillLayout.CrestPosition
	for depth = 0, 1 do
		table.insert(
			rows,
			planFlatRow(HillLayout.BaseHalfWidth, 0, HillLayout.BaseLength, -0.6, depth)
		)
		table.insert(
			rows,
			planFlatRow(
				HillLayout.CastleHalfWidth,
				crest.Z,
				crest.Z - HillLayout.CastleDepth,
				crest.Y - 0.6,
				depth
			)
		)
	end
	table.insert(rows, planCastleRow())
	table.insert(rows, planFill(32, HIDDEN_TRUNKS_FROM, 14, 1.1))
	table.insert(rows, planFill(HIDDEN_TRUNKS_FROM, 80, 14, 1.15))
	table.insert(rows, planFill(80, math.huge, 17, 1.45))
	addUndergrowth(group)
	Landforms.addRangeAsync(group, MOUNTAINS)
	addLandmarks(group)
	SceneryClientService:PlantTreesAsync(group, rows)
	Landforms.plantRangeAsync(group, MOUNTAINS, 21, { CASTLE })
end

Module.HedgeColors = HEDGE_COLORS
Module.BrushColors = BRUSH_COLORS

return Module
