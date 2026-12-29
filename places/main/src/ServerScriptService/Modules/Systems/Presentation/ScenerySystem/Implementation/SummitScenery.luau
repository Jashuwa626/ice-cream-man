--!strict

const AmbientLife = require("./AmbientLife")
const GroundCover = require("./GroundCover")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const Landforms = require("./Landforms")
const SceneryClientService = require("../SystemPackage/SceneryClientService")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const Sweets = require("./Sweets")
const TreatBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/TreatBuilder"
)
const TreeBuilder = require("../SystemPackage/TreeBuilder")
const isOverHut = require("./isOverHut")

type Group = SceneryClientService.Group
type Kind = TreeBuilder.Kind

const ROSE = Color3.fromRGB(240, 132, 168)
const MINT = Color3.fromRGB(142, 220, 196)
const LILAC = Color3.fromRGB(182, 156, 232)
const CREAM = Color3.fromRGB(255, 244, 226)
const COCOA = Color3.fromRGB(92, 54, 44)
const CARAMEL = Color3.fromRGB(222, 154, 82)
const MILK = Color3.fromRGB(255, 190, 210)
const FLOSS = { ROSE, Color3.fromRGB(248, 176, 200), LILAC }
const PALETTES: { TreatBuilder.Colors } = {
	{ ROSE, CREAM, COCOA },
	{ MINT, CREAM, ROSE },
	{ LILAC, CREAM, MINT },
	{ CREAM, CARAMEL, COCOA },
}
const GIANTS: { TreatBuilder.Kind } =
	{ "Lollipop", "SoftServe", "Cupcake", "Popsicle", "Sundae", "Macarons", "Lollipop", "Cake" }
-- Chocolate mountains with cream on their peaks.
const MOUNTAINS: Landforms.Look = {
	Drop = 3,
	RidgeFrom = 60,
	RidgeHeight = 300,
	SnowLine = 170,
	RockLine = 70,
	Low = {
		Color3.fromRGB(136, 180, 140),
		Color3.fromRGB(148, 192, 152),
		Color3.fromRGB(126, 170, 134),
	},
	Rock = {
		Color3.fromRGB(110, 70, 62),
		Color3.fromRGB(94, 58, 54),
		Color3.fromRGB(126, 82, 70),
	},
	Seed = 8,
	SeaZ = math.huge,
}
const STREAM_ACROSS = 82
const STREAM_WIDTH = 13
const RAINBOW = { ROSE, Color3.fromRGB(255, 196, 124), Color3.fromRGB(255, 238, 158), MINT, LILAC }
const RAINBOW_STEPS = 16
const GIANTS_PER_FRAME = 2

local Module = {}

local random = Random.new(44)

local function isBlocked(x: number, z: number, clearance: number): boolean
	local distance = -z / math.cos(HillLayout.SlopeAngle)
	return isOverHut(x, distance, clearance)
		or HillLayout.isNearTrail(x, distance, math.min(clearance, 5))
		or math.abs(math.abs(x) - STREAM_ACROSS) < STREAM_WIDTH / 2 + clearance / 2
end

-- A stream of strawberry milk down each side of the hill, with foam along it.
local function addStreams(group: Group)
	for _, side in { -1, 1 } do
		const STEP = 27
		for distance = 0, HillLayout.RampLength - STEP, STEP do
			local bend = math.sin(distance * 0.02 + side) * 3
			local middle = HillLayout.HillCFrame
				* CFrame.new(side * STREAM_ACROSS + bend, -0.1, -distance - STEP / 2)
			local milk = Shapes.block(
				"Milk",
				Vector3.new(STREAM_WIDTH, 1, STEP + 1),
				middle,
				MILK,
				{ Material = Enum.Material.Glass }
			)
			milk.Reflectance = 0.08
			milk.Parent = group.Folder
			for _, edge in { -1, 1 } do
				Shapes.block(
					"Foam",
					Vector3.new(2.4, 1.6, STEP + 1.4),
					middle * CFrame.new(edge * STREAM_WIDTH / 2, 0, 0) * CFrame.Angles(0, 0.05, 0),
					CREAM
				).Parent =
					group.Folder
			end
		end
	end
end

local function addRainbow(group: Group, center: CFrame, radius: number)
	for band, color in RAINBOW do
		local reach = radius - band * 7
		for step = 1, RAINBOW_STEPS do
			local angle = (step - 0.5) / RAINBOW_STEPS * math.pi
			local arc = Shapes.block(
				"Rainbow",
				Vector3.new(7, reach * math.pi / RAINBOW_STEPS * 1.03, 2),
				center
					* CFrame.new(math.cos(angle) * reach, math.sin(angle) * reach, 0)
					* CFrame.Angles(0, 0, angle),
				color,
				{ Transparency = 0.45 }
			)
			arc.CastShadow = false
			arc.Parent = group.Folder
		end
	end
end

-- Treats as tall as trees stand among the blossoms.
local function addGiantsAsync(group: Group)
	local spots = GroundCover.getSpots({
		Spacing = 44,
		CanPlant = function(x: number, z: number, clearance: number): boolean
			return clearance >= 26 and clearance < 110 and not isBlocked(x, z, 12)
		end,
	}, random)
	for index, spot in spots do
		local toRoad = Vector3.new(-math.sign(spot.X), 0, 0.6)
		TreatBuilder.build(
			group.Folder,
			CFrame.lookAlong(spot, toRoad),
			random:NextNumber(3, 4.6),
			GIANTS[index % #GIANTS + 1],
			PALETTES[index % #PALETTES + 1]
		)
		if index % GIANTS_PER_FRAME == 0 then
			task.wait()
			if not SceneryClientService:IsOpen(group) then
				return
			end
		end
	end
end

local function planTrees(
	from: number,
	to: number,
	spacing: number,
	scale: number,
	kinds: { Kind }
): SceneryClientService.TreeRow
	local spots = GroundCover.getSpots({
		Spacing = spacing,
		CanPlant = function(x: number, z: number, clearance: number): boolean
			local distance = -z / math.cos(HillLayout.SlopeAngle)
			return clearance >= from
				and clearance < to
				and not isBlocked(x, z, 9)
				and not Sweets.isNearScoop(x, distance)
		end,
	}, random)
	return { Spots = spots, IsDetailed = from < 30, Scale = scale, Kinds = kinds }
end

--[[
	Fills a group with the land of ice cream around the summit.
]]
function Module.buildAsync(group: Group)
	AmbientLife.fillForest(group)
	addStreams(group)
	addRainbow(group, CFrame.new(-190, 40, -330) * CFrame.Angles(0, 0.45, 0), 190)
	local brush = GroundCover.getSpots({
		Spacing = 13,
		CanPlant = function(x: number, z: number, clearance: number): boolean
			return clearance >= 7 and clearance < 40 and not isBlocked(x, z, 4)
		end,
	}, random)
	GroundCover.addBushes(group, brush, FLOSS, random)
	Landforms.addRangeAsync(group, MOUNTAINS)
	addGiantsAsync(group)
	if not SceneryClientService:IsOpen(group) then
		return
	end
	SceneryClientService:PlantTreesAsync(group, {
		planTrees(9, 30, 15, 1, { "Blossom", "Oak", "Blossom", "Bare" }),
		planTrees(30, 90, 23, 1.3, { "Blossom", "Fir", "Oak", "Blossom" }),
		planTrees(90, math.huge, 30, 1.6, { "Fir", "Blossom", "Fir", "Bare" }),
	})
end

return Module
