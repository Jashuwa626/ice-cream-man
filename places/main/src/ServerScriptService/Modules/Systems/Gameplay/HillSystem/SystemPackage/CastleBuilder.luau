--!strict

const CastleLooks = require("./CastleLooks")
const HillLayout = require("./HillLayout")
const HillTypes = require("./HillTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Look = CastleLooks.Look

const CREST = HillLayout.CrestPosition
const FRONT = HillLayout.SummitDepth + HillLayout.MoatDepth -- to the castle's front wall
const HALF_WIDTH = HillLayout.SummitWidth / 2
const OUTER = HALF_WIDTH + HillLayout.MoatWidth
const BED_DEPTH = 12
const DAM = 6 -- holds the ice cream back at the top of the hill
const CHERRY = Color3.fromRGB(196, 30, 52)
const DARK = Color3.fromRGB(58, 48, 60)
const SAUCE = Color3.fromRGB(98, 52, 58)
const WAFFLE = Color3.fromRGB(214, 156, 92)
const WAFFLE_LINE = Color3.fromRGB(168, 108, 62)

local Module = {}

local parent: Instance? = nil
local look: Look = CastleLooks.get("Forest")

-- Across the hill, up from the arena's floor, and back from the crest. The front
-- faces the arena.
local function at(across: number, height: number, back: number): CFrame
	return CFrame.new(CREST + Vector3.new(across, height, -back))
end

local function place(part: BasePart): BasePart
	part.Parent = parent
	return part
end

local function wall(size: Vector3, cframe: CFrame, isShaded: boolean?): BasePart
	return place(
		Shapes.block(
			"CastleWall",
			size,
			cframe,
			if isShaded then look.Shade else look.Wall,
			{ Material = look.Material }
		)
	)
end

local function trim(size: Vector3, cframe: CFrame): BasePart
	return place(
		Shapes.block("CastleTrim", size, cframe, look.Trim, { Material = look.TrimMaterial })
	)
end

-- Ice cream running down a wall: flat drips cut like trim, some longer, each with a
-- round end.
local function icing(width: number, cframe: CFrame, longest: number)
	local count = math.max(math.round(width / 4.4), 2)
	local pitch = width / count
	place(Shapes.block("CastleIcing", Vector3.new(width + 1.4, 2.4, 1.4), cframe, look.Icing))
	for drip = 1, count do
		local share = (drip * 0.618 + 0.2) % 1
		local length = longest * (0.2 + share * 0.6)
		local thickness = 0.9 + (drip % 2) * 0.24
		local wide = pitch * 0.74
		local foot = cframe * CFrame.new(-width / 2 + pitch * (drip - 0.5), -1.2, 0)
		place(
			Shapes.block(
				"CastleIcing",
				Vector3.new(wide, length, thickness),
				foot * CFrame.new(0, -length / 2, 0),
				look.Icing
			)
		)
		place(
			Shapes.column(
				"CastleIcing",
				wide,
				thickness,
				foot * CFrame.new(0, -length, 0) * CFrame.Angles(math.pi / 2, 0, 0),
				look.Icing
			)
		)
	end
end

local function glowWindow(cframe: CFrame, width: number, height: number)
	trim(Vector3.new(width + 1.6, height + 1.6, 0.8), cframe)
	place(
		Shapes.block(
			"CastleGlow",
			Vector3.new(width, height, 1),
			cframe * CFrame.new(0, 0, 0.2),
			look.Glow,
			{ Material = Enum.Material.Neon }
		)
	)
	-- The point of the arch.
	local corner = CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.pi / 4)
	local side = width * 0.7
	trim(Vector3.new(side + 1.2, side + 1.2, 0.7), cframe * corner)
	place(
		Shapes.block(
			"CastleGlow",
			Vector3.new(side, side, 0.9),
			cframe * corner * CFrame.new(0, 0, 0.2),
			look.Glow,
			{ Material = Enum.Material.Neon }
		)
	)
	trim(Vector3.new(0.5, height + side * 0.6, 0.6), cframe * CFrame.new(0, side * 0.3, 0.8))
	trim(Vector3.new(width, 0.5, 0.6), cframe * CFrame.new(0, height * 0.1, 0.8))
	trim(Vector3.new(width + 2.6, 0.9, 2), cframe * CFrame.new(0, -height / 2 - 0.9, 0.4))
