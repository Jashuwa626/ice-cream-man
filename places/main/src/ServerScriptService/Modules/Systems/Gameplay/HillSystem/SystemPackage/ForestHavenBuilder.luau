--!strict

const HavenKit = require("./HavenKit")
const HavenShell = require("./HavenShell")
const HillLayout = require("./HillLayout")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")

type Kit = HavenKit.Kit

const WHITE = Color3.fromRGB(218, 210, 194)
const BARK = Color3.fromRGB(138, 106, 80)
const BARK_DARK = Color3.fromRGB(78, 60, 48)
const PLANK = Color3.fromRGB(152, 120, 88)
const LOG_END = Color3.fromRGB(184, 152, 114)
const ROCK = Color3.fromRGB(162, 160, 158)
const ROCK_DARK = Color3.fromRGB(134, 132, 136)
const MOSS = Color3.fromRGB(122, 152, 80)
const DIRT = Color3.fromRGB(182, 152, 118)
const LEAF = Color3.fromRGB(88, 130, 64)
const LEAF_LIGHT = Color3.fromRGB(112, 154, 76)
const PINE = Color3.fromRGB(62, 78, 62)
const WATER = Color3.fromRGB(82, 122, 134)
const FOAM = Color3.fromRGB(206, 220, 224)
const RED = Color3.fromRGB(142, 62, 50)
const ORANGE = Color3.fromRGB(188, 116, 54)
const TEAL = Color3.fromRGB(62, 96, 98)
const GLOW = Color3.fromRGB(255, 206, 128)
const CRYSTAL = Color3.fromRGB(128, 184, 204)

-- What a square block needs of a round one's size to look as big.
const CHUNK_SHARE = 0.84

const HALF = HillLayout.CubbyHalfLength
const DEPTH = HillLayout.CubbyDepth
const PANEL_X = (HillLayout.DoorWidth + HavenShell.PanelWidth) / 2

