--!strict

const HillCourse = require("./HillCourse")
const HillLayout = require("./HillLayout")
const HillTypes = require("./HillTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")

type HillTheme = HillTypes.HillTheme

type House = {
	From: number, -- studs right of the middle
	To: number,
	Height: number,
	Roof: "Dome" | "Vault" | "Garden" | "Flat",
	Wall: Color3,
}

const WHITEWASH = Color3.fromRGB(238, 234, 226)
const CREAM = Color3.fromRGB(230, 212, 184)
const TERRACOTTA = Color3.fromRGB(202, 122, 84)
const ROSE = Color3.fromRGB(218, 168, 150)
const BLUE = Color3.fromRGB(38, 92, 164)
const BLUE_DEEP = Color3.fromRGB(28, 62, 116)
const STONE = Color3.fromRGB(176, 164, 148)
const STONE_LIGHT = Color3.fromRGB(206, 196, 180)
const TIMBER = Color3.fromRGB(110, 82, 62)
const IRON = Color3.fromRGB(52, 52, 60)
const MARBLE = Color3.fromRGB(214, 208, 196)
const AWNING = { Color3.fromRGB(206, 74, 62), WHITEWASH }
const GLOW = Color3.fromRGB(255, 196, 112)
const LAMP = Color3.fromRGB(255, 178, 92)
const BLOSSOM = { Color3.fromRGB(206, 62, 126), Color3.fromRGB(226, 98, 150) }
const LEAF = Color3.fromRGB(74, 112, 62)

const FOUNDATION = 6
const HOUSE_FLOOR = 8.6
const TALL_HOUSE = 11
const STEP_LENGTH = 2.6
const STEP_LIFT = 0.34 -- how far a step's edge stands off the slope
const ROAD_WIDTH = 15
const BORDER = 1
const ROAD_PIECE = 4
const ROAD_OVERLAP = 1.6 -- fills the wedge between two pieces on the outside of a turn
const CORNER = 3 -- how round the ends of a row are, so trucks glide off them
const GUARD_HEIGHT = 60
const PASSAGE_HEIGHT = 7
const TUNNEL_HEIGHT = 5.8
const RUIN_HEIGHT = 5.5
const HALL_WIDTH = 20
const HALL_HEIGHT = 13
const HALL_CLEARING = 38 -- studs of plaza on each side of the hall, without stairs
const BULB_SPACING = 2.4

local Module = {}

local map: Instance = workspace

local function onSlope(across: number, height: number, distance: number): CFrame
	return HillLayout.HillCFrame * CFrame.new(across, height, -distance)
end

-- Level with the horizon, unlike the ground. Looks down the hill.
local function onLevel(across: number, height: number, distance: number): CFrame
	return CFrame.lookAlong(HillLayout.toWorld(across, 0, distance), Vector3.zAxis)
		* CFrame.new(0, height, 0)
end

local function add(part: BasePart): BasePart
	part.Parent = map
	return part
end

local function addSolid(size: Vector3, cframe: CFrame, color: Color3): BasePart
	local part = Shapes.block("Terrace", size, cframe, color, { Material = Enum.Material.Plaster })
	part.CanCollide = true
	part.CanQuery = true
	return add(part)
end

local function addGuard(from: number, to: number, distance: number, group: string, bottom: number)
	local guard = Shapes.block(
		group,
		Vector3.new(to - from, GUARD_HEIGHT, HillCourse.TerraceDepth),
		onLevel((from + to) / 2, bottom + GUARD_HEIGHT / 2, distance),
		WHITEWASH,
		{ Transparency = 1 }
	)
	guard.CanCollide = true
	guard.CastShadow = false
	guard.CollisionGroup = group
	add(guard)
end

