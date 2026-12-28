--!strict

const ActorClientService = require("../SystemPackage/ActorClientService")
const GroundCover = require("./GroundCover")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const Landforms = require("./Landforms")
const SceneryClientService = require("../SystemPackage/SceneryClientService")
const SeaScenery = require("./SeaScenery")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const isOverHut = require("./isOverHut")

type Group = SceneryClientService.Group

const WHITEWASH = Color3.fromRGB(236, 232, 224)
const WALLS = {
	WHITEWASH,
	Color3.fromRGB(226, 220, 212),
	WHITEWASH,
	Color3.fromRGB(228, 208, 180),
	WHITEWASH,
	Color3.fromRGB(204, 126, 88),
	Color3.fromRGB(240, 236, 230),
	Color3.fromRGB(216, 170, 154),
}
const BLUE = Color3.fromRGB(38, 92, 164)
const TRIM = Color3.fromRGB(206, 196, 180)
const TIMBER = Color3.fromRGB(96, 70, 54)
const THATCH = Color3.fromRGB(112, 84, 62)
const CANVAS = Color3.fromRGB(236, 228, 208)
const GLOW = Color3.fromRGB(255, 192, 106)
const LAMP = Color3.fromRGB(255, 176, 92)
const POOL = Color3.fromRGB(58, 206, 206)
const CYPRESS = Color3.fromRGB(48, 84, 60)
const MOONLIGHT = Color3.fromRGB(190, 212, 246)
const STARLIGHT = Color3.fromRGB(232, 240, 255)
const SEA: SeaScenery.SeaLook = {
	Deep = Color3.fromRGB(24, 50, 96),
	Shallow = Color3.fromRGB(44, 88, 132),
	Foam = Color3.fromRGB(170, 196, 224),
}
-- Bare islands in the dark, low enough to leave the sky to the stars.
const ISLANDS: Landforms.Look = {
	Drop = 3,
	RidgeFrom = 90,
	RidgeHeight = 110,
	SnowLine = math.huge,
	RockLine = 60,
	Low = {
		Color3.fromRGB(128, 116, 106),
		Color3.fromRGB(112, 108, 102),
		Color3.fromRGB(140, 122, 108),
	},
	LowMaterial = Enum.Material.Slate,
	Rock = {
		Color3.fromRGB(98, 94, 104),
		Color3.fromRGB(112, 104, 106),
	},
	Seed = 31,
	SeaZ = 130,
}
const CRICKETS = "rbxassetid://9112764558"
const HOUSE_SPACING = 21
const HOUSE_CLEARANCE = 11
const HOUSES_PER_FRAME = 14
-- Past this far from the middle, houses are only seen from a distance.
const DETAIL_REACH = 120
const FOOTING = 9
-- How many of the near houses have a lamp by the door.
const LIT_SHARE = 0.45
const SAIL_SPEED = 0.35
const STREAK_SECONDS = 1.1
-- The sky's own stars are single pixels, so brighter ones hang in front of them.
const STAR_REACH = 1900
const STAR_RATE = 32
const STAR_SECONDS = 16

local Module = {}

local random = Random.new(88)

local function add(group: Group, part: BasePart): BasePart
	part.CastShadow = false
	part.Parent = group.Folder
	return part
end

