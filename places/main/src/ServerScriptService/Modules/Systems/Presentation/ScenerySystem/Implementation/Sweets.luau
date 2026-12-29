--!strict

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const SceneryClientService = require("../SystemPackage/SceneryClientService")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const isOverHut = require("./isOverHut")

type Group = SceneryClientService.Group

-- The candy a map is dressed in. Every map has the same sweets in its own colors.
type Look = {
	Stripes: { Color3 }, -- of the canes and awnings, two of them
	Flavors: { Color3 },
	Sauce: Color3,
	Petals: { Color3 },
	Glow: Color3,
	Sign: string,
	-- Past the road's walls, or on the sidewalk where houses fill that ground.
	IsOnSidewalk: boolean,
}

const WAFFLE = Color3.fromRGB(222, 164, 98)
const WAFFLE_LINE = Color3.fromRGB(178, 118, 68)
const CHERRY = Color3.fromRGB(196, 30, 52)
const WOOD = Color3.fromRGB(140, 98, 68)
const CREAM = Color3.fromRGB(255, 244, 226)
-- Neon bleaches in daylight, so what glows there starts out deeper.
const EMBER = Color3.fromRGB(255, 140, 40)
const LEAF = Color3.fromRGB(112, 156, 84)

const LOOKS: { [string]: Look? } = {
	StorybookForest = {
		Stripes = { Color3.fromRGB(214, 70, 92), CREAM },
		Flavors = {
			Color3.fromRGB(244, 150, 180),
			Color3.fromRGB(160, 220, 190),
			Color3.fromRGB(250, 232, 204),
		},
		Sauce = Color3.fromRGB(104, 58, 52),
		Petals = { Color3.fromRGB(246, 160, 190), Color3.fromRGB(190, 160, 232) },
		Glow = Color3.fromRGB(255, 210, 128),
		Sign = "Acorn Scoops",
		IsOnSidewalk = false,
	},
	SunnyPier = {
		Stripes = { Color3.fromRGB(58, 140, 178), CREAM },
		Flavors = {
			Color3.fromRGB(255, 176, 120),
			Color3.fromRGB(250, 214, 120),
			Color3.fromRGB(244, 146, 160),
		},
		Sauce = Color3.fromRGB(214, 78, 92),
		Petals = { Color3.fromRGB(255, 158, 116), Color3.fromRGB(250, 206, 96) },
		Glow = Color3.fromRGB(255, 218, 140),
		Sign = "Salty Cones",
		IsOnSidewalk = true,
	},
	SanFrancisco = {
		Stripes = { Color3.fromRGB(196, 72, 58), CREAM },
		Flavors = {
			Color3.fromRGB(246, 168, 190),
			Color3.fromRGB(168, 212, 196),
			Color3.fromRGB(196, 176, 226),
		},
		Sauce = Color3.fromRGB(112, 66, 50),
		Petals = { Color3.fromRGB(246, 170, 196), Color3.fromRGB(250, 214, 224) },
		Glow = Color3.fromRGB(255, 216, 148),
		Sign = "Foggy Floats",
		IsOnSidewalk = true,
	},
	MountKaboom = {
		Stripes = { Color3.fromRGB(226, 96, 48), Color3.fromRGB(82, 54, 54) },
		Flavors = {
			Color3.fromRGB(150, 92, 72),
			Color3.fromRGB(238, 140, 80),
			Color3.fromRGB(238, 206, 168),
		},
		Sauce = Color3.fromRGB(255, 122, 44),
		Petals = { Color3.fromRGB(255, 140, 70), Color3.fromRGB(226, 70, 60) },
		Glow = Color3.fromRGB(255, 150, 70),
		Sign = "Hot Fudge Hut",
		IsOnSidewalk = false,
	},
	SundaeSummit = {
		Stripes = { Color3.fromRGB(206, 52, 84), CREAM },
		Flavors = {
			Color3.fromRGB(250, 168, 196),
			Color3.fromRGB(150, 226, 202),
			Color3.fromRGB(196, 174, 240),
			Color3.fromRGB(255, 238, 212),
		},
		Sauce = Color3.fromRGB(92, 52, 44),
		Petals = { Color3.fromRGB(255, 214, 110), Color3.fromRGB(178, 150, 236) },
		Glow = Color3.fromRGB(255, 214, 130),
		Sign = "Free Samples",
		IsOnSidewalk = false,
	},
	StarfallSteps = {
		Stripes = { Color3.fromRGB(72, 104, 202), Color3.fromRGB(244, 246, 255) },
		Flavors = {
			Color3.fromRGB(178, 162, 240),
			Color3.fromRGB(150, 196, 246),
			Color3.fromRGB(248, 244, 236),
		},
		Sauce = Color3.fromRGB(82, 88, 190),
		Petals = { Color3.fromRGB(240, 130, 196), Color3.fromRGB(196, 150, 240) },
		Glow = Color3.fromRGB(255, 220, 150),
		Sign = "Moonlight Gelato",
		IsOnSidewalk = true,
	},
}
-- Between one sweet and the next along each side of the road.
const STEP = 14
const FLECK_SPACING = 9
-- Where the road leaves the sweet part of the hill for the castle's.
const BITTER_FROM = 0.78
const SPROUTS_PER_FRAME = 4
const SCOOP_ACROSS = 10 -- past the road's wall
const SCOOP_ROOM = 11