end

local function flag(foot: CFrame, height: number, color: Color3)
	place(Shapes.column("CastleTrim", 0.8, height, foot * CFrame.new(0, height / 2, 0), DARK))
	place(
		Shapes.wedge(
			"CastleBanner",
			Vector3.new(0.4, height * 0.42, height * 0.7),
			foot * CFrame.new(height * 0.36, height * 0.76, 0) * CFrame.Angles(0, math.rad(-90), 0),
			color,
			{ Material = Enum.Material.Fabric }
		)
	)
end

-- Half a scoop sat on a wall, with a ruffled foot, drips over the edge, and a cap of
-- sauce.
local function scoopDome(foot: CFrame, diameter: number, hasCherry: boolean)
	place(
		Shapes.puff(
			"CastleScoop",
			Vector3.new(diameter, diameter * 0.96, diameter),
			foot,
			look.Icing
		)
	)
	place(
		Shapes.puff(
			"CastleSauce",
			Vector3.new(diameter * 0.8, diameter * 0.5, diameter * 0.8),
			foot * CFrame.new(0, diameter * 0.26, 0),
			SAUCE
		)
	)
	place(
		Shapes.column(
			"CastleScoop",
			diameter * 1.1,
			diameter * 0.07,
			foot * CFrame.new(0, diameter * 0.03, 0),
			look.Icing
		)
	)
	const DRIPS = 14
	for drip = 0, DRIPS - 1 do
		local length = diameter * (0.08 + (drip * 0.618 % 1) * 0.2)
		local turned = foot
			* CFrame.Angles(0, drip * math.pi * 2 / DRIPS, 0)
			* CFrame.new(0, 0, diameter * 0.53)
		local wide = diameter * 0.15
		place(
			Shapes.block(
				"CastleIcing",
				Vector3.new(wide, length, 1.2),
				turned * CFrame.new(0, -length / 2, 0),
				look.Icing
			)
		)
		place(
			Shapes.column(
				"CastleIcing",
				wide,
				1.2,
				turned * CFrame.new(0, -length, 0) * CFrame.Angles(math.pi / 2, 0, 0),
				look.Icing
			)
		)
	end
	if hasCherry then
		place(
			Shapes.puff(
				"CastleCherry",
				Vector3.one * diameter * 0.2,
				foot * CFrame.new(0, diameter * 0.56, 0),
				CHERRY
			)
		)
	end
end

-- An ice cream cone upside down, with its waffle grid.
local function waffleSpire(foot: CFrame, diameter: number)
	local height = diameter * 1.9
	local base = foot * CFrame.new(0, -0.4, 0)
	place(
		Shapes.cone(
			"CastleSpire",
			diameter * 1.3,
			height,
			base * CFrame.new(0, height / 2, 0),
			WAFFLE
		)
	)
	for ring = 1, 6 do
		local share = ring / 7.4
		place(
			Shapes.column(
				"CastleSpire",
				diameter * 1.3 * (1 - share) + 0.5,
				0.5,
				base * CFrame.new(0, height * share, 0),
				WAFFLE_LINE
			)
		)
	end
	local slope = math.sqrt(height ^ 2 + (diameter * 0.65) ^ 2)
	for rib = 0, 9 do
		place(
			Shapes.block(
				"CastleSpire",
				Vector3.new(0.5, slope * 0.96, 0.5),
				base
					* CFrame.Angles(0, rib * math.pi / 5, 0)
					* CFrame.new(0, height * 0.48, diameter * 0.34)
					* CFrame.Angles(-math.atan2(diameter * 0.65, height), 0, 0),
				WAFFLE_LINE
			)
		)
	end
	place(
		Shapes.column("CastleIcing", diameter * 1.36, 1.8, base * CFrame.new(0, 0.6, 0), look.Icing)
	)
end

