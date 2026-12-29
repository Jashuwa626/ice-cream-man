--!strict

export type Cubby = {
	Index: number,
	Side: number, -- -1 is the left edge going uphill, 1 the right
	Distance: number, -- studs up the slope to the middle of the doorway
	HasSecretRoom: boolean,
	HasBackExit: boolean, -- a hidden way out onto a trail
}

-- A haven in the middle of the road, with room to drive around it.
export type Island = {
	Distance: number,
	Reach: number, -- studs from its middle that no truck gets into
}

type Plan = {
	Width: number, -- wall to wall
	Cubbies: { Cubby },
	Island: Island?,
	Trails: { [number]: { { Vector3 } }? },
}

const SLOPE_ANGLE = math.rad(14)

-- Shops alternate sides, and each one is further up the hill than the last, so
-- the quickest way over is the long side of a right triangle: 68 studs across
-- the street and 57 up it make an 89-stud dash. At 14 studs per second that is
-- about 6 seconds, and it leaves the runner in the road for 5 of them.
const RAMP_LENGTH = 540
const CUBBY_SPACING = 57
const FIRST_CUBBY_DISTANCE = 60
const SECRET_ROOM_CUBBIES = { [3] = true, [6] = true }
-- Only two havens on each map have a way out in back, so a runner has to know the
-- map to use one. The others are dead ends.
const BACK_EXITS: { [string]: { [number]: boolean? } } = {
	StorybookForest = { [4] = true, [7] = true },
	SunnyPier = { [3] = true, [6] = true },
	SanFrancisco = { [2] = true, [7] = true },
	MountKaboom = { [3] = true, [7] = true },
	StarfallSteps = { [4] = true, [7] = true },
	SundaeSummit = { [2] = true, [6] = true },
}

-- The volcano breaks the left-right rhythm of the other maps. It starts on the
-- left and stays there, then pairs two havens face to face, puts one in the
-- middle of the road, and ends with two in a row on the right and a last one
-- across from them. Havens on one side need 50 studs between them for the trails.
const VOLCANO_STOPS = {
	{ Side = -1, Distance = 58 },
	{ Side = -1, Distance = 126 },
	{ Side = 1, Distance = 176 },
	{ Side = -1, Distance = 238 },
	{ Side = 1, Distance = 238 },
	{ Side = 1, Distance = 350 },
	{ Side = 1, Distance = 412 },
	{ Side = -1, Distance = 464 },
}
-- The town climbs in terraces, and its havens open onto the level streets between
-- them, one pair face to face. The two with a way out in back have a gap in the
-- next terrace on their side for the trail to come out of.
const TOWN_STOPS = {
	{ Side = 1, Distance = 60 },
	{ Side = -1, Distance = 130 },
	{ Side = 1, Distance = 198 },
	{ Side = -1, Distance = 198 },
	{ Side = 1, Distance = 266 },
	{ Side = -1, Distance = 334 },
	{ Side = 1, Distance = 402 },
	{ Side = -1, Distance = 476 },
}
-- The ice cream summit pairs havens left first, around the sundae in its road.
const SUNDAE_STOPS = {
	{ Side = 1, Distance = 64 },
	{ Side = -1, Distance = 112 },
	{ Side = -1, Distance = 186 },
	{ Side = 1, Distance = 210 },
	{ Side = 1, Distance = 326 },
	{ Side = -1, Distance = 326 },
	{ Side = -1, Distance = 408 },
	{ Side = 1, Distance = 446 },
}
const STREET_WIDTH = 68
-- How wide the street was when TRAIL_ROUTES were drawn.
const ROUTES_WIDTH = 60
-- Room for a road that winds from wall to wall across the stairs in the middle.
const TOWN_WIDTH = 84
const VOLCANO_ISLAND: Island = { Distance = 294, Reach = 8 }
const SUNDAE_ISLAND: Island = { Distance = 266, Reach = 8 }

