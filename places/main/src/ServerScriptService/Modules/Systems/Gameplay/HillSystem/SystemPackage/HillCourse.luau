--!strict

const HillLayout = require("./HillLayout")

export type Obstacle = {
	Kind: "Island",
	Across: number,
	Distance: number,
}

-- Flowers reaching out from one side of the road, which trucks have to steer
-- around and runners can cut through.
export type FlowerBed = {
	Side: number, -- the side it grows from
	Distance: number,
}

export type Passage = "Alley" | "Tunnel"

-- A row of houses across the slope. A Street has houses on one side only, and leaves
-- the stairs and the road beside them free. An Open row has a few at both walls. A
-- Hall also stands across the stairs. Trucks without upgrades turn wide, so every row
-- leaves far more room than one needs.
export type Terrace = {
	Side: number, -- the wall it is built against, and the passage is at
	Distance: number,
	Kind: "Street" | "Open" | "Hall",
	Look: "Homes" | "Market" | "Hall" | "Ruins" | "Gardens" | "Windmills",
	Passage: Passage?, -- only for runners
}

export type Opening = {
	Across: number,
	Width: number,
	IsForTrucks: boolean,
}

export type Course = {
	Obstacles: { Obstacle },
	Beds: { FlowerBed },
	Terraces: { Terrace },
	-- The stretch a cable car goes up and down, if the map has one.
	CableTrack: { From: number, To: number }?,
}

-- Beds sit midway between havens, so no door opens into one. Each is on the far
-- side from the haven below it.
const BED_COUNT = 5
const FIRST_BED_DISTANCE = HillLayout.FirstCubbyDistance + HillLayout.CubbySpacing * 2.5
const PASS_DISTANCE = 6
-- Studs from the edge of an island to the middle of a truck going around it.
const ISLAND_CLEARANCE = 8
-- Studs in front of a terrace and behind it where a truck or a runner lines up
-- with an opening.
const TRUCK_TAIL = 5
const TRUCK_APPROACH = 12
-- More than how near a bot comes before it turns to its next step, or it would turn
-- inside a passage and press against the wall.
const RUNNER_APPROACH = 6.5
-- Studs from a corner to the middle of a truck, so its tail clears it in a turn.
const TRUCK_MARGIN = 9
-- What a passage is worth to a runner, since no truck fits.
const PASSAGE_BONUS = 24
-- Studs over which the road swings between the middle and the first and last turn.
const ROAD_START = 80
const ROAD_FINISH = 76

-- What a straight road counts for, and what each thing to steer around adds. An island
-- takes two turns to get past.
const STRAIGHT_CHALLENGE = 0.75
const TURN_CHALLENGE = 0.06
const ISLAND_TURNS = 2
const USUAL_LENGTH = 540
const MOST_CHALLENGE = 2

local Module = {}

-- Studs past the middle of the road that a bed's tip reaches. Below 0 it ends before
-- the middle, which leaves a truck most of the road to swing through.
Module.BedTip = -7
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
Module.BendAcross = 9
Module.CurvesFrom = FIRST_BED_DISTANCE - HillLayout.CubbySpacing / 2
Module.CurvesTo = Module.CurvesFrom + HillLayout.CubbySpacing * BED_COUNT

Module.TerraceDepth = 14
Module.StairsWidth = 16
Module.HallReach = 10 -- how far past the middle a hall reaches
Module.OpenWidth = 46 -- the middle of an open row
Module.RoadSwing = 24 -- how far from the middle the road swings
-- Inset is from the wall to the middle. The alley is hidden at the edge. The tunnel
-- is in the open, narrower, and comes out in the bend of the road.
const PASSAGES: { [Passage]: { Inset: number, Width: number } } = {
	Alley = { Inset = 8.5, Width = 5 },
	Tunnel = { Inset = 24, Width = 4 },
}
Module.Passages = PASSAGES

const OPEN_ROAD: Course = {
	Obstacles = {},
	Beds = {},
	Terraces = {},
}

local function getBeds(): { FlowerBed }
	local beds: { FlowerBed } = {}
	for index = 1, BED_COUNT do
		table.insert(beds, {
			Side = if index % 2 == 1 then -1 else 1,
			Distance = FIRST_BED_DISTANCE + HillLayout.CubbySpacing * (index - 1),
		})
	end
	return beds
end

const CROOKED_STREET: Course = {
	Obstacles = {},
	Beds = getBeds(),
	Terraces = {},
	CableTrack = { From = 14, To = 164 },
}

