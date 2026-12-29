--!strict

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

export type Kind =
	"Popsicle"
	| "Sundae"
	| "Macarons"
	| "Sandwich"
	| "Shake"
	| "Split"
	| "Donut"
	| "Cupcake"
	| "Lollipop"
	| "Cake"
	| "Gumballs"
	| "SoftServe"
	| "Wafers"
	| "Pudding"

-- Three colors: the treat's body, what is on it, and an accent.
export type Colors = { Color3 }

type Treat = {
	Parent: Instance,
	Foot: CFrame,
	Scale: number,
	Colors: Colors,
}

const WAFFLE = Color3.fromRGB(222, 164, 98)
const WAFFLE_DARK = Color3.fromRGB(178, 118, 68)
const CREAM = Color3.fromRGB(255, 244, 226)
const CHERRY = Color3.fromRGB(196, 30, 52)
const COCOA = Color3.fromRGB(92, 54, 44)
const GLASS = Color3.fromRGB(214, 238, 246)
const BANANA = Color3.fromRGB(250, 218, 112)

local Module = {}

local function block(treat: Treat, size: Vector3, offset: CFrame, color: Color3): Part
	local scale = treat.Scale
	local cframe = treat.Foot * (offset.Rotation + offset.Position * scale)
	local part = Shapes.block("Treat", size * scale, cframe, color)
	part.Parent = treat.Parent
	return part
end

local function column(
	treat: Treat,
	diameter: number,
	height: number,
	offset: CFrame,
	color: Color3,
	transparency: number?
): Part
	local scale = treat.Scale
	local cframe = treat.Foot * (offset.Rotation + offset.Position * scale)
	local part = Shapes.column("Treat", diameter * scale, height * scale, cframe, color, {
		Transparency = transparency,
	})
	part.Parent = treat.Parent
	return part
end

local function cone(
	treat: Treat,
	diameter: number,
	height: number,
	offset: CFrame,
	color: Color3,
	transparency: number?
)
	local scale = treat.Scale
	local cframe = treat.Foot * (offset.Rotation + offset.Position * scale)
	Shapes.cone("Treat", diameter * scale, height * scale, cframe, color, {
		Transparency = transparency,
	}).Parent =
		treat.Parent
end

local function scoop(treat: Treat, size: number, position: Vector3, color: Color3)
	local scale = treat.Scale
	local cframe = treat.Foot * CFrame.new(position * scale)
	Shapes.puff("Treat", Vector3.new(1, 0.94, 1) * size * scale, cframe, color).Parent =
		treat.Parent
	-- The ruffled foot a scoop has where it left the spoon.
	for lump = 0, 5 do
		block(
			treat,
			Vector3.new(size * 0.46, size * 0.16, size * 0.24),
			CFrame.new(position)
				* CFrame.Angles(0, lump * math.pi / 3, 0)
				* CFrame.new(0, -size * 0.26, size * 0.4),
			color
		)
	end
end

local function cherry(treat: Treat, height: number)
	local scale = treat.Scale
	Shapes.puff(
		"Treat",
		Vector3.one * 0.95 * scale,
		treat.Foot * CFrame.new(0, height * scale, 0),
		CHERRY
	).Parent =
		treat.Parent
	block(
		treat,
		Vector3.new(0.14, 1, 0.14),
		CFrame.new(0.2, height + 0.8, 0) * CFrame.Angles(0, 0, -0.4),
		COCOA
	)
end

-- Cream piped in rings, each narrower than the last.
local function swirl(treat: Treat, width: number, from: number, tiers: number, color: Color3)
	for tier = 0, tiers - 1 do
		cone(
			treat,
			width - tier * width * 0.24,
			width * 0.5,
			CFrame.new(0, from + (tier + 0.5) * width * 0.27, 0),
			color:Lerp(CREAM, tier * 0.14)
		)
	end
end