-- Corners of the trails behind each haven: studs out from the middle of the road,
-- and studs up the slope from the haven. The first corner is where the landing
-- ends. Each is a quick way around the haven, so runners are soon back on the
-- road with the truck. No two havens share a route, and some fork, so a driver
-- can't tell where a runner comes out.
const TRAIL_ROUTES: { { { Vector2 } } } = {
	{
		{ Vector2.new(53, 6), Vector2.new(51, 14), Vector2.new(43, 18), Vector2.new(30, 18) },
		{
			Vector2.new(53, 6),
			Vector2.new(57, 15),
			Vector2.new(54, 25),
			Vector2.new(43, 31),
			Vector2.new(30, 31),
		},
	},
	{
		{
			Vector2.new(53, 6),
			Vector2.new(56, 14),
			Vector2.new(52, 22),
			Vector2.new(42, 26),
			Vector2.new(30, 24),
		},
	},
	{
		{ Vector2.new(62, 7), Vector2.new(59, 16), Vector2.new(47, 20), Vector2.new(30, 20) },
	},
	{
		-- Climbs past its own mouth, then doubles back down to it.
		{
			Vector2.new(53, 6),
			Vector2.new(57, 16),
			Vector2.new(55, 28),
			Vector2.new(46, 33),
			Vector2.new(38, 29),
			Vector2.new(30, 27),
		},
	},
	{
		{ Vector2.new(53, 6), Vector2.new(51, 14), Vector2.new(43, 20), Vector2.new(30, 21) },
	},
	{
		{
			Vector2.new(62, 7),
			Vector2.new(60, 17),
			Vector2.new(50, 25),
			Vector2.new(40, 26),
			Vector2.new(30, 29),
		},
	},
	{
		{
			Vector2.new(53, 6),
			Vector2.new(57, 16),
			Vector2.new(55, 27),
			Vector2.new(43, 33),
			Vector2.new(30, 34),
		},
		{ Vector2.new(53, 6), Vector2.new(51, 14), Vector2.new(43, 18), Vector2.new(30, 19) },
	},
	{
		{
			Vector2.new(53, 6),
			Vector2.new(55, 14),
			Vector2.new(51, 22),
			Vector2.new(42, 23),
			Vector2.new(30, 25),
		},
	},
}
const TRAIL_SETBACK = 4.5
const CURVE_STEPS = 4 -- between two corners

const HILL_CFRAME = CFrame.Angles(SLOPE_ANGLE, 0, 0)

local Module = {}

local function getZigzag(mapId: string): { Cubby }
	local cubbies: { Cubby } = {}
	for distance = FIRST_CUBBY_DISTANCE, RAMP_LENGTH - CUBBY_SPACING, CUBBY_SPACING do
		local index = #cubbies + 1
		table.insert(cubbies, {
			Index = index,
			Side = if index % 2 == 1 then 1 else -1,
			Distance = distance,
			HasSecretRoom = SECRET_ROOM_CUBBIES[index] == true,
			HasBackExit = BACK_EXITS[mapId][index] == true,
		})
	end
	return cubbies
end

local function getStops(mapId: string, stops: { { Side: number, Distance: number } }): { Cubby }
	local cubbies: { Cubby } = {}
	for index, stop in stops do
		table.insert(cubbies, {
			Index = index,
			Side = stop.Side,
			Distance = stop.Distance,
			HasSecretRoom = SECRET_ROOM_CUBBIES[index] == true,
			HasBackExit = BACK_EXITS[mapId][index] == true,
		})
	end
	return cubbies
end

local function getZigzagPlan(mapId: string): Plan
	return { Width = STREET_WIDTH, Cubbies = getZigzag(mapId), Island = nil, Trails = {} }
end

local forest = getZigzagPlan("StorybookForest")
local plans: { [string]: Plan? } = {
	StorybookForest = forest,
	SunnyPier = getZigzagPlan("SunnyPier"),
	SanFrancisco = getZigzagPlan("SanFrancisco"),
	MountKaboom = {
		Width = STREET_WIDTH,
		Cubbies = getStops("MountKaboom", VOLCANO_STOPS),
		Island = VOLCANO_ISLAND,
		Trails = {},
	},
	StarfallSteps = {
		Width = TOWN_WIDTH,
		Cubbies = getStops("StarfallSteps", TOWN_STOPS),
		Island = nil,
		Trails = {},
	},
	SundaeSummit = {
		Width = STREET_WIDTH,
		Cubbies = getStops("SundaeSummit", SUNDAE_STOPS),
		Island = SUNDAE_ISLAND,
		Trails = {},
	},
}
local chosenMapId: string? = nil

-- The server names the map it is building. Clients read it off the hill they got,
-- so no script can see a new hill with the old plan.
local function getPlan(): Plan
	local mapId: unknown = chosenMapId
	if not mapId then
		local hill = workspace:FindFirstChild("Hill")
		mapId = hill and hill:GetAttribute("MapId")
	end
	return if typeof(mapId) == "string" then plans[mapId] or forest else forest
end

