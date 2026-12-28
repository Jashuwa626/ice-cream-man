--!strict

const ModelPicture = require("./ModelPicture")
const Shapes = require("./Shapes")

-- Straight on and a little from above, so an icon reads as a flat sign with depth.
const VIEW_DIRECTION = Vector3.new(0.22, 0.18, 1).Unit

local Module = {}

function Module.at(x: number, y: number, z: number?, turn: number?): CFrame
	return CFrame.new(x, y, z or 0) * CFrame.Angles(0, 0, math.rad(turn or 0))
end

function Module.block(model: Model, size: Vector3, cframe: CFrame, color: Color3)
	Shapes.block("Piece", size, cframe, color).Parent = model
end

function Module.puff(model: Model, size: Vector3, cframe: CFrame, color: Color3)
	Shapes.puff("Piece", size, cframe, color).Parent = model
end

-- A coin that faces the camera.
function Module.disc(model: Model, diameter: number, depth: number, cframe: CFrame, color: Color3)
	Shapes.column("Piece", diameter, depth, cframe * CFrame.Angles(math.rad(90), 0, 0), color).Parent =
		model
end

-- Part of a circle made of short blocks, from one angle to another in degrees.
function Module.arc(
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
		Module.block(model, Vector3.new(thickness.X, length, thickness.Y), spot, color)
	end
end

-- A triangle that points up before its own turn, made of two wedges.
function Module.triangle(model: Model, width: number, height: number, cframe: CFrame, color: Color3)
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

function Module.chevron(model: Model, y: number, width: number, color: Color3)
	for _, side in { -1, 1 } do
		Module.block(
			model,
			Vector3.new(width, 0.75, 0.8),
			Module.at(side * width * 0.34, y, 0, side * -38),
			color
		)
	end
end

--[[
	Draws an icon out of whatever build puts in its model. Returns the view for
	the caller to place.
]]
function Module.addIcon(build: (model: Model) -> (), parent: Instance): ViewportFrame
	local model = Instance.new("Model")
	build(model)
	local view = ModelPicture.add(model, VIEW_DIRECTION, 1.12, parent)
	view.Name = "Icon"
	return view
end

return Module