local function buildPopsicle(treat: Treat)
	local colors = treat.Colors
	block(treat, Vector3.new(0.9, 2.4, 0.4), CFrame.new(0, 1.2, 0), WAFFLE)
	block(treat, Vector3.new(3.8, 2.4, 1.5), CFrame.new(0, 3.4, 0), colors[1])
	block(treat, Vector3.new(3.8, 2, 1.52), CFrame.new(0, 5.6, 0), colors[2])
	column(treat, 3.8, 1.54, CFrame.new(0, 6.6, 0) * CFrame.Angles(math.pi / 2, 0, 0), colors[2])
	for _, x in { -0.9, 0.9 } do
		block(treat, Vector3.new(0.5, 3.8, 0.24), CFrame.new(x, 4.9, -0.8), colors[3])
	end
	block(treat, Vector3.new(0.6, 0.9, 0.8), CFrame.new(-1.2, 1.9, 0), colors[1])
	block(treat, Vector3.new(0.5, 0.5, 0.7), CFrame.new(1.3, 2, 0), colors[1])
end

local function buildSundae(treat: Treat)
	local colors = treat.Colors
	column(treat, 2.8, 0.4, CFrame.new(0, 0.2, 0), GLASS, 0.25)
	column(treat, 0.7, 1.4, CFrame.new(0, 1, 0), GLASS, 0.25)
	cone(treat, 4.8, 4, CFrame.new(0, 2.9, 0) * CFrame.Angles(math.pi, 0, 0), GLASS, 0.35)
	cone(treat, 4, 3.2, CFrame.new(0, 3, 0) * CFrame.Angles(math.pi, 0, 0), colors[3])
	column(treat, 5, 0.4, CFrame.new(0, 4.9, 0), GLASS)
	scoop(treat, 2.7, Vector3.new(-1, 5.9, 0), colors[1])
	scoop(treat, 2.7, Vector3.new(1.1, 5.9, 0.2), colors[2])
	scoop(treat, 2.5, Vector3.new(0, 7.5, 0), colors[1]:Lerp(CREAM, 0.4))
	cone(treat, 2.5, 1.2, CFrame.new(0, 8.6, 0), colors[3])
	block(
		treat,
		Vector3.new(0.5, 4, 0.5),
		CFrame.new(1.7, 8, 0.7) * CFrame.Angles(0.1, 0.3, -0.35),
		WAFFLE
	)
	cherry(treat, 9.4)
end

local function buildMacarons(treat: Treat)
	local colors = treat.Colors
	for layer = 0, 3 do
		local color = colors[layer % 3 + 1]
		local spot =
			CFrame.new(math.sin(layer * 2.3) * 0.35, layer * 2, math.cos(layer * 2.3) * 0.3)
		column(treat, 4, 0.7, spot * CFrame.new(0, 0.35, 0), color)
		column(treat, 4.3, 0.24, spot * CFrame.new(0, 0.74, 0), color:Lerp(CREAM, 0.35))
		column(treat, 3.7, 0.36, spot * CFrame.new(0, 1, 0), CREAM)
		column(treat, 4.3, 0.24, spot * CFrame.new(0, 1.26, 0), color:Lerp(CREAM, 0.35))
		column(treat, 4, 0.5, spot * CFrame.new(0, 1.6, 0), color)
	end
	cherry(treat, 8.3)
end

local function buildSandwich(treat: Treat)
	local colors = treat.Colors
	local lean = CFrame.new(0, 3.7, 0) * CFrame.Angles(0, 0, 0.16)
	for layer = -1, 1 do
		block(
			treat,
			Vector3.new(4, 7, 0.8),
			lean * CFrame.new(0, 0, layer * 0.8),
			if layer == 0 then colors[1] else COCOA
		)
	end
	block(treat, Vector3.new(4.2, 2.2, 0.76), lean * CFrame.new(0, 1.2, 0), colors[2])
	for row = -2, 2 do
		for _, x in { -1.1, 0, 1.1 } do
			block(
				treat,
				Vector3.new(0.4, 0.4, 0.14),
				lean * CFrame.new(x, row * 1.3, -1.22),
				colors[3]
			)
		end
	end
	column(treat, 4.6, 0.3, CFrame.new(0, 0.15, 0), colors[1])