-- Rounds corners off with a Catmull-Rom curve, which passes through each one.
local function getCurve(corners: { Vector3 }): { Vector3 }
	local curve = { corners[1] }
	for index = 1, #corners - 1 do
		local from = corners[index]
		local to = corners[index + 1]
		local before = corners[index - 1] or from * 2 - to
		local after = corners[index + 2] or to * 2 - from
		for step = 1, CURVE_STEPS do
			local t = step / CURVE_STEPS
			table.insert(
				curve,
				0.5
					* (
						from * 2
						+ (to - before) * t
						+ (before * 2 - from * 5 + to * 4 - after) * t ^ 2
						+ (from * 3 - before - to * 3 + after) * t ^ 3
					)
			)
		end
	end
	return curve
end

Module.SlopeAngle = SLOPE_ANGLE
Module.HillCFrame = HILL_CFRAME
-- Wall to wall on the maps that are a plain street.
Module.StreetWidth = STREET_WIDTH
Module.SidewalkWidth = 7
Module.CurbHeight = 0.7
Module.RampLength = RAMP_LENGTH

Module.CubbyHalfLength = 11
Module.CubbyDepth = 18
-- The narrowest vehicle must stay wider than this, or it can drive in.
Module.DoorWidth = 6
Module.SecretRoomDepth = 9

-- Where a haven has a hidden way out onto a trail through the woods, it opens on
-- the downhill half of the back wall, where the ground is never above the floor.
Module.BackExitOffset = 7
Module.BackExitWidth = 5
Module.TrailWidth = 5
Module.CubbySpacing = CUBBY_SPACING
Module.FirstCubbyDistance = FIRST_CUBBY_DISTANCE
Module.VolcanoIsland = VOLCANO_ISLAND
Module.SundaeIsland = SUNDAE_ISLAND

-- The arena in front of the castle, inside its walls.
Module.SummitWidth = 208
Module.SummitDepth = 194
-- The ice cream runs along both sides of the arena, and wide between it and the
-- castle, where the boss has its throne.
Module.MoatWidth = 14
Module.MoatDepth = 44
Module.MoatLevel = -3
-- What scenery keeps clear of: the moat, and the castle behind it.
Module.CastleHalfWidth = 122
Module.CastleDepth = 288
Module.CrestPosition = HILL_CFRAME * Vector3.new(0, 0, -Module.RampLength)
Module.GoalPosition = Module.CrestPosition - Vector3.zAxis * 100
-- Where the launchers wait. The first one is in the middle.
Module.LauncherPosition = Module.CrestPosition - Vector3.zAxis * 30
Module.LauncherSpots = {
	Module.LauncherPosition,
	Module.LauncherPosition - Vector3.xAxis * 42,
	Module.LauncherPosition + Vector3.xAxis * 42,
}
-- The Golden Scoop waits on the tallest tower until the boss is beaten.
Module.ScoopPerch = Module.CrestPosition + Vector3.new(0, 116, -266)
-- Where the boss waits for somebody to fight, and the foot of its throne.
Module.BossMiddle = Module.CrestPosition - Vector3.zAxis * 138
Module.ThronePosition = Module.CrestPosition + Vector3.new(0, 8, -Module.SummitDepth - 20)
-- Halfway up a boss on its throne.
Module.BossPosition = Module.ThronePosition + Vector3.yAxis * 32
-- Studs from the middle of the arena to the pillars runners take cover behind, and
-- from the crest.
Module.PillarSpots = {
	Vector3.new(-62, 0, -62),
	Vector3.new(62, 0, -62),
	Vector3.new(-76, 0, -112),
	Vector3.new(76, 0, -112),
	Vector3.new(-48, 0, -152),
	Vector3.new(48, 0, -152),
}
Module.VehicleSpawn = HILL_CFRAME
	* CFrame.new(0, 5, -(Module.RampLength - 26))
	* CFrame.Angles(0, math.pi, 0)

Module.BasePosition = Vector3.new(0, 0, 50)
Module.BaseHalfWidth = 54
Module.BaseLength = 104
-- Posts ring the spawn pad, and gaps between them fit only runners.
Module.SafePadSize = Vector3.new(46, 0, 26)

--[[
	Lays the havens out for a map from here on. Nil goes back to the map that is
	in the world.
]]
function Module.usePlan(mapId: string?)
	chosenMapId = mapId
end

--[[
	Returns how wide the current map is from wall to wall, sidewalks included.
]]
function Module.getRampWidth(): number
	return getPlan().Width
end

