--!strict

const HillLayout = require("./HillLayout")
const HillTypes = require("./HillTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")

type HillTheme = HillTypes.HillTheme

const DOOR_SPRING_HEIGHT = 5.5
const WHITE = Color3.fromRGB(226, 220, 206)

local Module = {}

-- A surf shack's flat roof with boards and a parasol on top.
local function addShackRoof(
	parent: Instance,
	front: CFrame,
	roof: CFrame,
	wallTop: number,
	accent: Color3,
	theme: HillTheme
)
	local length = HillLayout.CubbyHalfLength * 2
	Trim.cornice(parent, front, length, wallTop, theme.Door.Color)
	Trim.awning(parent, front, Vector2.new(0, wallTop - 0.4), length, { accent, WHITE })
	for index, color in { theme.HutScoops[1], theme.Door.Color, theme.HutScoops[2] } do
		local board = roof * CFrame.new(1, 5, index * 2.8 - 8) * CFrame.Angles(0, 0, math.rad(8))
		Shapes.block("Surfboard", Vector3.new(0.4, 9.5, 2.2), board, color).Parent = parent
		Shapes.block("Stripe", Vector3.new(0.5, 9.5, 0.4), board, WHITE).Parent = parent
	end
	local pole = roof * CFrame.new(0, 3.6, 4)
	Shapes.column("Pole", 0.4, 7, pole, WHITE).Parent = parent
	Shapes.cone("Parasol", 9, 2.2, pole * CFrame.new(0, 3.8, 0), accent).Parent = parent
end

-- A painted lady in small: a gable with a sunburst, and a square post on each corner.
local function addVictorianRoof(
	parent: Instance,
	front: CFrame,
	wallTop: number,
	accent: Color3,
	theme: HillTheme
)
	local length = HillLayout.CubbyHalfLength * 2
	local trim = theme.Door.Color
	Trim.cornice(parent, front, length, wallTop, trim)
	Trim.awning(parent, front, Vector2.new(0, wallTop - 0.4), length, { accent, WHITE })
	Trim.gable(
		parent,
		front,
		Vector3.new(length - 2, 7.5, HillLayout.CubbyDepth),
		wallTop + 2.2,
		accent,
		trim
	)
	for ray = 1, 7 do
		local angle = math.pi * ray / 8
		Shapes.block(
			"Sunburst",
			Vector3.new(2.6, 0.4, 0.4),
			front
				* CFrame.new(math.cos(angle) * 1.7, wallTop + 3.4 + math.sin(angle) * 1.7, -0.3)
				* CFrame.Angles(0, 0, angle),
			trim
		).Parent =
			parent
	end
	for _, side in { -1, 1 } do
		local corner = front * CFrame.new(side * (length / 2 - 0.4), wallTop + 3, 0)
		Shapes.block("Finial", Vector3.new(1, 2.4, 1), corner, trim).Parent = parent
		Shapes.block(
			"FinialCap",
			Vector3.new(1.5, 0.4, 1.5),
			corner * CFrame.new(0, 1.3, 0),
			accent
		).Parent =
			parent
	end
end

--[[
	Dresses a hut: an arched doorway, moldings, and a roof in the map's style.
	The front is at the foot of the doorway, looking out at the road.
]]
function Module.dress(
	parent: Instance,
	front: CFrame,
	wallTop: number,
	index: number,
	theme: HillTheme
)
	local wall = theme.HutWalls[(index - 1) % #theme.HutWalls + 1]
	local accent = theme.HutScoops[(index - 1) % #theme.HutScoops + 1]
	local trim = theme.Door.Color
	local length = HillLayout.CubbyHalfLength * 2
	Trim.arch(parent, front, {
		Width = HillLayout.DoorWidth,
		SpringHeight = DOOR_SPRING_HEIGHT,
		WallTop = wallTop,
		Depth = 2,
		WallColor = wall,
		TrimColor = trim,
	})

	local sideWidth = (length - HillLayout.DoorWidth) / 2 - 1
	for _, side in { -1, 1 } do
		local x = side * (length / 2 - sideWidth / 2)
		Trim.strip(parent, front, Vector2.new(x, 0.8), Vector3.new(sideWidth, 1.6, 0.4), accent)
		Trim.strip(parent, front, Vector2.new(x, 1.75), Vector3.new(sideWidth, 0.35, 0.6), trim)
		Shapes.block(
			"HutCorner",
			Vector3.new(1.2, wallTop, 1.2),
			front * CFrame.new(side * length / 2, wallTop / 2, 0.2),
			trim
		).Parent =
			parent
	end

	local roof = front
		* CFrame.new(0, wallTop, HillLayout.CubbyDepth / 2)
		* CFrame.Angles(0, math.rad(90), 0)
	if theme.Style == "City" then
		addVictorianRoof(parent, front, wallTop, accent, theme)
	else
		addShackRoof(parent, front, roof, wallTop, accent, theme)
	end
end

return Module
