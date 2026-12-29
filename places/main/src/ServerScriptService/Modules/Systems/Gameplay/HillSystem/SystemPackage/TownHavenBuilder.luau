--!strict

const HavenKit = require("./HavenKit")
const HavenShell = require("./HavenShell")
const HillLayout = require("./HillLayout")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")

type Kit = HavenKit.Kit

const block = HavenKit.block
const column = HavenKit.column
const addLight = HavenKit.addLight

const WHITEWASH = Color3.fromRGB(238, 234, 226)
const PLASTER_SHADE = Color3.fromRGB(214, 206, 194)
const BLUE = Color3.fromRGB(38, 92, 164)
const BLUE_DEEP = Color3.fromRGB(28, 62, 116)
const NIGHT = Color3.fromRGB(24, 30, 66)
const TERRACOTTA = Color3.fromRGB(196, 108, 70)
const TERRACOTTA_DARK = Color3.fromRGB(146, 76, 50)
const CLAY_LIGHT = Color3.fromRGB(226, 158, 112)
const STONE = Color3.fromRGB(176, 164, 148)
const STONE_DARK = Color3.fromRGB(124, 114, 106)
const MARBLE = Color3.fromRGB(226, 220, 210)
const TIMBER = Color3.fromRGB(122, 88, 62)
const TIMBER_DARK = Color3.fromRGB(82, 58, 44)
const THATCH = Color3.fromRGB(124, 92, 66)
const CANVAS = Color3.fromRGB(240, 230, 208)
const GOLD = Color3.fromRGB(222, 172, 74)
const IRON = Color3.fromRGB(56, 56, 64)
const GLOW = Color3.fromRGB(255, 196, 112)
const LAMP = Color3.fromRGB(255, 178, 92)
const POOL = Color3.fromRGB(58, 206, 206)
const GRAPE = Color3.fromRGB(104, 58, 128)
const LEAF = Color3.fromRGB(82, 122, 66)
const LEAF_LIGHT = Color3.fromRGB(112, 150, 82)
const BLOSSOM = Color3.fromRGB(214, 72, 136)

const HALF = HillLayout.CubbyHalfLength
const DEPTH = HillLayout.CubbyDepth
const TOP = HavenShell.WallHeight + 1
const DOOR_HEIGHT = 8
const VAULT_SLABS = 11

local function puff(kit: Kit, size: Vector3, offset: CFrame, color: Color3): Part
	local part = Shapes.puff("Decor", size, kit.Front * offset, color)
	part.Parent = kit.Parent
	return part
end

local function cone(kit: Kit, diameter: number, height: number, offset: CFrame, color: Color3)
	Shapes.cone("Decor", diameter, height, kit.Front * offset, color).Parent = kit.Parent
end

