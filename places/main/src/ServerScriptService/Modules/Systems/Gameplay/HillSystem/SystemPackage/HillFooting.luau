--!strict

const HillLayout = require("./HillLayout")

const ROOT_HEIGHT = 3 -- from a standing runner's feet to their middle
const BODY = Vector3.new(2.6, 4.4, 2.6)
const BODY_LIFT = 3.1 -- the middle of that box over the ground, clear of any slope
-- How far the ground may be from the level it is drawn at, for steps and curbs.
const LOWEST_STEP = -1.4
const HIGHEST_STEP = 1.4
-- Low enough to stay below every ceiling and tunnel roof.
const LOOK_FROM = 5.5
const PERCH_HEIGHT = 2.6
const ROOF_HEIGHT = 8 -- in a haven, where counters and porches are fine to stand on
const EDGE = 1.5
const LANDING_STEP = 1.5
const BODY_RADIUS = 1.1
-- How far past a throw a wall still counts, in seconds of flight.
const THROW_SECONDS = 0.35
const THROW_CLEARANCE = 3
const TRUCK_HEIGHT = 5
const TRUCK_MARGIN = 9
const SEARCH_STEP = 6

local Module = {}

-- Only what a runner can touch: the ground, walls, and the walls nobody sees.
local function getParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace:FindFirstChild("Hill") :: any }
	params.RespectCanCollide = true
	params.CollisionGroup = "Runner"
	return params
end

local function findHavenAround(across: number, distance: number): HillLayout.Cubby?
	local wall = HillLayout.getRampWidth() / 2
	for _, haven in HillLayout.getCubbies() do
		local depth = math.abs(across) - wall
		if
			math.sign(across) == haven.Side
			and depth > -EDGE
			and depth < HillLayout.getHavenDepth(haven) + EDGE
			and math.abs(distance - haven.Distance) < HillLayout.CubbyHalfLength + EDGE
		then
			return haven
		end
	end
	return nil
end

--[[
	Returns how high the ground is where a runner is allowed to be, or nil outside of
	the base, the road, the havens, the trails, and the castle's floor.
]]
function Module.getGroundLevel(position: Vector3): number?
	local across = math.abs(position.X)
	if position.Z > 0 then
		local isInside = across < HillLayout.BaseHalfWidth and position.Z < HillLayout.BaseLength
		return if isInside then HillLayout.BasePosition.Y else nil
	end
	local crest = HillLayout.CrestPosition
	if position.Z < crest.Z then
		local isInside = across < HillLayout.SummitWidth / 2
			and position.Z > crest.Z - HillLayout.SummitDepth
		return if isInside then crest.Y else nil
	end
	-- Straight down onto the slope, which the havens and trails are laid out along.
	local slope = -position.Z * math.tan(HillLayout.SlopeAngle)
	local spot = HillLayout.toHill(Vector3.new(position.X, slope, position.Z))
	local wall = HillLayout.getRampWidth() / 2
	if across < wall then
		return slope
	end
	local haven = findHavenAround(spot.X, spot.Z)
	if haven then
		return HillLayout.getShopFront(haven).Y
	end
	return if HillLayout.isNearTrail(spot.X, spot.Z, EDGE) then slope else nil
end

--[[
	Returns the ground under a spot where a runner may stand, or nil when it is out of
	bounds or something other than the ground is there.
]]
function Module.findGround(position: Vector3): Vector3?
	local level = Module.getGroundLevel(position)
	if not level then
		return nil
	end
	local from = Vector3.new(position.X, level + LOOK_FROM, position.Z)
	local hit = workspace:Raycast(from, Vector3.yAxis * -(LOOK_FROM + 3), getParams())
	if not hit then
		return nil
	end
	local step = hit.Position.Y - level
	return if step > LOWEST_STEP and step < HIGHEST_STEP then hit.Position else nil
end

local function hasRoom(ground: Vector3): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace:FindFirstChild("Hill") :: any }
	params.RespectCanCollide = true
	params.CollisionGroup = "Runner"
	params.MaxParts = 1
	local box = CFrame.new(ground + Vector3.yAxis * BODY_LIFT)
	return #workspace:GetPartBoundsInBox(box, BODY, params) == 0
end

-- Whether a body slides from one spot to the other without hitting anything.
local function isClear(from: Vector3, to: Vector3): boolean
	local offset = to - from
	return offset.Magnitude < 1
		or workspace:Spherecast(from, BODY_RADIUS, offset, getParams()) == nil