end

local function buildShake(treat: Treat)
	local colors = treat.Colors
	for ring = 0, 4 do
		column(
			treat,
			2.7 + ring * 0.3,
			1.05,
			CFrame.new(0, 0.5 + ring, 0),
			if ring % 2 == 0 then colors[1] else colors[2]
		)
	end
	column(treat, 4.5, 0.4, CFrame.new(0, 5.2, 0), CREAM)
	swirl(treat, 3.9, 5.2, 3, CREAM)
	for ring = 0, 4 do
		column(
			treat,
			0.6,
			0.95,
			CFrame.new(1, 6, 0.6) * CFrame.Angles(0, 0, -0.22) * CFrame.new(0, ring * 0.9, 0),
			if ring % 2 == 0 then colors[3] else CREAM
		)
	end
	cherry(treat, 9)
end

local function buildSplit(treat: Treat)
	local colors = treat.Colors
	column(treat, 2.6, 0.4, CFrame.new(0, 0.2, 0), GLASS)
	column(treat, 0.9, 1.6, CFrame.new(0, 1.1, 0), GLASS)
	block(treat, Vector3.new(6.6, 1.3, 3), CFrame.new(0, 2.4, 0), GLASS)
	for _, side in { -1, 1 } do
		for bend = -1, 1 do
			block(
				treat,
				Vector3.new(2.9, 1.1, 0.9),
				CFrame.new(bend * 2.5, 3.3 + math.abs(bend) * 0.45, side * 1.4)
					* CFrame.Angles(0, 0, bend * 0.36),
				BANANA
			)
		end
	end
	for index, x in { -1.9, 0, 1.9 } do
		scoop(treat, 2.3, Vector3.new(x, 4.2, 0), colors[index])
		cone(treat, 2.1, 1.1, CFrame.new(x, 5.3, 0), if index == 2 then COCOA else CREAM)
	end
	cherry(treat, 6.1)
end

local function buildDonut(treat: Treat)
	local colors = treat.Colors
	const PIECES = 12
	const RADIUS = 2.5
	column(treat, 2.6, 0.5, CFrame.new(0, 0.25, 0), CREAM)
	for piece = 1, PIECES do
		local spot = CFrame.new(0, 3.9, 0)
			* CFrame.Angles(0, 0, piece * math.pi * 2 / PIECES)
			* CFrame.new(RADIUS, 0, 0)
		block(treat, Vector3.new(1.9, 1.7, 1.5), spot * CFrame.new(0, 0, 0.35), WAFFLE)
		block(treat, Vector3.new(1.66, 1.66, 0.8), spot * CFrame.new(0, 0, -0.6), colors[1])
		block(
			treat,
			Vector3.new(0.22, 0.75, 0.2),
			spot * CFrame.new((piece % 3 - 1) * 0.45, 0, -1.06) * CFrame.Angles(0, 0, piece * 1.7),
			colors[piece % 2 + 2]
		)
	end
end

local function buildCupcake(treat: Treat)
	local colors = treat.Colors
	for rib = 0, 9 do
		block(
			treat,
			Vector3.new(1.3, 3, 0.7),
			CFrame.Angles(0, rib * math.pi / 5, 0)
				* CFrame.new(0, 1.5, 1.6)
				* CFrame.Angles(0.16, 0, 0),
			if rib % 2 == 0 then colors[2] else CREAM
		)
	end
	column(treat, 3.4, 2.8, CFrame.new(0, 1.5, 0), colors[2])
	swirl(treat, 5, 2.9, 4, colors[1])
	for sprinkle = 1, 8 do
		block(
			treat,
			Vector3.new(0.2, 0.2, 0.7),
			CFrame.Angles(0, sprinkle * 2.4, 0)
				* CFrame.new(0, 3.5 + sprinkle % 3 * 1.2, 1.8 - sprinkle % 3 * 0.5)
				* CFrame.Angles(0.8, sprinkle, 0),
			colors[3]
		)
	end
	cherry(treat, 8.4)
