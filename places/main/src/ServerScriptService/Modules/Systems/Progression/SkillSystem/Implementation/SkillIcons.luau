--!strict

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const CREAM = Color3.fromRGB(255, 248, 230)
const WHITE = Color3.fromRGB(255, 255, 255)
const DARK = Color3.fromRGB(58, 44, 62)
const GRAY = Color3.fromRGB(176, 182, 200)
const RED = Color3.fromRGB(232, 66, 74)
const GOLD = Color3.fromRGB(255, 208, 70)
const ORANGE = Color3.fromRGB(255, 142, 50)
const BLUE = Color3.fromRGB(94, 170, 240)
const PINK = Color3.fromRGB(255, 176, 190)
const BROWN = Color3.fromRGB(110, 70, 46)
const TAN = Color3.fromRGB(240, 190, 140)

const FIELD_OF_VIEW = 20
const VIEW_DIRECTION = Vector3.new(0.22, 0.18, 1).Unit

local Module = {}

local function at(x: number, y: number, z: number?, turn: number?): CFrame
	return CFrame.new(x, y, z or 0) * CFrame.Angles(0, 0, math.rad(turn or 0))
end

local function block(model: Model, size: Vector3, cframe: CFrame, color: Color3)
	Shapes.block("Piece", size, cframe, color).Parent = model
end

local function puff(model: Model, size: Vector3, cframe: CFrame, color: Color3)
	Shapes.puff("Piece", size, cframe, color).Parent = model
end

-- A coin that faces the camera.
local function disc(model: Model, diameter: number, depth: number, cframe: CFrame, color: Color3)
	Shapes.column("Piece", diameter, depth, cframe * CFrame.Angles(math.rad(90), 0, 0), color).Parent =
		model
end

-- Part of a circle made of short blocks, from one angle to another in degrees.
local function arc(
	model: Model,
	radius: number,
	thickness: Vector2,
	from: number,
	to: number,
	center: CFrame,
	color: Color3
)
	local count = math.max(math.ceil(math.abs(to - from) / 18), 2)
	local step = (to - from) / count
	local length = 2 * math.pi * radius * math.abs(step) / 360 * 1.14
	for index = 1, count do
		local angle = math.rad(from + step * (index - 0.5))
		local spot = center * CFrame.Angles(0, 0, angle) * CFrame.new(radius, 0, 0)
		block(model, Vector3.new(thickness.X, length, thickness.Y), spot, color)
	end
end

-- A triangle that points up before its own turn, made of two wedges.
local function triangle(model: Model, width: number, height: number, cframe: CFrame, color: Color3)
	for _, side in { -1, 1 } do
		local wedge = Shapes.wedge(
			"Piece",
			Vector3.new(0.7, height, width / 2),
			cframe * CFrame.new(side * width / 4, 0, 0) * CFrame.Angles(0, math.rad(-90 * side), 0),
			color
		)
		wedge.Parent = model
	end
end

local function chevron(model: Model, y: number, width: number, color: Color3)
	for _, side in { -1, 1 } do
		block(
			model,
			Vector3.new(width, 0.75, 0.8),
			at(side * width * 0.34, y, 0, side * -38),
			color
		)
	end
end

local function shoe(model: Model, base: CFrame, color: Color3)
	block(model, Vector3.new(3, 0.45, 1.4), base * at(0, -1), CREAM)
	block(model, Vector3.new(1.7, 0.95, 1.2), base * at(-0.6, -0.35), color)
	block(model, Vector3.new(1.1, 1.1, 1.15), base * at(-0.9, 0.45), color)
	puff(model, Vector3.new(1.7, 1.1, 1.3), base * at(0.75, -0.55), color)
	for index = 0, 1 do
		block(
			model,
			Vector3.new(0.18, 0.7, 1.3),
			base * at(0.05 + index * 0.42, -0.1, 0, 35),
			WHITE
		)
	end
end

local function banana(model: Model, center: CFrame, color: Color3)
	arc(model, 1.7, Vector2.new(0.85, 0.85), 200, 325, center, color)
	block(model, Vector3.new(0.5, 0.4, 0.5), center * at(-1.62, -0.35, 0, 15), BROWN)
	block(model, Vector3.new(0.45, 0.6, 0.45), center * at(1.52, -0.72, 0, -35), BROWN)
end

