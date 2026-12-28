--!strict

const HillLayout = require("./HillLayout")

export type Obstacle = {
	Kind: "Bump" | "Ramp" | "Mushroom" | "Island",
	Across: number,
	Distance: number,
}

-- Flowers reaching out from one side of the road, which trucks have to steer
-- around and runners can cut through.
export type FlowerBed = {
	Side: number, -- the side it grows from
	Distance: number,
}

export type Course = {
	Obstacles: { Obstacle },
	Beds: { FlowerBed },
	-- The stretch a cable car goes up and down, if the map has one.
	CableTrack: { From: number, To: number }?,
}

-- Beds sit midway between havens, so no door opens into one. Each is on the far
-- side from the haven below it.
const BED_DISTANCES = { 172.5, 217.5, 262.5, 307.5, 352.5 }
const PASS_DISTANCE = 6
-- Studs from the edge of an island to the middle of a truck going around it.
const ISLAND_CLEARANCE = 8

local Module = {}

-- Studs past the middle of the road that a bed's tip reaches.
Module.BedTip = 2
-- A bed tapers toward its tip: each row is a share of its full length.
Module.BedRows = {
	{ Offset = 0, Share = 1 },
	{ Offset = 5, Share = 0.72 },
	{ Offset = -5, Share = 0.72 },
	{ Offset = 9.4, Share = 0.42 },
	{ Offset = -9.4, Share = 0.42 },
}
Module.BedRowDepth = 5
-- Where the middle of the road is beside a bed.
Module.BendAcross = 12.5
Module.CurvesFrom = BED_DISTANCES[1] - 22.5
Module.CurvesTo = BED_DISTANCES[#BED_DISTANCES] + 22.5

const OPEN_ROAD: Course = {
	Obstacles = {
		{ Kind = "Bump", Across = 9, Distance = 82 },
		{ Kind = "Mushroom", Across = -6, Distance = 127 },
		{ Kind = "Ramp", Across = 0, Distance = 172 },
		{ Kind = "Bump", Across = -9, Distance = 217 },
		{ Kind = "Mushroom", Across = 6, Distance = 262 },
		{ Kind = "Ramp", Across = 0, Distance = 307 },
		{ Kind = "Bump", Across = 9, Distance = 352 },
		{ Kind = "Mushroom", Across = 0, Distance = 392 },
	},
	Beds = {},
}

local function getBeds(): { FlowerBed }
	local beds: { FlowerBed } = {}
	for index, distance in BED_DISTANCES do
		table.insert(beds, { Side = if index % 2 == 1 then -1 else 1, Distance = distance })
	end
	return beds
end

const CROOKED_STREET: Course = {
	Obstacles = {
		{ Kind = "Bump", Across = 14, Distance = 82 },
		{ Kind = "Bump", Across = -14, Distance = 116 },
		{ Kind = "Mushroom", Across = 15, Distance = 128 },
		{ Kind = "Mushroom", Across = -14, Distance = 386 },
		{ Kind = "Ramp", Across = 6, Distance = 400 },
	},
	Beds = getBeds(),
	CableTrack = { From = 14, To = 146 },
}

const LAVA_TRACK: Course = {
	Obstacles = {
		{ Kind = "Bump", Across = 9, Distance = 82 },
		{ Kind = "Mushroom", Across = 7, Distance = 128 },
		{ Kind = "Ramp", Across = -4, Distance = 178 },
		{ Kind = "Island", Across = 0, Distance = HillLayout.VolcanoIsland.Distance },
		{ Kind = "Mushroom", Across = -13, Distance = 296 },
		{ Kind = "Ramp", Across = 3, Distance = 326 },
		{ Kind = "Bump", Across = -7, Distance = 366 },
		{ Kind = "Mushroom", Across = 9, Distance = 398 },
	},
	Beds = {},
}

const COURSES: { [string]: Course? } = { SanFrancisco = CROOKED_STREET, MountKaboom = LAVA_TRACK }

--[[
	Returns what is on a map's road. Maps without a course of their own share one.
]]
function Module.get(mapId: unknown): Course
	return if typeof(mapId) == "string" then COURSES[mapId] or OPEN_ROAD else OPEN_ROAD
end

--[[
	Returns the course of the map that is built right now.
]]
function Module.getCurrent(): Course
	local hill = workspace:FindFirstChild("Hill")
	return Module.get(hill and hill:GetAttribute("MapId"))
end

--[[
	Returns how far across the road a bed reaches, from its side's wall.
]]
function Module.getBedLength(): number
	return HillLayout.RampWidth / 2 + Module.BedTip
end

function Module.isInBed(
	course: Course,
	across: number,
	distance: number,
	clearance: number
): boolean
	for _, bed in course.Beds do
		for _, row in Module.BedRows do
			local tip = Module.getBedLength() * row.Share - HillLayout.RampWidth / 2
			local isLevel = math.abs(distance - bed.Distance - row.Offset)
				< Module.BedRowDepth / 2 + clearance
			if isLevel and across * bed.Side > -tip - clearance then
				return true
			end
		end
	end
	return false
end

--[[
	Returns the middle of the lane on the curves, as studs across the road.
]]
function Module.getBend(course: Course, distance: number): number
	local first = course.Beds[1]
	if not first or distance < Module.CurvesFrom or distance > Module.CurvesTo then
		return 0
	end
	local spacing = HillLayout.CubbySpacing
	return -first.Side
		* Module.BendAcross
		* math.cos((distance - first.Distance) / spacing * math.pi)
end

--[[
	Returns where to go to get past the haven in the road, or the goal itself when
	that is not in the way.
]]
function Module.getWayAroundIsland(course: Course, from: Vector3, goal: Vector3): Vector3
	for _, obstacle in course.Obstacles do
		if obstacle.Kind ~= "Island" then
			continue
		end
		local reach = HillLayout.VolcanoIsland.Reach + ISLAND_CLEARANCE
		local heading = math.sign(goal.Z - from.Z)
		local ahead = (obstacle.Distance - from.Z) * heading
		local isBetween = ahead > -reach and ahead < math.abs(goal.Z - from.Z) + reach
		-- Where a straight line to the goal passes the island.
		local share = math.clamp(ahead / math.max(math.abs(goal.Z - from.Z), 1), 0, 1)
		local crossing = from.X + (goal.X - from.X) * share
		if isBetween and math.abs(crossing) < reach then
			local side = if math.abs(from.X) > 4 then math.sign(from.X) else 1
			return Vector3.new(side * (reach + 1), 0, obstacle.Distance + heading * reach)
		end
	end
	return goal
end

--[[
	Returns where to steer on the way to a goal: the gap beside the next bed in
	between, or the goal itself. X is studs across and Z studs up the slope.
]]
function Module.getWaypoint(course: Course, from: Vector3, goal: Vector3): Vector3
	local heading = math.sign(goal.Z - from.Z)
	local best: FlowerBed? = nil
	local bestAhead = math.huge
	for _, bed in course.Beds do
		local ahead = (bed.Distance - from.Z) * heading
		local isBetween = ahead > -PASS_DISTANCE and ahead < math.abs(goal.Z - from.Z)
		if isBetween and ahead < bestAhead then
			best = bed
			bestAhead = ahead
		end
	end
	if not best then
		return Module.getWayAroundIsland(course, from, goal)
	end
	return Vector3.new(
		-best.Side * Module.BendAcross,
		0,
		best.Distance + heading * PASS_DISTANCE * 1.5
	)
end

return Module
