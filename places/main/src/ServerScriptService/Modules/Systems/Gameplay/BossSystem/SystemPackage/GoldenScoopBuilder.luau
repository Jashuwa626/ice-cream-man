--!strict

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const SILVER = Color3.fromRGB(232, 235, 240)
const STEEL = Color3.fromRGB(150, 158, 174)
const GOLD = Color3.fromRGB(255, 190, 48)
const PALE = Color3.fromRGB(255, 224, 120)
const DEEP = Color3.fromRGB(240, 168, 36)
const GLINT = Color3.fromRGB(255, 250, 214)
-- How far the handle leans away from under the bowl.
const LEAN = math.rad(38)
const BOWL_ALONG = 3.7 -- from the middle of the handle to the middle of the bowl
const SKIRT_LUMPS = 15
const CREVICES = 6

local Module = {}

-- The middle of the ice cream from the middle of the handle, at a scale of one.
Module.Middle = Vector3.new(-math.sin(LEAN) * BOWL_ALONG, math.cos(LEAN) * BOWL_ALONG + 0.6, 0)

--[[
	Builds the Golden Scoop: a silver ice cream scooper that leans, with a ball of
	golden ice cream sitting level in its bowl. Its primary part is the middle of the
	handle. It is about eight studs tall at a scale of one.
]]
function Module.build(scale: number, isWelded: boolean?): Model
	local model = Instance.new("Model")
	model.Name = "GoldenScoop"
	local grip: BasePart? = nil
	local function add(part: BasePart, shine: number)
		part.Reflectance = shine
		part.CastShadow = false
		part.Parent = model
		local handle = grip
		if handle and isWelded then
			Shapes.weld(part, handle)
		end
	end
	local metal = { Material = Enum.Material.Metal, IsWelded = isWelded }
	local cream = { IsWelded = isWelded }
	local neon = { Material = Enum.Material.Neon, IsWelded = isWelded }
	local lean = CFrame.Angles(0, 0, LEAN)
	-- Places along the leaning handle, and around the level bowl.
	local function along(x: number, y: number, z: number): CFrame
		return lean * CFrame.new(x * scale, y * scale, z * scale)
	end
	local bowl = CFrame.new((lean * CFrame.new(0, BOWL_ALONG * scale, 0)).Position)
	local function around(x: number, y: number, z: number): CFrame
		return bowl * CFrame.new(x * scale, y * scale, z * scale)
	end
	local function column(diameter: number, height: number, cframe: CFrame, color: Color3)
		local part = Shapes.column("Silver", diameter * scale, height * scale, cframe, color, metal)
		add(part, 0.25)
		return part
	end

	local handle = column(0.66, 3.8, along(0, -0.55, 0), SILVER)
	handle.Name = "Grip"
	grip = handle
	-- A cylinder lies along its X axis, and leans, so the pivot stands it upright.
	handle.PivotOffset = CFrame.Angles(0, 0, math.rad(-90)) * lean:Inverse()
	model.PrimaryPart = handle
	for groove = 0, 6 do
		column(0.72, 0.1, along(0, -2 + groove * 0.42, 0), STEEL)
	end
	add(
		Shapes.puff("Silver", Vector3.new(0.86, 1, 0.86) * scale, along(0, -2.5, 0), SILVER, metal),
		0.3
	)
	column(0.84, 0.24, along(0, 1.35, 0), STEEL)
	column(0.42, 1.4, along(0, 1.95, 0), SILVER)
	-- The lever for the thumb, and the gear that turns the blade.
	add(
		Shapes.block(
			"Silver",
			Vector3.new(0.2, 1.7, 0.5) * scale,
			along(0.52, 0.75, 0) * CFrame.Angles(0, 0, -0.16),
			STEEL,
			metal
		),
		0.2
	)
	add(
		Shapes.puff(
			"Silver",
			Vector3.new(0.34, 0.62, 0.62) * scale,
			along(0.66, 1.5, 0),
			SILVER,
			metal
		),
		0.3
	)
	local gear = around(0.9, -1.15, 0) * CFrame.Angles(math.rad(90), 0, 0)
	column(0.95, 0.5, gear, STEEL)
	column(0.4, 0.7, gear, SILVER)

	add(
		Shapes.puff("Silver", Vector3.new(3.5, 3.3, 3.5) * scale, around(0, 0, 0), SILVER, metal),
		0.32
	)
	column(3.62, 0.22, around(0, 0.12, 0), SILVER)
	column(3.7, 0.08, around(0, 0.02, 0), STEEL)

	add(
		Shapes.puff("Cream", Vector3.new(3.3, 3.2, 3.3) * scale, around(0, 0.95, 0), GOLD, cream),
		0.14
	)
	-- The ruffle a scooper leaves where it lets go of the ball.
	for lump = 1, SKIRT_LUMPS do
		local turn = CFrame.Angles(0, lump * math.pi * 2 / SKIRT_LUMPS, 0)
		local size = 0.95 + (lump * 7 % 5) * 0.09
		add(
			Shapes.puff(
				"Cream",
				Vector3.new(size * 1.15, size * 0.62, size) * scale,
				around(0, 0.32 + (lump * 3 % 4) * 0.05, 0) * turn * CFrame.new(0, 0, 1.58 * scale),
				if lump % 3 == 0 then PALE else GOLD,
				cream
			),
			0.12
		)
	end
	-- Curved ridges where the blade dragged across it.
	for ridge = 1, CREVICES do
		local turn = CFrame.Angles(0, ridge * 2.4, 0)
			* CFrame.Angles(0.55 + (ridge % 3) * 0.32, 0, 0)
		add(
			Shapes.puff(
				"Cream",
				Vector3.new(1.2, 0.2, 0.3) * scale,
				around(0, 0.95, 0) * turn * CFrame.new(0, 1.5 * scale, 0),
				DEEP,
				cream
			),
			0.1
		)
	end
	-- Two drips over the rim.
	for index, turn in { 0.5, 3.4 } do
		local side = around(0, 0, 0) * CFrame.Angles(0, turn, 0)
		local length = 0.9 + index * 0.25
		add(
			Shapes.puff(
				"Cream",
				Vector3.new(0.5, length, 0.42) * scale,
				side * CFrame.new(0, (0.1 - length * 0.3) * scale, 1.78 * scale),
				GOLD,
				cream
			),
			0.12
		)
	end
	add(
		Shapes.puff(
			"Glint",
			Vector3.new(0.75, 0.42, 0.12) * scale,
			around(-0.62, 1.95, 1.12) * CFrame.Angles(-0.75, -0.42, 0.4),
			GLINT,
			neon
		),
		0
	)
	return model
end

return Module
