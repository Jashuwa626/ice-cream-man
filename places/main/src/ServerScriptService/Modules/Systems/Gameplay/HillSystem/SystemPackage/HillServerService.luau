--!strict

const TweenService = game:GetService("TweenService")

const CableCarServerService = require("./CableCarServerService")
const CastleBuilder = require("./CastleBuilder")
const CastleLooks = require("./CastleLooks")
const ForestHavenBuilder = require("./ForestHavenBuilder")
const HavenShell = require("./HavenShell")
const HavenTreats = require("./HavenTreats")
const HillCourse = require("./HillCourse")
const HillLayout = require("./HillLayout")
const HillTypes = require("./HillTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const ShopBuilder = require("./ShopBuilder")
const SundaeHavenBuilder = require("./SundaeHavenBuilder")
const TownHavenBuilder = require("./TownHavenBuilder")
const TownRoadBuilder = require("./TownRoadBuilder")
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")
const VolcanoHavenBuilder = require("./VolcanoHavenBuilder")
const VolcanoRoadBuilder = require("./VolcanoRoadBuilder")

type Surface = HillTypes.Surface
type HillTheme = HillTypes.HillTheme

const SLAB_THICKNESS = 4
const WALL_THICKNESS = 2
-- High enough that only a throw gets the truck over it.
const HEDGE_HEIGHT = 4
-- Studs a seawall leaves free at a shop's downhill and uphill sides.
const SHOP_GAP_BELOW = 1.6
const SHOP_GAP_ABOVE = 3.4
const RUNNER_WALL_HEIGHT = 70
const SHOULDER_WIDTH = 190
const SHOULDER_DROP = 0.4
-- The ground beside the road, as deep as the deepest shop, leaves a hole under
-- each one so its level floor stays clear of the slope.
const LOT_DEPTH = HillLayout.CubbyDepth + HillLayout.SecretRoomDepth + 2
const LINE_GAP = 0.8 -- from the middle of the road to each yellow line
const TRACK_LINE_GAP = 5
const TRACK_RAIL = Color3.fromRGB(196, 200, 208)
const TRACK_SLOT = Color3.fromRGB(58, 54, 64)
const BEND_HALF_WIDTH = 9
const BED_GUARD_HEIGHT = 40
const BLOOMS = { Color3.fromRGB(136, 132, 172), Color3.fromRGB(202, 188, 194) }
const BED_SOIL = Color3.fromRGB(92, 72, 58)
-- Bright on purpose: runners have to spot it from far down the road.
const TRAIL_FENCE_HEIGHT = 4.5
const TRAIL_FENCE_THICKNESS = 1.2
-- Room for the leaves that spill out of the hedges.
const TRAIL_FENCE_GAP = 1.2
-- How far a fence may lean into another trail before it is cut away.
const FENCE_SLACK = 0.3
const FENCE_SAMPLES = 8
const PIECES_PER_PILLAR = 4
const PEBBLES = {
	Color3.fromRGB(150, 142, 138),
	Color3.fromRGB(122, 112, 110),
	Color3.fromRGB(186, 168, 146),
}
const SPRINKLES = {
	Color3.fromRGB(240, 110, 150),
	Color3.fromRGB(120, 210, 186),
	Color3.fromRGB(250, 206, 96),
	Color3.fromRGB(164, 136, 226),
	Color3.fromRGB(104, 60, 50),
}
-- Tall enough for the driver's camera to fit under the sign.
const FINISH_HEIGHT = 38
const CURB_WIDTH = 0.8
const TRUCK_WALL_HEIGHT = 90
-- Studs a corner is cut back along each wall, about a truck's length.
const CORNER_CUT = 13
const CORNER_GUARD_HEIGHT = 24

const BOX_HEIGHT = 4
const BOX_DECK = Color3.fromRGB(178, 170, 154)
const BOX_FRAME = Color3.fromRGB(62, 64, 74)
const BOX_ACCENT = Color3.fromRGB(214, 170, 82)
const BOX_GLASS = Color3.fromRGB(178, 210, 220)
const BOX_GLASS_TRANSPARENCY = 0.6
const GATE_DROP = 5
const GATE_TWEEN = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)

local Module = {}

local map: Folder? = nil
local truckWall: BasePart? = nil

-- The rest are streets, with painted lines and shops, or the town of terraces.
local function isWild(theme: HillTheme): boolean
	return theme.Style == "Forest" or theme.Style == "Volcano"
end

-- Where walls meet, both would put a pillar on the corner.
local pillarSpots: { Vector3 } = {}

local function addBlock(name: string, cframe: CFrame, size: Vector3, look: Surface): Part
	local part = Shapes.block(name, size, cframe, look.Color, { Material = look.Material })
	part.CanCollide = true
	part.CanQuery = true
	part.Parent = map
	return part
end

local function addPaint(cframe: CFrame, size: Vector3, look: Surface)
	Shapes.block("Paint", size, cframe, look.Color, { Material = look.Material }).Parent = map
end

-- A rough-cut lump, turned any which way.
local function addChunk(name: string, cframe: CFrame, size: Vector3, look: Surface): Part
	local chunk = Shapes.block(name, size, cframe, look.Color, { Material = look.Material })
	chunk.Parent = map
	return chunk
end

local function onSlope(across: number, height: number, distance: number): CFrame
	return HillLayout.HillCFrame * CFrame.new(across, height, -distance)
end

-- Stops only runners, so a thrown truck still sails into the forest.
local function addRunnerWall(cframe: CFrame, size: Vector3): Part
	local wall = Shapes.block("RunnerWall", size, cframe, Color3.new(1, 1, 1), { Transparency = 1 })
	wall.CanCollide = true
	-- Only seen by checks in the Runner group, since no other group touches it.
	wall.CanQuery = true
	wall.CollisionGroup = "RunnerWall"
	wall.CastShadow = false
	wall.Parent = map
	return wall