local function addLantern(cframe: CFrame, hasLight: boolean)
	add(Shapes.block("Lantern", Vector3.new(0.9, 1.3, 0.9), cframe, GLOW, {
		Material = Enum.Material.Neon,
	}))
	add(Shapes.block("Lantern", Vector3.new(1.3, 0.3, 1.3), cframe * CFrame.new(0, 0.8, 0), IRON))
	local foot = add(
		Shapes.block("Lantern", Vector3.new(1.3, 0.2, 1.3), cframe * CFrame.new(0, -0.7, 0), IRON)
	)
	if hasLight then
		local light = Instance.new("PointLight")
		light.Color = LAMP
		light.Range = 30
		light.Brightness = 0.75
		light.Parent = foot
	end
end

-- Paint for the winding road: a pale border with cobbles on top.
local function paveRoad(course: HillCourse.Course, theme: HillTheme)
	for index = 0, math.floor(HillLayout.RampLength / ROAD_PIECE) - 1 do
		local from = index * ROAD_PIECE
		local start = Vector2.new(HillCourse.getRoadAcross(course, from), from)
		local finish =
			Vector2.new(HillCourse.getRoadAcross(course, from + ROAD_PIECE), from + ROAD_PIECE)
		local middle = (start + finish) / 2
		local along = finish - start
		local turn = CFrame.Angles(0, -math.atan2(along.X, along.Y), 0)
		-- Neighbors overlap, so every other one lies a hair higher and none flicker.
		local lift = 0.05 + index % 2 * 0.012
		for layer, look in { theme.EdgeLine, theme.CenterLine } do
			local width = ROAD_WIDTH + (if layer == 1 then BORDER * 2 else 0)
			add(
				Shapes.block(
					"Paint",
					Vector3.new(width, 0.1, along.Magnitude + ROAD_OVERLAP),
					onSlope(middle.X, lift + (layer - 1) * 0.1, middle.Y) * turn,
					look.Color,
					{ Material = look.Material }
				)
			)
		end
	end
end

-- Straight up the middle, wherever the road is not.
local function addStairs(course: HillCourse.Course)
	local width = HillCourse.StairsWidth
	local clear = (width + ROAD_WIDTH) / 2 + BORDER + 1
	for step = 0, math.floor(HillLayout.RampLength / STEP_LENGTH) - 1 do
		local distance = (step + 0.5) * STEP_LENGTH
		local isInPlaza = false
		for _, terrace in course.Terraces do
			isInPlaza = isInPlaza
				or terrace.Kind == "Hall"
					and math.abs(distance - terrace.Distance) < HALL_CLEARING
		end
		if isInPlaza or math.abs(HillCourse.getRoadAcross(course, distance)) < clear then
			continue
		end
		local foot = onLevel(0, STEP_LIFT - 0.8, distance)
		add(
			Shapes.block(
				"Step",
				Vector3.new(width, 1.6, STEP_LENGTH + 0.3),
				foot,
				if step % 2 == 0 then STONE else STONE_LIGHT,
				{ Material = Enum.Material.Limestone }
			)
		)
		-- A whitewashed edge, so every step shows at night.
		add(
			Shapes.block(
				"Step",
				Vector3.new(width + 0.1, 0.3, 0.45),
				foot * CFrame.new(0, 0.72, -STEP_LENGTH / 2),
				WHITEWASH
			)
		)
	end
end

local function addBlossom(random: Random, spot: CFrame, width: number)
	for index = 0, math.floor(width / 1.3) do
		local x = -width / 2 + index * 1.3
		local hang = random:NextNumber(1, 3.2)
		add(
			Shapes.block(
				"Blossom",
				Vector3.new(1.7, hang, 0.9),
				spot
					* CFrame.new(x, -hang / 2, random:NextNumber(-0.3, 0.2))
					* CFrame.Angles(0, random:NextNumber(-0.4, 0.4), random:NextNumber(-0.2, 0.2)),
				if index % 4 == 3 then LEAF else BLOSSOM[index % 2 + 1]
			)
		)
	end
end