--[[
	Returns how wide the current map's road is between the curbs.
]]
function Module.getRoadWidth(): number
	return getPlan().Width - Module.SidewalkWidth * 2
end

--[[
	Returns the current map's cubbies, bottom first. The list is shared, so copy it
	before changing it.
]]
function Module.getCubbies(): { Cubby }
	return getPlan().Cubbies
end

--[[
	Returns the haven in the middle of the road, if the current map has one.
]]
function Module.getIsland(): Island?
	return getPlan().Island
end

--[[
	Whether a position is between the pillars of the haven in the road.
]]
function Module.isOnIsland(position: Vector3): boolean
	local island = Module.getIsland()
	if not island then
		return false
	end
	local hillPosition = HILL_CFRAME:PointToObjectSpace(position)
	local offset = Vector2.new(hillPosition.X, -hillPosition.Z - island.Distance)
	return offset.Magnitude < island.Reach - 1
end

--[[
	Turns a spot on the slope into a world position: studs right of the middle,
	studs off the surface, and studs up the slope.
]]
function Module.toWorld(across: number, height: number, distance: number): Vector3
	return HILL_CFRAME * Vector3.new(across, height, -distance)
end

--[[
	Returns the foot of a shop's doorway, level and looking out at the road. The
	room is behind it, along +Z.
]]
function Module.getShopFront(cubby: Cubby): CFrame
	local foot =
		Module.toWorld(cubby.Side * Module.getRampWidth() / 2, Module.CurbHeight, cubby.Distance)
	return CFrame.lookAlong(foot, Vector3.xAxis * -cubby.Side)
end

--[[
	Returns how far a haven reaches back from the road, secret room included.
]]
function Module.getHavenDepth(cubby: Cubby): number
	return Module.CubbyDepth + (if cubby.HasSecretRoom then Module.SecretRoomDepth else 0)
end

--[[
	Returns where the hidden way out is along the back wall, as an X in the space
	of the shop front.
]]
function Module.getBackExitX(cubby: Cubby): number
	return -cubby.Side * Module.BackExitOffset
end

--[[
	Returns how far out from the middle of the road a haven's trails set off, just
	behind its back wall.
]]
function Module.getTrailAcross(cubby: Cubby): number
	return Module.getRampWidth() / 2 + Module.getHavenDepth(cubby) + TRAIL_SETBACK
end

--[[
	Returns the middle line of the level ground right behind a haven, from the
	hidden door to where the trails set off up the hill.
]]
function Module.getLanding(cubby: Cubby): { Vector3 }
	local back = cubby.Side * (Module.getRampWidth() / 2 + Module.getHavenDepth(cubby))
	local across = cubby.Side * Module.getTrailAcross(cubby)
	local from = cubby.Distance - Module.BackExitOffset
	return {
		Vector3.new(back, 0, from),
		Vector3.new(across, 0, from),
		Vector3.new(across, 0, cubby.Distance),
	}
end

