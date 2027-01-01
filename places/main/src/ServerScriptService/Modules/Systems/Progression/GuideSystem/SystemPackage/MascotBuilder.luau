--!strict

const Eyes = require("@game/ServerScriptService/Modules/Utilities/Eyes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const WAFFLE = Color3.fromRGB(230, 170, 98)
const WAFFLE_DARK = Color3.fromRGB(190, 122, 62)
const PINK = Color3.fromRGB(255, 166, 190)
const CREAM = Color3.fromRGB(255, 246, 226)
const RED = Color3.fromRGB(222, 62, 74)
const TEAL = Color3.fromRGB(58, 160, 154)
const DARK = Color3.fromRGB(70, 40, 54)
const BLUSH = Color3.fromRGB(246, 122, 152)
const WHITE = Color3.fromRGB(255, 252, 246)
const SPRINKLES = {
	Color3.fromRGB(255, 205, 84),
	Color3.fromRGB(110, 190, 240),
	Color3.fromRGB(150, 220, 130),
	RED,
}
const EYE: Eyes.EyeLook = {
	Kind = "Open",
	Width = 0.9,
	Height = 1.15,
	Iris = Color3.fromRGB(96, 62, 40),
	Pupil = 0.62,
}
const EYE_SIZE = 0.72

local Module = {}

Module.Name = "Swirly"

--[[
	Builds the guide, an ice cream cone that walks and waves. Its feet are at the
	origin, and it looks along -Z.
]]
function Module.build(): Model
	local model = Instance.new("Model")
	model.Name = Module.Name
	local function add(part: BasePart)
		part.Parent = model
	end
	for _, side in { -1, 1 } do
		-- Leans in, so its top ends inside the tip of the cone.
		local hip = Vector3.new(side * 0.2, 1.4, 0)
		local foot = Vector3.new(side * 0.44, 0.3, 0)
		local leg = CFrame.lookAt((hip + foot) / 2, hip) * CFrame.Angles(-math.pi / 2, 0, 0)
		add(Shapes.column("Leg", 0.32, (hip - foot).Magnitude, leg, DARK))
		add(
			Shapes.puff(
				"Shoe",
				Vector3.new(0.75, 0.55, 1.1),
				CFrame.new(side * 0.46, 0.27, -0.14),
				RED
			)
		)
	end
	add(
		Shapes.cone("Cone", 2.3, 2.9, CFrame.new(0, 2.35, 0) * CFrame.Angles(math.pi, 0, 0), WAFFLE)
	)
	add(Shapes.puff("Tip", Vector3.new(0.9, 0.9, 0.9), CFrame.new(0, 1.5, 0), WAFFLE))
	for ring = 0, 2 do
		local height = 3.25 - ring * 0.62
		local width = 2.3 * (height - 0.9) / 2.9 + 0.12
		add(Shapes.column("Waffle", width, 0.12, CFrame.new(0, height, 0), WAFFLE_DARK))
	end
	add(Shapes.column("Collar", 2.5, 0.42, CFrame.new(0, 3.8, 0), WAFFLE_DARK))

	add(Shapes.puff("Scoop", Vector3.new(2.9, 2.5, 2.8), CFrame.new(0, 4.95, 0), PINK))
	for drip = 0, 6 do
		local turn = CFrame.Angles(0, drip / 7 * math.pi * 2 + 0.2, 0)
		local length = if drip % 2 == 0 then 0.95 else 0.65
		add(
			Shapes.puff(
				"Drip",
				Vector3.new(0.75, length, 0.6),
				turn * CFrame.new(0, 4.1, -1.14),
				PINK
			)
		)
	end
	add(Shapes.puff("TopScoop", Vector3.new(1.95, 1.5, 1.9), CFrame.new(0, 6.4, 0), CREAM))
	for index = 0, 8 do
		local turn = CFrame.Angles(0, index * 2.4, 0)
			* CFrame.Angles(math.rad(28 + index % 3 * 20), 0, 0)
		add(
			Shapes.block(
				"Sprinkle",
				Vector3.new(0.32, 0.12, 0.12),
				CFrame.new(0, 6.4, 0) * turn * CFrame.new(0, 0.84, 0) * CFrame.Angles(0, index, 0),
				SPRINKLES[index % #SPRINKLES + 1]
			)
		)
	end
	add(Shapes.puff("Cherry", Vector3.one * 0.8, CFrame.new(0.1, 7.35, 0), RED))
	add(
		Shapes.block(
			"Stem",
			Vector3.new(0.1, 0.6, 0.1),
			CFrame.new(0.24, 7.9, 0) * CFrame.Angles(0, 0, -0.4),
			DARK
		)
	)

	for _, side in { -1, 1 } do
		local socket = CFrame.new(side * 0.5, 5.15, -1.28)
		for _, piece in Eyes.getPieces(EYE, EYE_SIZE, side) do
			add(Shapes.puff("Eye", piece.Size, socket * piece.Offset, piece.Color))
		end
		add(
			Shapes.puff(
				"Cheek",
				Vector3.new(0.46, 0.3, 0.2),
				CFrame.new(side * 0.95, 4.72, -1.1),
				BLUSH
			)
		)
		add(
			Shapes.wedge(
				"Bow",
				Vector3.new(0.3, 0.7, 0.62),
				CFrame.new(side * 0.36, 3.72, -1.36) * CFrame.Angles(0, side * math.pi / 2, 0),
				TEAL
			)
		)
	end
	add(Shapes.puff("Mouth", Vector3.new(0.62, 0.42, 0.24), CFrame.new(0, 4.62, -1.38), DARK))
	add(Shapes.puff("Tongue", Vector3.new(0.36, 0.2, 0.2), CFrame.new(0, 4.52, -1.44), BLUSH))
	add(Shapes.puff("Knot", Vector3.one * 0.34, CFrame.new(0, 3.72, -1.42), RED))

	-- One hand on the hip and the other up in a wave.
	local wave = CFrame.new(0.82, 3.2, -0.1) * CFrame.Angles(0, 0, -0.9)
	local rest = CFrame.new(-0.82, 3.2, -0.1) * CFrame.Angles(0, 0, 2.3)
	for _, arm in { wave, rest } do
		add(Shapes.column("Arm", 0.28, 1.3, arm * CFrame.new(0, 0.6, 0), DARK))
		add(Shapes.puff("Glove", Vector3.one * 0.68, arm * CFrame.new(0, 1.35, 0), WHITE))
	end
	return model
end

return Module
