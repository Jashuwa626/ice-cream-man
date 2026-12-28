--!strict

const HillLayout = require("./HillLayout")

-- Studs from the spawn pad to the middle of a truck driving around it.
const PAD_CLEARANCE = 8
-- How near the pad a truck gets when it is after somebody beside it.
const PAD_REACH = 5
-- The lanes around the pad, as studs from the middle and from the road.
const LANE_ACROSS = 40
const FRONT_LANE = 16
const BACK_LANE = 84
-- The furthest from the middle a truck can enter the road without clipping a
-- wall, and how far up the road it aims for on the way in.
const GATE_ACROSS = 18
const GATE_Z = -12
const GATE_CLEAR_Z = -4
const REACHED = 2 -- studs from a corner that count as being there

const CORNERS = {
	Vector3.new(-LANE_ACROSS, 0, FRONT_LANE),
	Vector3.new(LANE_ACROSS, 0, FRONT_LANE),
	Vector3.new(-LANE_ACROSS, 0, BACK_LANE),
	Vector3.new(LANE_ACROSS, 0, BACK_LANE),
}

local Module = {}

local function getPadHalf(clearance: number): Vector3
	return HillLayout.SafePadSize / 2 + Vector3.new(clearance, 0, clearance)
end

--[[
	Whether a straight line on the flat passes over the spawn pad, or closer to
	it than the clearance.
]]
function Module.crossesPad(from: Vector3, to: Vector3, clearance: number): boolean
	local half = getPadHalf(clearance)
	local start = from - HillLayout.BasePosition
	local along = to - from
	local enter = 0
	local leave = 1
	for _, axis in { Vector3.xAxis, Vector3.zAxis } do
		local place = start:Dot(axis)
		local slope = along:Dot(axis)
		local reach = half:Dot(axis)
		if math.abs(slope) < 0.001 then
			if math.abs(place) >= reach then
				return false
			end
			continue
		end
		local first = (-reach - place) / slope
		local second = (reach - place) / slope
		enter = math.max(enter, math.min(first, second))
		leave = math.min(leave, math.max(first, second))
	end
	return enter < leave
end

-- Somebody right beside the pad stands closer to it than a truck can drive, so
-- the truck stops at the pad's edge.
local function keepOffPad(spot: Vector3, clearance: number): Vector3
	local half = getPadHalf(clearance)
	local offset = spot - HillLayout.BasePosition
	local overX = half.X - math.abs(offset.X)
	local overZ = half.Z - math.abs(offset.Z)
	if overX <= 0 or overZ <= 0 then
		return spot
	end
	if overX < overZ then
		return spot + Vector3.xAxis * overX * (if offset.X < 0 then -1 else 1)
	end
	return spot + Vector3.zAxis * overZ * (if offset.Z < 0 then -1 else 1)
end

--[[
	Whether a truck here has to find its way around the base, rather than along
	the road.
]]
function Module.isInBase(position: Vector3): boolean
	return position.Z > GATE_CLEAR_Z
end

--[[
	Returns the spot in the middle of the road's foot that leads toward a goal,
	coming from either end.
]]
function Module.getGate(goal: Vector3): Vector3
	return Vector3.new(math.clamp(goal.X, -GATE_ACROSS, GATE_ACROSS), 0, GATE_Z)
end

--[[
	Returns where a truck in the base should steer next to reach a goal, around
	the spawn pad and through the gap onto the road.
]]
function Module.getWaypoint(from: Vector3, goal: Vector3): Vector3
	local flatFrom = from * Vector3.new(1, 0, 1)
	local target = if Module.isInBase(goal)
		then keepOffPad(goal * Vector3.new(1, 0, 1), PAD_REACH)
		else Module.getGate(goal)
	-- Coming in from the side, the wall beside the road is in the way until the
	-- truck is in front of the gap.
	if not Module.isInBase(goal) and math.abs(from.X) > GATE_ACROSS + 4 and from.Z < 30 then
		target = Vector3.new(math.sign(from.X) * GATE_ACROSS * 0.6, 0, FRONT_LANE)
	end
	-- A truck already hugging the pad would find every way out blocked.
	local start = keepOffPad(flatFrom, PAD_CLEARANCE + 0.1)
	if not Module.crossesPad(start, target, PAD_REACH - 0.1) then
		return target
	end

	local best = target
	local bestLength = math.huge
	for _, first in CORNERS do
		local isThere = (first - start).Magnitude < REACHED
		if isThere or Module.crossesPad(start, first, PAD_REACH) then
			continue
		end
		for _, second in CORNERS do
			local isOpen = not Module.crossesPad(first, second, PAD_REACH)
				and not Module.crossesPad(second, target, PAD_REACH - 0.1)
			local length = (first - start).Magnitude
				+ (second - first).Magnitude
				+ (target - second).Magnitude
			if isOpen and length < bestLength then
				best = first
				bestLength = length
			end
		end
	end
	return best
end

return Module
