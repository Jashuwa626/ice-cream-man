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

const BASALT = Color3.fromRGB(68, 62, 66)
const BASALT_DARK = Color3.fromRGB(50, 45, 50)
const BASALT_LIGHT = Color3.fromRGB(94, 86, 86)
const ASH = Color3.fromRGB(132, 120, 114)
const TEMPLE = Color3.fromRGB(150, 132, 108)
const TEMPLE_DARK = Color3.fromRGB(112, 98, 84)
const MOSS = Color3.fromRGB(104, 122, 68)
const BONE = Color3.fromRGB(222, 208, 180)
const BONE_DARK = Color3.fromRGB(184, 166, 136)
const MAGMA = Color3.fromRGB(255, 116, 34)
const MAGMA_HOT = Color3.fromRGB(255, 190, 74)
const LAVA_ROCK = Color3.fromRGB(226, 98, 40)
const TIMBER = Color3.fromRGB(116, 84, 60)
const TIMBER_DARK = Color3.fromRGB(74, 54, 42)
const BAMBOO = Color3.fromRGB(180, 156, 92)
const POOL = Color3.fromRGB(72, 178, 178)
const CANVAS = Color3.fromRGB(204, 192, 168)
const ORANGE = Color3.fromRGB(206, 108, 42)
const STEEL = Color3.fromRGB(146, 152, 160)
const STEEL_DARK = Color3.fromRGB(78, 82, 90)
const CONCRETE = Color3.fromRGB(136, 132, 128)
const YELLOW = Color3.fromRGB(226, 172, 54)
const RED = Color3.fromRGB(158, 52, 40)
const CRYSTAL = Color3.fromRGB(150, 96, 206)
const CRYSTAL_LIGHT = Color3.fromRGB(196, 152, 236)
const SCREEN = Color3.fromRGB(116, 220, 160)

const HALF = HillLayout.CubbyHalfLength
const DEPTH = HillLayout.CubbyDepth
const PANEL_X = (HillLayout.DoorWidth + HavenShell.PanelWidth) / 2
const SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function wedge(
	kit: Kit,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?
): WedgePart
	local part = Shapes.wedge("Decor", size, kit.Front * offset, color, { Material = material })
	part.Parent = kit.Parent
	return part
end

local function rock(kit: Kit, position: Vector3, size: Vector3, color: Color3?): Part
	local turn = CFrame.Angles(
		kit.Random:NextNumber(-0.25, 0.25),
		kit.Random:NextNumber(0, 6),
		kit.Random:NextNumber(-0.25, 0.25)
	)
	return block(
		kit,
		size,
		CFrame.new(position) * turn,
		color or (if kit.Random:NextNumber() < 0.5 then BASALT else BASALT_LIGHT),
		Enum.Material.Basalt
	)
end

-- Rock around the sides and back of a clearing, clear of the way out.
local function addRidge(kit: Kit)
	for _, side in { -1, 1 } do
		for z = 3, DEPTH + 1, 4 do
			local height = kit.Random:NextNumber(6, 11)
			rock(
				kit,
				Vector3.new(side * (HALF + 0.9), height / 2 - 1, z),
				Vector3.new(4, height, 4.6)
			)
		end
	end
	for x = -HALF, HALF, 3.6 do
		local fromExit = math.abs(x - HillLayout.getBackExitX(kit.Cubby))
		if not kit.Cubby.HasBackExit or fromExit > 4.2 then
			local height = kit.Random:NextNumber(7, 12)
			rock(kit, Vector3.new(x, height / 2 - 1, DEPTH + 1), Vector3.new(4.2, height, 3.6))
		end
	end
end

local function addRockBarrier(kit: Kit)
	for _, side in { -1, 1 } do
		for index = 0, 2 do
			rock(
				kit,
				Vector3.new(side * (HillLayout.DoorWidth / 2 + 1.8 + index * 2.7), 1.1, 1),
				Vector3.new(3, kit.Random:NextNumber(3, 4.2), 2.6)
			)
		end
	end
end

local function addSteam(kit: Kit, position: Vector3, color: Color3, size: number)
	local spot = Instance.new("Attachment")
	spot.Name = "Steam"
	local anchor = block(kit, Vector3.one * 0.2, CFrame.new(position), color)
	anchor.Transparency = 1
	spot.Parent = anchor
	local steam = Instance.new("ParticleEmitter")
	steam.Texture = SMOKE
	steam.Color = ColorSequence.new(color)
	steam.Size = NumberSequence.new(size * 0.5, size * 1.5)
	steam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	steam.Lifetime = NumberRange.new(2.4, 3.6)
	steam.Speed = NumberRange.new(1.4, 2.6)
	steam.SpreadAngle = Vector2.new(14, 14)
	steam.RotSpeed = NumberRange.new(-20, 20)
	steam.Rate = 4
	steam.Parent = spot
end

-- A bowl of fire on a post.
local function addTorch(kit: Kit, x: number, z: number, height: number)
	column(kit, 0.6, height, CFrame.new(x, height / 2, z), TIMBER_DARK, Enum.Material.Wood)
	block(kit, Vector3.new(1.7, 0.8, 1.7), CFrame.new(x, height + 0.2, z), BASALT_DARK)
	local coals = block(kit, Vector3.new(1.2, 0.5, 1.2), CFrame.new(x, height + 0.7, z), MAGMA_HOT)
	addLight(coals, MAGMA, 16)
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 6
	fire.Parent = coals