const LAVA_TRACK: Course = {
	Obstacles = {
		{ Kind = "Island", Across = 0, Distance = HillLayout.VolcanoIsland.Distance },
	},
	Beds = {},
	Terraces = {},
}

const SUNDAE_TRACK: Course = {
	Obstacles = {
		{ Kind = "Island", Across = 0, Distance = HillLayout.SundaeIsland.Distance },
	},
	Beds = {},
	Terraces = {},
}

-- Rows sit midway between havens. The ones that are not open wind the road, and the
-- open ones between give it room for a wide curve. The last one has houses on one side
-- only, because a hidden trail comes out across from them.
const WINDING_TOWN: Course = {
	Obstacles = {},
	Beds = {},
	Terraces = {
		{ Side = -1, Distance = 96, Kind = "Street", Look = "Homes" },
		{ Side = -1, Distance = 164, Kind = "Open", Look = "Market", Passage = "Alley" },
		{ Side = 1, Distance = 232, Kind = "Hall", Look = "Hall" },
		{ Side = 1, Distance = 300, Kind = "Open", Look = "Ruins" },
		{ Side = -1, Distance = 368, Kind = "Street", Look = "Gardens", Passage = "Tunnel" },
		{ Side = -1, Distance = 436, Kind = "Street", Look = "Windmills" },
	},
}

const COURSES: { [string]: Course? } = {
	SanFrancisco = CROOKED_STREET,
	MountKaboom = LAVA_TRACK,
	StarfallSteps = WINDING_TOWN,
	SundaeSummit = SUNDAE_TRACK,
}

--[[
	Returns what is on a map's road. Maps without a course of their own share one.
]]
function Module.get(mapId: unknown): Course
	return if typeof(mapId) == "string" then COURSES[mapId] or OPEN_ROAD else OPEN_ROAD
end

--[[
	Returns how hard a map is to climb, where 1 is a road of the usual length with a few
	turns. Longer and more winding maps have more.
]]
function Module.getChallenge(course: Course, length: number): number
	local turns = #course.Beds + #course.Terraces + #course.Obstacles * ISLAND_TURNS
	local challenge = (STRAIGHT_CHALLENGE + TURN_CHALLENGE * turns) * length / USUAL_LENGTH
	return math.min(challenge, MOST_CHALLENGE)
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
	return HillLayout.getRampWidth() / 2 + Module.BedTip
end

function Module.isInBed(
	course: Course,
	across: number,
	distance: number,
	clearance: number
): boolean
	for _, bed in course.Beds do
		for _, row in Module.BedRows do
			local tip = Module.getBedLength() * row.Share - HillLayout.getRampWidth() / 2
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
	Returns the ways past a terrace: the stairs and the road around its end, or the
	open middle, and the passage if it has one.
]]
function Module.getOpenings(terrace: Terrace): { Opening }
	local half = HillLayout.getRampWidth() / 2
	local openings: { Opening } = {}
	if terrace.Kind == "Open" then
		table.insert(openings, { Across = 0, Width = Module.OpenWidth, IsForTrucks = true })
	else
		local reach = if terrace.Kind == "Hall" then -Module.HallReach else Module.StairsWidth / 2
		table.insert(openings, {
			Across = -terrace.Side * (half - reach) / 2,
			Width = half + reach,
			IsForTrucks = true,
		})
	end
	if terrace.Passage then
		local passage = PASSAGES[terrace.Passage :: Passage]
		table.insert(openings, {
			Across = terrace.Side * (half - passage.Inset),
			Width = passage.Width,
			IsForTrucks = false,
		})
	end
	return openings
end

--[[
	Whether a spot is in a terrace's houses, or closer to them than the clearance.
	The passages count as part of the houses.
]]
function Module.isInTerrace(
	course: Course,
	across: number,
	distance: number,
	clearance: number
): boolean
	for _, terrace in course.Terraces do
		if math.abs(distance - terrace.Distance) >= Module.TerraceDepth / 2 + clearance then
			continue
		end
		local isOpen = false
		for _, opening in Module.getOpenings(terrace) do
			local reach = opening.Width / 2 - clearance
			if opening.IsForTrucks and math.abs(across - opening.Across) < reach then
				isOpen = true
			end
		end
		if not isOpen then
			return true
		end
	end
	return false
end

-- Where to go through an opening. A wide one has room to keep to a side.
local function getAcross(opening: Opening, from: Vector3, margin: number): number
	if not opening.IsForTrucks then
		return opening.Across
	end
	local reach = opening.Width / 2 - margin
	return opening.Across + math.clamp(from.X - opening.Across, -reach, reach)
