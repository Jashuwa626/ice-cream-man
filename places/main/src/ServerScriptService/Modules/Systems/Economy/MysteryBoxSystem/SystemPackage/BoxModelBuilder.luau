--!strict

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

export type Piece = { Part: Part, Offset: CFrame, IsLid: boolean }
export type Box = { Model: Model, Pieces: { Piece }, Glow: Part }

const SIZE = 3
const WALL = 0.2
const EDGE = 0.27
const PIXEL = 0.25
const YELLOW = Color3.fromRGB(255, 200, 48)
const AMBER = Color3.fromRGB(224, 142, 26)
const RIVET = Color3.fromRGB(255, 236, 150)
const INSIDE = Color3.fromRGB(150, 88, 24)
const WHITE = Color3.fromRGB(255, 252, 240)
const SHADOW = Color3.fromRGB(150, 88, 24)
const GLOW = Color3.fromRGB(255, 226, 120)

-- The question mark in square pixels: row, first column, and length of each run.
const MARK = {
	{ 0, 1, 3 },
	{ 1, 0, 2 },
	{ 1, 3, 2 },
	{ 2, 3, 2 },
	{ 3, 2, 2 },
	{ 4, 2, 1 },
	{ 6, 2, 1 },
}

local Module = {}

Module.Size = SIZE

-- A face is drawn around the middle of its outside, with -Z pointing out.
local function addFace(box: Box, face: CFrame, isLid: boolean)
	local function add(x: number, y: number, z: number, size: Vector3, color: Color3)
		local part = Shapes.block("BoxPiece", size, CFrame.identity, color)
		part.Parent = box.Model
		table.insert(box.Pieces, {
			Part = part,
			Offset = face * CFrame.new(x, y, z),
			IsLid = isLid,
		})
	end
	add(0, 0, WALL / 2, Vector3.new(SIZE - 0.02, SIZE - 0.02, WALL), YELLOW)
	add(0, 0, WALL + 0.02, Vector3.new(SIZE - WALL * 2, SIZE - WALL * 2, 0.04), INSIDE)
	local rim = SIZE / 2 - EDGE / 2
	for _, side in { -1, 1 } do
		add(side * rim, 0, 0, Vector3.new(EDGE, SIZE + 0.06, 0.1), AMBER)
		add(0, side * rim, 0, Vector3.new(SIZE + 0.06, EDGE, 0.1), AMBER)
		for _, height in { -1, 1 } do
			local corner = rim - EDGE - 0.08
			add(side * corner, height * corner, 0, Vector3.new(0.2, 0.2, 0.08), RIVET)
		end
	end
	for _, run in MARK do
		local row, column, length = run[1], run[2], run[3]
		-- Seen from outside, the face's X runs to the left.
		local x = -(column + (length - 1) / 2 - 2) * PIXEL
		local y = (3 - row) * PIXEL
		local size = Vector3.new(length * PIXEL, PIXEL, 0.1)
		add(x, y, -0.02, size, WHITE)
		add(x - 0.08, y - 0.08, 0, size, SHADOW)
	end
end

--[[
	Builds a closed box with a question mark on every side, standing on the spot
	its pieces' offsets start from. Its lid opens toward -Z.
]]
function Module.build(): Box
	local model = Instance.new("Model")
	model.Name = "LuckyBox"
	local glow = Shapes.block(
		"Glow",
		Vector3.new(SIZE - 0.6, 0.1, SIZE - 0.6),
		CFrame.identity,
		GLOW,
		{ Material = Enum.Material.Neon }
	)
	glow.Parent = model
	local box: Box = {
		Model = model,
		Pieces = { { Part = glow, Offset = CFrame.new(0, WALL + 0.12, 0), IsLid = false } },
		Glow = glow,
	}
	local middle = CFrame.new(0, SIZE / 2, 0)
	for turn = 0, 3 do
		local face = middle * CFrame.Angles(0, turn * math.pi / 2, 0)
		addFace(box, face * CFrame.new(0, 0, -SIZE / 2), false)
	end
	for _, side in { -1, 1 } do
		local face = middle * CFrame.Angles(side * math.pi / 2, 0, 0)
		addFace(box, face * CFrame.new(0, 0, -SIZE / 2), side == 1)
	end
	return box
end

--[[
	Moves a box to a spot on the floor with its lid open by an angle.
]]
function Module.place(box: Box, spot: CFrame, lidAngle: number)
	local hinge = CFrame.new(0, SIZE, -SIZE / 2)
	local lid = hinge * CFrame.Angles(-lidAngle, 0, 0) * hinge:Inverse()
	for _, piece in box.Pieces do
		piece.Part.CFrame = spot * (if piece.IsLid then lid * piece.Offset else piece.Offset)
	end
end

return Module