end

local function addLamp(kit: Kit, position: Vector3, color: Color3)
	block(kit, Vector3.new(1.4, 0.3, 1.4), CFrame.new(position + Vector3.yAxis * 0.6), STEEL_DARK)
	addLight(block(kit, Vector3.new(0.9, 0.9, 0.9), CFrame.new(position), color), color, 18)
end

local function addSign(kit: Kit, text: string, height: number, z: number, color: Color3)
	Trim.sign(
		kit.Parent,
		kit.Front * CFrame.new(0, 0, z),
		Vector2.new(0, height),
		Vector2.new(11, 2.2),
		text,
		color,
		BONE
	)
end

-- Where to put big things: away from the back way out.
local function getFarSide(kit: Kit): number
	return -math.sign(HillLayout.getBackExitX(kit.Cubby))
end

local function buildBaseCamp(kit: Kit)
	addRidge(kit)
	addRockBarrier(kit)
	local side = getFarSide(kit)
	for _, x in { -5.6, 5.6 } do
		column(kit, 0.6, 11, CFrame.new(x, 5.5, 1), STEEL, Enum.Material.Metal)
	end
	addSign(kit, "KABOOM CUPCAKE CAMP", 9.6, 1, ORANGE)

	-- The lab tent: sharp ridge, orange walls, and light coming out of it.
	for _, lean in { -1, 1 } do
		block(
			kit,
			Vector3.new(0.35, 8, 9),
			CFrame.new(side * 6 + lean * 2.15, 3.2, 12) * CFrame.Angles(0, 0, math.rad(lean * 32)),
			if lean == 1 then ORANGE else CANVAS,
			Enum.Material.Fabric
		)
	end
	block(kit, Vector3.new(0.5, 0.5, 9.8), CFrame.new(side * 6, 6.6, 12), STEEL)
	addLamp(kit, Vector3.new(side * 6, 4.4, 11), MAGMA_HOT)

	-- A seismograph that has clearly had a bad day.
	local desk = CFrame.new(side * 7.4, 0, 5.2)
	block(kit, Vector3.new(4.6, 0.4, 2.4), desk * CFrame.new(0, 2.6, 0), STEEL)
	for _, x in { -2, 2 } do
		block(kit, Vector3.new(0.3, 2.6, 2), desk * CFrame.new(x, 1.3, 0), STEEL_DARK)
	end
	block(kit, Vector3.new(3.4, 2.3, 0.6), desk * CFrame.new(0, 4, 0.4), STEEL_DARK)
	block(kit, Vector3.new(3, 1.9, 0.1), desk * CFrame.new(0, 4, 0.06), BASALT_DARK)
	for index = 0, 7 do
		local swing = if index % 2 == 0 then 1 else -1
		block(
			kit,
			Vector3.new(0.12, 0.5 + index * 0.17, 0.1),
			desk * CFrame.new(index * 0.36 - 1.25, 4, 0) * CFrame.Angles(0, 0, swing * 0.35),
			SCREEN,
			Enum.Material.Neon
		)
	end

	-- Silver heat suits on a rail.
	block(kit, Vector3.new(5, 0.25, 0.25), CFrame.new(side * 1, 7, 16), STEEL)
	for index = -1, 1 do
		local suit = CFrame.new(side * 1 + index * 1.6, 0, 16)
		block(
			kit,
			Vector3.new(1.2, 2.8, 0.7),
			suit * CFrame.new(0, 5, 0),
			STEEL,
			Enum.Material.Foil
		)
		block(
			kit,
			Vector3.new(0.5, 2.4, 0.6),
			suit * CFrame.new(-0.35, 2.5, 0),
			STEEL,
			Enum.Material.Foil
		)
		block(
			kit,
			Vector3.new(0.5, 2.4, 0.6),
			suit * CFrame.new(0.35, 2.5, 0),
			STEEL,
			Enum.Material.Foil
		)
	end
	for _, spot in { Vector3.new(-side * 8.6, 1.1, 5), Vector3.new(-side * 8.4, 3.3, 5.2) } do
		block(kit, Vector3.one * 2.2, CFrame.new(spot) * CFrame.Angles(0, spot.Y * 0.2, 0), YELLOW)
	end
end

