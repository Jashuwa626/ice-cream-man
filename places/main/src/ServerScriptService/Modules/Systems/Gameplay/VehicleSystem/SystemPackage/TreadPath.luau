--!strict

const VehicleDriveModel = require("./VehicleDriveModel")

const RADIUS = 1.95
-- Just above the body's underside, where the wheels turn.
const LIFT = 0.1

local Module = {}

local function getHalfLength(size: Vector3): number
	return VehicleDriveModel.getWheelOffsets(size)[2].Z
end

--[[
	Returns the length of one tread around its wheels, in studs.
]]
function Module.getLength(size: Vector3): number
	return getHalfLength(size) * 4 + math.pi * 2 * RADIUS
end

--[[
	Returns the spot a distance along a tread, relative to the body's center, with
	Y pointing away from the wheels. It starts at the top back and runs forward.
]]
function Module.getPoint(size: Vector3, side: number, distance: number): CFrame
	const half = getHalfLength(size)
	const straight = half * 2
	const curve = math.pi * RADIUS
	const x = side * (math.abs(VehicleDriveModel.getWheelOffsets(size)[1].X) + 0.6)
	const center = Vector3.new(x, -size.Y / 2 + LIFT, 0)
	const along = distance % Module.getLength(size)
	if along < straight then
		return CFrame.new(center + Vector3.new(0, RADIUS, half - along))
	elseif along < straight + curve then
		const turn = CFrame.Angles(-(along - straight) / RADIUS, 0, 0)
		return CFrame.new(center + Vector3.new(0, 0, -half)) * turn * CFrame.new(0, RADIUS, 0)
	elseif along < straight * 2 + curve then
		const back = along - straight - curve
		return CFrame.new(center + Vector3.new(0, -RADIUS, -half + back))
			* CFrame.Angles(math.pi, 0, 0)
	end
	const turn = CFrame.Angles(-math.pi - (along - straight * 2 - curve) / RADIUS, 0, 0)
	return CFrame.new(center + Vector3.new(0, 0, half)) * turn * CFrame.new(0, RADIUS, 0)
end

return Module