local function addRoof(house: House, distance: number, random: Random)
	local width = house.To - house.From
	local depth = HillCourse.TerraceDepth
	local top = onLevel((house.From + house.To) / 2, house.Height, distance)
	if house.Roof == "Dome" then
		local size = math.min(width, depth) - 2
		add(Shapes.column("Drum", size, 1.8, top * CFrame.new(0, 0.9, 0), WHITEWASH))
		add(
			Shapes.puff(
				"Dome",
				Vector3.new(size - 0.6, size * 0.86, size - 0.6),
				top * CFrame.new(0, 1.8, 0),
				BLUE
			)
		)
		add(Shapes.column("Finial", 1, 1.2, top * CFrame.new(0, size * 0.43 + 2, 0), WHITEWASH))
	elseif house.Roof == "Vault" then
		local vault = Shapes.block(
			"Vault",
			Vector3.new(depth - 0.6, width - 1, width - 1),
			top * CFrame.Angles(0, math.pi / 2, 0),
			house.Wall,
			{ Material = Enum.Material.Plaster }
		)
		vault.Shape = Enum.PartType.Cylinder
		add(vault)
	elseif house.Roof == "Garden" then
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				add(
					Shapes.block(
						"Pergola",
						Vector3.new(0.5, 5, 0.5),
						top * CFrame.new(x * (width / 2 - 1.2), 2.5, z * (depth / 2 - 1.6)),
						TIMBER
					)
				)
			end
		end
		for beam = -2, 2 do
			add(
				Shapes.block(
					"Pergola",
					Vector3.new(width - 0.6, 0.35, 0.5),
					top * CFrame.new(0, 5.1, beam * (depth / 2 - 1.6) / 2),
					TIMBER
				)
			)
		end
		addBlossom(random, top * CFrame.new(0, 5.6, -depth / 2 + 1.4), width - 2)
	end
end

local function addFacade(house: House, front: CFrame, random: Random)
	local width = house.To - house.From
	Trim.strip(
		map,
		front,
		Vector2.new(0, house.Height),
		Vector3.new(width + 0.3, 0.7, 0.5),
		STONE_LIGHT
	)
	local isTall = house.Height >= TALL_HOUSE
	local bays = math.max(math.floor(width / 5.5), 1)
	local doorBay = random:NextInteger(1, bays)
	for bay = 1, bays do
		local x = -width / 2 + width * (bay - 0.5) / bays
		if bay == doorBay then
			Trim.strip(map, front, Vector2.new(x, 2.9), Vector3.new(3.4, 6.4, 0.3), WHITEWASH)
			Trim.strip(map, front, Vector2.new(x, 2.7), Vector3.new(2.5, 5.6, 0.5), BLUE)
			Trim.strip(map, front, Vector2.new(x, 2.7), Vector3.new(0.2, 5.6, 0.6), BLUE_DEEP)
		else
			Trim.window(map, front, Vector2.new(x, 4), {
				Width = 2,
				Height = 2.8,
				IsArched = random:NextNumber() < 0.5,
				FrameColor = if house.Wall == WHITEWASH then BLUE else WHITEWASH,
				GlassColor = GLOW,
			})
		end
		if isTall then
			Trim.strip(map, front, Vector2.new(x, 9), Vector3.new(1.5, 1.7, 0.2), GLOW).Material =
				Enum.Material.Neon
			for _, side in { -1, 1 } do
				Trim.strip(
					map,
					front,
					Vector2.new(x + side * 1.2, 9),
					Vector3.new(0.8, 1.9, 0.35),
					BLUE
				)
			end
		end
	end
end

local function addHouse(house: House, distance: number, random: Random)
	local depth = HillCourse.TerraceDepth
	local middle = (house.From + house.To) / 2
	local width = house.To - house.From
	addSolid(
		Vector3.new(width, house.Height + FOUNDATION, depth),
		onLevel(middle, (house.Height - FOUNDATION) / 2, distance),
		house.Wall
	)
	addRoof(house, distance, random)
	-- The ground climbs from the front of a house to its back.
	local climb = depth / 2 * math.sin(HillLayout.SlopeAngle)
	local center = onLevel(middle, 0, distance)
	addFacade(house, center * CFrame.new(0, -climb, -depth / 2), random)
	addFacade(
		house,
		center * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, climb, -depth / 2),
		random
	)
