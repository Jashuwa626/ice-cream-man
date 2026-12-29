--!strict

const VehicleDriveModel = require("./VehicleDriveModel")

const PIVOT = Vector3.new(0, 5.6, 2.2) -- where the gun swivels, from the chassis
const BARREL = 5
const RANGE = 46 -- studs the water flies past the barrel
const RISE = 4
const HALF_WIDTH = 3
const SPREAD = 0.05 -- extra half width per stud
const REACH_HEIGHT = 10
-- The jet lands on the ground the wheels stand on, sloped or not.
const DROP = PIVOT.Y + VehicleDriveModel.RestHeight

--[[
	Where a fire truck's water goes. The server uses it to find who gets wet, and
	clients use it to draw the same jet. Yaw is radians to the left of the nose.
]]
local Module = {}

Module.Pivot = PIVOT
Module.Barrel = BARREL
Module.Range = RANGE

--[[
	Turns an aim from a client into one within half a turn either way. Returns nil
	for anything that is not a real angle.
]]
function Module.readYaw(value: unknown): number?
	if typeof(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return nil
	end
	return Module.wrap(value)
end

--[[
	Returns the same angle between half a turn right and half a turn left.
]]
function Module.wrap(angle: number): number
	return (angle + math.pi) % (math.pi * 2) - math.pi
end

local function getFrame(chassis: CFrame, yaw: number): CFrame
	return chassis * CFrame.new(PIVOT) * CFrame.Angles(0, yaw, 0)
end

--[[
	Returns a point on the jet, from 0 at the nozzle to 1 on the ground.
]]
function Module.getPoint(chassis: CFrame, yaw: number, share: number): Vector3
	local height = RISE * 4 * share * (1 - share) - DROP * share
	return getFrame(chassis, yaw) * Vector3.new(0, height, -BARREL - RANGE * share)
end

--[[
	Returns the turn that points the gun at a spot.
]]
function Module.getYawTo(chassis: CFrame, spot: Vector3): number
	local offset = chassis:PointToObjectSpace(spot) - PIVOT
	return math.atan2(-offset.X, -offset.Z)
end

--[[
	Whether the water reaches someone standing at a spot.
]]
function Module.isInSpray(chassis: CFrame, yaw: number, spot: Vector3): boolean
	local offset = getFrame(chassis, yaw):PointToObjectSpace(spot)
	local along = -offset.Z
	return along > 0
		and along < BARREL + RANGE
		and math.abs(offset.X) < HALF_WIDTH + along * SPREAD
		and math.abs(offset.Y + DROP) < REACH_HEIGHT
end

return Module