local function buildLavaTube(kit: Kit)
	HavenShell.buildRoom(kit.Parent, kit.Cubby, {
		WallColor = BASALT,
		WallMaterial = Enum.Material.Basalt,
		FloorColor = BASALT_DARK,
		FloorMaterial = Enum.Material.Basalt,
		SecretColor = BASALT_DARK,
	})
	-- Ribs shrink toward the back, like rock that cooled one wave at a time.
	for rib = 0, 4 do
		local z = 2.4 + rib * 3.6
		local reach = 9.6 - rib * 0.35
		for step = 0, 8 do
			local angle = step / 8 * math.pi
			if step == 0 or step == 8 then
				continue
			end
			block(
				kit,
				Vector3.new(4.1, 1.5, 1.4),
				CFrame.new(math.cos(angle) * reach, math.sin(angle) * 10.4, z)
					* CFrame.Angles(0, 0, angle + math.pi / 2),
				if rib % 2 == 0 then BASALT_LIGHT else BASALT,
				Enum.Material.Basalt
			)
		end
	end
	-- The last trickle of lava, down one wall and along the floor.
	local side = getFarSide(kit)
	for index = 0, 5 do
		local seam = block(
			kit,
			Vector3.new(0.9 + index % 2 * 0.5, 0.2, 3.4),
			CFrame.new(side * (7.6 + index % 2 * 0.5), 0.1, 2 + index * 2.8)
				* CFrame.Angles(0, index % 2 * 0.4 - 0.2, 0),
			MAGMA,
			Enum.Material.Neon
		)
		if index % 2 == 1 then
			addLight(seam, MAGMA, 15)
		end
	end
	for index = 0, 8 do
		local x = (index % 3 - 1) * 5 + index // 3
		local length = kit.Random:NextNumber(1.6, 3.4)
		block(
			kit,
			Vector3.new(0.8, length, 0.8),
			CFrame.new(x, 11.8 - length / 2, 4 + index // 3 * 5) * CFrame.Angles(0, index, 0),
			BASALT_DARK,
			Enum.Material.Basalt
		)
	end
	-- Slabs stacked over the mouth.
	for _, across in { -1, 1 } do
		for row = 0, 2 do
			rock(
				kit,
				Vector3.new(across * (8.6 - row * 1.2), 2 + row * 4, -0.2),
				Vector3.new(6.4 - row * 0.6, 4.6, 3.4)
			)
		end
	end
	for index = -2, 2 do
		rock(kit, Vector3.new(index * 4.6, 13.8 - math.abs(index) * 0.7, 1), Vector3.new(5.6, 5, 5))
	end
	for index = 0, 5 do
		rock(kit, Vector3.new(index % 3 * 7 - 7, 13.4, 7 + index // 3 * 7), Vector3.new(8, 4.6, 8))
	end
	addSign(kit, "THE FUDGE TUBE", 10.4, -2.4, BASALT_DARK)
end

-- The face over the temple door, scowling at whoever drives by.
local function addGrumpyFace(kit: Kit)
	local face = CFrame.new(0, 14.6, -0.6)
	block(kit, Vector3.new(13, 8, 3), face, TEMPLE, Enum.Material.Limestone)
	for _, side in { -1, 1 } do
		block(
			kit,
			Vector3.new(4.8, 1.5, 1.6),
			face * CFrame.new(side * 3, 2.3, -1.7) * CFrame.Angles(0, 0, math.rad(side * 16)),
			TEMPLE_DARK,
			Enum.Material.Limestone
		)
		block(kit, Vector3.new(3.4, 2, 0.4), face * CFrame.new(side * 3, 0.7, -1.4), BASALT_DARK)
		local eye = block(
			kit,
			Vector3.new(1.5, 1.3, 0.4),
			face * CFrame.new(side * 2.8, 0.7, -1.6),
			MAGMA_HOT
		)
		addLight(eye, MAGMA, 12)
		-- Ear plugs, as the old statues have.
		block(
			kit,
			Vector3.new(1.8, 4.4, 2.2),
			face * CFrame.new(side * 7.2, -0.4, 0),
			TEMPLE_DARK,
			Enum.Material.Limestone
		)
	end
	block(
		kit,
		Vector3.new(1.8, 3.2, 1.8),
		face * CFrame.new(0, -0.6, -1.8),
		TEMPLE_DARK,
		Enum.Material.Limestone
	)
	-- The doorway below is his mouth, so his teeth hang over it.
	for tooth = -2, 2 do
		block(
			kit,
			Vector3.new(1.1, 1.7, 0.7),
			CFrame.new(tooth * 1.25, 10, -1.6),
			BONE,
			Enum.Material.Limestone
		)
	end
end

local function buildTemple(kit: Kit)
	HavenShell.buildRoom(kit.Parent, kit.Cubby, {
		WallColor = TEMPLE,
		WallMaterial = Enum.Material.Limestone,
		FloorColor = TEMPLE_DARK,
		FloorMaterial = Enum.Material.Pavement,
		SecretColor = TEMPLE_DARK,
		ExitColor = RED,
	})
	for tier = 0, 2 do
		block(
			kit,
			Vector3.new(HALF * 2 + 1.6 - tier * 5, 2.6, DEPTH + 8 - tier * 5),
			CFrame.new(0, 14 + tier * 2.6, DEPTH / 2 + 5),
			if tier % 2 == 0 then TEMPLE_DARK else TEMPLE,
			Enum.Material.Limestone
		)
	end
	addGrumpyFace(kit)
	for _, side in { -1, 1 } do
		for row = 0, 3 do
			block(
				kit,
				Vector3.new(4.4 - row % 2 * 0.6, 2.9, 1.8),
				CFrame.new(side * 8.6, 1.4 + row * 2.9, -0.6),
				if row % 2 == 0 then TEMPLE_DARK else TEMPLE,
				Enum.Material.Limestone
			)
		end
		block(
			kit,
			Vector3.new(4.8, 0.7, 2.2),
			CFrame.new(side * 8.6, 11.9, -0.6),
			MOSS,
			Enum.Material.Grass
		)
		addTorch(kit, side * 4.9, -1.6, 5)
		-- Glowing carvings inside.
		for mark = 0, 2 do
			block(
				kit,
				Vector3.new(0.3, 2.4, 1.6),
				CFrame.new(side * 9.9, 6, 4.5 + mark * 4.6)
					* CFrame.Angles(math.rad(45 * mark), 0, 0),
				MAGMA,
				Enum.Material.Neon
			)
		end
	end
	-- An altar of gifts. He prefers sprinkles.
	local side = getFarSide(kit)
	block(
		kit,
		Vector3.new(6, 2.4, 3),
		CFrame.new(side * 5, 1.2, 14),
		TEMPLE_DARK,
		Enum.Material.Limestone
	)
	block(
		kit,
		Vector3.new(6.8, 0.6, 3.8),
		CFrame.new(side * 5, 2.6, 14),
		TEMPLE,
		Enum.Material.Limestone
	)
	Shapes.cone(
		"Decor",
		1.3,
		2,
		kit.Front * CFrame.new(side * 5, 3.9, 14) * CFrame.Angles(math.pi, 0, 0),
		Color3.fromRGB(206, 158, 98)
	).Parent =
		kit.Parent
	block(
		kit,
		Vector3.one * 1.4,
		CFrame.new(side * 5, 5.2, 14) * CFrame.Angles(0.4, 0.7, 0.2),
		BONE
	)
	addLight(block(kit, Vector3.new(8, 0.3, 0.3), CFrame.new(0, 11.4, 9), MAGMA_HOT), MAGMA_HOT, 20)
end

local function buildBones(kit: Kit)
	addRidge(kit)
	addRockBarrier(kit)
	-- Ribs of something enormous, meeting overhead.
	for rib = 0, 4 do
		local z = 3.4 + rib * 3.4
		local width = 10.2 - math.abs(rib - 1.5) * 0.5
		local height = 14 - math.abs(rib - 1) * 1.1
		for _, side in { -1, 1 } do
			for step = 0, 5 do
				local low = step / 6 * math.pi / 2
				local high = (step + 1) / 6 * math.pi / 2
				local from = Vector3.new(side * math.cos(low) * width, math.sin(low) * height, z)
				local to = Vector3.new(side * math.cos(high) * width, math.sin(high) * height, z)
				local thick = 1.5 - step * 0.1
				block(
					kit,
					Vector3.new(thick, thick, (to - from).Magnitude + 0.5),
					CFrame.lookAt((from + to) / 2, to),
					if step % 2 == 0 then BONE else BONE_DARK,
					Enum.Material.Limestone
				)
			end
		end
	end
	for link = 0, 8 do
		block(
			kit,
			Vector3.new(1.9, 1.7, 1.6),
			CFrame.new(0, 13.4 + math.sin(link / 8 * math.pi) * 1.1, 1.6 + link * 2)
				* CFrame.Angles(0, 0, math.rad(45)),
			BONE,
			Enum.Material.Limestone
		)
	end
	-- The skull rests over the way in, jaw open.
	local skull = CFrame.new(0, 15.6, -1.4)
	block(kit, Vector3.new(7, 4, 6), skull, BONE, Enum.Material.Limestone)
	block(
		kit,
		Vector3.new(5, 2.4, 4),
		skull * CFrame.new(0, -0.7, -4.6),
		BONE,
		Enum.Material.Limestone
	)
	for _, side in { -1, 1 } do
		block(kit, Vector3.new(0.5, 1.7, 1.9), skull * CFrame.new(side * 3.4, 0.6, -1), BASALT_DARK)
		local eye =
			block(kit, Vector3.new(0.5, 0.8, 0.8), skull * CFrame.new(side * 3.5, 0.6, -1), MAGMA)
		addLight(eye, MAGMA, 10)
		block(kit, Vector3.new(0.7, 0.5, 0.3), skull * CFrame.new(side * 1.2, 0, -6.6), BASALT_DARK)
		wedge(
			kit,
			Vector3.new(1.2, 3.6, 2),
			skull
				* CFrame.new(side * 2.8, 3.4, 1.6)
				* CFrame.Angles(math.rad(-20), 0, math.rad(side * -16)),
			BONE_DARK,
			Enum.Material.Limestone
		)
		for tooth = 0, 2 do
			wedge(
				kit,
				Vector3.new(0.7, 1.3, 0.7),
				skull
					* CFrame.new(side * 2.1, -2.4, -3.4 - tooth * 1.2)
					* CFrame.Angles(math.pi, 0, 0),
				BONE
			)
		end
	end
	-- Somebody was digging it up: a trowel, string, and marker flags.
	local side = getFarSide(kit)
	for index = 0, 3 do
		local x = side * (4.4 + index % 2 * 4.4)
		local z = 8 + index // 2 * 5.6
		column(kit, 0.2, 2.4, CFrame.new(x, 1.2, z), TIMBER, Enum.Material.Wood)
		block(kit, Vector3.new(1, 0.6, 0.1), CFrame.new(x + 0.5, 2.1, z), ORANGE)
	end
	block(
		kit,
		Vector3.new(4.4, 0.2, 5.6),
		CFrame.new(side * 6.6, 0.05, 10.8),
		ASH,
		Enum.Material.Ground
	)
	block(
		kit,
		Vector3.new(0.9, 0.6, 3),
		CFrame.new(side * 6.6, 0.3, 10.8) * CFrame.Angles(0, 0.6, 0),
		BONE,
		Enum.Material.Limestone
	)
	addSign(kit, "BONE-ANA SPLIT", 9.2, 0.2, TIMBER_DARK)
end

local function buildHotSpring(kit: Kit)
	addRockBarrier(kit)
	-- A bamboo screen on three sides.
	for _, side in { -1, 1 } do
		for index = 0, 8 do
			column(
				kit,
				1.3,
				9.4 + index % 3 * 0.6,
				CFrame.new(side * (HALF - 0.2), 4.4, 2.6 + index * 1.9),
				BAMBOO,
				Enum.Material.Wood
			)
		end
		block(
			kit,
			Vector3.new(0.5, 0.6, DEPTH),
			CFrame.new(side * (HALF - 1), 6.6, DEPTH / 2),
			TIMBER_DARK
		)
	end
	for x = -HALF, HALF, 1.8 do
		local fromExit = math.abs(x - HillLayout.getBackExitX(kit.Cubby))
		if not kit.Cubby.HasBackExit or fromExit > 3.2 then
			column(kit, 1.3, 9.6, CFrame.new(x, 4.4, DEPTH), BAMBOO, Enum.Material.Wood)
		end
	end
	local side = getFarSide(kit)
	local function addPool(x: number, z: number, size: Vector2)
		block(
			kit,
			Vector3.new(size.X + 1.8, 0.5, size.Y + 1.8),
			CFrame.new(x, 0.1, z),
			BASALT_LIGHT,
			Enum.Material.Slate
		)
		local water = block(kit, Vector3.new(size.X, 0.3, size.Y), CFrame.new(x, 0.3, z), POOL)
		water.Material = Enum.Material.Glass
		water.Transparency = 0.12
		for index = 0, 9 do
			local angle = index / 10 * math.pi * 2
			rock(
				kit,
				Vector3.new(
					x + math.cos(angle) * (size.X / 2 + 0.6),
					0.4,
					z + math.sin(angle) * (size.Y / 2 + 0.6)
				),
				Vector3.new(1.7, 1.2, 1.5)
			)
		end
		addSteam(kit, Vector3.new(x, 0.8, z), Color3.fromRGB(236, 240, 240), 4)
	end
	addPool(side * 5, 11.6, Vector2.new(7.4, 8))
	addPool(-side * 6.4, 6.4, Vector2.new(4.4, 4.4))
	-- A rubber duck, unbothered by all of it.
	local duck = CFrame.new(side * 4, 1, 11) * CFrame.Angles(0, 0.7, 0)
	block(kit, Vector3.new(1.3, 0.9, 1.8), duck, YELLOW)
	block(kit, Vector3.new(1, 1, 1), duck * CFrame.new(0, 0.9, -0.5), YELLOW)
	block(kit, Vector3.new(0.6, 0.25, 0.6), duck * CFrame.new(0, 0.8, -1.2), ORANGE)
	for _, across in { -1, 1 } do
		column(kit, 1.1, 11.4, CFrame.new(across * 4.6, 5.7, 0.8), TIMBER, Enum.Material.Wood)
		addLamp(kit, Vector3.new(across * 7.6, 6.6, 1.2), MAGMA_HOT)
	end
	-- A gate with a swept roof.
	block(kit, Vector3.new(14, 1, 1.6), CFrame.new(0, 11.6, 0.8), RED)
	for _, across in { -1, 1 } do
		block(
			kit,
			Vector3.new(5, 0.9, 2.2),
			CFrame.new(across * 5.6, 12.9, 0.8) * CFrame.Angles(0, 0, math.rad(across * 9)),
			BASALT_DARK
		)
	end
	block(kit, Vector3.new(6.6, 0.9, 2.2), CFrame.new(0, 12.6, 0.8), BASALT_DARK)
	addSign(kit, "HOT COCOA SPA", 9.4, 0.2, TIMBER_DARK)
	for index = 0, 2 do
		block(
			kit,
			Vector3.new(1.8, 0.4, 1.2),
			CFrame.new(-side * 1.2, 0.3 + index * 0.42, 15.6) * CFrame.Angles(0, index * 0.15, 0),
			if index % 2 == 0 then BONE else ORANGE,
			Enum.Material.Fabric
		)
	end
end

local function buildForge(kit: Kit)
	HavenShell.buildRoom(kit.Parent, kit.Cubby, {
		WallColor = Color3.fromRGB(98, 66, 56),
		WallMaterial = Enum.Material.Brick,
		FloorColor = BASALT,
		FloorMaterial = Enum.Material.Cobblestone,
		GlassColor = Color3.fromRGB(255, 176, 96),
		SecretColor = Color3.fromRGB(84, 56, 48),
		ExitColor = TIMBER_DARK,
	})
	for _, side in { -1, 1 } do
		block(
			kit,
			Vector3.new(14, 0.8, DEPTH + 11),
			CFrame.new(side * 6, 15.6, DEPTH / 2 + 3) * CFrame.Angles(0, 0, math.rad(side * -28)),
			BASALT_DARK,
			Enum.Material.Slate
		)
		block(
			kit,
			Vector3.new(1.2, 12, 1.2),
			CFrame.new(side * HALF, 6, -0.4),
			TIMBER_DARK,
			Enum.Material.Wood
		)
		block(
			kit,
			Vector3.new(1, 12, 1),
			CFrame.new(side * 3.6, 6, -0.4),
			TIMBER_DARK,
			Enum.Material.Wood
		)
	end
	block(
		kit,
		Vector3.new(HALF * 2 + 2, 1.2, 1.2),
		CFrame.new(0, 12, -0.4),
		TIMBER_DARK,
		Enum.Material.Wood
	)
	block(
		kit,
		Vector3.new(HALF * 2, 6, 1),
		CFrame.new(0, 14.6, 0.6),
		Color3.fromRGB(98, 66, 56),
		Enum.Material.Brick
	)

	local side = getFarSide(kit)
	local chimney = CFrame.new(side * 7, 0, 10)
	block(
		kit,
		Vector3.new(4.6, 25, 4.6),
		chimney * CFrame.new(0, 12.5, 4),
		BASALT,
		Enum.Material.Cobblestone
	)
	block(kit, Vector3.new(5.6, 1.2, 5.6), chimney * CFrame.new(0, 25.4, 4), BASALT_DARK)
	addLight(block(kit, Vector3.new(3, 0.6, 3), chimney * CFrame.new(0, 26, 4), MAGMA), MAGMA, 20)
	addSteam(kit, Vector3.new(side * 7, 27, 14), Color3.fromRGB(92, 84, 84), 7)
	-- The furnace mouth and the channel it pours into.
	block(
		kit,
		Vector3.new(5.6, 6.4, 1.4),
		chimney * CFrame.new(0, 3.2, 1.6),
		BASALT_LIGHT,
		Enum.Material.Cobblestone
	)
	local mouth = block(kit, Vector3.new(3, 3, 0.4), chimney * CFrame.new(0, 2.6, 0.8), MAGMA_HOT)
	addLight(mouth, MAGMA, 26)
	block(kit, Vector3.new(2.2, 0.5, 6), chimney * CFrame.new(0, 0.2, -2.2), BASALT_DARK)
	block(
		kit,
		Vector3.new(1.4, 0.6, 5.8),
		chimney * CFrame.new(0, 0.22, -2.2),
		MAGMA,
		Enum.Material.Neon
	)

	-- The anvil, and a cone mold glowing on it.
	local anvil = CFrame.new(side * 1.6, 0, 11)
	block(kit, Vector3.new(2, 1.6, 1.6), anvil * CFrame.new(0, 0.8, 0), TIMBER, Enum.Material.Wood)
	block(
		kit,
		Vector3.new(1.3, 0.9, 1),
		anvil * CFrame.new(0, 2, 0),
		STEEL_DARK,
		Enum.Material.Metal
	)
	block(
		kit,
		Vector3.new(3.2, 0.9, 1.5),
		anvil * CFrame.new(0, 2.8, 0),
		STEEL_DARK,
		Enum.Material.Metal
	)
	block(
		kit,
		Vector3.new(1.4, 0.3, 0.4),
		anvil * CFrame.new(0, 3.4, 0),
		MAGMA_HOT,
		Enum.Material.Neon
	)
	block(
		kit,
		Vector3.new(6, 0.4, 0.4),
		CFrame.new(-side * 5, 8, 16.6),
		TIMBER_DARK,
		Enum.Material.Wood
	)
	for index = 0, 3 do
		local x = -side * 5 + index * 1.5 - 2.25
		block(kit, Vector3.new(0.3, 2.6, 0.3), CFrame.new(x, 6.6, 16.4), TIMBER, Enum.Material.Wood)
		block(kit, Vector3.new(1, 0.8, 0.8), CFrame.new(x, 5.2, 16.4), STEEL, Enum.Material.Metal)
	end
	addSign(kit, "THE CONE FORGE", 14.2, -0.2, RED)
end

local function addCrystal(kit: Kit, position: Vector3, lean: CFrame, height: number)
	local color = if kit.Random:NextNumber() < 0.5 then CRYSTAL else CRYSTAL_LIGHT
	local base = CFrame.new(position) * lean
	local width = height * 0.26
	local shaft =
		block(kit, Vector3.new(width, height, width), base * CFrame.new(0, height / 2, 0), color)
	shaft.Material = Enum.Material.Glass
	shaft.Transparency = 0.08
	-- Four wedges make the point.
	for turn = 0, 3 do
		wedge(
			kit,
			Vector3.new(width, width * 1.1, width / 2),
			base
				* CFrame.new(0, height + width * 0.55, 0)
				* CFrame.Angles(0, turn * math.pi / 2, 0)
				* CFrame.new(0, 0, -width / 4),
			color
		)
	end
end

local function buildGeode(kit: Kit)
	HavenShell.buildRoom(kit.Parent, kit.Cubby, {
		WallColor = Color3.fromRGB(74, 58, 92),
		WallMaterial = Enum.Material.Slate,
		FloorColor = Color3.fromRGB(84, 72, 98),
		FloorMaterial = Enum.Material.Slate,
		SecretColor = CRYSTAL,
	})
	-- The broken shell, as a ring of rock around a glittering lining.
	for step = 0, 12 do
		local angle = -0.12 + step / 12 * (math.pi + 0.24)
		local out = Vector3.new(math.cos(angle), math.sin(angle), 0)
		rock(kit, out * 11.6 + Vector3.new(0, 1, 0), Vector3.new(5, 5, 5))
		if step > 0 and step < 12 then
			addCrystal(
				kit,
				out * 10.4 + Vector3.new(0, 1, -0.8),
				CFrame.Angles(math.rad(-24), 0, 0) * CFrame.Angles(0, 0, angle + math.pi / 2),
				kit.Random:NextNumber(2, 3.4)
			)
		end
	end
	for index = 0, 5 do
		rock(
			kit,
			Vector3.new(index % 3 * 7 - 7, 13.4, 6 + index // 3 * 8),
			Vector3.new(8.4, 4.4, 9)
		)
	end
	local side = getFarSide(kit)
	for index, spot in
		{
			Vector3.new(side * 8, 0, 14.6),
			Vector3.new(side * 5.4, 0, 16),
			Vector3.new(side * 9, 0, 9),
			Vector3.new(-side * 9, 0, 6),
			Vector3.new(-side * 1, 0, 16.2),
		}
	do
		for shard = 0, 2 do
			addCrystal(
				kit,
				spot + Vector3.new(shard * 0.8 - 0.8, -0.3, shard % 2 * 0.7),
				CFrame.Angles((shard - 1) * 0.3, index, (1 - shard) * 0.35),
				5.4 - shard * 1.3 - index * 0.3
			)
		end
	end
	for _, x in { -6, 6 } do
		local glow = block(kit, Vector3.new(1.4, 0.4, 1.4), CFrame.new(x, 0.1, 11.6), CRYSTAL_LIGHT)
		addLight(glow, CRYSTAL_LIGHT, 22)
	end
	addSign(kit, "ROCK CANDY GEODE", 9.6, -4.2, Color3.fromRGB(74, 50, 106))
end

local function buildBunker(kit: Kit)
	HavenShell.buildRoom(kit.Parent, kit.Cubby, {
		WallColor = CONCRETE,
		WallMaterial = Enum.Material.Concrete,
		FloorColor = STEEL_DARK,
		FloorMaterial = Enum.Material.DiamondPlate,
		GlassColor = Color3.fromRGB(150, 178, 188),
		SecretColor = CONCRETE,
	})
	-- Slanted concrete on the face, striped so nobody can miss it.
	for _, side in { -1, 1 } do
		for stripe = 0, 3 do
			block(
				kit,
				Vector3.new(HavenShell.PanelWidth / 4 - 0.05, 2.2, 0.5),
				CFrame.new(side * (PANEL_X - 3 + stripe * 2), 1.2, -0.2),
				if stripe % 2 == 0 then YELLOW else BASALT_DARK
			)
		end
		wedge(
			kit,
			Vector3.new(2.4, 13, 5),
			CFrame.new(side * (HALF + 0.6), 5.4, -1.4),
			CONCRETE,
			Enum.Material.Concrete
		)
		-- The blast door, slid open.
		block(
			kit,
			Vector3.new(3, 9, 0.8),
			CFrame.new(side * 4.8, 4.6, -0.7),
			STEEL,
			Enum.Material.DiamondPlate
		)
		block(kit, Vector3.new(3.1, 0.7, 0.9), CFrame.new(side * 4.8, 4.6, -0.72), YELLOW)
	end
	block(
		kit,
		Vector3.new(HALF * 2 + 4, 1.6, DEPTH + 5),
		CFrame.new(0, 13.4, DEPTH / 2 - 1),
		CONCRETE,
		Enum.Material.Concrete
	)
	block(
		kit,
		Vector3.new(HALF * 2 - 2, 1.4, DEPTH - 2),
		CFrame.new(0, 14.8, DEPTH / 2),
		BASALT_LIGHT,
		Enum.Material.Concrete
	)

	local side = getFarSide(kit)
	-- A radar dish on the roof and a red light by the door.
	column(kit, 0.9, 5, CFrame.new(side * 6, 18, 9), STEEL_DARK, Enum.Material.Metal)
	column(
		kit,
		7.6,
		0.6,
		CFrame.new(side * 6, 21, 9) * CFrame.Angles(math.rad(52), 0, 0),
		STEEL,
		Enum.Material.Metal
	)
	column(kit, 0.3, 3.4, CFrame.new(side * 6, 22, 7.7) * CFrame.Angles(math.rad(52), 0, 0), RED)
	local beacon = block(kit, Vector3.new(1.3, 1.3, 1.3), CFrame.new(-side * 6, 16.2, 0.6), RED)
	addLight(beacon, Color3.fromRGB(255, 70, 50), 24)

	-- Bunks, and more canned beans than anyone needs.
	for level = 0, 1 do
		block(
			kit,
			Vector3.new(4, 0.5, 8),
			CFrame.new(side * 8, 1.8 + level * 3.8, 10.6),
			STEEL_DARK
		)
		block(
			kit,
			Vector3.new(3.6, 0.6, 7.4),
			CFrame.new(side * 8, 2.3 + level * 3.8, 10.6),
			if level == 0 then MOSS else ORANGE,
			Enum.Material.Fabric
		)
		block(
			kit,
			Vector3.new(3, 0.7, 1.5),
			CFrame.new(side * 8, 2.8 + level * 3.8, 13.2),
			BONE,
			Enum.Material.Fabric
		)
	end
	for _, z in { 6.8, 14.4 } do
		block(kit, Vector3.new(0.4, 7, 0.4), CFrame.new(side * 6.2, 3.5, z), STEEL_DARK)
	end
	for shelf = 0, 2 do
		block(
			kit,
			Vector3.new(7, 0.3, 1.6),
			CFrame.new(side * 1, 2.4 + shelf * 2.4, 16.2),
			STEEL_DARK
		)
		for can = 0, 5 do
			column(
				kit,
				0.8,
				1.1,
				CFrame.new(side * 1 + can * 1.1 - 2.75, 3.1 + shelf * 2.4, 16.2),
				if (can + shelf) % 3 == 0 then YELLOW else RED,
				Enum.Material.Metal
			)
		end
	end
	addLamp(kit, Vector3.new(0, 10.6, 9), Color3.fromRGB(255, 232, 186))
	addSign(kit, "LAST GUMBALL BUNKER", 10.8, -1, BASALT_DARK)
end

type Haven = { Build: (kit: Kit) -> (), IsRoom: boolean }

-- Bottom of the hill first. Rooms three and six have the secrets.
const HAVENS: { Haven } = {
	{ Build = buildBaseCamp, IsRoom = false },
	{ Build = buildLavaTube, IsRoom = true },
	{ Build = buildTemple, IsRoom = true },
	{ Build = buildBones, IsRoom = false },
	{ Build = buildHotSpring, IsRoom = false },
	{ Build = buildForge, IsRoom = true },
	{ Build = buildGeode, IsRoom = true },
	{ Build = buildBunker, IsRoom = true },
}

const PILLARS = 6
const PILLAR_WIDTH = 2.6
const ISLAND_HEIGHT = 13

local Module = {}

--[[
	Builds a hiding place that belongs on a volcano, a different one for each stop
	up the hill.
]]
function Module.build(parent: Instance, cubby: HillLayout.Cubby)
	local haven = HAVENS[(cubby.Index - 1) % #HAVENS + 1]
	if not haven.IsRoom then
		HavenShell.buildClearing(parent, cubby, {
			WallColor = BASALT,
			WallMaterial = Enum.Material.Basalt,
			FloorColor = ASH,
			FloorMaterial = Enum.Material.Ground,
			SecretColor = BASALT_DARK,
		})
	end
	haven.Build({
		Parent = parent,
		Front = HillLayout.getShopFront(cubby),
		Cubby = cubby,
		Random = Random.new(cubby.Index + 40),
	})
end

--[[
	Builds the haven in the middle of the road: old pillars that carry a bowl of
	fire. Runners slip in between them from any side. The caller keeps trucks out.
]]
function Module.buildIsland(parent: Instance, island: HillLayout.Island)
	local middle = CFrame.new(HillLayout.toWorld(0, 0, island.Distance))
	local ring = island.Reach - PILLAR_WIDTH / 2
	local function add(size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
		local part = Shapes.block("Idol", size, cframe, color, {
			Material = material or Enum.Material.Limestone,
		})
		part.Parent = parent
		return part
	end

	for turn = 0, 1 do
		add(
			Vector3.new(island.Reach * 1.8, 0.5, island.Reach * 1.8),
			HillLayout.HillCFrame
				* CFrame.new(0, 0.02 + turn * 0.03, -island.Distance)
				* CFrame.Angles(0, turn * math.pi / 4, 0),
			TEMPLE_DARK,
			Enum.Material.Pavement
		)
	end
	for index = 1, PILLARS do
		local turn = CFrame.Angles(0, (index - 1) / PILLARS * math.pi * 2, 0)
		-- They stand upright on a slope, so they reach well into it.
		local pillar = add(
			Vector3.new(PILLAR_WIDTH, ISLAND_HEIGHT + 4, PILLAR_WIDTH),
			middle * turn * CFrame.new(ring, ISLAND_HEIGHT / 2 - 2, 0),
			if index % 2 == 0 then TEMPLE else TEMPLE_DARK
		)
		pillar.CanCollide = true
		pillar.CanQuery = true
		-- Two eyes and a mouth, cut into the outside of each.
		local face = middle * turn * CFrame.new(ring + PILLAR_WIDTH / 2, 7.4, 0)
		for _, side in { -1, 1 } do
			add(
				Vector3.new(0.3, 0.5, 0.7),
				face * CFrame.new(0, 0.9, side * 0.6) * CFrame.Angles(side * 0.3, 0, 0),
				MAGMA_HOT,
				Enum.Material.Neon
			)
		end
		add(Vector3.new(0.9, 1.4, 0.6), face * CFrame.new(0.1, 0, 0), TEMPLE_DARK)
		add(Vector3.new(0.3, 0.5, 1.5), face * CFrame.new(0, -1.4, 0), BASALT_DARK)
		add(Vector3.new(1.4, 0.5, 2.9), face * CFrame.new(-0.4, 1.8, 0), TEMPLE_DARK)
		add(
			Vector3.new(3.4, 1, 3.4),
			middle * turn * CFrame.new(ring, ISLAND_HEIGHT, 0),
			TEMPLE_DARK
		)
	end
	for tier = 0, 2 do
		for turn = 0, 1 do
			add(
				Vector3.new(16.4 - tier * 3.6, 1.5, 16.4 - tier * 3.6),
				middle
					* CFrame.new(0, ISLAND_HEIGHT + 1.2 + tier * 1.4 + turn * 0.04, 0)
					* CFrame.Angles(0, turn * math.pi / 4, 0),
				if tier % 2 == 0 then TEMPLE else TEMPLE_DARK
			)
		end
	end
	local coals = add(
		Vector3.new(6, 1.6, 6),
		middle * CFrame.new(0, ISLAND_HEIGHT + 5.4, 0),
		LAVA_ROCK,
		Enum.Material.CrackedLava
	)
	local light = Instance.new("PointLight")
	light.Color = MAGMA
	light.Range = 34
	light.Brightness = 0.8
	light.Parent = coals
	local fire = Instance.new("Fire")
	fire.Size = 12
	fire.Heat = 12
	fire.Parent = coals
	-- A glow on the floor shows from far down the road that somebody fits inside.
	local hearth = Shapes.column(
		"Idol",
		4,
		0.3,
		HillLayout.HillCFrame * CFrame.new(0, 0.25, -island.Distance),
		MAGMA_HOT,
		{ Material = Enum.Material.Neon }
	)
	hearth.Parent = parent
end

return Module