end

-- A string of bulbs from house to house.
local function addBulbs(distance: number, height: number, width: number)
	local count = math.round(width / BULB_SPACING)
	for bulb = 0, count do
		local share = bulb / count * 2 - 1
		add(
			Shapes.puff(
				"Bulb",
				Vector3.one * 0.75,
				onLevel(share * width / 2, height - (1 - share * share) * 1.8, distance),
				GLOW,
				{ Material = Enum.Material.Neon }
			)
		)
	end
end

-- The end of a row beside the road, with two round corners. The unseen guard has
-- the same shape, or trucks would snag on it.
local function addRoundEnd(
	tip: number,
	away: number,
	distance: number,
	height: number,
	color: Color3
)
	local depth = HillCourse.TerraceDepth
	local middle = tip + away * CORNER / 2
	local function addShape(tall: number, bottom: number, isGuard: boolean)
		local parts = {
			Shapes.block(
				"Terrace",
				Vector3.new(CORNER, tall, depth - CORNER * 2),
				onLevel(middle, bottom + tall / 2, distance),
				color,
				{ Material = Enum.Material.Plaster }
			),
		}
		for _, side in { -1, 1 } do
			local corner = onLevel(tip + away * CORNER, bottom + tall / 2, distance)
				* CFrame.new(0, 0, side * (depth / 2 - CORNER))
			table.insert(
				parts,
				Shapes.column(
					"Terrace",
					CORNER * 2,
					tall,
					corner,
					color,
					{ Material = Enum.Material.Plaster }
				)
			)
		end
		for _, part in parts do
			part.CanCollide = true
			part.CanQuery = not isGuard
			if isGuard then
				part.Name = "TruckGuard"
				part.Transparency = 1
				part.CastShadow = false
				part.CollisionGroup = "TruckGuard"
			end
			add(part)
		end
	end
	addShape(height + FOUNDATION, -FOUNDATION, false)
	addShape(GUARD_HEIGHT, -FOUNDATION, true)
end

-- A way between two houses that no truck fits. Blossom hides the alley. The tunnel is
-- a low arch behind a blue curtain.
local function addPassage(
	kind: HillCourse.Passage,
	across: number,
	distance: number,
	random: Random
)
	local depth = HillCourse.TerraceDepth
	local width = HillCourse.Passages[kind].Width
	local isTunnel = kind == "Tunnel"
	local climb = depth / 2 * math.sin(HillLayout.SlopeAngle)
	local height = if isTunnel then TUNNEL_HEIGHT else PASSAGE_HEIGHT
	local lintel = height + climb
	local center = onLevel(across, 0, distance)
	addSolid(
		Vector3.new(width, TALL_HOUSE - lintel, depth - 0.4),
		center * CFrame.new(0, (TALL_HOUSE + lintel) / 2, 0),
		if isTunnel then STONE else WHITEWASH
	)
	addLantern(center * CFrame.new(0, lintel - 1.1, 0), true)
	local colors = if isTunnel then { BLUE, BLUE_DEEP } else { LEAF, BLOSSOM[1] }
	local strips = math.floor(width)
	for _, facing in { 0, math.pi } do
		local face = center
			* CFrame.Angles(0, facing, 0)
			* CFrame.new(0, if facing == 0 then -climb else climb, -depth / 2)
		for strip = 1, strips do
			local hang = height + (if facing == 0 then climb * 2 else 0) - 0.4
			local shorter = strip % 2 * 0.6
			local curtain = Shapes.block(
				"Curtain",
				Vector3.new(width / strips + 0.05, hang - shorter, 0.5),
				face
					* CFrame.new(
						(strip - (strips + 1) / 2) * width / strips,
						(hang + shorter) / 2,
						0.3
					),
				colors[strip % 2 + 1]
			)
			curtain:AddTag("SecretDoor")
			add(curtain)
		end
		if isTunnel then
			for _, side in { -1, 1 } do
				Trim.strip(
					map,
					face,
					Vector2.new(side * (width / 2 + 0.5), height / 2),
					Vector3.new(1, height, 0.6),
					STONE
				)
			end
			Trim.strip(
				map,
				face,
				Vector2.new(0, height + 0.9),
				Vector3.new(width + 2.4, 1.4, 0.8),
				STONE_LIGHT
			)
		else
			addBlossom(random, face * CFrame.new(0, TALL_HOUSE + 0.6, -0.4), width + 1)
		end
	end
