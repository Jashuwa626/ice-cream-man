--!strict

const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)

const ROAD_COINS = 6
-- How far along a trail its coins are, well away from both ends so they only show
-- to somebody who takes it.
const TRAIL_COIN_SHARES = { 0.35, 0.72 }
-- Trails are as short as 30 studs, and the sack must not stand on a coin.
const SACK_CLEARANCE = 9
-- On top of the paving.
const SACK_HEIGHT = 0.7
const COIN_HEIGHT = 3
const CLOSEST = 40
const EDGE_MARGIN = 4
const FIRST_DISTANCE = 16
const LAST_DISTANCE = HillLayout.RampLength - 14
const OBSTACLE_CLEARANCE = 9
const TRIES_PER_COIN = 30

local Module = {}

local function isFree(spot: Vector2, taken: { Vector2 }, course: HillCourse.Course): boolean
	for _, other in taken do
		if (other - spot).Magnitude < CLOSEST then
			return false
		end
	end
	for _, obstacle in course.Obstacles do
		local middle = Vector2.new(obstacle.Across, obstacle.Distance)
		if (middle - spot).Magnitude < OBSTACLE_CLEARANCE then
			return false
		end
	end
	return not HillCourse.isInBed(course, spot.X, spot.Y, 2)
		and not HillCourse.isInTerrace(course, spot.X, spot.Y, 2)
end

local function addTrailSpots(random: Random, spots: { Vector3 })
	for _, cubby in HillLayout.getCubbies() do
		if not cubby.HasBackExit then
			continue
		end
		local trails = HillLayout.getTrails(cubby)
		local trail = trails[random:NextInteger(1, #trails)]
		for _, share in TRAIL_COIN_SHARES do
			local spot = trail[math.round(#trail * share)]
			table.insert(spots, HillLayout.toWorld(spot.X, COIN_HEIGHT, spot.Z))
		end
	end
end

--[[
	Returns where the coins go: a few random spots on the road, far apart and
	clear of the course, and a few along the trails behind the havens.
]]
function Module.getSpots(random: Random, course: HillCourse.Course): { Vector3 }
	local taken: { Vector2 } = {}
	local spots: { Vector3 } = {}
	local reach = HillLayout.getRoadWidth() / 2 - EDGE_MARGIN
	for _ = 1, ROAD_COINS * TRIES_PER_COIN do
		if #spots == ROAD_COINS then
			break
		end
		local spot = Vector2.new(
			random:NextNumber(-reach, reach),
			random:NextNumber(FIRST_DISTANCE, LAST_DISTANCE)
		)
		if isFree(spot, taken, course) then
			table.insert(taken, spot)
			table.insert(spots, HillLayout.toWorld(spot.X, COIN_HEIGHT, spot.Y))
		end
	end
	addTrailSpots(random, spots)
	return spots
end

-- The spot of a trail with the most room around it, and how much that is.
local function findRoom(trail: { Vector3 }, coins: { Vector3 }): (Vector3, number)
	local best, most = Vector3.zero, 0
	const last = #trail - math.ceil(#trail * TRAIL_COIN_SHARES[1] / 2)
	for index = math.ceil(#trail * TRAIL_COIN_SHARES[1] / 2), last do
		local spot = HillLayout.toWorld(trail[index].X, SACK_HEIGHT, trail[index].Z)
		local room = math.huge
		for _, coin in coins do
			room = math.min(room, (coin - spot).Magnitude)
		end
		if room > most then
			best, most = spot, room
		end
	end
	return best, most
end

--[[
	Returns where this round's sack stands: along a random trail, clear of the coins, or
	nil on a hill without room for it.
]]
function Module.getSackSpot(random: Random, coins: { Vector3 }): Vector3?
	local free: { Vector3 } = {}
	for _, cubby in HillLayout.getCubbies() do
		for _, trail in HillLayout.getTrails(cubby) do
			local spot, room = findRoom(trail, coins)
			if room >= SACK_CLEARANCE then
				table.insert(free, spot)
			end
		end
	end
	return if #free > 0 then free[random:NextInteger(1, #free)] else nil
end

return Module