end

-- Stops only the truck.
local function addTruckGuard(cframe: CFrame, size: Vector3)
	local guard =
		Shapes.block("TruckGuard", size, cframe, Color3.new(1, 1, 1), { Transparency = 1 })
	guard.CanCollide = true
	guard.CastShadow = false
	guard.CollisionGroup = "TruckGuard"
	guard.Parent = map
end

-- Cuts a corner off with a slanted wall, so a truck slides around it instead of
-- wedging its nose in. The corner opens toward the signs of its X and Z.
local function cutCorner(corner: CFrame, openX: number, openZ: number)
	local inward = Vector3.new(openX, 0, openZ).Unit
	local length = CORNER_CUT * math.sqrt(2)
	local depth = length / 2
	local middle = Vector3.yAxis * (CORNER_GUARD_HEIGHT / 2 - 2)
		+ Vector3.new(openX, 0, openZ) * (CORNER_CUT / 2)
		- inward * (depth / 2)
	addTruckGuard(
		corner * CFrame.lookAlong(middle, inward),
		Vector3.new(length, CORNER_GUARD_HEIGHT, depth)
	)
end

local function claimPillarSpot(spot: Vector3): boolean
	for _, taken in pillarSpots do
		if (taken - spot).Magnitude < 2.4 then
			return false
		end
	end
	table.insert(pillarSpots, spot)
	return true
end

-- Clients cover a forest hedge with leaves. A seawall gets a square coping and
-- pillars, as many as its length calls for unless told otherwise.
local function finishHedge(hedge: Part, theme: HillTheme, pillarCount: number?)
	if theme.Style == "Forest" then
		hedge:AddTag("Hedge")
		return
	elseif theme.Style == "Volcano" then
		VolcanoRoadBuilder.addRocks(map :: Folder, hedge)
		return
	end
	local isAlongX = hedge.Size.X > hedge.Size.Z
	local length = math.max(hedge.Size.X, hedge.Size.Z)
	local along = hedge.CFrame * CFrame.Angles(0, if isAlongX then 0 else math.rad(90), 0)
	local top = hedge.Size.Y / 2
	local cap = Shapes.block(
		"WallCap",
		Vector3.new(length, 0.7, 2.7),
		along * CFrame.new(0, top + 0.2, 0),
		theme.Curb.Color,
		{ Material = theme.Curb.Material }
	)
	cap.Parent = map
	local pillars = pillarCount or math.max(math.round(length / 14), 1)
	if pillars == 0 then
		return
	end
	for pillar = 0, pillars do
		local x = -length / 2 + length * pillar / pillars
		if not claimPillarSpot((along * CFrame.new(x, top, 0)).Position) then
			continue
		end
		addChunk(
			"Pillar",
			along * CFrame.new(x, 0.4, 0),
			Vector3.new(2.8, hedge.Size.Y + 0.8, 2.8),
			theme.Hedge
		)
		addChunk(
			"PillarCap",
			along * CFrame.new(x, top + 1.1, 0),
			Vector3.new(3.4, 0.6, 3.4),
			theme.Curb
		)
	end
end

-- Ground from the road's wall outward, between two distances up the slope.
local function addShoulder(
	side: number,
	near: number,
	width: number,
	from: number,
	to: number,
	theme: HillTheme
)
	addBlock(
		"Shoulder",
		onSlope(side * (near + width / 2), -SHOULDER_DROP - 15, (from + to) / 2),
		Vector3.new(width, 30, to - from),
		theme.Grass
	)
end

-- A clearing has no roof, so a boosted runner could sail over its sides and back
-- into the trees.
local function wallClearing(cubby: HillLayout.Cubby, front: CFrame)
	local depth = HillLayout.getHavenDepth(cubby)
	local half = HillLayout.CubbyHalfLength
	local height = HavenShell.WallHeight + RUNNER_WALL_HEIGHT / 2
	for _, side in { -1, 1 } do
		addRunnerWall(
			front * CFrame.new(side * (half - 0.5), height, depth / 2),
			Vector3.new(1, RUNNER_WALL_HEIGHT, depth)
		)
	end
	addRunnerWall(
		front * CFrame.new(0, height, depth),
		Vector3.new(half * 2, RUNNER_WALL_HEIGHT, 1)
	)
end

local function buildHaven(cubby: HillLayout.Cubby, theme: HillTheme)
	if theme.Style == "Forest" then
		ForestHavenBuilder.build(map :: Folder, cubby)
	elseif theme.Style == "Volcano" then
		VolcanoHavenBuilder.build(map :: Folder, cubby)
	elseif theme.Style == "Town" then
		TownHavenBuilder.build(map :: Folder, cubby)
	elseif theme.Style == "IceCream" then
		SundaeHavenBuilder.build(map :: Folder, cubby)
	else
		ShopBuilder.build(map :: Folder, cubby, theme)
	end
	HavenTreats.dress(map :: Folder, cubby, theme.Id, theme.Style)
	local front = HillLayout.getShopFront(cubby)
	addRunnerWall(
		front * CFrame.new(0, HavenShell.WallHeight + RUNNER_WALL_HEIGHT / 2, 1),
		Vector3.new(HillLayout.CubbyHalfLength * 2, RUNNER_WALL_HEIGHT, 2)
	)
	if isWild(theme) or theme.Style == "Town" or theme.Style == "IceCream" then
		wallClearing(cubby, front)
	end
	if not cubby.HasSecretRoom then
		addShoulder(
			cubby.Side,
			HillLayout.getRampWidth() / 2 + HillLayout.CubbyDepth,
			LOT_DEPTH - HillLayout.CubbyDepth,
			cubby.Distance - HillLayout.CubbyHalfLength,
			cubby.Distance + HillLayout.CubbyHalfLength,
			theme
		)
	end