end

-- Striped awnings over a market front, and crates of fruit under them.
local function addStalls(from: number, to: number, distance: number, random: Random)
	local depth = HillCourse.TerraceDepth
	local climb = depth / 2 * math.sin(HillLayout.SlopeAngle)
	local front = onLevel((from + to) / 2, 0, distance) * CFrame.new(0, -climb, -depth / 2)
	local width = to - from
	local stripes = math.max(math.floor(width / 1.2), 1)
	for stripe = 1, stripes do
		add(
			Shapes.block(
				"Awning",
				Vector3.new(width / stripes, 0.25, 2.6),
				front
					* CFrame.new((stripe - (stripes + 1) / 2) * width / stripes, 7.4, -1.1)
					* CFrame.Angles(math.rad(-16), 0, 0),
				AWNING[stripe % 2 + 1]
			)
		)
	end
	for crate = 1, math.floor(width / 3) do
		local spot = front * CFrame.new(-width / 2 + crate * 3 - 1.2, 0.8, -1)
		add(Shapes.block("Crate", Vector3.new(2.2, 1.6, 1.6), spot, TIMBER))
		local fruit = if crate % 2 == 0 then TERRACOTTA else LEAF
		for piece = -1, 1 do
			add(
				Shapes.puff(
					"Fruit",
					Vector3.one * random:NextNumber(0.7, 0.9),
					spot * CFrame.new(piece * 0.65, 1, 0),
					fruit
				)
			)
		end
	end
end

-- What is left of a temple: a low wall with broken columns, which shows who hides
-- behind it when they jump.
local function addRuin(from: number, to: number, distance: number, random: Random)
	local depth = HillCourse.TerraceDepth
	local width = to - from
	addSolid(
		Vector3.new(width, RUIN_HEIGHT + FOUNDATION, depth),
		onLevel((from + to) / 2, (RUIN_HEIGHT - FOUNDATION) / 2, distance),
		MARBLE
	)
	local count = math.max(math.floor(width / 5), 1)
	for index = 1, count do
		for _, side in { -1, 1 } do
			local height = random:NextNumber(2.5, 9)
			local foot = onLevel(from + width * (index - 0.5) / count, RUIN_HEIGHT, distance)
				* CFrame.new(0, 0, side * (depth / 2 - 1.8))
			add(
				Shapes.block(
					"Column",
					Vector3.new(2.8, 0.6, 2.8),
					foot * CFrame.new(0, 0.3, 0),
					STONE_LIGHT
				)
			)
			add(Shapes.column("Column", 2, height, foot * CFrame.new(0, height / 2, 0), MARBLE))
			if height > 6 then
				add(
					Shapes.block(
						"Column",
						Vector3.new(2.8, 0.7, 2.8),
						foot * CFrame.new(0, height, 0),
						STONE_LIGHT
					)
				)
			end
		end
	end
end

local function addWindmill(across: number, distance: number, turn: number)
	local top = onLevel(across, HOUSE_FLOOR, distance)
	add(Shapes.column("Mill", 7, 10, top * CFrame.new(0, 5, 0), WHITEWASH))
	add(Shapes.column("Mill", 7.6, 0.6, top * CFrame.new(0, 10.2, 0), STONE_LIGHT))
	add(Shapes.cone("MillRoof", 8.4, 4.6, top * CFrame.new(0, 12.7, 0), TIMBER))
	local hub = top * CFrame.new(0, 8, -4.1) * CFrame.Angles(0, 0, turn)
	add(Shapes.block("Mill", Vector3.new(1, 1, 1.4), hub, TIMBER))
	for sail = 0, 3 do
		local arm = hub * CFrame.Angles(0, 0, sail * math.pi / 2)
		add(Shapes.block("Sail", Vector3.new(0.35, 8, 0.3), arm * CFrame.new(0, 4, -0.4), TIMBER))
		add(Shapes.block("Sail", Vector3.new(2, 5.6, 0.12), arm * CFrame.new(1.1, 5, -0.4), CREAM))
	end
