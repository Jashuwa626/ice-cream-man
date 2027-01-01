--!strict

local Module = {}

-- Two critical hits leave a fresh truck standing, so it still always takes three.
Module.Multiplier = 1.45
-- What one rocket is worth in the numbers a player sees.
Module.PointsPerRocket = 34

-- Studs around the back of a truck that still count, since a rocket goes off just
-- before it touches.
const BACK_SHARE = 0.3
const FROM_BEHIND = 0.4

--[[
	Returns whether a shot came into a truck from behind and met its back.
]]
function Module.isTruckBack(
	chassis: CFrame,
	size: Vector3,
	position: Vector3,
	direction: Vector3
): boolean
	local place = chassis:PointToObjectSpace(position)
	return place.Z > size.Z * BACK_SHARE and direction:Dot(chassis.LookVector) > FROM_BEHIND
end

return Module