end

-- A fence along a trail: a low hedge to see, and a tall wall no runner clears.
local function addTrailFence(cframe: CFrame, length: number, isAcross: boolean, theme: HillTheme)
	local function getSize(height: number): Vector3
		return if isAcross
			then Vector3.new(length, height, TRAIL_FENCE_THICKNESS)
			else Vector3.new(TRAIL_FENCE_THICKNESS, height, length)
	end
	local hedge = addBlock(
		"Hedge",
		cframe * CFrame.new(0, TRAIL_FENCE_HEIGHT / 2 - 1, 0),
		getSize(TRAIL_FENCE_HEIGHT + 2),
		theme.Hedge
	)
	finishHedge(hedge, theme)
	addRunnerWall(cframe * CFrame.new(0, RUNNER_WALL_HEIGHT / 2, 0), getSize(RUNNER_WALL_HEIGHT))
end

-- Leaves over the trail's mouth hide it from the road. Only the truck finds
-- something solid behind them.
local function addTrailMouth(cubby: HillLayout.Cubby, distance: number, theme: HillTheme)
	local across = cubby.Side * (HillLayout.getRampWidth() / 2 + WALL_THICKNESS / 2)
	for index = 0, 5 do
		addChunk(
			"TrailMouth",
			onSlope(across, 1.8 + index // 3 * 2.8, distance + (index % 3 - 1) * 1.9)
				* CFrame.Angles(index % 2 * 0.2 - 0.1, index * 0.7, 0),
			Vector3.new(2.6, 3.4, 2.8),
			{
				Color = theme.Brush:Lerp(Color3.new(1, 1, 1), index % 3 * 0.06),
				Material = Enum.Material.SmoothPlastic,
			}
		)
	end
	local guard = Shapes.block(
		"TruckGuard",
		Vector3.new(WALL_THICKNESS, RUNNER_WALL_HEIGHT, HillLayout.BackExitWidth + 1),
		onSlope(across, RUNNER_WALL_HEIGHT / 2, distance),
		Color3.new(1, 1, 1),
		{ Transparency = 1 }
	)
	guard.CanCollide = true
	guard.CastShadow = false
	guard.CollisionGroup = "TruckGuard"
	guard.Parent = map
end

-- One short piece of fence beside a winding trail, between two spots in hill space.
local function addCurveFence(from: Vector3, to: Vector3, hasPillar: boolean, theme: HillTheme)
	local middle = (from + to) / 2
	local flat = Vector3.new(to.X - from.X, 0, from.Z - to.Z)
	local cframe = HillLayout.HillCFrame
		* CFrame.lookAlong(Vector3.new(middle.X, HillLayout.CurbHeight, -middle.Z), flat)
	-- Pieces overlap a little, so a bend leaves no gap between them.
	local length = flat.Magnitude + 0.7
	local hedge = addBlock(
		"Hedge",
		cframe * CFrame.new(0, TRAIL_FENCE_HEIGHT / 2 - 1, 0),
		Vector3.new(TRAIL_FENCE_THICKNESS, TRAIL_FENCE_HEIGHT + 2, length),
		theme.Hedge
	)
	finishHedge(hedge, theme, if hasPillar then nil else 0)
	addRunnerWall(
		cframe * CFrame.new(0, RUNNER_WALL_HEIGHT / 2, 0),
		Vector3.new(TRAIL_FENCE_THICKNESS, RUNNER_WALL_HEIGHT, length)
	)
end

-- Fences one side of a line, leaving out whatever would stand in a trail.
local function fenceLine(
	line: { Vector3 },
	side: number,
	reach: number,
	isOpen: (spot: Vector3) -> boolean,
	theme: HillTheme
)
	local function getEdge(index: number): Vector3
		local along = line[math.min(index + 1, #line)] - line[math.max(index - 1, 1)]
		return line[index] + along.Unit:Cross(Vector3.yAxis) * side * reach
	end
	for index = 2, #line do
		local from = getEdge(index - 1)
		local to = getEdge(index)
		local first: number? = nil
		local last = 0
		for sample = 0, FENCE_SAMPLES do
			local share = sample / FENCE_SAMPLES
			if not isOpen(from:Lerp(to, share)) then
				first = first or share
				last = share
			end
		end
		if first and last > first then
			addCurveFence(
				from:Lerp(to, first),
				from:Lerp(to, last),
				index % PIECES_PER_PILLAR == 0,
				theme
			)
		end
	end
end

local function paveLine(line: { Vector3 }, drop: number, path: Surface)
	local width = HillLayout.TrailWidth
	local height = HillLayout.CurbHeight - 1.5 - drop
	for index = 2, #line do
		local from = line[index - 1]
		local to = line[index]
		local middle = (from + to) / 2
		local flat = Vector3.new(to.X - from.X, 0, from.Z - to.Z)
		addBlock(
			"Trail",
			HillLayout.HillCFrame * CFrame.lookAlong(Vector3.new(middle.X, height, -middle.Z), flat),
			Vector3.new(width, 3, flat.Magnitude),
			path
		)
		-- Fills the wedge each bend leaves on its outside.
		local joint = addBlock(
			"Trail",
			onSlope(from.X, height - 0.03, from.Z) * CFrame.Angles(0, 0, math.pi / 2),
			Vector3.new(3, width, width),
			path
		)
		joint.Shape = Enum.PartType.Cylinder
	end
end

-- The way out behind a haven: a level landing at its back wall, then trails that
-- wind up the hill behind the houses and back to the road.
local function buildTrail(cubby: HillLayout.Cubby, theme: HillTheme)
	local side = cubby.Side
	local width = HillLayout.TrailWidth
	local reach = width / 2 + TRAIL_FENCE_GAP
	local path = if theme.Style == "Forest" then theme.Road else theme.Sidewalk
	local near = HillLayout.getRampWidth() / 2
	local back = near + HillLayout.getHavenDepth(cubby)

	-- The landing is level like the haven's floor, so it is placed from there.
	local front = HillLayout.getShopFront(cubby)
	local down = -side
	local landingLength = HillLayout.BackExitOffset + width / 2 + 1
	local outer = HillLayout.getTrailAcross(cubby) - near
	addBlock(
		"Trail",
		front * CFrame.new(down * landingLength / 2, -3, (back - near + outer + width / 2) / 2),
		Vector3.new(landingLength, 6, outer + width / 2 - (back - near)),
		path
	)
	local wallDepth = outer + reach - (back - near)
	addTrailFence(
		front * CFrame.new(down * (landingLength + 0.6), 0, back - near + wallDepth / 2),
		wallDepth,
		false,
		theme
	)
	addTrailFence(
		front * CFrame.new(down * landingLength / 2, 0, outer + reach),
		landingLength,
		true,
		theme
	)
	local innerDepth = outer - reach - (back - near)
	if innerDepth > 1 then
		addTrailFence(
			front * CFrame.new(-down * 0.6, 0, back - near + innerDepth / 2),
			innerDepth,
			false,
			theme
		)
	end

	local trails = HillLayout.getTrails(cubby)
	local landing = HillLayout.getLanding(cubby)
	local function isOpen(spot: Vector3): boolean
		local inside = reach - FENCE_SLACK
		if
			math.abs(spot.X) < near + WALL_THICKNESS
			or HillLayout.getDistanceToLine(landing, spot) < inside
		then
			return true
		end
		for _, trail in trails do
			if HillLayout.getDistanceToLine(trail, spot) < inside then
				return true
			end
		end
		return false
	end
	for index, trail in trails do
		-- Each trail lies a hair lower than the last, so forks don't flicker.
		paveLine(trail, (index - 1) * 0.06, path)
		fenceLine(trail, -1, reach, isOpen, theme)
		fenceLine(trail, 1, reach, isOpen, theme)
		addTrailMouth(cubby, trail[#trail].Z, theme)
	end
end

local function buildHedges(cubbies: { HillLayout.Cubby }, side: number, theme: HillTheme)
	local across = side * (HillLayout.getRampWidth() / 2 + WALL_THICKNESS / 2)
	-- A seawall stops short of a shop, or its leaning end pillar stands in front of
	-- the window. The runner wall still closes the gap.
	local isWall = not isWild(theme)
	local function addHedge(from: number, to: number, belowGap: number?, aboveGap: number?)
		addShoulder(
			side,
			HillLayout.getRampWidth() / 2 + WALL_THICKNESS,
			LOT_DEPTH - WALL_THICKNESS,
			from,
			to,
			theme
		)
		local middle = (from + to) / 2
		local low = from + (if isWall then belowGap or 0 else 0)
		local high = to - (if isWall then aboveGap or 0 else 0)
		local hedge = addBlock(
			"Hedge",
			onSlope(across, HEDGE_HEIGHT / 2 - 0.5, (low + high) / 2),
			Vector3.new(WALL_THICKNESS, HEDGE_HEIGHT + 1, high - low),
			theme.Hedge
		)
		finishHedge(hedge, theme)
		addRunnerWall(
			onSlope(across, RUNNER_WALL_HEIGHT / 2, middle),
			Vector3.new(WALL_THICKNESS, RUNNER_WALL_HEIGHT, to - from)
		)
	end

	local from = 0
	local belowGap = 0
	local halfMouth = HillLayout.BackExitWidth / 2
	for _, cubby in cubbies do
		if cubby.Side == side then
			addHedge(from, cubby.Distance - HillLayout.CubbyHalfLength, belowGap, SHOP_GAP_BELOW)
			from = cubby.Distance + HillLayout.CubbyHalfLength
			belowGap = SHOP_GAP_ABOVE
			for _, mouth in HillLayout.getTrailMouths(cubby) do
				addHedge(from, mouth - halfMouth, belowGap)
				belowGap = 0
				addShoulder(
					side,
					HillLayout.getRampWidth() / 2 + WALL_THICKNESS,
					LOT_DEPTH - WALL_THICKNESS,
					mouth - halfMouth,
					mouth + halfMouth,
					theme
				)
				from = mouth + halfMouth
			end
		end
	end
	addHedge(from, HillLayout.RampLength, belowGap)
end

-- The haven in the road. Octagonal, so a truck that clips it slides off.
local function buildIsland(theme: HillTheme)
	local island = HillLayout.getIsland()
	if not island then
		return
	end
	if theme.Style == "IceCream" then
		SundaeHavenBuilder.buildIsland(map :: Folder, island)
	else
		VolcanoHavenBuilder.buildIsland(map :: Folder, island)
	end
	for turn = 0, 1 do
		local guard = Shapes.block(
			"TruckGuard",
			Vector3.new(island.Reach * 1.85, RUNNER_WALL_HEIGHT, island.Reach * 1.85),
			onSlope(0, RUNNER_WALL_HEIGHT / 2 - 1, island.Distance)
				* CFrame.Angles(0, turn * math.pi / 4, 0),
			Color3.new(1, 1, 1),
			{ Transparency = 1 }
		)
		guard.CanCollide = true
		guard.CastShadow = false
		guard.CollisionGroup = "TruckGuard"
		guard.Parent = map
	end
end

-- Tire ruts and pebbles, or sauce and sprinkles. Nothing here collides, so it is
-- only for the eye.
local function dressRoad(theme: HillTheme)
	local isSweet = theme.Style == "IceCream"
	local random = Random.new(7)
	local length = HillLayout.RampLength
	local half = HillLayout.getRoadWidth() / 2
	for _, side in { -1, 1 } do
		for index = 0, 45 do
			local distance = (index + 0.5) * length / 46
			local sway = math.sin(distance * 0.03) * 3
			addChunk(
				"Rut",
				onSlope(side * 4.6 + sway, -0.02, distance)
					* CFrame.Angles(0, -math.atan(math.cos(distance * 0.03) * 0.09), 0),
				Vector3.new(2, 0.1, 13),
				theme.Curb
			)
			-- Grass creeps over the edge, so the road has no straight side.
			addChunk(
				"Verge",
				onSlope(side * (half + random:NextNumber(-1, 0.6)), 0.1, distance)
					* CFrame.Angles(0, random:NextNumber(-0.25, 0.25), 0),
				Vector3.new(random:NextNumber(3, 5), 0.7, random:NextNumber(7, 12)),
				theme.Grass
			)
		end
	end
	for _ = 1, 150 do
		local size = random:NextNumber(0.4, 1.3)
		local across = random:NextNumber(-half, half)
		local pebble = addChunk(
			"Pebble",
			onSlope(across, size * 0.1, random:NextNumber(2, length - 2))
				* CFrame.Angles(random:NextNumber(-0.4, 0.4), random:NextNumber(0, 6), 0),
			if isSweet
				then Vector3.new(size * 2.4, 0.4, 0.45)
				else Vector3.new(size * 1.3, size * 0.7, size),
			{
				Color = if isSweet
					then SPRINKLES[random:NextInteger(1, #SPRINKLES)]
					else PEBBLES[random:NextInteger(1, #PEBBLES)],
				Material = if isSweet then Enum.Material.SmoothPlastic else Enum.Material.Slate,
			}
		)
		pebble.CastShadow = false
	end
end

-- Rails with the cable slot between them, and a turntable at each end.
local function buildCableTrack(from: number, to: number, theme: HillTheme)
	local first = math.max(from - 11, 1)
	local length = to + 11 - first
	local middle = first + length / 2
	addPaint(onSlope(0, 0.02, middle), Vector3.new(7, 0.1, length), theme.Sidewalk)
	for _, across in { -2.2, 0, 2.2 } do
		Shapes.block(
			"Track",
			Vector3.new(if across == 0 then 0.35 else 0.6, 0.14, length),
			onSlope(across, 0.05, middle),
			if across == 0 then TRACK_SLOT else TRACK_RAIL
		).Parent =
			map
	end
	for _, distance in { from, to } do
		Shapes.column("Turntable", 20, 0.1, onSlope(0, 0.01, distance), theme.Curb.Color).Parent =
			map
		Shapes.column("Turntable", 18.6, 0.12, onSlope(0, 0.01, distance), theme.Sidewalk.Color).Parent =
			map
	end
end

local function buildFlowerBed(bed: HillCourse.FlowerBed, theme: HillTheme)
	local wall = HillLayout.getRampWidth() / 2
	for rowIndex, row in HillCourse.BedRows do
		local length = HillCourse.getBedLength() * row.Share
		local distance = bed.Distance + row.Offset
		local across = bed.Side * (wall - length / 2)
		Shapes.block(
			"BedCurb",
			Vector3.new(length, 1.5, HillCourse.BedRowDepth),
			onSlope(across, 0.45, distance),
			theme.Curb.Color,
			{ Material = theme.Curb.Material }
		).Parent =
			map
		Shapes.block(
			"BedSoil",
			Vector3.new(length - 0.8, 1.5, HillCourse.BedRowDepth + 0.1),
			onSlope(across, 0.6, distance),
			BED_SOIL,
			{ Material = Enum.Material.Ground }
		).Parent =
			map
		local shrubs = math.floor(length / 3.2)
		for shrub = 1, shrubs do
			local x = bed.Side * (wall - length + length * (shrub - 0.5) / shrubs)
			addChunk(
				"Shrub",
				onSlope(x, 1.7, distance) * CFrame.Angles(0, shrub % 3 * 0.2 - 0.2, 0),
				Vector3.new(3, 1.7, HillCourse.BedRowDepth - 0.8),
				{
					Color = theme.Brush:Lerp(Color3.new(1, 1, 1), shrub % 2 * 0.06),
					Material = Enum.Material.SmoothPlastic,
				}
			)
			-- One flower color to a row, on every other shrub.
			if shrub % 2 == 0 then
				addChunk(
					"Bloom",
					onSlope(x, 2.6, distance) * CFrame.Angles(0.1, 0.5, 0),
					Vector3.new(1.8, 0.7, 2),
					{
						Color = BLOOMS[rowIndex % #BLOOMS + 1],
						Material = Enum.Material.SmoothPlastic,
					}
				)
			end
		end
		-- Runners push through the flowers. Only the truck has to go around.
		local guard = Shapes.block(
			"TruckGuard",
			Vector3.new(length, BED_GUARD_HEIGHT, HillCourse.BedRowDepth),
			onSlope(across, BED_GUARD_HEIGHT / 2, distance),
			Color3.new(1, 1, 1),
			{ Transparency = 1 }
		)
		guard.CanCollide = true
		guard.CastShadow = false
		guard.CollisionGroup = "TruckGuard"
		guard.Parent = map
	end
end

-- The crooked block: red bricks, a winding line on each side of the lane, and
-- flower beds to swerve around.
local function buildCurves(course: HillCourse.Course, theme: HillTheme)
	local from = HillCourse.CurvesFrom
	local to = HillCourse.CurvesTo
	addPaint(
		onSlope(0, 0.03, (from + to) / 2),
		Vector3.new(HillLayout.getRoadWidth(), 0.1, to - from),
		theme.Bump
	)
	local step = 4.5
	for _, side in { -1, 1 } do
		for distance = from, to - step, step do
			local low = HillCourse.getBend(course, distance) + side * BEND_HALF_WIDTH
			local high = HillCourse.getBend(course, distance + step) + side * BEND_HALF_WIDTH
			addPaint(
				onSlope((low + high) / 2, 0.06, distance + step / 2)
					* CFrame.Angles(0, -math.atan2(high - low, step), 0),
				Vector3.new(0.8, 0.12, math.sqrt((high - low) ^ 2 + step ^ 2) + 0.3),
				theme.EdgeLine
			)
		end
	end
	for _, bed in course.Beds do
		buildFlowerBed(bed, theme)
	end
end

local function buildRoad(theme: HillTheme)
	local course = HillCourse.get(theme.Id)
	local length = HillLayout.RampLength
	local width = HillLayout.getRampWidth()
	local roadEdge = HillLayout.getRoadWidth() / 2

	addBlock(
		"Road",
		onSlope(0, -SLAB_THICKNESS / 2, length / 2),
		Vector3.new(width + WALL_THICKNESS * 2, SLAB_THICKNESS, length),
		theme.Road
	)
	for _, side in { -1, 1 } do
		if theme.Style == "Beach" or theme.Style == "City" then
			addPaint(
				onSlope(
					side * (if course.CableTrack then TRACK_LINE_GAP else LINE_GAP),
					0.01,
					length / 2
				),
				Vector3.new(0.7, 0.1, length),
				theme.CenterLine
			)
			addPaint(
				onSlope(side * (roadEdge - 1.4), 0.03, length / 2),
				Vector3.new(0.8, 0.1, length),
				theme.EdgeLine
			)
		end
		local height = HillLayout.CurbHeight
		addBlock(
			"Sidewalk",
			onSlope(side * (roadEdge + HillLayout.SidewalkWidth / 2), height - 1, length / 2),
			Vector3.new(HillLayout.SidewalkWidth, 2, length),
			theme.Sidewalk
		)
		addPaint(
			onSlope(side * (roadEdge + CURB_WIDTH / 2), height - 0.95, length / 2),
			Vector3.new(CURB_WIDTH + 0.1, 2, length),
			theme.Curb
		)
		addShoulder(side, width / 2 + LOT_DEPTH, SHOULDER_WIDTH - LOT_DEPTH, -4, length + 4, theme)
	end

	if theme.Style == "Forest" or theme.Style == "IceCream" then
		dressRoad(theme)
	elseif theme.Style == "Volcano" then
		VolcanoRoadBuilder.dress(map :: Folder)
	elseif theme.Style == "Town" then
		TownRoadBuilder.build(map :: Folder, course, theme)
	end
	if #course.Beds > 0 then
		buildCurves(course, theme)
	end
	if course.CableTrack then
		buildCableTrack(course.CableTrack.From, course.CableTrack.To, theme)
	end

	local cubbies = HillLayout.getCubbies()
	for _, cubby in cubbies do
		buildHaven(cubby, theme)
		if cubby.HasBackExit then
			buildTrail(cubby, theme)
		end
	end
	buildHedges(cubbies, -1, theme)
	buildHedges(cubbies, 1, theme)
	if #course.Obstacles > 0 then
		buildIsland(theme)
	end
end

-- Fences a flat area on the sides given, with a hedge below and a runner wall
-- above.
local function addBorder(position: Vector3, length: number, isAcross: boolean, theme: HillTheme)
	local function getSize(height: number): Vector3
		return if isAcross then Vector3.new(length, height, 2) else Vector3.new(2, height, length)
	end
	local hedge = addBlock(
		"Hedge",
		CFrame.new(position + Vector3.yAxis * (HEDGE_HEIGHT / 2)),
		getSize(HEDGE_HEIGHT),
		theme.Hedge
	)
	finishHedge(hedge, theme)
	addRunnerWall(
		CFrame.new(position + Vector3.yAxis * (RUNNER_WALL_HEIGHT / 2)),
		getSize(RUNNER_WALL_HEIGHT)
	)
end

-- A checkered line under an arch. Behind it stands a wall only the driver and
-- the truck run into.
local function buildFinish(theme: HillTheme)
	local crest = HillLayout.CrestPosition
	local tile = 3
	for column = 0, HillLayout.getRampWidth() / tile - 1 do
		for row = 0, 1 do
			local x = -HillLayout.getRampWidth() / 2 + (column + 0.5) * tile
			addPaint(
				CFrame.new(crest + Vector3.new(x, 0.05, -1.5 - row * tile)),
				Vector3.new(tile, 0.14, tile),
				if (column + row) % 2 == 0 then theme.EdgeLine else theme.Bump
			)
		end
	end
	local front = CFrame.lookAlong(crest - Vector3.zAxis * 3, Vector3.zAxis)
	for _, side in { -1, 1 } do
		local x = side * (HillLayout.getRampWidth() / 2 - 1.5)
		local function addPost(name: string, height: number, size: Vector3, look: Surface)
			addChunk(name, front * CFrame.new(x, height, 0), size, look)
		end
		addPost("FinishPost", FINISH_HEIGHT / 2, Vector3.new(2.6, FINISH_HEIGHT, 2.6), theme.Hedge)
		addPost("FinishFoot", 1.5, Vector3.new(3.8, 3, 3.8), theme.Curb)
		addPost("FinishCap", FINISH_HEIGHT + 0.4, Vector3.new(3.8, 0.8, 3.8), theme.Curb)
	end
	Trim.sign(
		map :: Folder,
		front,
		Vector2.new(0, FINISH_HEIGHT - 4),
		Vector2.new(HillLayout.getRampWidth() - 6, 6),
		"KEEP OUT!",
		theme.HutScoops[1],
		theme.Door.Color
	)

	local wall = Shapes.block(
		"TruckWall",
		Vector3.new(HillLayout.SummitWidth, TRUCK_WALL_HEIGHT, 4),
		CFrame.new(crest + Vector3.new(0, TRUCK_WALL_HEIGHT / 2 - 8, -2)),
		Color3.new(1, 1, 1),
		{ Transparency = 1 }
	)
	wall.CanCollide = true
	wall.CastShadow = false
	wall.CollisionGroup = "TruckWall"
	wall.Parent = map
	truckWall = wall
	for _, side in { -1, 1 } do
		cutCorner(onSlope(side * HillLayout.getRampWidth() / 2, 0, HillLayout.RampLength), -side, 1)
	end
end

local function buildArsenal(theme: HillTheme)
	local spots = table.clone(HillLayout.LauncherSpots)
	table.insert(spots, HillLayout.GoalPosition)
	for index, position in spots do
		local width = if index == #spots then 20 else 13
		for step = 0, 2 do
			Shapes.column(
				"Pedestal",
				width * (1 - step * 0.25),
				0.3,
				CFrame.new(position + Vector3.yAxis * (0.15 + step * 0.25)),
				if step % 2 == 0 then theme.Door.Color else theme.HutScoops[step + 2]
			).Parent =
				map
		end
	end
	-- A beam of light over the Golden Scoop, to spot from the bottom of the hill.
	Shapes.column(
		"GoalBeacon",
		9,
		260,
		CFrame.new(HillLayout.ScoopPerch + Vector3.yAxis * 130),
		theme.Goal.Color,
		{ Material = theme.Goal.Material, Transparency = 0.75 }
	).Parent =
		map
end

local function buildSummit(theme: HillTheme)
	local crest = HillLayout.CrestPosition
	local width = HillLayout.SummitWidth
	local depth = HillLayout.SummitDepth
	local middle = crest - Vector3.zAxis * (depth / 2)
	local look = CastleLooks.get(theme.Style)

	addBlock(
		"Summit",
		CFrame.new(middle - Vector3.yAxis * (SLAB_THICKNESS / 2)),
		Vector3.new(width, SLAB_THICKNESS, depth),
		{ Color = look.Floor, Material = look.FloorMaterial }
	)
	CastleBuilder.build(map :: Folder, theme, SHOULDER_WIDTH + HillLayout.getRampWidth() / 2)

	addBorder(crest - Vector3.zAxis * (depth - 1), width, true, theme)
	local shoulderWidth = (width - HillLayout.getRampWidth()) / 2 - WALL_THICKNESS
	for _, side in { -1, 1 } do
		addBorder(middle + Vector3.xAxis * side * (width / 2 - 1), depth, false, theme)
		cutCorner(CFrame.new(crest + Vector3.new(side * (width / 2 - 1), 0, -depth + 1)), -side, 1)
		cutCorner(CFrame.new(crest + Vector3.new(side * (width / 2 - 1), 0, -1)), -side, -1)
		addBorder(
			crest + Vector3.xAxis * side * (width / 2 - shoulderWidth / 2) - Vector3.zAxis,
			shoulderWidth,
			true,
			theme
		)
	end

	buildFinish(theme)
	buildArsenal(theme)
end

-- The same box on every map, so runners always know where a match begins.
local function buildSafePad()
	local center = HillLayout.BasePosition
	local half = HillLayout.SafePadSize / 2

	local function addPiece(name: string, position: Vector3, size: Vector3, color: Color3): Part
		local piece = Shapes.block(name, size, CFrame.new(center + position), color)
		piece.Parent = map
		return piece
	end

	local function addPost(x: number, z: number, height: number)
		addPiece("BoxPost", Vector3.new(x, height / 2, z), Vector3.new(1.2, height, 1.2), BOX_FRAME)
		addPiece("BoxCap", Vector3.new(x, height + 0.15, z), Vector3.new(1.6, 0.3, 1.6), BOX_ACCENT)
	end

	-- A side of the box: posts with glass between them, under a rail.
	local function addSide(from: Vector3, to: Vector3, panels: number)
		local along = to - from
		local middle = (from + to) / 2
		local across = Vector3.new(math.abs(along.X), 0, math.abs(along.Z))
		local glass = addPiece(
			"BoxGlass",
			middle + Vector3.yAxis * (BOX_HEIGHT / 2),
			across + Vector3.new(0.3, BOX_HEIGHT, 0.3),
			BOX_GLASS
		)
		glass.Transparency = BOX_GLASS_TRANSPARENCY
		glass.CanCollide = true
		addPiece(
			"BoxRail",
			middle + Vector3.yAxis * BOX_HEIGHT,
			across + Vector3.new(0.6, 0.3, 0.6),
			BOX_DECK
		)
		for panel = 1, panels - 1 do
			local spot = from + along * (panel / panels)
			addPost(spot.X, spot.Z, BOX_HEIGHT)
		end
	end

	addPiece("BoxDeck", Vector3.yAxis * 0.05, Vector3.new(half.X * 2, 0.3, half.Z * 2), BOX_DECK)
	addPiece(
		"BoxStart",
		Vector3.new(0, 0.1, -half.Z + 0.6),
		Vector3.new(half.X * 2, 0.3, 1.2),
		BOX_ACCENT
	)
	-- Arrows that point uphill.
	for row = 0, 2 do
		for _, side in { -1, 1 } do
			Shapes.block(
				"BoxArrow",
				Vector3.new(5, 0.3, 0.9),
				CFrame.new(center + Vector3.new(side * 1.6, 0.1, row * 4 - 3))
					* CFrame.Angles(0, math.rad(side * -40), 0),
				BOX_FRAME
			).Parent =
				map
		end
	end

	local backLeft = Vector3.new(-half.X, 0, half.Z)
	local backRight = Vector3.new(half.X, 0, half.Z)
	local frontLeft = Vector3.new(-half.X, 0, -half.Z)
	local frontRight = Vector3.new(half.X, 0, -half.Z)
	addSide(backLeft, backRight, 4)
	addSide(frontLeft, backLeft, 2)
	addSide(frontRight, backRight, 2)
	for _, corner in { backLeft, backRight } do
		addPost(corner.X, corner.Z, BOX_HEIGHT)
	end
	for _, corner in { frontLeft, frontRight } do
		addPost(corner.X, corner.Z, BOX_HEIGHT + 2.6)
	end

	-- One smooth block in place of the posts, or a truck snags on each of them.
	addTruckGuard(
		CFrame.new(center + Vector3.yAxis * (CORNER_GUARD_HEIGHT / 2 - 2)),
		Vector3.new(half.X * 2 + 2, CORNER_GUARD_HEIGHT, half.Z * 2 + 2)
	)
end

local function buildBase(theme: HillTheme)
	local halfWidth = HillLayout.BaseHalfWidth
	local length = HillLayout.BaseLength

	addBlock(
		"BaseGrass",
		CFrame.new(0, -SHOULDER_DROP - 15, 130),
		Vector3.new(SHOULDER_WIDTH * 2 + HillLayout.getRampWidth(), 30, 268),
		theme.BaseGround
	)
	addBlock(
		"BaseFloor",
		CFrame.new(0, -SLAB_THICKNESS / 2, length / 2),
		Vector3.new(halfWidth * 2, SLAB_THICKNESS, length),
		theme.BaseFloor
	)
	addBorder(Vector3.new(0, 0, length), halfWidth * 2, true, theme)
	local shoulderWidth = halfWidth - HillLayout.getRampWidth() / 2
	for _, side in { -1, 1 } do
		addBorder(Vector3.new(side * halfWidth, 0, length / 2), length, false, theme)
		addBorder(
			Vector3.new(side * (halfWidth - shoulderWidth / 2), 0, 0),
			shoulderWidth,
			true,
			theme
		)
		cutCorner(CFrame.new(side * (halfWidth - 1), 0, length - 1), -side, -1)
		cutCorner(CFrame.new(side * (halfWidth - 1), 0, 1), -side, 1)
	end
	buildSafePad()
end

--[[
	Replaces the map with one built from the layout in the theme's look, and
	returns its folder.
]]
function Module:Build(theme: HillTheme): Folder
	if map then
		map:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Hill"
	folder:SetAttribute("MapId", theme.Id)
	map = folder
	HillLayout.usePlan(theme.Id)
	table.clear(pillarSpots)
	buildBase(theme)
	buildRoad(theme)
	buildSummit(theme)
	folder.Parent = workspace
	local track = HillCourse.get(theme.Id).CableTrack
	if track then
		CableCarServerService:Place(track.From, track.To)
	else
		CableCarServerService:Remove()
	end
	return folder
end

--[[
	Opens the castle to the truck, or shuts it out again.
]]
function Module:SetArenaOpen(isOpen: boolean)
	assert(map, "Build a map before opening its arena")
	map:SetAttribute("IsArenaOpen", isOpen)
	if truckWall then
		truckWall.CanCollide = not isOpen
	end
end

-- The glass across the front of the box, which sinks into the ground to open.
local function moveGate(isClosed: boolean)
	assert(map, "Build a map before moving its gate")
	local gate = map:FindFirstChild("BoxGate")
	if not gate then
		local folder = Instance.new("Folder")
		folder.Name = "BoxGate"
		local width = HillLayout.SafePadSize.X - 1.2
		local front = HillLayout.BasePosition - Vector3.zAxis * HillLayout.SafePadSize.Z / 2
		local sunk = front - Vector3.yAxis * GATE_DROP
		local glass = Shapes.block(
			"GateGlass",
			Vector3.new(width, BOX_HEIGHT, 0.3),
			CFrame.new(sunk + Vector3.yAxis * (BOX_HEIGHT / 2)),
			BOX_GLASS,
			{ Transparency = BOX_GLASS_TRANSPARENCY }
		)
		glass.Parent = folder
		Shapes.block(
			"GateRail",
			Vector3.new(width, 0.4, 0.6),
			CFrame.new(sunk + Vector3.yAxis * BOX_HEIGHT),
			BOX_ACCENT
		).Parent =
			folder
		folder.Parent = map
		gate = folder
	end
	for _, part in (gate :: Instance):GetChildren() do
		if part:IsA("BasePart") then
			local height = if part.Name == "GateRail" then BOX_HEIGHT else BOX_HEIGHT / 2
			local y = HillLayout.BasePosition.Y + height - (if isClosed then 0 else GATE_DROP)
			local goal = Vector3.new(part.Position.X, y, part.Position.Z)
			TweenService:Create(part, GATE_TWEEN, { Position = goal }):Play()
		end
	end
end

--[[
	Shuts the runners' box, with whoever is inside still in it, or opens it. The
	walls around a shut box are taller than any jump or grapple.
]]
function Module:SetBoxClosed(isClosed: boolean)
	assert(map, "Build a map before closing its box")
	moveGate(isClosed)
	for _, wall in map:GetChildren() do
		if wall.Name == "BoxWall" then
			wall:Destroy()
		end
	end
	if not isClosed then
		return
	end
	local size = HillLayout.SafePadSize
	local middle = HillLayout.BasePosition + Vector3.yAxis * (RUNNER_WALL_HEIGHT / 2)
	for _, side in { -1, 1 } do
		addRunnerWall(
			CFrame.new(middle + Vector3.xAxis * side * size.X / 2),
			Vector3.new(1, RUNNER_WALL_HEIGHT, size.Z + 1)
		).Name =
			"BoxWall"
		addRunnerWall(
			CFrame.new(middle + Vector3.zAxis * side * size.Z / 2),
			Vector3.new(size.X + 1, RUNNER_WALL_HEIGHT, 1)
		).Name =
			"BoxWall"
	end
end

return Module