local function roof(foot: CFrame, diameter: number, index: number)
	local color = look.Roofs[index % #look.Roofs + 1]
	if look.Roof == "Dome" then
		place(
			Shapes.puff(
				"CastleRoof",
				Vector3.new(diameter * 1.04, diameter * 1.1, diameter * 1.04),
				foot,
				color
			)
		)
		place(
			Shapes.cone(
				"CastleTrim",
				diameter * 0.16,
				diameter * 0.5,
				foot * CFrame.new(0, diameter * 0.74, 0),
				look.Glow
			)
		)
	elseif look.Roof == "Bucket" then
		-- Turned out of a toy bucket, with a paper flag.
		place(
			Shapes.column(
				"CastleRoof",
				diameter * 0.8,
				diameter * 0.34,
				foot * CFrame.new(0, diameter * 0.17, 0),
				look.Wall,
				{ Material = look.Material }
			)
		)
		flag(foot * CFrame.new(0, diameter * 0.3, 0), diameter * 0.9, color)
	elseif look.Roof == "Fang" then
		-- Shards of rock that lean together.
		for shard = 0, 4 do
			local height = diameter * (0.9 + (shard * 0.37) % 0.6)
			place(
				Shapes.cone(
					"CastleRoof",
					diameter * 0.5,
					height,
					foot
						* CFrame.Angles(0, shard * math.pi * 0.4, 0)
						* CFrame.new(0, height * 0.42, diameter * 0.28)
						* CFrame.Angles(-0.16, 0, 0),
					color,
					{ Material = look.Material }
				)
			)
		end
	else
		local isGable = look.Roof == "Gable"
		local height = diameter * (if isGable then 1.15 else 1.6)
		place(
			Shapes.cone(
				"CastleRoof",
				diameter * 1.3,
				height,
				foot * CFrame.new(0, height / 2 - 0.4, 0),
				color,
				{ Material = Enum.Material.Slate }
			)
		)
		if isGable then
			place(Shapes.column("CastleTrim", diameter * 1.32, 1, foot, look.Trim, {
				Material = look.TrimMaterial,
			}))
		end
		flag(foot * CFrame.new(0, height - 1.4, 0), diameter * 0.5, look.Banner)
	end
end

local function merlons(foot: CFrame, diameter: number)
	const COUNT = 8
	for merlon = 0, COUNT - 1 do
		trim(
			Vector3.new(diameter * 0.2, diameter * 0.17, diameter * 0.1),
			foot
				* CFrame.Angles(0, merlon * math.pi * 2 / COUNT, 0)
				* CFrame.new(0, diameter * 0.08, diameter * 0.52)
		)
	end
end

local function tower(across: number, back: number, diameter: number, height: number): CFrame
	local foot = at(across, 0, back)
	local material = { Material = look.Material }
	for tier = 0, 2 do
		local width = diameter * (1.1 - tier * 0.05)
		place(
			Shapes.column(
				"CastleTower",
				width,
				height / 3 + 6,
				foot * CFrame.new(0, height * (tier + 0.5) / 3 - 3, 0),
				if tier % 2 == 0 then look.Wall else look.Shade,
				material
			)
		)
		place(
			Shapes.column(
				"CastleTrim",
				width + 1.4,
				1.6,
				foot * CFrame.new(0, height * (tier + 1) / 3, 0),
				look.Trim,
				{ Material = look.TrimMaterial }
			)
		)
	end
	place(
		Shapes.column(
			"CastleTower",
			diameter * 1.18,
			diameter * 0.24,
			foot * CFrame.new(0, height + diameter * 0.1, 0),
			look.Wall,
			material
		)
	)
	merlons(foot * CFrame.new(0, height + diameter * 0.22, 0), diameter * 1.14)
	for level = 1, 2 do
		glowWindow(
			foot * CFrame.new(0, height * (0.24 + level * 0.25), diameter * 0.53),
			diameter * 0.17,
			diameter * 0.34
		)
	end
	icing(diameter * 0.74, foot * CFrame.new(0, height - 1, diameter * 0.55), diameter * 0.62)
	return foot * CFrame.new(0, height + diameter * 0.22, 0)
end

-- A mouth of a gate behind the boss, with cones for teeth.
local function buildGate()
	local front = at(0, 0, FRONT)
	for _, side in { -1, 1 } do
		wall(Vector3.new(9, 44, 12), front * CFrame.new(side * 19, 20, 1))
		trim(Vector3.new(10.4, 2, 13.4), front * CFrame.new(side * 19, 42, 1))
	end
	wall(Vector3.new(47, 13, 12), front * CFrame.new(0, 38, 1))
	local hall = place(
		Shapes.block(
			"CastleGate",
			Vector3.new(30, 38, 2),
			front * CFrame.new(0, 15, -1),
			look.Glow:Lerp(DARK, 0.35),
			{ Material = Enum.Material.Neon }
		)
	)
	local light = Instance.new("PointLight")
	light.Color = look.Glow
	light.Range = 44
	light.Brightness = 1.2
	light.Parent = hall
	for bar = -3, 3 do
		trim(Vector3.new(0.9, 36, 0.9), front * CFrame.new(bar * 4.2, 15, 1.4))
	end
	for tooth = -3, 3 do
		place(
			Shapes.cone(
				"CastleTooth",
				4.4,
				9,
				front * CFrame.new(tooth * 4.2, 28, 5) * CFrame.Angles(math.pi, 0, 0),
				look.Icing
			)
		)
	end
	icing(44, front * CFrame.new(0, 44, 7.4), 9)
	for _, side in { -1, 1 } do
		glowWindow(front * CFrame.new(side * 11, 38.6, 7), 6, 4.4)
	end
end

local function buildKeep()
	-- Walls between the towers.
	for _, side in { -1, 1 } do
		local face = at(side * 58, 0, FRONT + 4)
		wall(Vector3.new(70, 46, 12), face * CFrame.new(0, 20, -4))
		wall(Vector3.new(70, 9, 13.4), face * CFrame.new(0, 0, -4), true)
		trim(Vector3.new(71, 1.8, 14), face * CFrame.new(0, 43.6, -4))
		for merlon = 0, 9 do
			trim(Vector3.new(4, 4.4, 3), face * CFrame.new(-31.5 + merlon * 7, 46.4, 1))
		end
		icing(66, face * CFrame.new(0, 42.6, 2.6), 13)
		for buttress = -1, 2 do
			local rib = face * CFrame.new(-10 + buttress * 20, 0, 3.4)
			wall(Vector3.new(3, 32, 3.4), rib * CFrame.new(0, 14, 0), true)
			place(
				Shapes.wedge(
					"CastleTrim",
					Vector3.new(3.4, 5, 3.6),
					rib * CFrame.new(0, 32.5, 0) * CFrame.Angles(0, math.pi, 0),
					look.Trim
				)
			)
		end
		for window = -1, 1 do
			glowWindow(face * CFrame.new(window * 20, 21, 2.1), 4.4, 9)
		end
		-- A long banner beside the gate.
		place(
			Shapes.block(
				"CastleBanner",
				Vector3.new(7, 22, 0.5),
				at(side * 32, 27, FRONT - 1.4),
				look.Banner,
				{ Material = Enum.Material.Fabric }
			)
		)
		place(
			Shapes.puff(
				"CastleBanner",
				Vector3.new(4.4, 4.4, 0.5),
				at(side * 32, 31, FRONT - 1.8),
				look.Icing
			)
		)
		place(
			Shapes.cone(
				"CastleBanner",
				4,
				7,
				at(side * 32, 26, FRONT - 1.8) * CFrame.Angles(math.pi, 0, 0),
				look.Trim
			)
		)
	end
	scoopDome(at(0, 45.4, FRONT + 13), 40, true)
	-- The hall behind, two steps up to the great tower.
	wall(Vector3.new(108, 62, 26), at(0, 25, FRONT + 22), true)
	trim(Vector3.new(110, 2, 28), at(0, 56, FRONT + 22))
	icing(100, at(0, 55, FRONT + 8.4), 11)
	wall(Vector3.new(64, 24, 24), at(0, 67, FRONT + 23))
	trim(Vector3.new(66, 1.8, 26), at(0, 79, FRONT + 23))
	for window = -2, 2 do
		glowWindow(at(window * 12, 68, FRONT + 10.8), 4.6, 10)
	end
end

local function buildTowers()
	local index = 0
	for _, side in { -1, 1 } do
		for _, spot in { { 100, 12, 28, 72 }, { 27, 8, 15, 58 }, { 62, 30, 21, 90 } } do
			index += 1
			local top = tower(side * spot[1], FRONT + spot[2], spot[3], spot[4])
			-- Waffle spires in front, the map's own roofs outside, and slate at the back.
			if spot[1] == 27 then
				waffleSpire(top, spot[3])
			else
				roof(top, spot[3], index)
			end
		end
	end
	-- The great tower holds the prize between four horns.
	local perch = HillLayout.ScoopPerch - CREST
	local height = perch.Y - 14
	local top = tower(perch.X, -perch.Z, 25, height)
	for horn = 0, 3 do
		local turned = top * CFrame.Angles(0, (horn + 0.5) * math.pi / 2, 0)
		place(
			Shapes.cone(
				"CastleHorn",
				6,
				19,
				turned * CFrame.new(0, 7, 10.4) * CFrame.Angles(-0.22, 0, 0),
				look.Trim,
				{ Material = look.TrimMaterial }
			)
		)
	end
end

local function solid(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
)
	local part = Shapes.block(name, size, cframe, color, { Material = material })
	part.CanCollide = true
	part.CanQuery = true
	place(part)
end

local function buildMoat(theme: HillTypes.HillTheme)
	local level = HillLayout.MoatLevel - 1
	local function pour(size: Vector3, cframe: CFrame)
		local moat = place(Shapes.block("Moat", size, cframe, look.Moat))
		moat.CastShadow = false
	end
	local back = HillLayout.SummitDepth + HillLayout.MoatDepth / 2
	pour(Vector3.new(OUTER * 2, 2, HillLayout.MoatDepth), at(0, level, back))
	for _, side in { -1, 1 } do
		local across = side * (HALF_WIDTH + HillLayout.MoatWidth / 2)
		local length = HillLayout.SummitDepth - DAM
		pour(Vector3.new(HillLayout.MoatWidth, 2, length), at(across, level, DAM + length / 2))
		solid(
			"SummitGrass",
			Vector3.new(HillLayout.MoatWidth, 30, DAM),
			at(across, -15.4, DAM / 2),
			theme.Grass.Color,
			theme.Grass.Material
		)
		-- Two spouts in the castle wall keep it full.
		local spout = at(side * 48, 18, FRONT - 2)
		trim(Vector3.new(15, 4, 7), spout)
		place(
			Shapes.block(
				"CastleFalls",
				Vector3.new(10, 24, 2.4),
				at(side * 48, 8, FRONT - 5.4),
				look.Moat
			)
		)
		place(
			Shapes.block(
				"CastleFalls",
				Vector3.new(10, 2, 7),
				at(side * 48, 20, FRONT - 3),
				look.Moat
			)
		)
	end
	solid(
		"MoatBed",
		Vector3.new(OUTER * 2, 4, FRONT),
		at(0, -BED_DEPTH - 2, FRONT / 2),
		look.Shade,
		look.Material
	)
end

local function buildGround(theme: HillTypes.HillTheme, halfWidth: number)
	local color, material = theme.Grass.Color, theme.Grass.Material
	local depth = HillLayout.CastleDepth + 16
	solid(
		"SummitGrass",
		Vector3.new(HALF_WIDTH * 2, 30, HillLayout.SummitDepth),
		at(0, -15.4, HillLayout.SummitDepth / 2),
		look.Shade,
		look.Material
	)
	solid(
		"SummitGrass",
		Vector3.new(halfWidth * 2, 30, depth - FRONT),
		at(0, -15.4, (FRONT + depth) / 2),
		color,
		material
	)
	for _, side in { -1, 1 } do
		solid(
			"SummitGrass",
			Vector3.new(halfWidth - OUTER, 30, FRONT),
			at(side * (halfWidth + OUTER) / 2, -15.4, FRONT / 2),
			color,
			material
		)
	end
end

-- A scoop and a cone inlaid in the floor, inside a ring.
local function buildArena()
	local middle = CFrame.new(HillLayout.GoalPosition)
	local function inlay(diameter: number, height: number, color: Color3)
		place(Shapes.column("ArenaInlay", diameter, 0.2, middle * CFrame.new(0, height, 0), color, {
			Material = look.FloorMaterial,
		}))
	end
	inlay(74, 0, look.Inlay)
	inlay(70, 0.03, look.Floor)
	inlay(54, 0.06, look.Inlay)
	inlay(51, 0.09, look.Floor)
	for spoke = 0, 7 do
		place(
			Shapes.block(
				"ArenaInlay",
				Vector3.new(1.6, 0.2, 9),
				middle * CFrame.Angles(0, (spoke + 0.5) * math.pi / 4, 0) * CFrame.new(0, 0.06, 31),
				look.Inlay,
				{ Material = look.FloorMaterial }
			)
		)
	end

	for index, spot in HillLayout.PillarSpots do
		local foot = CFrame.new(CREST + spot)
		solid(
			"ArenaPillar",
			Vector3.new(8, 17, 8),
			foot * CFrame.new(0, 8.5, 0),
			look.Wall,
			look.Material
		)
		solid(
			"ArenaPillar",
			Vector3.new(10.4, 3, 10.4),
			foot * CFrame.new(0, 1.5, 0),
			look.Shade,
			look.Material
		)
		trim(Vector3.new(10, 1.6, 10), foot * CFrame.new(0, 17.6, 0))
		for turn = 0, 3 do
			icing(8, foot * CFrame.Angles(0, turn * math.pi / 2, 0) * CFrame.new(0, 16, 4.4), 5)
		end
		-- A brazier on each, so the arena glows.
		place(Shapes.column("CastleTrim", 6, 2, foot * CFrame.new(0, 19.4, 0), DARK))
		local ember = place(
			Shapes.puff(
				"CastleGlow",
				Vector3.new(4.6, 4, 4.6),
				foot * CFrame.new(0, 21, 0),
				look.Glow,
				{ Material = Enum.Material.Neon }
			)
		)
		local light = Instance.new("PointLight")
		light.Color = look.Glow
		light.Range = 26
		light.Brightness = 0.5
		light.Parent = ember
		local fire = Instance.new("Fire")
		fire.Size = 7
		fire.Heat = 9
		fire.Color = look.Glow
		fire.SecondaryColor = look.Icing
		fire.Parent = ember
		ember.Name = `Brazier{index}`
	end
end

-- Towers either side of the way in, which turn the finish line into a gatehouse.
local function buildGatehouse()
	local half = HillLayout.getRampWidth() / 2 + 7
	for _, side in { -1, 1 } do
		local foot = at(side * half, 0, 8)
		wall(Vector3.new(12, 40, 12), foot * CFrame.new(0, 19, 0))
		wall(Vector3.new(13.4, 5, 13.4), foot * CFrame.new(0, 2, 0), true)
		trim(Vector3.new(14, 2, 14), foot * CFrame.new(0, 39, 0))
		icing(11, foot * CFrame.new(0, 37.4, 6.6), 9)
		glowWindow(foot * CFrame.new(0, 23, 6.2), 3, 7)
		roof(foot * CFrame.new(0, 40, 0), 11, if side > 0 then 1 else 2)
	end
end

-- Mist that rolls off the moat.
local function buildMist()
	for _, side in { -1, 1 } do
		for bank = 0, 3 do
			local source = place(
				Shapes.block(
					"CastleMist",
					Vector3.new(HillLayout.MoatWidth, 1, 34),
					at(side * (HALF_WIDTH + HillLayout.MoatWidth / 2), 0, 24 + bank * 44),
					look.Icing,
					{ Transparency = 1 }
				)
			)
			source.CastShadow = false
			local mist = Instance.new("ParticleEmitter")
			mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
			mist.Color = ColorSequence.new(look.Icing:Lerp(Color3.new(1, 1, 1), 0.6))
			mist.Size = NumberSequence.new(12, 22)
			mist.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 0.86),
				NumberSequenceKeypoint.new(1, 1),
			})
			mist.Lifetime = NumberRange.new(7, 10)
			mist.Rate = 2.5
			mist.Speed = NumberRange.new(1, 2)
			mist.Rotation = NumberRange.new(0, 360)
			mist.LightInfluence = 0.7
			mist.Parent = source
		end
	end
end

--[[
	Builds the castle at the top of the hill, its moat, and the arena in front, in
	the look of the map. The ground reaches out to a width on each side.
]]
function Module.build(map: Instance, theme: HillTypes.HillTheme, halfWidth: number)
	parent = map
	look = CastleLooks.get(theme.Style)
	buildGround(theme, halfWidth)
	buildMoat(theme)
	buildArena()
	buildGatehouse()
	buildGate()
	buildKeep()
	buildTowers()
	buildMist()
	-- The moon, low behind the towers.
	local moon = place(
		Shapes.puff(
			"CastleMoon",
			Vector3.one * 105,
			at(190, 190, 520),
			Color3.fromRGB(226, 218, 206),
			{ Material = Enum.Material.Neon }
		)
	)
	moon.CastShadow = false
	parent = nil
end

return Module