end

local function buildLollipop(treat: Treat)
	local colors = treat.Colors
	column(treat, 0.5, 4.6, CFrame.new(0, 2.3, 0), CREAM)
	local face = CFrame.new(0, 6.2, 0) * CFrame.Angles(math.pi / 2, 0, 0)
	for ring = 0, 4 do
		column(treat, 4.8 - ring, 0.7 + ring * 0.12, face, colors[ring % 3 + 1])
	end
	for _, side in { -1, 1 } do
		block(
			treat,
			Vector3.new(1.7, 1, 0.3),
			CFrame.new(side * 0.85, 3.7, -0.3) * CFrame.Angles(0, 0, side * 0.45),
			colors[1]
		)
	end
end

local function buildCake(treat: Treat)
	local colors = treat.Colors
	column(treat, 6, 0.3, CFrame.new(0, 0.15, 0), CREAM)
	for tier = 0, 2 do
		local width = 5 - tier * 1.4
		local foot = CFrame.new(0, 0.3 + tier * 2.3, 0)
		column(treat, width, 1, foot * CFrame.new(0, 0.5, 0), colors[1])
		column(treat, width - 0.1, 0.3, foot * CFrame.new(0, 1.1, 0), colors[3])
		column(treat, width, 0.9, foot * CFrame.new(0, 1.65, 0), colors[1])
		column(treat, width + 0.3, 0.4, foot * CFrame.new(0, 2.2, 0), colors[2])
		for drip = 0, 7 do
			local length = 0.5 + drip * 0.618 % 1 * 0.8
			block(
				treat,
				Vector3.new(width * 0.2, length, 0.2),
				foot
					* CFrame.Angles(0, drip * math.pi / 4, 0)
					* CFrame.new(0, 2.1 - length / 2, width / 2 + 0.05),
				colors[2]
			)
		end
	end
	cherry(treat, 7.6)
end

local function buildGumballs(treat: Treat)
	local colors = treat.Colors
	column(treat, 3.6, 0.6, CFrame.new(0, 0.3, 0), colors[1])
	column(treat, 2.8, 2.6, CFrame.new(0, 1.8, 0), colors[1])
	block(treat, Vector3.new(1.3, 1.3, 0.5), CFrame.new(0, 1.8, -1.35), CREAM)
	block(treat, Vector3.new(0.3, 1, 0.3), CFrame.new(0, 1.8, -1.7), COCOA)
	column(treat, 3.5, 0.5, CFrame.new(0, 3.3, 0), colors[1])
	for ball = 0, 13 do
		local layer = ball // 5
		local angle = ball * 2.4
		local reach = 1.2 - layer * 0.25
		local scale = treat.Scale
		Shapes.puff(
			"Treat",
			Vector3.one * 1.15 * scale,
			treat.Foot
				* CFrame.new(
					math.cos(angle) * reach * scale,
					(4.3 + layer * 0.9) * scale,
					math.sin(angle) * reach * scale
				),
			colors[ball % 3 + 1]:Lerp(CREAM, ball % 2 * 0.3)
		).Parent =
			treat.Parent
	end
	Shapes.puff(
		"Treat",
		Vector3.one * 4.4 * treat.Scale,
		treat.Foot * CFrame.new(0, 5.5 * treat.Scale, 0),
		GLASS,
		{ Transparency = 0.7 }
	).Parent =
		treat.Parent
	column(treat, 2.6, 0.5, CFrame.new(0, 7.7, 0), colors[1])
	column(treat, 1, 0.6, CFrame.new(0, 8.2, 0), colors[2])
end

