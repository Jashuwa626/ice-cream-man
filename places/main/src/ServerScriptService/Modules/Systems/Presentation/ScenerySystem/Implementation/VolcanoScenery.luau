--!strict

const ActorClientService = require("../SystemPackage/ActorClientService")
const GroundCover = require("./GroundCover")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const Landforms = require("./Landforms")
const SceneryClientService = require("../SystemPackage/SceneryClientService")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const Volcano = require("./Volcano")
const isOverHut = require("./isOverHut")

type Group = SceneryClientService.Group

const BASALT = {
	Color3.fromRGB(64, 58, 62),
	Color3.fromRGB(78, 70, 72),
	Color3.fromRGB(54, 48, 54),
}
const CHAR = { Color3.fromRGB(48, 40, 40), Color3.fromRGB(62, 50, 46) }
const LEAF = { Color3.fromRGB(94, 118, 70), Color3.fromRGB(118, 132, 76) }
const TEMPLE = { Color3.fromRGB(128, 112, 94), Color3.fromRGB(104, 92, 80) }
const MAGMA = Color3.fromRGB(255, 104, 28)
const MAGMA_HOT = Color3.fromRGB(255, 184, 70)
const LAVA_ROCK = Color3.fromRGB(226, 98, 40)
const CRUST = Color3.fromRGB(74, 46, 42)

-- Low ridges, so nothing on the horizon stands taller than the volcano.
const RANGE: Landforms.Look = {
	Drop = 3,
	RidgeFrom = 70,
	RidgeHeight = 170,
	SnowLine = math.huge,
	RockLine = 90,
	Low = {
		Color3.fromRGB(92, 82, 80),
		Color3.fromRGB(82, 74, 74),
		Color3.fromRGB(100, 88, 82),
	},
	LowMaterial = Enum.Material.Slate,
	Rock = {
		Color3.fromRGB(72, 64, 68),
		Color3.fromRGB(86, 74, 74),
		Color3.fromRGB(62, 56, 60),
	},
	Seed = 64,
	SeaZ = math.huge,
}

type River = { Spots: { Vector2 }, Width: number, Plates: number }

type Lake = { Spot: Vector2, Reach: number }

-- Across and along the world. Each river starts at the foot of the volcano, runs
-- down beside the road well past the trails. The big two end in lakes by the
-- start, and the outer ones wander through the land behind them.
const RIVERS: { River } = {
	{
		Spots = {
			Vector2.new(-116, -774),
			Vector2.new(-120, -678),
			Vector2.new(-114, -598),
			Vector2.new(-118, -528),
			Vector2.new(-88, -446),
			Vector2.new(-98, -364),
			Vector2.new(-88, -282),
			Vector2.new(-102, -200),
			Vector2.new(-90, -117),
			Vector2.new(-96, -35),
			Vector2.new(-104, 40),
			Vector2.new(-122, 110),
		},
		Width = 14,
		Plates = 26,
	},
	{
		Spots = {
			Vector2.new(118, -774),
			Vector2.new(114, -678),
			Vector2.new(120, -598),
			Vector2.new(112, -512),
			Vector2.new(104, -411),
			Vector2.new(94, -317),
			Vector2.new(86, -235),
			Vector2.new(100, -141),
			Vector2.new(92, -47),
			Vector2.new(108, 40),
			Vector2.new(124, 120),
		},
		Width = 13,
		Plates = 26,
	},
	{
		Spots = {
			Vector2.new(-158, -728),
			Vector2.new(-150, -668),
			Vector2.new(-176, -598),
			Vector2.new(-150, -528),
			Vector2.new(-178, -446),
			Vector2.new(-196, -376),
			Vector2.new(-204, -282),
			Vector2.new(-190, -200),
			Vector2.new(-150, -129),
			Vector2.new(-172, -47),
			Vector2.new(-152, 60),
			Vector2.new(-140, 120),
		},
		Width = 9,
		Plates = 18,
	},
	{
		Spots = {
			Vector2.new(158, -728),
			Vector2.new(146, -658),
			Vector2.new(178, -578),
			Vector2.new(156, -493),
			Vector2.new(184, -399),
			Vector2.new(174, -305),
			Vector2.new(168, -249),
		},
		Width = 9,
		Plates = 14,
	},
	{
		Spots = {
			Vector2.new(-116, -528),
			Vector2.new(-130, -493),
			Vector2.new(-150, -470),
			Vector2.new(-176, -451),
		},
		Width = 7,
		Plates = 4,
	},
	{
		Spots = {
			Vector2.new(98, -141),
			Vector2.new(136, -106),
			Vector2.new(178, -47),
			Vector2.new(164, 40),
			Vector2.new(148, 120),
		},
		Width = 8,
		Plates = 8,
	},
}
const LAKES: { Lake } = {
	{ Spot = Vector2.new(-140, 150), Reach = 42 },
	{ Spot = Vector2.new(142, 160), Reach = 42 },
	-- Around the foot of the volcano.
	{ Spot = Vector2.new(-150, -700), Reach = 34 },
	{ Spot = Vector2.new(150, -700), Reach = 34 },
	{ Spot = Vector2.new(-132, -638), Reach = 22 },
	{ Spot = Vector2.new(132, -640), Reach = 22 },
	-- Out among the dead trees.
	{ Spot = Vector2.new(-152, -47), Reach = 20 },
	{ Spot = Vector2.new(-136, -405), Reach = 18 },
	{ Spot = Vector2.new(140, -388), Reach = 20 },
	{ Spot = Vector2.new(150, -59), Reach = 18 },
}
const RIVER_STEP = 14
const PLATE_SPEED = 7
const TEMPLE_SPOT = Vector2.new(-160, -308)
const FALLS_SPOT = Vector2.new(160, -223)