-- Rough-cut on purpose: nothing out here is round.
local function chunk(
	kit: Kit,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Shapes.block(
		"Decor",
		size * CHUNK_SHARE,
		kit.Front * offset,
		color,
		{ Material = material }
	)
	part.Parent = kit.Parent
	return part
end

const block = HavenKit.block
const column = HavenKit.column
const addLight = HavenKit.addLight

-- A log on its side along X, with pale sawn ends.
local function log(kit: Kit, diameter: number, length: number, offset: CFrame)
	local lying = offset * CFrame.Angles(0, 0, math.rad(90))
	column(kit, diameter, length, lying, BARK, Enum.Material.Wood)
	column(kit, diameter * 0.82, length + 0.1, lying, LOG_END, Enum.Material.Wood)
end

local function addRock(kit: Kit, position: Vector3, size: number)
	local turn = CFrame.Angles(
		kit.Random:NextNumber(-0.35, 0.35),
		kit.Random:NextNumber(0, 6),
		kit.Random:NextNumber(-0.35, 0.35)
	)
	local color = if kit.Random:NextNumber() < 0.5 then ROCK else ROCK_DARK
	chunk(
		kit,
		Vector3.new(size * 1.3, size, size),
		CFrame.new(position) * turn,
		color,
		Enum.Material.Slate
	)
	chunk(
		kit,
		Vector3.new(size * 0.9, size * 0.4, size * 0.7),
		CFrame.new(position + Vector3.yAxis * size * 0.34) * turn,
		MOSS,
		Enum.Material.Grass
	)
end

-- Wraps the sides and back in brush, so a clearing melts into the trees.
local function addThicket(kit: Kit, hasBack: boolean)
	local function addBush(x: number, z: number)
		local size = kit.Random:NextNumber(4.5, 6.5)
		local color = if kit.Random:NextNumber() < 0.6 then LEAF else LEAF_LIGHT
		chunk(
			kit,
			Vector3.new(size, size * 1.15, size),
			CFrame.new(x, size * 0.35, z) * CFrame.Angles(0.1, kit.Random:NextNumber(0, 6), 0.1),
			color,
			Enum.Material.SmoothPlastic
		)
		chunk(
			kit,
			Vector3.one * size * 0.75,
			CFrame.new(x + kit.Random:NextNumber(-1, 1), size * 0.95, z)
				* CFrame.Angles(0.2, kit.Random:NextNumber(0, 6), 0),
			LEAF_LIGHT,
			Enum.Material.SmoothPlastic
		)
	end
	for _, side in { -1, 1 } do
		for z = 3, DEPTH, 4 do
			addBush(side * (HALF + 0.8), z)
		end
	end
	if hasBack then
		for x = -HALF, HALF, 4 do
			local fromExit = math.abs(x - HillLayout.getBackExitX(kit.Cubby))
			if not kit.Cubby.HasBackExit or fromExit > 3.5 then
				addBush(x, DEPTH + 0.8)
			end
		end
	end
end

local function addLogBarrier(kit: Kit)
	for _, side in { -1, 1 } do
		local x = side * PANEL_X
		log(kit, 1.9, HavenShell.PanelWidth, CFrame.new(x, 0.8, 0.8))
		log(kit, 1.7, HavenShell.PanelWidth - 0.8, CFrame.new(x, 2.4, 1))
		chunk(
			kit,
			Vector3.new(2.6, 0.7, 1.4),
			CFrame.new(x + side, 3.2, 1),
			MOSS,
			Enum.Material.Grass
		)
	end
end

local function addRockBarrier(kit: Kit)
	for _, side in { -1, 1 } do
		for index = 0, 2 do
			local x = side * (HillLayout.DoorWidth / 2 + 1.7 + index * 2.6)
			addRock(kit, Vector3.new(x, 1, 1), kit.Random:NextNumber(3.6, 4.4))
		end
	end
end

local function addLantern(kit: Kit, position: Vector3)
	column(kit, 0.25, 0.8, CFrame.new(position + Vector3.yAxis * 0.9), BARK_DARK)
	addLight(chunk(kit, Vector3.new(0.9, 1.2, 0.9), CFrame.new(position), GLOW), GLOW, 14)
end

local function addSign(kit: Kit, text: string, height: number, z: number)
	Trim.sign(
		kit.Parent,
		kit.Front * CFrame.new(0, 0, z),
		Vector2.new(0, height),
		Vector2.new(10, 2.2),
		text,
		BARK_DARK,
		LOG_END
	)
end

local function addTent(kit: Kit, x: number, z: number, color: Color3)
	for _, side in { -1, 1 } do
		block(
			kit,
			Vector3.new(0.3, 6, 6.5),
			CFrame.new(x + side * 1.55, 2.4, z) * CFrame.Angles(0, 0, math.rad(side * 33)),
			color,
			Enum.Material.Fabric
		)
	end
	block(kit, Vector3.new(0.4, 0.4, 7.4), CFrame.new(x, 4.95, z), WHITE)
	chunk(kit, Vector3.new(2.2, 0.6, 5), CFrame.new(x, 0.3, z), WHITE, Enum.Material.Fabric)
end

local function buildCampsite(kit: Kit)
	addThicket(kit, true)
	addLogBarrier(kit)
	addSign(kit, "CAMP S'MORE SCOOPS", 9.4, 1)
	for _, side in { -1, 1 } do
		column(kit, 0.9, 10.6, CFrame.new(side * 4.6, 5.3, 1), BARK, Enum.Material.Wood)
	end
	addTent(kit, 7.2, 6.4, ORANGE)
	addTent(kit, 7.2, 13.8, TEAL)

	local pit = CFrame.new(-1, 0, 9.4)
	for stone = 1, 9 do
		chunk(
			kit,
			Vector3.new(1.1, 0.9, 1),
			pit * CFrame.Angles(0, stone / 9 * math.pi * 2, 0) * CFrame.new(1.9, 0.3, 0),
			ROCK,
			Enum.Material.Slate
		)
	end
	for stick = 0, 2 do
		local lean = pit * CFrame.Angles(0, stick * 2.1, math.rad(58)) * CFrame.new(0.4, 0.5, 0)
		column(kit, 0.45, 2.6, lean, BARK_DARK, Enum.Material.Wood)
	end
	local ember = chunk(kit, Vector3.new(1.8, 0.7, 1.8), pit * CFrame.new(0, 0.3, 0), ORANGE)
	addLight(ember, ORANGE, 26)
	local fire = Instance.new("Fire")
	fire.Size = 5
	fire.Heat = 7
	fire.Parent = ember

	log(kit, 1.5, 4.5, CFrame.new(-7, 0.7, 5) * CFrame.Angles(0, math.rad(-25), 0))
	log(kit, 1.5, 4.5, CFrame.new(0.5, 0.7, 14.6))
	-- Marshmallows on a stick, waiting for somebody.
	column(kit, 0.15, 4, CFrame.new(2, 1.4, 8.4) * CFrame.Angles(0, 0, math.rad(70)), BARK)
	chunk(kit, Vector3.new(0.7, 0.6, 0.6), CFrame.new(0.3, 2, 8.4), WHITE)
	addLantern(kit, Vector3.new(-4.6, 8, 1.8))
end

local function buildRangerStation(kit: Kit)
	HavenShell.buildRoom(kit.Parent, kit.Cubby, {
		WallColor = Color3.fromRGB(132, 100, 74),
		WallMaterial = Enum.Material.WoodPlanks,
		FloorColor = PLANK,
		FloorMaterial = Enum.Material.WoodPlanks,
		GlassColor = Color3.fromRGB(150, 178, 188),
		SecretColor = BARK,
		ExitColor = LEAF,
	})
	-- Round logs on the face, and long ones crossing at the corners.
	for _, side in { -1, 1 } do
		for row = 0, 1 do
			log(kit, 1.3, HavenShell.PanelWidth, CFrame.new(side * PANEL_X, 0.6 + row * 1.25, -0.2))
			log(kit, 1.3, HALF * 2 + 2, CFrame.new(0, 9 + row * 1.25, -0.2))
		end
		column(kit, 1.5, 12, CFrame.new(side * HALF, 6, -0.1), BARK, Enum.Material.Wood)
		column(kit, 0.9, 9, CFrame.new(side * 9.5, 4, -4), BARK, Enum.Material.Wood)
		block(
			kit,
			Vector3.new(14.5, 0.7, DEPTH + 9),
			CFrame.new(side * 6.4, 14.6, DEPTH / 2 - 2.5)
				* CFrame.Angles(0, 0, math.rad(side * -24)),
			PINE,
			Enum.Material.WoodPlanks
		)
	end
	block(kit, Vector3.new(1.2, 0.8, DEPTH + 9.4), CFrame.new(0, 17.5, DEPTH / 2 - 2.5), BARK_DARK)
	addSign(kit, "RANGER RIPPLE", 12.4, -3.8)

	block(kit, Vector3.new(8, 3, 2.4), CFrame.new(-4.5, 1.5, 14), BARK, Enum.Material.Wood)
	block(kit, Vector3.new(8.6, 0.4, 3), CFrame.new(-4.5, 3.2, 14), LOG_END, Enum.Material.Wood)
	block(kit, Vector3.new(1.8, 1.1, 1), CFrame.new(-6.5, 3.9, 14), TEAL)
	column(kit, 0.12, 2, CFrame.new(-7.2, 5.2, 14), ROCK_DARK)
	-- The wide-brimmed hat gives away whose desk it is.
	column(kit, 2.4, 0.2, CFrame.new(-3, 3.5, 14), PLANK)
	chunk(kit, Vector3.new(1.3, 1.4, 1.3), CFrame.new(-3, 3.9, 14), PLANK)
	local back = CFrame.new(0, 0, DEPTH - 1.2)
	block(kit, Vector3.new(6, 4, 0.3), back * CFrame.new(-4.5, 7, 0), Color3.fromRGB(206, 192, 156))
	chunk(kit, Vector3.new(2.4, 1.6, 0.5), back * CFrame.new(-5.4, 7.2, -0.1), LEAF)
	chunk(kit, Vector3.new(1.6, 0.6, 0.5), back * CFrame.new(-3.2, 6.4, -0.1), WATER)
	block(kit, Vector3.new(4, 0.7, 8), CFrame.new(-8, 1.6, 7), RED, Enum.Material.Fabric)
	chunk(kit, Vector3.new(3, 0.9, 1.6), CFrame.new(-8, 2.3, 10), WHITE, Enum.Material.Fabric)
	addLantern(kit, Vector3.new(0, 9, 8))
	addLantern(kit, Vector3.new(-9.5, 7.4, -4.8))
end

local function buildCave(kit: Kit)
	HavenShell.buildRoom(kit.Parent, kit.Cubby, {
		WallColor = ROCK_DARK,
		WallMaterial = Enum.Material.Slate,
		FloorColor = Color3.fromRGB(120, 104, 98),
		FloorMaterial = Enum.Material.Ground,
		SecretColor = Color3.fromRGB(92, 88, 100),
		ExitColor = LEAF,
	})
	-- Boulders pile up around the mouth and over the roof.
	for step = 0, 10 do
		local angle = math.pi * step / 10
		addRock(kit, Vector3.new(math.cos(angle) * 5.9, 1.5 + math.sin(angle) * 9, 0.2), 4.4)
	end
	for _, side in { -1, 1 } do
		for index = 0, 5 do
			addRock(
				kit,
				Vector3.new(side * (7.5 + index % 2 * 3.5), 1.5 + index // 2 * 4.4, 0.8),
				6
			)
		end
	end
	for index = 0, 8 do
		addRock(kit, Vector3.new(index % 3 * 8 - 8, 13, 4 + index // 3 * 6), 10)
	end
	for index = 0, 7 do
		local side = if index % 2 == 0 then -1 else 1
		local spot = Vector3.new(side * 8.6, 0.6, 4 + index * 1.6)
		local crystal = block(
			kit,
			Vector3.new(0.8, 2.2 + index % 3, 0.8),
			CFrame.new(spot) * CFrame.Angles(0.2, index, side * 0.35),
			if index % 3 == 0 then Color3.fromRGB(150, 138, 186) else CRYSTAL
		)
		crystal.Transparency = 0.15
		if index < 4 then
			addLight(crystal, crystal.Color, 14)
		end
		column(
			kit,
			0.9,
			1.6 + index % 3 * 0.7,
			CFrame.new(index * 2.4 - 8.4, 11.2, 5 + index % 4 * 2.6),
			ROCK
		)
	end
	-- Two sleepy eyes in a dark corner.
	for _, side in { -0.45, 0.45 } do
		chunk(kit, Vector3.new(0.5, 0.35, 0.2), CFrame.new(6 + side, 9.6, 16.8), GLOW).Material =
			Enum.Material.Neon
	end
end

local function buildHollowTree(kit: Kit)
	HavenShell.buildRoom(kit.Parent, kit.Cubby, {
		WallColor = Color3.fromRGB(122, 92, 68),
		WallMaterial = Enum.Material.Wood,
		FloorColor = LOG_END,
		FloorMaterial = Enum.Material.Wood,
		SecretColor = BARK,
		ExitColor = LEAF,
	})
	Trim.arch(kit.Parent, kit.Front, {
		Width = HillLayout.DoorWidth,
		SpringHeight = 5.5,
		WallTop = 12,
		Depth = 2,
		WallColor = BARK,
		TrimColor = BARK_DARK,
	})
	-- Ridges of bark, thick at the foot, turn the box into a trunk.
	for index = 0, 5 do
		for _, side in { -1, 1 } do
			local x = side * (5.4 + index * 1.15)
			local z = 0.4 + index * index * 0.09
			column(
				kit,
				2.6,
				17,
				CFrame.new(x, 8, z),
				if index % 2 == 0 then BARK else BARK_DARK,
				Enum.Material.Wood
			)
			chunk(kit, Vector3.new(3, 4, 4), CFrame.new(x, 0.6, z - 0.8), BARK, Enum.Material.Wood)
		end
	end
	for x = -4, 4, 2 do
		column(kit, 2.6, 5, CFrame.new(x, 14.6, 0.6), BARK, Enum.Material.Wood)
	end
	column(kit, 21, 1, CFrame.new(0, 16.4, DEPTH / 2), LOG_END, Enum.Material.Wood)
	for ring = 1, 3 do
		column(
			kit,
			21 - ring * 5,
			1 + ring * 0.04,
			CFrame.new(0, 16.45, DEPTH / 2),
			if ring % 2 == 1 then PLANK else LOG_END,
			Enum.Material.Wood
		)
	end
	for index = 0, 6 do
		local angle = index * 0.9
		chunk(
			kit,
			Vector3.new(9, 6, 9),
			CFrame.new(math.cos(angle) * 9, 18, DEPTH / 2 + math.sin(angle) * 7)
				* CFrame.Angles(0.2, index * 1.3, 0.15),
			if index % 2 == 0 then LEAF else LEAF_LIGHT,
			Enum.Material.SmoothPlastic
		)
	end
	for index = 0, 4 do
		local acorn = CFrame.new(-7.5 + index % 3 * 1.6, 0.8 + index // 3 * 1.3, 14)
		chunk(kit, Vector3.new(1.5, 1.8, 1.5), acorn, PLANK)
		chunk(kit, Vector3.new(1.7, 0.9, 1.7), acorn * CFrame.new(0, 0.7, 0), BARK_DARK)
	end
	column(kit, 4, 2.4, CFrame.new(1.5, 1.2, 14.4), BARK, Enum.Material.Wood)
	column(kit, 3.6, 2.45, CFrame.new(1.5, 1.2, 14.4), LOG_END, Enum.Material.Wood)
	addLantern(kit, Vector3.new(0, 9.4, 9))
end

local function buildFishingHole(kit: Kit)
	addThicket(kit, true)
	addRockBarrier(kit)
	column(
		kit,
		13,
		0.2,
		CFrame.new(0, 0.06, 11.5),
		Color3.fromRGB(176, 156, 120),
		Enum.Material.Sand
	)
	local pond = column(kit, 11.4, 0.22, CFrame.new(0, 0.1, 11.5), WATER, Enum.Material.Glass)
	pond.Transparency = 0.1
	for plank = 0, 4 do
		block(
			kit,
			Vector3.new(3.4, 0.3, 1.1),
			CFrame.new(0, 0.5, 6 + plank * 1.25),
			PLANK,
			Enum.Material.Wood
		)
	end
	-- A canoe pulled up on the bank.
	local canoe = CFrame.new(7.6, 0.9, 7) * CFrame.Angles(0, math.rad(-12), math.rad(-8))
	chunk(kit, Vector3.new(3, 2, 9), canoe, RED)
	chunk(kit, Vector3.new(2.3, 1.2, 7.8), canoe * CFrame.new(0, 0.55, 0), PLANK)
	column(
		kit,
		0.3,
		6,
		canoe * CFrame.new(0.4, 1.2, 0) * CFrame.Angles(math.rad(80), 0, 0),
		LOG_END
	)
	for _, spot in
		{ Vector3.new(-2.6, 0.25, 13), Vector3.new(3, 0.25, 12), Vector3.new(0.6, 0.25, 15) }
	do
		chunk(kit, Vector3.new(1.8, 0.2, 1.8), CFrame.new(spot), LEAF_LIGHT)
	end
	column(
		kit,
		0.18,
		8,
		CFrame.new(-8.6, 3.4, 5) * CFrame.Angles(math.rad(-35), 0, math.rad(20)),
		BARK_DARK
	)
	block(kit, Vector3.new(2.4, 1.6, 1.8), CFrame.new(-8, 0.8, 4), TEAL)
	addSign(kit, "FUDGE POND", 8, 1)
	for _, side in { -1, 1 } do
		column(kit, 0.8, 9.4, CFrame.new(side * 4.6, 4.7, 1), BARK, Enum.Material.Wood)
	end
end

local function buildWaterfall(kit: Kit)
	addRockBarrier(kit)
	for _, side in { -1, 1 } do
		for index = 0, 9 do
			addRock(
				kit,
				Vector3.new(side * (HALF + 0.5), 2 + index // 5 * 6, 3 + index % 5 * 4.4),
				7.5
			)
		end
	end
	-- The cliff leaves room behind the water, where the secret is.
	for index = 0, 5 do
		local side = if index % 2 == 0 then -1 else 1
		addRock(kit, Vector3.new(side * 8, 3 + index // 2 * 7, DEPTH + 0.5), 9)
	end
	for index = -1, 1 do
		addRock(kit, Vector3.new(index * 8, 18, DEPTH + 4), 11)
	end
	for strip = -2, 2 do
		local fall = block(
			kit,
			Vector3.new(2.1, 17, 0.6),
			CFrame.new(strip * 2, 8.5, DEPTH - 1.3 - strip % 2 * 0.3),
			if strip % 2 == 0 then WATER else FOAM
		)
		fall.Transparency = 0.25
	end
	column(kit, 12, 0.2, CFrame.new(0, 0.08, 14), WATER, Enum.Material.Glass)
	for index = 0, 6 do
		chunk(kit, Vector3.new(2.6, 1.6, 1.8), CFrame.new(index * 1.8 - 5.4, 0.4, DEPTH - 2), FOAM)
	end
	for index = 0, 3 do
		column(
			kit,
			3 - index * 0.2,
			0.5,
			CFrame.new(index % 2 * 2.4 - 1.2, 0.2, 5 + index * 2.6),
			ROCK,
			Enum.Material.Slate
		)
	end
	for _, side in { -1, 1 } do
		for index = 0, 2 do
			chunk(
				kit,
				Vector3.new(3, 1, 3.6),
				CFrame.new(side * 8, 1 + index * 0.6, 5 + index * 2)
					* CFrame.Angles(0.4, index * 2, 0),
				LEAF_LIGHT,
				Enum.Material.Grass
			)
		end
	end
end

-- What is left of an old lodge: broken pillars, a doorway, and fallen stones.
local function buildRuins(kit: Kit)
	addThicket(kit, true)
	addRockBarrier(kit)
	local stone = Enum.Material.Limestone
	local pale = Color3.fromRGB(158, 152, 140)
	for index, spot in
		{
			Vector3.new(-8.6, 9, 5),
			Vector3.new(-8.6, 5.5, 11),
			Vector3.new(-8.6, 11, 17),
			Vector3.new(8.6, 6.5, 5),
			Vector3.new(8.6, 11, 11),
			Vector3.new(8.6, 4.5, 17),
		}
	do
		local height = spot.Y
		block(kit, Vector3.new(3, 1, 3), CFrame.new(spot.X, 0.5, spot.Z), ROCK, stone)
		block(kit, Vector3.new(2, height, 2), CFrame.new(spot.X, height / 2, spot.Z), pale, stone)
		-- A slanted break where the top came off, or a cap where it held.
		if height > 8 then
			block(kit, Vector3.new(2.9, 0.9, 2.9), CFrame.new(spot.X, height, spot.Z), ROCK, stone)
		else
			block(
				kit,
				Vector3.new(1.9, 1.6, 1.9),
				CFrame.new(spot.X, height, spot.Z) * CFrame.Angles(0.4, index, 0.3),
				pale,
				stone
			)
		end
	end
	block(kit, Vector3.new(1.8, 1.6, 9), CFrame.new(8.6, 11.8, 13.6), pale, stone)
	block(
		kit,
		Vector3.new(1.8, 1.6, 7),
		CFrame.new(-5.8, 1.6, 9) * CFrame.Angles(0.32, 0.7, 0),
		pale,
		stone
	)
	for index = 0, 8 do
		block(
			kit,
			Vector3.new(4.6, 0.3, 4),
			CFrame.new(index % 3 * 4.9 - 4.9, 0.08, 6 + index // 3 * 4.3)
				* CFrame.Angles(0, index * 0.04, 0),
			if index % 2 == 0 then ROCK else pale,
			Enum.Material.Slate
		)
	end
	for index = 0, 4 do
		addRock(kit, Vector3.new(index * 2.1 - 3, 0.5, 16.6), 1.6 + index % 2 * 0.7)
	end
	addLantern(kit, Vector3.new(7, 7.4, 5))
end

local function buildLookout(kit: Kit)
	addThicket(kit, true)
	addLogBarrier(kit)
	for _, side in { -1, 1 } do
		for _, z in { 3.5, 15 } do
			column(kit, 1.3, 21, CFrame.new(side * 9, 10.5, z), BARK, Enum.Material.Wood)
		end
		block(
			kit,
			Vector3.new(0.6, 17, 0.6),
			CFrame.new(side * 9, 7, 9.2) * CFrame.Angles(math.rad(42), 0, 0),
			BARK_DARK,
			Enum.Material.Wood
		)
	end
	block(kit, Vector3.new(19, 0.8, 16), CFrame.new(0, 14, 9.2), PLANK, Enum.Material.WoodPlanks)
	block(
		kit,
		Vector3.new(12, 7, 9),
		CFrame.new(0, 17.8, 10),
		Color3.fromRGB(132, 100, 74),
		Enum.Material.WoodPlanks
	)
	for x = -1, 1 do
		block(kit, Vector3.new(3, 3, 0.3), CFrame.new(x * 3.7, 18.6, 5.4), GLOW)
	end
	for tier = 0, 3 do
		block(
			kit,
			Vector3.new(17 - tier * 4, 1.3, 14 - tier * 3.4),
			CFrame.new(0, 21.8 + tier * 1.2, 10),
			RED
		)
	end
	for _, x in { -9.2, 9.2 } do
		block(kit, Vector3.new(0.3, 0.3, 16), CFrame.new(x, 16.8, 9.2), LOG_END)
	end
	block(kit, Vector3.new(19, 0.3, 0.3), CFrame.new(0, 16.8, 1.4), LOG_END)
	for rung = 0, 11 do
		block(kit, Vector3.new(2.6, 0.3, 0.3), CFrame.new(0, 1 + rung * 1.15, 15.2), LOG_END)
	end
	addSign(kit, "SPRINKLE LOOKOUT", 12.6, 1.2)
	for index, spot in
		{ Vector3.new(-7, 1.2, 9), Vector3.new(-6.6, 1.2, 12), Vector3.new(-7, 3.5, 10.4) }
	do
		block(
			kit,
			Vector3.one * 2.4,
			CFrame.new(spot) * CFrame.Angles(0, index * 0.3, 0),
			PLANK,
			Enum.Material.WoodPlanks
		)
	end
	addLantern(kit, Vector3.new(0, 11.6, 9))
end

type Haven = { Build: (kit: Kit) -> (), IsRoom: boolean }

-- Bottom of the hill first. Rooms three and six have the secrets.
const HAVENS: { Haven } = {
	{ Build = buildCampsite, IsRoom = false },
	{ Build = buildRangerStation, IsRoom = true },
	{ Build = buildCave, IsRoom = true },
	{ Build = buildHollowTree, IsRoom = true },
	{ Build = buildFishingHole, IsRoom = false },
	{ Build = buildWaterfall, IsRoom = false },
	{ Build = buildRuins, IsRoom = false },
	{ Build = buildLookout, IsRoom = false },
}

local Module = {}

--[[
	Builds a hiding place that belongs in the woods, a different one for each
	stop up the hill.
]]
function Module.build(parent: Instance, cubby: HillLayout.Cubby)
	local haven = HAVENS[(cubby.Index - 1) % #HAVENS + 1]
	if not haven.IsRoom then
		HavenShell.buildClearing(parent, cubby, {
			WallColor = ROCK_DARK,
			WallMaterial = Enum.Material.Slate,
			FloorColor = DIRT,
			FloorMaterial = Enum.Material.Ground,
			SecretColor = Color3.fromRGB(70, 108, 122),
			ExitColor = LEAF,
		})
	end
	haven.Build({
		Parent = parent,
		Front = HillLayout.getShopFront(cubby),
		Cubby = cubby,
		Random = Random.new(cubby.Index),
	})
end

return Module