--[[
	Returns the middle line of every trail behind a haven, from its landing to the
	road, or none when the haven is a dead end. X is studs right of the middle of the road, and Z studs up the slope.
]]
function Module.getTrails(cubby: Cubby): { { Vector3 } }
	if not cubby.HasBackExit then
		return {}
	end
	local trailsByCubby = getPlan().Trails
	local known = trailsByCubby[cubby.Index]
	if known then
		return known
	end
	local trails: { { Vector3 } } = {}
	-- The routes move out with the wall.
	local shift = (getPlan().Width - ROUTES_WIDTH) / 2
	for _, route in TRAIL_ROUTES[(cubby.Index - 1) % #TRAIL_ROUTES + 1] do
		local corners =
			{ Vector3.new(cubby.Side * Module.getTrailAcross(cubby), 0, cubby.Distance) }
		for _, corner in route do
			table.insert(
				corners,
				Vector3.new(cubby.Side * (corner.X + shift), 0, cubby.Distance + corner.Y)
			)
		end
		table.insert(trails, getCurve(corners))
	end
	trailsByCubby[cubby.Index] = trails
	return trails
end

--[[
	Returns how far up the slope each of a haven's trails meets the road, lowest
	first.
]]
function Module.getTrailMouths(cubby: Cubby): { number }
	local mouths: { number } = {}
	for _, trail in Module.getTrails(cubby) do
		table.insert(mouths, trail[#trail].Z)
	end
	table.sort(mouths)
	return mouths
end

--[[
	Returns how far a spot is from a line of points, all in hill space.
]]
function Module.getDistanceToLine(line: { Vector3 }, spot: Vector3): number
	local nearest = math.huge
	for index = 2, #line do
		local from = line[index - 1]
		local along = line[index] - from
		local share = math.clamp((spot - from):Dot(along) / along:Dot(along), 0, 1)
		nearest = math.min(nearest, (from + along * share - spot).Magnitude)
	end
	return nearest
end

--[[
	Whether a spot beside the road is on a trail or closer to one than the
	clearance.
]]
function Module.isNearTrail(across: number, distance: number, clearance: number): boolean
	local reach = Module.TrailWidth / 2 + clearance
	local spot = Vector3.new(across, 0, distance)
	for _, cubby in Module.getCubbies() do
		local climb = distance - cubby.Distance
		if
			not cubby.HasBackExit
			or math.sign(across) ~= cubby.Side
			or climb < -Module.BackExitOffset - reach
			or climb > CUBBY_SPACING * 2
		then
			continue
		end
		if Module.getDistanceToLine(Module.getLanding(cubby), spot) < reach then
			return true
		end
		for _, trail in Module.getTrails(cubby) do
			if Module.getDistanceToLine(trail, spot) < reach then
				return true
			end
		end
	end
	return false
end

--[[
	Whether a position is past the finish line at the top.
]]
function Module.hasCrossed(position: Vector3): boolean
	return position.Z < Module.CrestPosition.Z - 1
end

--[[
	Whether the castle's gate is open to the truck, which it is from the moment the
	boss wakes up.
]]
function Module.isArenaOpen(): boolean
	local hill = workspace:FindFirstChild("Hill")
	return hill ~= nil and hill:GetAttribute("IsArenaOpen") == true
end

--[[
	Whether a runner is past the finish line while the truck still can't follow.
]]
function Module.isSafeAtTop(position: Vector3): boolean
	return Module.hasCrossed(position) and not Module.isArenaOpen()
end

--[[
	Turns a world position into X studs right of the middle, Y studs off the
	slope, and Z studs up the slope.
]]
function Module.toHill(position: Vector3): Vector3
	local hillPosition = HILL_CFRAME:PointToObjectSpace(position)
	return Vector3.new(hillPosition.X, hillPosition.Y, -hillPosition.Z)
end

function Module.isOnRamp(position: Vector3): boolean
	local hillPosition = Module.toHill(position)
	return math.abs(hillPosition.X) <= Module.getRampWidth() / 2
		and hillPosition.Y > -3
		and hillPosition.Z >= 0
		and hillPosition.Z <= Module.RampLength
end

function Module.isInBox(position: Vector3): boolean
	local offset = position - Module.BasePosition
	return math.abs(offset.X) < Module.SafePadSize.X / 2
		and math.abs(offset.Z) < Module.SafePadSize.Z / 2
end

--[[
	Whether a runner at this position is out of the truck's reach: in a shop, on
	the spawn pad, or past the finish line before the boss wakes up.
]]
function Module.isSheltered(position: Vector3): boolean
	if position.Z > 0 then
		return Module.isInBox(position)
	elseif Module.hasCrossed(position) then
		return not Module.isArenaOpen()
	end
	return math.abs(position.X) > Module.getRampWidth() / 2 + 1 or Module.isOnIsland(position)
end

--[[
	Whether a position is past the edge of the playable road, base, or summit.
]]
function Module.isInForest(position: Vector3): boolean
	local across = math.abs(position.X)
	if position.Z > 0 then
		return across > Module.BaseHalfWidth or position.Z > Module.BaseLength + 2
	elseif position.Z > Module.CrestPosition.Z then
		return across > Module.getRampWidth() / 2 + 5
	end
	return across > Module.SummitWidth / 2 + 3
		or position.Z < Module.CrestPosition.Z - Module.SummitDepth - 3
end

--[[
	Returns the index of the haven a position is inside, if any. The one in the
	road comes after all the others.
]]
function Module.findHaven(position: Vector3): number?
	local hillPosition = Module.toHill(position)
	if math.abs(hillPosition.X) <= Module.getRampWidth() / 2 + 1 then
		return if Module.isOnIsland(position) then #Module.getCubbies() + 1 else nil
	end
	for _, haven in Module.getCubbies() do
		if
			math.sign(hillPosition.X) == haven.Side
			and math.abs(hillPosition.X) <= Module.getRampWidth() / 2 + Module.getHavenDepth(haven)
			and math.abs(hillPosition.Z - haven.Distance) <= Module.CubbyHalfLength
		then
			return haven.Index
		end
	end
	return nil
end

return Module