local Module = {}

local random = Random.new(64)

local function jitter(amount: number): number
	return random:NextNumber(-amount, amount)
end

local function add(group: Group, part: Part): Part
	part.CastShadow = false
	part.Parent = group.Folder
	return part
end

local function getGround(x: number, z: number): Vector3
	return Vector3.new(x, GroundCover.getGroundHeight(z) - 0.4, z)
end

-- Cuts a river into short, even steps with a little more wander.
local function getCourse(river: River): { Vector3 }
	local course: { Vector3 } = {}
	for index = 2, #river.Spots do
		local from, to = river.Spots[index - 1], river.Spots[index]
		local steps = math.ceil((to - from).Magnitude / RIVER_STEP)
		for step = 0, steps - 1 do
			local t = step / steps
			local spot = from:Lerp(to, t * t * (3 - 2 * t))
			spot = Vector2.new(spot.X, from.Y + (to.Y - from.Y) * t)
			table.insert(course, getGround(spot.X, spot.Y))
		end
	end
	local last = river.Spots[#river.Spots]
	table.insert(course, getGround(last.X, last.Y))
	return course
end

local function getDistanceToRiver(x: number, z: number): number
	local nearest = math.huge
	for _, river in RIVERS do
		for index = 2, #river.Spots do
			local from = river.Spots[index - 1]
			local along = river.Spots[index] - from
			local spot = Vector2.new(x, z)
			local share = math.clamp((spot - from):Dot(along) / along:Dot(along), 0, 1)
			nearest = math.min(nearest, (from + along * share - spot).Magnitude)
		end
	end
	for _, lake in LAKES do
		local offset = Vector2.new(x, z) - lake.Spot
		nearest = math.min(nearest, math.max(offset.Magnitude - lake.Reach + 4, 0))
	end
	return nearest
end

-- Keeps havens, their trails, the lava, and the landmarks clear.
local function isBlocked(x: number, z: number, clearance: number): boolean
	local distance = -z / math.cos(HillLayout.SlopeAngle)
	local spot = Vector2.new(x, z)
	local toVolcano = Vector2.new(x - Volcano.Center.X, z - Volcano.Center.Z)
	return isOverHut(x, distance, clearance)
		or HillLayout.isNearTrail(x, distance, math.min(clearance, 5))
		or getDistanceToRiver(x, z) < clearance + 9
		or (spot - TEMPLE_SPOT).Magnitude < 36
		or (spot - FALLS_SPOT).Magnitude < 34
		or toVolcano.Magnitude < Volcano.Reach + 4
		or (x > 92 and x < 160 and math.abs(z - FALLS_SPOT.Y) < 14)
end

local function addLight(part: BasePart, range: number)
	local light = Instance.new("PointLight")
	light.Color = MAGMA
	light.Range = range
	light.Brightness = 1.1
	light.Parent = part
end

local function addRiver(group: Group, river: River)
	local course = getCourse(river)
	local lengths = { 0 }
	for index = 2, #course do
		local from, to = course[index - 1], course[index]
		local length = (to - from).Magnitude
		lengths[index] = lengths[index - 1] + length
		local cframe = CFrame.lookAt((from + to) / 2, to)
		local width = river.Width * random:NextNumber(0.88, 1.12)
		local bank = Vector3.new(width + 6, 1.2, length + 5)
		add(
			group,
			Shapes.block("LavaBank", bank, cframe, BASALT[3], { Material = Enum.Material.Basalt })
		)
		local lava = add(
			group,
			Shapes.block("Lava", Vector3.new(width, 1.7, length + 4), cframe, MAGMA, {
				Material = Enum.Material.Neon,
			})
		)
		add(
			group,
			Shapes.block(
				"Lava",
				Vector3.new(width * 0.3, 1.8, length + 1.5),
				cframe * CFrame.new(jitter(width * 0.18), 0, 0),
				MAGMA_HOT,
				{ Material = Enum.Material.Neon }
			)
		)
		if index % 5 == 0 then
			addLight(lava, 44)
		end
		for _, side in { -1, 1 } do
			local size = random:NextNumber(2.4, 5.4)
			add(
				group,
				Shapes.block(
					"Bank",
					Vector3.new(size, size * 0.9, size * 1.4),
					cframe
						* CFrame.new(side * (width / 2 + 2.4), 0.5, jitter(5))
						* CFrame.Angles(jitter(0.3), jitter(1), jitter(0.3)),
					BASALT[random:NextInteger(1, #BASALT)],
					{ Material = Enum.Material.Basalt }
				)
			)
		end
	end

	-- Dark crust drifts down on top, which is what makes it look like it flows.
	local total = lengths[#lengths]
	for plate = 1, river.Plates do
		local size = Vector3.new(random:NextNumber(2, 5.4), 0.4, random:NextNumber(2.4, 6))
		local start = plate / river.Plates * total
		local lane = jitter(river.Width * 0.28)
		local turn = jitter(3)
		local speed = PLATE_SPEED * random:NextNumber(0.85, 1.15)
		ActorClientService:Add(
			group.Folder,
			{
				{
					Size = size,
					Offset = CFrame.identity,
					Color = CRUST,
					Shape = "Block",
					Material = Enum.Material.Basalt,
				},
			},
			0,
			function(seconds)
				local along = (start + seconds * speed) % total
				local index = 2
				while index < #lengths and lengths[index] < along do
					index += 1
				end
				local from, to = course[index - 1], course[index]
				local share = (along - lengths[index - 1]) / (lengths[index] - lengths[index - 1])
				return CFrame.lookAt(from:Lerp(to, share), to + (to - from))
					* CFrame.new(lane, 0.95, 0)
					* CFrame.Angles(0, turn + seconds * 0.05, 0)
			end
		)
	end
end

local function addLake(group: Group, lake: Lake)
	-- A pool on the slope lies flat on it.
	local isOnSlope = lake.Spot.Y < 0 and lake.Spot.Y > HillLayout.CrestPosition.Z
	local surface = CFrame.new(getGround(lake.Spot.X, lake.Spot.Y))
		* (if isOnSlope then HillLayout.HillCFrame else CFrame.identity)
	local reach = lake.Reach
	for ring, look in
		{
			{ Reach = reach, Color = BASALT[3], Material = Enum.Material.Basalt },
			{ Reach = reach * 0.88, Color = MAGMA, Material = Enum.Material.Neon },
			{ Reach = reach * 0.45, Color = MAGMA_HOT, Material = Enum.Material.Neon },
		}
	do
		-- Three turned squares make a lake with corners.
		for turn = 0, 2 do
			add(
				group,
				Shapes.block(
					"Lake",
					Vector3.new(look.Reach * 1.7, 1.2, look.Reach * 1.7),
					surface
						* CFrame.new(0, ring * 0.14 + turn * 0.02 - 0.3, 0)
						* CFrame.Angles(0, turn * math.pi / 6, 0),
					look.Color,
					{ Material = look.Material }
				)
			)
		end
	end
	for _ = 1, math.round(reach / 3) do
		local angle = random:NextNumber(0, math.pi * 2)
		local out = random:NextNumber(3, reach * 0.76)
		add(
			group,
			Shapes.block(
				"Crust",
				Vector3.new(
					random:NextNumber(0.1, 0.2) * reach,
					0.6,
					random:NextNumber(0.1, 0.2) * reach
				),
				surface
					* CFrame.new(math.cos(angle) * out, 0.6, math.sin(angle) * out)
					* CFrame.Angles(0, angle * 3, 0),
				CRUST,
				{ Material = Enum.Material.Basalt }
			)
		)
	end
	local glow = add(
		group,
		Shapes.block("Glow", Vector3.one, surface * CFrame.new(0, 8, 0), MAGMA, {
			Transparency = 1,
		})
	)
	addLight(glow, 60)
end

-- Square-cut columns packed together, tallest in the middle.
local function addColumns(group: Group, spot: Vector3, height: number)
	for index = 0, 5 do
		local angle = index * 1.3
		local out = if index == 0 then 0 else random:NextNumber(2.6, 3)
		local tall = height * (if index == 0 then 1 else random:NextNumber(0.25, 0.9))
		add(
			group,
			Shapes.block(
				"Column",
				Vector3.new(3.2, tall + 5, 3.2),
				CFrame.new(
					spot + Vector3.new(math.cos(angle) * out, tall / 2 - 2.5, math.sin(angle) * out)
				) * CFrame.Angles(0, angle, 0),
				BASALT[random:NextInteger(1, #BASALT)],
				{ Material = Enum.Material.Basalt }
			)
		)
	end
end

-- What is left of a tree: a leaning trunk and a few bare limbs.
local function addCharredTree(group: Group, spot: Vector3, height: number)
	local color = CHAR[random:NextInteger(1, #CHAR)]
	local base = CFrame.new(spot)
		* CFrame.Angles(jitter(0.12), random:NextNumber(0, 6), jitter(0.12))
	local function addLimb(cframe: CFrame, length: number, width: number)
		add(
			group,
			Shapes.block(
				"Charred",
				Vector3.new(width, length, width),
				cframe * CFrame.new(0, length / 2, 0),
				color,
				{ Material = Enum.Material.Wood }
			)
		)
	end
	addLimb(base * CFrame.new(0, -1, 0), height, height * 0.085)
	for limb = 1, 4 do
		addLimb(
			base
				* CFrame.new(0, height * (0.38 + limb * 0.12), 0)
				* CFrame.Angles(0, limb * 2.2, 0)
				* CFrame.Angles(0, 0, 0.75 + jitter(0.2)),
			height * (0.46 - limb * 0.06),
			height * 0.04
		)
	end
end

-- A glowing split in the ground that bends and forks.
local function addCrack(group: Group, spot: Vector3)
	local heading = random:NextNumber(0, math.pi * 2)
	local from = spot
	for step = 1, random:NextInteger(3, 6) do
		local length = random:NextNumber(4, 8)
		local x = from.X + math.cos(heading) * length
		local z = from.Z + math.sin(heading) * length
		if isBlocked(x, z, 0) or math.abs(x) < HillLayout.getRampWidth() / 2 + 6 then
			return
		end
		local to = getGround(x, z)
		local start = getGround(from.X, from.Z)
		local width = random:NextNumber(0.9, 2) * (1.2 - step * 0.12)
		for layer, color in { BASALT[3], MAGMA, MAGMA_HOT } do
			add(
				group,
				Shapes.block(
					"Crack",
					Vector3.new(
						width * (if layer == 1 then 1.9 elseif layer == 2 then 1 else 0.4),
						0.5 + layer * 0.14,
						length + width
					),
					CFrame.lookAt((start + to) / 2, to),
					color,
					{
						Material = if layer == 1 then Enum.Material.Basalt else Enum.Material.Neon,
					}
				)
			)
		end
		from = to
		heading += random:NextNumber(-0.8, 0.8)
	end
end

-- A small cone of spatter with lava bubbling out of the top.
local function addVent(group: Group, spot: Vector3)
	local width = random:NextNumber(13, 20)
	for tier = 0, 3 do
		local size = width * (1 - tier * 0.21)
		for turn = 0, 1 do
			add(
				group,
				Shapes.block(
					"Vent",
					Vector3.new(size, 4.4, size),
					CFrame.new(spot + Vector3.yAxis * (tier * 3.2 - 0.6))
						* CFrame.Angles(jitter(0.07), tier * 0.5 + turn * math.pi / 4, jitter(0.07)),
					BASALT[(tier + turn) % #BASALT + 1],
					{ Material = Enum.Material.Basalt }
				)
			)
		end
	end
	local mouth = add(
		group,
		Shapes.block(
			"Vent",
			Vector3.new(width * 0.26, 1.2, width * 0.26),
			CFrame.new(spot + Vector3.yAxis * 11.2),
			MAGMA_HOT,
			{ Material = Enum.Material.Neon }
		)
	)
	addLight(mouth, 30)
	local side = random:NextNumber(0, math.pi * 2)
	for step = 0, 4 do
		local out = width * (0.16 + step * 0.13)
		add(
			group,
			Shapes.block(
				"Lava",
				Vector3.new(1.6 + step * 0.3, 3.6, 1.6),
				CFrame.new(spot + Vector3.new(0, 10 - step * 2.5, 0))
					* CFrame.Angles(0, side, 0)
					* CFrame.new(0, 0, out),
				MAGMA,
				{ Material = Enum.Material.Neon }
			)
		)
	end
	local fire = Instance.new("Fire")
	fire.Size = 9
	fire.Heat = 14
	fire.Parent = mouth
end

-- Tough little plants are the first to come back after an eruption.
local function addSprout(group: Group, spot: Vector3)
	local size = random:NextNumber(1.8, 3.4)
	for leaf = 0, 4 do
		local blade = Shapes.wedge(
			"Sprout",
			Vector3.new(size * 0.3, size, size * 0.34),
			CFrame.new(spot + Vector3.yAxis * 0.5)
				* CFrame.Angles(0, leaf * 1.26, 0)
				* CFrame.Angles(-0.6, 0, 0)
				* CFrame.new(0, size / 2, 0),
			LEAF[leaf % #LEAF + 1]
		)
		blade.CastShadow = false
		blade.Parent = group.Folder
	end
end

local function scatter(
	spacing: number,
	from: number,
	to: number,
	clearance: number,
	place: (spot: Vector3) -> ()
)
	local spots = GroundCover.getSpots({
		Spacing = spacing,
		CanPlant = function(x: number, z: number, out: number): boolean
			return out >= from and out < to and not isBlocked(x, z, clearance)
		end,
	}, random)
	for _, spot in spots do
		place(spot)
	end
end

local function fillGround(group: Group)
	scatter(38, 14, math.huge, 6, function(spot)
		addColumns(group, spot, random:NextNumber(6, 26))
	end)
	scatter(29, 9, math.huge, 5, function(spot)
		addCharredTree(group, spot, random:NextNumber(14, 26))
	end)
	scatter(17, 7, 60, 4, function(spot)
		local size = random:NextNumber(2.6, 6.4)
		local isHot = random:NextNumber() < 0.16
		add(
			group,
			Shapes.block(
				"Boulder",
				Vector3.new(size * 1.3, size, size),
				CFrame.new(spot + Vector3.yAxis * size * 0.3)
					* CFrame.Angles(jitter(0.5), random:NextNumber(0, 6), jitter(0.5)),
				if isHot then LAVA_ROCK else BASALT[random:NextInteger(1, #BASALT)],
				{ Material = if isHot then Enum.Material.CrackedLava else Enum.Material.Basalt }
			)
		)
	end)
	scatter(23, 7, 46, 4, function(spot)
		addSprout(group, spot)
	end)
	scatter(25, 8, math.huge, 2, function(spot)
		addCrack(group, spot)
	end)
	scatter(82, 30, math.huge, 9, function(spot)
		addVent(group, spot)
	end)
end

-- A stepped temple across the lava, with a fire on top.
local function addTemple(group: Group)
	local ground = getGround(TEMPLE_SPOT.X, TEMPLE_SPOT.Y)
	local base = CFrame.new(ground) * CFrame.Angles(0, math.rad(-90), 0)
	for tier = 0, 5 do
		local width = 52 - tier * 8
		local height = if tier == 0 then 26 else 8
		add(
			group,
			Shapes.block(
				"Temple",
				Vector3.new(width, height, width),
				base * CFrame.new(0, 8 + tier * 8 - height / 2, 0),
				TEMPLE[tier % #TEMPLE + 1],
				{ Material = Enum.Material.Limestone }
			)
		)
	end
	-- Stairs up the side that faces the road.
	for step = 0, 11 do
		add(
			group,
			Shapes.block(
				"Temple",
				Vector3.new(9, 4.4, 4),
				base * CFrame.new(0, step * 4 + 2, -28 + step * 1.95),
				TEMPLE[2],
				{ Material = Enum.Material.Limestone }
			)
		)
	end
	for _, side in { -1, 1 } do
		add(
			group,
			Shapes.block(
				"Temple",
				Vector3.new(2.6, 10, 2.6),
				base * CFrame.new(side * 4, 53, -2),
				TEMPLE[1],
				{ Material = Enum.Material.Limestone }
			)
		)
	end
	add(
		group,
		Shapes.block("Temple", Vector3.new(14, 3, 9), base * CFrame.new(0, 59.4, -1), TEMPLE[2], {
			Material = Enum.Material.Limestone,
		})
	)
	local flame = add(
		group,
		Shapes.block("Temple", Vector3.new(5, 3, 3), base * CFrame.new(0, 62, -1), MAGMA_HOT, {
			Material = Enum.Material.Neon,
		})
	)
	addLight(flame, 50)
	local fire = Instance.new("Fire")
	fire.Size = 16
	fire.Heat = 14
	fire.Parent = flame
end

-- A cliff that pours lava into the river below it.
local function addLavaFalls(group: Group)
	local ground = getGround(FALLS_SPOT.X, FALLS_SPOT.Y)
	-- Columns in rows, and the lava drops through the gap in the front one.
	for row = 0, 3 do
		for column = -4, 4 do
			local isGap = row == 0 and math.abs(column) <= 1
			local height = if isGap
				then 38
				else 42 + row * 5 - math.abs(column) * 4 + random:NextNumber(-3, 3)
			add(
				group,
				Shapes.block(
					"Cliff",
					Vector3.new(7.4, height + 12, 7.4),
					CFrame.new(ground + Vector3.new(row * 7 + 1, height / 2 - 6, column * 7))
						* CFrame.Angles(0, jitter(0.3), 0),
					BASALT[random:NextInteger(1, #BASALT)],
					{ Material = Enum.Material.Basalt }
				)
			)
		end
	end
	local foot = Vector3.new(97, 0, FALLS_SPOT.Y)
	foot = getGround(foot.X, foot.Z)
	for strip = -2, 2 do
		local color = if strip % 2 == 0 then MAGMA else MAGMA_HOT
		add(
			group,
			Shapes.block(
				"Lava",
				Vector3.new(1.4, 40, 3.4),
				CFrame.new(ground + Vector3.new(-3.6 - strip % 2 * 0.5, 19, strip * 3)),
				color,
				{ Material = Enum.Material.Neon }
			)
		)
	end
	local lip = ground + Vector3.new(4, 38.6, 0)
	add(
		group,
		Shapes.block("Lava", Vector3.new(15, 1.4, 15), CFrame.new(lip), MAGMA, {
			Material = Enum.Material.Neon,
		})
	)
	-- From the foot of the falls to the river.
	local from = ground + Vector3.new(-3, 0.4, 0)
	local pool = add(
		group,
		Shapes.block(
			"Lava",
			Vector3.new(13, 1.6, (from - foot).Magnitude),
			CFrame.lookAt((from + foot) / 2, foot),
			MAGMA,
			{ Material = Enum.Material.Neon }
		)
	)
	addLight(pool, 60)
end

-- Sparks that drift up beside the road. The road itself stays clear to see.
local function addEmbers(group: Group)
	for index = 0, 8 do
		for _, side in { -1, 1 } do
			local vent = add(
				group,
				Shapes.block(
					"Embers",
					Vector3.new(26, 1, 46),
					CFrame.new(HillLayout.toWorld(side * 52, 2, 24 + index * 52)),
					MAGMA,
					{ Transparency = 1 }
				)
			)
			local embers = Instance.new("ParticleEmitter")
			embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			embers.Color = ColorSequence.new(MAGMA_HOT, MAGMA)
			embers.Size = NumberSequence.new(0.5, 0.1)
			embers.Transparency = NumberSequence.new(0, 0.7)
			embers.LightEmission = 1
			embers.LightInfluence = 0
			embers.Lifetime = NumberRange.new(4, 7)
			embers.Speed = NumberRange.new(3, 7)
			embers.SpreadAngle = Vector2.new(35, 35)
			embers.Acceleration = Vector3.new(1.4, 0.6, 0)
			embers.EmissionDirection = Enum.NormalId.Top
			embers.Rate = 4
			embers.Parent = vent
		end
	end
end

--[[
	Fills a group with the burnt land around the volcano.
]]
function Module.buildAsync(group: Group)
	-- The volcano comes first, because the cutscene starts by looking at it.
	Volcano.build(group)
	for _, river in RIVERS do
		addRiver(group, river)
	end
	for _, lake in LAKES do
		addLake(group, lake)
	end
	addTemple(group)
	addLavaFalls(group)
	addEmbers(group)
	fillGround(group)
	Landforms.addRangeAsync(group, RANGE)
end

return Module