local function buildSoftServe(treat: Treat)
	local colors = treat.Colors
	cone(treat, 3.8, 5.4, CFrame.new(0, 2.6, 0) * CFrame.Angles(math.pi, 0, 0), WAFFLE)
	for ring = 0, 2 do
		column(treat, 1.7 + ring * 0.9, 0.22, CFrame.new(0, 2.4 + ring * 1.3, 0), WAFFLE_DARK)
	end
	column(treat, 4.2, 0.5, CFrame.new(0, 5.4, 0), WAFFLE)
	swirl(treat, 4.6, 5.5, 4, colors[1])
	for drip = 0, 4 do
		local length = 0.8 + drip * 0.618 % 1 * 1.1
		block(
			treat,
			Vector3.new(0.7, length, 0.3),
			CFrame.Angles(0, drip * math.pi * 2 / 5, 0) * CFrame.new(0, 5.6 - length / 2, 2.1),
			colors[2]
		)
	end
	block(
		treat,
		Vector3.new(0.8, 3, 0.5),
		CFrame.new(1.2, 8.4, 0.4) * CFrame.Angles(0, 0.4, -0.35),
		COCOA
	)
end

local function buildWafers(treat: Treat)
	local colors = treat.Colors
	column(treat, 3.4, 3.4, CFrame.new(0, 1.7, 0), colors[1])
	column(treat, 3.8, 0.5, CFrame.new(0, 3.4, 0), colors[2])
	column(treat, 3.8, 0.4, CFrame.new(0, 0.2, 0), colors[2])
	for roll = 0, 4 do
		local lean = CFrame.new(0, 2.6, 0)
			* CFrame.Angles(0, roll * math.pi * 2 / 5, 0)
			* CFrame.Angles(0.2, 0, 0)
			* CFrame.new(0, 0, 0.8)
		for band = 0, 3 do
			column(
				treat,
				0.95,
				1.3,
				lean * CFrame.new(0, 1.2 + band * 1.3 + roll % 2 * 0.5, 0),
				if band % 2 == 0 then WAFFLE else colors[3]
			)
		end
	end
end

local function buildPudding(treat: Treat)
	local colors = treat.Colors
	column(treat, 6.2, 0.4, CFrame.new(0, 0.2, 0), CREAM)
	for ring = 0, 4 do
		column(treat, 5 - ring * 0.42, 1.02, CFrame.new(0, 0.9 + ring, 0), colors[1])
	end
	column(treat, 3.5, 0.5, CFrame.new(0, 5.6, 0), colors[2])
	for drip = 0, 6 do
		local length = 1 + drip * 0.618 % 1 * 1.6
		block(
			treat,
			Vector3.new(0.85, length, 0.4),
			CFrame.Angles(0, drip * math.pi * 2 / 7, 0)
				* CFrame.new(0, 5.6, 1.75)
				* CFrame.Angles(-0.2, 0, 0)
				* CFrame.new(0, -length / 2, 0),
			colors[2]
		)
	end
	swirl(treat, 2.4, 5.8, 3, colors[3])
	cherry(treat, 8)
end

const BUILDERS: { [Kind]: (treat: Treat) -> () } = {
	Popsicle = buildPopsicle,
	Sundae = buildSundae,
	Macarons = buildMacarons,
	Sandwich = buildSandwich,
	Shake = buildShake,
	Split = buildSplit,
	Donut = buildDonut,
	Cupcake = buildCupcake,
	Lollipop = buildLollipop,
	Cake = buildCake,
	Gumballs = buildGumballs,
	SoftServe = buildSoftServe,
	Wafers = buildWafers,
	Pudding = buildPudding,
}

--[[
	Builds a treat about 8 studs tall at a scale of 1, facing the way its foot
	looks. Nothing in it collides.
]]
function Module.build(parent: Instance, foot: CFrame, scale: number, kind: Kind, colors: Colors)
	assert(#colors == 3, "A treat takes three colors")
	BUILDERS[kind]({ Parent = parent, Foot = foot, Scale = scale, Colors = colors })
end

return Module