-- A cylinder lying down, along the room or across it.
local function roll(
	kit: Kit,
	diameter: number,
	length: number,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	return column(kit, diameter, length, offset * CFrame.Angles(math.pi / 2, 0, 0), color, material)
end

local function addSign(kit: Kit, text: string, height: number, z: number, board: Color3)
	Trim.sign(
		kit.Parent,
		kit.Front * CFrame.new(0, 0, z),
		Vector2.new(0, height),
		Vector2.new(12, 2.1),
		text,
		board,
		WHITEWASH
	)
end

local function addLantern(kit: Kit, position: Vector3)
	block(kit, Vector3.new(1.4, 0.3, 1.4), CFrame.new(position + Vector3.yAxis * 0.9), IRON)
	block(kit, Vector3.new(1.4, 0.2, 1.4), CFrame.new(position - Vector3.yAxis * 0.8), IRON)
	addLight(block(kit, Vector3.new(1, 1.4, 1), CFrame.new(position), GLOW), LAMP, 20)
end

-- A square-cut bush of blossom, hanging or in a pot.
local function addBlossom(kit: Kit, position: Vector3, size: number)
	for index = 0, 3 do
		block(
			kit,
			Vector3.one * size * (0.8 + index % 2 * 0.3),
			CFrame.new(
				position
					+ Vector3.new(
							kit.Random:NextNumber(-0.5, 0.5),
							kit.Random:NextNumber(-0.3, 0.5),
							kit.Random:NextNumber(-0.3, 0.3)
						)
						* size
			) * CFrame.Angles(index, index * 0.8, 0),
			if index == 3 then LEAF else BLOSSOM
		)
	end
end

local function addPot(kit: Kit, x: number, z: number, scale: number, color: Color3)
	column(kit, 1.5 * scale, 0.6 * scale, CFrame.new(x, 0.3 * scale, z), color)
	puff(kit, Vector3.new(2.6, 2.8, 2.6) * scale, CFrame.new(x, 1.8 * scale, z), color)
	column(kit, 1.2 * scale, 0.9 * scale, CFrame.new(x, 3.3 * scale, z), color)
	column(kit, 1.7 * scale, 0.3 * scale, CFrame.new(x, 3.8 * scale, z), CLAY_LIGHT)
end

local function addDoorFrame(kit: Kit, color: Color3)
	for _, side in { -1, 1 } do
		block(
			kit,
			Vector3.new(0.7, DOOR_HEIGHT, 0.7),
			CFrame.new(side * (HillLayout.DoorWidth / 2 + 0.35), DOOR_HEIGHT / 2, -0.2),
			color
		)
	end
	block(kit, Vector3.new(8.2, 0.9, 0.9), CFrame.new(0, DOOR_HEIGHT + 0.4, -0.2), color)
end

-- Glass that glows, seen from the road.
local function getHouseLook(): HavenShell.ShellLook
	return {
		WallColor = WHITEWASH,
		WallMaterial = Enum.Material.Plaster,
		FloorColor = STONE,
		FloorMaterial = Enum.Material.Pavement,
		GlassColor = GLOW,
		SecretColor = PLASTER_SHADE,
		ExitColor = BLUE,
	}
end

-- Where to put big things: away from the back way out.
local function getFarSide(kit: Kit): number
	return -math.sign(HillLayout.getBackExitX(kit.Cubby))
end

local function buildWindmill(kit: Kit)
	HavenShell.buildRoom(kit.Parent, kit.Cubby, getHouseLook())
	addDoorFrame(kit, BLUE)
	for tier = 0, 3 do
		column(
			kit,
			18 - tier * 1.3,
			4.6,
			CFrame.new(0, TOP + 2.2 + tier * 4.4, DEPTH / 2),
			WHITEWASH,
			Enum.Material.Plaster
		)
	end
	column(kit, 14.6, 0.8, CFrame.new(0, TOP + 17.8, DEPTH / 2), STONE)
	cone(kit, 16, 8, CFrame.new(0, TOP + 22, DEPTH / 2), THATCH)

	-- Ten sails around a hub that sticks out over the door.
	local hub = CFrame.new(0, TOP + 12, -0.4)
	roll(kit, 1.6, 6, hub * CFrame.new(0, 0, 2), TIMBER_DARK, Enum.Material.Wood)
	for spoke = 0, 9 do
		local turn = hub * CFrame.Angles(0, 0, spoke / 10 * math.pi * 2)
		block(kit, Vector3.new(0.35, 10.5, 0.35), turn * CFrame.new(0, 5.2, 0), TIMBER_DARK)
		block(
			kit,
			Vector3.new(2, 6, 0.15),
			turn * CFrame.new(1.1, 7, 0.1) * CFrame.Angles(0, 0.2, 0),
			CANVAS
		)
	end
	for _, height in { 3, 9 } do
		local pane = block(
			kit,
			Vector3.new(1.8, 2.4, 0.4),
			CFrame.new(5, TOP + height, 1 + height * 0.09),
			GLOW,
			Enum.Material.Neon
		)
		pane.CFrame *= CFrame.Angles(0, 0.4, 0)
	end
	addSign(kit, "THE DIZZY WHISK", 10.4, -0.1, BLUE)

	-- The millstone, its gears, and sacks of flour.
	column(kit, 6.4, 1.6, CFrame.new(5, 0.8, 11.5), STONE_DARK, Enum.Material.Slate)
	column(kit, 5.6, 1.2, CFrame.new(5, 2.2, 11.5), STONE, Enum.Material.Slate)
	column(kit, 0.8, 9, CFrame.new(5, 7.2, 11.5), TIMBER_DARK, Enum.Material.Wood)
	column(kit, 5, 0.6, CFrame.new(5, 9.6, 11.5), TIMBER, Enum.Material.Wood)
	for tooth = 0, 9 do
		block(
			kit,
			Vector3.new(0.6, 0.6, 0.9),
			CFrame.new(5, 9.6, 11.5)
				* CFrame.Angles(0, tooth / 10 * math.pi * 2, 0)
				* CFrame.new(0, 0, 2.8),
			TIMBER_DARK
		)
	end
	for index = 0, 5 do
		block(
			kit,
			Vector3.new(2.6, 1.5, 1.8),
			CFrame.new(-8 + index % 2 * 0.5, 0.75 + index // 3 * 1.5, 5 + index % 3 * 2.6)
				* CFrame.Angles(0, index % 2 * 0.3, 0),
			CANVAS,
			Enum.Material.Fabric
		)
	end
	addLantern(kit, Vector3.new(-2, 9.6, 9))
end

local function buildBellHouse(kit: Kit)
	HavenShell.buildRoom(kit.Parent, kit.Cubby, getHouseLook())
	addDoorFrame(kit, BLUE)
	-- A ball, so its drum is tall enough to keep the lower half out of the room.
	column(kit, 17, 6.4, CFrame.new(0, TOP + 3.2, DEPTH / 2 + 1), WHITEWASH, Enum.Material.Plaster)
	column(kit, 17.8, 0.7, CFrame.new(0, TOP + 6.4, DEPTH / 2 + 1), PLASTER_SHADE)
	puff(kit, Vector3.new(16.6, 14, 16.6), CFrame.new(0, TOP + 6.6, DEPTH / 2 + 1), BLUE)
	column(kit, 1.8, 1.8, CFrame.new(0, TOP + 14.2, DEPTH / 2 + 1), WHITEWASH)
	puff(kit, Vector3.one * 1.5, CFrame.new(0, TOP + 15.6, DEPTH / 2 + 1), GOLD)
	for pane = 0, 7 do
		local turn = CFrame.new(0, TOP + 3.6, DEPTH / 2 + 1)
			* CFrame.Angles(0, pane / 8 * math.pi * 2 + 0.4, 0)
		block(
			kit,
			Vector3.new(1.4, 1.9, 0.4),
			turn * CFrame.new(0, 0, -8.5),
			GLOW,
			Enum.Material.Neon
		)
	end

	-- Three bells in a stepped wall over the door.
	local gable = kit.Front * CFrame.new(0, TOP, 0)
	for index, x in { -4.4, 0, 4.4 } do
		local rise = if index == 2 then 3 else 0
		Trim.arch(kit.Parent, gable * CFrame.new(x, rise, 0), {
			Width = 2.6,
			SpringHeight = 3,
			WallTop = 5.6,
			Depth = 1.6,
			WallColor = WHITEWASH,
			TrimColor = PLASTER_SHADE,
		})
		cone(kit, 2, 1.9, CFrame.new(x, TOP + rise + 2.5, 0.8), GOLD)
		puff(kit, Vector3.one * 0.6, CFrame.new(x, TOP + rise + 1.4, 0.8), IRON)
	end
	block(kit, Vector3.new(4.6, 3, 1.6), CFrame.new(0, TOP + 1.5, 0.8), WHITEWASH)
	addSign(kit, "WOBBLY JELLY DOME", 10.4, -0.1, BLUE_DEEP)

	-- Benches facing a round window of blue glass, with candles under it.
	for row = 0, 1 do
		for _, side in { -1, 1 } do
			block(
				kit,
				Vector3.new(5, 0.4, 1.4),
				CFrame.new(side * 6, 1.6, 6 + row * 4),
				TIMBER,
				Enum.Material.Wood
			)
			block(
				kit,
				Vector3.new(4.4, 1.5, 0.4),
				CFrame.new(side * 6, 0.75, 6 + row * 4),
				TIMBER_DARK,
				Enum.Material.Wood
			)
		end
	end
	for ring = 0, 2 do
		local disc = roll(
			kit,
			6.4 - ring * 1.9,
			0.2,
			CFrame.new(0, 6.4, DEPTH - 1.2 - ring * 0.1),
			if ring % 2 == 0 then BLUE else POOL
		)
		disc.Material = if ring == 1 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	for candle = -4, 4 do
		local height = 1.6 + math.abs(candle) % 2 * 0.6
		column(kit, 0.5, height, CFrame.new(candle, height / 2, DEPTH - 2.4), CANVAS)
		local flame = puff(
			kit,
			Vector3.new(0.35, 0.8, 0.35),
			CFrame.new(candle, height + 0.4, DEPTH - 2.4),
			GLOW
		)
		flame.Material = Enum.Material.Neon
		if candle == 0 then
			addLight(flame, LAMP, 22)
		end
	end
end

local function addBarrel(kit: Kit, position: Vector3, isFacingRoom: boolean)
	local offset = CFrame.new(position)
		* (if isFacingRoom then CFrame.Angles(math.pi / 2, 0, 0) else CFrame.identity)
	column(kit, 3.6, 3.8, offset, TIMBER, Enum.Material.WoodPlanks)
	for _, height in { -1.2, 1.2 } do
		column(kit, 3.8, 0.35, offset * CFrame.new(0, height, 0), IRON)
	end
end

local function buildCellar(kit: Kit)
	local look = getHouseLook()
	look.WallColor = Color3.fromRGB(230, 212, 184)
	look.FloorColor = STONE_DARK
	look.FloorMaterial = Enum.Material.Cobblestone
	look.SecretColor = TIMBER_DARK
	HavenShell.buildRoom(kit.Parent, kit.Cubby, look)
	addDoorFrame(kit, TIMBER_DARK)
	-- One long barrel vault, with a round window over the door.
	local depth = HillLayout.getHavenDepth(kit.Cubby)
	for slab = 0, VAULT_SLABS - 1 do
		local angle = (slab + 0.5) / VAULT_SLABS * math.pi
		local turn = CFrame.new(0, TOP - 1, 0) * CFrame.Angles(0, 0, angle - math.pi / 2)
		local width = HALF * math.pi / VAULT_SLABS + 0.5
		block(
			kit,
			Vector3.new(width, 1, depth - 0.6),
			turn * CFrame.new(0, HALF - 0.9, depth / 2),
			look.WallColor,
			Enum.Material.Plaster
		)
		for rib = 0, 3 do
			block(
				kit,
				Vector3.new(width, 1.6, 1),
				turn * CFrame.new(0, HALF - 0.7, 0.6 + rib * (depth - 1.2) / 3),
				WHITEWASH
			)
		end
	end
	-- The wall that closes its front, in steps the ribs cover.
	for row = 0, 4 do
		local height = row * 2 + 1
		local reach = math.sqrt((HALF - 1) ^ 2 - (height + 0.8) ^ 2)
		block(
			kit,
			Vector3.new(reach * 2, 2, 0.8),
			CFrame.new(0, TOP - 1 + height, 0.9),
			look.WallColor,
			Enum.Material.Plaster
		)
	end
	roll(kit, 5, 0.3, CFrame.new(0, TOP + 5.4, 0.4), TIMBER_DARK)
	roll(kit, 4.2, 0.4, CFrame.new(0, TOP + 5.4, 0.3), GLOW, Enum.Material.Neon)
	block(kit, Vector3.new(0.3, 4.4, 0.6), CFrame.new(0, TOP + 5.4, -0.1), TIMBER_DARK)
	block(kit, Vector3.new(4.4, 0.3, 0.6), CFrame.new(0, TOP + 5.4, -0.1), TIMBER_DARK)
	addSign(kit, "GRAPE SORBET CELLAR", 10.4, -0.1, GRAPE)

	-- A wall of barrels hides the way through, since nothing in it is solid.
	for row = 0, 2 do
		for index = -2, 2 do
			addBarrel(kit, Vector3.new(index * 3.9, 2 + row * 3.8, DEPTH - 2.6), true)
		end
	end
	addBarrel(kit, Vector3.new(-8.4, 1.9, 5), false)
	addBarrel(kit, Vector3.new(8.4, 1.9, 8), false)
	-- The stomping tub, and a crate of grapes.
	column(kit, 5.6, 1.8, CFrame.new(6.4, 0.9, 5), TIMBER, Enum.Material.WoodPlanks)
	column(kit, 5, 0.4, CFrame.new(6.4, 1.7, 5), GRAPE)
	for index = 0, 9 do
		puff(
			kit,
			Vector3.one * 0.9,
			CFrame.new(-7.6 + index % 3 * 0.8, 0.6 + index // 5 * 0.6, 9.4 + index % 4 * 0.7),
			GRAPE
		)
	end
	addLantern(kit, Vector3.new(0, 9.4, 7))
	addLantern(kit, Vector3.new(0, 9.4, DEPTH + 5))
end

local function rock(kit: Kit, position: Vector3, size: Vector3)
	block(
		kit,
		size,
		CFrame.new(position)
			* CFrame.Angles(
				kit.Random:NextNumber(-0.22, 0.22),
				kit.Random:NextNumber(0, 6),
				kit.Random:NextNumber(-0.22, 0.22)
			),
		if kit.Random:NextNumber() < 0.5 then STONE else STONE_DARK,
		Enum.Material.Limestone
	)
end

local function buildGrotto(kit: Kit)
	HavenShell.buildRoom(kit.Parent, kit.Cubby, {
		WallColor = STONE_DARK,
		WallMaterial = Enum.Material.Limestone,
		FloorColor = STONE,
		FloorMaterial = Enum.Material.Limestone,
		SecretColor = STONE_DARK,
		ExitColor = POOL,
	})
	-- Boulders piled over the room, open only at the door.
	for _, side in { -1, 1 } do
		for row = 0, 3 do
			rock(
				kit,
				Vector3.new(side * (8.4 - row * 0.7), 1.6 + row * 3.6, -0.4),
				Vector3.new(7.4 - row * 0.5, 4.6, 4)
			)
		end
	end
	for index = 0, 13 do
		rock(
			kit,
			Vector3.new(
				index % 4 * 6 - 9,
				TOP + 1.4 + kit.Random:NextNumber(0, 2.4),
				1 + index // 4 * 5
			),
			Vector3.new(8.4, kit.Random:NextNumber(4, 6.4), 7)
		)
	end
	rock(kit, Vector3.new(0, 11.4, -0.8), Vector3.new(9, 3.6, 4))
	addSign(kit, "BLUE SLUSH GROTTO", 10.6, -3.2, BLUE_DEEP)

	-- Still water that lights the whole cave from below.
	local side = getFarSide(kit)
	local pool = column(kit, 11, 0.3, CFrame.new(side * 3.6, 0.14, 10), POOL)
	pool.Transparency = 0.2
	addLight(pool, POOL, 34)
	column(kit, 7, 0.34, CFrame.new(side * 4, 0.18, 10.4), Color3.fromRGB(150, 240, 232)).Material =
		Enum.Material.Neon
	for index = 0, 11 do
		local angle = index / 12 * math.pi * 2
		rock(
			kit,
			Vector3.new(side * 3.6 + math.cos(angle) * 5.8, 0.3, 10 + math.sin(angle) * 5.8),
			Vector3.new(2, 1.4, 1.8)
		)
	end
	for index = 0, 10 do
		local length = kit.Random:NextNumber(1.4, 4)
		cone(
			kit,
			1.3,
			length,
			CFrame.new(index % 4 * 5 - 7.6, 12 - length / 2, 4 + index // 4 * 5)
				* CFrame.Angles(math.pi, 0, 0),
			STONE_DARK
		)
	end
	-- A little boat somebody rowed in and never got back out.
	local boat = CFrame.new(side * 4.4, 0.9, 11) * CFrame.Angles(0, 0.5, 0.06)
	block(kit, Vector3.new(2.4, 1, 5.4), boat, BLUE)
	block(kit, Vector3.new(2.7, 0.3, 5.7), boat * CFrame.new(0, 0.6, 0), WHITEWASH)
	block(kit, Vector3.new(1.9, 0.35, 4.8), boat * CFrame.new(0, 0.7, 0), TIMBER_DARK)
	block(kit, Vector3.new(0.3, 0.3, 6), boat * CFrame.new(1.4, 1, 0), TIMBER)
end

local function buildTaverna(kit: Kit)
	local look = getHouseLook()
	HavenShell.buildClearing(kit.Parent, kit.Cubby, look)
	-- Whitewashed garden walls stand where the fences are.
	for _, side in { -1, 1 } do
		block(
			kit,
			Vector3.new(1.2, 9, DEPTH),
			CFrame.new(side * (HALF - 0.4), 3.5, DEPTH / 2),
			WHITEWASH,
			Enum.Material.Plaster
		)
		block(
			kit,
			Vector3.new(1.8, 0.6, DEPTH + 0.6),
			CFrame.new(side * (HALF - 0.4), 8.2, DEPTH / 2),
			BLUE
		)
		block(
			kit,
			Vector3.new(HavenShell.PanelWidth, 3.2, 1.8),
			CFrame.new(side * (HillLayout.DoorWidth + HavenShell.PanelWidth) / 2, 1.6, 1),
			WHITEWASH,
			Enum.Material.Plaster
		)
		for pot = 0, 2 do
			addBlossom(kit, Vector3.new(side * (4.6 + pot * 2.4), 3.9, 1), 1.3)
		end
	end
	block(
		kit,
		Vector3.new(HALF * 2, 12, 1.2),
		CFrame.new(0, 5, DEPTH - 0.4),
		WHITEWASH,
		Enum.Material.Plaster
	)
	-- The pergola: posts, beams, and a vine heavy with grapes.
	for _, x in { -9, -3.6, 3.6, 9 } do
		for _, z in { 2.4, DEPTH - 1.4 } do
			block(kit, Vector3.new(0.7, 11, 0.7), CFrame.new(x, 5.5, z), TIMBER, Enum.Material.Wood)
		end
		block(
			kit,
			Vector3.new(0.6, 0.7, DEPTH),
			CFrame.new(x, 11, DEPTH / 2),
			TIMBER_DARK,
			Enum.Material.Wood
		)
	end
	for beam = 0, 6 do
		block(
			kit,
			Vector3.new(HALF * 2 - 0.4, 0.5, 0.6),
			CFrame.new(0, 11.6, 1.4 + beam * 2.6),
			TIMBER,
			Enum.Material.Wood
		)
	end
	for index = 0, 25 do
		block(
			kit,
			Vector3.new(3.6, 0.7, 3),
			CFrame.new(index % 6 * 3.8 - 9.4, 12.2 + index % 3 * 0.2, 2 + index // 6 * 3.6)
				* CFrame.Angles(0, index * 0.7, 0),
			if index % 3 == 0 then LEAF_LIGHT else LEAF
		)
	end
	for bunch = 0, 6 do
		local spot = Vector3.new(bunch % 4 * 5 - 7.4, 10.4, 4 + bunch // 4 * 7 + bunch % 2 * 2)
		for grape = 0, 4 do
			puff(
				kit,
				Vector3.one * 0.8,
				CFrame.new(spot + Vector3.new(grape % 2 * 0.5, -grape * 0.4, (grape + 1) % 2 * 0.4)),
				GRAPE
			)
		end
	end
	for bulb = 0, 11 do
		local lamp = puff(
			kit,
			Vector3.one * 0.6,
			CFrame.new(bulb % 6 * 3.6 - 9, 9.8 - bulb % 2 * 0.5, 5 + bulb // 6 * 8),
			GLOW
		)
		lamp.Material = Enum.Material.Neon
		if bulb == 2 or bulb == 9 then
			addLight(lamp, LAMP, 26)
		end
	end
	-- Round tables with checkered cloths, and chairs pulled out in a hurry.
	for _, spot in { Vector3.new(-6.4, 0, 7), Vector3.new(6.4, 0, 7.6), Vector3.new(5.4, 0, 13.4) } do
		column(kit, 0.6, 2.6, CFrame.new(spot + Vector3.yAxis * 1.3), IRON)
		column(kit, 4.2, 0.3, CFrame.new(spot + Vector3.yAxis * 2.7), WHITEWASH)
		for patch = 0, 7 do
			block(
				kit,
				Vector3.new(0.7, 0.34, 0.7),
				CFrame.new(spot + Vector3.yAxis * 2.72)
					* CFrame.new(patch % 4 * 0.9 - 1.3, 0, patch // 4 * 1.8 - 0.9 + patch % 2 * 0.8),
				BLUE
			)
		end
		for _, side in { -1, 1 } do
			local chair = CFrame.new(spot + Vector3.new(side * 3, 0, side * 0.5))
				* CFrame.Angles(0, side * (math.pi / 2 + 0.25), 0)
			block(kit, Vector3.new(1.6, 0.3, 1.6), chair * CFrame.new(0, 1.6, 0), BLUE)
			block(kit, Vector3.new(1.6, 2, 0.3), chair * CFrame.new(0, 2.6, -0.7), BLUE)
			block(kit, Vector3.new(1.3, 1.5, 1.3), chair * CFrame.new(0, 0.75, 0), BLUE_DEEP)
		end
	end
	addSign(kit, "BANANA SPLIT TAVERNA", 13.4, 0.6, TERRACOTTA)
end

local function buildTemple(kit: Kit)
	local look = getHouseLook()
	look.WallColor = MARBLE
	look.WallMaterial = Enum.Material.Marble
	look.FloorColor = MARBLE
	look.FloorMaterial = Enum.Material.Marble
	look.GlassColor = nil
	look.SecretColor = BLUE_DEEP
	HavenShell.buildRoom(kit.Parent, kit.Cubby, look)
	for _, x in { -9.6, -4.6, 4.6, 9.6 } do
		column(kit, 2, 11, CFrame.new(x, 5.8, -0.7), MARBLE, Enum.Material.Marble)
		block(kit, Vector3.new(2.6, 0.7, 2.6), CFrame.new(x, 0.35, -0.7), STONE)
		block(kit, Vector3.new(2.8, 0.8, 2.8), CFrame.new(x, 11.6, -0.7), STONE)
	end
	local depth = HillLayout.getHavenDepth(kit.Cubby)
	block(kit, Vector3.new(23.4, 2.4, 3.4), CFrame.new(0, TOP + 0.6, -0.6), MARBLE)
	Trim.gable(
		kit.Parent,
		kit.Front * CFrame.new(0, 0, -2.2),
		Vector3.new(25, 5.6, depth + 2),
		TOP + 1.8,
		TERRACOTTA,
		MARBLE
	)
	addSign(kit, "TEMPLE OF PARFAITS", TOP + 0.6, -2.4, BLUE_DEEP)

	-- Whoever they built it for fell asleep long ago, on a pillow of stone.
	local head = CFrame.new(5.4, 2.6, 11) * CFrame.Angles(0, 0.5, math.rad(74))
	block(kit, Vector3.new(6.6, 1.2, 5), CFrame.new(5.4, 0.6, 11) * CFrame.Angles(0, 0.5, 0), STONE)
	block(kit, Vector3.new(3.6, 5, 3.6), head, MARBLE, Enum.Material.Marble)
	block(kit, Vector3.new(0.9, 1.8, 0.8), head * CFrame.new(0, 0, -2), STONE)
	for _, side in { -1, 1 } do
		block(kit, Vector3.new(1.1, 0.25, 0.2), head * CFrame.new(side * 0.95, 0.7, -1.85), IRON)
	end
	block(kit, Vector3.new(1.3, 0.3, 0.3), head * CFrame.new(0, -1.5, -1.85), STONE_DARK)
	for curl = 0, 8 do
		puff(
			kit,
			Vector3.one * 1.5,
			head * CFrame.new(curl % 3 * 1.4 - 1.4, 2.4, curl // 3 * 1.4 - 1.4),
			STONE
		)
	end
	-- The mosaic at the back is a night sky, and nothing behind it but air.
	for index = 0, 23 do
		block(
			kit,
			Vector3.new(0.7, 0.7, 0.3),
			CFrame.new(
				kit.Random:NextNumber(-8.6, 8.6),
				kit.Random:NextNumber(1.5, 11),
				DEPTH - 1.1
			) * CFrame.Angles(0, 0, math.pi / 4),
			if index % 4 == 0 then GOLD else POOL
		)
	end
	for _, z in { 6, DEPTH + 5 } do
		column(kit, 2.6, 0.7, CFrame.new(-7, 3.4, z), GOLD, Enum.Material.Metal)
		column(kit, 0.7, 3, CFrame.new(-7, 1.5, z), GOLD, Enum.Material.Metal)
		local coals = block(kit, Vector3.new(1.4, 0.5, 1.4), CFrame.new(-7, 3.9, z), GLOW)
		addLight(coals, LAMP, 26)
		local fire = Instance.new("Fire")
		fire.Size = 3
		fire.Heat = 5
		fire.Parent = coals
	end
end

local function buildPottery(kit: Kit)
	local look = getHouseLook()
	look.WallColor = TERRACOTTA
	look.FloorColor = CLAY_LIGHT
	look.GlassColor = nil
	look.ExitColor = TERRACOTTA_DARK
	HavenShell.buildRoom(kit.Parent, kit.Cubby, look)
	-- The whole front is a giant pot lying on its side, and the door is its mouth.
	local rings = {
		{ Radius = 6.4, Z = -2.6, Color = CLAY_LIGHT },
		{ Radius = 5.6, Z = -1.4, Color = TERRACOTTA },
		{ Radius = 7, Z = 0, Color = TERRACOTTA_DARK },
		{ Radius = 9, Z = 2, Color = TERRACOTTA },
		{ Radius = 10.6, Z = 5, Color = CLAY_LIGHT },
		{ Radius = 11.2, Z = 9, Color = TERRACOTTA },
		{ Radius = 10.4, Z = 13, Color = TERRACOTTA_DARK },
		{ Radius = 8.6, Z = 16.4, Color = TERRACOTTA },
	}
	for _, ring in rings do
		local isMouth = ring.Z < 0
		local center = CFrame.new(0, if isMouth then 4.4 else 6, ring.Z)
		for stone = 0, 15 do
			local angle = stone / 16 * math.pi * 2
			-- Nothing across the way in.
			if math.sin(angle) * ring.Radius < -3.6 and ring.Z < 3 then
				continue
			end
			block(
				kit,
				Vector3.new(ring.Radius * 0.42, 1.7, if isMouth then 1.5 else 4.4),
				center * CFrame.Angles(0, 0, angle) * CFrame.new(0, ring.Radius, 0),
				ring.Color
			)
		end
	end
	for _, side in { -1, 1 } do
		-- Handles, big enough to lift it with a crane.
		for step = 0, 4 do
			local angle = step / 4 * math.pi
			block(
				kit,
				Vector3.new(1.4, 3.4, 1.4),
				CFrame.new(side * (7.6 + math.sin(angle) * 3), 9, 1 + math.cos(angle) * 3)
					* CFrame.Angles(angle - math.pi / 2, 0, 0),
				TERRACOTTA_DARK
			)
		end
	end
	addSign(kit, "BIG POT WAFERS", 12.6, -3.4, TERRACOTTA_DARK)

	local side = getFarSide(kit)
	for shelf = 0, 1 do
		block(
			kit,
			Vector3.new(1.8, 0.4, 12),
			CFrame.new(side * 8.8, 3.4 + shelf * 4, 10),
			TIMBER,
			Enum.Material.Wood
		)
	end
	for index = 0, 9 do
		local spot = Vector3.new(side * 8.8, 3.6 + index // 5 * 4, 5 + index % 5 * 2.5)
		puff(
			kit,
			Vector3.new(1.4, 1.8, 1.4),
			CFrame.new(spot + Vector3.yAxis * 0.9),
			({ BLUE, CLAY_LIGHT, TERRACOTTA_DARK })[index % 3 + 1]
		)
		column(kit, 0.8, 0.6, CFrame.new(spot + Vector3.yAxis * 1.9), WHITEWASH)
	end
	addPot(kit, -side * 8.4, 4.6, 1.2, TERRACOTTA_DARK)
	addPot(kit, side * 4.4, 15, 1.5, BLUE)
	-- The kiln, still hot.
	puff(kit, Vector3.new(6, 8, 6), CFrame.new(side * 1.2, 2.4, 14.4), STONE_DARK)
	addLight(
		block(kit, Vector3.new(2, 1.8, 0.6), CFrame.new(side * 1.2, 1.8, 11.6), GLOW),
		LAMP,
		28
	)
	-- A half-made pot on the wheel.
	column(kit, 3, 0.5, CFrame.new(-side * 7, 1.9, 10), TIMBER)
	column(kit, 0.8, 1.8, CFrame.new(-side * 7, 0.9, 10), TIMBER_DARK)
	puff(kit, Vector3.new(1.9, 2.2, 1.9), CFrame.new(-side * 7, 3, 10), CLAY_LIGHT)
end

local function buildObservatory(kit: Kit)
	local look = getHouseLook()
	look.FloorColor = NIGHT
	look.FloorMaterial = Enum.Material.Marble
	HavenShell.buildRoom(kit.Parent, kit.Cubby, look)
	addDoorFrame(kit, GOLD)
	local middle = DEPTH / 2 + 0.6
	column(kit, 19, 6.6, CFrame.new(0, TOP + 3.3, middle), WHITEWASH, Enum.Material.Plaster)
	column(kit, 20, 0.8, CFrame.new(0, TOP + 6.7, middle), GOLD, Enum.Material.Metal)
	puff(kit, Vector3.new(18.4, 14, 18.4), CFrame.new(0, TOP + 7, middle), BLUE_DEEP)
	-- The slit in the dome, with the telescope pushed out through it.
	for step = 0, 6 do
		local angle = math.rad(14 + step * 13)
		block(
			kit,
			Vector3.new(3.6, 2.5, 0.8),
			CFrame.new(0, TOP + 7 + math.sin(angle) * 7, middle - math.cos(angle) * 9.1)
				* CFrame.Angles(angle, 0, 0),
			if step < 6 then GLOW else GOLD,
			if step < 6 then Enum.Material.Neon else nil
		)
	end
	local tube = CFrame.new(0, TOP + 13, middle - 8.6) * CFrame.Angles(math.rad(42), 0, 0)
	roll(kit, 3, 9, tube, GOLD, Enum.Material.Metal)
	roll(kit, 3.6, 1, tube * CFrame.new(0, 0, -4.4), IRON)
	roll(kit, 2.9, 0.2, tube * CFrame.new(0, 0, -5), POOL, Enum.Material.Neon)
	addSign(kit, "STARGAZER'S SUNDAE", 10.4, -0.1, NIGHT)

	-- Stars on the ceiling, joined into a cone with two scoops.
	block(kit, Vector3.new(HALF * 2 - 2.2, 0.2, DEPTH - 3), CFrame.new(0, 11.8, 9.4), NIGHT)
	local stars = {
		Vector2.new(0, 4),
		Vector2.new(-2.6, 8.6),
		Vector2.new(-3.4, 11.4),
		Vector2.new(0, 14.2),
		Vector2.new(3.4, 11.4),
		Vector2.new(2.6, 8.6),
		Vector2.new(0, 4),
	}
	for index, star in stars do
		block(
			kit,
			Vector3.new(0.7, 0.2, 0.7),
			CFrame.new(star.X, 11.6, star.Y) * CFrame.Angles(0, math.pi / 4, 0),
			CANVAS,
			Enum.Material.Neon
		)
		local after = stars[index + 1]
		if after then
			local along = after - star
			block(
				kit,
				Vector3.new(0.12, 0.1, along.Magnitude),
				CFrame.lookAlong(
					Vector3.new((star.X + after.X) / 2, 11.6, (star.Y + after.Y) / 2),
					Vector3.new(along.X, 0, along.Y)
				),
				POOL,
				Enum.Material.Neon
			)
		end
	end
	-- A brass model of the planets.
	local model = CFrame.new(5.8, 0, 11)
	column(kit, 3, 0.6, model * CFrame.new(0, 0.3, 0), TIMBER_DARK)
	column(kit, 0.5, 5, model * CFrame.new(0, 2.8, 0), GOLD, Enum.Material.Metal)
	addLight(puff(kit, Vector3.one * 1.8, model * CFrame.new(0, 5.4, 0), GLOW), LAMP, 24)
	for planet = 1, 4 do
		local turn = model
			* CFrame.new(0, 5.4 - planet * 0.4, 0)
			* CFrame.Angles(0, planet * 1.7, 0)
		local reach = 0.9 + planet * 0.75
		block(kit, Vector3.new(0.14, 0.14, reach), turn * CFrame.new(0, 0, reach / 2), GOLD)
		puff(
			kit,
			Vector3.one * (0.6 + planet % 3 * 0.35),
			turn * CFrame.new(0, 0, reach),
			({ TERRACOTTA, POOL, BLUE, BLOSSOM })[planet]
		)
	end
	for shelf = 0, 11 do
		block(
			kit,
			Vector3.new(1.4, 1.6 + shelf % 3 * 0.3, 0.6),
			CFrame.new(-9, 3.4 + shelf // 6 * 2.6, 6 + shelf % 6 * 0.75),
			({ BLUE, TERRACOTTA, GRAPE, GOLD })[shelf % 4 + 1]
		)
	end
	for shelf = 0, 1 do
		block(kit, Vector3.new(1.8, 0.3, 5.4), CFrame.new(-9, 2.4 + shelf * 2.6, 7.8), TIMBER)
	end
end

const BUILDERS: { (kit: Kit) -> () } = {
	buildWindmill,
	buildBellHouse,
	buildCellar,
	buildGrotto,
	buildTaverna,
	buildTemple,
	buildPottery,
	buildObservatory,
}

local Module = {}

--[[
	Builds the haven that belongs at a cubby. No two in town are alike.
]]
function Module.build(parent: Instance, cubby: HillLayout.Cubby)
	local kit: Kit = {
		Parent = parent,
		Front = HillLayout.getShopFront(cubby),
		Cubby = cubby,
		Random = Random.new(cubby.Index * 31),
	}
	BUILDERS[(cubby.Index - 1) % #BUILDERS + 1](kit)
end

return Module
