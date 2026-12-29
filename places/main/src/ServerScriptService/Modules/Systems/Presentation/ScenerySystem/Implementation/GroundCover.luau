--!strict

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const SceneryClientService = require("../SystemPackage/SceneryClientService")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Group = SceneryClientService.Group

export type Fill = {
	Spacing: number,
	-- Clearance is how far a spot is from the ground players use.
	CanPlant: (x: number, z: number, clearance: number) -> boolean,
}

const CREST = HillLayout.CrestPosition
const SINK = 0.6

local Module = {}

-- How far the ground reaches, just inside its edges.
Module.HalfWidth = 217
Module.NearZ = 262
Module.FarZ = CREST.Z - HillLayout.CastleDepth - 13

-- How far a spot is outside a box on the ground.
local function getDistance(x: number, z: number, halfWidth: number, from: number, to: number)
	local across = math.max(math.abs(x) - halfWidth, 0)
	local along = math.max(from - z, z - to, 0)
	return math.sqrt(across * across + along * along)
end

local function getClearance(x: number, z: number): number
	return math.min(
		getDistance(x, z, HillLayout.BaseHalfWidth, 0, HillLayout.BaseLength),
		getDistance(x, z, HillLayout.getRampWidth() / 2, CREST.Z, 0),
		getDistance(x, z, HillLayout.CastleHalfWidth, CREST.Z - HillLayout.CastleDepth, CREST.Z)
	)
end

--[[
	Returns how high the ground beside the road is.
]]
function Module.getGroundHeight(z: number): number
	return math.clamp(-z * math.tan(HillLayout.SlopeAngle), 0, CREST.Y)
end

--[[
	Returns jittered spots that cover all the ground a fill may plant on.
]]
function Module.getSpots(fill: Fill, random: Random): { Vector3 }
	local spots: { Vector3 } = {}
	local spacing = fill.Spacing
	local isOddRow = false
	for z = Module.FarZ, Module.NearZ, spacing * 0.87 do
		isOddRow = not isOddRow
		for x = -Module.HalfWidth + (if isOddRow then spacing / 2 else 0), Module.HalfWidth, spacing do
			local plantX = x + random:NextNumber(-0.22, 0.22) * spacing
			local plantZ = z + random:NextNumber(-0.22, 0.22) * spacing
			if fill.CanPlant(plantX, plantZ, getClearance(plantX, plantZ)) then
				table.insert(
					spots,
					Vector3.new(plantX, Module.getGroundHeight(plantZ) - SINK, plantZ)
				)
			end
		end
	end
	return spots
end

--[[
	Covers the gaps between trunks near the road with low, square-cut brush.
]]
function Module.addBushes(group: Group, spots: { Vector3 }, colors: { Color3 }, random: Random)
	for _, spot in spots do
		local width = random:NextNumber(4, 7.5)
		Shapes.block(
			"Brush",
			Vector3.new(width, random:NextNumber(2.4, 4.4), width * 0.8),
			CFrame.new(spot + Vector3.yAxis * 1.2)
				* CFrame.Angles(
					random:NextNumber(-0.2, 0.2),
					random:NextNumber(0, 6),
					random:NextNumber(-0.2, 0.2)
				),
			colors[random:NextInteger(1, #colors)],
			{ Material = Enum.Material.SmoothPlastic }
		).Parent =
			group.Folder
	end
end

return Module