end

-- Lower is better: how far around it is, and what the traveler thinks of it.
local function rateOpening(opening: Opening, terrace: Terrace, from: Vector3, goal: Vector3): number
	local spot = Vector3.new(opening.Across, 0, terrace.Distance)
	local length = ((spot - from) * Vector3.new(1, 0, 1)).Magnitude
		+ ((goal - spot) * Vector3.new(1, 0, 1)).Magnitude
	return length - (if opening.IsForTrucks then 0 else PASSAGE_BONUS)
end

--[[
	Returns where to go next on the way to a goal past the terraces: in front of
	the best opening in the next one, through it, or the goal itself when none is
	in between. X is studs across and Z studs up the slope.
]]
function Module.getWayThroughTerraces(
	course: Course,
	from: Vector3,
	goal: Vector3,
	traveler: "Runner" | "Truck"
): Vector3
	local heading = if goal.Z >= from.Z then 1 else -1
	local halfDepth = Module.TerraceDepth / 2
	local approach = halfDepth + (if traveler == "Truck" then TRUCK_APPROACH else RUNNER_APPROACH)
	-- How far off an opening's middle still fits through it, and how far to aim for.
	local slack = if traveler == "Truck" then 4.5 else 1.4
	local margin = if traveler == "Truck" then TRUCK_MARGIN else slack + 1
	local nearest: Terrace? = nil
	local nearestAhead = math.huge
	for _, terrace in course.Terraces do
		local ahead = (terrace.Distance - from.Z) * heading
		local isBetween = ahead > -halfDepth and (goal.Z - terrace.Distance) * heading > -halfDepth
		-- A truck stays straight until its tail is out too.
		if traveler == "Truck" and ahead <= -halfDepth and ahead > -halfDepth - TRUCK_TAIL then
			for _, opening in Module.getOpenings(terrace) do
				if math.abs(from.X - opening.Across) < opening.Width / 2 - slack then
					return Vector3.new(
						getAcross(opening, from, margin),
						0,
						terrace.Distance + heading * approach
					)
				end
			end
		end
		if isBetween and ahead < nearestAhead then
			nearest = terrace
			nearestAhead = ahead
		end
	end
	if not nearest then
		return goal
	end
	local isInside = nearestAhead < halfDepth
	local best: Opening? = nil
	local bestRating = math.huge
	for _, opening in Module.getOpenings(nearest) do
		if traveler == "Truck" and not opening.IsForTrucks then
			continue
		end
		-- Already between the walls, so only the way it is in counts.
		local offset = math.abs(from.X - opening.Across)
		local rating = if isInside then offset else rateOpening(opening, nearest, from, goal)
		if rating < bestRating then
			best = opening
			bestRating = rating
		end
	end
	assert(best, "Every terrace has a way for trucks")
	local isLinedUp = math.abs(from.X - best.Across) < best.Width / 2 - slack
	local isClose = nearestAhead <= approach + 2
	local side = if isInside or isClose and isLinedUp then heading else -heading
	return Vector3.new(getAcross(best, from, margin), 0, nearest.Distance + side * approach)
end

--[[
	Returns the middle of the winding road past the terraces, as studs across. It
	swings wide around the end of every full row, and every turn is a gentle one.
]]
function Module.getRoadAcross(course: Course, distance: number): number
	local fromDistance, fromAcross = -math.huge, 0
	for _, terrace in course.Terraces do
		if terrace.Kind == "Open" then
			continue
		end
		if fromDistance == -math.huge then
			fromDistance = terrace.Distance - ROAD_START
		end
		local across = -terrace.Side * Module.RoadSwing
		if distance <= terrace.Distance then
			local share =
				math.clamp((distance - fromDistance) / (terrace.Distance - fromDistance), 0, 1)
			return math.lerp(fromAcross, across, (1 - math.cos(share * math.pi)) / 2)
		end
		fromDistance = terrace.Distance
		fromAcross = across
	end
	local share = math.clamp((distance - fromDistance) / ROAD_FINISH, 0, 1)
	return math.lerp(fromAcross, 0, (1 - math.cos(share * math.pi)) / 2)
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
		if #course.Terraces > 0 then
			return Module.getWayThroughTerraces(course, from, goal, "Truck")
		end
		return Module.getWayAroundIsland(course, from, goal)
	end
	return Vector3.new(
		-best.Side * Module.BendAcross,
		0,
		best.Distance + heading * PASS_DISTANCE * 1.5
	)
end

return Module