end

-- The town hall stands right across the stairs, with a clock everybody can see.
local function addTownHall(across: number, distance: number, random: Random)
	local width = HALL_WIDTH
	local height = HALL_HEIGHT
	addHouse({
		From = across - width / 2,
		To = across + width / 2,
		Height = height,
		Roof = "Flat",
		Wall = CREAM,
	}, distance, random)
	local top = onLevel(across, height, distance)
	add(
		Shapes.block(
			"Hall",
			Vector3.new(width + 1, 0.8, HillCourse.TerraceDepth + 1),
			top,
			STONE_LIGHT
		)
	)
	add(Shapes.block("Hall", Vector3.new(8, 11, 8), top * CFrame.new(0, 5.8, 0), WHITEWASH))
	add(Shapes.block("Hall", Vector3.new(9, 0.7, 9), top * CFrame.new(0, 11.5, 0), STONE_LIGHT))
	add(Shapes.puff("Dome", Vector3.new(8, 7.6, 8), top * CFrame.new(0, 12, 0), BLUE))
	add(Shapes.column("Finial", 0.8, 2, top * CFrame.new(0, 16.4, 0), WHITEWASH))
	for _, facing in { 0, math.pi } do
		local face = top * CFrame.Angles(0, facing, 0) * CFrame.new(0, 7, -4.1)
		add(Shapes.column("Clock", 5.6, 0.3, face * CFrame.Angles(math.pi / 2, 0, 0), BLUE_DEEP))
		add(Shapes.column("Clock", 4.8, 0.5, face * CFrame.Angles(math.pi / 2, 0, 0), GLOW, {
			Material = Enum.Material.Neon,
		}))
		for _, hand in { Vector2.new(0, 1.9), Vector2.new(-55, 1.4) } do
			add(
				Shapes.block(
					"Clock",
					Vector3.new(0.3, hand.Y, 0.2),
					face * CFrame.Angles(0, 0, math.rad(hand.X)) * CFrame.new(0, hand.Y / 2, -0.35),
					IRON
				)
			)
		end
	end
end

