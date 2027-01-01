--!strict

local Module = {}

const MUZZLE = Vector3.new(0, 5, -7)
const RANGE = 60
const SEARCH_HEIGHT = 60

-- Long enough for a runner to see the ring and walk out of it.
Module.FlightSeconds = 1.6
Module.Rise = 22
Module.Radius = 9

function Module.getMuzzle(chassis: CFrame): Vector3
	return chassis * MUZZLE
end

--[[
	Returns the ground a tank's shot comes down on, or nil off the edge of the map. The
	driver's marker and the server share it, so the shot lands where the marker was.
]]
function Module.findLanding(
	chassis: CFrame,
	raycast: (origin: Vector3, offset: Vector3) -> RaycastResult?
): RaycastResult?
	local forward = chassis.LookVector * Vector3.new(1, 0, 1)
	if forward.Magnitude < 0.1 then
		return nil
	end
	local above = chassis.Position + forward.Unit * RANGE + Vector3.yAxis * SEARCH_HEIGHT
	return raycast(above, Vector3.yAxis * -SEARCH_HEIGHT * 3)
end

--[[
	Returns where the shot is after a share of its flight.
]]
function Module.getPoint(origin: Vector3, landing: Vector3, rise: number, share: number): Vector3
	return origin:Lerp(landing, share) + Vector3.yAxis * rise * 4 * share * (1 - share)
end

return Module