local builders: { [string]: (model: Model) -> () } = {
	QuickFeet = function(model)
		shoe(model, at(0.35, -0.3, 0, 8), RED)
		for index = 0, 2 do
			block(
				model,
				Vector3.new(1.9 - index * 0.42, 0.42, 0.4),
				at(-1.35 - index * 0.06, 0.95 - index * 0.52, 0.75, -28 + index * 14),
				WHITE
			)
		end
	end,
	HighJump = function(model)
		block(model, Vector3.new(0.45, 3, 0.45), at(0, 0.45), RED)
		block(model, Vector3.new(2.3, 0.45, 0.45), at(0, 1.8), CREAM)
		for _, side in { -1, 1 } do
			block(model, Vector3.new(0.6, 0.62, 0.62), at(side * 1.15, 1.8), DARK)
			block(model, Vector3.new(0.9, 0.32, 0.7), at(side * 0.6, -0.55), GOLD)
		end
		for index = 0, 2 do
			block(
				model,
				Vector3.new(1.35, 0.24, 0.9),
				at(0, -1.05 - index * 0.42, 0, if index % 2 == 0 then 13 else -13),
				GRAY
			)
		end
		puff(model, Vector3.new(0.9, 0.6, 0.9), at(0, -2.3), DARK)
	end,
	BananaBag = function(model)
		banana(model, at(0.35, 1.5, -0.6, 14), Color3.fromRGB(240, 178, 40))
		banana(model, at(-0.1, 0.75, 0.3, -6), GOLD)
	end,
	QuickRecovery = function(model)
		for index, turn in { 45, -45 } do
			local base = at(0, 0, index * 0.35, turn)
			block(model, Vector3.new(3.2, 1.15, 0.35), base, TAN)
			for _, side in { -1, 1 } do
				disc(model, 1.15, 0.35, base * at(side * 1.6, 0), TAN)
			end
			block(model, Vector3.new(1.1, 1.15, 0.45), base, CREAM)
		end
		for _, x in { -0.25, 0.25 } do
			for _, y in { -0.25, 0.25 } do
				disc(model, 0.2, 0.2, at(x, y, 1), DARK)
			end
		end
	end,
	SecondWind = function(model)
		block(model, Vector3.new(2, 2, 0.8), at(0, -0.25, 0, 45), RED)
		for _, side in { -1, 1 } do
			disc(model, 2, 0.8, at(side * 0.71, 0.46), RED)
		end
		block(model, Vector3.new(1.7, 0.55, 0.4), at(0, 0.05, 0.5), WHITE)
		block(model, Vector3.new(0.55, 1.7, 0.4), at(0, 0.05, 0.5), WHITE)
	end,
	BigPush = function(model)
		block(model, Vector3.new(1.9, 1.7, 0.7), at(-0.1, -0.7), WHITE)
		for index = 0, 3 do
			local height = if index == 0 or index == 3 then 1.2 else 1.55
			block(
				model,
				Vector3.new(0.42, height, 0.6),
				at(-0.82 + index * 0.49, 0.1 + height / 2, 0, 6 - index * 4),
				WHITE
			)
		end
		block(model, Vector3.new(0.48, 1.3, 0.6), at(1.15, -0.45, 0, -40), WHITE)
		block(model, Vector3.new(1.6, 0.6, 0.85), at(-0.1, -1.75), RED)
		for _, side in { -1, 1 } do
			block(model, Vector3.new(0.28, 0.95, 0.4), at(side * 1.85, 1.15, 0, side * -40), GOLD)
			block(model, Vector3.new(0.28, 0.8, 0.4), at(side * 2.1, 0.1, 0, side * -78), GOLD)
		end
	end,
	VehicleControl = function(model)
		arc(model, 1.7, Vector2.new(0.55, 0.6), 0, 360, CFrame.identity, DARK)
		for _, angle in { 0, 180, 270 } do
			block(
				model,
				Vector3.new(1.5, 0.5, 0.35),
				CFrame.Angles(0, 0, math.rad(angle)) * CFrame.new(0.85, 0, 0),
				CREAM
			)
		end
		disc(model, 1.15, 0.6, at(0, 0, 0.1), RED)
	end,
	WeightReduction = function(model)
		local base = at(0, 0, 0, -32)
		for index = 0, 7 do
			local height = -1.15 + index * 0.4
			local width = 0.85 * math.sin(math.rad(38 + index * 17))
			for _, side in { -1, 1 } do
				block(
					model,
					Vector3.new(width, 0.5, 0.3),
					base * at(side * width * 0.42, height, 0, side * 32),
					if index % 3 == 2 then BLUE else WHITE
				)
			end
		end
		block(model, Vector3.new(0.2, 4.2, 0.45), base * at(0, -0.3), CREAM)
	end,
	Turning = function(model)
		arc(model, 1.35, Vector2.new(0.75, 0.7), -60, 190, at(0, -0.2), CREAM)
		triangle(model, 1.9, 1.35, at(-1.35, -0.95, 0, 188), GOLD)
	end,
	Traction = function(model)
		local base = CFrame.Angles(0, math.rad(32), 0)
		disc(model, 3.5, 1.3, base, DARK)
		for index = 0, 13 do
			block(
				model,
				Vector3.new(0.45, 0.42, 1.36),
				base * CFrame.Angles(0, 0, math.rad(index * 360 / 14)) * CFrame.new(1.75, 0, 0),
				DARK
			)
		end
		disc(model, 2, 1.4, base, CREAM)
		disc(model, 0.8, 1.55, base, RED)
	end,
	Suspension = function(model)
		block(model, Vector3.new(2.5, 0.42, 1.4), at(0, 1.75), DARK)
		block(model, Vector3.new(2.5, 0.42, 1.4), at(0, -1.75), DARK)
		block(model, Vector3.new(0.5, 3.2, 0.5), at(0, 0), GRAY)
		for index = 0, 4 do
			block(
				model,
				Vector3.new(2.1, 0.42, 1.2),
				at(0, 1.2 - index * 0.6, 0, 13),
				if index % 2 == 0 then GOLD else ORANGE
			)
		end
	end,
	Turbo = function(model)
		chevron(model, 1.1, 1.9, GOLD)
		chevron(model, 0, 1.9, ORANGE)
		chevron(model, -1.1, 1.9, RED)
	end,
}

--[[
	Draws a skill's icon as a little toy. Returns the view for the caller to
	place.
]]
function Module.addIcon(id: string, parent: Instance): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.Name = "Icon"
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(205, 200, 212)
	view.LightColor = PINK:Lerp(WHITE, 0.8)
	view.LightDirection = Vector3.new(0.4, -1, -0.8)
	local model = Instance.new("Model")
	local build = builders[id]
	if build then
		build(model)
	end
	model.Parent = view
	local center, size = model:GetBoundingBox()
	local reach = math.max(size.X, size.Y) / 2 / math.tan(math.rad(FIELD_OF_VIEW / 2))
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.CFrame = CFrame.lookAt(center.Position + VIEW_DIRECTION * reach * 1.12, center.Position)
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
	return view
end

return Module