local Module = {}

local random = Random.new(12)

local function pick<T>(list: { T }, index: number): T
	return list[index % #list + 1]
end

local function add(group: Group, part: BasePart): BasePart
	part.Parent = group.Folder
	return part
end

-- A striped cane whose hook, on its right side, holds a lantern.
local function addLantern(group: Group, foot: CFrame, look: Look, isLit: boolean)
	const TALL = 1.15
	const REACH = 1.5
	-- Tall enough to clear a hedge.
	local rings = if look.IsOnSidewalk then 9 else 13
	for ring = 0, rings - 1 do
		add(
			group,
			Shapes.column(
				"Cane",
				0.95,
				TALL,
				foot * CFrame.new(0, TALL * (ring + 0.5), 0),
				pick(look.Stripes, ring)
			)
		)
	end
	const BENDS = 6
	local top = foot * CFrame.new(REACH, TALL * rings, 0)
	for bend = 1, BENDS do
		local angle = math.pi - (bend - 0.5) / BENDS * math.pi
		add(
			group,
			Shapes.block(
				"Cane",
				Vector3.new(0.86, REACH * math.pi / BENDS * 1.24, 0.86),
				top
					* CFrame.new(math.cos(angle) * REACH, math.sin(angle) * REACH, 0)
					* CFrame.Angles(0, 0, angle),
				pick(look.Stripes, bend + rings)
			)
		)
	end
	local lamp = top * CFrame.new(REACH, -1.5, 0)
	add(
		group,
		Shapes.block("LanternCap", Vector3.new(1.7, 0.35, 1.7), lamp * CFrame.new(0, 1, 0), WOOD)
	)
	add(
		group,
		Shapes.block("LanternFoot", Vector3.new(1.5, 0.3, 1.5), lamp * CFrame.new(0, -1, 0), WOOD)
	)
	local glass = add(
		group,
		Shapes.block("LanternGlass", Vector3.new(1.1, 1.7, 1.1), lamp, look.Glow, {
			Material = Enum.Material.Neon,
		})
	)
	if isLit then
		local light = Instance.new("PointLight")
		light.Color = look.Glow
		light.Range = 20
		light.Brightness = 0.7
		light.Parent = glass
	end
end

-- Soft serve in a waffle cone, planted point down. Near the castle it slumps.
local function addCone(
	group: Group,
	foot: CFrame,
	look: Look,
	index: number,
	scale: number,
	isMelted: boolean
)
	local flavor = pick(look.Flavors, index)
	if isMelted then
		flavor = flavor:Lerp(look.Sauce, 0.35)
		foot *= CFrame.Angles(0.16, index, 0.2)
	end
	add(
		group,
		Shapes.cone(
			"Cone",
			3.6 * scale,
			5.4 * scale,
			foot * CFrame.new(0, 2.4 * scale, 0) * CFrame.Angles(math.pi, 0, 0),
			WAFFLE
		)
	)
	for ring = 0, 2 do
		add(
			group,
			Shapes.column(
				"ConeRing",
				(2 + ring * 0.86) * scale,
				0.22 * scale,
				foot * CFrame.new(0, (2.6 + ring * 1.25) * scale, 0),
				WAFFLE_LINE
			)
		)
	end
	local tiers = if isMelted then 2 else 3
	for tier = 0, tiers - 1 do
		add(
			group,
			Shapes.cone(
				"Swirl",
				(4.4 - tier * 1.15) * scale,
				2.3 * scale,
				foot * CFrame.new(0, (6.1 + tier * 1.15) * scale, 0),
				flavor:Lerp(CREAM, tier * 0.16)
			)
		)
	end
	if isMelted then
		add(group, Shapes.column("Puddle", 6 * scale, 0.24, foot * CFrame.new(1, 0.3, 0), flavor))
	else
		add(
			group,
			Shapes.puff(
				"Cherry",
				Vector3.one * 1.05 * scale,
				foot * CFrame.new(0, 9.7 * scale, 0),
				CHERRY
			)
		)
	end
end

-- A scoop as big as a boulder, half sunk, with a ruffled foot and sauce on top.
local function addScoop(group: Group, foot: CFrame, look: Look, index: number, size: number)
	local flavor = pick(look.Flavors, index)
	add(group, Shapes.puff("Scoop", Vector3.new(size, size * 0.96, size), foot, flavor))
	for lump = 0, 8 do
		add(
			group,
			Shapes.block(
				"Ruffle",
				Vector3.new(size * 0.34, size * 0.16, size * 0.2),
				foot
					* CFrame.Angles(0, lump * math.pi * 2 / 9, 0)
					* CFrame.new(0, size * 0.06, size * 0.5)
					* CFrame.Angles(0.3, 0, 0),
				flavor:Lerp(CREAM, 0.2)
			)
		)
	end
	add(
		group,
		Shapes.puff(
			"Sauce",
			Vector3.new(size * 0.78, size * 0.5, size * 0.78),
			foot * CFrame.new(0, size * 0.27, 0),
			look.Sauce
		)
	)
	for sprinkle = 1, 7 do
		add(
			group,
			Shapes.block(
				"Sprinkle",
				Vector3.new(0.3, 0.3, 1.1),
				foot
					* CFrame.Angles(0, sprinkle * 2.4, 0)
					* CFrame.Angles(0.25 + sprinkle % 3 * 0.22, 0, 0)
					* CFrame.new(0, size * 0.51, 0)
					* CFrame.Angles(0, sprinkle, 0),
				pick(look.Petals, sprinkle)
			)
		)
	end
end

local function addFlowers(group: Group, foot: CFrame, look: Look, index: number)
	for flower = 1, 3 do
		local tall = random:NextNumber(1.6, 3)
		local spot = foot
			* CFrame.new(random:NextNumber(-1.6, 1.6), 0, random:NextNumber(-2.6, 2.6))
			* CFrame.Angles(0, random:NextNumber(0, 6), 0)
		add(
			group,
			Shapes.block(
				"Stem",
				Vector3.new(0.2, tall, 0.2),
				spot * CFrame.new(0, tall / 2, 0),
				LEAF
			)
		)
		local face = spot * CFrame.new(0, tall, 0) * CFrame.Angles(0.5, 0, 0)
		for petal = 0, 1 do
			add(
				group,
				Shapes.block(
					"Petal",
					Vector3.new(2, 0.24, 0.8),
					face * CFrame.Angles(0, petal * math.pi / 2, 0),
					pick(look.Petals, index + flower)
				)
			)
		end
		add(group, Shapes.block("Pollen", Vector3.new(0.6, 0.44, 0.6), face, look.Glow))
	end
end

-- Warm flecks in the edges of the road, up to the castle's door.
local function addFlecks(group: Group, look: Look)
	local across = HillLayout.getRoadWidth() / 2 - (if look.IsOnSidewalk then 0.9 else 3.6)
	for distance = 8, HillLayout.RampLength - 4, FLECK_SPACING do
		for _, side in { -1, 1 } do
			local fleck = add(
				group,
				Shapes.block(
					"Fleck",
					Vector3.new(1, 0.2, 1),
					HillLayout.HillCFrame
						* CFrame.new(side * across, 0.14, -distance)
						* CFrame.Angles(0, math.pi / 4, 0),
					look.Glow:Lerp(EMBER, 0.5),
					{ Material = Enum.Material.Neon }
				)
			)
			fleck.CastShadow = false
		end
	end
end

-- The ice cream cart at the start of the road: striped, on two waffle wheels.
local function addCart(group: Group, foot: CFrame, look: Look)
	for stripe = 0, 6 do
		add(
			group,
			Shapes.block(
				"CartSide",
				Vector3.new(1.4, 3.6, 4.6),
				foot * CFrame.new((stripe - 3) * 1.4, 3, 0),
				pick(look.Stripes, stripe)
			)
		)
	end
	add(
		group,
		Shapes.block("CartTop", Vector3.new(10.6, 0.5, 5.4), foot * CFrame.new(0, 5, 0), WOOD)
	)
	add(
		group,
		Shapes.block("CartFoot", Vector3.new(10.4, 0.5, 5), foot * CFrame.new(0, 1.1, 0), WOOD)
	)
	for _, side in { -1, 1 } do
		local wheel = foot * CFrame.new(side * 3.4, 1.7, -2.8) * CFrame.Angles(math.pi / 2, 0, 0)
		add(group, Shapes.column("CartWheel", 3.4, 0.4, wheel, WAFFLE_LINE))
		add(group, Shapes.column("CartWheel", 2.5, 0.5, wheel, WAFFLE))
		add(group, Shapes.column("CartHub", 0.8, 0.7, wheel, look.Stripes[1]))
		for _, depth in { -1, 1 } do
			add(
				group,
				Shapes.column(
					"CartPost",
					0.4,
					6,
					foot * CFrame.new(side * 4.9, 8, depth * 2.3),
					WOOD
				)
			)
		end
	end
	for tub = -1, 1 do
		local spot = foot * CFrame.new(tub * 2.8, 5.4, 0)
		add(group, Shapes.column("CartTub", 2.4, 0.8, spot, CREAM))
		add(
			group,
			Shapes.puff(
				"CartScoop",
				Vector3.new(2.1, 1.8, 2.1),
				spot * CFrame.new(0, 0.5, 0),
				pick(look.Flavors, tub + 1)
			)
		)
	end
	for stripe = 0, 7 do
		local color = pick(look.Stripes, stripe)
		for _, side in { -1, 1 } do
			local slope = foot
				* CFrame.new((stripe - 3.5) * 1.5, 11.6, side * 1.75)
				* CFrame.Angles(side * 0.42, 0, 0)
			add(group, Shapes.block("CartAwning", Vector3.new(1.5, 0.3, 4), slope, color))
			add(
				group,
				Shapes.column(
					"CartAwning",
					1.5,
					0.3,
					foot
						* CFrame.new((stripe - 3.5) * 1.5, 10.8, side * 3.6)
						* CFrame.Angles(math.pi / 2, 0, 0),
					color
				)
			)
		end
	end
	addCone(group, foot * CFrame.new(0, 11.8, 0), look, 0, 0.8, false)
	local board = foot * CFrame.new(7.4, 2.2, -2.4) * CFrame.Angles(0.16, -0.2, 0)
	add(group, Shapes.block("Board", Vector3.new(4, 5, 0.3), board, WOOD))
	local slate = add(
		group,
		Shapes.block("Board", Vector3.new(3.4, 4.4, 0.4), board, Color3.fromRGB(50, 46, 52))
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = CREAM
	label.TextSize = 34
	label.TextWrapped = true
	label.Text = look.Sign
	label.Parent = gui
	gui.Parent = slate
end

local function isClear(across: number, distance: number, room: number): boolean
	return not isOverHut(across, distance, room)
		and not HillLayout.isNearTrail(across, distance, room)
end

--[[
	Whether a spot beside the road is taken by one of the boulder scoops.
]]
function Module.isNearScoop(across: number, distance: number): boolean
	local slot = math.round((distance - 10) / STEP)
	for near = slot - 1, slot + 1 do
		local spot = 10 + near * STEP
		if math.floor(spot / STEP) % 3 == 2 and math.abs(spot - distance) < SCOOP_ROOM then
			return math.abs(across) < HillLayout.getRampWidth() / 2 + SCOOP_ACROSS + SCOOP_ROOM
		end
	end
	return false
end

--[[
	Dresses the road of a map in sweets: a lit path between canes, cones, and
	scoops, which slump and melt as the castle gets near.
]]
function Module.buildAsync(group: Group, mapId: string)
	local look = LOOKS[mapId]
	if not look then
		return
	end
	addFlecks(group, look)
	for _, side in { -1, 1 } do
		local spot = Vector3.new(side * (HillLayout.BaseHalfWidth - 9), 0, 20)
		addCart(group, CFrame.lookAlong(spot, Vector3.new(-side, 0, 0.35).Unit), look)
	end
	local half = HillLayout.getRampWidth() / 2
	local across = if look.IsOnSidewalk then half - 1.6 else half + 3.4
	local height = if look.IsOnSidewalk then HillLayout.CurbHeight else -0.8
	local index = 0
	for distance = 10, HillLayout.RampLength - 12, STEP do
		for _, side in { -1, 1 } do
			index += 1
			if not isClear(side * across, distance, 2.6) then
				continue
			end
			local isBitter = distance / HillLayout.RampLength > BITTER_FROM
			local foot = CFrame.new(HillLayout.toWorld(side * across, height, distance))
			local kind = math.floor(distance / STEP) % 3
			if kind == 0 then
				local inward = foot * CFrame.Angles(0, if side > 0 then math.pi else 0, 0)
				addLantern(group, inward, look, index % 4 < 2)
			elseif kind == 1 then
				addCone(group, foot, look, index, if look.IsOnSidewalk then 0.7 else 1.5, isBitter)
			elseif not isBitter then
				addFlowers(group, foot, look, index)
			end
			if
				not look.IsOnSidewalk
				and kind == 2
				and isClear(side * (half + SCOOP_ACROSS), distance, 6)
			then
				local size = random:NextNumber(12, 16)
				local spot = HillLayout.toWorld(side * (half + SCOOP_ACROSS), 1.6, distance)
				addScoop(group, CFrame.new(spot), look, index, size)
			end
			if index % SPROUTS_PER_FRAME == 0 then
				task.wait()
				if not SceneryClientService:IsOpen(group) then
					return
				end
			end
		end
	end
end

return Module