local function buildTerrace(terrace: HillCourse.Terrace, index: number)
	local random = Random.new(index * 17)
	local half = HillLayout.getRampWidth() / 2
	local side = terrace.Side
	local isRuin = terrace.Look == "Ruins"
	local ground = if isRuin then RUIN_HEIGHT else HOUSE_FLOOR
	local walls = if terrace.Look == "Market"
		then { TERRACOTTA, CREAM, ROSE }
		elseif terrace.Look == "Gardens" then { ROSE, WHITEWASH, CREAM }
		else { WHITEWASH, WHITEWASH, CREAM }
	local roofs: { "Dome" | "Vault" | "Garden" | "Flat" } = if terrace.Look == "Market"
		then { "Flat", "Vault" }
		elseif terrace.Look == "Gardens" then { "Garden", "Garden", "Flat" }
		elseif terrace.Look == "Windmills" then { "Flat" }
		else { "Dome", "Vault", "Garden" }
	local endColor = if isRuin then MARBLE elseif terrace.Look == "Market" then CREAM else WHITEWASH

	-- Spans run outward from the middle, on the terrace's own side or the other.
	local function addSpan(facing: number, near: number, far: number)
		local from = math.min(facing * near, facing * far)
		local to = math.max(facing * near, facing * far)
		if isRuin then
			addRuin(from, to, terrace.Distance, random)
			return
		end
		-- Wide spans are two houses, a low one and a tall one.
		local count = if to - from > 14 then 2 else 1
		for part = 1, count do
			local look = random:NextInteger(1, 60)
			addHouse({
				From = from + (to - from) * (part - 1) / count,
				To = from + (to - from) * part / count,
				Height = if (part + index) % 2 == 0 then TALL_HOUSE else HOUSE_FLOOR,
				Roof = roofs[look % #roofs + 1],
				Wall = walls[look % #walls + 1],
			}, terrace.Distance, random)
		end
		if terrace.Look == "Market" then
			addStalls(from, to, terrace.Distance, random)
		end
	end
	local function addGuards(from: number, to: number, roundFrom: number, roundTo: number)
		addGuard(from + roundFrom, to - roundTo, terrace.Distance, "TruckGuard", -FOUNDATION)
		-- Nobody gets to sit on the roofs.
		addGuard(
			from,
			to,
			terrace.Distance,
			"RunnerWall",
			if isRuin then RUIN_HEIGHT else TALL_HOUSE
		)
	end
	-- From an opening to the wall, around the passage if there is one.
	local function addWing(facing: number, near: number)
		local passage = if facing == side then terrace.Passage else nil
		if not passage then
			addSpan(facing, near, half)
			return
		end
		local kind: HillCourse.Passage = passage :: any
		local info = HillCourse.Passages[kind]
		local across = half - info.Inset
		addSpan(facing, near, across - info.Width / 2)
		addPassage(kind, facing * across, terrace.Distance, random)
		addSpan(facing, across + info.Width / 2, half)
	end

	local edge = HillCourse.StairsWidth / 2
	if terrace.Kind == "Open" then
		edge = HillCourse.OpenWidth / 2
		for _, facing in { -1, 1 } do
			addRoundEnd(facing * edge, facing, terrace.Distance, ground, endColor)
			addWing(facing, edge + CORNER)
		end
		addGuards(-half, -edge, 0, CORNER)
		addGuards(edge, half, CORNER, 0)
	else
		local isHall = terrace.Kind == "Hall"
		-- Measured toward the houses' side, like the rest of the wing.
		local tip = if isHall then -HillCourse.HallReach else edge
		addRoundEnd(
			side * tip,
			side,
			terrace.Distance,
			if isHall then HALL_HEIGHT else ground,
			endColor
		)
		if isHall then
			addTownHall(side * (tip + CORNER + HALL_WIDTH / 2), terrace.Distance, random)
			addWing(side, tip + CORNER + HALL_WIDTH)
		else
			addWing(side, tip + CORNER)
			if terrace.Look == "Windmills" then
				addWindmill(side * (tip + 10), terrace.Distance, 0.35)
				addWindmill(side * (tip + 25), terrace.Distance, -0.2)
			end
		end
		addGuards(
			math.min(side * tip, side * half),
			math.max(side * tip, side * half),
			if side > 0 then CORNER else 0,
			if side > 0 then 0 else CORNER
		)
		edge = tip
	end
	if terrace.Kind == "Open" and not isRuin then
		addBulbs(terrace.Distance + 6.5, HOUSE_FLOOR + 1.6, edge * 2)
		addBulbs(terrace.Distance - 6.5, HOUSE_FLOOR - 0.4, edge * 2)
	end
	local lantern = edge + CORNER + 1.4
	local sides: { number } = if terrace.Kind == "Open" then { -1, 1 } else { side }
	for _, facing in sides do
		for _, along in { -7.6, 7.6 } do
			local rise = along * math.sin(HillLayout.SlopeAngle)
			addLantern(
				onLevel(facing * lantern, rise + math.min(ground - 1, 6.2), terrace.Distance)
					* CFrame.new(0, 0, -along),
				along > 0 and facing == side
			)
		end
	end
end

--[[
	Lays the winding road and the stairs that cut straight across it, and builds a
	row of houses between every two streets.
]]
function Module.build(folder: Instance, course: HillCourse.Course, theme: HillTheme)
	map = folder
	paveRoad(course, theme)
	addStairs(course)
	for index, terrace in course.Terraces do
		buildTerrace(terrace, index)
	end
end

return Module
