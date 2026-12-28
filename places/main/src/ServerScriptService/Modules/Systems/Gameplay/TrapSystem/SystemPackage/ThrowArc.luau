--!strict

export type Arc = {
	Points: { Vector3 },
	Landing: CFrame?, -- on the ground with its up along the slope
	Seconds: number,
}

-- Low enough that the longest throw stays on the thrower's screen.
const GRAVITY = 48
const SHORTEST_SECONDS = 0.45
const LONGEST_SECONDS = 0.95
const STEPS = 22
-- A wall is anything steeper than this, and a peel slides down it.
const FLATTEST_WALL = 0.6
const GROUND_SEARCH = 60
const FALL_SPEED = 60 -- for a peel that drops after its flight

local Module = {}

-- Ten meters, at 0.28 meters to a stud.
Module.MaxRange = 35

--[[
	Pulls a target in until it is close enough to throw to. The reach is a share
	of MaxRange.
]]
function Module.clampTarget(origin: Vector3, target: Vector3, reach: number?): Vector3
	local range = Module.MaxRange * (reach or 1)
	local offset = target - origin
	local flat = offset * Vector3.new(1, 0, 1)
	if flat.Magnitude > range then
		offset *= range / flat.Magnitude
	end
	return origin + offset
end

local function findGround(position: Vector3, params: RaycastParams, heading: Vector3): CFrame?
	local ground = workspace:Raycast(position, Vector3.yAxis * -GROUND_SEARCH, params)
	if not ground then
		return nil
	end
	local forward = heading - ground.Normal * heading:Dot(ground.Normal)
	return CFrame.lookAlong(ground.Position, forward, ground.Normal)
end

--[[
	Follows a throw through the air until it lands. The preview and the server
	share it, so a peel lands exactly where the dots said.
]]
function Module.trace(origin: Vector3, target: Vector3, map: Instance, reach: number?): Arc
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	params.RespectCanCollide = true

	-- Aiming at the sky or over a wall still means the ground out there.
	local goal = Module.clampTarget(origin, target, reach)
	local under = workspace:Raycast(goal + Vector3.yAxis, Vector3.yAxis * -GROUND_SEARCH, params)
	local offset = (if under then under.Position else goal) - origin
	local flat = offset * Vector3.new(1, 0, 1)
	local heading = if flat.Magnitude > 0.1 then flat.Unit else -Vector3.zAxis
	local share = flat.Magnitude / Module.MaxRange
	local seconds = SHORTEST_SECONDS + (LONGEST_SECONDS - SHORTEST_SECONDS) * share
	local velocity = offset / seconds + Vector3.yAxis * GRAVITY * seconds / 2

	local points = { origin }
	-- Ends the flight on the ground. Off the edge of the map, that is the last
	-- ground the peel passed over.
	local function land(from: Vector3, time: number): Arc
		local landing = findGround(from, params, heading)
		while not landing and #points > 1 do
			table.remove(points)
			landing = findGround(points[#points], params, heading)
		end
		local final = points[#points]
		if landing and (final - landing.Position).Magnitude > 0.5 then
			table.insert(points, landing.Position)
			time += (final - landing.Position).Magnitude / FALL_SPEED
		end
		return { Points = points, Landing = landing, Seconds = time }
	end

	local last = origin
	for step = 1, STEPS do
		-- Runs past the target a little, in case the ground there is lower.
		local time = seconds * 1.3 * step / STEPS
		local point = origin + velocity * time - Vector3.yAxis * GRAVITY * time * time / 2
		local hit = workspace:Raycast(last, point - last, params)
		if hit then
			table.insert(points, hit.Position)
			local isWall = hit.Normal.Y < FLATTEST_WALL
			local above = hit.Position + (if isWall then -heading * 1.5 else Vector3.yAxis)
			return land(above, time)
		end
		table.insert(points, point)
		last = point
	end
	return land(last, seconds * 1.3)
end

return Module
