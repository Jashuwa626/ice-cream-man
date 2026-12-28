--!strict

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)

export type Lot = { Distance: number, Width: number }

const LOT_LENGTH = 29
const LOT_WIDTH = 27
const LOT_MARGIN = 1
const SMALLEST_LOT = 18
const DOORSTEP = 1
const HOUSES_END = 61 -- studs from the middle of the road

local Module = {}

-- Flush with the shops runners can enter, so the street reads as one row.
Module.FrontAcross = HillLayout.StreetWidth / 2 + 2.4
-- Room behind the front row for the trails to wander.
Module.BackAcross = Module.FrontAcross + 58
Module.LotLength = LOT_LENGTH
Module.LotWidth = LOT_WIDTH

--[[
	Returns the front of a building on the slope, facing the road. Its floor sits
	at the higher end of the lot, so the hill never buries a door or a window.
]]
function Module.getFront(side: number, across: number, distance: number, width: number): CFrame
	local rise = width / 2 * math.tan(HillLayout.SlopeAngle) + DOORSTEP
	local spot = HillLayout.toWorld(side * across, -0.4, distance) + Vector3.yAxis * rise
	return CFrame.lookAlong(spot, Vector3.xAxis * -side)
end

-- Returns the stretch of the front row a trail cuts through, as its lowest and
-- highest distance up the slope.
local function getAlley(trail: { Vector3 }): Vector2
	local low = math.huge
	local high = -math.huge
	for _, spot in trail do
		if math.abs(spot.X) < HOUSES_END then
			low = math.min(low, spot.Z)
			high = math.max(high, spot.Z)
		end
	end
	local room = HillLayout.TrailWidth / 2 + 2
	return Vector2.new(low - room, high + room)
end

--[[
	Returns the lots between the enterable shops on one side, with an alley left
	open where each trail comes out.
]]
function Module.getFree(side: number): { Lot }
	local lots: { Lot } = {}
	local function fill(from: number, to: number)
		local span = to - from
		if span < SMALLEST_LOT then
			return
		end
		local count = math.max(math.floor(span / LOT_LENGTH), 1)
		for lot = 1, count do
			table.insert(lots, {
				Distance = from + span * (lot - 0.5) / count,
				Width = math.min(LOT_WIDTH, span / count - LOT_MARGIN * 2),
			})
		end
	end
	local from = 2
	for _, cubby in HillLayout.getCubbies() do
		if cubby.Side == side then
			local alleys: { Vector2 } = {}
			fill(from, cubby.Distance - HillLayout.CubbyHalfLength - LOT_MARGIN)
			from = cubby.Distance + HillLayout.CubbyHalfLength + LOT_MARGIN
			for _, trail in HillLayout.getTrails(cubby) do
				table.insert(alleys, getAlley(trail))
			end
			table.sort(alleys, function(a, b)
				return a.X < b.X
			end)
			for _, alley in alleys do
				fill(from, alley.X)
				from = math.max(from, alley.Y)
			end
		end
	end
	fill(from, HillLayout.RampLength)
	return lots
end

return Module