local function pick(colors: { Color3 }): Color3
	return colors[random:NextInteger(1, #colors)]
end

local function addDome(group: Group, top: CFrame, width: number)
	add(
		group,
		Shapes.column("Drum", width, width * 0.2, top * CFrame.new(0, width * 0.1, 0), WHITEWASH)
	)
	add(
		group,
		Shapes.puff(
			"Dome",
			Vector3.new(width, width * 0.92, width) * 0.95,
			top * CFrame.new(0, width * 0.2, 0),
			BLUE
		)
	)
	add(
		group,
		Shapes.column(
			"Finial",
			width * 0.1,
			width * 0.2,
			top * CFrame.new(0, width * 0.72, 0),
			WHITEWASH
		)
	)
end

-- Lit windows on the side that looks down the hill, where players see it from.
local function addWindows(
	group: Group,
	front: CFrame,
	width: number,
	height: number,
	isNear: boolean
)
	local bays = if isNear then math.max(math.floor(width / 4.4), 2) else 1
	for floor = 0, math.floor(height / 7) - 1 do
		for bay = 1, bays do
			if random:NextNumber() < 0.22 then
				continue
			end
			local x = -width / 2 + width * (bay - 0.5) / bays
			local pane = front * CFrame.new(x, 4 + floor * 6.4, -0.1)
			add(
				group,
				Shapes.block("Window", Vector3.new(1.7, 2.5, 0.3), pane, GLOW, {
					Material = Enum.Material.Neon,
				})
			)
			if isNear then
				add(
					group,
					Shapes.block(
						"Window",
						Vector3.new(2.6, 0.45, 0.9),
						pane * CFrame.new(0, -1.4, -0.1),
						BLUE
					)
				)
			end
		end
	end
end

-- One plastered cube, or two with the smaller one stepping up behind.
local function addHouse(group: Group, spot: Vector3)
	local isNear = math.abs(spot.X) < DETAIL_REACH
	local width = random:NextNumber(12, 17)
	local depth = random:NextNumber(11, 14)
	local height = random:NextNumber(7.5, 15)
	local wall = pick(WALLS)
	local base = CFrame.lookAlong(spot, Vector3.zAxis)
		* CFrame.Angles(0, random:NextNumber(-0.12, 0.12), 0)
	add(
		group,
		Shapes.block(
			"House",
			Vector3.new(width, height + FOOTING, depth),
			base * CFrame.new(0, (height - FOOTING) / 2, 0),
			wall,
			{ Material = Enum.Material.Plaster }
		)
	)
	local top = base * CFrame.new(0, height, 0)
	add(group, Shapes.block("Ledge", Vector3.new(width + 0.6, 0.6, depth + 0.6), top, TRIM))
	local front = base * CFrame.new(0, -depth / 2 * math.sin(HillLayout.SlopeAngle), -depth / 2)
	addWindows(group, front, width, height, isNear)
	-- And on the side the driver sees from the top.
	local back = base
		* CFrame.Angles(0, math.pi, 0)
		* CFrame.new(0, depth / 2 * math.sin(HillLayout.SlopeAngle), -depth / 2)
	addWindows(group, back, width, height, false)
	if isNear then
		add(
			group,
			Shapes.block("Door", Vector3.new(2.6, 5.4, 0.4), front * CFrame.new(0, 2.4, -0.1), BLUE)
		)
		if random:NextNumber() < LIT_SHARE then
			local lamp = add(
				group,
				Shapes.block("Lamp", Vector3.one, front * CFrame.new(3, 6, -1), GLOW, {
					Material = Enum.Material.Neon,
				})
			)
			local light = Instance.new("PointLight")
			light.Color = LAMP
			light.Range = 34
			light.Brightness = 0.6
			light.Parent = lamp
		end
	end

	local roll = random:NextNumber()
	if roll < 0.2 then
		addDome(group, top, math.min(width, depth) * 0.8)
	elseif roll < 0.42 then
		local vault = Shapes.block(
			"Vault",
			Vector3.new(depth, width * 0.8, width * 0.8),
			top * CFrame.Angles(0, math.pi / 2, 0),
			wall
		)
		vault.Shape = Enum.PartType.Cylinder
		add(group, vault)
	elseif roll < 0.7 then
		local upper = Vector3.new(width * 0.6, 6.4, depth * 0.6)
		local side = if random:NextNumber() < 0.5 then -1 else 1
		local room = top * CFrame.new(side * width * 0.18, upper.Y / 2, depth * 0.18)
		add(group, Shapes.block("House", upper, room, pick(WALLS)))
		addWindows(group, room * CFrame.new(0, -upper.Y / 2 - 0.4, -upper.Z / 2), upper.X, 7, false)
	elseif roll < 0.8 and isNear then
		-- A rooftop pool, lit from inside.
		add(
			group,
			Shapes.block(
				"Pool",
				Vector3.new(width * 0.6, 0.5, depth * 0.55),
				top * CFrame.new(0, 0.2, 0),
				POOL,
				{ Material = Enum.Material.Neon }
			)
		)
	end
end

local function addTownAsync(group: Group)
	local function canBuild(x: number, z: number, clearance: number): boolean
		local distance = -z / math.cos(HillLayout.SlopeAngle)
		return z < -8
			and clearance > HOUSE_CLEARANCE
			and not isOverHut(x, distance, 9)
			and not HillLayout.isNearTrail(x, distance, 9)
	end
	for index, spot in
		GroundCover.getSpots({ Spacing = HOUSE_SPACING, CanPlant = canBuild }, random)
	do
		if not SceneryClientService:IsOpen(group) then
			return
		end
		addHouse(group, spot)
		if index % HOUSES_PER_FRAME == 0 then
			task.wait()
		end
	end
end

local function addCypresses(group: Group)
	local spots = GroundCover.getSpots({
		Spacing = 26,
		CanPlant = function(x: number, z: number, clearance: number): boolean
			local distance = -z / math.cos(HillLayout.SlopeAngle)
			return clearance > 5
				and clearance < 60
				and z < 100
				and not isOverHut(x, distance, 4)
				and not HillLayout.isNearTrail(x, distance, 3)
		end,
	}, random)
	for _, spot in spots do
		local height = random:NextNumber(13, 22)
		add(
			group,
			Shapes.cone(
				"Cypress",
				height * 0.26,
				height,
				CFrame.new(spot + Vector3.yAxis * height / 2),
				CYPRESS
			)
		)
	end
end

-- Round and white, with a dark cap and sails that turn.
local function addWindmill(group: Group, foot: CFrame, scale: number, phase: number)
	for tier = 0, 3 do
		add(
			group,
			Shapes.column(
				"Mill",
				(20 - tier * 1.4) * scale,
				8.4 * scale,
				foot * CFrame.new(0, (3 + tier * 8) * scale, 0),
				WHITEWASH,
				{ Material = Enum.Material.Plaster }
			)
		)
	end
	add(
		group,
		Shapes.cone("Cap", 19 * scale, 11 * scale, foot * CFrame.new(0, 36.4 * scale, 0), THATCH)
	)
	for level = 0, 1 do
		add(
			group,
			Shapes.block(
				"Window",
				Vector3.new(2.4, 3.4, 1) * scale,
				foot * CFrame.new((level * 6 - 3) * scale, (8 + level * 9) * scale, -9 * scale),
				GLOW,
				{ Material = Enum.Material.Neon }
			)
		)
	end
	local pieces: { ActorClientService.ActorPiece } = {
		{
			Size = Vector3.new(2, 2, 7) * scale,
			Offset = CFrame.new(0, 0, 3 * scale),
			Color = TIMBER,
			Shape = "Block",
		},
	}
	for spoke = 0, 9 do
		local turn = CFrame.Angles(0, 0, spoke / 10 * math.pi * 2)
		table.insert(pieces, {
			Size = Vector3.new(0.5, 17, 0.5) * scale,
			Offset = turn * CFrame.new(0, 8.5 * scale, 0),
			Color = TIMBER,
			Shape = "Block",
		})
		table.insert(pieces, {
			Size = Vector3.new(3.2, 10, 0.3) * scale,
			Offset = turn * CFrame.new(1.8 * scale, 11.6 * scale, 0),
			Color = CANVAS,
			Shape = "Block",
		})
	end
	local hub = foot * CFrame.new(0, 27 * scale, -12 * scale)
	ActorClientService:Add(group.Folder, pieces, 0, function(seconds)
		return hub * CFrame.Angles(0, 0, phase + seconds * SAIL_SPEED)
	end)
end

-- The biggest dome in town closes the view up the stairs.
local function addCrownHall(group: Group, foot: CFrame)
	add(
		group,
		Shapes.block("Hall", Vector3.new(74, 34, 40), foot * CFrame.new(0, 11, 0), WHITEWASH, {
			Material = Enum.Material.Plaster,
		})
	)
	add(group, Shapes.block("Ledge", Vector3.new(76, 1.4, 42), foot * CFrame.new(0, 28, 0), TRIM))
	addDome(group, foot * CFrame.new(0, 28, 0), 36)
	for _, side in { -1, 1 } do
		addDome(group, foot * CFrame.new(side * 28, 28, 0), 15)
		local tower = foot * CFrame.new(side * 46, 0, -8)
		add(
			group,
			Shapes.block("Tower", Vector3.new(13, 56, 13), tower * CFrame.new(0, 22, 0), WHITEWASH)
		)
		add(
			group,
			Shapes.block("Belfry", Vector3.new(6, 8, 13.4), tower * CFrame.new(0, 42, 0), GLOW, {
				Material = Enum.Material.Neon,
			})
		)
		add(
			group,
			Shapes.block("Ledge", Vector3.new(15, 1.4, 15), tower * CFrame.new(0, 50, 0), TRIM)
		)
		addDome(group, tower * CFrame.new(0, 50, 0), 11)
	end
	for bay = -4, 4 do
		local pane = foot * CFrame.new(bay * 7.6, 12, -20.2)
		add(
			group,
			Shapes.block("Window", Vector3.new(3.4, 9, 0.6), pane, GLOW, {
				Material = Enum.Material.Neon,
			})
		)
		add(
			group,
			Shapes.block("Ledge", Vector3.new(4.8, 0.8, 1.6), pane * CFrame.new(0, -5, 0), BLUE)
		)
	end
end

-- A stone quay behind the start, with lanterns and two boats tied up to it.
local function addHarbor(group: Group)
	local quay = SeaScenery.ShoreZ + 4
	add(
		group,
		Shapes.block("Quay", Vector3.new(150, 8, 34), CFrame.new(0, -3.4, quay - 6), TRIM, {
			Material = Enum.Material.Limestone,
		})
	)
	add(
		group,
		Shapes.block("Quay", Vector3.new(14, 8, 74), CFrame.new(-40, -3.5, quay + 44), TRIM, {
			Material = Enum.Material.Limestone,
		})
	)
	for index = 0, 6 do
		local spot = if index < 4
			then Vector3.new(index * 40 - 60, 0.6, quay + 8)
			else Vector3.new(-45, 0.5, quay + 14 + (index - 4) * 30)
		add(
			group,
			Shapes.block(
				"Post",
				Vector3.new(0.8, 9, 0.8),
				CFrame.new(spot + Vector3.yAxis * 4.5),
				TIMBER
			)
		)
		local lamp = add(
			group,
			Shapes.block(
				"Lamp",
				Vector3.new(1.8, 2.2, 1.8),
				CFrame.new(spot + Vector3.yAxis * 9.6),
				GLOW,
				{ Material = Enum.Material.Neon }
			)
		)
		local light = Instance.new("PointLight")
		light.Color = LAMP
		light.Range = 46
		light.Brightness = 0.9
		light.Parent = lamp
	end
	for index, z in { quay + 30, quay + 60 } do
		local boat = CFrame.new(-26, 0.8, z)
		local hull = if index == 1 then BLUE else WALLS[6]
		add(group, Shapes.block("Boat", Vector3.new(7, 3, 17), boat, hull))
		for _, stern in { 0, math.pi } do
			add(
				group,
				Shapes.wedge(
					"Boat",
					Vector3.new(3, 6, 3.5),
					boat
						* CFrame.Angles(0, stern, 0)
						* CFrame.new(1.75, 0, -11.5)
						* CFrame.Angles(0, 0, math.pi / 2),
					hull
				)
			)
			add(
				group,
				Shapes.wedge(
					"Boat",
					Vector3.new(3, 6, 3.5),
					boat
						* CFrame.Angles(0, stern, 0)
						* CFrame.new(-1.75, 0, -11.5)
						* CFrame.Angles(0, 0, -math.pi / 2),
					hull
				)
			)
		end
		add(
			group,
			Shapes.block(
				"Boat",
				Vector3.new(7.6, 0.6, 17.4),
				boat * CFrame.new(0, 1.6, 0),
				WHITEWASH
			)
		)
		add(
			group,
			Shapes.block("Boat", Vector3.new(4.4, 4, 5), boat * CFrame.new(0, 3.6, 3), WHITEWASH)
		)
		add(
			group,
			Shapes.block("Mast", Vector3.new(0.5, 14, 0.5), boat * CFrame.new(0, 8, -2), TIMBER)
		)
	end
end

-- The moon's path on the water.
local function addMoonGlitter(group: Group)
	for index = 1, 60 do
		local out = index * 9
		add(
			group,
			Shapes.block(
				"Glitter",
				Vector3.new(random:NextNumber(4, 16), 0.12, random:NextNumber(0.6, 1.6)),
				CFrame.new(
					random:NextNumber(-1, 1) * (8 + out * 0.09),
					0.06,
					SeaScenery.ShoreZ + 14 + out
				),
				MOONLIGHT,
				{ Material = Enum.Material.Neon, Transparency = random:NextNumber(0.35, 0.75) }
			)
		)
	end
end

-- Low lamps along the walls, so the road's edges never vanish in the dark.
local function addWallLamps(group: Group)
	local across = HillLayout.getRampWidth() / 2 + 1
	for distance = 20, HillLayout.RampLength - 16, 26 do
		for _, side in { -1, 1 } do
			if
				isOverHut(side * across, distance, 0.5)
				or HillLayout.isNearTrail(side * across, distance, 1)
			then
				continue
			end
			local lamp = add(
				group,
				Shapes.block(
					"Lamp",
					Vector3.new(1.3, 1.7, 1.3),
					CFrame.new(HillLayout.toWorld(side * across, 5.4, distance)),
					GLOW,
					{ Material = Enum.Material.Neon }
				)
			)
			local light = Instance.new("PointLight")
			light.Color = LAMP
			light.Range = 24
			light.Brightness = 0.5
			light.Parent = lamp
		end
	end
end

local function addStars(group: Group)
	local sky = add(
		group,
		Shapes.block(
			"Stars",
			Vector3.one * STAR_REACH,
			CFrame.new(HillLayout.toWorld(0, 0, HillLayout.RampLength / 2)),
			STARLIGHT,
			{ Transparency = 1 }
		)
	)
	local stars = Instance.new("ParticleEmitter")
	stars.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	stars.Shape = Enum.ParticleEmitterShape.Sphere
	stars.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	stars.ShapePartial = 0.5
	stars.LockedToPart = true
	stars.LightEmission = 1
	stars.LightInfluence = 0
	stars.Brightness = 3
	stars.Color = ColorSequence.new(STARLIGHT)
	stars.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 7.5, 4),
		NumberSequenceKeypoint.new(1, 7.5, 4),
	})
	stars.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, 0),
		NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(0.88, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	stars.Speed = NumberRange.new(0)
	stars.Lifetime = NumberRange.new(STAR_SECONDS * 0.6, STAR_SECONDS * 1.4)
	stars.Rate = STAR_RATE
	stars.Parent = sky
	stars:Emit(STAR_RATE * STAR_SECONDS)
end

-- Stars that fall, a few at a time, somewhere over the hill.
local function addShootingStars(group: Group)
	for index = 1, 3 do
		local wait = 5 + index * 1.7
		ActorClientService:Add(
			group.Folder,
			{
				{
					Size = Vector3.new(0.5, 0.5, 34),
					Offset = CFrame.identity,
					Color = STARLIGHT,
					Shape = "Block",
					Material = Enum.Material.Neon,
				},
			},
			0,
			function(seconds)
				local turn = (seconds + index * 2.3) // wait
				local share = (seconds + index * 2.3) % wait / STREAK_SECONDS
				local seeded = Random.new(turn * 10 + index)
				local from = Vector3.new(
					seeded:NextNumber(-320, 320),
					seeded:NextNumber(330, 460),
					seeded:NextNumber(-620, -80)
				)
				local along = Vector3.new(seeded:NextNumber(-1, 1), -0.45, 0.4).Unit
				-- Between falls it waits far under the ground.
				local spot = if share < 1
					then from + along * share * 260
					else from * Vector3.new(1, -4, 1)
				return CFrame.lookAlong(spot, along)
			end
		)
	end
end

--[[
	Fills a group with a whitewashed town over the sea at night.
]]
function Module.buildAsync(group: Group)
	local crest = HillLayout.CrestPosition
	local crickets = Instance.new("Sound")
	crickets.SoundId = CRICKETS
	crickets.Volume = 0.12
	crickets.Looped = true
	crickets.Parent = group.Folder
	crickets:Play()

	SeaScenery.add(group, SEA)
	addMoonGlitter(group)
	addWallLamps(group)
	addCrownHall(group, CFrame.lookAlong(crest + Vector3.new(0, 0, -140), Vector3.zAxis))
	addWindmill(group, CFrame.lookAlong(crest + Vector3.new(-92, 0, -52), Vector3.zAxis), 1.3, 0)
	addWindmill(group, CFrame.lookAlong(crest + Vector3.new(96, 0, -84), Vector3.zAxis), 1.05, 0.3)
	addWindmill(group, CFrame.lookAlong(HillLayout.toWorld(-128, -1, 250), Vector3.zAxis), 0.8, 0.6)
	addStars(group)
	addShootingStars(group)
	addHarbor(group)
	addCypresses(group)
	addTownAsync(group)
	Landforms.addRangeAsync(group, ISLANDS)
end

return Module