end

--[[
	Returns where a runner's middle ends up when they pull themselves to a point: on
	the ground at its foot, on the near side of it. Never on top of anything, in it, or
	past a wall. Returns nil when there is no such spot.
]]
function Module.findLanding(from: Vector3, point: Vector3): Vector3?
	local back = (from - point) * Vector3.new(1, 0, 1)
	local distance = back.Magnitude
	if distance < 0.1 then
		return nil
	end
	for step = 0, math.floor(distance / LANDING_STEP) do
		local ground = Module.findGround(point + back.Unit * step * LANDING_STEP)
		local landing = if ground then ground + Vector3.yAxis * ROOT_HEIGHT else nil
		if ground and landing and hasRoom(ground) and isClear(from, landing) then
			return landing
		end
	end
	return nil
end

--[[
	Whether a runner is somewhere nobody gets to on foot: past the walls, under the
	ground, or up on top of something.
]]
function Module.isAstray(position: Vector3): boolean
	local level = Module.getGroundLevel(position)
	if not level or position.Y < level - 1 then
		return true
	end
	local hit = workspace:Raycast(position, Vector3.yAxis * -(ROOT_HEIGHT + 1.5), getParams())
	if not hit then
		return false
	end
	local spot = HillLayout.toHill(position)
	local isInHaven = findHavenAround(spot.X, spot.Z) ~= nil
	return hit.Position.Y - level > (if isInHaven then ROOF_HEIGHT else PERCH_HEIGHT)
end

--[[
	Takes away the part of a throw that goes into a wall, so a body slides along it
	instead of being pressed through.
]]
function Module.keepOffWalls(position: Vector3, velocity: Vector3): Vector3
	local flat = velocity * Vector3.new(1, 0, 1)
	local params = getParams()
	-- Twice, since sliding along one wall may lead into the next.
	for _ = 1, 2 do
		if flat.Magnitude < 1 then
			break
		end
		local reach = flat * THROW_SECONDS + flat.Unit * THROW_CLEARANCE
		local hit = workspace:Raycast(position, reach, params)
		local normal = if hit then hit.Normal * Vector3.new(1, 0, 1) else Vector3.zero
		-- The slope itself is no wall.
		if hit and normal.Magnitude > 0.7 then
			flat -= normal.Unit * math.min(flat:Dot(normal.Unit), 0)
		end
	end
	return Vector3.new(flat.X, velocity.Y, flat.Z)
end

--[[
	Returns the part of the road where a truck can stand free, next to where it is and
	facing the way it was. It is as far up the hill as before, or as near as fits.
]]
function Module.findRoadSpot(
	position: Vector3,
	look: Vector3,
	isBlocked: (across: number, distance: number) -> boolean
): CFrame
	local crest = HillLayout.CrestPosition
	if position.Z > 0 then
		-- In front of the runners' box, where the lanes meet.
		local facing = if look.Z > 0 then Vector3.zAxis else -Vector3.zAxis
		return CFrame.lookAlong(Vector3.new(0, TRUCK_HEIGHT, 14), facing)
	elseif position.Z < crest.Z and HillLayout.isArenaOpen() then
		return CFrame.lookAlong(
			crest + Vector3.new(0, TRUCK_HEIGHT, -20),
			if look.Z > 0 then Vector3.zAxis else -Vector3.zAxis
		)
	end
	local spot = HillLayout.toHill(position)
	local half = HillLayout.getRoadWidth() / 2 - TRUCK_MARGIN
	local across = math.clamp(spot.X, -half, half)
	local middle = math.clamp(spot.Z, 14, HillLayout.RampLength - 26)
	local function findFree(): Vector2
		for step = 0, 8 do
			-- Below first, so nobody gains ground by getting stuck.
			local distance = math.max(middle - step * SEARCH_STEP, 14)
			for _, side in { across, 0, -half, half } do
				if not isBlocked(side, distance) then
					return Vector2.new(side, distance)
				end
			end
		end
		return Vector2.new(0, middle)
	end
	local best = findFree()
	return HillLayout.HillCFrame
		* CFrame.new(best.X, TRUCK_HEIGHT, -best.Y)
		* CFrame.Angles(0, if look.Z > 0 then math.pi else 0, 0)
end

return Module
